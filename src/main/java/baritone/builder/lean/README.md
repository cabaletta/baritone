# Lean proofs for the builder

Machine-checked backing for the builder's planner: one Lake project (Lean 4 +
mathlib), two proof developments. [`AxiomCheck.lean`](AxiomCheck.lean) audits
every headline declaration of both; each reports only mathlib's standard axioms
(`propext`, `Classical.choice`, `Quot.sound`). No `sorry`, no project-specific
axiom: nothing is asserted, everything below the stated inputs is derived.

## Verifying it

```sh
docker build -t builder-lean4 .
docker run --rm -v "$PWD":/work builder-lean4 lake build
docker run --rm -v "$PWD":/work builder-lean4 lake env lean AxiomCheck.lean
```

## The build-order tower

**The guarantee** (`Progress.lean`'s `buildable_on_foot`): any strategy that
draws its next slice from the conforming menu completes any schematic, on foot,
block by block, with a valid plan. The strategy is a black box — nothing anywhere
names a build order — so the theorem covers every planner policy that respects
the menu.

Four files, mirroring the Java split:

| File | Contents | Java counterpart |
|---|---|---|
| [`Definitions.lean`](Definitions.lean) | the world model: grid, ground, schematic, the plus-shaped gate/sky boxes, player state, columns, slices | the vocabulary shared by planner, slicer, and validator |
| [`Rules.lean`](Rules.lean) | what a valid plan is: `Step` (placement physics — atomic slice or single block — plus the gate constraint), `Walk`/`Escape` (movement, openness to the exterior), `WalkRun` (every maneuver walk-justified) | `PlanValidator.java` |
| [`Strategy.lean`](Strategy.lean) | what a conforming strategy may do next: the delivery shapes, the band flood with peels and leave ranks, the charge ledger, the direct-support reservation, the suspensions, the `Conforming` menu | `SliceManager.java` and `Planner.java`'s serve loop |
| [`Progress.lean`](Progress.lean) | every theorem: any conforming choice preserves the ledger, the menu is never empty, the completion induction, and the slicer that computes the strategy's inputs from the schematic | — |

`buildable_on_foot (schematic) (start)` assumes only physical facts: every block
sits at `y ≥ 0` and below the start; every block has a potential support in its
own gate box — ground or another schematic block ("no floating islands"); the
start column is schematic-free. The slices, their structure, every band rank,
and the exterior are computed and proven from the schematic itself. It concludes
in a `WalkRun` ending with the schematic built.

**Block granularity.** The concluded run is `blocky`: every placement in it is a
single block (`Rules.lean`'s `Step.placeBlock`), landed against a solid face below
or beside it (`placed_against_solid`, ground included), from a jump or perch
stance, with every movement between placements walk-justified — the return
maneuver and the navmesh connection are in the theorem's conclusion, not an
execution convention. Under it: `fill_slice`/`ShapeFits.executeBlocks` fill any
served slice cell by cell (each further cell placed from a perch atop an
already-placed neighbour, headroom from the still-unbuilt target's own sky box),
`block_menu_nonempty` gives the block reading of "the menu is never empty" (a
conforming choice's entry block is always a placeable, unbuilt schematic cell),
and `span_access` is the anchored accessibility: the player's position after every
block is forced — atop the block just placed — and the serve guard's reach
guarantee for every other unlocked pending slice rides to every placement inside
the span. The one remaining generalization: the theorem's black box chooses per
slice (execution is per block); a per-block black box — arbitrary interleaving of
open spans, as the checker already validates — is the outstanding induction.

Each file's module docstring is its own tour; the section prose in
[`Progress.lean`](Progress.lean) narrates the proof tower layer by layer.

## The conformance checker

**The ledger menu is decidable.** `Progress.lean`'s final section proves
`Decidable (LedgerStep (extOf schematic) …)` and
`Decidable (ReserveFor (extOf schematic) …)` as honest instances — no side
conditions, the bounding box computed internally from the cells in play — so a
span replay (`replayB`) is a decidable proposition stated wholly in the proven
menu's own vocabulary, and `replayB_sound` certifies, through
`span_linearize`, that a passing replay's completion order is a
ledger-conforming sequence. Under the instances sits a decision core proven
*exact*, not mirrored: the band flood equals `FloodReach` in both directions
(`floodB_sound`/`floodB_complete`), and the bounded rank searches equal
`HasPeel`/`HasLeaveRank` (`peelB`/`leaveB`, complete because a least
first-contact round is at most the band's cell count). The positional fields
(shapes below the feet, the guard, the entry corridors) are the
player-position axis PLAN §13 audits separately.

[`Conformance.lean`](Conformance.lean) is the fast, unverified twin: the same
ledger semantics over hash-set BFS, plus the positional diagnostics the
certificate deliberately omits. It screens the trace corpora the Java
`PlanValidator` dumps and replays them **block by block** — the state is the set
of placed cells, the finished slices are derived, and every block is judged
against the menu at the true built world of that instant. The full positional
serve check runs at each slice's first block; the ledger (gates, eligibility,
the direct-support reservation) is rechecked at *every* block against the
current built-set. Gates and eligibility persist by `menu_mono`, so their
per-block recheck is a formality; the reservation — the one non-monotone rule —
is the substantive per-block guarantee, strictly stronger than the old span
audit's recheck-at-completions.

```sh
# Java side: dump every validated plan (PlannerTest + PlannerFuzzTest)
JAVA_HOME=... ./gradlew test --tests 'baritone.builder.Planner*' \
    '-Dbuilder.traceDump=/path/to/traces'
# Lean side: replay each trace's slice order against the menu
docker run --rm -v "$PWD":/work -v /path/to/traces:/traces builder-lean4 \
    sh -c "lake build conformance && ./.lake/build/bin/conformance /traces"
```

Each placement line carries the Java planner's superposition feet hint, its
escape certificate — the witness chain (reachable exit stance whose plane
floods to the exterior, landing corridor at or below it, climb by walk
connectivity) for the claimed plane — and the maintained escape guarantee
(stance + plane), all verified by a block-granular movement pass against the
exact built set (partial slices included), alongside the plan's walks,
placements, and return corridors. The positional side-conditions are therefore
judged at verified facts of the built world, and nothing positional rides on
Java's word.

The menu also carries the **anchored no-strand guard** (`strandReason`): every
placement must leave the player — atop the fresh block, by the placement's own
physics — with a climb or a descending-return route to every owed block (the
pending, unlocked, unsuspended work minted at or below its unlock instant's
verified plane), the emitted escape retained only while its stance stays
climb-reachable from the new perch. `conformance --menu <trace> <k>` evaluates
the whole menu counterfactually at an instant; on the pinned reunion test at
the all-`X` instant it reports M and S on the menu and B off it *solely*
because placing B strands the player below the owed work — the descent
invariant, recognized from the world alone. PLAN §13 has the history and the
open edges: a small pillar-entry residual in the guard's corpus sweep, and the
proof-side widening of `Conforming`'s guard to `Rules.lean`'s `AccessibleFrom`
(`Climb` + `Escape` chains) — mandatory, since the landing-row `preempt` the
model proves today does not contain Java's own reunion-form choices.

## The 3-splitters proof

[`ThreeSplitters/`](ThreeSplitters/) holds the two guarantees the PLAN §9
scheduler rests on: no reachable state forces a 3-way split (Rule C-7), and the
deadness-hint wake system never misses a subscribed downgrade. Interface:
[`ThreeSplitters/README.md`](ThreeSplitters/README.md); guided tour:
[`ThreeSplitters/OUTLINE.md`](ThreeSplitters/OUTLINE.md).

## The python tools

Adversarial searchers and fuzzers — hypothesis selection only, **never part of
the trust chain**. They found the countermodels (the fortress family that
deadlocked the weak charge ledger) and stress-tested candidate rules before
anything was proved or ported.

| Tool | What it does |
|---|---|
| [`progress_fuzz.py`](progress_fuzz.py) | adversarial rollouts of random conforming strategies over generated schematics |
| [`fortress.py`](fortress.py) | builds and machine-verifies the engineered fortress schematics (the weak-ledger deadlocks) |
| [`static_hthaw_search.py`](static_hthaw_search.py) | enumerates invariant-satisfying built-sets per schematic, hunting frozen minima |
| [`mutual_dynamic.py`](mutual_dynamic.py) | rollouts on the mutual fortress (30/30 weak-ledger deadlocks; 0/30 under the strict floor) |
| [`engineered.py`](engineered.py), [`dissect_hit.py`](dissect_hit.py) | audit runs of hand-built cases; minimize and dissect searcher hits |
