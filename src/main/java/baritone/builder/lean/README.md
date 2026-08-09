# Lean proofs for the builder

Machine-checked backing for the builder's planner: one Lake project (Lean 4 +
mathlib), two proof developments. [`AxiomCheck.lean`](AxiomCheck.lean) audits
every headline declaration of both; each reports only mathlib's standard axioms
(`propext`, `Classical.choice`, `Quot.sound`). No `sorry`, no project-specific
axiom: nothing is asserted, everything below the stated inputs is derived.
The large finite regressions in `DeepPavedCounterexample.lean` are deliberately
separate: their route decisions use `native_decide` (Lean's trusted native
evaluator), while their floor, support, partition, and constructor-scope facts use
kernel `decide`. They do not enter any soundness theorem.

## Verifying it

The build cache lives **outside this tree**, at `/var/tmp/baritone-lean/lake`. It is
155k files and 11 GB, so keeping it here puts it inside Dropbox and on the spinning
array; the bind mount below writes it to local NVMe instead. `-u` keeps the artifacts
owned by the invoking user rather than root, and non-root needs a writable `HOME`.

```sh
mkdir -p /var/tmp/baritone-lean/lake
docker build -t builder-lean4 .
alias leanrun='docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$PWD":/work -v /var/tmp/baritone-lean/lake:/work/.lake -w /work builder-lean4'
leanrun lake build
leanrun lake env lean AxiomCheck.lean
```

## Current proof boundary

This project does **not yet prove the Java planner sound for every accepted
schematic**, but the abstract existence theorem has crossed an important boundary:
`braid_buildable_on_foot` assumes neither `DeepPavedTies` nor a support seed for every
block. Its explicit input premise is `BottomSupported`: after terrain normalization,
each connected slice with no schematic gate lies on the floor. Every other slice gets
the one seed `GoodSlice` actually needs from any schematic gate anywhere in that
slice. Thus a connected overhang may extend arbitrarily far beyond the ten-cell gate
box of its supported end. The constructor's exactly-one-bottom filter is stronger
than the abstract theorem needs.

The removed premise was ghost state. The former `held_thaw_mint` derived
`lvl T'' = atop + 1`, then invoked `mint_touch_of_held_deep` only to return either a
delivery or that already-known equality. Neither `MintTouch` nor
`MintTouchRaised` survived in its result. Its replacement, `held_thaw_level`, states
only the exact two-way level bound. That tightening removed `DeepPavedTies` from
both residency filters, every menu constructor, `progress`, `complete_flat`, and
the headline. The old `TiePaved`/`DeepPavedTies` definitions and finite counterexamples remain as an
audit of a rejected proof direction; they are no longer soundness hypotheses.

The input-domain mismatch is resolved. `theSlices_good_of_bottom` derives every
`GoodSlice` from the per-slice predicate, and
`PlannerTest.aConnectedOverhangNeedsOnlyOneSeedForTheWholeSlice` is a Java regression
whose far cells falsify the retired pointwise reading.

The stronger headline is still a theorem about the Lean conforming strategy, not
about `Planner.java`:

1. No theorem proves that Java's mutable planner state and each emitted action refine
   `BraidSched` and `BraidConforming`. `Conformance.lean` is an executable mirror, not
   that universal refinement. A successful replay certifies only the concrete trace
   checked.
2. The unconditional conforming-class headline uses `complete_flat`: pillar cells may
   be placed and removed inside one verified block-placement run, but no scaffold
   persists between scheduler states. Java instead calls `addScaffold`, keeps pillar
   cells as separate works, and re-locks the target slice behind the top cell. The
   Java-facing conditional theorem now executes those cells independently through
   `OperationalWorkMenu` and the shared work registry. The old `BraidSched.complete`
   theorem's `hbase : BaseRoute` belongs only to the legacy driver and is not a premise
   of this operational path.
3. The scaffold-bearing `BraidSched.owed` map still reconstructs proof-side geometric
   names from the current state, so it is not itself Java history. Exact Java choices
   now live in a separate `PillarHistory` sidecar and the history-aware pillar menu and
   all three scheduler transitions preserve it. What is not yet proved is the universal
   refinement that constructs that sidecar from every Java mutation and derives each
   operational guard/certificate from Java's navmesh and return scheduler.

The trace format now carries that missing history. Each physical placement records
any following pillar commitment as a `K` event: target block, exact `gap`/`diag1`/
`diag2` shape, bottom-up cells, and whether the choice was forced or scored.
`Conformance.lean` checks the commitment at that instant and requires every later
scaffold placement to consume a recorded choice in order.

That immediately found real fidelity gaps. On the current 67-trace `PlannerTest`
corpus (190 commitments, 204 scaffold placements), nine traces place the
lower cell of a `diag2` while its upper cell still has an unbuilt schematic gate.
Java permits this because `addScaffold` makes the cells separately gated works;
the former replay path offered only `PillarConforming`, whose `clean` field requires
the entire shape clean before its first cell. The history-aware menu described below
now accepts all nine. One additional trace places a pillar below an already-begun
higher slice, contradicting `PillarConforming.braid`. The retained-altitude menu now
accepts that trace as well. The former `bridgingSandwich` disagreement was not a
planner/menu counterexample: the checker put a reserve-frozen, Java-retracted block
in its owed-work list despite reporting `frozen=true` for that same slice.

These two mismatches are now classified. The whole-shape cleanliness requirement is
too strong for Java, not a desirable Java restriction. In
`mutuallyDrainingReservesBuildEitherSeededRingFirst`, the lower `diag2` cell supplies
the stance used to place the schematic block that clears the upper cell's gate.
`ShapeFits.waiting_after_diag2_lower` proves the intended formal transition: after
the lower cell lands, the dirty residual `diag1` is the existing `Waiting`
suspension. `ShapeFits.pillared_or_waiting_after_low` strengthens this to every
lowest pillar placement: its dependent is either a clean residual pillar or
`Waiting`, never lost. `StagedDiag2Conforming` is the corresponding menu item, and
`BraidSched.stepPillarStaged` executes it while preserving the full scheduler
invariant, re-based at the lower scaffold's literal top (`b.y`). The state is topped,
so ordinary scheduling may build the gate before resuming the upper scaffold.
`HistoricalPillarMenu` is the formal union of this branch and ordinary
`PillarConforming`; `BraidSched.executeHistoricalPillar` proves either arm executes
and preserves the scheduler plus the exact history.
All three `verticalGaps` traces pass: two targets may commit the same two cells, and
one physical placement services both residual ledgers.

The former cross-level failure is likewise a scheduling mismatch, not a demonstrated
physical flaw. In `mutualFortressSealsWaitForBothBuriedSnakes`, the low gaps are
committed before a higher slice begins; Java later walks down through the connected
navmesh, places them, and walks back up to the unfinished higher slice. Full movement
replay validates both walks. `PillarConforming.braid` is needed by the current
`stepPillar` proof only because it re-bases `atop` to the lower target plane and must
re-establish `braidLe`.

`WorkPost` names the stronger common checker contract for schematic and scaffold work,
split into two facts. `ResidencyPost` is
`ResidentCert` at the literal forced perch: retained escape and altitude accounting.
`WorkAccess` is the per-ready-work spatial guarantee. Each owed block has either an
immediately executable `AccessibleFrom` route (direct climb or descending reunion) or
an `ApproachCorridor`: a verified descending return to the block's approach band while
earlier schematic/scaffold work still owes its footing. It deliberately does not
require a physical stance whose height equals the numeric feet hint; 33 accepted
corpus traces refute that stronger interpretation. Its raised-exit arm now includes
both forms of Java's at-feet jump: a transient non-schematic scaffold, or an unbuilt
schematic cell that earlier work will jump-place. The executable checker already
treated those identically; omitting the schematic form made the first-landing invariant
strictly stronger than the planner's real menu.

`WorkAccess` is a deliberately stronger checker invariant, not the Java work menu. It
ranges over every unbuilt block of a ready slice, including blocks that Java has parked
because no potential stance is standable yet. Its `ApproachCorridor` arm records that
such a block's area remains available for later; it does **not** claim the block is a
current action. `ReachableBraidSched` and `ReachableBraidConforming` carry this stronger
property as one sufficient route to completion, but obligations created only by that
strengthening must not be reported as requirements of Java menu nonemptiness.

