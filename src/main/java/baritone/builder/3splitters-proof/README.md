# Lean proof: the two guarantees the §9 scheduler rests on

An isolated Lean 4 + mathlib project that machine-checks the abstract core of
two PLAN.md claims that the §9 greedy scheduler depends on but could not, on
their own, justify by hand:

1. **3-splitters are always avoidable** — no reachable state forces a 3-way
   split (PLAN §9.7, Rule C-7). This forecloses the *existence-livelock*.
2. **The wake system never misses a subscribed downgrade** (PLAN §9.6). This is
   what keeps the deadness-hint scheduler off its `O(prongs²)` worst case.

This README is the **interface**: the facts the proof takes on faith from the
world model and the planner (the inputs), and the theorems it produces from them
(the outputs) — and *why* those outputs are exactly what PLAN needs. It contains
no proof mechanics. For a guided tour of how the Lean actually establishes the
theorems, see [`OUTLINE.md`](OUTLINE.md); the proof itself is
[`Proof3Splitters.lean`](Proof3Splitters.lean).

## Verifying it

```sh
docker build -t proof-3splitters-lean4 .
docker run --rm -v "$PWD":/work proof-3splitters-lean4 lake build          # ~10s
docker run --rm -v "$PWD":/work proof-3splitters-lean4 lake env lean AxiomCheck.lean
```

Every headline theorem reports exactly `[propext, Classical.choice, Quot.sound]`
— mathlib's standard axioms. No `sorry`, no project-specific axiom: nothing is
asserted, everything below the inputs is derived.

---

## The inputs (the API)

Everything the proof assumes is packaged as one structure, `OriginalState`,
modelling a single current navmesh state. Each field is a fact about the world
or the planner, taken on faith here and owed by the pipeline that produces these
states. The proof never reaches behind them; the theorems hold for *any*
`OriginalState` satisfying them.

| Input | What it asserts, precisely | PLAN source |
|---|---|---|
| **Grid world** | Cells of an integer grid are air or solid. A position is a **valid player position** iff its feet cell and head cell are air and the cell below is solid. | player-position physics (§4) |
| **Navmesh = grounded move graph** | The navmesh is *exactly* the symmetrized primitive-move graph: two valid positions are adjacent iff a single **flat step** (cardinal neighbour, both with headroom) or a **one-block ascend** (step up with the extra head clearance) connects them — nothing else. Adjacency is not an independent input; it is forced by the air/solid cells. | bidirectional surface graph, restricted repertoire (§8.4) |
| **One connected area** | The navmesh is connected — it models one current area. | the area abstraction (§9.5) |
| **Vertices are placed positions** | Each navmesh vertex sits at a distinct grid position (the embedding is injective), and every vertex is a valid player position. | §4 / §8.4 |
| **Works counted by block** | A *work* is a pending block placement, identified by its block position (the map work → block position is injective). | work = one block (§9) |
| **One stance per work** | Each work contributes exactly **one** current navmesh vertex — its stance — to liveness. A fragment is **live** iff it holds the stance of some pending work. (Reassignable across states, never two at once.) | **Rule C-7** — load-bearing: the avoidability theorem is *false* without it |
| **Blade is local to the block** | Committing a work changes connectivity only at one vertex, its **blade**, which is the placed cell, one below it, or two below it. | L1 (a placement severs only blade-incident edges) |
| **Frozen / proximity rule** | Two eligible works cannot conflict within one blade column: the unlock ordering never exposes two vertically-near placements in the same column at once. | frozen-zone ordering (§7) |

Two modelling choices, both in the **safe** direction (they can only *over*-count
splitters, never hide one):

- The theorems compare against the **true** post-commit navmesh — the world with
  the block actually placed — not merely a hand-wavy cut. Where they use a
  cheaper *conservative* cut internally, it is proved to delete a superset of the
  real commit's edges, so "not a splitter here" is genuinely "not a splitter."
- The post-commit navmesh is taken over the *pre-existing* vertex set; new
  standing positions a placement creates (e.g. atop the new block) are ignored.
  New vertices can only *merge* fragments, so this over-counts splitters too.

What is **not** an input but a *theorem*: the navmesh has **degree ≤ 4** (one
cardinal direction each). It is derived from the grounded move graph, not
assumed.

And what is **out of scope** — separate obligations, not gaps in these theorems:
how a real planner produces these `OriginalState` inputs in the first place, the
return / abandonment machinery (§8.5), the frontier-vs-pending bookkeeping (§9.6),
and any *quantitative* splitter count. Everything below concerns a single given
state.

---

## Guarantee 1 — 3-splitters are always avoidable

> **`not_all_realThreeSplitters`** — in any nonempty reachable state, *not* every
> available work is a 3-splitter.

