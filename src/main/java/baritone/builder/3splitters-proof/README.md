# Lean 4 proof: "no reachable state forces a 3-way split"

An isolated Lean 4 + mathlib project that machine-checks the counting core of
PLAN.md §9.7 / Rule C-7 (equivalently `../proof_codex.md` / `../proof_claude.md`).

To verify the lean, run these commands (takes <10 seconds).

```sh
docker build -t proof-3splitters-lean4 .
docker run --rm -v "$PWD":/work proof-3splitters-lean4 lake build
```

This README documents the **interface** between PLAN.md and the Lean proof:
what is proved, and what is taken as input from the planner/world model.  The
proof itself lives in `Proof3Splitters.lean`.

## What it proves

`not_all_realThreeSplitters` is the machine-checked form of PLAN.md's
**"no reachable state forces a 3-way split"** (§9.7, secured by Rule C-7): there
is no nonempty reachable state in which *every* available work is a 3-splitter --
the existence-livelock cannot arise.  The explicit nonempty-work premise is
logically necessary because `∀ w : Work, ...` is vacuously true when `Work` is
empty.

A **3-splitter** is a placement whose blade cut leaves at least two live fragments
*besides* the player's own.  This matches PLAN's "three live fragments -- the stub
and both baselines": the player's (kept) fragment is **always** counted alive (it
is structurally excluded from the count and never tested for work), so the
threshold is two *other* live fragments.  A fragment is **live** iff it holds the
single stance some other work is credited to (Rule C-7).

Axiom report is clean: `#print axioms` gives only `propext, Classical.choice,
Quot.sound` -- no `sorry`, no project-specific axiom.

## What the proof assumes about the world (the API)

Each `OriginalState` field is an input taken on faith from PLAN.md.  Everything
between these inputs and the theorem is proved in Lean.

| Lean input | PLAN.md source |
|---|---|
| `world`, `Valid` (floor solid, body + head air) | player-position physics (§4) |
| `grounded`: navmesh edge = symmetrized primitive move `Step` | bidirectional surface graph, restricted repertoire (§8.4) |
| `blade_candidate`: blade is the placed cell, or one/two below | L1 (two-below cuts only ascend edges) |
| `stanceVertex : Work -> Vertex`; live = holds that stance | **Rule C-7** (load-bearing: the theorem is *false* without it) |
| `block` injective (`work_ext`) | work counted by block position |
| `frozen` (<=1 eligible work per column within `dy <= 2`) | frozen-zone ordering => distinct blades |
| `graph_connected` | the current navmesh is one area |

## Closed graph/tree bridge

The block-cut tree (codex Lemma 6) is no longer a premise at all -- it is **fully
constructed** as the gadget graph `gadgetEmbedding`. Nodes are `Vertex ⊕ Work`;
each blade vertex's navmesh edges are rerouted through a fresh blade node `inr w`,
with the residual `inl (blade w)` left as a pendant. Its two facts hold outright:
node distinctness is `Sum.inl ≠ Sum.inr`, and **faithfulness** (`gFaithful`) is a
walk projection showing a path avoiding the blade node projects to a navmesh path
avoiding that blade. The graph is *proved* connected (`gConnected`); its spanning
tree (`Connected.exists_isTree_le`) and the tree-level 3-splitter property are then
*derived* (`toConfig`, via `side_ne_of_separated`). This was the piece flagged as
"can't promise gap-free" -- it is now machine-checked, `propext / Classical.choice /
Quot.sound` only.

The Steiner-tree branch count (PLAN §12.4) is now also constructed in Lean:
`branchCount_of_steiner` builds the rooted Steiner subtree spanning one chosen
terminal in each minimal fragment, proves each chosen blade is degree-≥3 in that
subtree, proves every leaf is one of those terminals, and applies the finite-tree
leaf/branch inequality.  The former `SplitterTreeBridge` premise is gone.

## Liveness-hint locality (§9.6)

`namespace LivenessHint` proves the **inductive step** for PLAN §9.6's deadness
hints.  The scheme's invariant is *every deadness subscriber is currently a
3-splitter*; the step is: when a placement downgrades a subscriber, the probe wakes
it.

> **Finish line.**  The north star -- *a placement that is not itself a 3-splitter, if it
> downgrades a 3-splitter, is guaranteed to ping it before any surviving 3-splitter* -- is
> closed by `downgrade_woken`, whose only inputs are "the dead region has a real
> representative vertex" (`o ≠ blade e`) and the region-level deadness `hdead`.  No
> geometric/co-location residual remains for *correctness*.  The remaining spatial input
> (an above-block route) is needed **only** for the separate *ping-count optimization*
> (one ping instead of ≤4 when D≠S), not for the guarantee itself.  All clean axioms
> `[propext, Classical.choice, Quot.sound]`.  The placement commits a work that is **not itself a 3-splitter**, and has two
modelled effects: `committed` leaves `pending`, **and its blade `cut` severs the
navmesh.**  `LiveBefore` is pre-placement liveness; `LiveAfterIn o` is liveness
within the probe's after-component `Side T cut o` -- a work stranded beyond `cut`
stops counting.