The useful structural facts underneath it remain proved. `slice_leave_escape_pending`
shows that every pending block `w` has `Escape Ext σ (w.y + 1) w.col`, so its `y+1` and
`y+2` band is open to the exterior. `ready_level_or_standing` shows that an ordinary
ready slice is at or below the current anchor or rests on a completed standing pillar.
Neither exterior openness nor another altitude invariant is an open hypothesis.

The Java descent guard's arithmetic is also proved. `ImprintedWork` models an actual
Java record when exact trace reasoning needs the selected stance.
`topmost_placement_covers` proves Java's maximum-stance-Y fallback, including the
exact-level jump-place flat leap. `le_escapeAfter` handles either outcome of the
speculative connectivity query. These theorems apply identically to schematic and
scaffold work.

The abstract existential proof now avoids that implementation detail entirely.
`WorkCell` ranges over block coordinates only. `WorkCell.exists_heightGuardSafe` proves
that an arbitrary candidate-specific connectivity filter cannot empty any nonempty
finite population of actual placeable work cells: select a maximum block Y, place it,
and every remaining work's ordinary approach is at or below the new perch.
`OperationalWorkMenu.nonempty_after_height_filter` lifts that witness into the
stance-free schematic/scaffold menu. No exact stance, imprint persistence, splitter
choice, Java sort, or scaffold-vs-schematic case appears in this theorem.

`LiveImprintedWorkRegistry` now states the state-local physical contract instead of
being only an arithmetic shell. Its finite work set is nonempty, block coordinates are
unique, and every record is `PhysicallyValid`: the kind-specific stance is legal and
standable, the work is fresh, its landing column and schematic gates are clear, and a
scaffold record is non-schematic and jump-only. `PhysicallyValid.step` proves this is
exactly enough to make either kind a real Lean `Step` once the return scheduler delivers
the imprinted stance. `PhysicallyValid.placedRun_of_climb` composes that step with the
common navmesh walk to produce `PlacedRun` or `PlacedPillarRun`; the action itself is
therefore no longer an opaque refinement obligation.

The body of Java's registration loop is now closed at the same boundary.
`RegistrationStance` is exactly `Work.potentialStances` (jump or four sides for schematic,
jump only for scaffold), and `RegistrationCandidate` is its standable subset admitted by
either a live component or `forceImprint`. `PhysicallyValid.registrationCandidate` proves
that a live-or-forced physical witness belongs to that candidate set.
`PhysicallyValid.ofRegistrationCandidate` proves that if Java's preference order selects
a different eligible stance, the resulting record is still physically valid. Focused
Java tests pin all three branches: connected imprint, work-promised imprint, and parking
on a standable but dead component. The remaining implementation refinement is therefore
not the loop or its stance choice: it is that Java's unlock transition supplies
live-or-force admission for the minimum ready owner and maintains the corresponding
record through later transitions.

The above-feet peel branch is now narrowed further. `Drains.target_one_above_perch`
proves that completing the drain leaves its target slice exactly one level above the
player. If that target's gates are already complete, `gates_draining_release_gapseeded`
uses the direct-support reservation to prove that it is `GapSeeded`: an unseeded target
would still have a reserved support and would release later by proximity instead.
`gap_seed_relocked` supplies a clean pillar option after the drain, and
`Relocked.exists_forcedRegistrationCandidate` turns that option's lowest cell into a
physical scaffold work that forced registration cannot park. This is an existence
witness, not a claim that Java's reachability score selects that particular option.
For the actual selected fit,
`ShapeFits.lowCell_forcedRegistrationCandidate_or_waiting` gives the exact exhaustive
split: its lowest cell is immediately a forced-registration candidate, or a concrete
unbuilt schematic gate makes the same owner `Waiting`. The latter is Java's intentional
staged-pillar path. `lowCell_forcedRegistrationCandidate_of_not_waiting` eliminates that
arm for the minimum unsuspended owner, so every fitting choice there is immediately
registrable; no pillar-score agreement is needed. None of these claims forbids an
unrelated remote schematic stance.

Access after imprinting is also stated once for both kinds. `ImprintedWork.Delivered`
is a block-preserving run from the current player state to the record's actual stance;
it may be a current-component climb or the common descent/reunion return.
`PhysicallyValid.placedRun_of_delivered` appends the final action and produces
`PlacedRun` or `PlacedPillarRun` solely from the kind's state delta. A remote standable
schematic stance does not have to be used when a peel release occurs above the player:
Java may instead commit a pillar; a clean base force-imprints immediately, while a dirty
base waits behind its schematic gate and force-imprints when that gate completes. Once
admitted, that scaffold work receives the same `Delivered` obligation as every schematic
work. The movement trace replay already checks this literal delivery to the selected
record's emitted stance.
`ImprintedWork.ReturnRoute` spells the descent case without hiding movement: climb to an
exit, take one non-ascending maneuver to a standable landing in the target component,
then climb to the actual imprint. `Delivered.of_returnRoute` proves that certificate
executes. Thus only production of this common certificate remains, not its physical
composition or a scaffold-specific base route.

`OperationalWorkRefinement` has one kind-neutral conclusion: every record surviving
its candidate-specific descent simulation denotes an `OperationalWorkCell` at that
record's block coordinate.
`OperationalWorkMenu.nonempty_of_registry` chooses the mathematical highest work,
proves it survives for either connectivity outcome, and obtains a menu item. The
schematic/scaffold distinction appears only inside the resulting structural action,
where inserting into `built` versus `scaf` is an unavoidable physical state delta.

The attempted `ReadySchematicCell`/`ReadyScaffoldCell` population has been removed. It
incorrectly promoted every unbuilt block of a ready slice to a current work and assigned
it a canonical jump stance. That is false for nontrivial overhangs: an unlocked Java
`Work` with no standable potential stance is parked and is absent from
`highestImprintedWork`, `nearestWork`, splitter accounting, and the descent guard.

This distinction prevents overclaiming the current conditional theorem. Its registry
is still existential rather than a universally proved abstraction of Java's mutable
map. `OperationalReachableFrom` narrows the premise to prefixes generated by the Lean
executor, but it does not contain Java's registered map, navmesh, slice-manager state,
or penalties. The strengthened physical fields make the premise non-vacuous, but the
route and structural-owner refinement still have to be proved.

### Black-box strategy boundary and critical path

Correctness deliberately ignores the Euler-tour choice, penalty ordering, splitter
deferral, and highest-Y splitter preference. The strategy may nominate any imprinted
work in the player's component. The common descent guard may replace that nomination
with threatened work or schedule a return; the work finally committed must belong to
the safe menu. The proof needs no red-black tree and makes no claim about Java's
particular cost-tier choice.

The remaining proof should proceed top-down through these invariants, without another
wrapper around `OperationalWorkMenu`:

1. **Common work validity.** Every imprinted work is fresh, belongs to an unlocked
   schematic/scaffold slice, has a standable legal stance and placement support, and
   has a clear landing column. Every schematic cell in its downward gate box is built.
   Airspace depends only on the lower pending work: a schematic block owns the full
   ten-cell upward plus, while a jump-only scaffold owns only its two-cell vertical
   landing column. `ImprintedWork.PhysicallyValid` now states the state-local part and
   `PhysicallyValid.placedRun_of_climb` proves it is an executable blocky run once its
   stance is reached. Selection, accessibility, descent, and return remain kind-neutral.
