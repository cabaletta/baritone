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
with a valid plan. The strategy is a black box — nothing anywhere names a build
order — so the theorem covers every planner policy that respects the menu.

Four files, mirroring the Java split:

| File | Contents | Java counterpart |
|---|---|---|
| [`Definitions.lean`](Definitions.lean) | the world model: grid, ground, schematic, the plus-shaped gate/sky boxes, player state, columns, slices | the vocabulary shared by planner, slicer, and validator |
| [`Rules.lean`](Rules.lean) | what a valid plan is: `Step` (placement physics + the gate constraint), `Walk`/`Escape` (movement, openness to the exterior), `WalkRun` (every maneuver walk-justified) | `PlanValidator.java` |
| [`Strategy.lean`](Strategy.lean) | what a conforming strategy may do next: the delivery shapes, the band flood with peels and leave ranks, the charge ledger, the direct-support reservation, the suspensions, the `Conforming` menu | `SliceManager.java` and `Planner.java`'s serve loop |
| [`Progress.lean`](Progress.lean) | every theorem: any conforming choice preserves the ledger, the menu is never empty, the completion induction, and the slicer that computes the strategy's inputs from the schematic | — |

`buildable_on_foot (schematic) (start)` assumes only physical facts: every block
sits at `y ≥ 0` and below the start; every block has a potential support in its
own gate box — ground or another schematic block ("no floating islands"); the
start column is schematic-free. The slices, their structure, every band rank,
and the exterior are computed and proven from the schematic itself. It concludes
in a `WalkRun` ending with the schematic built.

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
`PlanValidator` dumps — every validated plan's per-slice placement spans, the
full check at each slice's first placement, completion at its last, the
reservation (the one non-monotone rule, by `menu_mono`) rechecked for every
open span after every completion.

```sh
# Java side: dump every validated plan (PlannerTest + PlannerFuzzTest)
JAVA_HOME=... ./gradlew test --tests 'baritone.builder.Planner*' \
    '-Dbuilder.traceDump=/path/to/traces'
# Lean side: replay each trace's slice order against the menu
docker run --rm -v "$PWD":/work -v /path/to/traces:/traces builder-lean4 \
    sh -c "lake build conformance && ./.lake/build/bin/conformance /traces"
```

Each placement line carries the Java planner's superposition feet hint and its
escape certificate — the witness chain (reachable exit stance whose plane
floods to the exterior, landing corridor at or below it, climb by walk
connectivity) for the claimed plane — and a block-granular movement pass
verifies every certificate link plus the plan's walks, placements, and return
corridors against the exact built set (partial slices included). The
positional side-conditions are therefore judged at a verified fact of the
built world, and nothing positional rides on Java's word. The corpus replays
with zero failures and no waived classes. PLAN §13 has the history, including
the one deliberate looseness: the checker's serve guard is the
superposition-relaxed form of the proven model's, pending the same relaxation
in the proof.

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