Deadness is **derived, not assumed**, by *either* kill mechanism
(`before_not_after_cause`): a side that was live before but is dead after lost a
witness that **either is the committed work** ("made dead by the work disappearing")
**or was stranded beyond the cut** ("disconnected by the blade").  So
`downgrade_kills_side`: *if a 3-splitter downgraded, one side of its blade went dead.*

The locality rests on one engine lemma, `not_threeSplitterAfter_of_blade_in_deadAfter`:
**no still-3-splitter's blade lies inside a dead side** -- any still-live side of an
inner blade must reach out through the gate (at most one does); the rest nest inside
the dead region (cut off, or stranded beyond `cut`), so cannot be live; a 3-splitter
needs two.  Then `wake_downgraded_from` / `no_threeSplitterAfter_before_gate`: from
*any* origin in the dead region, no surviving 3-splitter's blade lies between it and
the gate -- so the probe reaches the freshly-downgraded gate before any
non-downgraded one, by whichever mechanism caused the death.  Probe origins (the
placement's blade-neighbours and stub `S.up()`) all lie in the dead region; receivers
sit at each 3-splitter's `D` (its dead-able side), not at its stance side.

**Grounding.**  `OriginalState.probeScenario e` builds the `Scenario` from a real
state, reusing the gadget embedding: `blade`, `stance`, the spanning tree and the cut
are the genuine navmesh objects (nodes `Vertex ⊕ Work`, so `stance ≠ blade` for
free).  `survivesCut` (whether a stance still reaches the probe origin after the cut)
is grounded to gadget reachability avoiding `inr committed`.  Both liveness-hint
hypotheses are then grounded to real navmesh notions:

- **Subscriber** (`threeSplitterBefore_of_isThreeSplitter`): a real conservative
  3-splitter (`isThreeSplitter`) is a tree-level `ThreeSplitterBefore` -- separation
  transfers up via `side_ne_of_separated` + the gadget's `faithful`.
- **Survivor** (`threeSplitterAfter_of_survivors`): a work still a 3-splitter whose
  witnesses survive the placement is a tree-level `ThreeSplitterAfter` -- separation
  transfers up as before, and *survival lifts into the gadget* via the **reverse
  lift** `gCoFaithful` (`cutGraph w` reachability ==> gadget reachability avoiding the
  blade node).  `gCoFaithful` makes the gadget connectivity-faithful both ways and is
  exposed as the embedding field `coFaithful`; it is the navmesh-faithful direction
  the earlier tree-cut model of `LiveAfterIn` could not supply (a fixed tree
  over-separates, so "still reachable" cannot be a tree fact).

- **Dead side** (`notLiveAfterIn_of_real_dead`): the §9.6 downgrade trigger as a real
  condition -- *no still-pending work `v ≠ e` reaches the probe origin `o₀` both
  avoiding `w`'s blade and avoiding `e`'s blade* (the region `w` gates around `o₀`
  went work-free).  A counterexample stance would `cutGraph w`- and `cutGraph e`-reach
  `o₀` (both by `faithful`), contradicting work-freeness.

These compose into **`wake_downgraded_grounded`** -- the inductive step with real
navmesh hypotheses in: from a probe fired in a freshly work-free region the gate `w`
gates, for *every* surviving 3-splitter `w'`, the gate `w` lies on the bookkeeping-tour
path from the probe to `w'` (`Between (inl o₀) (inr w) (inr w')`).

**Order-independence (no `between` assumed).**  `gate_between_survivor` *derives* that
betweenness instead of assuming it: a survivor's blade cannot lie in the dead side
(the engine), so it sits strictly beyond the gate, and any path from the probe out to
it crosses the gate first.  So *whatever order the tour is walked*, the probe meets
the downgraded gate before any surviving 3-splitter -- a counterexample would need a
path to a live region that skips the bottleneck gating the dead one, which the tree
forbids.  The former `hbtw` interface assumption is gone.

**Coverage -- both wakes, each fully assembled.**  `probeOrigins` has two disjuncts,
one per §9.6 wake, and each mechanism is now closed end-to-end (fired origin *and*
order-independent wake) by a dedicated theorem:
- *Cut wake* (`cutProbe_covers`, `cutProbe_wakes`): `severed_has_boundary` (a general
  graph fact -- a `d→t` walk severed by deleting `c` must exit a still-reachable
  neighbour of `c`) shows that when committing `e` strands a region from a work's
  stance, a surviving neighbour of the placement's blade lies in that region; so the
  `≤ deg(blade) ≤ 4` cut probes land in every severed fragment (`cutProbe_covers`).
  `cutProbe_wakes` then *produces* that fired neighbour origin `o` and, given the
  stranded region is dead w.r.t. the gate (a region-level `hdead` over every `o` the cut
  leaves reachable -- origin-independent by `hdead_region_indep`, so harmless), fires
  `wake_downgraded_grounded` at `o` to wake the gate before every survivor.  (At most
  *one* such fragment is alive -- `abandonedComponent_unique_of_not_isThreeSplitter` --
  since the planner never commits a 3-splitter.)
- *Work-disappearing wake* (`stanceProbe_wakes`): when `e`'s own stance region is
  emptied of its last work (`e` itself), the stance origin `stanceVertex e` lies in it
  trivially and wakes its gate before every survivor -- the same locality at the other
  origin.

Both wakes are thus `wake_downgraded_grounded` at the two probe origins, and
`cutProbe_wakes`/`stanceProbe_wakes` are now exact duals: each certifies a genuinely
*fired* probe origin together with the gate-before-every-survivor conclusion.

**No abstract leakage** (`stanceProbe_wakes_concrete`).  The grounding composes all the
way down: this packaging states the §9.6 inductive step with *only* navmesh notions in
its signature -- the surviving 3-splitter `w'` is given by its real navmesh witnesses
(`hsep`/`hk₁`/`hk₂` separate its two abandoned sides from each other and its kept side;
`hs₁`/`hs₂` say they survive `e`'s cut), the gate's region going work-free is the
navmesh `hdead`, and the conclusion is the bookkeeping-tour betweenness.  The abstract
`ThreeSplitterAfter` is discharged internally by `threeSplitterAfter_of_survivors`, so no
`Scenario`-level predicate appears in the statement -- a faithful, planner-facing form of
the north star for the work-disappearing mechanism (the cut mechanism packages
identically via `cutProbe_wakes`).

**Mechanism dichotomy -- exhaustive cases on the placement.**  *Why* is `hdead` (a region
going work-free) always one of the two wakes?  Because a placement `e` (never a
3-splitter) affects connectivity in exactly three ways, the §9.6 case skeleton
(`placement_trichotomy`): it severs no live work (removes only `e` itself), or it severs
with `blade e = stanceVertex e` (D == S), or it severs with `blade e ≠ stanceVertex e`
(D ≠ S).  The two severing cases collapse for coverage -- `cutProbe_wakes` is uniform in
the blade/stance geometry, and since `e` is never a 3-splitter the stranded live fragment
is *unique* (`severs_abandonedComponent` + `abandonedComponent_unique_of_not_isThreeSplitter`),
so "the severed region" is well defined; the D==S/D≠S split governs only the *number* of
pings.  The substance is `downgrade_mechanism`, the grounded `before_not_after_cause`:
whatever work `v`'s loss downgrades a gate, the cause is exhaustively *consumption*
(`v = e`) or *severing* (`v ≠ e`, reachable before by connectivity -- `graph` is
`Connected` -- but not after the blade cut).  `severed_fires_probe` then feeds the
severing branch verbatim into `cutProbe_covers`, and `mechanism_fires_probe`
packages it: every downgrade cause is either the consumed `e` (→ stance probe) or a fired
cut probe in the stranded fragment (→ cut probe) -- no third possibility.

`downgrade_woken` is the **monolithic capstone** -- both mechanisms fused into one
statement, **with no geometric residual**.  Its only inputs are `o ≠ blade e` (the dead
region has a real representative vertex) and a region-level `hdead`.  The proof turns on a
*single* case split -- does the dead region still reach the stance (in `cutGraph e`)?
  - **yes** → fire the *stance* probe (`stanceVertex e` is a `probeOrigin`, and `hdead`
    transfers to it for free since it sits in the region);
  - **no** → the region is stranded, so by graph connectivity the stance reached `o`
    *before* the cut, and `cutProbe_covers` fires a surviving blade-neighbour *inside* the
    stranded region.

Either way it yields a genuinely *fired* origin `o'` with
`∀ w', ThreeSplitterAfter o' w' → Between o' (gate) w'` (the `∀ w'` *inside* the `∃ o'`,
evaluated at the produced origin).  Crucially **neither branch is vacuous** and there is
no `hconsume`/co-location hypothesis: firing the cut probe into a stranded region needs no
co-location at all, which is exactly what dissolves the residual an earlier draft carried.
This split (which probe to fire) is the coverage-relevant complement of
`downgrade_mechanism`'s split (why the region died: consumed `e` vs. stranded `≠ e`).

**Spec note (no stub vertex needed).**  The probe fires from the *pre-placement
stance* (the player position the block was placed from) on the *pre-placement*
navmesh; the cut and work-removal enter only through the liveness predicates, never
by re-wiring the graph the probe walks.  So the post-placement stub `S.up()` -- which
would otherwise have to be modelled as a distinct navmesh vertex for "gates reachable
only through the stub" -- is not needed: on the connected pre-placement navmesh the
gate is reachable and `gate_between_survivor` puts it before every survivor.  This is
exactly the abstraction the proof already runs on, so the formalization is faithful
to that spec as-is.

**One ping per dead region.**  `hdead_region_indep` shows the dead-region condition is
*origin-independent*: any two points mutually reachable avoiding both the gate's blade
and the placement's blade give the same `hdead`, hence wake the same gates.  So the
planner needs only **one** ping per dead region.  `cutPing_redundant` then makes the
D≠S simplification precise: *if* the cut-ping origin lies in the same dead region as
the stance (the §9.5 keep-upper co-location), the stance ping already wakes its gate,
so the ≤4 cut-pings add nothing -- one stance ping suffices.

`cutPing_redundant_of_upper` then **discharges both co-location inputs** (`hcoW`/`hcoE`)
to blade-*free* keep-upper geometry.  The `UpperReachable` relation -- "`o` reaches the
stance by a navmesh route staying strictly above the block" -- never mentions the cut; and
since each blade sits at/below its block (`blade_y_le_block`), an upper route survives the
cut (`cutGraph_reachable_of_upper`, from `upper_reachable_survives_cut`).  Because
`upper_reachable_survives_cut` is uniform in the work, the *same* relation discharges
`hcoE` (above `block e`) and `hcoW` (above `block w`).  So the navmesh cut is eliminated
from the hypotheses entirely: the only residual inputs are two above-block routes -- a
purely spatial "the player and the surviving region sit above the placed blocks, connected
above them," which is exactly what P-1 + L1 keep-upper (`place_headroom_cuts_ascend_only`,
the cut touches only ascend edges below the stance) is there to guarantee.

*§9.5 discharge, the keep-upper navmesh layer:*
- `blade_y_le_block` / `blade_y_le_stance` (height): the blade sits at/below the placed
  block, and -- given P-1 (`block w` at/below the stance's height) -- at/below the
  stance.  So the cut is below the stance; the player is on the upper side.
- `upper_edge_survives_cut` (edge keep-upper): committing `e` cannot sever a navmesh
  edge between two vertices *strictly above* `block e` -- the blade is never an
  above-block vertex, so deleting its incidence leaves such edges intact.
- `upper_reachable_survives_cut` (reachability keep-upper): a navmesh path that stays
  strictly above the block survives the cut.  Since it is **uniform in the work**, it
  discharges *both* co-location directions -- `hcoE` (above `block e`, the placement's
  blade) *and* `hcoW` (above `block w`, the gate's blade).
- `UpperReachable` / `cutGraph_reachable_of_upper` (the abstraction): "reaches by a route
  staying above the block," with the lemma that such a route survives the cut.
  `cutPing_redundant_of_upper` feeds both directions through it, so `cutPing_redundant`'s
  blade-mentioning `hcoW`/`hcoE` are gone.

What remains is now a *single* kind of residual, the same for both directions: that the
relevant route (cut-ping origin → stance) actually stays above the placed block -- a
purely spatial connectivity fact about where the dead region sits relative to the blocks.
The earlier asymmetry (gate-side `hcoW` vs. block-height `hcoE`) is resolved: both are the
one above-block-route condition.  Clean axioms throughout.

## Honest scope

- **`frozen` is now load-bearing in the proved core.**  Constructing the gadget made
  `blade_injective` (its consequence) genuinely consumed: `gProj_ne_blade` needs
  distinct works to have distinct blade vertices so that a path avoiding one blade
  node does not silently project through another's blade.  So the final theorem
  provably depends on `frozen` (previously its necessity sat inside the assumed
  block-cut-tree premise).
- **`committedGraph` ignores positions a placement creates** (e.g. standing atop
  the newly placed block): it uses the real placed-world edges but the pre-existing
  vertex set.  New vertices can only *merge* fragments, so this over-counts
  splitters -- the safe direction (a non-splitter here is genuinely safe).
- **Out of scope** (separate obligations, not weaknesses of this theorem):
  keep-the-upper-side (§9.5), the return/abandonment machinery (§8.5), and the
  frontier-vs-pending distinction (§9.6).  A *quantitative* splitter bound, and a
  proof that a real planner produces these `OriginalState` inputs, are also outside
  the abstract core.