2. **Ready-owner production.** Gate, peel, and reservation progress are no longer an
   open blocker-graph hypothesis. `BraidSched.exists_ledger_ready` proves that whenever
   slices remain, some minimum-level schematic owner has every original gate complete,
   is peel-eligible, is not waiting, is not sealed, is not frozen, and has a clean
   currently fitting shape for some residual schematic cell. Thus the proof already
   supplies the structural choice: a cell-free fit is a schematic frontier and a fit
   with one or two cells is a clean bottom-up pillar.
   `Serviceable.direct_or_ready_choice` makes that split exact in the existing historical
   menu: the second branch supplies a `PillarChoice.Valid` record and its
   `PillarChoice.Ready` lowest residual cell.
   Java conservatively gates on completion of the entire slice containing a gate cell,
   whereas Lean's `Gates` needs only that cell built. Four focused trace states expose
   that distinction for nonminimum owners. `JavaSliceGateReady` names the stronger
   producer condition, and `BraidSched.javaSliceGateReady_of_min` proves it for every
   prospective schematic or scaffold cell at or below the minimum owner: any unfinished
   whole-slice gate would be a strictly lower pending slice. The reverse trace audit now
   requires every missing ready-owner imprint to exhibit exactly such a lower owner.
   `Serviceable.exists_physicallyValidWork` constructs the actual state-local record:
   a cell-free fit gets its direct/side schematic stance, while a nonempty fit gets the
   lowest jump-only scaffold cell. `BraidSched.exists_javaGateReady_physicalWork`
   packages that record with the minimum owner's whole-slice gate theorem. Thus abstract
   work-population nonemptiness is proved. The registration loop itself is also proved
   locally: a live-or-forced witness is a `RegistrationCandidate`, and every stance the
   loop may choose for that block remains `PhysicallyValid`. What remains is the caller
   transition: show that the minimum owner arrives through one of Java's three
   routes -- peel force-imprint, proximity-connected direct/lateral imprint, or a
   lowest pillar cell which either force-imprints or is explicitly `Waiting` on its
   schematic gate -- and that later transitions do not withdraw the last such record
   while the owner remains ready.
   A pillar cell may itself wait on a shifted lower
   schematic gate, as the `S1`/`S2` witness shows, but not for this minimum owner:
   `Waiting` is exactly the existence of such a fitting dirty pillar, and
   `min_level_unsuspended` already refutes it because its gate would belong to a
   strictly lower pending slice. `SealedOn` is likewise impossible because its blocker
   would be one or two levels below the minimum. No separate blocker induction remains.
3. **Safe-menu nonemptiness.** From the nonempty imprinted population, the already-proved
   maximum-stance lemma supplies at least one candidate that survives arbitrary
   candidate-specific connectivity. This maximum is an existence witness only; the
   strategy remains free to nominate something else and let the common guard redirect.
4. **Common post-work residency.** The pre-placement action is now discharged by
   `PhysicallyValid.placedRun_of_climb`. What remains is to prove that committing any
   guard-approved work preserves
   gate/open-sky soundness, an exterior escape from the forced perch, coverage of every
   remaining imprinted work's return approach, and the ready-owner producer invariant.
   Schematic versus scaffold changes the final ledger and opcode, not this postcondition.
5. **Execution and termination.** `executeOperationalWork` already turns an admitted
   item into a justified physical run and preserves `BraidSched`; the existing compound
   fresh-cell measure already proves termination and schematic completion.

The Java test harness now measures the bottom of this plan. A test-only strategy scans
the current component, picks a seeded random work, and completely disables splitter
penalties and deferral. Production selection is unchanged. All 56 `PlannerTest` methods
pass under production order plus three arbitrary orders, and 25,000 generated fuzz
worlds pass under production plus one arbitrary order. At every arbitrary loop boundary,
the audit checks common work validity, registry/component agreement, a literal unlocked
slice while schematic work remains, an imprint in every incomplete unlocked slice, and a
highest safe survivor. `PlanValidator` independently checks gate/open-sky soundness and
the same exterior-access condition after schematic and scaffold placement. Its optional
deep residency audit is now fail-fast: after every placement it re-floods the retained
escape and every corridor used by a future return, and at each return it checks that the
launch is connected to and no higher than that retained escape. A 10,000-world run
validated 18,454 plans, 12,868 returns, and 579 escape re-bases with zero failures; the
post-change fail-fast rerun covered all 56 focused tests plus 1,000 worlds.

Trace conformance is a **soundness** harness and nothing else: every check answers "was
this ACTION on the proven menu". It does not answer "did Java offer everything it could
have", and it no longer tries. Completeness is a claim about Java's chooser, and there is
no proposition in the model for it to reflect — the menu theorems quantify over conforming
items; they do not assert that an implementation enumerates them. The operative
completeness check is Java's own and always was: `Planner.solve` throws
`plan ended with N blocks unplaced` the instant its menu dries up, which every fuzz run
exercises across ~100k worlds. Accordingly the trace carries actions and the world only —
no snapshot of the planner's registry — so no verdict can rest on Java's bookkeeping being
faithful to Java's own ledger. What survives is stronger for being narrower: everything the
checker asserts, it re-derives from the built set.

One deliberately stronger experiment was refuted in 15 existing tests: all simultaneous
works do **not** form a ten-cell plus antichain. Every violation necessarily involves a
dynamically added scaffold. This is correct: a pending schematic reserves its full plus,
but a pending scaffold is jump-only and reserves only its vertical landing column.
Unrelated transient pillars must not acquire artificial plus dependencies.

The peel flood is likewise kind-sensitive in exactly one place: it is computed once from
the original schematic and never changes when scaffolds are added. Return corridors treat
standing scaffolds as removable air. More importantly, a pillar is committed only after
its target schematic slice has already emitted an `Unlock`: every original gate is
complete and peel ordering has released it. The pillar top is then its one new physical
gate. Java now records that peel release separately from literal `unlocked`; the temporary
scaffold re-lock cannot erase it, and finishing the pillar never reruns `peelEligible`.
The direct-support reservation remains an independent, deliberately rechecked hold.

This split fixed a real Java/model mismatch. A lateral pillar chosen for `S1` can have a
shifted gate box containing an `S2` that is only corner-diagonal beneath `S1`. While the
pillar waits for `S2`, charge inheritance can raise Java's aggregate floor; it can even
make a freshly released slice fail a second `peelEligible` call on a charge carried by
that same slice. That is not semantic peel re-locking. Lean's `PeelEligibleB` excludes the
chosen slice itself, and `menu_mono` already proves that gates and peel eligibility persist
as other work completes. The test-only Java audit now checks the matching operational
statement: every unfinished pillar chain reaches an unfinished, permanently peel-released
schematic owner, all of whose original gates remain complete. Separately, every
minimum-block-height Work that Java could choose as a component reunion landing must have
an exterior-open schematic-only corridor, with scaffolds ignored exactly as in
`PlanValidator`. All 56 focused tests pass under production plus three arbitrary
selectors, and 25,000 generated worlds pass under production plus one arbitrary selector.

Consequently the previously stated missing refinement through mutable `charges` and
selective shedding was the wrong proof obligation. The owner side is already the
`gates`/`elig` pair carried by every Lean pillar menu item and transported by
`menu_mono`. Together with `BraidSched.exists_ledger_ready`, this removes general
gate/peel blocker liveness from the open proof boundary. The remaining refinement is
the concrete ready-owner-to-imprint/pillar producer step (including a pillar's shifted
lower schematic gates) and the common post-work residency proof described below. The false old `GateSoundW`
statement that gave scaffolds a full plus has been replaced by the exact kind-sensitive
invariant, with separate proved conclusions `openSky_schematicWorks` and
`openJumpColumn_scaffoldWorks`.

`BraidSched` is now purely structural: the old two-plane dispatch was removed from the
record and named `LegacyParked`, an explicit premise used only by the old `progress`
and completion drivers. Consequently `stepPillarRetained` preserves every scheduler
field from `RetainedPillarOperational` alone.
`OperationalWorkMenu` has four arms: schematic block, ordinary whole-shape-clean
scaffold, staged dirty-`diag2` lower scaffold, and retained low scaffold beneath a
higher anchor. Its ordinary arm now uses `PillarOperational`, the exact record read by
`stepPillar`. The old `PillarConforming` extension's second-cell (`escUp`) and immediate
block-follow-up (`escBlk`) certificates, and its separate strict begun-slice ordering
premise, are not part of the operational menu; those facts exist solely for the retired
`LegacyParked` driver. `executeOperationalWork` proves every arm executes, preserves
`BraidSched`, and strictly decreases the compound count of unbuilt schematic blocks
plus unplaced pillar candidates. `complete_operational_of_progress` closes the entire
well-founded induction from one premise: every nonterminal structural scheduler state
has an `OperationalWorkMenu` item.
`braid_buildable_operational_of_progress` connects this induction to initialization and
the constructor-facing floor assumptions. Thus the main conditional soundness theorem
now contains neither `WorkAccess` nor Java imprint history. `RetainedWorkMenu` and
`ReachableBraidSched` remain available as strictly stronger checker-refined variants.
No movement, transition preservation, initialization, or termination claim remains
hidden in the operational progress premise.
The registry-shaped conditional theorem is
`braid_buildable_operational_of_registry`: its induction carries a Lean execution
prefix and asks for a live registry-shaped population plus survivor refinement at
reached states. It derives menu nonemptiness, runs the same four-effect executor, and
terminates by the same one-shot work measure. It becomes Java-facing only after the
live-root and common post-work refinement above are proved.
`deliveredB_firstLanding_upper_mem` proves that a ready, non-pillared slice at the
landing's upper boundary contains the landing's own jump cell; all lower ready slices
return under the fresh leave corridor. `BraidSched.firstLanding_access` combines those
cases. `BraidSched.init` returns `ReachableBraidSched`; the operational headline simply
forgets its extra `WorkAccess` field.
`braid_buildable_reachable_of_progress` therefore starts at the empty world and reduces
the entire generalized proof to that one menu-nonemptiness premise.

