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
| [`Strategy.lean`](Strategy.lean) | what a conforming strategy may do next: the delivery shapes, the band flood with peels and leave ranks, the charge ledger with the strict reach-band leave floor, the suspensions, the `Conforming` menu | `SliceManager.java` and `Planner.java`'s serve loop |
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

The harness has two halves. [`MenuB.lean`](MenuB.lean) is the **verified core,
in the trust chain**: a bounded, decidable mirror of the menu's ledger — the
band flood as an iterated step function proven exact against `FloodReach` in
both directions, the erasure rounds and first-contact ranks proven exact
against `HasPeel`/`HasLeaveRank` (a strict-growth pigeonhole bounds every rank
by the schematic's size, so the bounded search is complete) — ending in two
soundness theorems. `ledgerStepB_sound`: a passing bounded check is a
`LedgerStep` (membership, gates, eligibility, reservation) of the proven menu.
`replayB_sound`: a passing span replay certifies, through `span_linearize`,
every slice's full ledger menu at its own finish — the completion order is a
ledger-conforming sequence. Only the sound direction is claimed; a failing
check claims nothing. The positional fields (shapes below the feet, the guard,
the entry corridors) are the player-position axis PLAN §13 audits separately.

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

Known deltas between the Java and the model — all of them on the
player-position axis — are tracked in PLAN §13.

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
