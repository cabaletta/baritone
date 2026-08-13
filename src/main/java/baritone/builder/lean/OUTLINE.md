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
| [`Rules.lean`](Rules.lean) | what a valid plan is — definitions only, no proofs: `Step` (placement physics plus the gate constraint), `Walk`/`Maneuver`/`Escape`/`Move` (movement), `AccessibleFrom` (the no-strand guard's reachability), `WalkRun` (every return maneuver justified by its own movement witness) | `PlanValidator.java` |
| [`Strategy.lean`](proof/Strategy.lean) | small derived facts about the rules (`placed_against_solid`, move composition and transport) and the arithmetic model of the descent guard (`ImprintedWork`, `WorkCell`); then what a conforming strategy may do next: the delivery shapes, the band flood with peels and leave ranks, the charge ledger, the direct-support reservation, the suspensions, the `Conforming` menu | `SliceManager.java` and `Planner.java`'s serve loop, `Navmesh.descentThreat`'s arithmetic |
| [`Progress.lean`](proof/Progress.lean) | the physical foundation: shapes executed cell by cell, the return maneuver as a real walk, band accessibility, the executed access route, and the slicer (`theSlices`) with its structure proven | — |
| [`Braid.lean`](proof/Braid.lean) | the block-granular vocabulary the tower speaks (`Begun`, the per-block ledger, continuation corridors, the escape certificate), then the stack-braid tower: `BraidSched`/`BraidConforming`, any number of co-open slices across levels, suspensions and wakes, the reservation, and the end-to-end `braid_buildable_on_foot` / `braid_buildable_from_the_plain` | `Planner.java`'s per-block judgments and its slice-granular unlock discipline |
| [`Planes.lean`](proof/Planes.lean) | the three-plane class `BraidSchedE` (anchor / escape plane / delivery plane disentangled) and the headline theorems `progress`, `step_any`, `complete`, `any_menu_safe` | `playerSuperposition` / `escapeY` / the delivery entitlement |
| [`Conformance.lean`](Conformance.lean) | the executable trace validator (a `lean_exe`, unverified code, verified meaning) | consumes `PlanValidator.java`'s trace dumps |
| [`Reflect.lean`](proof/Reflect.lean) | the verified meaning of the validator: renders each checker test as the model proposition it decides, and concludes the physics/menu/burst end theorems from acceptance alone | — |
| [`Composition.lean`](proof/Composition.lean) | the fusion: threads the checker's per-act verdicts into the class invariant at every placement (`replay_braid_thread_of_pass`) and concludes `replay_never_stuck_of_pass` | — |
| [`GuaranteedProgress.lean`](GuaranteedProgress.lean) | the strategy headliners, restated in one page and proved by `exact` from the towers | — |
| [`TraceSoundness.lean`](TraceSoundness.lean) | the trace headliners, restated in one page and proved by `exact` from `Reflect`/`Composition` | — |
| [`AxiomCheck.lean`](AxiomCheck.lean) | prints the axioms under exactly the README-linked theorems | — |
| [`ThreeSplitters/`](ThreeSplitters/) | a separate development: no reachable state forces a 3-way split (Rule C-7), and the deadness-hint wake system never misses a subscribed downgrade | the PLAN §9 scheduler |

## The world model and the rules

`Definitions.lean` fixes the vocabulary: positions, the infinite ground plane below
`y = 0`, the schematic as a finite set of cells, the plus-shaped ten-cell gate box (the
one dependency constraint: a block may not be placed while an unbuilt schematic cell
sits in its gate box), its transposed sky box, and slices — connected same-level
components of the schematic with their gate populations.

`Rules.lean` is the mirror of `PlanValidator.java` and holds definitions only. `Step`
gives the legal events: block placement from a jump or perch stance with support,
headroom, and a built gate box; scaffold placement at the feet under the
`cellGateBoxClear` gate; scaffold removal; the descent-only return maneuver
(`returnManeuver`); and `move`, one navmesh step — the only ascent over existing
terrain. `Walk` is the flat corridor walk (open columns, free
exterior descent), `Maneuver` adds the one terminal drop of the validator's
`descendOntoWork` arrival, `Escape` is openness to the exterior as a path witness, and
`WalkRun` is a run whose every `returnManeuver` carries its own `Maneuver` — the
honest, on-foot reading of a plan. One deliberate difference from Java: the validator *asserts* openness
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

## The tower

Two layers of foundation, then one tower with a widened class on top:

* **The foundation** (`Progress.lean`): every physical leg the tower's steps ride on —
  a shape executed cell by cell from real stances (the block-granular refinement), the
  return maneuver as an actual walk, peel/leave-band accessibility, the executed access
  route (the no-strand guard's `AccessibleFrom` arms as real movement), the
  wait-order's well-foundedness, the conforming class's black-box framing, and the
  slicer (`theSlices`) that computes the strategy's inputs from the schematic with its
  structure proven (`theSlices_*`).
* **The block-granular vocabulary** (the top of `Braid.lean`): what the tower's
  per-block judgments speak — begun slices (`Begun`), the per-block ledger
  (`PeelSoundBlk`), continuation corridors (`Cont`), the escape certificate
  (`EscapeCert`, the model twin of the planner's maintained escape), and the transport
  lemmas for what a single placement cannot disturb.
* **The braid tower** (`Braid.lean`, `init`/`progress`/`step`/`complete_flat`): the open
  *stack* — any number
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
* **Three-plane class** (`Planes.lean`): the braid class had pinned the escape plane
  to the perch; Java maintains three distinct planes — the anchor `atop`
  (`playerSuperposition`), the retained escape `escY` (`escapeY`, ratcheted at loop
  tops), and the delivery plane `certY` (the entitlement `deliveryPlane`), with
  `atop ≤ escY ≤ certY`. `BraidSchedE` carries all three (`base`, `feetLe`, `escLe`,
  and a `ResidentCert` at the escape plane) plus the loop-top accessibility invariant
  `access` — Java's per-instant `descentThreat == null` assert, per owed block over the
  imprintable domain `OwedNow`; `rebase` trades the plane gap for parking
  depth, `progress` re-derives menu non-emptiness at the widened class (the deep branch
  serves the minimum-level slice along the invariant's own route), `step_any` proves ANY menu item
  at ANY certified plane preserves the class, and `complete` is the measure induction
  over the two. `any_menu_safe` packages the sentence "you can do anything from the menu
  and maintain all invariants" for the ordinary arm, and `any_retained_safe` packages
  the retained-altitude arm at ANY window/anchor pair (step
  `BraidSched.stepBlockRetained`, completability `complete`'s own retained branch) —
  `MenuE`'s ∅-window arm and the trace side's checker-rendered pair are both instances
  of it. The widening is conservative: the braid tower's own diagonal (`escY = certY =
  atop`) is contained in the class by construction.

Two structural facts worth knowing by name: `BraidSchedE.progress` (menu non-emptiness
is *along conforming histories* — from arbitrary states the menu can be empty; a
stranded state IS one with an empty menu) and the wide `AccessibleFrom` arms of the
menu's positional guards, which are executable movement end to end
(`move_run`/`access_place`) — the menu contains the Java planner's reunion-form
choices as real walks, not assertions.

## The validator: two passes over a trace

`Conformance.lean` replays the trace corpora the Java `PlanValidator` dumps
(`-Dbuilder.traceDump`). The state is the set of placed cells; finished slices are
derived; every block is judged against the menu at the true built world of that instant.

* **The order pass** reconstructs the ledger — gates, peel eligibility, the
  direct-support reservation, the pillar lock — from the built set at every placement.
  Gates and eligibility are monotone in the built set, so their per-block recheck is a
  formality; the reservation — the one non-monotone rule — is the substantive per-block
  guarantee.
* **The movement pass** walks every cell of every walk, return corridor, and burst
  against the exact built set, by the same twelve-move repertoire as `Move`. Each
  placement line carries the planner's feet hint and escape certificate (exit stance,
  flood-open plane, landing corridor, move), all verified link by link — nothing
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
move or a descending return to every owed block, the emitted escape retained only while
its stance stays reachable. Its routes run over the real solid world plus exactly two
entitlement footings, both facts of the planner's real repertoire: owed cells
(build-as-you-climb) and delivery pillars (the gate-clean vertical runs
`scaffoldOnto` may erect beneath a stance of owed work, and
nothing more). `conformance --menu <trace> <k>` evaluates the whole menu
counterfactually at an instant; on the pinned reunion test it reports the stranding
placement off the menu *solely* because it strands — the descent invariant, recognized
from the world alone.

## The reflection: what a `pass` means

`Reflect.lean` is where the unverified executable acquires verified meaning. For each
checker test it proves a *rendering* theorem — the boolean's true side implies the model
proposition at the state the replayed run visits (`replay_render` proves the run visits
it) — and composes them into end theorems with acceptance as the only hypothesis:

* `replay_physics_exact_of_pass` — the whole trace is a legal, walk-justified
  `WalkRun` from the empty world building exactly the schematic;
* `replay_menu_folded_of_pass` — every placement, mid-burst ones included, is a
  `BlockItem` (`BraidConforming ∨ RetainedBlockConforming` — the proven menu's own
  constants) at its act's opening state, at the checker's rendered pending list, window,
  anchor, and delivery plane, paired (`OBraidWrite`) with the checker's own
  window/anchor write for the arm taken;
* `replay_burst_atom_of_pass` / `replay_flat_of_pass` — the burst is one `PlacedRun`,
  and the model's scaffold set is empty at every checker-empty instant: real traces
  live in the scaffold-free class.

`Composition.lean` fuses the per-act verdicts into the class: `replay_braid_thread_of_pass`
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

The driver replays traces on every core (chunks of 512 spawned as pool tasks, verdicts
printed in file order), so a whole-corpus sweep is minutes, not hours.

### The tamper suite (`diagnostic_traces/`)

The checker's negative tests live in the repo: 24 fixtures under
`diagnostic_traces/tamper/`, each one accepted-trace-shaped with a single targeted
mutation (a moved placement, a forged certificate, a violated reserve, a deleted
unscaffold, a two-cell pillar broken bottom-first — `blindlower`, a break relocated
after a walk — `farbreak`, …). Twenty-one must FAIL — with the exact reasons
byte-pinned — and three are benign controls that must PASS (`baseline`, the untouched
trace; `braidok` and `braidokbase`, legal reorderings that exercise the retained arm).
The whole contract is one file, `diagnostic_traces/expected.txt`:

```sh
leanrun sh -c "./.lake/build/bin/conformance diagnostic_traces/tamper/* \
    | diff - diagnostic_traces/expected.txt"
```

An empty diff is the suite passing: verdicts AND reasons, byte for byte (the summary
line pins the 3 pass / 21 fail split). `expected.txt` is the checker's behavioral twin —
it is re-recorded only in a deliberate checker round, next to the corpus sweep and the
new pin, and a diff outside such a round means the checker's behavior moved when it
should not have.

### The pin, and what a checker change owes

`Conformance.lean` is pinned: `md5sum Conformance.lean` =
`7f6f69f324fb1af78e7cf3531304dfc5`. A change to it is a *checker round* and owes, before
the new md5 is recorded here: the full library rebuild (stale-artifact note below), the
axiom audit, the tamper suite above, and the corpus sweep. The sweep has two forms by
the change's nature. A **verdict-neutral** change (refactor, plumbing) owes the
strongest form: run the pinned binary and the new one over the same trees and
byte-compare the sorted per-trace verdict lines (drop the `== conformance:` summaries,
`sort`, `cmp`). A **semantic tightening** (the checker learns a rule the planner
already obeys — this round's unscaffold reach whitelist, start standability, and the
gap-entombment arm in `fits`) owes instead: regenerate the corpus from the current
planner (`BUILDER_TRACE_DUMP=<dir> ./gradlew cleanTest test --tests PlannerTest --tests
PlannerFuzzTest`), gate the NEW binary at 0 skip / 0 fail over the fresh corpus, run
the PINNED binary over the same fresh corpus for continuity (new traces are
stricter-legal, so it must also be 0 fail), and sweep the old corpora for information
only — their failures measure the historical incidence of the newly-checked bug class
(this round: 26 of 91,004 old traces carry entombed-gap breaks). A fixture or corpus
trace that legitimately moves gets its own explanation next to the new pin. Corpora are
machine-local under `/var/tmp/baritone-traces*`; the current gate corpus is
`/var/tmp/baritone-traces-burst/full` (92,066 traces, from the burst-strict planner —
vacuous walks unemitted, stale pillar commitments retired, `S [S] P U [U]` validated).

Operational notes that have bitten before:

* `Conformance` is only a `lean_exe` root, and `Reflect`'s module trace does not record
  it as a dependency — in fact `Conformance.olean` itself goes stale the same way. After
  editing `Conformance.lean`, delete `.lake/build/lib/lean/Conformance.*` AND
  `.lake/build/lib/lean/Reflect.*` (olean/trace/ilean and their `.hash` stamps), then
  `lake build conformance && lake build`, or `Reflect` verifies against a stale
  `Conformance`.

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
* **Scaffolding is transient by design, on both sides.** The model's pillars live and
  die inside one placement run, and the Java planner executes a committed pillar as one
  atomic bundle (`placePillarBundle`). The checker still verifies scaffolds standing
  *mid-burst* (footing for the guard's moves, the burst-atom shape) — that is exactly
  what makes the burst one act, not a relic of persistent scaffolding.