[`DeepPavedCounterexample.lean`](DeepPavedCounterexample.lean) remains useful here.
Its accepted 34-cell world refutes the retired `DeepPavedTiesB` premise while Java
completes it. More importantly, `acceptedCounter_commitmentAmbiguous` constructs one
later state in which a bad `diag1` and route-bearing `diag2` are both exact
`Committed` witnesses with different owed sets. A later `(State, slice)` snapshot
therefore cannot recover Java's earlier choice with `Classical.choose`.

The history representation needed for the Java refinement now follows Java's staged
protocol. `PillarChoice` stores the selected block and shape;
`PillarChoice.valid_of_fit` initializes even a not-yet-clean whole shape;
`PillarChoice.Ready` asks cleanliness only of the lowest residual cell being placed;
`PillarChoice.Valid.insert_scaf` preserves the same choice across scaffold
placements; `Valid.insert_built` preserves it while a different schematic gate is
built; `Valid.insert_diag2_gate` discharges that gate's target inequality from the
gate-box geometry; and `PillarChoice.owed_insert` erases exactly the placed cell.
`Valid.stage_diag2_lower` packages the dirty transition: the same choice remains
valid, the lower residual disappears, the upper remains owed, and the target is
`Waiting`. `diag2_upper_ready_after_lower` proves that the same upper cell returns to
the staged menu once all its gates are built. `owed_insert_shared` proves that the
same physical insertion shrinks two commitments, the `verticalGaps` case.

`HistoricalPillar.Valid` distinguishes active records from retired, fully paid
records. `PillarHistory.Valid.insert_scaf` preserves the entire list under one
physical insertion, including every target sharing that cell;
`PillarHistory.Valid.insert_built` preserves it under an interleaved schematic
placement and retires a target only when its residual is empty. The history-aware
wrappers for `step`, `stepPillar`, and `stepPillarStaged` carry this sidecar through
their scheduler mutations; `stepPillarRetained_history` carries it through a
cross-level placement without any `LegacyParked` obligation.
`diag2_upper_ready_of_lower_scaf` and
`Valid.diag2_residual_diag1` close resumption: once the upper gates clear, the exact
historical choice yields the ordinary one-cell residual without reselection.
`HistoricalRetainedWorkMenu` now refines both generalized arms: a schematic block
requires its matching records to be paid, while a scaffold cell must be ready in an
exact persisted choice. `executeHistoricalRetainedWork` preserves that history,
`WorkAccess`, the structural scheduler, and the same strict work delta.
`complete_historical_of_progress` closes the trace-faithful completion induction from
the corresponding exact historical menu-nonemptiness premise. The history is not
artificially fixed: a schematic item may extend it with the newly selected `K` records,
provided the extended list is valid at that item's post-state; scaffold items preserve
the current list. `braid_buildable_historical_of_progress` initializes this induction
with the valid empty history at the proved first landing, so exact-history completion is
also end-to-end conditional only on historical menu nonemptiness.

The executable replay now mirrors that menu, treats every live residual as an actual
target gate, and runs the same anchored no-strand test after scaffold placements as
after schematic blocks. Its reachability flood is now physical-solid only, exactly
like Lean's `Climb`: the former virtual owed/pillar footing was removed because it
needed an unproved linearization theorem and could mask a dependency cycle. A temporary
no-virtual replay produced the identical corpus result before the tightening was made
permanent. A second diagnostic requiring a standable stance for every block in the
stronger `WorkAccess` population rejected 11 otherwise accepted traces. This did not
show that Java has unplaceable menu entries; it showed that `WorkAccess` includes
future blocks that are not menu entries yet. Its corridor arm is meaningful only as
that stronger future-accessibility diagnostic. The pillar-only `BRAID REBASE` check is gone. Current result:
**60 pass, 7 pass-interleaved, 0 skip, 0 fail**. The final
`bridgingSandwich` failure was an executable population bug: after Java retracted the
last direct support under the reservation, replay still fed that frozen block to
`strandReason`. `Data.owedReady` now mirrors the full state-derived gate used by
`WorkAccess`: gates complete, not waiting, not sealed, peel-eligible, reserve-unfrozen,
and not hidden by the recorded/born-above pillar filters. The same predicate is used
after schematic and scaffold placements; `--menu` uses its corresponding
counterfactual gate. Green here means every Java trace also satisfies this stronger
diagnostic; it does not make `owedReady` an exact dump of Java's imprinted menu.

The generalized and history-refined executors prove that every admitted action
preserves their invariants and decreases the completion measure. What is not yet proved
is the Java producer refinement and Java-to-Lean common post-work refinement above.
Lean now produces either a concrete cell-free `ShapeFits` or an exact valid historical
pillar choice with a ready lowest cell. Proximity/peel unlock must imprint the former's
schematic cell or the latter's scaffold cell; same-slice adjacency advances the
schematic frontier; and retraction must preserve one of those imprints. The selected
work's actual route and unlock bookkeeping must then construct one existing structural
action and its `ResidentCert`. The fail-fast validator checks the physical consequence,
but no theorem yet converts that Java/trace computation into the Lean proposition. The
proof must not promote parked blocks to works, import cost-tier selection policy, or
introduce a separate scaffold accessibility rule.

For the stronger `ReachableBraidSched` completion theorem, the selected entry must also
re-establish `WorkAccess`. The main structural completion theorem no longer requires
that auxiliary invariant, so this stronger checker obligation is not on the critical
path. `StagedDiag2Operational`'s lower-anchor guard and `ResidentCert` remain concrete
proof fields. For the ordinary arm, the genuinely live producer fields are whole-shape
cleanliness, the non-strict begun-slice bound used by `braidLe`, the executable route,
the post-placement delivery guard, and the post-placement `ResidentCert`; the three
legacy-only obligations have been removed. Boolean-to-proposition soundness plus
universal Java-state refinement remain absent. Exact Java stance and `PillarChoice`
history continue to matter only to trace conformance. Target exterior openness and menu
altitude are already proved.

## The build-order tower