A **3-splitter** is a placement that, once committed, leaves at least **two**
abandoned live fragments *besides* the side the player keeps — three live pieces
in all (the kept side is always counted alive and never tested). A fragment is
**live** iff it holds the one stance of some *other* pending work (Rule C-7).
This is PLAN's "three live fragments — the stub and both baselines."

The theorem says some available placement is always at most a 2-splitter. The
nonempty premise is logically necessary: "every work is a 3-splitter" is
vacuously true when there is no work.

**Why it is true (the intuition the Lean makes rigorous).** The tempting
argument — "the most peripheral work is always safe" — is *false*: a block placed
at the player's feet severs the cell below it, which can be a step away in space
yet arbitrarily far across the navmesh (the "long scissor"), so peripheral works
can cut deep inward. The proof drops distance entirely. Every placement is still
a single-vertex cut at its blade; distinct works have distinct blades (the frozen
rule — load-bearing here: the construction genuinely depends on it); so the blades
sit in a tree, and **a tree with k leaves has too few branch points for every work
to strand two others at once.** Hence some work leaves ≤ 2 live pieces.

**Why PLAN needs it.** The greedy defers 3-way splits under penalty (§9.7). If a
state could arise in which *every* available work is a 3-splitter, the penalty
machine would defer forever while committing nothing — an **existence-livelock**.
This theorem proves that state is unreachable: the planner always has committable
≤ 2-split work, so — since committing only shrinks the work set — the whole
schematic builds without ever *needing* a 3-way split. It also relieves the
penalty tier of its "forced-three escape hatch" duty: the fallback can still fire
as a bounded *cost* choice, but is never a *necessity*.

---

## Guarantee 2 — the wake system never misses a subscribed downgrade

This is the completeness promise under PLAN §9.6's deadness hints. It needs more
care, because it connects a concrete data-structure mechanism to a sharply
limited correctness claim, and the limits are the whole point.

### How the planner uses it (the mechanism)

Each area's navmesh lives in a balanced **Euler tour tree**. When the greedy
tries a placement and finds it would shear the surface into three or more live
regions, it *parks* it under a penalty and drops a one-bit **deadness
subscription** on it — "wake me if a region beside me dies." On **every**
placement thereafter, the planner fires the probes specified below; each walks
the tour in one direction to the nearest subscribed gate and **decrements** it (a
3-splitter dropping to a 2-splitter becomes buildable). No scanning the frontier;
each probe is one `O(log)` tour walk. The wake system's job is to make those
probes *reliable* — that is the only thing proved here.

### The narrow purpose — exactly and only this

The wake system guarantees **one** thing:

