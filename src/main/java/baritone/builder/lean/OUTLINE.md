# OUTLINE — a tour of the proof development

[`README.md`](README.md) states *what* is proven and links the theorems. This file is
the tour: what each file contains, how the towers stack, how the validator works, and
where the boundaries are. The truth is always the Lean source — every file's module
docstring is its own local tour, and the section prose in the larger files narrates
each layer as it is built.

## The map

| File | Contents | Java counterpart |
|---|---|---|
| [`Definitions.lean`](Definitions.lean) | the world model: grid, ground, schematic, the plus-shaped gate/sky boxes and the pillar box, player state, columns, slices with their gates | the vocabulary shared by planner, slicer, and validator |
| [`Rules.lean`](Rules.lean) | what a valid plan is — definitions only, no proofs: `Step` (placement physics plus the gate constraint), `Walk`/`Maneuver`/`Escape`/`Climb` (movement), `AccessibleFrom` (the no-strand guard's reachability), `WalkRun` (every teleport maneuver-justified) | `PlanValidator.java` |
| [`RulesLemmas.lean`](RulesLemmas.lean) | small derived facts about the rules (`placed_against_solid`, climb composition, `blocky` closure) and the arithmetic model of the descent guard (`ImprintedWork`, `WorkCell`) | `Navmesh.descentThreat`'s arithmetic |
| [`Strategy.lean`](Strategy.lean) | what a conforming strategy may do next: the delivery shapes, the band flood with peels and leave ranks, the charge ledger, the direct-support reservation, the suspensions, the `Conforming` menu | `SliceManager.java` and `Planner.java`'s serve loop |
| [`Progress.lean`](Progress.lean) | the slice-level tower: any conforming choice preserves the ledger, the menu is never empty, the completion induction, and the slicer (`theSlices`) that computes the strategy's inputs from the schematic — plus decidability of the ledger menu | — |
| [`Interleave.lean`](Interleave.lean) | the block-level tower: `BlockSched`/`BlockConforming`, the per-block chooser with one open span at a time | `Planner.java`'s per-block placement loop |
| [`Braid.lean`](Braid.lean) | the stack-braid tower: `BraidSched`/`BraidConforming`, any number of co-open slices across levels, suspensions and wakes, the reservation, and the end-to-end `braid_buildable_on_foot` / `braid_buildable_from_the_plain` | the planner's slice-granular unlock discipline |
| [`TwoPlane.lean`](TwoPlane.lean) | the three-plane class `BraidSchedE` (anchor / escape plane / delivery plane disentangled) and the headline theorems `progress`, `step_any`, `complete`, `any_menu_safe` | `playerSuperposition` / `escapeY` / the delivery entitlement |
| [`Conformance.lean`](Conformance.lean) | the executable trace validator (a `lake_exe`, unverified code, verified meaning) | consumes `PlanValidator.java`'s trace dumps |
| [`Reflect.lean`](Reflect.lean) | the verified meaning of the validator: renders each checker test as the model proposition it decides, and concludes the physics/menu/burst end theorems from acceptance alone | — |
| [`Thread.lean`](Thread.lean) | the fusion: threads the checker's per-act verdicts into the class invariant at every placement (`replay_braid_thread_of_pass`) and concludes `replay_never_stuck_of_pass` | — |
| [`GuaranteedProgress.lean`](GuaranteedProgress.lean) | the strategy headliners, restated in one page and proved by `exact` from the towers | — |
| [`TraceSoundness.lean`](TraceSoundness.lean) | the trace headliners, restated in one page and proved by `exact` from `Reflect`/`Thread` | — |
| [`AxiomCheck.lean`](AxiomCheck.lean) | prints the axioms under exactly the README-linked theorems | — |
| [`DeepPavedCounterexample.lean`](DeepPavedCounterexample.lean) | finite countermodels that refuted rejected proof directions; its route decisions use `native_decide`, so it is quarantined — imported by nothing on the soundness path | — |
| [`ThreeSplitters/`](ThreeSplitters/) | a separate development: no reachable state forces a 3-way split (Rule C-7), and the deadness-hint wake system never misses a subscribed downgrade | the PLAN §9 scheduler |

## The world model and the rules

`Definitions.lean` fixes the vocabulary: positions, the infinite ground plane below
`y = 0`, the schematic as a finite set of cells, the plus-shaped ten-cell gate box (the
one dependency constraint: a block may not be placed while an unbuilt schematic cell
sits in its gate box), its transposed sky box, and slices — connected same-level
components of the schematic with their gate populations.

`Rules.lean` is the mirror of `PlanValidator.java` and holds definitions only. `Step`
gives the legal events: block placement from a jump or perch stance with support,
headroom, and a built gate box; scaffold placement at the feet under the `addScaffold`
gate; scaffold removal; the descent-only teleport; and `climb`, one navmesh move — the
only ascent over existing terrain. `Walk` is the flat corridor walk (open columns, free
exterior descent), `Maneuver` adds the one terminal drop of the validator's
`descendOntoWork` arrival, `Escape` is openness to the exterior as a path witness, and
`WalkRun` is a run whose every teleport carries its own `Maneuver` — the honest, on-foot
reading of a plan. One deliberate difference from Java: the validator *asserts* openness
at every return and rest, whereas the model never assumes it — escape walks are
constructed, so a `WalkRun` carries its own witnesses.

## The strategy, as a menu

`Strategy.lean` renders `SliceManager.java`: the five delivery shapes (`direct`,
lateral, `gap`/`diag1`/`diag2` with their 1–2 transient pillar cells), the band flood
whose peel and leave ranks order slice service, the charge ledger, the direct-support
reservation (the one non-monotone rule: a dangered ring's reserve must survive until its
drains complete), and the suspensions (`Waiting` on a schematic gate under a pillar
cell, `SealedOn` for slices born over a begun blocker). The strategy itself is a black
box everywhere: no theorem names a build order, only the menu of what may be chosen.

## The towers

Four towers, each an `init`/`progress`/`step`/`complete` quadruple over a richer class:

* **Slice tower** (`Progress.lean`, `buildable_on_foot`): slices served atomically; the
  original order-free guarantee. Its final section proves the ledger menu *decidable*
  (`LedgerStep`, `ReserveFor`) with the decision core proven exact against the flood.
* **Block tower** (`Interleave.lean`): the same guarantee at true mid-fill states — the
  ledger rechecked per block, one open span at a time, the anchored no-strand guard
  (`AccessAll` judged at the literal post-placement state), and the escape certificate
  (`EscapeCert`, the model twin of the planner's maintained escape).
* **Braid tower** (`Braid.lean`): the open span widened to the open *stack* — any number
  of co-open slices across levels under three disciplines Java's slice-granular unlocks
  satisfy exactly (placements at or above every begun slice; a slice never begins over a
  begun slice's columns; a dangered ring's reserve stays in an untouched slice).
  Riders carry their corridors (`ContB`), born-above dependents park as `SealedOn` and
  re-land at their blocker's completion (`unseals` — depth one directly, depth two by
  Java's transient pillar), gap-seeded rings wake at their last drain's completion.
  The driver is the scaffold-free induction `complete_flat`: block steps keep the
  scaffold set verbatim, and the pillar cells of a `gap`/`diag1`/`diag2` fit are
  jump-placed and broken inside the placement's own run (`placeEntryBlock` — which is
  why `PlacedRun` demands `σ'.scaf = σ.scaf`). The end-to-end theorems
  `braid_buildable_on_foot` / `braid_buildable_from_the_plain` sit here.
* **Three-plane class** (`TwoPlane.lean`): the braid class had pinned the escape plane
  to the perch; Java maintains three distinct planes — the anchor `atop`
  (`playerSuperposition`), the retained escape `escY` (`escapeY`, ratcheted at loop
  tops), and the delivery plane `certY` (the entitlement `deliveryPlane`), with
  `atop ≤ escY ≤ certY`. `BraidSchedE` carries all three (`base`, `feetLe`, `escLe`,
  and a `ResidentCert` at the escape plane); `rebase` trades the plane gap for parking
  depth, `progress` re-derives menu non-emptiness at the widened class (the deep branch
  serves the minimum-level slice at the delivery plane), `step_any` proves ANY menu item
  at ANY certified plane preserves the class, and `complete` is the measure induction
  over the two. `any_menu_safe` packages the sentence "you can do anything from the menu
  and maintain all invariants" for the ordinary arm, and
  `GuaranteedProgress.any_retained_choice_safe` packages the retained-altitude arm
  (its step is `BraidSched.stepBlockRetained`, its completability `complete`'s own
  retained branch); `complete_flat_of_complete` re-derives the braid driver's exact
  statement as the diagonal instance, so the widening is conservative.

Two structural theorems worth knowing by name: `block_menu_nonempty` (a conforming
choice's entry block is always a placeable, unbuilt schematic cell) and the wide
`AccessibleFrom` arms of the menu's positional guards, which are executable movement end
to end (`climb_run`/`access_place`/`access_serve_slice`) — the menu contains the Java
planner's reunion-form choices as real walks, not assertions.

## The validator: two passes over a trace

`Conformance.lean` replays the trace corpora the Java `PlanValidator` dumps
(`-Dbuilder.traceDump`). The state is the set of placed cells; finished slices are
derived; every block is judged against the menu at the true built world of that instant.

* **The order pass** reconstructs the ledger — gates, peel eligibility, the
  direct-support reservation, the pillar lock — from the built set at every placement.
  Gates and eligibility persist by `menu_mono`, so their per-block recheck is a
  formality; the reservation is the substantive per-block guarantee.
* **The movement pass** walks every cell of every walk, return corridor, and burst
  against the exact built set, by the same twelve-move repertoire as `Climb`. Each
  placement line carries the planner's feet hint and escape certificate (exit stance,
  flood-open plane, landing corridor, climb), all verified link by link — nothing
  positional rides on Java's word. Three further tests tie the emitted escape to the
  model's invariant: the exit stance walk-connected, the escape plane at or above the
  feet, and flat openness at the delivery plane over the certificate's stance.

**Ingestion normalizes the vertical frame and decides the input contract.**
`parseTrace` translates the trace so the terrain plate's top row lands on the model's
ground row; `Conformance.ingestOk` (run first, inside `replay`) requires a non-empty
terrain at exactly that row with the start standing on it. A trace failing the contract
is *skipped* as an input violation, never passed — which is what lets the end theorems
take acceptance as their only hypothesis.

**Bursts are verified atoms.** A `placePillarBundle` act — raise a committed column,
serve exactly one block, break the column behind — has no scheduler loop-top inside, so
the checker verifies its shape (only that column's residuals, only that one placement,
no movement between the placement and the vanishings) and holds the guard across it,
discharging everything at the closing state. `Reflect.replay_burst_atom_of_pass` reads
the whole act back as ONE `PlacedRun` at the burst's opening state.

**The no-strand guard** (`strandReason`) is the checker mirror of the menu's
`AccessAll` arms: every placement must leave the player — atop the fresh block — with a
climb or a descending return to every owed block, the emitted escape retained only while
its stance stays reachable. Its routes run over the real solid world plus exactly two
entitlement footings, both facts of the planner's real repertoire: owed cells
(build-as-you-climb) and delivery pillars (the gate-clean vertical runs
`scaffoldOnto`/`dependSliceOnScaffold` may erect beneath a stance of owed work, and
nothing more). `conformance --menu <trace> <k>` evaluates the whole menu
counterfactually at an instant; on the pinned reunion test it reports the stranding
placement off the menu *solely* because it strands — the descent invariant, recognized
from the world alone.

## The reflection: what a `pass` means

`Reflect.lean` is where the unverified executable acquires verified meaning. For each
checker test it proves a *rendering* theorem — the boolean's true side implies the model
proposition at the state the replayed run visits (`replay_render` proves the run visits
it) — and composes them into end theorems with acceptance as the only hypothesis:

* `replay_physics_exact_of_pass` — the whole trace is a legal, walk-justified, blocky
  `WalkRun` from the empty world building exactly the schematic;
* `replay_menu_folded_of_pass` — every placement, mid-burst ones included, is a
  `BlockItem` (`BraidConforming ∨ RetainedBlockConforming` — the proven menu's own
  constants) at its act's opening state, at the checker's rendered pending list, window,
  anchor, and delivery plane, paired (`OBraidWrite`) with the checker's own
  window/anchor write for the arm taken;
* `replay_burst_atom_of_pass` / `replay_flat_of_pass` — the burst is one `PlacedRun`,
  and the model's scaffold set is empty at every checker-empty instant: real traces
  live in the scaffold-free class.

`Thread.lean` fuses the per-act verdicts into the class: `replay_braid_thread_of_pass`
proves the full three-plane schedule `BraidSchedE` (plus the parking band) holds at the
perch of every placement — the schedule instantiated at the checker's own tracked data —
and `replay_never_stuck_of_pass` hands that state to `BraidSchedE.complete`: from every
placement of an accepted trace, the rest of the schematic is completable by the proven
strategy.

The statements quantify over the normalized frame; acceptance forces the frame shift to
zero (`oShift_eq_zero`), so the corpus is a genuine witness for the theorems as stated.
Non-vacuity is a standing discipline here: `ingest_model` exhibits a model of the
ingestion contract in the kernel, and the 182,014-trace sweep exhibits acceptance —
recorded as evidence, never assumed as a hypothesis.

## The verification workflow

```sh
alias leanrun='docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$PWD":/work -v /var/tmp/baritone-lean/lake:/work/.lake -w /work builder-lean4'
leanrun lake build                      # every library target
leanrun lake env lean AxiomCheck.lean   # the axiom audit (see README)
# the trace corpus needs its own mount: add -v /path/to/traces:/traces to the docker
# invocation, then
leanrun sh -c "lake build conformance && ./.lake/build/bin/conformance /traces"
```

Operational notes that have bitten before:

* `Conformance` is only a `lean_exe` root, and `Reflect`'s module trace does not record
  it as a dependency. After editing `Conformance.lean`, delete
  `.lake/build/lib/lean/Reflect.olean` (and its `.trace`/`.ilean` siblings) before
  `lake build`, or `Reflect` verifies against a stale `Conformance`.
* A change to `Conformance.lean` invalidates the recorded sweep: re-run the full corpus
  (both corpora, verdict lines byte-compared against the recorded bar) and the tamper
  suite (22 mutated traces/certificates; the 19 tampered ones must fail, the 3 benign
  ones pass) before recording a new pin.
* The python scripts here (`progress_fuzz.py`, `fortress.py`, `static_hthaw_search.py`,
  `mutual_dynamic.py`, `engineered.py`, `dissect_hit.py`) are adversarial searchers that
  found the countermodels (the fortress family that deadlocked the weak charge ledger)
  and stress-tested candidate rules — hypothesis selection only, never trust-chain.

## Boundaries

* **Forward direction only.** `pass ⇒ followed the strategy` is proven; the converse
  (every menu-conforming trace passes) is not. The checker may be stricter than the
  menu; every strictness is at worst a false rejection, surfaced by the corpus staying
  green.
* **The emitter is code, not a theorem.** Lean reasons about the trace file. That the
  Java planner faithfully records what it did is Java's side; the movement pass
  re-derives everything positional from the built world, so a dishonest trace must be a
  physically consistent lie to pass.
* **`BottomSupported`** (every schematic-gateless connected slice rests on the floor
  after terrain normalization) is the input contract of the completion theorems — the
  same check Java's solve-time registration enforces by throwing. Only one seed per
  connected slice is needed, so arbitrarily long overhangs are in scope.
* **Persistent scaffold works** (Java's `addScaffold` slices living across scheduler
  states) are modeled on the trace side — the checker's delivery-pillar footing and the
  burst atom — while the proven completion path is the scaffold-free class with its
  transient in-run pillars. The scaffold-bearing abstract driver (`BraidSched.complete`)
  still carries its menu-nonemptiness premise and is not on the headline path.
* **`DeepPavedCounterexample.lean`** uses `native_decide` (Lean's trusted native
  evaluator) for its finite route regressions; it is imported by nothing on the
  soundness path and enters no theorem the README links.
* **`Frontier.lean`** holds route lemmas from the three-plane campaign that were partly
  absorbed into `TwoPlane.lean`; it is not currently a build target.