**The guarantee** (`Progress.lean`'s `buildable_on_foot`): any strategy that
draws its next slice from the conforming menu completes any schematic, on foot,
block by block, with a valid plan — and is never stranded: the whole run is
constructed, every maneuver carrying its own movement witness. The strategy is a
black box — nothing anywhere names a build order — so the theorem covers every
planner policy that respects the menu. Its precise shape, for orientation:

- **Choice is per block, across co-open slices** ([`Interleave.lean`](Interleave.lean)'s
  `BlockSched` tower and [`Braid.lean`](Braid.lean)'s `BraidSched` tower, each
  `init`/`progress`/`step`/`complete`). The black box picks any menu block, and
  every step is one `placeBlock` reached by its own walk-justified run, with
  the whole ledger (gates, eligibility, the reservation) re-judged per block
  against the true built world, exactly the checker's per-block recheck. Two
  proven classes: the **span class** keeps one open span at a time (a begun
  slice finishes before another begins); the **stack-braid class** keeps any
  number of slices open at once — blocks genuinely interleaved at the stack's
  top plane, lower slices held open while towers rise over completed ground,
  entries at any level at or above the stack — under three recorded
  disciplines, each satisfied exactly by Java's slice-granular unlocks:
  placements sit at or above every begun slice (`braid`), a slice never begins
  while its footprint overlaps a begun slice's columns (`entrySeal`), and a
  dangered ring's reserve stays in an untouched slice (`sep`). The born-above
  class rides the same granularity: a slice with cells directly over a begun
  blocker (`SealedOn`) is a suspension — Java has not minted its work — and its
  delivery debt comes due at the blocker's completion (`unseals`, Java's
  forced connection): depth-one dependents re-land directly, depth-two
  dependents are Java's pillar class (`Planner.diagonalPillar` /
  `dependSliceOnScaffold`), served as parked riders whose transient in-run
  pillars never outlive a placement. Gap-seeded rings — dangered rings with no
  direct support anywhere, whose seed sits two below — wake the same way at
  their last drain's completion. The former `DeepPavedTies` route premise was
  eliminated as ghost state; the span-restricted block tower keeps its v1
  `hnogap`. Both classes cover the full reservation machinery —
  frozen slices, thaws, wakes. The escape certificate is flat — the exit
  corridor at the stance's own plane, the validator's ambient "never stuck"
  assert carried as a class invariant (the recorded class-narrowing: no proof
  ever constructed the raised plane, and Java's raised window closes at the
  next placement; the at-feet jump survives only in `AccessibleFrom`'s exit). The checker's superposition/delivery-pillar footing is the
  persistent rendering of the same pillar axis — real plans keep the pillars
  standing across steps; the model's placement runs break them behind.
- **Nonemptiness is along conforming histories**: at any state reachable by
  conforming choices from a legal start, the menu is nonempty (`progress`,
  `block_menu_nonempty`). From arbitrary states it can be empty — a stranded
  state *is* one with an empty menu.
- **The no-strand condition is a menu rule, not a derived fact.** Placing a
  block must leave every owed block accessible from the forced perch
  (`AccessAll`, judged at the post-placement state). It provably cannot follow
  from the ledger rules alone — a block can pass every ledger check and still
  strand — so it filters the menu, exactly mirroring the Java planner's own
  descent guard. The theorems with content around it: the filter never empties
  the menu, every accessibility fact executes as real movement, and the
  invariant persists through any choice.

Four files, mirroring the Java split:

| File | Contents | Java counterpart |
|---|---|---|
| [`Definitions.lean`](Definitions.lean) | the world model: grid, ground, schematic, the plus-shaped gate/sky boxes and the pillar box, player state, columns, slices with their two-population gates | the vocabulary shared by planner, slicer, and validator |
| [`Rules.lean`](Rules.lean) | what a valid plan is: `Step` (placement physics — atomic slice or single block — plus the gate constraint), `Walk`/`Maneuver`/`Escape`/`Climb` (the flat corridor walk, the return maneuver with its one terminal descend-onto drop, openness to the exterior, the navmesh's 12-move repertoire), `AccessibleFrom` (the no-strand guard's reachability), `WalkRun` (every teleport maneuver-justified) | `PlanValidator.java` |
| [`Strategy.lean`](Strategy.lean) | what a conforming strategy may do next: the delivery shapes, the band flood with peels and leave ranks, the charge ledger, the direct-support reservation, the suspensions, the `Conforming` menu | `SliceManager.java` and `Planner.java`'s serve loop |
| [`Progress.lean`](Progress.lean) | the slice-level tower: any conforming choice preserves the ledger, the menu is never empty, the completion induction, and the slicer that computes the strategy's inputs from the schematic | — |
| [`Interleave.lean`](Interleave.lean) | the block-level tower: the `BlockSched` class invariant over true mid-fill states (no slice-atomicity), the `BlockConforming` per-block menu with its anchored guard and escape certificate, and `init`/`progress`/`step`/`complete` — the per-block chooser, one open span at a time | `Planner.java`'s per-block placement loop, as the checker replays it |
| [`Braid.lean`](Braid.lean) | the stack-braid tower: `BraidSched` re-anchors the span class on the **window** (the rider prefix) and the per-slice open tops (`opensTops`/`stackSep`), so slices stay open across levels while `BraidConforming` puts blocks of all top-plane slices on the menu at once; riders carry their own corridors (`ContB`, whose anchor also admits the parked-pillar pin), slices over begun blockers park as the sealed suspension (`SealedOn`/`unseals` — Java's slice-granular unlock and forced pillar connection), gap-seeded rings wake as parked riders at their last drain's completion, the reservation rides as the untouched reserve (`ReserveUntouched`), and `init`/`progress`/`step`/`complete_flat` compose into the conditional `braid_buildable_on_foot` theorem | the checker's interleaved-trace validation, in the model's vocabulary |

`buildable_on_foot (schematic) (start)` assumes only physical facts: every block
sits at `y ≥ 0`; every schematic-gateless connected slice rests on the floor; the
start column is schematic-free and the player stands on the terrain rather than
underground (`0 ≤ start.y` — the same row as the build is fine, as in Java's
`PlannerTest` worlds; the terrain check is what puts the first slice on the floor,
so the walk in never has to climb). The slices, their
structure, every band rank, and the exterior are computed and proven from the
schematic itself. It concludes in a `WalkRun` ending with the schematic built.
The braid twin `braid_buildable_on_foot` carries the same premises, and its
corollary `braid_buildable_from_the_plain` discharges the start entirely: it
*constructs* one — feet on the terrain surface, one column west of the schematic's
western face — so nothing about the player is assumed at all.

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
block is forced — atop the block just placed — and every other unlocked pending
slice either keeps its reach guarantee through the span or keeps the anchored
no-strand fact at the span's end. On top of this sits
[`Interleave.lean`](Interleave.lean): the *choice* itself at block granularity.
`BlockSched` carries the class invariant at true mid-fill states — the ledger as
the checker's per-block world (`PeelSoundBlk`, the begun-slice discipline that
keeps every pending slice's static corridors provably open mid-build), the
one-open-span discipline, the anchor atop the last placement, and the escape
certificate (`EscapeCert`, the model twin of the Java planner's maintained
`escapeStance`/`escapeY`). `BlockConforming` is the per-block menu — ledger
recheck, anchored route, the per-block `preempt` guard, own-slice continuation,
wake coverage, and the fresh escape, all judged at the placement's own
post-state and re-established by identity, never transported. And on top of
*that* sits [`Braid.lean`](Braid.lean): the same tower with the one-open-span
discipline widened to the **open stack** — begun slices persist across levels
(footprints pairwise non-overlapping, `stackSep`, so every begun top stays
provably clear, `opensTops`), `braid_frontier` puts every top-plane begun
slice's frontier on the menu simultaneously with no delivery arm at all (the
route is the slice's own leave corridor at its frontier plane, reached by
descent from any height), and fresh `+1`/`+2` unlocks ride window cells as
`ContB` — the continuation shape bundled with its own escape corridor, carried
because a completed seed slice's leave charge can no longer re-derive it. The
reservation rides along the Java way: `ReserveUntouched` keeps every dangered
ring's reserve inside an untouched slice — exactly what slice-atomic plans do
implicitly — so a frozen slice is provably untouched (`begun_not_frozen`) and
thaws land in the span tower's own re-entry territory. Born-above dependents
park as the sealed suspension (`SealedOn`) until their blocker completes, then
re-land at the landing plane — directly at depth one, by Java's transient
pillar at depth two (`unseals`, the parked rider pin in `ContB`'s anchor). A
gap-seeded ring (no direct support anywhere, the seed two below) rides the
reserve's own wake arm while its drains pend and re-lands the same way at its
last drain's completion — the seed shape pinned at the landing plane, its
corridor the head-band flood of the ring's own rank, clean because the ring
was not waiting. The braid headline's driver is the **scaffold-free** induction
(`complete_flat`), which is the whole class from an exterior start: block steps
keep the scaffold set verbatim, and while nothing stands the invariant's pillar
arm is void, so every unsuspended slice is delivered and the selection lands on a
block item — the pillar tier is *dispatchable* at `σ.scaf = ∅` (`braid_mint` and
`mint_guard` place the first pillar themselves, exactly as Java's `scaffoldOnto`
does, its guard read at the item's own post-state) but is never the offer while
the class delivers. That is about *persistent* scaffold, not about placing
none: the pillar cells of a `gap`/`diag1`/`diag2` fit are jump-placed and broken
inside the placement's own run (`placeEntryBlock`, which is why `PlacedRun`
demands `σ'.scaf = σ.scaf`), so pillar-only schematics — a cap over a hollow
column, served from a wall top by its unique `diag1` fit — are built by this
driver with real scaffold placements and an empty scaffold set between steps. That is also what settles the anchor-born pillared
mint — with nothing standing, the menu's pillared exemption is void and the
invariant's own delivery disjunction covers the mint at the anchor plane. The
scaffold-bearing driver (`complete`) carries that one question as an explicit
hypothesis — but no longer as a *delivery*. The born-above mint is served by its
pillar's **base cell**: the fit's lowest cell, whose underside IS the fit's own
support and whose two head cells are clear (`lowCell_data`), reached by the base's
certified two-leg route and placed by one `Step.scaffold` (`BaseRoute`,
`placedPillarRun_of_base`, `braid_mint_based`) — Java's `scaffoldOnto`
jump-placing bottom-up, each cell raising the perch until the block is
side-placed off the pillar's top. Only that route is assumed (`progress`'s
`hbase`): a navmesh `Climb` to an exit stance no lower than the base, then one
non-ascending `Maneuver` onto it. That composite is the corpus-universal fact
(1,062,378 pillar decisions, no exception: the chosen base never above the feet,
`escY` never below them, a non-ascending floorless route from the escape stance
always present), and it is deliberately NOT `stanceReach == 2`
(`navmesh.connected(base, playerSuperposition)`, 97.97%) — that is
`pillarScore`'s best branch, and the fallbacks defer the base to the return
schedule, which is the same maneuver. Every certificate the item
carries is route-blind and shared with the exit route (`braid_mint_item`), its
corridors being the slice's own peel porch (`mint_porch`) and leave rank.
`bornAbove_undelivered` records why the *delivery* route was not a local fact: at
a scaffold-bearing state a mint born one above the anchor can sit in a shaft
sealed by its own built gate cells — ledger-legal, since a slice's cells in a
band's head row raise no charge in it — where every delivery arm's exterior
corridor at the anchor plane is gone even though the serve itself (a local flat
walk, or the raised walk over the gates with one terminal drop) is there.
`standingPin_undeliverable` sharpens the same question for the *standing* pin: at
a well-formed anchor state whose parked ring rests on a standing scaffold with a
second pillar on the one built column beside it, corridors are live at BOTH the
anchor and the raised plane and still no delivery arm holds — the serve climbs
the pillar wall onto the block's own cell, a raised approach no arm records — so
the pillared exemption cannot be repaired by bounding it with the feet plane, and
the pin's climb source (`ScafPin`'s `nb`) is column-forced but not
clearance-forced (`scafpin_source_column` against `scafpin_pin_off_fresh` and
`scafpin_source_witness_shallow`). Nor can it be *replaced* by Java's re-lock.
`Relocked` names Java's rule as Java keys it — on the fit's owed cells, PLANE-BLIND:
neither `handleProximityUnlock` (`Planner.java:522-568`, 99.2% of re-locks, pure
direct-face-contact geometry at `:527-544`, its `d1` pillar arm feet-guard-free at
`:602-605`) nor `handlePeelUnlock` (`:637-653`, `!anyImprinted`) tests an altitude,
and 760,315 of the corpus's 1,062,378 re-locks sit exactly AT the feet. It
transports across any placement off its slice (`Relocked.mono_insert`), and its
at-or-below-the-anchor bucket is delivered by the re-lock's own fit
(`relocked_low_delivered`). **The re-lock is now an ordinary gate.** `Gates` carries
Java's second gate population outright: the pillar cells `addScaffold` mints as
one-block slices (`SliceManager.java:909-950`) and `dependSliceOnScaffold` enters as
gates of the slice they were pillared for (`:981-983`), owed until SCAFFOLDED exactly
as a schematic cell is owed until BUILT. The pillar population's box is `pillarBox` —
the cells `scaffoldOnto` inserts (`Planner.java:672-693`), which reach the block's own
level because a lateral pillar stands *beside* its block — and `cells_mem_pillarBox`
bridges it to the five delivery shapes. `Committed` names the one scored candidate
(`pillarScore`, `Planner.java:711-747`) whose cells are owed, and
`gates_locked_of_committed` proves the criterion: a slice whose committed pillar cell
is owed-but-unplaced fails the ORDINARY `Gates` predicate — no plane test, no
`Pillared` conjunct, no exemption arm. **And the block menu reads it as one.**
`BraidConforming.gates` is `Gates schematic σ.built T (owed T) σ.scaf`, so a slice
`dependSliceOnScaffold` has locked is not on the block menu at all — Java's serve loop never
places a block from a locked slice. `PillarConforming.gates` stays PLAIN, and must: the pillar
item's subject is the scaffold cell `addScaffold` minted, and the slice it serves is precisely
the locked one. The class carries the population itself: `BraidSched`
takes `owed : Finset Pos → Finset Pos` and `committed` names, PER SLICE, the fit whose cells
`dependSliceOnScaffold` made gates of that slice and no other. The threading is keyed twice —
ON THE ANCHOR and ON STANDING SCAFFOLD.
`begun_relocked_uncommittable` refutes the unkeyed field `∀ T ∈ remaining, Relocked →
Committed owed T`: at the state `init` leaves for a two-block ground slice it contradicts
`begunGates`, because `Relocked` is an existential over fits and holds through a wholly
redundant `diag1` candidate beside a block that already rests on ground, where Java
registers the resting contact and never pillars (`Planner.java:527-544`). The keyed field
`atop < lvl T → Relocked → Committed owed T` — `handlePeelUnlock`'s plane test
(`Planner.java:640`) — survives it, since `braidLe` puts every begun slice a plane under
the anchor, and `mint_arm_of_gates` proves it still kills the exemption's mint half:
above the anchor a re-locked slice fails `Gates` outright, at or below it its own fit
delivers (`pillared_split_low`). `pillarBox_bornAbove_disjoint` is why the population must be
PER SLICE and not one global set — its disjointness argument reaches the begun stack only, and
its docstring carries the bug report for the rest — and `standingDep_of_scaf_fit` is why the
surviving half is standing only: the scaffold arm of `ShapeFits.ground_or_scaf_lateral` is
reachable through `lateral` alone, so its cells are empty. The second key is
`σ.scaf.Nonempty`, on the field itself, with `BraidSched.owedFlat` (nothing standing, nothing
committed) as its other half: the pillar gate is the *persistent* pillar's gate, so while no
pillar persists there is nothing for it to name — and that is what keeps the whole population
out of the scaffold-free driver, along which the owed-form and the plain `Gates` coincide. It
has to: a born-above `Relocked` slice already exists at the state `init` leaves (a cap over a
hollow column), and committing it would lock the very slice `complete_flat` builds by placing
that same cell transiently inside the cap's own run (`ShapeFits.placeEntryBlock`).