> Whenever a splitter **that is already subscribed** — one the planner has
> previously visited and noticed is a 3-splitter — is **downgraded to a
> 2-splitter** by a block placed *anywhere*, through **either** downgrade
> mechanism (a neighbouring region **disconnected** by the cut, *or* a
> neighbouring region's **last work completed**), the probe **necessarily**
> reaches it.

Everything outside that is deliberately *not* promised, and reading more into it
is the trap to avoid:

- **Not every 3-splitter is subscribed, and that is fine.** A splitter is
  subscribed only once the planner has visited it and seen it split. The wake
  system owes nothing about splitters never visited; for those the backstop
  (terminal surfacing, §9.5) re-checks them on their own turn. Conditioning the
  guarantee on "already subscribed" is exactly what makes it both true and cheap.
- It is not a claim that the planner detects *that* a downgrade happened, nor
  that it ends up in any particular place. It fires after every placement
  blindly; the re-check filters. We only prove the ping lands.
- It is **correctness-optional**: terminal surfacing completes the build without
  the hint at all. Its value is entirely about *cost* (next section).

### The exact probe-firing procedure (what is proven)

The procedure is correctness-load-bearing in its details, so here it is. Committing
a work `e` (which is never itself a 3-splitter):

```
commit(e):
    S ← block(e)                  # the cell being filled
    D ← blade(e)                  # the ONE affected player-cell: S, S↓, or S↓↓ (L1)

    cut every navmesh edge incident to D       # fragments the tour — must be FIRST (see Ordering)

    if D == S:                                 # jump-place: the stance cell S IS the removed cell
        for each former neighbour n of D:       #   ≤ deg(D) ≤ 4, one per severed fragment
            probe(n)
    else:                                      # sneak-place (D below S): the stance survives
        probe(S.dir↑)                          #   one probe, from the retained side-stance

    wire the stub S↑ into the navmesh          # player's new position: added AFTER the probes,
                                               #   and never itself a probe origin

# probe(x): walk the tour ONE direction from x to the nearest subscribed gate and
#           decrement it (3-splitter → 2-splitter, now buildable). Almost always a no-op.
```

**Origins and count.** Every probe origin is the pre-placement stance or a navmesh
neighbour of the blade — *never the stub*. The blade has ≤ 4 neighbours (degree ≤ 4,
one per cardinal direction, `cutProbe_count_le_four`), so a placement fires **at most
four probes (jump-place) or exactly one (sneak-place)**; the full origin set is
bounded by five (`probeOrigins_ncard_le_five`).

**Why it splits on `D == S`.** Both downgrade mechanisms — a region *disconnected* by
the cut, and a region whose *last work was just completed* — are covered, but by
different origins depending on where the consumed stance ends up:

- **`D == S` (jump-place):** the work's stance is `S` itself, the very cell the cut
  removes. The cut probes from `D`'s severed neighbours then do everything — they
  reach each disconnected fragment *and* the regions the consumed stance used to
  enliven (those regions are exactly what the cut stranded). This branch is **fully
  proven**: in `downgrade_woken` the stance vertex is now dead, so *every* dead region
  is forced onto the cut-probe branch. A separate probe from the stub would be
  redundant, so there is none.
- **`D ≠ S` (sneak-place):** the stance survives the cut, and one probe from it
  suffices. Its *work-completion* coverage is proven outright (`stanceProbe_wakes` —
  the stance sits in the region that lost its work); its *disconnection* coverage is
  the one optimization (below).

Either way the woken gate is met **before any region still a 3-splitter**, so the
one-directional walk stops at the right gate. (The residual-free statement
`downgrade_woken` actually proves is the *unconditional* form — fire from the stance
**and** every blade-neighbour, and whichever reaches a given dead region catches it.
The either/or above is that, optimized: drop the origin that is dead or redundant in
each case.)

**What the probes walk, and when.** All probes run on the **fragmented post-cut
navmesh** — the pre-placement navmesh with `D`'s edges removed, *before* the stub is
wired in. Reachability and the "still a 3-splitter?" test are evaluated there; the
"before any surviving 3-splitter" ordering is on the pre-placement bookkeeping tree.
No stub vertex is ever modelled or probed.

**Ordering — why the cut comes first and the stub comes last.** Each `probe(x)` walks
the Euler tour in **one** direction — "rightward" in the red-black tree, which has no
meaning in the abstract graph. So the cut at `D` must land **before** the probes fire:
otherwise a probe from a blade-neighbour could simply walk back *through* `D` into the
still-attached far side and trip on a live-side gate — the wrong way entirely.
Disconnecting `D` from its neighbours is precisely what stops the severed walk from
backtracking through `D`; it can then only proceed outward to the next bottleneck —
the downgraded gate — if one exists. The stub `S↑` must be wired **after** the probes
for the same reason: it re-merges the pieces the cut just separated (PLAN §9.6: "fire
while the navmesh is still fragmented, before the stub re-merges them"), so a probe
fired post-stub would leak across the cut. The Lean sidesteps the whole sequence by
stating post-cut reachability *semantically* — the cut and work-removal are
conditions, never edits to the walked graph — so the proof is **order-independent**;
reproducing it on a live mutating tour (cut → probe → wire stub) is the
implementation's obligation. PLAN §9.6 and the Lean agree here — both fire the
work-completion probe from the **pre-placement stance**, never the stub (the stub is
the player's resulting position, not a probe origin; firing post-stub could re-merge
the area with previously-separate terrain and send the one-way walk blind into
3-splitters this placement never touched). The Lean's not modelling a stub vertex is
sound exactly because no probe fires from one.

**The one optimization, and its residual.** The `D ≠ S` branch's *disconnection*
coverage — the single side-stance probe reaching the stranded fragments — is
`cutPing_redundant_of_upper`: keep-upper geometry puts those fragments on a route
*above the placed block* that the stance also reaches, so the one stance probe
subsumes the ≤ 4 cut probes. This is the **one** place the procedure leans on a fact
the abstract model does not establish (that such an above-block route exists — a
property of a specific world's horizontal layout). Drop it and the sneak case must
also fire the cut probes, falling back to the unconditional residual-free form. It
changes only the probe *count*, never whether a downgrade is woken.

### Why PLAN needs it

Without the wake, finding each next safe prong when a whole field splits at once
— the **comb** of §9.7 — is a rescan of the frontier: a splitter at safe-depth
*d* resurfaces about *d* times, summing to **`O(prongs²)`**, the very `O(n²)`
class §3 exists to forbid. With it, each region's death wakes exactly the gate it
downgraded, one probe at a time, and the cascade runs down the comb in **`O(prongs
log²prongs)`** — the structure's ordinary per-op cost, no extra factor. So the
wake system is not a mere tie-breaker: it is load-bearing for the §11.46
complexity bound, and the guarantee above is what licenses replacing the rescan
with the single probe.
