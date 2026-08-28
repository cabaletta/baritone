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
| [`Strategy.lean`](proof/Strategy.lean) | small derived facts about the rules (`placed_against_solid`, move composition and transport) and the arithmetic model of the descent guard (`ImprintedWork` and its `approachY`); then what a conforming strategy may do next: the delivery shapes, the band flood with peels and leave ranks, the charge ledger, the direct-support reservation, the suspensions, the `Conforming` menu | `SliceManager.java` and `Planner.java`'s serve loop, `Navmesh.descentThreat`'s arithmetic |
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
  tops), and the delivery plane `certY` (the entitlement `deliveryPlane`).
  `BraidSchedE` carries all three, but through its actual fields rather than a chain of
  plane inequalities: `base` (the two-plane class at `atop`/`certY`), `feetLe`
  (`σ.feet.y ≤ escY`), `escapeE` (a `ResidentCert` at the escape plane), and `guardTop` —
  the loop-top descent invariant, `GuardTop` (Java's highest-only `descentThreat`) or the
  flat state `σ.feet.y = atop = certY` where it is free. There is deliberately no
  `escY ≤ certY` field. `rebase` trades the plane gap for parking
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

**The no-strand guard** (`strandReasonAny`, over the kernel
`strandReasonAgainstCore`) is the checker mirror of the menu's `AccessAll` arms: every
placement must leave the player — atop the fresh block — with a move or a descending
return to every owed block, the emitted escape retained only while its stance stays
reachable. Its domain has three parts, and keeping them apart is what makes it Java's
row rather than a stricter invention:

* **targets** (`guardOwed`) — the cells the sweep must REACH: the unbuilt cells of the
  live slices that dominate every other live slice (`Data.guardTopSlice`, Java's
  highest-only `descentThreat` domain), and for a begun slice only its minted same-level
  frontier (`begunFrontier`);
* **doors** (`guardOwedAll`) — the cells a descending return may LAND at: every pending
  slice's unbuilt cells, including historical frontier work, because Java deliberately
  returns through the lowest retained work of the selected target's component;
* **handle doors** (`guardHandles`) — the base cell of each live pillar commitment,
  a door but never a target: it is not a schematic cell, and Java reaches it as the low
  door of a committed column's component.

Judging every door as a target too is a real behavioural difference, not a formality —
it rejects 174 of 92,067 legitimate planner traces. Its routes run over the real solid world plus exactly two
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

The checker's negative tests live in the repo: 31 fixtures under
`diagnostic_traces/tamper/`, each one accepted-trace-shaped with a single targeted
mutation (a moved placement, a forged certificate, a violated reserve, a deleted
unscaffold, a two-cell pillar broken bottom-first — `blindlower`, a break relocated
after a walk — `farbreak`, a certificate claiming a jump bonus at a cell the plan never
fills — `certjumpbonus`/`certjumpmaneuver`, a bundle that jump-places its own block and
so cannot reach its column's base again — `jumpserve`, a bundle serving a real block of
the wrong slice — `burstwrongblock`, …). Twenty-eight must FAIL — with the exact reasons
byte-pinned — and three are benign controls that must PASS (`baseline`, the untouched
trace; `braidok` and `braidokbase`, legal reorderings that exercise the retained arm).
The whole contract is one file, `diagnostic_traces/expected.txt`:

```sh
leanrun sh -c "./.lake/build/bin/conformance diagnostic_traces/tamper/* \
    | diff - diagnostic_traces/expected.txt"
```

An empty diff is the suite passing: verdicts AND reasons, byte for byte (the summary
line pins the 3 pass / 28 fail split). `expected.txt` is the checker's behavioral twin —
it is re-recorded only in a deliberate checker round, next to the corpus sweep and the
new pin, and a diff outside such a round means the checker's behavior moved when it
should not have.

### The pin, and what a checker change owes

`Conformance.lean` is pinned: `md5sum Conformance.lean` =
`21dcfa4b56a7f033756d53b8b5d4be27` (the ValidatorRun ambient row plus the frozen-abandon
note; previous pins `f71548625e8391193ba250776cf901f8` (burstShapeOk),
`ffe07a3552e7508562f609887a582431` (retained-reunion), `1ccec2ca36a9e220eee0e784fdd2a4fe`,
`05e8266737455b0fb0e7880ddb22c518`, `dccb3e7cd3c37f4a4b25b3f8d095410f`).

**Pin update (2026-08-28)**: two checker edits rode the day's rounds. The ValidatorRun
upgrade added the scaffold-perch ambient row (`9fd497c1…`) — `movementReplay` now floods
`flatEscapes` at the perch of every `PLACE_SCAFFOLD_AT`, the PlanValidator assert the
`AmbientRun` reflection owes — a reject-only semantic tightening; the frozen-abandon fix
then landed a comment-only note (`21dcfa4b…`, binary-equivalent: the order pass derives
`frozen` from the built world, so the Java-side restore change needed no checker mirror).
Gates, run against the `9fd497c1`-built binary the comment edit shares: full library
rebuild sorry-free; axiom audit — every printed theorem exactly
`[propext, Classical.choice, Quot.sound]`; the 31-fixture tamper suite byte-clean (the
new row moves no message); the 273,740-trace audit corpus AND the 273,740-trace corpus
regenerated from the current planner (`/var/tmp/baritone-traces-audit2`) both at
0 skip / 0 fail; and the 1,154-trace PlannerTest dump under the frozen-abandon fix — the
first traces ever to exercise an abandoned-into-freeze schedule
(`theBurstsOwnServeCanFreezeTheSiblingItAbandons`, three runs) — all pass.

**Pin reconciliation (2026-08-27)**: the burstShapeOk round landed at `f7154862…` without
recording its pin. Its corpus gate is discharged by the 2026-08-25 trust-chain audit's
fresh sweep — 273,740 traces (the 92,068 canonical corpus plus a 200k-trace 60k-seed
audit corpus at `/var/tmp/baritone-traces-audit`), 273,740 pass / 0 skip / 0 fail through
this exact binary. Its fixture debt — eight re-recorded `expected.txt` rows left with no
negative tamper fixture — is discharged below.

**The grammar gate's shadow, and the fixtures owed to it (2026-08-27).** `burstShapeOk` is
a PRE-pass: `replay` runs it before `replayInFrame`, so a corruption that breaks the
`S [S] P U [U]` grammar never reaches the movement or the order pass. That is what
re-recorded those eight rows — `deletedU`, `farbreak`, `floorless`, `truncated`,
`twoplace`, `twoplacefeet`, `walkafterserve` and `wrongtarget` are every one of them a
SHAPE corruption, so the gate is now their first failure and they still test exactly what
they were built to test. What lost coverage is the five deeper rows they used to reach on
the way. Three of those are still reachable with the grammar intact, and each now has a
fixture — all three single-line rewrites of `baseline`, none of which moves any other
fixture's message:

- `certstance`: the first placement's direct certificate cites a floating stance —
  `cert: claimed stance (9,2,7) not standable` (was `deletedU`'s row).
- `jumpserve`: the two-cell burst at `(9,2,7)`/`(9,3,7)` serves by jump-placing at its own
  perch instead of the block beside it, which puts the player two above the column top and
  its base three below the feet — `unscaffolding (9,1,7) out of reach from (9,4,7)`. The
  break whitelist reaches one below the feet beside the player, two below in a side
  column, and the feet's own floor by sneaking; never three (was `farbreak`/`floorless`/
  `twoplacefeet`'s row).
- `burstwrongblock`: from the same perch, the burst on `(7,5,7)` serves `(8,5,7)` — a real
  schematic block of another slice — instead of its column's target `(7,5,6)`:
  `block (8,4,7) is placed mid-burst but is not (7,4,6), the target the burst's own pillar
  column was committed for`. The trace stops at the atom's close so the movement pass stays
  clean, and the shape row fires ahead of every schematic and ledger question, which is the
  point of asking it first (was `wrongtarget`'s row).

The other two rows are UNREACHABLE while the gate stands, and no fixture is owed. A `W` or
an `R` inside an atom is a physical step to the grammar (`burstKind` erases only the
synchronous `K`/`A` records), so walk-after-serve and maneuver-after-serve are rejected one
pass earlier; their negative tests live in the kernel and are stronger than a fixture,
`burstShapeOk_rejects_walk_in_burst` and `burstShapeOk_rejects_return_in_burst`, both `rfl`
on exactly those step lists. The same argument retires the second-placement row (`S P P U`
matches no atom). And leaves-scaffolding-standing — the movement tail and the order tail
both — cannot happen either: an atom carries as many `U`s as `S`s, `scaffold into solid`
forbids raising a cell that already stands, and a `U` must name a standing cell, so every
atom ends with the scaffold set empty and nothing survives to the tail; a stray `U` between
atoms dies at `no standing scaffold of ours` (`bogus`'s row).

Evidence, not just argument: a 435-mutant single-edit sweep of `baseline` — every step line
deleted, duplicated, and swapped with its successor, plus every prefix truncation — through
the pinned binary reaches 20 distinct rows, among them wrong-burst-target six times (by
deleting the `A 8 5 7` abandon record or duplicating a `K`, so the burst's opening cell
selects the other commitment sharing that cell) and `cert: claimed stance not standable`
twice, and reaches walk-after-serve, second-placement, out-of-reach and leaves-standing
ZERO times. 77 mutants still PASS, and every one is a legal plan for the same schematic:
deleting a walk passes for exactly the 17 self-walks `dumpTrace` emits after a placement
and for none of the 8 real moves (every real move is load-bearing), duplicating any walk
passes at all 25 (a walk to where you already stand is legal), and the rest are bookkeeping
reorderings — a duplicated `A`, a `K` whose column is never raised, adjacent `K`/`A`/`U`/`W`
records swapped, and one `P`/`K` swap whose commitment passes the pillar menu at the
pre-placement world too.

This round is fixtures only: `Conformance.lean` is byte-identical (`f7154862…` stands, no
corpus regeneration owed), and `expected.txt` grows by exactly the three new rows and its
summary line.

**The retained-reunion round (2026-08-20)**: a minimized black-box schedule exposed one
missing checker door after `(4,4,7)`. Java descended through retained earlier-frontier
work at `(3,5,4)`, then walked within the target component; `AccessibleFrom` already
models exactly that route, but `guardOwedAll` had discarded the door once it was no
longer the begun slice's current frontier. The executable population now contains every
unbuilt cell of every pending slice. This does not believe those cells are reachable:
`strandReasonAgainstCore` still admits each one only after proving its standable exterior
corridor and both movement legs. The exact rejected trace now passes. The combined corpus
is 92,068 pass / 0 skip / 0 fail (16,423 interleaved, 9,331 retained), and the 28-case
tamper suite remains 3 benign pass / 25 corruptions fail. No production Java planner code
or pinned order changed.

**The previous jump-bonus round (2026-08-20)**: `checkCert` used to READ the certificate's `j` flag
and allow the claimed feet to sit one plane above the cited stance without ever testing
that the bonus was earned — its own docstring promised the test that was not there. Java
earns it exactly at `w.equals(owedTop.blockPos)` (`Planner.java:1076,1090`), the jump-place
stance of owed work. Demonstrated live: the `baseline` fixture with one line rewritten from
`P 9 1 7 2 8 2 7 2 1 8 2 7 0` to `… 3 … 1` — a bonus claimed at `(8,2,7)`, which the plan
never fills — PASSED the old pin. The inflated plane feeds `deliveryPlane` and is exported
as `certY` into `accepted_trace_on_the_menu`, where a higher plane makes the delivery
obligations strictly easier, so the lie bought exactly one plane per placement.

The fix threads `fillableOf` — the schematic plus every committed pillar column's cells,
which is precisely the two things `owedTop.blockPos` can be (`Work.java:54,64`: a schematic
block, or a pillar-bundle handle whose `blockPos` is the column's BASE cell) — into
`checkCert`, and admits `j` (and the maneuver arm's `cf`) only at a fillable cell that is
not already solid. `Reflect.mbody` takes the same set as a parameter so the transcription
still calls the identical function; that widens `accepted_trace_builds_the_schematic`'s
`MReplay` conjunct by one argument and changes nothing else in any statement.

**Gates**: corpus 92,067 pass / 0 skip / 0 fail with the identical 16,423 interleaved and
9,330 retained split — the check costs no legitimate trace. Both pillar-handle and
schematic jump-places occur for real; a schematic-only `fillableOf` rejected the `baseline`
fixture at `(9,2,7)`, a committed pillar cell (`K 9 3 8 diag2 1 2 9 2 7 9 3 7`), which is
what forced the union. Two new fixtures pin the two arms: `certjumpbonus` (direct) and
`certjumpmaneuver` (maneuver).

**The residual hole in `fillableOf`, demonstrated and measured (2026-08-27) — DECLARED, NOT
YET CLOSED.** `fillableOf` folds the WHOLE trace: every cell of every `K` record the trace
ever carries, no matter where that record sits. The set is therefore NOT CAUSAL, and a
certificate can claim its jump bonus at a cell whose column is committed later (or already
abandoned) — a cell Java cannot have earned it at, because at that instant no `Work` has
that `blockPos`. Demonstrated the same way the closed hole was, one ring out: in `baseline`,
rewriting line 152 from `P 9 1 6 2 9 2 7 2 1 9 2 7 0` to `P 9 1 6 3 9 2 7 2 1 9 2 7 1` (feet
hint 2 → 3, `j` 0 → 1) PASSES the pinned binary. The cited stance `(9,2,7)` is no schematic
cell, and its column is committed TEN LINES LATER (`K 9 3 8 diag2 1 2 9 2 7 9 3 7`, line
162), so the bonus is unearned and buys exactly the plane of `certY` the closed hole bought.
Sweeping that family over `baseline` — every direct certificate with `j = 0` against every
recorded pillar cell, 255 mutants — accepts 28, of which 8 cite a cell no commitment live at
that instant owns (the other 20 cite a live column's base, where the finer question, whether
that handle was Java's `owedTop`, the probe does not ask).

Its INCIDENCE IS ZERO, which is both why closing it can wait for a deliberate checker round
and why it will cost no legitimate trace. An out-of-checker probe (Python over the raw
traces, so the pinned binary is untouched) read every `j`/`bj`/`cf` claim in 365,807 accepted
traces — the 92,067 canonical corpus and the 273,740-trace audit corpus, 3,545,252 claims —
and found NOT ONE whose cited cell falls outside the causal set: an unbuilt schematic block,
or the base cell of a column committed and not yet abandoned at that moment. The fix is to
make the set live — the movement pass already walks the `K`/`A` records in its own step
stream, so it can carry `schem ∪ liveBases` and drop the static fold — and that is a checker
round (new pin, corpus regeneration, `expected.txt` re-record) plus a reflection round
(`Reflect.mbody` takes `fillableOf t` as a fixed parameter today; a live set has to be
threaded through the certificate lemmas), not a documentation fix.

**DEBT owed by this round.** Closing the certificate hole moved two fixtures' first failure
upstream, and the rows they used to exercise now have NO negative test:
`deliveryguardraised` used to reach the no-strand row (`… STRANDS the player: owed block
(2,5,2) is unreachable …`) and `certdeliveryplane` the delivery-plane flat-openness row;
both now stop at `cert: jump bonus …`. This is not repairable by editing those certificates
— a probe over every stance in the world found no standable, fillable cell that legitimately
certifies the raised plane, which is exactly why the fixture had to forge it. A search over
400 corpus traces with adjacent placements swapped also failed to reach the strand row (all
400 are caught by a movement row first). The no-strand row is what `accepted_step_guard`
lifts into Lean, so it should not stay untested: a fixture reaching it needs a trace that is
physically valid but schedule-invalid, built deliberately rather than by mutation. **The guard-top round**: the no-strand row gained
its domain split — `Data.guardTopSlice` (a target slice must dominate every live pending
slice, Java's highest-only `descentThreat` domain), `guardOwed` (targets; a begun slice
contributes only its minted `begunFrontier`), `guardOwedAll` (doors: every live slice's
unbuilt cells), `guardHandles`/`guardPillarHeld` (live pillar-base cells, doors only),
`guardPillar` (the handle groups), all read by `strandReasonAgainstCore` — plus the
`strandReasonAny` entry point. The two dead kernels `strandReason` and
`strandReasonAgainst` are DELETED (78 lines nothing called; keeping a near-duplicate of
the live kernel is how the split gets silently collapsed). A semantic tightening: the
corpus was regenerated from the current planner
(`/var/tmp/baritone-traces-guardtop/full`, 92,067 traces), the new binary gates at
0 skip / 0 fail, and the pinned `dccb3e7c` binary passes the same fresh corpus
(92,067 / 0 fail — continuity in the plain form, since the row adds no trace format).
The informational sweep of the previous corpus (`-nullwindow`) is also 92,067 / 0 fail:
the newly-checked discipline has ZERO historical incidence, which is the strongest form
of "the checker learned a rule the planner already obeyed".
Tamper suite: 26 fixtures, 3 pass / 23 fail, unchanged split; exactly ONE message moves
(`deliveryguard-raised`, whose tampered placement is now caught by the no-strand row
before the delivery-guard row), and `expected.txt` is re-recorded for it. Binary stored
at `/var/tmp/baritone-lean/conformance-pin-05e82667`. Reflection: `strandReasonAny_sound`
(`proof/Reflect.lean`) lifts a `none` verdict with the landing set as a PARAMETER —
doors enter by `hdoorO`/`hdoorC`, a handle by the `canStand` the row already demands of
it — which is what lets `GuardTop` quantify its reunion door over `ReturnNow` (unbuilt,
nonnegative) rather than `OwedNow`. **Do not judge doors as targets to simplify the
lift**: `strandReason (owedAll ++ handles)` rejects 174 of the 92,067 legitimate traces.

**The null-window round** (previous pin) (owner-ruled: the
maneuver→placement window carries NO escape guarantee — the old `escapeY = arrival.y + 1`
was anticipatory, a post-placement feet plane, never a pre-placement escape): Planner
carries `escapeStance = null` in the window (guard and veto run on connectivity alone —
probed behaviorally identical at 104,017 window tops and 103,157 window vetoes, zero
divergences); emitted rows carry the absent quadruple `es = (0,-1,0), ey = -1`; the
checker gained `absentEscape` (recognized before any test, shift-invariant in
`shiftStep`), `checkEscape` tightened to FLAT (`ey = es.y` — the `es.y + 1` arm died),
and `checkCert` rejects a maneuver cert's `bj`. This is a semantic tightening PLUS a
format extension: the corpus was regenerated (`/var/tmp/baritone-traces-nullwindow/full`,
92,067 traces — flat rows 4,086,322, absent rows 104,653, jump rows ZERO), the new
binary gates at 0 skip / 0 fail, and the pinned-binary continuity leg holds in the
format-change form: the old binary passes every fresh trace WITHOUT absent rows and
fails exactly the 37,626 with them (the recorded deviation); the old corpus sweeps at
37,611 informational failures (the historical incidence of anticipatory rows). Tamper
suite: 26 fixtures, 3 pass / 23 fail — 18 fixtures' anticipatory quadruples transformed
to the absent form (checker-input surgery, mutations preserved), `escapeaboveefeet` and
`escapeunreachableburst` re-shaped onto their own arms in flat form, and two NEW
fixtures pin the new rules (`anticipatory`: a smuggled jump row; `certanticipatory`: a
`bj = 1` maneuver cert). Binary stored at `/var/tmp/baritone-lean/conformance-pin-dccb3e7c`.
Reflection cost: ONE lemma (`checkEscape_parts` — now `absentEscape ∨` the four flat
facts). NOTE (REV 6.4): `ResidentCert`'s `certY ≤ e.y + 1` slack is NOT this seam's
mirror anymore — it is the model claiming less than the checker verifies (sound); see
the design doc's REV 6.4 for why it must not be naively tightened.

A change to it is a *checker round* and owes, before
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
`/var/tmp/baritone-traces-guardtop/full` (92,067 traces, from the current planner —
the `begunAt` commitment check live, and never firing across the suites).

**Declared round in flight (the pillar-handle access row).** `strandReason` gains a
second, slice-granular domain beside the untouched `imprintable` one: the pending
slices that pass every `owedReady` conjunct EXCEPT `pillarLocked` and whose unbuilt
cells are all non-imprintable — Java's committed pillar slices, whose minted handle
(`Work(base, served)`, jump stance = the base cell, `approachOf` = base.y + 1,
`Navmesh.java:669/914/954`) is what `descentThreat` actually protects for them. The row
demands, per such slice, some unbuilt block with a pillar-form fit (`fits`, gap arm
included) whose base cell passes the handle-shaped access test (move-reachable, a
reunion landing, the approach corridor at base.y + 1 in the base's own column, or the
flat leap at base.y) — the model mirror is `Rules.lean`'s `HandleAccessibleFrom` and the
`BraidSchedE.pillarAccess` field discharging the pillar-form route at
`proof/Planes.lean`. Probe evidence: 8,291,906 loop-top instants, 1,706,959
minted-handle judgments, 100.0000% on the arithmetic arms and on the dichotomy
(unlocked all-buried slices do not exist; committed ones show as locked). This is a
semantic tightening: it owes the 0-fail gate over the burst corpus, the informational
sweep of the old corpora, one new tamper FAIL fixture (`strandpillar`, moving the split
to 22 fail / 3 pass), the re-recorded `expected.txt`, and the new pin here when it
lands. `fits`/`gapBreakable` also move from `Wld` to a bare `schem` parameter
(verdict-neutral plumbing, covered by the same round).

Landed at pin `705b5162` (2026-08-13). The gate: burst corpus 92,066 / 0 skip / 0 fail
through the new binary with the row live; old corpora carry ZERO incidence of the new
failure class (`baritone-traces` and `-regen` show exactly their 26 known sightline
fails each, `-unscaffold` is clean), so the row — like Claim H predicted — checks a
discipline Java always maintained. The prior 26 fixtures round-trip byte-identical.
The row's domain is NOT vacuous: 371 of the first 800 fuzz traces (and 5 of 60 drawn)
carry a judged pillar group at some discharge instant (instrumented count; most
committed spans are excused by `Waiting` — the staged split — or `bornAbove`, on both
sides identically). Model side landed with it: `HandleAccessibleFrom` (Rules.lean), the
`BraidSchedE.pillarAccess` field + `PillarAccess` (proof/Planes.lean), the
`handle_place` executor (proof/Progress.lean), and the pillar-form route at
`progress_park_noperch_top` DISCHARGED — `menu_nonempty` is axiom-clean as of this
round. The two remaining sorries are `access_landing` and its new twin
`pillar_landing` (both ESCALATION(item-guard), proof/Planes.lean), the landing
re-establishment owed by the item-guard round. Pinned binaries for byte-compare live at
`/var/tmp/baritone-lean/conformance-pin-{7f6f69f3,705b5162}`.

**The `strandpillar` FAIL fixture is UNCONSTRUCTIBLE — first empirically absent, then
provably absent; ruled 2026-08-13, no fixture owed.** The empirical half: an exhaustive
tamper campaign over the domain-carrying traces — 30,532 reorder mutants (every
single-act deletion and move, every contiguous-group move up to 9 acts, burst delays
over 43 drawn tests besides) plus six batch rounds of escape-guarantee re-aiming (the
`escape*` fixtures' field class) — produced ZERO traces whose first failure is the
pillar row: 99.7% die in the movement pass (the per-act certificates re-verify against
the tampered world), and the repaired remainder either become legal plans or die on
serve checks. The provable half came from the purpose-built follow-up (a committed
floater sealed behind a three-course ring, with an interior reunion tower — a drawn
world the planner solves outright, traced and tampered through both binaries): three
independent shields make a trace whose first failure is the row, and which the pinned
binary passes, impossible rather than merely unvisited.

* **The ambient⟺corridor identity.** Every placement's open-to-the-outside check (both
  binaries; witnessed as `MOVEMENT: ambiently stuck ... cannot walk flat out of the
  schematic bounds` on the engineered tamper) reads the player's post-placement plane —
  and a burst's first scaffold stands the player in the base's own column at
  base.y + 1, the exact two-row flood the row's corridor arm reads. Floods only shrink
  as blocks land, so a movement-legal burst anywhere later implies the corridor arm was
  alive at every earlier discharge; a passing trace must eventually serve the committed
  slice, so the row can never fire first on it.
* **Peel eligibility.** Dropping the burst instead of delaying it dies earlier still:
  the first seal serve is rejected `OFF-MENU ... not peel-eligible (deeper pending
  charge)`, identically on both binaries, so the enclosure can never be legally
  completed while the commitment pends. The one escape (the deleted proximity edge,
  `enclosedPillar`'s D) forces the base atop the ring — which reopens the first shield.
* **`bornAbove` and the gate box.** The alternate setups (fit-transient,
  terrain-supported, roof-capped) close on verified mechanisms: `bornAbove` excludes
  exactly `lvl + 1 > feetHint` at the deciding sweep (the precedent's decider carries
  hint 4 at lvl 3 and escapes; the engineered worlds' deciders carry 3 and show a zero
  domain count), `gateBoxBelow` is the plus-dilated footprint one and two down so every
  diagonal support is already a gate provider (unlocked-early-but-unfitting is
  contradictory), gap keeps its terrain exception through `gapBreakable`, and
  `exitPlane` cannot be capped (the sky plane is flood-open above any roof).

**What pins the row against regression, then.** Under first-failure semantics its
rejection power is shadowed by movement, eligibility and `bornAbove`; its value is
proof-carrying conservatism for the P3 reflection, and that reflection theorem is the
row's real regression pin — a vacuously-true row could not supply the
`HandleAccessibleFrom` witnesses the reflection derives — together with the instrumented
nonempty-domain count above (371 of 800 fuzz, 5 of 60 drawn) pinning non-vacuity, and
the corpus gate. A both-binaries-FAIL message-contrast fixture was considered and
rejected: it pins nothing the shields leave reachable. The split stays 3 pass /
21 fail and `expected.txt` is untouched.

**The `frozen` re-render to Java's slice-granular form (2026-08-18, pin
`705b5162` → `1d14749e`).** `Data.frozen` previously used the all-unbuilt-CELLS form: a
candidate is frozen when ALL of a dangered unseeded ring's unbuilt direct supports lie
inside it. Java's `SliceManager.reserveFrozen` (:936-948) is SLICE-granular: the
candidate must be WHOLLY UNSTARTED and be the ring's LAST UNSTARTED direct gate — begun
owners' unbuilt cells do not defeat the freeze ("a started slice is committed, its
blocks will complete"), and `blockPlaced` actively re-locks the survivor at the
`unstartedDirectGates → 1` transition. The cell form under-rendered exactly there: a
survivor owner is Java-frozen but was not checker-frozen while the just-begun sibling's
witness cell survived. Probed before the change (full suite, 8,110,440 loop tops,
416,797 ring-candidate judgments): agree-frozen 258,883, agree-unfrozen 157,874,
**JAVA-only 40, CELL-only 0** — a pure strengthening of suspension, and all 40 sit at
the top-sibling landing shape that the guard-filter round's `hsepT` discharge consumes.
The change is verdict-neutral where it counts: the burst corpus (92,066) sweeps
**byte-identical** to the pinned `705b5162` binary (stronger than the 0-fail gate);
the tamper suite moves exactly ONE fixture's message — `reserveburst`, FAIL under both
binaries, first failure relocating from the reserveOk row to the frozen row
("target slice 3 is reserve-frozen") — `expected.txt` re-recorded for those lines only,
the split stays 3 pass / 21 fail. The model's `Frozen` (proof/Strategy.lean) mirrors
the new form in the same round (`frozen_sound`/`frozen_complete` re-proven against
matched forms), `begun_not_frozen` becomes definitional, and the strengthened untouched
reserve ("a sole unbegun owner is suspended, or a second unbegun owner exists" — probed
exact, `soleUnlocked = 0/258,923`) becomes a theorem instead of a class field. Pinned
binary stored at `/var/tmp/baritone-lean/conformance-pin-1d14749e`. The same round
adds the ledger's own reserve-frozen row (`block … of slice … is reserve-frozen`): Java
refuses to serve a `reserveFrozen` slice outright, and under the slice-granular form
`reserveOk` no longer implies `¬ frozen` (the outside gate may be begun-owned), so the
old reflection theorem `reserveOk_not_frozen` became false and was DELETED — the item's
`nf` field now reads the new row through `frozen_complete`, negated. The row is gated
identically: tamper suite byte-clean against the re-recorded `expected.txt`, burst
corpus byte-identical (Java never serves a frozen slice — the calibration probe's
`reserveFrozen ≡ clause` at 0/416,797 is why the row can never fire on a real trace).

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

## The guard-field round (2026-08-18/19: the REV 5.10–5.15b arc, landed)

The two ∀-per-work access fields (`BraidSchedE.access`/`pillarAccess`) and their two
designed placeholder sorries (`access_landing`/`pillar_landing`) are GONE, replaced by
the honest render of Java's loop-top guard:

* **The field** is `guardTop : GuardTop … σ ∨ (σ.feet.y = atop ∧ atop = certY)` — the
  highest-only guard (`Navmesh.descentThreat`'s domain; the ∀-forms are FALSE in Java's
  own states, 27,267/8.3M), owed exactly where the schedule is DEEP (the retained band);
  every ordinary landing re-establishes it through the free diagonal disjunct.
* **The dispatch** serves the guard's own top, routed by the guard's own arm
  (`access_place`/`handle_place`); `braid_min_serve` is deleted; liveness, eligibility
  (`not_held_iff_elig`) and the pick-free reserve witness (`reserve_sep_of_live` — the
  slice-granular freeze read backwards) come from the field. `menu_nonempty` is CLEAN.
* **The landing guard is a THEOREM at top serves** (`guard_top_landing`, cap-free: the
  `+2` wake taxonomy — gates/seal/wait/held flips — armed by `perch_arm`/`walk_arm`/
  `seed_arm`, `+3` refuted internally; `menu_guarded_of_top` is the named clean record).
  Probed to 100.0000% before landing (the `TS_*` census family, summaries
  `4d9bc42a`/`2f0ff0ca`/`3abaa046`/`5da28016` in /var/tmp/probe-results).
* **BOTH former debts are discharged; the sorry census is ZERO** (2026-08-19). The two
  halves closed in opposite ways, and the asymmetry is the point:
  1. The class side's `retained_top_arm` is GONE — not proved, DISSOLVED. Java does not
     maintain the retained top's arm as a class invariant; it computes the guard
     speculatively before offering the block (`imagineDescentThreatIfPlacedAt`). So the
     model renders that filter instead of inventing an invariant for it: `LandingGuard`
     (`proof/Planes.lean`) is `GuardTop` at the literal landing world, the retained
     item's step (`BraidSchedE.step_retained_guarded`) takes it as a hypothesis, and
     `any_retained_choice_safe` carries it to the README. The ordinary arm still PROVES
     its own guard (`guard_top_landing`/`menu_guarded_of_top`), and the driver — which
     never takes the retained arm — needs no such hypothesis, so
     `strategy_completes_any_schematic` stays unconditional.
  2. The trace side's `accepted_step_guard` (`proof/Composition.lean`) is now a THEOREM:
     the checker's no-strand row lifted by `Reflect.strandReasonAny_sound` into
     `AccessibleFrom`/`HandleAccessibleFrom` at the landing, with `htopOf` transporting
     the model's level-maximality into `guardTopSlice`, `hfrontOf` a built side
     neighbour into `begunFrontier`, and the door lemmas entering the checker's landing
     set into `ReturnNow`.
* **Axiom profile: 11/11 clean.** Every README-linked theorem — `menu_nonempty`,
  `any_menu_choice_safe`, `any_retained_choice_safe`, `any_strategy_choice_safe`,
  `strategy_completes_any_schematic`, and all three `accepted_trace_*` — depends on
  exactly `[propext, Classical.choice, Quot.sound]`. `strategy_completes_any_schematic`
  is byte-identical to HEAD.
* `MenuE`'s ordinary arm records the progress proof's emission datum (perch-plane cert or
  top-dominance); `StrategyItem` turns that into the static-flat-or-landing-guard evidence
  the universal safety theorem consumes.

Design record: `design-guard-filtered.md` REV 5.10–6.5 (the coordinator's rulings, the
probe evidence, the null-window migration, and the two debts' exact statements) in the
session scratchpad.

## The actual two-tier menu (2026-08-20, landed)

`MenuG` now existentially packages `StrategyItem`, the exact guarded two-tier predicate:

* the ordinary arm is `BraidConforming` plus either a perch-plane certificate or the
  literal post-landing `LandingGuard`;
* the retained arm is `RetainedBlockConforming` at the maintained anchor plus that same
  `LandingGuard`.

`BraidSchedE.progress_guarded` proves this menu nonempty by constructing an ordinary
witness. That fact does not delete the retained arm: Java's reach-down selections inhabit
it, and `BraidSchedE.any_strategy_item_safe` dispatches both arms to their preservation
proofs. On the trace side, `StrategyStep` packages the exact selected `StrategyItem` with
the parked successor schedule. `accepted_trace_on_the_menu` proves every accepted Java
placement is such a step; the old raw `BlockItem` decomposition remains available as
`accepted_trace_structural_item`, but is no longer the headline refinement claim.

`retained_menu_arm_absurd` remains a useful local fact about the older dominance-bearing
`MenuE` retained shape: dominance and `heldAbove` cannot coexist. It no longer licenses
calling the actual strategy single-armed, because `StrategyItem` correctly uses the
candidate's landing guard rather than requiring dominance of retained choices.

## The eye-level (+2) unlock, settled (2026-08-20)

The earlier census — "93 of 1,132,353 unlocks are eye-level (+2 above the placement), all
inside pillar bursts" — was an instrument artifact, and the +2 unlock is a modelled feature
rather than a Java bug. Both halves are machine-checked over a 4,000-seed `PlannerFuzzTest`
run (387,934 unlock events, 304,694 of them at a placement).

* **The instrument.** The live-transition probe read a slice's menu presence at the END of
  the admit batch, and `SliceManager.pillarCommitted` sets `slice.unlocked = false` the
  moment the planner commits a pillar to a freshly unlocked slice. A +2 unlock is exactly
  the shape that needs a pillar (below), so almost every one of them was pillared inside
  the same batch and read as never having woken. Both instruments in ONE binary: 23,654
  unlock events at +2 versus 13 live transitions. The `builder.unlockAudit` census was
  separately mis-attributed (its admit sites for `pillarLanded` and the
  `pillarCommitted` shed were charged to a stale placement — the phantom delta 3/4/5
  rows); it is deleted. With attribution fixed and the bound checked by throw, **no
  unlock is ever more than +2 above the placement, and none is ever more than +1 above
  the player's feet** (max over all 387,934 events).
* **Not a peel unlock at a distance.** 23,622 of the 23,654 are proximity (a gate
  completing); 32 are peel, and `Planner.handlePeelUnlock` already asserts that a peel
  release above the player is exactly `playerY + 1` and `seeded` (assertions are live in
  the fuzz). 19,349 are at ordinary scheduler placements, not inside bursts.
* **Why it happens.** `SliceManager.gateBoxBelow` spans `dy ∈ {1,2}`: a slice at level L is
  gated at L-1 (support) and at L-2 (open-sky protection). When the LAST gate to complete
  is an L-2 one, the birth is +2. That gate's column is then always an AIR GAP at L-1:
  were `(c, L-1)` schematic, its slice D would be a gate of the freed slice too (`dy = 1`,
  same plus offset) and the completing L-2 slice S would be a gate of D (`dy = 1`, offset
  zero), so D could not already be complete when S completes — contradicting the unlock.
  Measured 23,654/23,654 with every completing gate column gapped, 0 exceptions; 8,886 of
  the gates sit directly two below a block of the freed slice (the gap shape, one scaffold
  in the gap) and 14,768 sideways (the diagonal shapes). All 23,654 are `seeded` — the seed
  predicate tests that same geometry.
* **So the owner's model holds exactly, in the player's frame.** The player ends every
  placement standing on `blockPos.up()`, so a +2-above-the-placement birth is +1 above the
  feet with an air gap beneath it: the work is at eye level, reached by the one scaffold
  cell the planner immediately commits. 273 of the 23,654 free a slice that is not wholly
  floating (some other block of it has built schematic support directly below), but the
  BIRTH COLUMN is gapped in every one of them.
* **The Lean already derives the same taxonomy.** `proof/Planes.lean`'s newly-live bound is
  `b.y + 1 ≤ lvl T' ∧ lvl T' ≤ b.y + 2`, read straight off `scratch_gateBox_y` — the same
  two values Java produces, for the same reason.
* **The invariant is now an assert at the mint sites** (the owner's condition, measured
  strictly stronger). Candidate condition: a freshly available work satisfies
  `pos.y ≤ feet.y ∨ connected(stance, feet)`, with a burst's work read as its base
  handle. Measured at all seven places a work is minted or re-imprinted (`register`,
  forced register, the pillar-handle mint, the two parked-work wakes, the unscaffold
  re-home) over the full 20,000-seed fuzz plus the whole crafted suite: 8,339,376
  events, **every one at `pos.y ≤ feet.y`** — the connectivity disjunct never fired,
  even at a staged column's thaw. The `builder.unlockAudit` experiment is replaced by
  the stronger single-disjunct form asserted at the two sites every new work flows
  through: `Planner.register` (`work minted above the player`) and
  `refreshPillarHandles` (`pillar handle minted above the player`). A violation now
  fails the fuzz with a minimized witness instead of needing a census.

## The mid-burst slice-mate render (2026-08-27, hmate)

The 2026-08-25 trust-chain audit's criterion-0 finding, closed in the direction the owner
ruled: PlanValidator.java GOVERNS, so the physics layer renders its check instead of
recording a divergence. The validator's mid-burst placed-slice-mate sweep
(`PlanValidator.java:105-113`, `sameLevelSlice` under `!scaffolds.isEmpty()`) is now
`Step.placeBlock`'s `hmate` (`Rules.lean`): `σ.scaf ≠ ∅ → SliceFresh schematic σ b`, the
trigger literally the validator's, with `SliceFresh` (moved from `proof/Strategy.lean`
into `Rules.lean`) the recomputed same-level component relation. A validator-illegal
burst is no longer a `Step` at all, so the guarantee family's constructed runs are
validator-clean BY CONSTRUCTION — the audit's witness world (support/A/B, a Rules-legal
burst PlanValidator throws on) is now Rules-illegal too.

* **Guarantee side**: `placeEntryBlock`/`handle_place` take the freshness as a
  hypothesis; every braid caller already held it (`SliceFresh.of_closed` over the parked
  slice's `hTun` — the bundle-only-serves-unbegun-slices law). Scaffold-free placements
  discharge vacuously. `strategy_completes_any_schematic` byte-identical.
* **Trace side, checker binary UNCHANGED** (`Conformance.lean` still
  `f71548625e8391193ba250776cf901f8`): the freshness at a mid-burst serve was already a
  consequence of existing rows — `checkPillarChoice`'s `begun`/`built` rows re-run at
  every scaffold cell plus the wrong-burst-target and second-placement rows. That
  consequence is now packaged as the order-state invariant `OFreshInv`
  (`proof/Reflect.lean`, `OBurstInv`-patterned: def, init, per-arm preservation), carried
  by the extended `JRen`, and delivered to the step lift as `FreshSide`/`FreshAlong`
  (`freshSide_of_jren`, `freshAlong_of_pass`), so `place_step` discharges `hmate` at
  every accepted placement. No new rejection row, no corpus or tamper churn.
* Rules.lean's header divergence note updated (the check is rendered, not a difference);
  README claim 1/2 updated to match.

## The audit's process debts, worked off (2026-08-27)

The 2026-08-25 trust-chain audit left four process findings beside criterion 0. Three are
closed here; the fourth (`fillableOf`) is measured, demonstrated and declared above.

* **The eight orphaned rows** — closed in the tamper-suite section: three new fixtures
  (`certstance`, `jumpserve`, `burstwrongblock`) for the reachable rows, and a proof of
  subsumption for the rest, with a 435-mutant sweep as evidence. Suite now 31 fixtures,
  3 pass / 28 fail; `Conformance.lean` untouched.
* **The open-sky base case, wired in.** `PlanValidator.assertOpenSkyOverPendingSchematic`
  was defined, documented as the base case of `assertGateBoxBelow`'s induction, and CALLED
  BY NOBODY — the induction's step ran on every placement while its base never ran. It is
  now called once, on the untouched terrain, before the replay loop; `PlannerTest` +
  `PlannerFuzzTest` stay green. Its cost is one sweep per plan, not one per placement,
  which is what made the original per-placement sweep a 5× regression. On the flat plate
  the check is vacuous (a schematic cell's sky box sits at `y ≥ 2`, terrain at `y = 0`),
  so it bites only in a hand-drawn world with terrain above the schematic's base — which
  is exactly the case the induction's argument silently assumed away.
* **The stale citations.** A sweep of every backticked identifier in `README.md`,
  `OUTLINE.md` and the `.lean` docstrings against the actual Lean and Java sources found
  ~30 that name nothing. The Java-correspondence ones are the ones that matter, and they
  are fixed: `Planner.diagonalPillar` → `offerDiagonalPillars` (10 sites),
  `dependSliceOnScaffold` → `SliceManager.pillarCommitted`/`cellGateBoxClear` (9 sites plus
  one in a `PlannerTest` comment), `addScaffold` → `cellGateBoxClear` /
  `Planner.placePillarBundle`, `pillarColumnRunnable` → `Planner.columnRunnable`. Lean-side:
  `Escape.mono_built_below` → `escape_mono_built_below`, `orender_init_model` →
  `orender_init`, `exists_readyTop` → `exists_liveTop`, `braid_min_serve` →
  `progress_park_noperch_top`, `BraidSchedE.serveable` → `Serviceable`,
  `BraidSched.javaSliceGateReady_of_min` → the `javaGatesInv` field, and four sentences
  reworded to stop naming things that no longer exist (`TopServe`, `stepPillar`,
  `stepPillarRetained`, `toOperational`, `oOwed`). Also corrected: `GuaranteedProgress`'s
  and the README's claim that `BottomSupported` is "the same check Java enforces by
  throwing" (Java tests a solid face under the initially unlocked slice and refuses more
  than one gateless slice; the model asks neither, so the two differ in both directions),
  `OUTLINE`'s `BraidSchedE` field list (`escLe`/`access` for `escapeE`/`guardTop`),
  `Composition`'s "one imported open obligation" (there is none), and
  `PlanValidator`'s class javadoc claim that the trace carries no planner bookkeeping (it
  carries plenty; the point is that none of it is believed).
* **The `pillarAbandoned` window, narrowed, asserted, then closed by a minimized witness.** The audit's top-ranked open
  surface: `pillarAbandoned` (`SliceManager.java`) hand-restored `unlocked = true` without
  re-reading the direct-support reservation, and it is the ONE restore that skips `settle`
  — which is exactly where the reserve is re-read. A serve in that window is a criterion-2
  event by construction: Java's validator knows nothing of reserves and passes, the
  checker's reserve-frozen row rejects. An instrumented copy of the tree
  (`/var/tmp/baritone-wake`, never the real one) counted the window over 100,000 seeds ×
  5 shapes: 288,525 abandonments, every one of them restoring the unlock, ZERO frozen at
  the abandon, ZERO frozen serves anywhere in the run. The probe has teeth — of those
  abandonments 32,555 targets carry dependents at all, 33,742 dependent rings sit exactly
  one level above the target (the reservation's own geometry) and 8,970 of those rings are
  live — and the measured population died at the LAST conjunct: not one live ring one level
  up was `dangerousBeyond`. The assertion made that empirical gap loud, and
  `theBurstsOwnServeCanFreezeTheSiblingItAbandons` then answered the remaining question yes:
  two forced columns can share one base, serving the first can start one of a ring's two
  direct supports, and the second target becomes the surviving reserve before its sibling
  commitment is abandoned. The restore is now state-aware: it lifts `pillared` but leaves a
  newly `reserveFrozen` target locked, so the existing drain-completion `settle` performs
  the thaw and re-emits the slice. This is the model's `Frozen` route verbatim; immediately
  re-committing the frozen target would instead record an off-menu pillar choice.
* **Fabricated pillar commitments: what a `K` line can actually buy (2026-08-27).** The
  audit's other unfalsifiable-bookkeeping item, settled by experiment. A `K` record's
  EXISTENCE cannot be checked against the world, so a trace can record a commitment it
  never runs and drop it later with an `A`. It is accepted: inserting a duplicate of one of
  `baseline`'s own four commitments early, with a matching `A` beside the genuine record,
  passes in 12 of the 28 (record × insertion point) pairs tried — e.g. the `(9,3,8)` diag2
  commitment recorded eleven steps before its real one. The fabrication is BOUNDED by the
  menu test, which is the interesting half of the negative result: the other 16 die at
  `PILLAR CHOICE … OFF-MENU: target slice N has incomplete schematic gates`, so a trace can
  only pre-declare a commitment at an instant where Java could genuinely have made it.
  What the accepted window buys is exactly one thing: `guardOwed` (and only `guardOwed`)
  passes the live `pillarHeld`, so the target slice leaves the UNIVERSAL ordinary strand
  row — every unbuilt cell, or a begun slice's minted frontier, reachable — for the
  EXISTENTIAL pillar row, where one fitting shape with a reachable base suffices. Nothing
  else moves: `guardTopSlice` and `guardPillar` both call `owedReady` lock-free, so the
  dominance domain is untouched; `deliveryDomains` and `escViolation` never consult locks,
  so no delivery or residency obligation is silenced; and `bornAbove` is inert (`owedReady`
  takes it and ignores it). The swap is therefore an ENFORCEMENT-STRENGTH choice, not a
  soundness hole: `accepted_step_guard` is a theorem that builds `GuardTop` out of
  whichever row passed, the pillar row IS `GuardTop`'s handle arm
  (`HandleAccessibleFrom`), and the ordinary row is strictly stronger than the model asks
  for. A trace that fabricates a commitment steers the checker to the weaker of two
  genuine obligations and still discharges the model's. The docstring at `owedReady`
  already anticipated this — "spelling the monotone-release rule here keeps the
  quantification domain independent of that bookkeeping invariant" — and the experiment is
  what turns that from an intention into a measured fact.
* **The tied-max asymmetry, measured (2026-08-27).** The audit's third surface: the
  checker's no-strand target domain spans EVERY ready slice at the top level
  (`guardTopSlice` admits ties — `lvl[k] ≤ lvl[j]`, and `guardOwed` unions their cells),
  while Java's `descentThreat` guards the single highest-stance work. The checker is the
  STRICTER side here, so the exposure is a false rejection of a legitimate trace, never an
  unsound acceptance — and the question that decides whether that exposure is real is
  whether the ties ever happen. They do, constantly. A census in the instrumented copy, at
  every placement of 20,000 seeds × 5 shapes (7,737,766 placements): the top ready level
  carries one slice 7,119,199 times, TWO 497,968 times, three 101,897, four 16,485, five
  1,994, six 191, seven 30, and eight twice. Ties at **8.0% of placements**, up to
  eight-way. So the checker's universal demand is exercised on 618,567 states, and the
  corpora say every one of them passes: Java's highest-only guard empirically supplies the
  stronger form the checker asks for, across every tie the fuzzer can build. That is not a
  proof — the entailment is still open, and the census reads Java's own `unlocked ∧
  ¬complete ∧ ¬pillared` rather than the checker's `owedReady` — but the surface is no
  longer "an untested asymmetry": it is a tested one with 618,567 witnesses and no
  counterexample.
* **Still dangling, deliberately**: the citations inside `Conformance.lean` itself
  (`PillarConforming`, `stepPillar`/`stepPillarRetained`, `strandReason`,
  `SliceManager.abandonPillarColumn`, `components_single_level`,
  `Reflect.deliveredB_of_pillaredMint`, `Reflect.serviceable_of_domain`) — the file is
  PINNED, and a comment-only edit would re-pin it, regenerate the corpus and re-record
  `expected.txt` for nothing. They are owed by the next deliberate checker round, along
  with `Reflect.lean:9684`'s comment, which quotes one of them verbatim on purpose.
  Historical round records in this file that name since-deleted declarations are left
  alone: each says, in place, that the thing was deleted.