**The proof-side map is a FUNCTION OF THE STATE, and both keys run in both directions.**
`owedAt` is that function — `committedCells` where something stands and the slice is a live
above-anchor re-lock, `∅` everywhere else — and `exists_committed` is its packaging, so
`committed` and `owedLive` (a model name is never stale: standing scaffold, the anchor
strictly under it, and the live cell-owing fit it was read off) are both DEFINITIONAL at every
producer, with no transport lemma between states. This is not Java's persisted choice:
`acceptedCounter_commitmentAmbiguous` proves that two different exact names can inhabit the
same state. The map is also not monotone: the anchor rises past a named slice, and holding the
name would lock a slice the block menu has to serve.
Clearing on the anchor is the same Java test as naming on it (`Planner.java:639-640`) read the
other way — at or below the feet a freed slice is REGISTERED, never pillared — and the model's
at-or-below population needs no persistent pillar either, `relocked_low_delivered` serving it
from its own fit with the cells jump-placed inside the placement's own run. Four projections
spend the field: `gates_owed_of_le` (at or below the anchor), `gates_owed_of_flat` (nothing
standing), `gates_owed_of_not_relocked` (no cell-owing fit) and `gates_begun` (`braidLe` plus
the first), and between them every `BraidConforming` producer but the entry tier gets the
owed-form for free.

