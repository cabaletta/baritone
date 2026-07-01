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
| **Representative stance per work** | Each work has one current representative stance vertex, used by the original one-stance theorem. The multi-stance layer separately allows an arbitrary subset of that work's physical `PotentialStance`s to enliven components, provided those live stances are actual navmesh vertices. | Rule C-7 plus the stance pre-pass |
| **Blade is local to the block** | Committing a work changes connectivity only at one vertex, its **blade**, which is the placed cell, one below it, or two below it. | §9.6 (a placement severs only its blade's edges; blade ∈ {placed cell, one below, two below}) |
| **Frozen / proximity rule** | Two eligible works cannot conflict within one blade column: the unlock ordering never exposes two vertically-near placements in the same column at once. | frozen-zone ordering (§7) |
| **Open sky over current work** | For every current work, the 3×2×3 cuboid immediately above it is air, and no other current work intends to place a block in that cuboid. This is the formal `open_sky_air` / `open_sky_no_work` half of the open-sky lemma. | layer invariant / open-sky lemma (§4.4) |

### Multi-stance proof status

The original headline theorem still phrases liveness through one representative
`stanceVertex`, but the Lean now has most of the reduction needed to remove that
as a semantic restriction. `GraphThreeSplitterMulti.to_single_of_connected_to_rep`
and `not_all_realThreeSplittersMulti_of_connected_to_stance` prove: if every active
stance of a still-pending work remains connected to that work's representative
after any other commit, then arbitrary stance-subset liveness collapses to the
existing one-stance theorem.

Open-sky now discharges the jump/side cases. `jump_side_reachable_after_other_commit`
proves that a jump stance and a side stance of the same work remain directly
connected after any other work is committed, because the other work cannot occupy
the required 3×2×3 open-sky cells. Therefore
`separated_physical_stances_are_side_side` proves any separated same-work physical
stance pair must be two side stances in distinct directions.

The remaining geometric obligation is consequently narrower still:
`LowerBladeSideSideSeparationObstruction`. Open-sky rules out the block-blade
side/side separation case, and physical stance validity plus open-sky rule out the
middle-blade case. Under just the lower-blade side/side obligation,
`not_all_realThreeSplittersMulti_of_physical_lowerBlade` rules out an
all-multi-3-splitter state for any physically valid live-stance subset. Supporting
checked geometry already includes: side stances reserve directions by survival,
not by absence (`sideStance_same_slot_edge_survives_place`,
`sideStance_same_slot_edge_in_committedGraph`); in the middle-blade case,
side-stance directions carry no blade edge at all and no other physical live
stance can sit at the blade (`middleBlade_no_sideStance_slot_edge`,
`middleBlade_sideSide_not_realThreeSplitterMulti`); conservative splitter
components now expose boundary slots with component membership
(`isThreeSplitterMulti_boundary_slots_or_blade_live`); and the lower-blade
five-direction contradiction is packaged as
`lowerBlade_two_sideStances_plus_kept_dir_forbid_two_cut_dirs`.
What is left is the final lower-blade extraction: from a side/side separation and
an alleged lower-blade multi-3-splitter, prove the kept/player connection gives a
third direction distinct from both side-stance directions and from the two actual
abandoned cut directions. In Lean this is isolated as
`LowerBladeDirectionExtraction`; `lowerBladeSideSideSeparationObstruction_of_directionExtraction`
already proves that this concrete extraction closes the remaining obstruction.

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
commit(e):                          # e is never itself a 3-splitter
    S ← block(e)                  # the cell being filled
    D ← blade(e)                  # the one affected player-cell: S, S↓, or S↓↓ (§9.6)

    cut every navmesh edge incident to D       # fragments the tour — must be FIRST (see Ordering)

    for each former neighbour n of D:           # disconnection probes: ≤ deg(D) ≤ 4
        probe(n)
    probe(stance(e))                            # work-completion probe, from the PRE-placement stance
                                                #   sneak-place (D≠S): the retained side-stance S.dir↑
                                                #   jump-place  (D==S): that cell is the removed blade,
                                                #     so this is a no-op — the cut probes above carry it

    wire the stub S↑ into the navmesh          # player's new position: added AFTER the probes,
                                               #   never itself a probe origin

# probe(x): walk the tour ONE direction from x to the nearest subscribed gate and
#           decrement it (3-splitter → 2-splitter, now buildable). Almost always a no-op.
# ≤ 5 probes total; for any dead region, whichever fired origin reaches it catches it.
```

**Origins and count.** Every probe origin is the pre-placement stance or a navmesh
neighbour of the blade — *never the stub*. The blade has ≤ 4 neighbours (degree ≤ 4,
one per cardinal direction, `cutProbe_count_le_four`), so a placement fires **at most
five probes** — the ≤ 4 disconnection probes plus the one work-completion probe
(`probeOrigins_ncard_le_five`). This is the **residual-free** count, and it matches
PLAN §9.6 (≤ 4 fragment probes "plus the single stance probe").

**Why both origins, and what each catches.** The two downgrade mechanisms — a region
*disconnected* by the cut, and a region whose *last work was just completed* — are
both covered, and `downgrade_woken` proves it with **no geometric residual**: for
*any* dead region, whichever fired origin reaches it catches it (a blade-neighbour for
a stranded region; the stance for the region that lost its work), and meets the
downgraded gate **before any region still a 3-splitter**, so the one-directional walk
stops at the right gate. The only hypotheses are "the dead region contains a real
vertex" and "the region is work-free." One useful degenerate case: for a jump-place
the stance *is* the removed blade, so the work-completion probe is a no-op and the cut
probes alone carry that region — which is why firing all of `{stance} ∪ {blade
neighbours}` loses nothing and assumes nothing.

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

**The optimization PLAN does not take, and its residual.** The planner *could* fire
fewer probes. For a sneak-place (`D ≠ S`), if the stranded fragments lie on a route
*above the placed block* that the stance also reaches (the §9.5 keep-upper geometry),
one stance probe subsumes the ≤ 4 cut probes — `cutPing_redundant_of_upper` —
collapsing the count to one; symmetrically a jump-place needs only its cut probes.
This either/or (≤ 4, or exactly one) is a genuine Lean theorem, but **only modulo an
above-block-route hypothesis the abstract model does not establish** (`UpperReachable`).
So it is *not* part of the residual-free guarantee, and PLAN §9.6 does not take it
either — both fire the full ≤ 5. **Eliminating that hypothesis** would mean formalizing
§9.5's keep-the-upper-side rule — a property the planner *maintains* (via the layer
invariant §7, peel order Rule G-4, and the abandonment/reunion machinery §8.5), not a
fact about an arbitrary navmesh state — so that the above-block route's *existence*
(not just its survival of the cut, which is already proven) could be derived. That is
a large expansion of scope, deliberately excluded here; until then the optimization
stays a documented refinement, and the proven procedure is the ≤ 5 form above. The
choice changes only the probe *count*, never whether a downgrade is woken.

### Why PLAN needs it

Without the wake, finding each next safe prong when a whole field splits at once
— the **comb** of §9.7 — is a rescan of the frontier: a splitter at safe-depth
*d* resurfaces about *d* times, summing to **`O(prongs²)`**, the very `O(n²)`
class §3 exists to forbid. With it, each region's death wakes exactly the gate it
downgraded, one probe at a time, and the cascade runs down the comb in **`O(prongs
log²prongs)`** — the structure's ordinary per-op cost, no extra factor. So the
wake system is not a mere tie-breaker: it is load-bearing for the complexity
argument — §9.6's rescan-avoidance, derived carefully in §11.46 (the "wiggly comb"
that defeats a re-bump-based order) — and the guarantee above is what licenses
replacing the rescan with the single probe.