**The exemption is anchor-keyed, and its at-or-below half is gone.** The plane-blind
`σ.scaf.Nonempty ∧ Pillared` arm is retired: `BraidSched.deliv`, the menu's
`guard`/`wake`/`unseals`, `PillarConforming.guard` and every helper premise that mirrors
them now read `σ.scaf.Nonempty ∧ ((∃ h, StandingDep …) ∨ (k < lvl T ∧ PillaredMint …))`,
where `k` is the plane the obligation delivers at — `atop` for the class, the placement's
own `b.y + 1` for the menu. That is `handlePeelUnlock`'s plane test (`Planner.java:640`)
made explicit, and it deletes the mint half of the exemption for the whole
at-or-below-the-plane population: `pillared_split_low` delivers such a slice from its own
fit, so no obligation may excuse it. What survives is exactly two shapes — the standing pin
(`standingPin_undeliverable`'s irreducible half) and the mint born strictly above the plane
(`bornAbove_undelivered`'s), and `BraidSched.deliv_pure` retires the second wherever the
consumer holds the OWED-FORM predicate for the slice it is asking about: above the anchor a
re-locked slice fails it outright, so only the standing pin is left. **The guard family reads
that PURE form.** `BraidConforming.guard`, `PillarConforming.guard` and `unseals` take
`Gates schematic σ.built T' (owed T') σ.scaf` as their premise and exempt only the standing pin:
**seventeen pure sites against seven keyed.** On the guard family the premise is free for
`progress` — an *added* premise only weakens an obligation, so no selection tier moved. On
`BraidConforming.gates` it is not free, and what pays for it is THE PILLAR-TIER DISPATCH: a
pillar-locked slice cannot be a block item, so `progress_topped` hands it to the pillar tier
instead (`hlockfoot`). `owedLive` puts the live name strictly above the anchor and the tier's
own trigger — or a bare delivery, through `deliveredB_near_anchor` — puts it within one, which
is exactly `braid_mint_based`'s born-above premise. The dispatch is confined to
`σ.scaf.Nonempty` states, where `hbase`/`BaseRoute` already live and which `complete_flat`
never visits, so the headline stays outside it. Seven sites
stay keyed and each has one reason: `wake` (with `step`'s matching by-cases and the three
gap-seed helpers) because `gap_seed_mint`'s seed geometry needs the mint exclusion to rule out a
`diag1` over a standing pillar — `bornAbove_undelivered` territory; the `deliv` arm itself
because that is what `deliv_pure` consumes; and `relocked_flat` because the plane test is its
subject. The mint half is closed under a pillar
placement up to the standing half (`PillaredMint.mono_scaf_insert`) and delivery itself
rides a pillar placement unless the placed cell is one of the witness fit's own — in which
case `cells_y_ge` pins the served slice within a plane of it (`DeliveredB.mono_scaf_insert`),
which is where the keyed half is discharged.

One BUG REPORT still keeps `Relocked` a name
rather than a `deliv` suspension, carried in full at its site — in `relocked_flat`'s
docstring: the born-above half's serve is
`scaffoldOnto`'s travel to the pillar base (`Planner.java:657-699`), which the
model assumes as `progress`'s `hbase`/`BaseRoute` under a `σ.scaf.Nonempty`
premise, while `relocked_flat` shows the suspension is only ever taken at
`σ.scaf = ∅` — the fix is to discharge `BaseRoute`.

A second BUG REPORT remains on the pillar tier's *choice of fit*. (a) Java: `addScaffold`
mints the cells of the ONE candidate `pillarScore` chose and `dependSliceOnScaffold` gates the
slice on exactly those (`SliceManager.java:909-950`, `:981-983`), so the pillar Java builds is
the pillar the slice is locked on. (b) Now proven: `Committed` names EXACTLY
`(sh.cells b).toFinset`, not an arbitrary superset. The former `Committed.mono_owed` is gone,
so one commitment can no longer contain the cells of alternative fits. But exactness does
not imply identity: `acceptedCounter_commitmentAmbiguous` proves that the same state and
slice admit two different exact commitments, including the bad/good pair above. Thus
`committedCells`/`owedAt`'s `Classical.choose` cannot be treated as Java's choice, and merely
reselecting `PillarConforming` from `hW.committed` would only make two proof-side arbitrary
choices agree. The fix must carry selection history (chosen `b`, shape, and residual owed
cells) through `BraidSched`, or formalize the deterministic Java scan and score. Only then
can the locked dispatch prove that it places a cell of the actual owed pillar.

**The reunion menu.** `Conforming`'s two positional guards each carry a wide arm
(`Strategy.lean`'s `AccessAll` over `Rules.lean`'s `AccessibleFrom`): the chosen
slice may be entered *above* the feet when it is accessible from them by a
navmesh climb or the full return maneuver, and every other unlocked, unsuspended
slice must stay accessible from the perch the placement forces — the anchored
no-strand guard, judged at the literal post-placement state, which is exactly the
state the service lands in (the invariant is re-anchored from each choice's own
guard, never transported — accessibility does not survive placements in general).
The widened menu is executable movement end to end: `Step.climb` is the navmesh's
single move as physics, and `climb_run`/`access_place`/`access_serve_slice`
compile every arm of an `AccessibleFrom` route into the same walk-run form the
shape entries produce. The wide arms are what make the menu contain the Java
planner's reunion-form choices; the landing-row arm alone does not.

**Scaffolding.** There is no scaffold menu: scaffold is never chosen by the
strategy, only laid by the execution of a chosen slice — the delivery shapes'
pillar cells (`gap`/`diag1`/`diag2`), jump-placed feet by feet on the way up and
broken behind (every span ends scaffold-free), plus the one transient feet
scaffold of the at-feet-jump exit. Scaffold physics
(`Step.scaffold`/`unscaffold`): never in a schematic cell, never over an unbuilt
work's gate box (the `addScaffold` gate), solid to stand on, **passable for
corridors** (`openCol` reads the built set only — a scaffold never seals an
escape). A shape whose pillar cell is gated on unbuilt schematic is `Waiting` —
the suspension, not an error. The Java planner additionally mints *persistent*
scaffold works (`addScaffold` slices scheduled through the same ledger as
schematic blocks); the proven tower models only the transient pillars — the
persistent-scaffold-work axis is the checker's territory today.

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
is the substantive per-block guarantee.

```sh
# Java side: dump every validated plan (PlannerTest + PlannerFuzzTest)
JAVA_HOME=... ./gradlew test --tests 'baritone.builder.Planner*' \
    '-Dbuilder.traceDump=/path/to/traces'
# Lean side: replay each trace's slice order against the menu
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$PWD":/work -v /var/tmp/baritone-lean/lake:/work/.lake \
    -v /path/to/traces:/traces -w /work builder-lean4 \
    sh -c "lake build conformance && ./.lake/build/bin/conformance /traces"
```

**Ingestion normalizes the vertical frame.** The dumper writes whatever absolute
altitudes its Java test world happened to use — in both corpora the terrain plate
sits at `y = 0` — while the model's ground is the infinite plane below `y = 0`,
which puts the plate at `y = -1` and the schematic at `y ≥ 0`. `parseTrace`
therefore translates the whole trace vertically as it reads it, so the terrain top
lands on the ground row: the world, the plan, the feet hints, the escape planes and
every coordinate inside the certificates all move together (the certificates' two
`Bool`s are level *bonuses*, not levels, and do not). A trace with no terrain has no
plate to place and is left as written.

This is a convention fix, not a semantic one, and it is *the frame the end theorems
quantify over*. `Reflect.lean`'s `terrain_ground_row` shows that an empty starting
build forces every ingested terrain cell to `y = -1`, and `oShift_eq_zero` turns
that into `oShift t = 0`; the menu-leg end theorems (`replay_menu`, `serve_item`,
`replay_render`, `replay_physics_exact`) are stated under those hypotheses together
with `hpos : ∀ p ∈ t.blocks, 0 ≤ p.y`. Ingested in the dumper's raw frame no corpus
trace satisfied them, so the corpus was not a witness for that leg; normalized, it
is. Nothing about the *verdict* changes: a uniform vertical translation is a
symmetry of the movement pass (raw coordinates, every test relative) and commutes
with the order pass's own `shift`, which now computes to zero. Both corpora were
swept before and after — 91,004 and 91,010 traces — and every verdict line is byte
identical. The visible difference is only in diagnostics, which now quote cell
coordinates in the normalized frame.

**The ingestion contract is part of the verdict.** `parseTrace` puts the plate's
top row on the ground; `Conformance.ingestOk`, which `replay` runs before anything
else, asks for the rest of the shape the model's ground admits — a non-empty
terrain, every cell of it at `y = -1`, and the start standing on it. A trace that
fails it is *skipped*, as an input-contract violation rather than a plan defect.
Because that shape is now decided rather than assumed, the ingestion hypotheses come
off the end theorems: `Reflect.replay_physics_exact_of_pass` and
`Reflect.replay_menu_of_pass` state the same conclusions at
`σ₀ = ⟨∅, ∅, toPos t.start⟩` with `Conformance.replay t = .pass x k n` as their only
hypothesis, so what the sweep decides is the whole of what they ask. All 182,014
traces of the two corpora satisfy the contract, and every verdict line is byte
identical to the sweep taken before it existed.

Each placement line carries the Java planner's superposition feet hint, its
escape certificate — the witness chain (reachable exit stance whose plane
floods to the exterior, landing corridor at or below it, climb by walk
connectivity) for the claimed plane — and the maintained escape guarantee
(stance + plane), all verified by a block-granular movement pass against the
exact built set (partial slices included), alongside the plan's walks,
placements, and return corridors. The positional side-conditions are therefore
judged at verified facts of the built world, and nothing positional rides on
Java's word. Scaffold lines are checked too: physics and escape emission in
the movement pass, the `addScaffold` gate (never a schematic cell, gate box
built) in the order pass; scaffolds then count as footing for the guard's
climbs but never seal a corridor — the model's exact semantics.

The trace carries no snapshot of Java's registry. What the passes check instead is the
action itself, re-derived: the movement pass takes the actual player position as the
stance and re-tests the stance repertoire, support face, landing headroom and gate box
from the world; the order pass tests the placed block's slice gates, peel eligibility,
direct-support reservation and pillar lock against the reconstructed ledger. The
**pillar lock** — no block of a pillar-locked slice may be placed — is tested at every
placement, unscoped.

The **owed population** the guard below quantifies over is likewise reconstructed from
the built set, never read off Java: every unbuilt block of an admitted slice is in,
whether or not Java has minted work for it, which is what makes the guard stronger than
Java's own imprinted-work descent check. One narrowing is deliberate and provisional —
`Data.javaGatesOk`, Java's whole-slice reading of the gate map, where the model's own
quantifier (`Gates`, in `PillarOperational.guard`) is per block. That is flagged in the
source as a phase-2 adjudication point: if the model demands the wider domain, dropping
it strengthens the guard and gets its own corpus re-run.

The menu also carries the **anchored no-strand guard** (`strandReason`): every
placement must leave the player — atop the fresh block, by the placement's own
physics — with a climb or a descending-return route to every owed block (the
pending, unlocked, unsuspended work minted at or below its unlock instant's
verified plane), the emitted escape retained only while its stance stays
climb-reachable from the new perch. It is judged once the placement's own `K`
lines have been read, because Java records the commitments of the unlock sweep
synchronously inside `placeWork`: a slice this very placement re-locked behind a
fresh column is not work the placement had to keep reachable. And it is judged at
**burst boundaries**: a `placePillarBundle` run raises a column, serves one block
and hands the scaffold set back unchanged, with no scheduler decision anywhere
inside — Java has no loop top there, and the model presents no such state
(`complete_flat` visits only `σ.scaf = ∅`; the interior lives inside
`placeEntryBlock`'s run, where `Inv` physics holds and menu judgments do not).
The guard is therefore held across the burst and discharged the instant the
scaffold set empties, against that closing state, from the perch atop the block
the burst served. Only the trace offers the interior instants at all, because
`dumpTrace` snapshots every placement; interior *physics* is not deferred, the
movement pass walks every cell of every burst. A guard still outstanding at the
end of a trace is its own failure, so a torn burst — a deleted or truncated-away
vanishing — is rejected by the order pass on its own, not only by the movement
pass's standing-scaffold check.

Deferring judgment across a burst is only sound if the burst is one act, so the
**burst's shape is verified rather than assumed**. The order pass records, at the
scaffold that raises a column's first cell, which committed column the burst is
running; every cell the burst raises must be a residual of *that* column and no
other; inside the burst the only admissible schematic placement is that column's
own target, and only one such placement may occur; no walk and no return maneuver
may run between that placement and the vanishings, so the act breaks its column from
the perch the placement left the player on; and at the vanishing that empties
the scaffold set, that placement must have happened. This is Java's own assertion —
`placePillarBundle` throws if a bundle grows the build by anything but one block,
because one block is the unit a scheduler step grows by — turned into a check, so
the interior of a burst (the one span no other judgment reaches) cannot hide work.
The Lean side reads it back: `BurstSide` is the per-step statement, a burst's
menu item is the *pillar choice* (`PillarChoiceSide` at the column's target, at the
opening state) plus the single block it serves, and `Reflect.replay_burst_atom`
concludes that the whole act is one `PlacedRun` — the model's block-tier run — taken
at the burst's own opening state. `Reflect.replay_burst_window` adds where that act's
*obligations* are judged: the checker's ledger does not move across the burst's interior,
so the serve is adjudicated on the data the burst opened with, and the closing vanishing
re-bases the tracked window/anchor pair to exactly the model's `windowStep` at the served
block, which is the state and the window the held delivery and residency obligations
discharge against. The untouched reserve and the entry seal used to be skipped for a burst
target — their two tests sat behind a scaffold-free guard and so were asked at no state at
all for the block a burst serves — and that guard is gone: both are asked at every
placement, and since each reads only the built world, the begun set and the pending list,
and the interior freezes all three, asking them at the mid-burst placement asks them at the
burst's opening state. `Reflect.replay_burst_sep_entry` reads the two back as
`BraidConforming`'s `sep` and `entrySeal` there. What a burst serve still lacks before it is
an ordinary block item is the ledger half and the delivery half re-run at the closing
state — an assembly, not a missing test.
`conformance --menu <trace> <k>` evaluates
the whole menu counterfactually at an instant; on the pinned reunion test at
the all-`X` instant it reports M and S on the menu and B off it *solely*
because placing B strands the player below the owed work — the descent
invariant, recognized from the world alone. This guard is the checker mirror
of `Conforming`'s `AccessAll` arms.

**What the checker carries vs. what the proofs carry.** The theorems never
consult traces; the checker's load-bearing roles are exactly: (1) bridging the
unverified Java to the proven menu at all — its choices are checked against
the menu, trace by trace; (2) the *persistent* delivery pillars — real plans
interleave pillar scaffolds as separate steps and walk over them
(superposition footing), where the proven classes bundle the pillar into one
placement run and break it behind; (3) its own
honesty — the guard judges
at Java's emitted feet/escape data, so that emission is movement-verified.
The guard's routes run over the real solid world plus exactly two entitlement
footings, both facts of the planner's real repertoire: **owed cells** (place
owed work under your own feet on the way — build-as-you-climb, exercised by 8
fuzz traces and nothing in `PlannerTest`) and **delivery pillars** (beneath
each stance of each owed work, the vertical run of free, non-schematic,
gate-clean cells grounding out on solid — what `scaffoldOnto`/
`dependSliceOnScaffold` may erect to serve that work, and nothing more:
gate-cleanliness forbids scaffolding over unbuilt work, stance attachment
forbids free travel towers). Under these the full corpus is clean — 90,999
traces, 0 skips, **0 fail** — while the demo's stranding placement stays off
the menu. The honest model note: the delivery-pillar footing is the checker's
rendering of the *scaffold-work axis* the proven tower does not yet model
(its shapes carry only the 1–2-cell solid-support pillars); threading
persistent scaffold works through the model is the scheduled port.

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
