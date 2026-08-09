import Proof3Splitters
import Progress
import Interleave
import Braid
import Reflect

open Proof3Splitters

-- Final tree-level / original-state theorems.
#print axioms Proof3Splitters.not_all_realThreeSplitters

-- Plus-proximity model with a teleporting return: order-free invariants, the maxY
-- invariant with suspension (reach-or-wait), unconditional progress and completion for
-- every conforming strategy, and the wait-graph acyclicity.
#print axioms Builder.gateBox_of_skyBox
#print axioms Builder.Inv.openSky
#print axioms Builder.air_of_unbuilt_gate
#print axioms Builder.shape_exists
#print axioms Builder.shape_fresh
#print axioms Builder.ShapeFits.execute
#print axioms Builder.dirt_bound
#print axioms Builder.Reach.mono
#print axioms Builder.waiting_evolve
#print axioms Builder.SchedInv.init
#print axioms Builder.SchedInv.service
#print axioms Builder.SchedInv.progress
#print axioms Builder.SchedInv.complete
#print axioms Builder.buildable_conforming
#print axioms Builder.no_wait_cycle
#print axioms Builder.buildable

-- Return-maneuver layer: level walks, the band flood, peel accessibility.
#print axioms Builder.openCol_of_unbuilt
#print axioms Builder.openCol_above_completed
#print axioms Builder.FloodReach.escape
#print axioms Builder.mem_erasedUpTo_iff
#print axioms Builder.peel_enter
#print axioms Builder.peel_access
#print axioms Builder.peel_leave

-- The return maneuver as a walk: leave along the persisting entry path, free exterior
-- descent, enter along the target's path.
#print axioms Builder.Escape.walk_out
#print axioms Builder.Escape.walk_in
#print axioms Builder.walk_atop
#print axioms Builder.erased_unbuilt_after
#print axioms Builder.return_maneuver

-- The band ordering in slice form, and the peel ledger as a state invariant:
-- preservation under eligible service, and sufficiency for every entry and leave.
#print axioms Builder.leave_access
#print axioms Builder.PeelSound.service
#print axioms Builder.PeelSound.reach
#print axioms Builder.PeelSound.leave
#print axioms Builder.peel_return

-- Walk-justified runs: every teleport in a run carries a walk, and every fitting shape
-- executes behind one.
#print axioms Builder.WalkRun.toRun
#print axioms Builder.WalkRun.of_head_walk
#print axioms Builder.ShapeFits.executeWalk

-- The block-granular refinement: single-block physics, a slice filled cell by cell,
-- and the anchored accessibility (preempt rides every placement of the span).
#print axioms Builder.placed_against_solid
#print axioms Builder.frontier_edge
#print axioms Builder.slice_tops_air
#print axioms Builder.fill_slice
#print axioms Builder.ShapeFits.placeEntryBlock
#print axioms Builder.ShapeFits.executeBlocks
#print axioms Builder.span_access

-- The access route, executed: climbs are climb events, the return maneuver is one
-- walk-justified teleport, and every arm of the anchored no-strand guard's
-- `AccessibleFrom` places its block — the widened menu stays honest movement.
#print axioms Builder.Climb.endpoint
#print axioms Builder.climb_run
#print axioms Builder.walk_to_landing
#print axioms Builder.access_place
#print axioms Builder.access_serve_slice

-- The mount and the full physically-executed scheduler step.
#print axioms Builder.porch_exists
#print axioms Builder.mount
#print axioms Builder.peel_service

-- The stance-free approach: both bands open for any pending slice; side stances mount
-- from the band above.
#print axioms Builder.PeelSound.reach_above
#print axioms Builder.peel_enter_above
#print axioms Builder.mount_lateral
#print axioms Builder.peel_service_lateral

-- Scaffolding is exempt from the peel order, as facts of the model: soundness and
-- corridors are indifferent to scaffold placement.
#print axioms Builder.PeelSound.scaf_indifferent
#print axioms Builder.Escape.scaf_indifferent

-- The minted scaffold Work: every gates-complete block is a jump place or scaffoldable
-- beneath; a gate-clean scaffold cell cannot invade a pending schematic Work's full
-- plus, and no schematic dependent of the minted Work is ever already built.
#print axioms Builder.jump_place_or_scaffoldable
#print axioms Builder.scaffold_sky_safe
#print axioms Builder.mint_no_built_dependent

-- Kind-sensitive Work proximity: scheduling is uniform, while schematic Works protect
-- the full plus and jump-only scaffold Works protect only their two vertical cells.
#print axioms Builder.GateSoundW.place
#print axioms Builder.openSky_schematicWorks
#print axioms Builder.openJumpColumn_scaffoldWorks

-- The excuse: the proximity/peel cycle pardoned, with no side condition — the excused
-- invariant is maintained and still delivers every entry and leave; the two service
-- theorems run on it.
#print axioms Builder.PeelSound.toE
#print axioms Builder.PeelSoundE.service
#print axioms Builder.PeelSoundE.reach
#print axioms Builder.PeelSoundE.leave
#print axioms Builder.PeelSoundE.reach_above

-- The body discipline: eligibility over the two body bands only — the cycle-creating
-- leave-rank check was never needed. Maintained, sufficient in both directions, and
-- progress holds unconditionally: min-level max-rank is always serviceable.
#print axioms Builder.PeelSoundB.service
#print axioms Builder.PeelSoundB.reach
#print axioms Builder.PeelSoundB.leave
#print axioms Builder.PeelSoundB.reach_above
#print axioms Builder.menu_mono
#print axioms Builder.span_linearize
#print axioms Builder.Conforming.ledger
#print axioms Builder.HasPeel.unique
#print axioms Builder.HasLeaveRank.unique
#print axioms Builder.peel_progress

-- The continuation service (proximity unlock, stance on the seed), the reservation
-- that dissolves the horrible ascend counterexample, and the gap-seeded wake that
-- serves a broken ring through its own head-band touch corridor.
#print axioms Builder.peel_continue
#print axioms Builder.reserved_below
#print axioms Builder.peel_reenter
#print axioms Builder.peel_wake

-- The conforming class: the strategy is a black box over the menu of Java-rule
-- conforming choices; any choice preserves the entire ledger.
#print axioms Builder.DangerHold.mono
#print axioms Builder.Atomic.service
#print axioms Builder.Conforming.reserved
#print axioms Builder.Conforming.psound
#print axioms Builder.Conforming.serve_low
#print axioms Builder.WalkReach.mono
#print axioms Builder.waiting_evolve_walk
#print axioms Builder.Conforming.serve
#print axioms Builder.Held.mono
#print axioms Builder.not_held_iff_elig
#print axioms Builder.Serviceable.mono
#print axioms Builder.ShapeFits.ground_or_scaf_lateral
#print axioms Builder.ShapeFits.ground_of_pending
#print axioms Builder.WalkSched.service

-- Progress: the menu is never empty, unconditionally. The bottom thaw — a
-- minimum-level pending slice is never frozen — is a level comparison once reserves
-- are direct supports: a reserve sits one below its ring, every drain two below, so
-- no freeze reaches the minimum. Rings with no direct support to reserve carry their
-- own wake: the head-band corridor sweeps their footprint to the depth-two seed.
#print axioms Builder.no_direct_support_seeded
#print axioms Builder.min_level_unsuspended
#print axioms Builder.bottom_thaw
#print axioms Builder.WalkSched.available
#print axioms Builder.WalkSched.progress

-- Completion, on foot, for the whole conforming class: the induction over the class
-- step, the ground-served first placement from the exterior start, and the composed
-- end-to-end theorem.
#print axioms Builder.WalkSched.done
#print axioms Builder.WalkSched.complete
#print axioms Builder.ground_shape
#print axioms Builder.WalkSched.init
#print axioms Builder.walk_buildable_conforming

-- The slicer: the strategy's inputs computed and proven from the schematic — the
-- flood-fill components with their structure, the drained-band rank existence, and
-- the final theorem from the bare schematic and its physical premise alone.
#print axioms Builder.theSlices_good
#print axioms Builder.theSlices_conn
#print axioms Builder.theSlices_disj
#print axioms Builder.theSlices_cover
#print axioms Builder.band_drains
#print axioms Builder.theSlices_rkP
#print axioms Builder.theSlices_rkL
#print axioms Builder.buildable_on_foot

-- The block menu is never empty while the build is incomplete (block-granular reading).
#print axioms Builder.block_menu_nonempty

-- §9.6 liveness-hint: order-independent wake, both grounded mechanisms.
#print axioms Proof3Splitters.OriginalState.wake_downgraded_grounded
#print axioms Proof3Splitters.OriginalState.stanceProbe_wakes
#print axioms Proof3Splitters.OriginalState.cutProbe_wakes
#print axioms Proof3Splitters.OriginalState.stanceProbe_wakes_concrete

-- §9.6 mechanism dichotomy: exhaustive cases on the placement.
#print axioms Proof3Splitters.OriginalState.placement_trichotomy
#print axioms Proof3Splitters.OriginalState.severs_abandonedComponent
#print axioms Proof3Splitters.OriginalState.downgrade_mechanism
#print axioms Proof3Splitters.OriginalState.severed_fires_probe
#print axioms Proof3Splitters.OriginalState.mechanism_fires_probe
#print axioms Proof3Splitters.OriginalState.downgrade_woken

-- §9.6 probe-count bound: ≤4 cut probes (+1 stance), ≤5 total.
#print axioms Proof3Splitters.OriginalState.graph_degree_le_four
#print axioms Proof3Splitters.OriginalState.cutProbe_count_le_four
#print axioms Proof3Splitters.OriginalState.probeOrigins_ncard_le_five

-- §9.5 keep-upper discharge of the D≠S one-ping co-location.
#print axioms Proof3Splitters.OriginalState.cutGraph_reachable_of_upper
#print axioms Proof3Splitters.OriginalState.cutPing_redundant_of_upper

-- The decidable menu (Progress.lean's final section): the bounded flood is exact
-- against the proven `FloodReach`, the bounded ranks against `HasPeel`/`HasLeaveRank`,
-- the ledger menu and the reservation are decidable outright (`ledgerStep_iff`,
-- `reserveFor_iff` — no side conditions, the box computed from the cells in play), and
-- a passing span replay linearizes (through `span_linearize`) to a ledger-conforming
-- completion order.
#print axioms Builder.floodB_sound
#print axioms Builder.floodB_complete
#print axioms Builder.peelB_sound
#print axioms Builder.peelB_complete
#print axioms Builder.leaveB_sound
#print axioms Builder.leaveB_complete
#print axioms Builder.elig_iff
#print axioms Builder.reserveFor_iff
#print axioms Builder.ledgerStep_iff
#print axioms Builder.replayB_sound

-- The per-block chooser (Interleave.lean): the block-level class invariant grounds at
-- the exterior start, its menu is never empty, any menu block's placement run executes
-- and re-establishes the invariant, and the completion inducts on the unbuilt-cell
-- count — one walk-justified `placeBlock` per step.
#print axioms Builder.BlockSched.init
#print axioms Builder.BlockSched.progress
#print axioms Builder.BlockSched.step
#print axioms Builder.BlockSched.complete

-- The stack braid (Braid.lean): co-open slices across levels, blocks interleaved
-- among them, the window-anchored invariant grounds at the exterior start, every
-- top-plane begun slice's frontier is on the menu at once, sealed and gap-seeded
-- slices park and re-land as pinned riders at their blockers' completions, any menu
-- block re-establishes the invariant with the window stepped, and completion inducts
-- on the compound (unbuilt-cell + pillar-candidate) measure — a block step decrements
-- the first summand, a pillar step (`stepPillar`) the second. The composed headline's
-- driver is `complete_flat`, the scaffold-free induction, and
-- scaffold-freeness is self-sustaining (block steps keep the scaffold set, the pillar tier
-- is only offered at a scaffold-bearing state). `CornerServedAt` is derived there:
-- a corner needs a `StandingDep`, whose support must be persistent scaffold, impossible
-- in a flat state. The scaffold-bearing driver
-- (`complete`) keeps the pillar-world residue `hbase` as an explicit hypothesis — the
-- born-above mint's PILLAR BASE has its certified route (`BaseRoute`: a navmesh climb to an
-- exit stance no lower than the base, then one non-ascending travel leg onto it), which the
-- pillar tier consumes in place of a delivery. The
-- entry-mint standing-dep bound is gone: the co-level lateral bearer delivers through
-- `ContB`'s pin from its own leave rank (`contB_colevel_standing`), the raised sites feed
-- it or bound it by the level discipline, and a fresh-gated standing dep serves as a seed
-- shape.
#print axioms Builder.BraidSched.init
#print axioms Builder.BraidSched.progress_topped
#print axioms Builder.BraidSched.progress
#print axioms Builder.BraidSched.step
#print axioms Builder.BraidSched.complete
#print axioms Builder.BraidSched.complete_flat
#print axioms Builder.deliveredB_firstLanding_upper_mem
#print axioms Builder.BraidSched.firstLanding_access
#print axioms Builder.theSlices_good_of_bottom
#print axioms Builder.braid_frontier
#print axioms Builder.braid_entry
#print axioms Builder.CornerServed.at
#print axioms Builder.cornerServedAt_of_scaf_empty
#print axioms Builder.mem_livePillarCandidates_iff
#print axioms Builder.shapeFits_pavedSupport_of_charge
-- Retired route audit: these exact finite equivalences remain checked, but no
-- scheduler or headline theorem assumes `DeepPavedTies`.
#print axioms Builder.tiePaved_iff_tiePavedB
#print axioms Builder.deepPavedTies_iff_deepPavedTiesB
#print axioms Builder.braid_buildable_on_foot
#print axioms Builder.braid_buildable_from_the_plain
#print axioms Builder.braid_buildable_operational_of_progress
#print axioms Builder.braid_buildable_reachable_of_progress
#print axioms Builder.braid_buildable_historical_of_progress

-- The pillar port (in flight): the scaffold pin and its executor, the grounded
-- discipline, the mint suspension, the fit conversions, and the pillar step.
#print axioms Builder.scafpin_entry
#print axioms Builder.slice_cardinal_neighbour
#print axioms Builder.scafpin_source_column
#print axioms Builder.scafpin_pin_off_fresh
#print axioms Builder.scafpin_pin_col_off_fresh
#print axioms Builder.scafpin_source_witness_shallow
#print axioms Builder.standingPin_undeliverable
#print axioms Builder.ScafGrounded.mono
#print axioms Builder.Pillared.mono_insert
#print axioms Builder.cells_mem_candidates
#print axioms Builder.cells_y_ge
#print axioms Builder.ShapeFits.mono_scaf_insert
#print axioms Builder.ShapeFits.convert_hit
#print axioms Builder.BraidSched.stepPillar

-- The residency certificate (the §15 narrowing "Residency in the cert obligation"):
-- Java's maintained escY as a cert conjunct — the exit plane covers every
-- scaffold-suspended slice; flat cert when no scaffolds stand.
#print axioms Builder.PillaredMint.toPillared
#print axioms Builder.StandingDep.toPillared
#print axioms Builder.Pillared.mint_or_standing
#print axioms Builder.StandingDep.of_state_eq
#print axioms Builder.mint_standing_bound
#print axioms Builder.ResidentCert.toEscapeCert
#print axioms Builder.ResidentCert.filter_completion
#print axioms Builder.EscapeCert.resident_of_noscaf

-- The parked follow-up executors: a one-low state's carried payload is a conforming
-- item at the literal feet — the gap dependent as a block item (a single placement,
-- no maneuver), the diag2 upper cell as a diag1 pillar item over the standing lower.
#print axioms Builder.braid_followup_block
#print axioms Builder.braid_followup_pillar

-- The mint executor and its residency machinery (wall 5's kill): the resident exit
-- run, the owed-vs-delivered dispatch at a freshly minted cell, the mint guard's
-- delivery transport across the scaffold insertion, and the executor itself — a
-- fifth-armed slice is delivered or its pillar's bottom cell is a conforming item.
#print axioms Builder.ResidentCert.exit_run
#print axioms Builder.approach_le_of_support
#print axioms Builder.block_le_of_support
#print axioms Builder.mint_guard
#print axioms Builder.mint_born_delivered
-- Round-89: the killed-block re-fit (`box_arm_enum` at the post-scaffold state) — a
-- `Waiting` fit killed by a scaffold-only placement re-fits low on the fresh cell as a
-- `StandingDep`/`PillaredMint`; the standing-conjunct sites split it off at the flip.
#print axioms Builder.killed_refit
-- The shared leave-corridor escape at a chosen slice cell: `braid_mint`'s exit run and
-- `filter_completion_blk`'s `hescbcol` both consume it (one derivation, both sites). Its
-- co-level lateral consumer is `contB_colevel_standing`: a standing dependent one plane
-- above its level pins as a `ContB` rider off the bearer's own leave rank.
#print axioms Builder.slice_leave_escape
#print axioms Builder.contB_colevel_standing
-- The mint item and its two routes in. The base cell's own data (`lowCell_data`: its
-- underside IS the fit's support, both head cells clear) makes the record assembly
-- route-blind (`braid_mint_item`), so the exit walk-in (`braid_mint`, needing an exit at
-- the block's plane) and the base route (`braid_mint_based`, `BaseRoute` — the corpus's
-- universal fact about `scaffoldOnto`'s chosen base, its reach and its deferral alike)
-- share it.
#print axioms Builder.lowCell_data
#print axioms Builder.placedPillarRun_of_mount
#print axioms Builder.BaseRoute
#print axioms Builder.placedPillarRun_of_base
#print axioms Builder.mint_porch
#print axioms Builder.braid_mint_item
#print axioms Builder.braid_mint
#print axioms Builder.braid_mint_based

-- Births are foot-level, the vertical bound: a placement never completes the
-- cleanliness of a fit whose block sits three or more planes above it — the dirty
-- cell would put the placement inside the fit's own support's gate box, and
-- GateSound covers built and scaffold supports alike.
#print axioms Builder.gateBox_down_of_downdown
#print axioms Builder.born_support_gated

-- The residency dispatch at block sites (the hres legs, closed from the state):
-- suspensions transfer back across a placement (seals and freezes monotone, holds
-- untouched), gates completing at the placement seed a fresh shape on it, a waiting
-- fit whose last dirty box cell was the placement pins level with it, and the pin's
-- corridor is the placement's own, stepped once through the fit's free column.
#print axioms Builder.colAdj_of_side_col
#print axioms Builder.colPos_self_of_lev
#print axioms Builder.SealedOn.mono_insert
#print axioms Builder.SealedOn.of_filter
#print axioms Builder.SealedOnCol.toSealedOn
#print axioms Builder.gate_disjoint_cols
#print axioms Builder.BraidSched.stackSep
#print axioms Builder.BraidSched.not_begun_of_sealedOn
#print axioms Builder.born_pin_delivered
#print axioms Builder.gap_seed_mint
#print axioms Builder.gap_seed_endgame_serve
#print axioms Builder.block_resident_dispatch

-- The thaw machinery, self-contained: a gates-complete dangered ring's reservation
-- lands on the gap-seeded arm (the reserve cell sits in a ring block's own gate box),
-- and a reserve-suspended slice thawed by completing its last holder sits at most one
-- above it — the deep leave charge is `Drains` verbatim, derived gap-seeded, refuted
-- by the certificate's own premise.
#print axioms Builder.gates_dangerhold_gapseeded
#print axioms Builder.gates_draining_release_gapseeded
#print axioms Builder.Drains.target_one_above_perch

-- The anchor-local hardening's establishment facts: gate-birth and freeze-flip pin a
-- slice to the placement's planes, standing witnesses back-transport and bound their
-- slice by their plane, the wide thaw bound admits the deep leave charge at equality,
-- and holds and freezes witnessed over a filtered pending list hold over the full one.
#print axioms Builder.gates_insert_level
#print axioms Builder.Frozen.insert_of_notMem
#print axioms Builder.frozen_flip_level
#print axioms Builder.StandingDep.of_insert_built
#print axioms Builder.StandingDep.lvl_le_plane
#print axioms Builder.StandingDep.plane_le
#print axioms Builder.thaw_bound_wide
#print axioms Builder.frozen_thaw_sharp
#print axioms Builder.Held.of_filter
#print axioms Builder.Frozen.of_filter

-- The arm enumeration: a gates-complete untouched slice at a solid gate-box cell
-- always offers a mint fit or a walk-reach at its plane or one above — the box
-- geometry closing every blocking pattern; what survives above a low window is
-- exactly the corner the executors carry as their one interim dispatch.
#print axioms Builder.box_arm_enum

-- The tier supply: the de-raised standing package discharged from the tier's own
-- level-max selection — no raise, no corridor, no route data; the scaffold-bearing
-- residue with every arm dead is the carried corner.
#print axioms Builder.cov_supply

-- The raised exit at completions: the filtered residency certificate built from the
-- completing item's feet-bounded dispatches with the exit covering what the completion
-- unseals; the ordinary landing serving a standing dependent from a covering exit
-- (walk in along the corridor, land in the stance, place — no climb, no launch); and
-- the box-local mount, one protected ascent onto a pillar beside the fresh perch.
#print axioms Builder.ResidentCert.filter_completion_raised
#print axioms Builder.standing_landing
#print axioms Builder.standing_local_mount

-- The gap dependent's follow-up residency certificate (`braid_mint`'s `hblk`), built at
-- the composite double-transition state (block `b` placed AND gap scaffold `b.down` laid),
-- and the double-transition kill that discharges its `Waiting` flip.
#print axioms Builder.killed_refit_blk
#print axioms Builder.ResidentCert.filter_completion_blk

-- The keystone, state form: at any braid state every pending, gates-complete,
-- unsealed, unsuspended, non-pillared slice sits at most one plane over the anchor —
-- the delivery arms are all anchor-local.
#print axioms Builder.pending_near_anchor

-- The altitude invariant: Java's imprint gate as one predicate (`Minted`), the plane-blind
-- scaffold re-lock (`Relocked`), and the sharp bound — a minted pending slice sits at or
-- below the anchor unless it is scaffold-suspended, either re-locked over owed pillar cells
-- or resting on a standing pillar. The two suspended arms are exclusive: `¬ PillaredMint`
-- on the standing arm is what keeps a re-locked slice from escaping through it.
#print axioms Builder.Minted
#print axioms Builder.Relocked
#print axioms Builder.relocked_flat
#print axioms Builder.menu_altitude

-- The re-lock's two structural facts: it transports across any placement off its slice
-- (`PillaredMint.mono_insert`/`Relocked.mono_insert`), and the at-or-below-the-anchor bucket
-- (764,491 of the corpus's 1,062,378 re-locks, 760,315 exactly AT the feet) is DELIVERED by
-- the re-lock's own fit.
#print axioms Builder.PillaredMint.mono_insert
#print axioms Builder.Relocked.mono_insert
#print axioms Builder.relocked_low_delivered

-- THE RE-LOCK, AS ORDINARY LOCKEDNESS. `Gates` now carries Java's second gate population:
-- the pillar cells `addScaffold` minted for the slice and `dependSliceOnScaffold` entered as
-- its gates (`SliceManager.java:909-950`, `:981-983`). `pillarBox` is the box that population
-- lives in — the cells `scaffoldOnto` inserts (`Planner.java:672-693`), which reach the
-- block's own level because a lateral pillar stands BESIDE its block; `cells_mem_pillarBox`
-- is the bridge from the delivery shapes. `Committed` names one exact candidate's cells as
-- owed, and `gates_locked_of_committed` is the acceptance criterion, machine-checked: a slice
-- whose committed pillar cell is owed-but-unplaced fails the ORDINARY `Gates` predicate — no
-- plane test, no `Pillared` conjunct, no exemption arm, no `Relocked` notion. Which exact
-- candidate Java selected is historical data, not determined by `Committed`; the finite
-- ambiguity regression is kept separately in `DeepPavedCounterexample`.
#print axioms Builder.pillarBox
#print axioms Builder.Gates
#print axioms Builder.Gates.mono_scaf
#print axioms Builder.Gates.mono_owed
#print axioms Builder.not_gates_box
#print axioms Builder.cells_mem_pillarBox
#print axioms Builder.gates_locked_of_owed_cell
#print axioms Builder.Committed
#print axioms Builder.Committed.toRelocked
#print axioms Builder.gates_locked_of_committed

-- The history-bearing replacement's foundation: an exact initial commitment yields a
-- selected block/shape whose validity survives scaffold placements and intervening gate
-- builds without reselecting. A dirty diag2 lower step erases only that cell, leaves the
-- upper owed, parks the target in ordinary Waiting, and becomes Ready again once its gates
-- are built. `PillarHistory` persists every exact record beside the proof-side owed map;
-- all three scheduler transitions preserve it, including shared physical scaffold cells.
-- The historical menu's staged arm recovers the original diag2 from the record, executes
-- topped at the lower post-anchor, and later exposes its exact residual diag1.
#print axioms Builder.Committed.toPillarChoiceValid
#print axioms Builder.PillarChoice.valid_of_fit
#print axioms Builder.PillarChoice.Valid.insert_scaf
#print axioms Builder.PillarChoice.Valid.insert_built
#print axioms Builder.PillarChoice.diag2_gate_ne_block
#print axioms Builder.PillarChoice.Valid.insert_diag2_gate
#print axioms Builder.PillarChoice.owed_insert
#print axioms Builder.PillarChoice.owed_insert_shared
#print axioms Builder.PillarChoice.diag2_upper_owed_after_lower
#print axioms Builder.PillarChoice.diag2_upper_ready_after_lower
#print axioms Builder.HistoricalPillar.Valid.active_of_ready
#print axioms Builder.HistoricalPillar.Valid.insert_scaf
#print axioms Builder.HistoricalPillar.Valid.insert_built
#print axioms Builder.PillarHistory.Valid.cons_choice
#print axioms Builder.PillarHistory.Valid.insert_scaf
#print axioms Builder.PillarHistory.Valid.insert_built
#print axioms Builder.PillarHistory.Valid.choice_of_ready
#print axioms Builder.PillarChoice.Valid.diag2_fit_of_ready
#print axioms Builder.PillarChoice.diag2_upper_ready_of_lower_scaf
#print axioms Builder.PillarChoice.Valid.diag2_residual_diag1
#print axioms Builder.ShapeFits.waiting_after_diag2_lower
#print axioms Builder.ShapeFits.pillared_or_waiting_after_low
#print axioms Builder.PillarChoice.Valid.stage_diag2_lower
#print axioms Builder.StagedDiag2Conforming.of_history
#print axioms Builder.BraidSched.stepPillarStaged
#print axioms Builder.BraidSched.step_history
#print axioms Builder.BraidSched.stepPillar_history
#print axioms Builder.BraidSched.stepPillarStaged_history
#print axioms Builder.HistoricalPillarMenu.staged_of_history
#print axioms Builder.BraidSched.executeHistoricalPillar
-- Java's descent-guard self-justification, factored through a kind-neutral imprinted
-- work record. Both exact escape-rebase outcomes cover the new perch. A global maximum
-- block-Y work is covered directly; a global maximum stance-Y work needs only the
-- exact-level flat-leap tie. The separate snapshot refinement can lift either Java
-- arithmetic fact to the optional stronger `WorkAccess`/`WorkPost`; the structural
-- completion theorem below does not require that lift. The sidecar quantifies over
-- `Imprintable` blocks (Java's registrable set — the imprintable-domain ruling), its
-- corridor arm is flat-only, and `FlatLeapAccess` is the leap's maneuver shape;
-- `firstLanding_access`'s upper boundary collapses to the landing's own jump cell.
#print axioms Builder.ImprintedWork.approach_eq_stance_or_succ
#print axioms Builder.ImprintedWork.le_escapeAfter
#print axioms Builder.ImprintedWork.blockTopmost_placement_covers
#print axioms Builder.ImprintedWork.topmost_placement_covers
#print axioms Builder.ImprintedWork.topmost_placement_covers_after_rebase
#print axioms Builder.ImprintedWork.exists_topmost
#print axioms Builder.ImprintedWork.exists_heightGuardSafe
#print axioms Builder.WorkCell.topmost_heightGuardSafe
#print axioms Builder.WorkCell.exists_topmost
#print axioms Builder.WorkCell.exists_heightGuardSafe
#print axioms Builder.WorkAccess.of_topmost_imprint
#print axioms Builder.WorkAccess.of_topmost_imprint_after_rebase
#print axioms Builder.WorkAccess.of_heightGuardSafe
#print axioms Builder.WorkPost.of_topmost_imprint
#print axioms Builder.BraidConforming.toReachable
#print axioms Builder.RetainedPillarOperational.toConforming
#print axioms Builder.RetainedPillarConforming.toOperational
#print axioms Builder.PillarConforming.toPillarOperational
#print axioms Builder.RetainedWorkMenu.nonempty_of_imprinted
#print axioms Builder.RetainedWorkMenu.toOperational
#print axioms Builder.OperationalWorkCell.toMenu
#print axioms Builder.OperationalWorkMenu.nonempty_of_registry
#print axioms Builder.OperationalWorkMenu.nonempty_after_height_filter
#print axioms Builder.BraidSched.exists_ledger_ready
#print axioms Builder.PillaredMint.ready_choice
#print axioms Builder.PillaredMint.exists_physicallyValidScaffold
#print axioms Builder.PillaredMint.exists_forcedRegistrationCandidate
#print axioms Builder.Relocked.exists_forcedRegistrationCandidate
#print axioms Builder.Serviceable.direct_or_ready_choice
#print axioms Builder.ImprintedWork.PhysicallyValid.step
#print axioms Builder.ImprintedWork.Delivered.of_climb
#print axioms Builder.ImprintedWork.Delivered.of_returnRoute
#print axioms Builder.ImprintedWork.PhysicallyValid.placedRun_of_delivered
#print axioms Builder.ImprintedWork.PhysicallyValid.placedRun_of_climb
#print axioms Builder.ImprintedWork.PhysicallyValid.registrationCandidate
#print axioms Builder.ImprintedWork.PhysicallyValid.ofRegistrationCandidate
#print axioms Builder.BraidSched.javaSliceGateReady_of_min
#print axioms Builder.BraidSched.exists_ledger_ready_javaGates
#print axioms Builder.ShapeFits.physicallyValidSchematic_of_cells_empty
#print axioms Builder.ShapeFits.physicallyValidScaffold_of_lowCell
#print axioms Builder.ShapeFits.lowCell_forcedRegistrationCandidate_or_waiting
#print axioms Builder.ShapeFits.lowCell_forcedRegistrationCandidate_of_not_waiting
#print axioms Builder.Serviceable.exists_physicallyValidWork
#print axioms Builder.BraidSched.exists_javaGateReady_physicalWork
#print axioms Builder.BraidConforming.residencyPost
#print axioms Builder.slice_leave_escape_pending
#print axioms Builder.BraidSched.workReach_of_topped
#print axioms Builder.BraidSched.begun_workReach_of_topped
#print axioms Builder.BraidSched.ready_level_or_standing
#print axioms Builder.BraidConforming.post_structural_workReach
#print axioms Builder.BraidConforming.post_high_classification
#print axioms Builder.ReachableBraidConforming.postAccess
#print axioms Builder.ReachableBraidConforming.workPost
#print axioms Builder.ReachableBraidSched.workPost
#print axioms Builder.ReachableBraidSched.step
#print axioms Builder.PillarConforming.legacyParked
#print axioms Builder.BraidSched.stepPillarRetained
#print axioms Builder.approachY_le_support
#print axioms Builder.Cont.walkReach
#print axioms Builder.BraidSched.stepBlockRetained
#print axioms Builder.BraidSched.executeOperationalWork
#print axioms Builder.BraidSched.complete_operational_of_registry
#print axioms Builder.braid_buildable_operational_of_registry
#print axioms Builder.BraidSched.complete_operational_of_progress
#print axioms Builder.ReachableBraidSched.stepPillarRetained
#print axioms Builder.ReachableBraidSched.executeRetainedWork
#print axioms Builder.ReachableBraidSched.complete_of_progress
#print axioms Builder.BraidSched.stepPillarRetained_history
#print axioms Builder.RetainedHistoricalPillarMenu.of_history
#print axioms Builder.HistoricalRetainedWorkMenu.toRetainedWorkMenu
#print axioms Builder.BraidSched.executeRetainedHistoricalPillar
#print axioms Builder.ReachableBraidSched.executeHistoricalRetainedWork
#print axioms Builder.ReachableBraidSched.complete_historical_of_progress

-- THE THREADING'S KEY, MACHINE-CHECKED ON BOTH SIDES. The unkeyed field
-- `∀ T ∈ remaining, Relocked → Committed owed T` is REFUTED: at the state
-- `BraidSched.init` leaves for a two-block ground slice it contradicts `begunGates`,
-- because `Relocked` is an existential over fits and holds through a wholly redundant
-- `diag1` candidate beside a block that already rests on ground — Java registers the
-- resting contact there and never pillars (`Planner.java:527-544`). The ANCHOR-KEYED form
-- `atop < lvl T → Relocked → Committed owed T` — Java's `handlePeelUnlock` plane test
-- (`Planner.java:640`) — survives it (`braidLe` excludes every begun slice) and still kills
-- the exemption's mint half; `pillarBox_bornAbove_disjoint` explains the begun population's
-- disjointness, while the class carries owed cells per slice; `standingDep_of_scaf_fit` is
-- why the surviving half is standing only.
#print axioms Builder.begun_relocked_uncommittable
#print axioms Builder.pillared_split_low
#print axioms Builder.standingDep_of_scaf_fit
#print axioms Builder.mint_arm_of_gates
#print axioms Builder.pillarBox_bornAbove_disjoint

-- The re-lock's subject population, pinned at the gap-seed wake: the woken `+2` ring IS
-- `Relocked` (Java's refused register plus `dependSliceOnScaffold`), and the same site is
-- provably SCAFFOLD-FREE. `Relocked`'s and `relocked_flat`'s docstrings carry the two bug
-- reports this population sits on: no gate edge onto a scaffold cell, and no derived route
-- to the pillar base at scaffold-free states.
#print axioms Builder.gap_seed_relocked

-- The mint-touch arm (the two-plane composite's payload): the def's transport under
-- below-plane placements, the floor-pinning protection (an outstanding deep charge
-- keeps every shallower band slice unbuilt), the deep holder's band pin, and the
-- far-deep route establishment that was investigated for the thaw. The route
-- theorems remain audited, but `held_thaw_level` now exposes only the anchor-height
-- fact its callers actually consume.
#print axioms Builder.MintTouch.mono_insert
#print axioms Builder.erased_unbuilt_of_charge
#print axioms Builder.held_deep_band
#print axioms Builder.mint_touch_of_held_deep_choice
#print axioms Builder.mint_touch_of_held_deep
#print axioms Builder.held_thaw_level
#print axioms Builder.GateSound.insert_block
#print axioms Builder.PeelSoundBlk.insert_block
#print axioms Builder.mint_touch_serve
#print axioms Builder.mint_touch_serve_raised

-- Round-89 ContB/Ω gate: the born-above delivery exclusion is FALSE at the local
-- hypotheses — a gap fit's support geometry satisfies ContB's parked-pillar-pin arm
-- with no scaffold, so a built support plus any exterior corridor at the plane delivers
-- a born-above mint at `scaf = ∅`. The corridor's closedness is a peel-invariant fact,
-- not local; the exclusion must be sourced there (rounds 90-92), not proved standalone.
#print axioms Builder.contB_bornAbove_deliverable

-- The same gate, exclusion side: every `DeliveredB` arm at plane `atop` needs an exterior
-- corridor at that plane near a born-above remainder's own columns, so a sealed shaft
-- (walls of the mint's own built gates, ledger-legal because head-row cells raise no band
-- charge) leaves it undelivered at the anchor however servable it is in fact. Delivery at
-- the anchor is therefore EQUIVALENT to that corridor — a fact of the openness discipline.
#print axioms Builder.bornAbove_undelivered

-- Open sky above the anchor (round-87 δ): at the endgame nothing solid survives one
-- plane above the anchor — the head clearance a raised climb needs, from the top bounds
-- alone (the ground below, built under the anchor, scaffold at or below it).
#print axioms Builder.endgame_climb_open

-- The escape certificate: the flat exit at the stance's own plane — the validator's
-- ambient assert as a class invariant — executed by the climb alone.
#print axioms Builder.EscapeCert.exit_run

-- ## Phase-2 reflection (Reflect.lean): the checker's booleans ARE the model's
-- propositions. Each of these is a `boolPredicate = true ↔ modelProposition` bridge
-- lemma, parameterized over the hash-set/Finset and slice-family correspondences.
#print axioms Reflect.toPos_injective
#print axioms Reflect.dirs_eq
#print axioms Reflect.mem_plusCells_iff
#print axioms Reflect.mem_gateCells_iff
#print axioms Reflect.bool_of_not
#print axioms Reflect.c3_beq_iff
#print axioms Reflect.solid_iff
#print axioms Reflect.canStand_sound
#print axioms Reflect.canStand_complete
#print axioms Reflect.canStand_complete_refuted
#print axioms Reflect.shapes_sound
#print axioms Reflect.shapes_complete
#print axioms Reflect.fits_iff
#print axioms Reflect.cleanSh_iff
#print axioms Reflect.cleanSh_false_iff
#print axioms Reflect.gatesOk_iff
#print axioms Reflect.gates_owed_empty
#print axioms Reflect.gates_owed_not_vacuous
#print axioms Reflect.gates_scaf_empty
#print axioms Reflect.waiting_iff
#print axioms Reflect.sealed_iff
#print axioms Reflect.walkReach_iff
#print axioms Reflect.bandBlocked_iff

-- The flood row: `Conformance.floodBy`'s seeding pass and fuel-bounded scan against
-- `Strategy.lean`'s `FloodReach`, stated over an abstract blocker so that the static band
-- flood and the live walk are two instantiations of one induction.
#print axioms Reflect.id_bind_eq
#print axioms Reflect.ite_pure_yield
#print axioms Reflect.forIn_id_foldl
#print axioms Reflect.floodBy_eq
#print axioms Reflect.seedIns_contains
#print axioms Reflect.seedIns_mono
#print axioms Reflect.seedIns_self
#print axioms Reflect.inBox_iff
#print axioms Reflect.mem_intRange
#print axioms Reflect.seedIns_inv
#print axioms Reflect.foldl_seed_mono
#print axioms Reflect.foldl_seed_hit
#print axioms Reflect.foldl_seed_inv
#print axioms Reflect.seedRow_mono
#print axioms Reflect.seedCol_mono
#print axioms Reflect.seedRow_inv
#print axioms Reflect.seedCol_inv
#print axioms Reflect.seedInv_empty
#print axioms Reflect.seedSt_inv
#print axioms Reflect.seedSt_complete
#print axioms Reflect.length_le_boxVolume
#print axioms Reflect.floodAbsorb_eq
#print axioms Reflect.absorb_fold_spec
#print axioms Reflect.floodAbsorb_spec
#print axioms Reflect.floodAbsorb_contains_iff
#print axioms Reflect.floodScan_spec
#print axioms Reflect.ext_of_not_inBox
#print axioms Reflect.ext_of_adj_out
#print axioms Reflect.floodBy_iff
#print axioms Reflect.flood_iff
#print axioms Reflect.liveBlocked_iff
#print axioms Reflect.liveReach_iff
#print axioms Reflect.floodReach_of_escape
#print axioms Reflect.liveReach_of_escape

-- The charge cluster's first contact and the escape-plane rank search: `Touched` and
-- `LeaveTouched` against the checker's per-slice tests (this is where `mkWld`'s padding
-- is load-bearing), and `leaveRankOf` against `HasLeaveRank` over a hypothesised
-- rendering of the band's erasure rounds.
#print axioms Reflect.colAdj_symm
#print axioms Reflect.inBox_nbr
#print axioms Reflect.contact_iff
#print axioms Reflect.touched_iff
#print axioms Reflect.leaveTouched_iff
#print axioms Reflect.forIn_id_early
#print axioms Reflect.find?_range_eq_some
#print axioms Reflect.leaveRankOf_eq
#print axioms Reflect.erasedUpTo_sat
#print axioms Reflect.leaveRankOf_iff
#print axioms Reflect.leaveRankOf_none_iff

-- The corridor gap closed: with the wake arm's `0 ≤ y` guard and the padding fact, the
-- checker's live walk is exactly the model's `Escape` in the box.
#print axioms Reflect.ext_not_built
#print axioms Reflect.escape_of_floodReach
#print axioms Reflect.liveReach_iff_escape

-- Round 5: the erasure face. Lawful `BEq`/`Hashable` for the checker's cell (which
-- `deriving` does not supply and every accumulator argument needs), the checker's
-- per-round candidate filter against `Touched`, and the step identity saying one
-- `bandRound` and one `erasedUpTo` step add the same cells.
#print axioms Reflect.c3LawfulBEq
#print axioms Reflect.c3LawfulHashable
#print axioms Reflect.mem_bandCand_iff
#print axioms Reflect.mem_bandRound_iff
#print axioms Reflect.not_touched_of_level
#print axioms Reflect.foldl_peel_contains
#print axioms Reflect.foldl_cellsL_contains
#print axioms Reflect.foldl_cells_contains
#print axioms Reflect.foldl_eras_contains
#print axioms Reflect.erasedUpTo_step

-- Round 6: the erasure face. `eras_iff` renders the checker's band erasure array as the
-- model's `erasedUpTo` at every index, which discharges the hypothesis the leave-rank row
-- was banked over.
#print axioms Reflect.erasedUpTo_const
#print axioms Reflect.bandCand_nodup
#print axioms Reflect.bandRound_nodup
#print axioms Reflect.mem_bandRound_raw
#print axioms Reflect.getElem!_push_lt
#print axioms Reflect.getElem!_push_eq
#print axioms Reflect.bandScan_spec
#print axioms Reflect.eras_iff
#print axioms Reflect.leaveRankOf_mkBand_iff
#print axioms Reflect.leaveRankOf_mkBand_none_iff
#print axioms Reflect.hasPeel_band

-- Round 7: the charge row. The peel map's values, the registry-parameterised ledger
-- reflections, and `eligible` — the gate on every placement the order pass admits.
#print axioms Reflect.foldl_peel_get
#print axioms Reflect.cand_of_touched
#print axioms Reflect.mkBand_spec
#print axioms Reflect.peel_mkBand_iff
#print axioms Reflect.hasPeel_iff
#print axioms Reflect.level_iff
#print axioms Reflect.chargeOf_iff
#print axioms Reflect.chargeBlocks_iff
#print axioms Reflect.hasPeel_unique
#print axioms Reflect.eligible_iff

-- Round 8 (ingestion): the model slice family named as the image of the checker's own
-- slices, which makes three roster entries definitional rather than obligations.
#print axioms Reflect.mem_TofOf
#print axioms Reflect.TofOf_empty
#print axioms Reflect.bandCorr_of

-- Round 9, the empty slice: `Touched`/`LeaveTouched` assert a cell of the slice, so an
-- empty one is ranked and charges nowhere. This is what retires the charge row's
-- nonemptiness hypothesis instead of guarding it away.
#print axioms Reflect.touched_empty
#print axioms Reflect.leaveTouched_empty
#print axioms Reflect.hasPeel_empty
#print axioms Reflect.hasLeaveRank_empty
#print axioms Reflect.charges_empty

-- Round 9, ingestion 1 (`mkWld`): the schematic set as the cell list inserted, the four
-- padded bounds as `foldl`-min/max over it. `BandCorr.schem` and `BandCorr.pad`.
#print axioms Reflect.mem_SchemOf
#print axioms Reflect.exists_of_mem_SchemOf
#print axioms Reflect.mkWld_schem_eq
#print axioms Reflect.mkWld_x0
#print axioms Reflect.mkWld_x1
#print axioms Reflect.mkWld_z0
#print axioms Reflect.mkWld_z1
#print axioms Reflect.mkWld_slices
#print axioms Reflect.mkWld_lvl
#print axioms Reflect.mkWld_schem
#print axioms Reflect.foldl_min_le
#print axioms Reflect.foldl_min_le_of_mem
#print axioms Reflect.le_foldl_max
#print axioms Reflect.le_foldl_max_of_mem
#print axioms Reflect.mkWld_pad

-- Round 9, ingestion 2 (`mkData`): the level set, the band registry (order-free: every
-- insertion writes the same value at its key) and the leaf registry (one key per index).
-- The `Std.Range` loop reduces by core's `forIn_eq_forIn_range'`; `forIn_id_foldl'` is
-- the pointwise-equality form of the fold recipe, for a body that is a `match`.
#print axioms Reflect.forIn_id_foldl'
#print axioms Reflect.forIn_range_id_foldl
#print axioms Reflect.leafBody
#print axioms Reflect.mkData_w
#print axioms Reflect.mkData_bands_eq
#print axioms Reflect.mkData_leaves_eq
#print axioms Reflect.foldl_ys_mono
#print axioms Reflect.foldl_ys_hit
#print axioms Reflect.ysOf_contains
#print axioms Reflect.foldl_bands_get
#print axioms Reflect.bandsOf_get
#print axioms Reflect.mkData_bands
#print axioms Reflect.foldl_leaf_miss
#print axioms Reflect.foldl_leaf_hit
#print axioms Reflect.mkData_leaves_in
#print axioms Reflect.mkData_leaves_out

-- Round 9, ingestion 3 (`components`): one `compScan` invariant carrying all four slicer
-- facts — schematic cells only, one level only, contained in `seen`, and fresh against
-- the `seen` the outer loop held at seeding, which is disjointness from every component
-- emitted earlier — plus the outer loop's own indexed invariant.
#print axioms Reflect.compAbsorb_eq
#print axioms Reflect.compIns_inv
#print axioms Reflect.foldl_compIns_inv
#print axioms Reflect.compAbsorb_inv
#print axioms Reflect.compScan_inv
#print axioms Reflect.not_mem_default
#print axioms Reflect.components_eq
#print axioms Reflect.compStep_inv
#print axioms Reflect.foldl_compStep_inv
#print axioms Reflect.outInv_init
#print axioms Reflect.components_outInv
#print axioms Reflect.components_sub
#print axioms Reflect.components_lev
#print axioms Reflect.components_ne
#print axioms Reflect.components_disj

-- Round 9, the slicer's facts at `mkWld`, and the band correspondence assembled with no
-- hypotheses at all.
#print axioms Reflect.mkWld_seed
#print axioms Reflect.mkWld_slices_sub
#print axioms Reflect.mkWld_slices_lev
#print axioms Reflect.mkWld_slices_ne
#print axioms Reflect.mkWld_slices_disj
#print axioms Reflect.mkWld_lvl_size
#print axioms Reflect.mkWld_lvl_get
#print axioms Reflect.mem_slices_of_mem_TofOf
#print axioms Reflect.lt_size_of_mem_TofOf
#print axioms Reflect.mkWld_subT
#print axioms Reflect.mkWld_lvl_of
#print axioms Reflect.mkWld_TofOf_nonempty
#print axioms Reflect.mkWld_TofOf_disj
#print axioms Reflect.bandCorr_mkWld

-- Round 9, the charge row unconditionally: the registry facts at the two bands the row
-- reads, and the ledger reflections against the data `mkWld`/`mkData` actually build.
-- The only surviving hypothesis is that the placed slice exists.
#print axioms Reflect.hbands_mkWld
#print axioms Reflect.hleaves_mkWld
#print axioms Reflect.hasPeel_iff_mkWld
#print axioms Reflect.chargeOf_iff_mkWld
#print axioms Reflect.eligible_iff_mkWld

-- Round 10, the family identification. Soundness first: every cell the scan pushes is one
-- `sliceAdj` step from the cell being scanned (`compAbsorb` moves by `C3.side` and pushes
-- only under `schem.contains`, which is exactly what `sliceAdj` demands), so `CompFix.conn`
-- carries `ReflTransGen`-reachability from the seed.
#print axioms Reflect.ofPos_side
#print axioms Reflect.compIns_mono
#print axioms Reflect.foldl_compIns_mono
#print axioms Reflect.compIns_self
#print axioms Reflect.foldl_compIns_hit
#print axioms Reflect.compIns_prefix
#print axioms Reflect.foldl_compIns_prefix
#print axioms Reflect.prefix_getElem
#print axioms Reflect.prefix_size
#print axioms Reflect.compIns_fix
#print axioms Reflect.foldl_compIns_fix
#print axioms Reflect.compAbsorb_fix
#print axioms Reflect.compScan_seen_mono
#print axioms Reflect.array_size_le_card

-- Round 10, the fixed point: the one place `compScan`'s fuel is used. A duplicate-free
-- array of schematic cells cannot outgrow the schematic, so the seeded fuel forces the
-- scan to exit by exhausting its index, and the emitted component is closed under
-- schematic side-adjacency — which inverts `ReflTransGen`.
#print axioms Reflect.compScan_sat_of_proc
#print axioms Reflect.compScan_fix

-- Round 10, the outer loop: `seen` is exactly the union of the components emitted so far,
-- so a schematic neighbour that is seen but not in this component would belong to an
-- earlier one — which, being closed and `sliceAdj`-symmetric, would already hold this
-- component's seed, contradicting the outer loop's `continue` guard.
#print axioms Reflect.compAbsorb_size_mono
#print axioms Reflect.compScan_size_mono
#print axioms Reflect.closed_rtg
#print axioms Reflect.compStep_fix
#print axioms Reflect.foldl_compStep_fix
#print axioms Reflect.outFix_init
#print axioms Reflect.compStep_seen_mono
#print axioms Reflect.compStep_self
#print axioms Reflect.foldl_compStep_seen_mono
#print axioms Reflect.foldl_compStep_covered
#print axioms Reflect.components_fix
#print axioms Reflect.components_connj
#print axioms Reflect.components_closed
#print axioms Reflect.components_covered

-- Round 10, the identification: each emitted slice is the model's component through its
-- own seed, and the emitted list is `theSlices` up to order. `theSlices_perm` is what
-- transports `Braid.lean`'s premise stack — including the list-shaped `theSlices_disj`
-- and `hne` — to the checker's own family.
#print axioms Reflect.schemOf_card_le
#print axioms Reflect.mkWld_fuel
#print axioms Reflect.mkWld_slices_connj
#print axioms Reflect.mkWld_slices_closed
#print axioms Reflect.mkWld_slices_covered
#print axioms Reflect.mkWld_seedOf_mem
#print axioms Reflect.TofOf_eq_component
#print axioms Reflect.toPos_seed_mem_SchemOf
#print axioms Reflect.mem_theSlices_iff
#print axioms Reflect.TofOf_nodup_map
#print axioms Reflect.theSlices_perm
#print axioms Reflect.mkWld_sliceConn
#print axioms Reflect.mkWld_pairwise_disjoint

-- Round 11, the two exteriors. `ExtOf w` (complement of the padded box, what the checker
-- floods from) and `extOf schematic` (beyond the schematic's bounds, what `Braid.lean` is
-- stated at) are different predicates but induce the SAME flood: a beyond-bounds column
-- sits on an axis-aligned ray to the box edge whose every column is beyond the same bound,
-- hence never `bandBlocked`. `floodReach_of_extOf` needs no hypothesis at all;
-- `floodReach_extMono` is the `Ext`-monotonicity the model lacks (`FloodReach.mono` is
-- monotone in the erasure `E`, not the exterior).
#print axioms Reflect.extOf_of_ExtOf
#print axioms Reflect.floodReach_extMono
#print axioms Reflect.floodReach_ray
#print axioms Reflect.floodReach_of_ray
#print axioms Reflect.floodReach_of_extOf
#print axioms Reflect.floodReach_ext_iff

-- Round 11, the transfer: two independent swaps at once — the exterior predicate and the
-- slice list — so the same congruence pass moves the rows onto `theSlices` via round 10's
-- permutation.
#print axioms Reflect.touched_congr
#print axioms Reflect.leaveTouched_congr
#print axioms Reflect.erasedUpTo_congr
#print axioms Reflect.hasPeel_congr
#print axioms Reflect.hasLeaveRank_congr
#print axioms Reflect.charges_congr
#print axioms Reflect.peelEligibleB_congr

-- Round 11, the consumption forms: the charge row as `Braid.lean` reads it — at
-- `extOf (SchemOf cells)` over `theSlices (SchemOf cells)`, with `i < slices.size` the only
-- surviving hypothesis.
#print axioms Reflect.slices_mem_iff
#print axioms Reflect.hasPeel_iff_end
#print axioms Reflect.leaveRankOf_iff_end
#print axioms Reflect.chargeOf_iff_end
#print axioms Reflect.eligible_iff_end

-- Round 11, the corridor: `Escape` carries the same `Ext` parameter, and the swap comes
-- back through `escape_of_floodReach` rather than a second ray argument.
#print axioms Reflect.extOf_antitone
#print axioms Reflect.escape_extMono
#print axioms Reflect.escape_of_extOf
#print axioms Reflect.escape_ext_iff
#print axioms Reflect.liveReach_iff_escape_end

-- Round 13, THE TABLE CHECK. Before any invariant: the checker's twelve-move guard chain
-- and `Climb.step`'s seven side conditions are the same relation, cell for cell. The two
-- conditional guards are the load-bearing entries — the checker states them as
-- conjunctions with the Δy test, the model as implications from the Δy fact, and they
-- agree only because the move determines the destination's Δy.
#print axioms Reflect.toPos_MC3_down
#print axioms Reflect.toPos_MC3_up
#print axioms Reflect.toPos_MC3_upup
#print axioms Reflect.mem_walkMoves
#print axioms Reflect.climb_of_step
#print axioms Reflect.moveOK_sound

-- Round 13, the absorb step: the guard chain as a fold over the twelve moves, with the
-- `hit` lemma saying a legal move's destination is in `seen` afterwards either way.
#print axioms Reflect.climbAbsorb_eq
#print axioms Reflect.climbIns_mono
#print axioms Reflect.foldl_climbIns_mono
#print axioms Reflect.climbIns_prefix
#print axioms Reflect.foldl_climbIns_prefix
#print axioms Reflect.climbIns_self
#print axioms Reflect.foldl_climbIns_hit
#print axioms Reflect.climbAbsorb_hit

-- Round 13, the invariant and the SEMANTIC fuel: `canStand` puts a solid cell under every
-- queued stance, `c ↦ c.down` is injective, the queue is duplicate-free — so the queue
-- injects into `solid` and cannot exceed `solid.size`. `array_size_le_card`'s argument
-- with the injection made explicit.
#print axioms Reflect.climbIns_fix
#print axioms Reflect.foldl_climbIns_fix
#print axioms Reflect.climbAbsorb_fix
#print axioms Reflect.mem_SolidOf
#print axioms Reflect.solidOf_card_le
#print axioms Reflect.array_size_le_card_inj
#print axioms Reflect.MC3_down_inj
#print axioms Reflect.climbFix_queue_le

-- Round 13, the fourth BFS-computes-an-inductive-closure row: the navmesh BFS computes
-- exactly the model's climb component of its seed.
#print axioms Reflect.climbScan_spec
#print axioms Reflect.climbSet_sound
#print axioms Reflect.climbSet_empty

-- Round 14, `walkConnected` against `Climb`: the same graph as `climbSet`, hunted instead
-- of enumerated. `walkIns_cases` is the splice — either the exit clause did not fire, and
-- the walk step IS the climb step (so every climb-side lemma is reusable verbatim), or it
-- did, and its four predecessors are `MoveOK`'s guards at `to_`. The `to_ ∉ seen` bit
-- rides along as a hypothesis rather than a `ClimbFix` field, and it is what makes the
-- `false` verdict mean something.
#print axioms Reflect.climbFix_seed
#print axioms Reflect.walkAbsorb_eq
#print axioms Reflect.foldl_walkIns_none
#print axioms Reflect.walkIns_cases
#print axioms Reflect.foldl_walkIns_cases
#print axioms Reflect.walkAbsorb_some
#print axioms Reflect.walkAbsorb_none
#print axioms Reflect.walkScan_spec
#print axioms Reflect.walkConnected_sound
#print axioms Reflect.walkConnected_of_notStand

-- Round 14, the corridor: `flatEscapes` against `Escape`. The fifth flood and the first
-- that is not `floodBy` — seeded at one column, exiting by leaving the extents, so the
-- direction of travel is reversed relative to `Escape`'s chains. The reversal is carried
-- in implication form (`hback`: a queued column's escape is the seed's escape), which is
-- why no path-symmetry lemma appears; the completeness half reverses the same way, with
-- `R.contains c = true → False` as the induction's motive and `colAdj.symm` as its step.
-- `extOf_iff_outOfBounds` is the exterior reconciliation: the raw-extent test IS `extOf`
-- whenever the four extents are attained, so no ray argument is needed here.
#print axioms Reflect.out_test_iff
#print axioms Reflect.extOf_iff_outOfBounds
#print axioms Reflect.flat_sealed_iff
#print axioms Reflect.flat_open_iff
#print axioms Reflect.flatAbsorb_eq
#print axioms Reflect.flat_absorb_fold_spec
#print axioms Reflect.flatAbsorb_spec
#print axioms Reflect.flat_queue_le
#print axioms Reflect.flatScan_leaf
#print axioms Reflect.flatScan_spec
#print axioms Reflect.flatEscapes_iff

-- Round 14, the other corridor: `openRegion`'s soundness half, and the tie-together. The
-- documented "a cell flatEscapes iff its column is in openRegion" is HALF TRUE:
-- `openRegion_flatEscapes` is unconditional, and the converse is false whenever a sealing
-- cell at the plane's two rows sits outside the raw extents (a fence in the annulus
-- between the unpadded extents and the ring padded by three separates them). The true
-- direction is the load-bearing one — `strandReason` reads `openAt` as a POSITIVE witness,
-- so the discrepancy can only make its guard stricter than the model, never looser.
-- Soundness needs neither the seeding-completeness pass nor a fuel bound: it holds at
-- every fuel, exhaustion included.
#print axioms Reflect.ringExt_of_onRing
#print axioms Reflect.openAbsorb_eq
#print axioms Reflect.open_absorb_fold_prefix
#print axioms Reflect.openAbsorb_prefix
#print axioms Reflect.openSeed_eq
#print axioms Reflect.ringIns_all
#print axioms Reflect.foldl_ring_all
#print axioms Reflect.openSeed_onRing
#print axioms Reflect.openScan_sound
#print axioms Reflect.openRegion_sound
#print axioms Reflect.openRegion_flatEscapes

-- Round 15, the movement pass's two invariants. The standing fact is NOT a loop invariant:
-- `.unscaffold` can break it (the erase can take the block under the feet — `canStand_erase`
-- names the exact side condition, `c ≠ player.down`) and the loop never tests it at
-- `t.start`. What is true, and what the handler rows consume, is that every arm that NEEDS
-- standability re-derives it from its own certificate, since both `Cert` arms open with
-- `walkConnected … vPlayer …` and so force `canStand vSolid vPlayer`. `Live` is the set
-- discipline the writes really maintain, three-part and inseparable: `.place`'s preservation
-- of `sealing ⊆ solid` needs `scafStanding ⊆ solid`, and `.unscaffold`'s needs disjointness.
-- `openCol_of_canStand` is the bridge the `.ret` drop obligation wanted — `hseal` read in
-- the other direction, with `0 ≤ y` the clause `openCol` adds on its own account.
#print axioms Reflect.contains_insert_iff
#print axioms Reflect.contains_erase_iff
#print axioms Reflect.live_place
#print axioms Reflect.live_scaffold
#print axioms Reflect.live_unscaffold
#print axioms Reflect.openCol_of_canStand
#print axioms Reflect.canStand_erase
#print axioms Reflect.canStand_insert
#print axioms Reflect.canStand_insert_head
#print axioms Reflect.footing_nonneg

-- Round 15, the three world-editing handlers against `Step` (`Rules.lean:66-103`). Each is
-- "the arm's own tests + the standing fact ⟹ the constructor's premises, minus the order
-- pass's". `hgate` is the order pass's for both placing arms; `hschem` is the order pass's
-- too — `Conformance.lean:1387` is the FIRST test of its `.scaffold` arm, unconditional on
-- every path to `.pass`, so the Round-14 scout's suspected premise gap is not one. The
-- checker's support-face test has no premise to discharge (`Rules.lean` derives it from the
-- stance), and `scaffold_step` asks only for the footing conjunct because that is the one
-- that survives the burst world's `burstSolid ⊆ solid`.
#print axioms Reflect.place_step
#print axioms Reflect.scaffold_step
#print axioms Reflect.unscaffold_step
#print axioms Reflect.solidCorr_place
#print axioms Reflect.hseal_place
#print axioms Reflect.solidCorr_scaffold
#print axioms Reflect.solidCorr_unscaffold
#print axioms Reflect.hscaf_unscaffold

-- Round 15, the escape certificate. Round 14 suspected the replay never establishes
-- `EscapeCert`. The observations were right and the conclusion wrong: `Planner.claimNow`
-- emits `escapeStanceAt`/`escapeYAt` (the maintained guarantee, for `strandReason`'s
-- COUNTERFACTUAL rule) and `feetHint`/`escapeCert` (the superposition claim) as two
-- DIFFERENT facts — in the owed-work branch the cert deliberately names the owed work's
-- stance, not the escape stance. `EscapeCert` comes from neither: the `.place` arm's closing
-- "ambiently stuck" test is `flatEscapes` at the POST-placement player, i.e. the corridor at
-- the new feet's own column and plane, and `e := σ.feet` discharges all three conjuncts by
-- `Climb.refl` and `le_refl`. The ambient assert IS the invariant — which is also why
-- `EscapeCert` was narrowed to the flat form.
#print axioms Reflect.escapeCert_of_feetEscape
#print axioms Reflect.escapeCert_of_flatEscapes

-- Round 16, the fold's invariant. Two things the arm rows do not show. The invariant is
-- TWO-STATE: `sealing` is written by `.place`, a burst may contain a `.place`, and `Escape`
-- is ANTI-monotone in the blocker — so a corridor verified against the smaller
-- `burstSealing` is a claim about a more permissive world and does not transfer forward. A
-- mid-burst certificate is a fact about the state that CHOSE the burst, which is what
-- `BlockSched.scafEmpty` and the held-and-discharged no-strand guard already arrange. And of
-- the burst world's `canStand`, exactly one conjunct survives to the live world —
-- `burst_footing` — which is why `scaffold_step` asks for the bare footing.
#print axioms Reflect.burst_footing
#print axioms Reflect.hseal_rows

-- Round 16, `.ret` against `Maneuver`/`Justified`. `Escape.walk_out` walks the launch
-- corridor out; `Escape.walk_in` walks the landing corridor back in AND folds the descent
-- into its own `.ext` base case, so the arm's `corridor.y ≤ player.y` test IS `Walk.free`'s
-- `hy`. At a `descend` arrival the verified corridor sits one plane above the target, so the
-- case split is on the landing `Escape`'s own derivation: exterior target column ⇒ a plain
-- `Walk.free` down onto it, otherwise the derivation hands back the adjacent column the
-- chain came through — `Maneuver.drop`'s exact shape. Two checker tests stay unmatched and
-- neither is a missing premise: `!walkConnected` (nothing asks a teleport to be genuine) and
-- `scafStanding.isEmpty` (`BlockSched.scafEmpty`, a schedule field, not a `Step` premise).
#print axioms Reflect.ret_maneuver
#print axioms Reflect.ret_step
#print axioms Reflect.ret_justified

-- Round 16, the shift — the ONLY place in this file where it is reasoned about. `sh` is a
-- translation in `y`, and every geometric predicate the two passes share (`inPlus`,
-- `gateBox`) is defined by OFFSETS from its argument, never by an absolute level, so each
-- commutes with translation on the nose. `gate_transport`/`schem_transport` are the assembly
-- point where the order pass's shifted-frame half of `Step`'s premises meets the movement
-- pass's raw half. The `0 ≤ y` clauses are the exception — `openCol` names an absolute
-- plane, which is why the corridor rows carry `hy` rather than deriving it.
#print axioms Reflect.shiftPos_unshift
#print axioms Reflect.unshift_shiftPos
#print axioms Reflect.shiftPos_injective
#print axioms Reflect.shiftPos_down
#print axioms Reflect.shiftPos_up
#print axioms Reflect.shiftPos_side
#print axioms Reflect.inPlus_shift
#print axioms Reflect.gateBox_shift
#print axioms Reflect.mem_image_shift
#print axioms Reflect.gate_transport
#print axioms Reflect.schem_transport
#print axioms Reflect.SchemOf_map_shift

-- Round 17, `solidLive` against the model, per y-sign. The order pass's set decomposes as
-- ground ∪ built ∪ scaf, and the model's `σ.solid` differs in exactly one place: it is solid
-- on the WHOLE `y < 0` half-space where the checker is solid only where its ground part is.
-- At `0 ≤ y` the two agree exactly; below, inclusion only, and the converse is not
-- repairable. `:616`'s support test — the reader that supplies `Step.scaffold.hstand` —
-- wants inclusion and is therefore safe at every `y`; `:618`'s air test and `strandReason`'s
-- `climbSet` want the direction that fails below ground and carry no `y` bound. That is an
-- unverified INGESTION assumption ("terrain fills the half-space below the shift"), not a
-- checker bug: the SKIP filter checks `tmax < smin` and never that terrain FILLS anything.
-- `shift_terrain_neg` proves the one part that is a theorem — the ground part really is
-- below zero, from the fold-max alone, with no help from the SKIP filter.
#print axioms Reflect.foldl_maxY_eq
#print axioms Reflect.shift_terrain_neg
#print axioms Reflect.solid_of_neg
#print axioms Reflect.solidLive_sound
#print axioms Reflect.solidLive_iff_of_nonneg
#print axioms Reflect.solidLive_air_of_nonneg
#print axioms Reflect.sealingLive_iff_of_nonneg
#print axioms Reflect.render_hseal
#print axioms Reflect.render_hsolid
#print axioms Reflect.stanceOK_of_canStand

-- Round 17, the fold's loop helper — a NEW-HELPER verdict from the probe. `forIn_id_foldl`
-- and `forIn_id_early` state the body as `fun a b => pure (g a b)` and so need higher-order
-- unification to solve `?g`; that works only when the body has no `match` at its head, which
-- is why they covered the flood seeding and `leaveRankOf` and cannot cover
-- `movementReplay`'s seven-arm `match` on `TStep`. `forIn_id_step` keeps the body OPAQUE and
-- relates it to a readable `g` pointwise, discharged by `cases a <;> rfl`. Verified
-- end-to-end on a toy with two mutable variables and early returns in two different arms:
-- `unfold; simp only [Id.run, id_bind_eq]; rw [forIn_id_step g _ (by intro a b; cases a <;>
-- rfl)]; rfl`.
#print axioms Reflect.forIn_id_step

-- Round 18, the per-arm assembly's three missing pieces. Two are shape mismatches
-- (`hseal_place` was two-row where `ReplayInv.hseal` is uniform; `hscaf` had an erase
-- companion but no insert one). The third is a new invariant: `burstSub` is the one
-- `ReplayInv` field `.unscaffold` does not preserve for free, because it is the only arm
-- that SHRINKS `solid`. It cannot actually break, and the reason is about bursts rather than
-- sets — `burstSolid` is snapshotted only at a `.scaffold` taken while `scafStanding` is
-- empty, so every cell standing during a burst was placed during it and is absent from the
-- snapshot. `hfresh` (`scafStanding ∩ burstSolid = ∅`) is therefore a seventh `ReplayInv`
-- field the successor must carry, and `burstSub_erase` is the preservation it buys.
#print axioms Reflect.hseal_place_uniform
#print axioms Reflect.hscaf_scaffold
#print axioms Reflect.burstSub_erase

-- Round 19, `movementReplay` as a structural recursion. The whole `do` block — terrain
-- prefix fold, seven-arm loop with early returns, closing check — is
-- `mtail (stepRun mbody …)`, proved arm by arm by `rfl`. Three facts about the elaborated
-- term cost the round's time and none is guessable from the source: the threaded state's
-- field order is NEAR-reverse declaration order but with `player` and `scafStanding`
-- swapped, so it must be read off the term; `if let some x := e then` desugars to a
-- catch-all second alternative, and a `| none =>` transcription is NOT definitionally
-- equal to it (two distinct matcher constants, both stuck on a non-constructor scrutinee);
-- and the terrain loop must be folded by `forIn_id_foldl` BEFORE `forIn_id_step'` — the
-- unconditional form that fires under the `do` block's leftover binders — turns the
-- remaining `forIn` into a `stepRun`. `stepRun_congr` is what makes the closing defeq
-- check one goal per arm instead of one opaque `rfl` over a 200-line body.
#print axioms Reflect.forIn_id_step'
#print axioms Reflect.stepRun_congr
#print axioms Reflect.movementReplay_eq

-- Round 19, the per-arm table run and the induction over it. `replayInv_yield` is the
-- eight-field correspondence at every accepted arm; the eighth field is the round's own
-- finding. `hsolid_unscaffold` carries `0 ≤ c.y` as a side condition and the erase cannot
-- supply it: `nonneg_of_air` reads a cell's ABSENCE from `solid`, and a standing scaffold is
-- exactly a cell that is in it. The level is a fact about the `.scaffold` that placed the
-- cell, so it rides as `scafPos`. Its companion side condition needs no new invariant —
-- `Live.scafClean` puts a standing scaffold outside `sealing` and `hseal` reads that across
-- at the cell's own level, which `scafPos` now licenses.
#print axioms Reflect.contains_false_of_isEmpty
#print axioms Reflect.burstSub_insert
#print axioms Reflect.hfresh_snapshot
#print axioms Reflect.hfresh_scaffold
#print axioms Reflect.scafPos_scaffold
#print axioms Reflect.hfresh_erase
#print axioms Reflect.scafPos_erase
#print axioms Reflect.unscaffold_unbuilt
#print axioms Reflect.replayInv_yield

-- Round 19, the run. Every `ForInStep.done` an arm emits carries `some (some msg)`, so the
-- pass answering `none` IS "no arm exited": `stepRun_accept` turns that into a chain of
-- yields covering the whole step list, and `movementReplay_induct` is the induction
-- principle it buys — general in the carried predicate, because the successor will want to
-- carry a `WalkRun` alongside the correspondence over the same recursion.
-- `movementReplay_replayInv` is the instance available now: the correspondence survives an
-- accepting run. The `Step` sequence is NOT here, and the obstacle is not plumbing —
-- `place_step`'s `hstand` comes from the certificate, mid-burst the certificate is checked
-- against `burstSolid`, only its footing conjunct transfers (`burst_footing`), and
-- `checkCert` has no reflection row yet.
#print axioms Reflect.mbody_done_msg
#print axioms Reflect.mbody_yield_slot
#print axioms Reflect.stepRun_accept
#print axioms Reflect.movementReplay_induct
#print axioms Reflect.movementReplay_replayInv

-- Round 20, the certificate's soundness row — the file's standing prose made a theorem.
-- Both `Cert` arms walk FROM the player and `walkConnected` opens by testing the player's
-- own stance, so a certificate that returns `none` was not checked at a floorless player.
-- `checkCert_direct_climb` is the feet-hint content in the model's words: `stanceOK` at the
-- claimed stance, `Climb`-reachable from the feet, and the hinted plane is the stance's own
-- level plus the jump bonus. Two `do`-elaboration facts cost a build each: with no loop,
-- `simp only [Id.run, id_bind_eq]` leaves `pure (some msg)` at every exit and simp does NOT
-- see through `Id`'s `pure` (`id_pure_eq` is the companion); and `split` takes the INNER
-- `ite` when an `ite`'s condition contains one, so the `if j then 1 else 0` bonus becomes
-- its own case split.
#print axioms Reflect.id_pure_eq
#print axioms Reflect.checkCert_walk
#print axioms Reflect.checkCert_stance
#print axioms Reflect.checkCert_direct
#print axioms Reflect.checkCert_maneuver
#print axioms Reflect.checkCert_direct_climb

-- Round 20, the mid-burst verdict — and it CORRECTS the handler-row prose. "Every arm that
-- consumes standability is handed it by its own certificate" holds only at a scaffold-free
-- state: mid-burst the `.place` arm checks its certificate at `vPlayer = burstPlayer`, the
-- base of the pillar, while `Step.placeBlock`'s premises are about the LIVE player atop it.
-- The arm's own tests do not close it either — `canStand_insert_head` recovers the head cell
-- at a jump stance, but nothing recovers the footing (`faces.any` is an existential over six
-- faces, not a test of `b.down`), and at a side stance neither is recovered. So standability
-- is CARRIED (`MStand`), and it is not an invariant: `.unscaffold` can erase the floor and
-- the arm does not test that it does not. `NoSelfFloor` names that side condition and
-- `mstand_yield` is the preservation. This is a checker gap, recorded not repaired: one test
-- in the `.unscaffold` arm discharges it. `Along` carries such a condition along the states
-- the run actually reaches; `climb_run_gen` is `Progress.climb_run` with the run invariant
-- abstracted, since `Inv.gateSound` is still owed.
#print axioms Reflect.mstand_yield
#print axioms Reflect.stepRun_accept'
#print axioms Reflect.climb_run_gen

-- Round 20, the run-level composition — the physics end theorem's own row.
-- `replay_events` is the per-event lemma: every accepted arm is a walk-justified `WalkRun`
-- fragment from the correspondence's model state to `mstep`'s successor. `.walk` is a whole
-- chain of `Step.climb` (`walkConnected_iff` then `climb_run_gen`); `.place`, `.scaffold`,
-- `.unscaffold` are single events through the handler rows; `.ret` is one justified teleport
-- (`ret_events`); the two pillar-bookkeeping arms contribute no events.
-- `movementReplay_walkRun` runs it over `stepRun` through `stepRun_accept'`, gluing with
-- `WalkRun.append`. Three things stay parameters and each is honest about what it owes: the
-- run invariant `I` (any `Step`-closed predicate, so `Inv.gateSound` is deferred rather than
-- forced), `OrderSide`/`OrderAlong` (the order pass's premise supply), and `NoSelfFloor`
-- (the checker gap). Two `do`-proof lessons: `first | ⟨proof⟩ | simp at h` hides which arm
-- broke, because `simp at h` also succeeds on the SURVIVING branch — kill the exit branches
-- with `injection` first and leave the survivors to `all_goals`; and `simpa` on a Boolean
-- disjunction normalizes `A ∨ B` to `¬A → B` in the hypothesis but not the goal, which is
-- what `bool_of_not_not` exists to avoid.
#print axioms Reflect.bool_of_not_not
#print axioms Reflect.walkRun_single
#print axioms Reflect.blocky_single
#print axioms Reflect.ret_events
#print axioms Reflect.replay_events
#print axioms Reflect.movementReplay_walkRun

-- Round 21, the end theorem at the model's real invariant. What round 20's skeleton listed
-- as an owed cumulative induction was never owed: `Progress.Inv.step` has been in the tree
-- since the order-free-invariants layer, every `Step` constructor carries its own `hgate`,
-- `built` only grows so `GateSound`'s conclusion is monotone the right way, and `WalkRun`'s
-- own `cons` is the induction. `movementReplay_physics` is `movementReplay_walkRun` at
-- `I := Inv schematic`, i.e. the physics end theorem in final shape modulo four hypotheses:
-- the order pass's premise supply, the `NoSelfFloor` checker gap, the ingestion assumption
-- `hfill`, and the correspondence at the start state.
#print axioms Reflect.movementReplay_physics

-- Round 22, the order pass decomposed. `orderReplay_eq` is `replay`'s order phase — at
-- `t.terrain ≠ #[]`, the branch that skips the implicit-ground `while` nest — as
-- `oprologue (otail (stepRun obody …))`: one outer `stepRun` over the sentinel-pushed step
-- list, `stepRun`s nested inside it for the owed sweep (two levels), the unlock sweeps and
-- the tail's pillar-residual loop. Four transcription findings the movement round did not
-- have. The threaded state's field order is ALPHABETICAL by variable name (fifteen
-- variables here, and every inner loop too) — which also re-explains the movement loop's
-- "near-reverse with a swap". Every `if` followed by further statements duplicates them:
-- three copies of the seven-arm match, eight of `.place`'s writing tail, and since
-- `ite c (k a) (k b)` is not defeq to `k (ite c a b)` the transcription duplicates too,
-- through a local `fun` per join point. Naming `.place`'s four layers is what makes the arm
-- provable about at all: inlined, `split at h` dies inside its own `simp` on
-- `Simp.Config.maxSteps`, which no `set_option` reaches from a `split` call. And the skip
-- test must be spelled `if decide (oTop t ≥ oBot t)`, because the source's condition is a
-- BOOLEAN conjunction and the `Prop`-instance `ite` is not defeq to the `= true` one.
#print axioms Reflect.option_eq_none_of_forall
#print axioms Reflect.orderReplay_eq
#print axioms Reflect.orderReplay_pass
#print axioms Reflect.oFail_slot
#print axioms Reflect.oGo_slot
#print axioms Reflect.oPlaceCommit_slot
#print axioms Reflect.oPlaceLedger_slot
#print axioms Reflect.oPlaceServe_slot
#print axioms Reflect.oPlaceLock_slot
#print axioms Reflect.oarms_slot
#print axioms Reflect.obody_slot
#print axioms Reflect.obody_done_fail
#print axioms Reflect.obody_yield_slot
#print axioms Reflect.otail_of_fail

-- Round 22, the `sliceOf` registry — `mkWld`'s last loop, the one nothing had needed. A
-- `Std.Range` loop with an `Array` loop inside it; `forIn_range_id_foldl` (banked by the
-- `mkData` round) and the usual array recipe turn it into a nested fold, and the single
-- fact the order pass reads off it is soundness: a key answers the index of a slice that
-- really contains it.
#print axioms Reflect.mkWld_sliceOf
#print axioms Reflect.foldl_insert_sliceOf_sound
#print axioms Reflect.sliceOfFold_sound
#print axioms Reflect.mkWld_sliceOf_mem

-- Round 22, the three `OrderAlong` obligations, extracted. `hb` and `hgate` for `.place`
-- ride the slice registry (`mkWld_sliceOf_mem` → `mkWld_slices_sub` → `mkWld_schem`, and
-- `gatesOk_iff` at `TofOf w i`); `hschem` and `hgate` for `.scaffold` are the arm's own two
-- opening tests through `mkWld_schem` and `mem_gateCells_iff`. All four are stated at the
-- order pass's own shifted frame, which `schem_transport`/`gate_transport` carry to the
-- movement pass's raw one. What is NOT here, and is a job of its own, is the index-level
-- synchronization of the two passes' states — a joint induction over two different loops.
#print axioms Reflect.oPlaceLedger_gates
#print axioms Reflect.oPlaceServe_gates
#print axioms Reflect.oPlaceLock_gates
#print axioms Reflect.oarms_place_tests
#print axioms Reflect.oarms_scaffold_tests
#print axioms Reflect.obody_place_tests
#print axioms Reflect.obody_scaffold_tests
#print axioms Reflect.obody_place_hb
#print axioms Reflect.obody_place_hgate
#print axioms Reflect.obody_scaffold_hschem
#print axioms Reflect.obody_scaffold_hgate

-- Round 23, the two-pass synchronization — the joint induction that hands the order pass's
-- obligations to the movement pass, and the physics end theorem it completes.
-- `along_of_sync` is the generic step: a relation `R` between the two loops' states, an
-- obligation read off the order body's `.yield`, and a joint preservation give `Along P` for
-- the movement loop; the order pass's extra sentinel is absorbed by stating its list as
-- `l ++ sfx`. `OSync` is the invariant and it is ONE-DIRECTIONAL — every cell the order pass
-- has built is in the movement pass's `sealing` — because that is the only direction
-- `gatesOk`'s sound reading uses, and because an inclusion out of `oBuilt` is vacuous at
-- `oinit t`, so the seed is free rather than an appeal to the SKIP filter. The two passes'
-- built sets are NOT equal: `mSealing` also holds the terrain.
#print axioms Reflect.along_and
#print axioms Reflect.along_of_sync
#print axioms Reflect.contains_insert_of_contains
#print axioms Reflect.contains_insert_self
#print axioms Reflect.mbody_sealing_mono
#print axioms Reflect.mbody_place_sealing
#print axioms Reflect.oPlaceCommit_built
#print axioms Reflect.oPlaceLedger_built
#print axioms Reflect.oPlaceServe_built
#print axioms Reflect.oPlaceLock_built
#print axioms Reflect.oarms_built_place
#print axioms Reflect.oarms_built_other
#print axioms Reflect.obody_built_place
#print axioms Reflect.obody_built_other
#print axioms Reflect.oUn_oSh
#print axioms Reflect.SchemOf_oSh
#print axioms Reflect.toPos_oSh
#print axioms Reflect.oSh_inj
#print axioms Reflect.osync_init
#print axioms Reflect.osync_yield
#print axioms Reflect.gatesOk_sound
#print axioms Reflect.gateCells_sound
#print axioms Reflect.orderSide_of_sync
#print axioms Reflect.orderAlong_of_pass

-- The `.unscaffold` guard, and what it retires. `movementReplay`'s arm now refuses to erase
-- the cell under the player's own feet — the one conjunct of `Step.placeBlock`'s footing
-- premise the loop could otherwise lose, and the one the arm's downstream tests provably do
-- not recover at a side stance. `mbody_noSelfFloor` reads it off any accepted arm;
-- `along_noSelfFloor` lifts it to the run, and needs the run's ACCEPTANCE because `Along`
-- asks for the property at every visited state including one the loop would reject from.
#print axioms Reflect.mbody_noSelfFloor
#print axioms Reflect.along_noSelfFloor

-- **The physics end theorem.** A trace the checker answers `.pass` on is a legal,
-- walk-justified, blocky `WalkRun` of the model from the correspondence's start state, with
-- `Inv (SchemOf t.blocks)` holding throughout. Stated at the RAW frame — the movement pass's
-- own, and the only one consistent with `MReplay σ₀ (minit t)`, whose `hfeet` pins the start
-- at `toPos t.start`; the shift lives entirely inside `SchemOf_oSh`/`schem_transport`/
-- `gate_transport`. Every remaining hypothesis is INGESTION or SCOPE — `hterr`, `hpos`, and
-- the `MReplay`/`MStand`/`Inv` triple at the start; nothing is owed to the order pass and
-- nothing is a statement about the checker, `NoSelfFloor` having become the `.unscaffold`
-- arm's own second test (`mbody_noSelfFloor`, `along_noSelfFloor`). What this theorem does
-- not say is what the run BUILT; that is `replay_physics_complete` below.
#print axioms Reflect.replay_physics

-- Round 24, the completeness tail's machinery. `sync_final` is `along_of_sync`'s sibling
-- (the joint induction concluding the RELATION at the two final states rather than `Along`
-- along the way); `stepRun_append_of_accept` splits the order pass's sentinel off the end.
-- The counting argument's crux is that `remCount` reaching zero only means "slice fully
-- built" if no cell is placed twice, and the order pass never tests that — the MOVEMENT
-- pass does (`mbody_place_fresh`), so distinctness is a third thing the two passes must be
-- synchronized about, and `OSync` plus `MLiveEx` already carry exactly what it needs.
-- `countP_lt_of_mem` is why the counting invariant can be an INEQUALITY and so needs no
-- `Nodup` on the slice. `OStep`'s chain is the order pass's write table for
-- `built`/`remCount`/`pending`, the round-22 layers paying off a third time.
#print axioms Reflect.countP_lt_of_mem
#print axioms Reflect.stepRun_append_of_accept
#print axioms Reflect.sync_final
#print axioms Reflect.mbody_place_fresh
#print axioms Reflect.mliveEx_yield
#print axioms Reflect.getElem!_set!_self
#print axioms Reflect.getElem!_set!_ne
#print axioms Reflect.oPlaceCommit_step
#print axioms Reflect.oPlaceLedger_step
#print axioms Reflect.oPlaceServe_step
#print axioms Reflect.oPlaceLock_step
#print axioms Reflect.oarms_place_step
#print axioms Reflect.obody_place_step
#print axioms Reflect.oarms_fields_other
#print axioms Reflect.obody_fields_other

-- Round 25, the completeness tail assembled. `stepRun_inv` reads an invariant off a loop
-- whose body the source leaves anonymous — `g` is implicit and recovered by unification, so
-- `otail`'s pillar-residual lambda never has to be transcribed and `otail` itself did not
-- move (`orderReplay_eq`'s seven `rfl`s were never at risk). `otail_pass_pending` is the
-- tail's five checks read for the one fact completeness needs. `OFull` is the joint
-- invariant: `OSync` and `MLiveEx` for distinctness (`oplace_fresh` — the order pass never
-- tests that a cell is placed twice, the movement pass's `.place` arm does), `ORemSz` for
-- writing `remCount` in bounds, `OCnt` for the count (an INEQUALITY, so no `Nodup` is ever
-- proved), `ODone` for what leaving `pending` means. `ofull_final` runs `sync_final` at it;
-- `opending_final` walks the sentinel by hand, where the `.done` branch dies and
-- `obody_yield_slot` supplies `otail_pass_pending`'s premise.
#print axioms Reflect.stepRun_inv
#print axioms Reflect.mkWld_sliceOf_lt
#print axioms Reflect.otail_pass_pending
#print axioms Reflect.oremSz_init
#print axioms Reflect.ocnt_init
#print axioms Reflect.odone_init
#print axioms Reflect.ofull_init
#print axioms Reflect.oplace_fresh
#print axioms Reflect.ofull_yield
#print axioms Reflect.ofull_final
#print axioms Reflect.opending_final

-- **The completeness end theorems.** `walkRun_built_sub` is the model's own upper bound —
-- of `Step`'s six constructors only `place` and `placeBlock` write `built`, and both write
-- into the schematic — and `schemOf_sub_built` is the lower one, `pending = []` plus `ODone`
-- plus `mkWld_slices_covered` plus `ReplayInv.hseal`. `replay_physics_complete` is
-- `replay_physics` with both: the run builds every schematic cell and nothing else beyond
-- what `σ₀` already held. The bare equality `σ.built = SchemOf t.blocks` is NOT a theorem in
-- general — `Inv` has no `built ⊆ schematic`, and `MReplay σ₀ (minit t)` forces raw terrain
-- at `0 ≤ y` into `σ₀.built` — so it is `replay_physics_exact`, under `σ₀.built = ∅`, which
-- at the raw frame says exactly that the trace's terrain lies below `y = 0`.
#print axioms Reflect.walkRun_built_sub
#print axioms Reflect.schemOf_sub_built
#print axioms Reflect.replay_physics_complete
#print axioms Reflect.replay_physics_exact

-- Round 26, Track B tranche 1: the reservation cluster. `lvl_TofOf` is the hinge — the
-- model's `min'` over a slice is the checker's array entry, because a component never
-- leaves its level and is never empty — and it is what puts `mkData`'s leave-rank key
-- `(lvl k + 1, k)` under `drains`' own `lvl R - 1` lookup, so the arm's level test IS the
-- range proof and `iU` needs no hypothesis. `drains` and `gapSeeded` come out as
-- BICONDITIONALS by necessity, not luxury: `frozen` reads `!gapSeeded` and `reserveOk`
-- reads `!(… drains …)`, and a negated Boolean is a model fact only if the row is complete
-- too. `dataErasedUpTo_iff` makes the checker's clamped erasure array a set the flood row
-- can eat; `inBox_plus` pays `flood_iff`'s box side-condition out of `mkWld`'s two-cell
-- padding. `reserveOk_sound` lands `Reserved` at the POST-slice state (`remaining` minus
-- `T`, `built` plus `T`) — the checker's three extra strictnesses (`iR == i` exempt,
-- `iU != i` ignored, reserve outside `T`) are exactly that shift, and the one exclusion
-- that is not a strengthening (`iU != iR`) costs nothing because `Drains R R` is
-- impossible for nonempty `R` (`drains_ne`).
#print axioms Reflect.lvl_TofOf
#print axioms Reflect.dataErasedUpTo_iff
#print axioms Reflect.lt_size_of_leaves_some
#print axioms Reflect.drains_iff_end
#print axioms Reflect.inBox_plus
#print axioms Reflect.gapSeeded_congr
#print axioms Reflect.gapSeeded_iff_mkWld
#print axioms Reflect.gapSeeded_iff_end
#print axioms Reflect.unbuiltGate_iff
#print axioms Reflect.mem_arr_iff_mem_TofOf
#print axioms Reflect.TofOf_ne
#print axioms Reflect.drains_ne
#print axioms Reflect.frozen_sound
#print axioms Reflect.reserveOk_sound

-- Round 30: `frozen`'s completeness half, the direction tranche 1 left unspent. It is what
-- `PillarOperational.nf` needs, since `checkPillarChoice` tests `frozen = false` where the
-- model wants `¬ Frozen` — the polarity law a third time. Mechanical: `drains` and
-- `gapSeeded` were already biconditional for exactly this kind of reader, and the checker's
-- two extra index inequalities are free (`iR ≠ i` from `R ≠ T`, `iU ≠ iR` from `drains_ne`).
#print axioms Reflect.frozen_complete
#print axioms Reflect.not_frozen_of_false

-- Round 27, Track B tranche 2: the positional cluster. `preemptOk_sound` is stated at the
-- CHECKER's plane (`feetY + 1`), which is what makes the old "plane mismatch" vanish:
-- `WalkReach` is monotone in its plane, so the checker's arm gives `Conforming.preempt`'s
-- first disjunct whenever `feetY ≤ bT.y`, and above that it is the model's `AccessAll`
-- disjunct — the no-strand guard the order pass checks at P3 — that carries it. Its five
-- hypotheses are each consumed in the direction that exists: `Gates`/`PeelEligibleB` pushed
-- forward through biconditionals, `¬ Waiting`/`¬ Frozen` by contradiction against positive
-- disjuncts, so tranche 1's SOUND `frozen_sound` is enough and `frozen`'s completeness half
-- is still unspent. `enterable_sound` reads the three arms as `DeliveredB`'s three
-- disjuncts, stating what the arms actually give: the `last` arm is `Cont`'s support
-- condition, not `ContB`'s (the checker never tests `ContB`'s `Escape`), and every corridor
-- stops at `FloodReach`, since `Escape` additionally wants `openCol` and
-- `escape_of_floodReach` charges ingestion for it.
#print axioms Reflect.preemptOk_sound
#print axioms Reflect.enterable_sound

-- Round 28: the `diag2` wake, resolved by narrowing the checker. The arm's two shapes
-- deliver against different model disjuncts — `gap` against `MintTouch` (first pillar cell
-- `b.down`, own column, so the any-neighbour test IS the model's `colAdj`), `diag2` against
-- `ContB` (first cell one step over; the four block-adjacent columns are DISJOINT from
-- `MintTouch`'s targets, while `ContB`'s altitude disjunct `(support).y + 1 = h` holds
-- exactly and its corridor sits AT `(sh.support b).col`, one of the four). The checker now
-- pins that column for `diag2`; the 91,004-trace sweep is byte-identical, so the narrowing
-- is corpus-free. `shape_supp_inBox` pays the pinned column's box side-condition.
#print axioms Reflect.shape_supp_inBox

-- Round 29, Track B tranche 3: the menu row. `checkStep`'s five-layer decomposition
-- (`csFit`/`csClean`/`csBelow`/`csPre`/`csEnter`, one per `continue`, the rank bump belonging
-- to the layer before the test it precedes) closes the `rfl` bridge to the elaborated scan,
-- and `CsSlotOk` is the whole content of "the `bestRank` writes cannot reach the accepting
-- exit" — every `.yield` leaves the early-return slot empty and the single `.done` fills it.
-- `conforming_of_csTests` is eight of `Conforming`'s nine fields off the banked rows plus the
-- two positional ones under `MenuReunion`: the trace's feet hint is `max(escape guarantee,
-- highest owed approach)` and legitimately sits above both the player's feet and the placed
-- block's plane, so `below` and `preempt` are carried by the model's own second disjunct —
-- `AccessAll`, the anchored no-strand guard, which is `strandReason`'s row and not this one.
-- `reserveOk_reserveFor` re-reads tranche 1's post-slice packaging in `Conforming.reserve`'s
-- own pre-state shape, with the index filter discharged from `R ≠ T` alone.
#print axioms Reflect.checkStep_eq
#print axioms Reflect.csEnter_done
#print axioms Reflect.csPre_done
#print axioms Reflect.csBelow_done
#print axioms Reflect.csClean_done
#print axioms Reflect.csFit_done
#print axioms Reflect.csEnter_slot
#print axioms Reflect.csPre_slot
#print axioms Reflect.csBelow_slot
#print axioms Reflect.csClean_slot
#print axioms Reflect.csFit_slot
#print axioms Reflect.csShape_yield
#print axioms Reflect.csShape_run
#print axioms Reflect.csBlock_run
#print axioms Reflect.checkStep_none
#print axioms Reflect.walkReach_up
#print axioms Reflect.waiting_up
#print axioms Reflect.reserveOk_reserveFor
#print axioms Reflect.conforming_of_csTests

-- The pillar choice. No accumulator, so every layer is a plain guard; the cost is elsewhere,
-- in three `Option` matches (whose ALTERNATIVE ORDER is part of the term — a rendering that
-- writes `| none => … | some x => …` where the source wrote `| some x => … | x => …` compiles
-- to a different matcher and the `rfl` bridge fails on a stuck scrutinee) and two
-- constant-bodied guard loops, which `constRun_pass`/`constRun_res` handle once for all.
-- `PSlotOk` carries `∃ m, r.fst = some (some m)` rather than `≠ none` precisely so that
-- `constRun_res` rules out the accepting `some none` a `checkStep`-shaped loop would emit.
-- `checkPillarChoice_side` delivers TEN of `PillarOperational`'s sixteen fields (with `clean`
-- conditional on `requireClean`); `toOperational` names the residue, and the one piece of it
-- that is a real new proof obligation rather than another pass's business is `nf` — the
-- checker tests `frozen = false` and the model wants `¬ Frozen`, i.e. the completeness half
-- of the `frozen` row that tranche 1 left unspent.
#print axioms Reflect.cpRun_eq
#print axioms Reflect.constRun_pass
#print axioms Reflect.constRun_res
#print axioms Reflect.cpSeal_slot
#print axioms Reflect.cpClean_slot
#print axioms Reflect.cpSealJ_slot
#print axioms Reflect.cpCleanC_slot
#print axioms Reflect.cpSeal_pass
#print axioms Reflect.cpClean_pass
#print axioms Reflect.cpSealJ_pass
#print axioms Reflect.cpCleanC_pass
#print axioms Reflect.option_eq_cases
#print axioms Reflect.cpSealAll_none
#print axioms Reflect.cpKc_none
#print axioms Reflect.cpCleanAll_none
#print axioms Reflect.cpShape_none
#print axioms Reflect.cpAt_none
#print axioms Reflect.checkPillarChoice_none
#print axioms Reflect.traceShape_sound
#print axioms Reflect.checkPillarChoice_side
#print axioms Reflect.PillarChoiceSide.toOperational

-- The two menu tests read off an accepted step, and `MenuSide` along the whole run. The
-- frame is SHIFTED — the opposite choice from `replay_physics`, because `Conforming`'s `σ` is
-- the ORDER pass's state — and `σ` enters under `ORender` universally quantified, mirroring
-- `OrderAlong`'s `∀ σ, MReplay σ b → …`. `along_of_sync` serves the single-loop reading with
-- its relation taken at equality, so no new induction was needed. Three obligations are
-- NAMED rather than discharged, none of them a fact of the tests this row reflects: the
-- served slice is still pending (the completeness tail's `remCount`/`pending` invariant), the
-- scaffold set is empty (`Conforming` is the scaffold-free menu; lifting it means restating
-- at `BraidConforming`), and `MenuReunion` (which is `strandReason`'s output).
#print axioms Reflect.oPlaceLedger_elig
#print axioms Reflect.oPlaceLedger_reserve
#print axioms Reflect.oPlaceServe_ledger
#print axioms Reflect.oPlaceLock_ledger
#print axioms Reflect.oPlaceServe_menu
#print axioms Reflect.oPlaceLock_menu
#print axioms Reflect.oarms_place_menu
#print axioms Reflect.obody_place_menu
#print axioms Reflect.oarms_pillarChoice_menu
#print axioms Reflect.obody_pillarChoice_menu
#print axioms Reflect.scaf_empty_of_render
#print axioms Reflect.menuSide_of_yield
#print axioms Reflect.menuAlong_of_pass

-- Round 30, row 5: the no-strand guard, re-landed at the imprintable domain.
-- `strandReason` is six loops, five of them pure accumulators, behind a pure domain
-- filter (`Conformance.imprintable`, riding the bridge as a `let`); the bridge needs
-- `ite_pure_yield` BEFORE `forIn_id_foldl` and `forIn_id_step'` strictly after both,
-- since the unconditional scan lemma will otherwise claim every loop. Nothing is
-- reflected that is not read: the `planes` list never reaches a conclusion, because
-- `srRegions_get` holds whatever keys were inserted. `srTail_sound` is stated at an
-- ABSTRACT exit plane and instantiated twice (the escape guarantee's plane and the
-- scan's maximum), consulted only under a fired corridor or leap.
--
-- FOUR places where the checker was looser than `AccessibleFrom` were found here, all
-- permissive. Two closed on the spot: the landing column (the checker accepts any of
-- the five stance columns, the model wants the block's own — `escape_at_work` steps
-- there by `Escape.step` and `Inv.openSky`), and the flood plane's nonnegativity. The
-- other two died with the imprintable-domain ruling: the exit scan is FLAT-ONLY
-- (`srExit_climb` realizes a scan exit outright), and the corridor acceptance arm is
-- STANCE-BACKED (the footing is the checker's own conjunct). The flat-leap arm
-- (`srLeapOk`, `Navmesh.java:914`) concludes `FlatLeapAccess`, the leap's
-- maneuver-certificate shape; `imprintable_iff` reads the domain filter into the
-- model's `Imprintable`. The one surviving fact per guard is `hey`: the retained
-- guarantee's plane is its stance's row, or one above with `AccessibleFrom`'s three
-- executability conditions — `checkCert`'s at-feet exit, the `ResidentCert` row's
-- fact to supply.
#print axioms Reflect.imprintable_sound
#print axioms Reflect.imprintable_complete
#print axioms Reflect.srRun_eq
#print axioms Reflect.srTail_eq
#print axioms Reflect.srScan_res
#print axioms Reflect.srScan_pass
#print axioms Reflect.srRegions_get
#print axioms Reflect.srOpenAt_sound
#print axioms Reflect.srInsertFold_sound
#print axioms Reflect.srStanceFold_sound
#print axioms Reflect.srL_fold_sound
#print axioms Reflect.srL_sound
#print axioms Reflect.srExitStep_sound
#print axioms Reflect.srExit_fold_sound
#print axioms Reflect.srExit_sound
#print axioms Reflect.workStance_of_mem
#print axioms Reflect.escape_at_work
#print axioms Reflect.srTail_sound
#print axioms Reflect.srExit_climb
#print axioms Reflect.strandReason_sound

-- The `javaGatesOk` adjudication, landed: the model carries Java's slice-granular
-- unlock (`SealedOn` over the whole gate box), and the checker's pair
-- `!sealed && javaGatesOk` is the model's `¬ SealedOn` exactly at a `gatesOk`-true
-- slice (`not_sealedOn_iff_checker`, both polarities — the owed sweep's inclusion
-- reading and the guard's domain agree). `sealedOn_of_gate_owner` is the wide witness
-- constructor, `sealedOn_of_own_column_gate` its own-column instance (the checker's
-- `sealed`), `plus_side_gate_forces_own` the slicer's closure fact locating the
-- genuinely-plus-side residue at overhangs, and `mkWld_sliceOf_complete` the registry's
-- completeness (disjoint components make a cell's writer unique). `oplace_pending`
-- closes `MenuSide`'s pending obligation, but only as a TWO-PASS fact: it needs the
-- movement arm's freshness through `OSync`, so `replay_menu` must be stated through
-- `OFull`.
#print axioms Reflect.sealedOn_of_gate_owner
#print axioms Reflect.sealedOn_of_own_column_gate
#print axioms Reflect.not_sealedOn_iff_checker
#print axioms Reflect.mkWld_sliceOf_complete
#print axioms Reflect.plus_side_gate_forces_own
#print axioms Reflect.oplace_pending

-- The owed sweep, both polarities: P2's nested folds read soundly (everything in the
-- result is an unbuilt cell of an admitted pending slice — `strandReason_sound`'s
-- `howed`) and INCLUSIVELY (every unbuilt cell of every admitted slice is covered —
-- the polarity the `AccessAll` threading consumes). `owedReady_complete` assembles the
-- admission from the model guard's domain facts, and `owedSweep_covers` composes the
-- two into the quantifier `strandReason_sound`'s conclusion is consumed at.
#print axioms Reflect.stepRun_owedSweep_mem
#print axioms Reflect.stepRun_owedSweep_sound
#print axioms Reflect.owedReady_complete
#print axioms Reflect.owedSweep_covers
#print axioms Reflect.owedGuard_accessAll

-- The `ResidentCert` row: `BraidConforming.esc` against what the movement pass verifies.
-- The exit witness is the perch and nothing else — the `.place` arm's closing ambient
-- assert is the ONLY post-world corridor any arm checks (`mbody_place_ambient`; the
-- emitted `es`/`ey` and a `.maneuver` cert's exit are pre-world facts with no climb from
-- the post-perch), and `sealing`/player travel unchanged through a burst's vanishings,
-- so the same row is the burst's CLOSING-world certificate. S1 is void at the
-- scaffold-free discharge state; M1/M2 ride the one mint discharge `hpm`, whose
-- production is the `DeliveredB` reconciliation.
#print axioms Reflect.mbody_place_ambient
#print axioms Reflect.residentCert_of_flatEscapes

-- The `DeliveredB` reconciliation — the braid guard against the checker's planes,
-- `MenuReunion`'s braid twin. `preemptOk_post` carries the superposition-plane
-- `WalkReach` across the placement (no shape promotion: the insert is schematic, fit
-- cells are not); `BraidReunion` names the plane residue and `braidGuard_of_preemptOk`
-- dispatches it — the reconciled arm is the guard's `WalkReach` arm at the post-plane,
-- the other arm is the reunion's payload (which, unlike `MenuReunion`'s, has no
-- P3-shaped discharge: `AccessibleFrom` does not produce a clean anchored fit).
-- `enterable_delivered` upgrades the entry corridors to the model's `Escape` at
-- `extOf`, and the two wake landings package as the recorded shape split:
-- any-neighbour → `MintTouch` (`gap`), support-column → `ContB`'s plane-equality
-- rider (`diag2`, window-free).
#print axioms Reflect.preemptOk_post
#print axioms Reflect.braidGuard_of_preemptOk
#print axioms Reflect.retainedGuard_of_preemptOk
#print axioms Reflect.escape_extOf_of_floodReach
#print axioms Reflect.enterable_delivered
#print axioms Reflect.mintTouch_of_corridor
#print axioms Reflect.contB_of_supportCorridor

-- The two-pass threading, landed as the handoff drafted it: `along_of_sync` run the
-- other way round from `orderAlong_of_pass` — payload side the ORDER loop, acceptance
-- side the MOVEMENT loop, relation `OFull` with its arguments swapped — so
-- `oplace_pending`'s two-pass fact rides every step. `menuBurstPendingAlong_of_pass`
-- is the composite payload, and `place_menu_item` the per-item reading with the served
-- slice's pendency unconditional.
#print axioms Reflect.pendingAlong_of_pass
#print axioms Reflect.menuBurstPendingAlong_of_pass
#print axioms Reflect.place_menu_item

-- The executable round's three serve-conjunct tests (`Data.braidOk`,
-- `Data.entrySealOk`, `Data.reserveUntouchedOk` — scaffold-free instants only; a
-- burst's placement is the pillar item's service), each reflected as its
-- `BraidConforming` field: `braid`, `entrySeal`'s inner conjunction, and `sep`
-- (`ReserveUntouched` at the post-placement state). Discovery sweep (provisional):
-- `entrySealOk`/`reserveUntouchedOk` corpus-free; `braidOk` fails 9,387 interleaved
-- traces — the recorded wake-below-begun adjudication, not a rendering error.
#print axioms Reflect.braidOk_sound
#print axioms Reflect.braidOk_false_heldAbove
#print axioms Reflect.entrySealOk_sound
#print axioms Reflect.reserveUntouchedOk_sound

-- Round 32: the owner's ruling on bursts, both halves. The executable half is the order
-- pass's L1 (`oPlaceBurst`) and U1 (the `.unscaffold` arm at the burst's closing cell): a
-- burst may serve the target its own committed column names, and may serve it exactly once.
-- The proof half is `OBurstInv` — `burst` is live exactly while scaffolding stands, which is
-- what makes "mid-burst" and "scaffolded" the same instants — plus the per-step reading
-- `BurstSide`, carried along an accepted run by `burstAlong_of_pass` with the invariant in
-- `along_of_sync`'s relation. `scaffold_opens_burst_item` retires the arm inventory's S4
-- residue: `find?` names the column `checkPillarChoice` was run at, so a burst's item IS a
-- `PillarChoiceSide` item, and `place_burst_item` says the block it serves is that item's
-- target.
#print axioms Reflect.isEmpty_erase_of_isEmpty
#print axioms Reflect.oburstInv_init
#print axioms Reflect.oPlaceRest_slot
#print axioms Reflect.oPlaceBurst_slot
#print axioms Reflect.oPlaceRest_tests
#print axioms Reflect.oPlaceRest_built
#print axioms Reflect.oPlaceRest_step
#print axioms Reflect.oPlaceRest_menu
#print axioms Reflect.oPlaceCommit_keep
#print axioms Reflect.oPlaceLedger_keep
#print axioms Reflect.oPlaceServe_keep
#print axioms Reflect.oPlaceLock_keep
#print axioms Reflect.oPlaceRest_keep
#print axioms Reflect.oPlaceBurst_keep
#print axioms Reflect.oPlaceBurst_shape
#print axioms Reflect.oarms_place_burst
#print axioms Reflect.obody_place_burst
#print axioms Reflect.oarms_unscaffold_burst
#print axioms Reflect.obody_unscaffold_burst
#print axioms Reflect.oarms_scaffold_choice
#print axioms Reflect.obody_scaffold_choice
#print axioms Reflect.oarms_burstInv
#print axioms Reflect.obody_burstInv
#print axioms Reflect.burstSide_of_yield
#print axioms Reflect.burstAlong_of_pass
#print axioms Reflect.menuOrBurstAlong_of_pass
#print axioms Reflect.place_burst_item
#print axioms Reflect.scaffold_opens_burst_item

-- The G/W/U delivery tests (the guard family's last unchecked vocabulary):
-- `Data.sealedWide` is `SealedOn` exactly (both polarities), `Data.delivered` is
-- `DeliveredB`'s three arms at the tracked `(anchor, W)` — `delivered_sound` concludes
-- the model's delivery there, and the domain lemmas send each field's hypotheses into
-- the checker's filters (`guard`/`wake` share the pre-triple and the eligible/frozen
-- pair; `unseals` triggers on `sealedWide` and post-filters on gates/waiting/seal).
-- The call sites live in the order loop's delivery discharge (`obodyDeliv`, fed by
-- `oPlaceCommit`'s pre-placement domain lists, held across bursts as `heldGuard` is).
#print axioms Reflect.sealedWide_iff
#print axioms Reflect.delivered_sound
#print axioms Reflect.gwFilter_of_hyps
#print axioms Reflect.eligPair_of_hyps
#print axioms Reflect.uPost_of_hyps
#print axioms Reflect.obodyDeliv_slot
#print axioms Reflect.obody_slot

-- The certified plane (stage A of the delivery-plane round): `certY` rides the braid
-- class as data with `atop ≤ certY` (`certLe`) and the cert's exit covering it at the
-- jump seam (`certY ≤ e.y + 1`); `DeliveredB.raise` is the one absorption lemma the
-- step theorems cite — every window-bearing delivery at `h₀` collapses to `WalkReach`
-- strictly above it, so obligations at the raised plane are corridor-free.
#print axioms Builder.windowStep_lev
#print axioms Builder.approachY_eq_support_of_cells_nil
#print axioms Builder.DeliveredB.raise
#print axioms Builder.DeliveredB.raise_le

-- The certified plane, discharged (stage B): the checker's discharge plane is
-- `Conformance.deliveryPlane` — the tracked anchor raised to the held placement's
-- movement-verified feet hint — and `serviceable_of_domain` is the death certificate
-- for the parked-fresh class: a slice the delivery domains admit always has a clean
-- fitting shape (gates⇒fit over the shape menu — boundary `lateral` for begun slices,
-- `shape_exists` plus the domain's own `!waiting` for fresh ones), so the domains
-- carry no serviceability filter by theorem.
#print axioms Reflect.serviceable_of_domain

-- The `find?`-acceptance reading of `obodyDeliv` — blocker (ii)'s last lemma: an
-- accepted step with a held window means `deliveryViolation = none` at the tracked
-- window and the resolved plane (`obodyDeliv_accept`), and the two `find?`-none
-- readings turn that into per-member executable delivery — G members outright, W
-- members under the released eligible/frozen pair, U members under the unsealed
-- post-filter — each landing on `delivered_sound` and the domain lemmas above.
#print axioms Reflect.obodyDeliv_accept
#print axioms Reflect.deliveryViolation_none_guard
#print axioms Reflect.deliveryViolation_none_unseal

-- The `replay_menu` round (2026-08-07): the discharge threading and the domain rows.
-- `deliv_discharged` walks a held delivery window along an accepted run to its
-- scaffold-free discharge instant (the pillar bookkeeping arms are the only steps in
-- between, and they preserve every field the discharge reads); the commit readers
-- expose the `.place` writes — the window itself, the braidOk routing, the post-state
-- untouched reserve, the first-serve entry seal — threaded to the obody level as one
-- dossier; the membership rows send per-slice facts into the held G/W/U lists with the
-- `begunPre` recovery exact in both serve cases; and `reserveOk_not_frozen` is the
-- item's `nf` field read off the ledger's L5 row through `frozen_complete`. The
-- assembly itself is boundary-stopped on the recorded open questions (the lock
-- exclusion of the wake/unseal families, the ratcheted exit plane, the `post` count
-- sync) — the closing Reflect.lean handoff carries the exact walls.
#print axioms Reflect.along_decompose
#print axioms Reflect.accepted_at
#print axioms Reflect.oPlaceCommit_deliv
#print axioms Reflect.oPlaceCommit_braid
#print axioms Reflect.oPlaceCommit_reserve
#print axioms Reflect.oPlaceServe_entrySeal
#print axioms Reflect.obody_pillar_fields
#print axioms Reflect.obody_deliv_accept
#print axioms Reflect.deliv_discharged
#print axioms Reflect.mem_filterMap_of_ite
#print axioms Reflect.deliveryDomains_mem_gw
#print axioms Reflect.deliveryDomains_mem_u
#print axioms Reflect.begunPre_first
#print axioms Reflect.begunPre_begun
#print axioms Reflect.reserveOk_not_frozen
#print axioms Reflect.oPlaceCommit_dossier
#print axioms Reflect.oPlaceLedger_dossier
#print axioms Reflect.oPlaceServe_dossier
#print axioms Reflect.oPlaceLock_dossier
#print axioms Reflect.oPlaceRest_dossier
#print axioms Reflect.oarms_place_dossier
#print axioms Reflect.obody_place_dossier
#print axioms Reflect.oarms_place_scaf
#print axioms Reflect.obody_place_scaf

-- Count exactness (OQ1, 2026-08-07): the slicer never pushes a cell twice — the scan's
-- `seen` guard IS the dedup — so the order pass's `remCount` equals the unbuilt count
-- exactly. `OCnt`'s inequality is sharpened to `OCntE`, threaded alongside `OFull`, and
-- read at a `.place` as the `post` field's two arms: a zeroed `rem[i]!` builds the whole
-- slice, a nonzero one names a still-unbuilt cell of it.
#print axioms Reflect.compIns_nodup
#print axioms Reflect.foldl_compIns_nodup
#print axioms Reflect.compAbsorb_nodup
#print axioms Reflect.compScan_nodup
#print axioms Reflect.compStep_nodup
#print axioms Reflect.foldl_compStep_nodup
#print axioms Reflect.components_nodup
#print axioms Reflect.mkWld_slices_nodup
#print axioms Reflect.countP_pred_of_nodup
#print axioms Reflect.ocntE_init
#print axioms Reflect.ocntE_yield
#print axioms Reflect.oplace_count_arms
#print axioms Reflect.countAlong_of_pass

-- OQ1's Finset bridge (2026-08-07): the count arms in the block tiers' own vocabulary.
-- Two membership sends carry the slice remainder, and the pending list's send carries
-- the menu's remainder — filtering INDICES by `≠ i` is filtering SLICES by `≠ TofOf i`.
-- `oplace_post_arms` is the `post` field verbatim at one accepted `.place`; `OStep`'s
-- pending reader is sharp on both sides, so the two arms line up with the count's.
#print axioms Reflect.sdiff_eq_empty_of_all_built
#print axioms Reflect.sdiff_nonempty_of_unbuilt
#print axioms Reflect.pendingMap_filter
#print axioms Reflect.oplace_post_arms

-- The `route` field's supplier (2026-08-08): the movement pass's own per-step run IS
-- `PlacedRun` at the `.place` arm (`mstep` lands on its successor shape), widened from
-- the checker's `OutOfBounds` exterior to the model's through the ingestion bounds —
-- `Ext` enters `WalkRun` only through a teleport's `Maneuver`, hence only through
-- `Walk.free`'s two exterior columns.
#print axioms Reflect.walk_extMono
#print axioms Reflect.maneuver_extMono
#print axioms Reflect.justified_extMono
#print axioms Reflect.walkRun_extMono
#print axioms Reflect.placedRun_of_mbody

-- The PLANE SPLIT (owner ruled (e1), 2026-08-08): `ResidentCert`'s exit-cover plane and
-- its population plane are now separate parameters, the population plane a trailing
-- optional defaulting to the anchor (so the flat driver, where `certY = atop`, reads
-- exactly as before) and the `esc`/`escape`/`residency`/`post` fields passing their own
-- `certY`. Judging the populations at the anchor is refuted at accepted instants (213 of
-- 480 measured instants per corpus, dissolved at the resolved plane); judging the exit at
-- the ratcheted plane is refuted by the 2026-08-07 seam census. The two frozen headline
-- statements are byte-identical across the change, and no proof body moved.
#print axioms Builder.BraidSched.step
#print axioms Builder.BraidSched.stepBlockRetained
#print axioms Builder.BraidSched.stepPillar
#print axioms Builder.BraidSched.stepPillarRetained
#print axioms Builder.BraidConforming.residencyPost
#print axioms Builder.ReachableBraidSched.workPost
#print axioms Builder.ReachableBraidConforming.workPost

-- The esc row's covered fragment (OQ3, 2026-08-07): the scaffold-free residency
-- dispatch at a caller-supplied exit, and the perch witness carrying every certified
-- plane up to one above the feet — band A of the seam census. The raised bands are the
-- recorded esc-plane adjudication, not proof work.
#print axioms Reflect.resident_of_exit
#print axioms Reflect.residentCert_of_flatEscapes_covered

-- The altitude reading of the population arms (2026-08-08): a pillared mint carries its
-- own `WalkReach` witness, so `esc`'s whole delivery obligation on both block tiers is
-- one inequality per owed mint slice — no delivery vocabulary and no pre/post premise
-- transport. What remains of the `esc` residue is exactly `lvl T ≤ certY`.
#print axioms Reflect.deliveredB_of_pillaredMint
#print axioms Reflect.resident_of_altitude
#print axioms Reflect.residentCert_of_flatEscapes_altitude

-- The lock-discharge invariant (OQ2 ruled (c), 2026-08-07): `wake`/`unseals` narrowed
-- to the owed-form `Gates` that `guard` already carries, so the model excuses exactly
-- the live-locked slices the checker's `pillarHeldPre` filter excludes. What the
-- serve-item assembly owes per live lock is carried here: every live lock's target
-- stays `eligible` (tested at commitment by `checkPillarChoice`, preserved because
-- `pending` only shrinks), read as the model's `¬ Held` at every sub-menu
-- (`olockInv_not_held`), and the geometry bridge refutes the owed-form `Gates`
-- wherever the lock's rendered next cell is not standing (`lock_refutes_owed_gates`).
#print axioms Reflect.eligible_sub
#print axioms Reflect.olockInv_init
#print axioms Reflect.oarms_lockInv
#print axioms Reflect.obody_lockInv
#print axioms Reflect.lockInvAlong_of_pass
#print axioms Reflect.olockInv_not_held
#print axioms Reflect.lock_refutes_owed_gates

-- The esc-plane decoupling (OQ3 ruled (c3), 2026-08-07): `ResidentCert`'s population
-- arms conclude at the anchor `atop` and `certY` keys only the exit-cover conjunct;
-- the item `esc` fields and `BraidSched.escape` instantiate `certY` at the
-- perch-covered plane (`b.y + 2` at a landing, `σ.feet.y + 1` in the scheduler).
-- `plane_congr` is the supply-site coercion between the two spellings of that plane.
#print axioms Builder.ResidentCert.plane_congr

-- The residency pass (f5, 2026-08-08): the checker judges `ResidentCert`'s population
-- arms at the DISCHARGE state, the very state `esc` reads them at, so the PRE-keyed
-- delivery domains no longer have to be transported across the placement. The rendering
-- row is `pillaredMint_iff` (the fit premise, both polarities), the pre-filter producer
-- is `escFilter_of_hyps` (every conjunct read at ONE state), the sweep reader is
-- `escViolation_none_delivered`, and the discharge threading is the delivery pass's
-- twin: `obodyDeliv_esc_accept` / `obody_esc_accept` / `esc_discharged`.
#print axioms Reflect.pillaredMint_iff
#print axioms Reflect.escFilter_of_hyps
#print axioms Reflect.escViolation_none_delivered
#print axioms Reflect.obodyDeliv_esc_accept
#print axioms Reflect.obody_esc_accept
#print axioms Reflect.esc_discharged

-- The ingestion correspondence, REPAIRED (2026-08-08). `no_total_solid` is why: the old
-- `ReplayInv.hsolid` / `ORender` third conjunct asked a finite `Std.HashSet C3` to answer
-- the model's `State.solid`, which is TRUE on the whole half-space `y < 0`, so every
-- theorem carrying `MReplay` or `ORender` was vacuous. `SolidCorr` is the satisfiable
-- replacement (sound everywhere, complete above the ground plane, floored);
-- `solidCorr_ground` exhibits a model, `solidCorr_of_solidLiveOf` shows it is what the
-- loop already maintains, `canStand_nonneg` is the linchpin that buys back the direction
-- the total form was invented for, and `canStand_complete_refuted` shows the direction
-- that is NOT bought back is FALSE rather than merely unproved. `GroundUnder` is the one
-- further ingestion premise the repair needs (the completeness half of the domain filter,
-- at a schematic cell resting on the ground plane) and `solidCorr_groundUnder_model`
-- exhibits a joint model of the two.
#print axioms Reflect.no_total_solid
#print axioms Reflect.solidCorr_ground
#print axioms Reflect.solidCorr_of_solidLiveOf
#print axioms Reflect.solidCorr_iff
#print axioms Reflect.solidCorr_air
#print axioms Reflect.solidCorr_feet
#print axioms Reflect.canStand_nonneg
#print axioms Reflect.shapes_cell_above_supp
#print axioms Reflect.schemOf_nonneg
#print axioms Reflect.solidCorr_groundUnder_model
#print axioms Reflect.render_hsolid
#print axioms Reflect.replayInv_model
#print axioms Reflect.mreplay_model

-- The frame split, resolved by the repair rather than by a hypothesis (2026-08-08). A
-- shift is not a symmetry of the model — `State.solid`'s `p.y < 0` moves with the
-- coordinates — so no transport between the order pass's SHIFTED frame and the movement
-- pass's RAW one can exist. `SolidCorr.floor` bounds the ingested terrain below and
-- `SolidCorr.sound` against an empty start bounds it above; they meet at `y = -1`, which
-- forces `oShift t = 0`. The two frames are the same frame at exactly the traces
-- `replay_physics_exact` already quantifies over.
#print axioms Reflect.terrain_ground_row
#print axioms Reflect.oShift_eq_zero
#print axioms Reflect.oSh_id
#print axioms Reflect.oSchem_eq

-- The post-state render and the render construction (2026-08-08). `oSolid`/`oSealing` had
-- no write lemma at all; with them the `.place` arm's render transports to the state the
-- item's post-placement fields are judged at (`oplace_render`), and the other six arms
-- follow their own frame (`obody_render`). `orender_init` derives the seed render from the
-- physics end theorem's own ingestion hypotheses — no new premise — and `replay_render`
-- threads the pair to every prefix of an accepted run, so every `∀ σ, ORender t r σ → …`
-- payload in the file speaks about a state that exists.
#print axioms Reflect.obody_place_seal
#print axioms Reflect.oplace_render
#print axioms Reflect.obody_render
#print axioms Reflect.orender_keep
#print axioms Reflect.orender_erase
#print axioms Reflect.orender_insert
#print axioms Reflect.obody_place_begunw
#print axioms Reflect.mbody_place_floor
#print axioms Reflect.mbody_scaffold_floor
#print axioms Reflect.mbody_unscaffold_unbuilt
#print axioms Reflect.jren_step
#print axioms Reflect.jren_prefix
#print axioms Reflect.oterr_eq_mterr
#print axioms Reflect.orender_init
#print axioms Reflect.replay_render
#print axioms Reflect.mtail_suffix
#print axioms Reflect.serve_site

-- The final assembly (2026-08-08). `OBSub`/`obody_bsub` is the one genuinely new run
-- fact the serve item needed — the built set stays inside the schematic at EVERY prefix,
-- an order-side induction off the `.place` arm's own slice-registry test, where the tree
-- previously had it only at the end of a run (`walkRun_built_sub`). `oOwed` is the
-- rendered live-lock population that instantiates `BraidConforming`'s `owed`: empty at
-- the served slice (so `gates` is unweakened) and holding a pillar-box cell at every
-- slice the checker's U family excluded (so `unseals` is voided by
-- `lock_refutes_owed_gates`, the owner's owed-form narrowing discharged rather than
-- assumed). `WinOf`/`windowStep_of_oWindow` is the window correspondence off
-- `oPlaceCommit_braid`'s true arm. `outOfBounds_extOf` retires the `route` field's
-- ingestion bounds outright — the extents are folds over the block array itself.
#print axioms Reflect.obsub_init
#print axioms Reflect.sliceOf_schem
#print axioms Reflect.obody_bsub
#print axioms Reflect.bsub_of_render
#print axioms Reflect.oOwed_mem
#print axioms Reflect.oOwed_elim
#print axioms Reflect.oOwed_served
#print axioms Reflect.oOwed_locked
#print axioms Reflect.mem_WinOf
#print axioms Reflect.windowStep_of_oWindow
#print axioms Reflect.along_decompose'
#print axioms Reflect.obody_done_not_pass
#print axioms Reflect.foldl_minProj_le_of_mem
#print axioms Reflect.le_foldl_maxProj_of_mem
#print axioms Reflect.schemOf_extents
#print axioms Reflect.outOfBounds_extOf
#print axioms Reflect.sealed_congr
#print axioms Reflect.sealedWide_congr

-- The serve-item master lemma and the menu end theorem. `serve_item` adjudicates one
-- accepted scaffold-free `.place` as a block-tier menu item at the state the run visits;
-- `replay_menu` is the run-level reading, with the burst arms (`place_burst_item`,
-- `scaffold_opens_burst_item`) covering the acts a block item deliberately does not.
#print axioms Reflect.serve_item
#print axioms Reflect.replay_menu
#print axioms Reflect.mreplay_scaf_empty
#print axioms Reflect.inv_of_empty_start
#print axioms Reflect.menu_ingestion_model

-- The ingestion contract, and the end theorems on acceptance alone (2026-08-08).
-- `Conformance.ingestOk` is a test the verdict runs, so the shape the correspondence needs
-- - one terrain plate, every cell on the ground row, the player standing on it - is forced
-- by acceptance instead of argued about the corpus. `ingest_parts` unpacks it,
-- `mreplay_of_ingest` generalizes `replayInv_model` from one ground cell to the whole row
-- and hands back `MReplay`/`MStand` at `⟨∅, ∅, toPos t.start⟩`, and `hpos_of_pass` reads the
-- terrain-below-schematic filter through it. `replay_physics_exact_of_pass` and
-- `replay_menu_of_pass` are then the end theorems with `Conformance.replay t = .pass x k n`
-- as their ONLY hypothesis. `ingest_model` is the contract's own model, at a trace whose
-- block array is not empty.
#print axioms Reflect.ingestOk_of_pass
#print axioms Reflect.replayInFrame_of_pass
#print axioms Reflect.oprologue_skipTest
#print axioms Reflect.mterrFold_contains
#print axioms Reflect.mterrFold_contains_fst
#print axioms Reflect.minit_solid_iff
#print axioms Reflect.minit_sealing_iff
#print axioms Reflect.ingest_parts
#print axioms Reflect.mreplay_of_ingest
#print axioms Reflect.hpos_of_pass
#print axioms Reflect.ingest_model
#print axioms Reflect.replay_physics_exact_of_pass
#print axioms Reflect.replay_menu_of_pass

-- The scaffold-free tier and the burst atom (2026-08-08). `replay_flat` answers, as a
-- theorem, which of the model's two schedule tiers a real trace lives in: the model state
-- an accepted run visits has `scaf = ∅` at every instant the checker's scaffold set is
-- empty, and the run's first and last instants are two of those. `otail_pass_scaf` and
-- `oscaf_final` are the tail's second test read off a `.pass` -- the twin of
-- `opending_final`. `replay_burst_atom` is the owner's burst ruling as a forward statement:
-- an opening scaffold determines a SPAN (`oburst_span`, a least index off `oscaf_final`,
-- so no `BurstSpan` premise), the span closes scaffold-free and stands scaffolded
-- throughout, it contains EXACTLY ONE schematic placement, that placement is the target the
-- burst's own pillar column was committed for, and across the span the model's built set
-- grows by exactly that one cell while its scaffold set returns to where it started. The
-- one genuinely new induction is the burst record's stability (`obody_burst_step`,
-- `oburst_span_carry`): while the scaffolding stands the target never moves and the served
-- flag only goes up, and only a `.place` moves it at all -- whence
-- `oburst_span_at_most_one`, since the flag IS the test L1 runs. "At least one" is the
-- closing vanishing's own test, routed through `obody_scaf_shrink` (only a vanishing can
-- empty the set). The `_of_pass` forms take acceptance as their only hypothesis.
#print axioms Reflect.otail_pass_scaf
#print axioms Reflect.oscaf_final
#print axioms Reflect.replay_flat
#print axioms Reflect.obody_of_scaf_ne
#print axioms Reflect.oarms_walk_burst
#print axioms Reflect.oarms_ret_burst
#print axioms Reflect.oarms_pillarChoice_burst
#print axioms Reflect.oarms_pillarAbandon_burst
#print axioms Reflect.oarms_unscaffold_burst_keep
#print axioms Reflect.oarms_scaffold_burst
#print axioms Reflect.oPlaceBurst_burst
#print axioms Reflect.obody_burst_step
#print axioms Reflect.oburst_span_carry
#print axioms Reflect.stepRun_append_of_accept'
#print axioms Reflect.stepRun_split_of_accept
#print axioms Reflect.stepRun_split_of_accept'
#print axioms Reflect.obody_scaf_shrink
#print axioms Reflect.mrun_append
#print axioms Reflect.mrun_built_of_noPlace
#print axioms Reflect.oburstInv_prefix
#print axioms Reflect.oburst_span_at_most_one
#print axioms Reflect.list_first_of_exists
#print axioms Reflect.list_ne_nil_concat
#print axioms Reflect.oburst_span
#print axioms Reflect.replay_burst_atom
#print axioms Reflect.replay_flat_of_pass
#print axioms Reflect.replay_burst_atom_of_pass

-- The burst contract, and the atom as a `PlacedRun` (2026-08-08). The checker gained two
-- tests, both measured free on 182,014 traces: a `.scaffold` taken inside a burst must
-- advance the BURST'S OWN column (`Conformance.burstOffColumn`; the record `find?` selects
-- is chosen by the CELL alone, so without it a burst could interleave two committed
-- columns and its interior would be no single column's run -- a gap the round exhibited by
-- construction, `tamper/twocolumn`), and no `.walk`/`.ret` may run between the served block
-- and the closing vanishings (`Conformance.burstServed`). `oarms_walk_notServed`,
-- `oarms_ret_notServed` and `oarms_scaffold_column` read the two tests back off an accepted
-- arm. `oburst_span_after_serve` is what they buy: after the serve NOTHING moves the
-- player, because the two movement arms are refused outright, a second placement is refused
-- by L1, and a `.scaffold` is refused by the two NEW tests TOGETHER -- the one-column test
-- forces the cell onto the burst's own column and that column's target is now built, which
-- `checkPillarChoice` rejects. `jren_run`/`replay_span_run` are the span-generic physics
-- run: `jren_prefix`'s induction with the events kept instead of discarded, so any two
-- decomposition points of an accepted trace are joined by a blocky `WalkRun`. Together they
-- upgrade `replay_burst_atom` from its state content to `PlacedRun` at the burst's opening
-- state -- literally `ShapeFits.placeEntryBlock`'s conclusion and literally
-- `BraidConforming.route`'s second disjunct.
#print axioms Conformance.burstOffColumn
#print axioms Conformance.burstServed
#print axioms Reflect.burstServed_true
#print axioms Reflect.burstOffColumn_eq
#print axioms Reflect.oarms_walk_notServed
#print axioms Reflect.oarms_ret_notServed
#print axioms Reflect.oarms_scaffold_column
#print axioms Reflect.obody_scaffold_column
#print axioms Reflect.mrun_feet_of_frozen
#print axioms Reflect.obuilt_run_mono
#print axioms Reflect.oburst_span_after_serve
#print axioms Reflect.jren_run
#print axioms Reflect.replay_span_run

-- The burst's window, and where its obligations discharge (2026-08-08). The third of the
-- three `scafLive.isEmpty`-gated `BraidConforming` obligations, settled positively.
-- `OMenuFields` names the fields a serve's ledger tests and its delivery discharge read;
-- `oburst_frozen` carries them across a placement-free stretch of a live burst, which is
-- the formal content of "the middle of a burst is not a state anything decides at" -- with
-- scaffolding standing the prologue is not entered at all, and every remaining arm writes
-- only the live sets, the pillar lists or the held guard. `OPlaceBurstDossier` is
-- `OPlaceDossier`'s mid-burst twin: the two clauses the checker gates away
-- (`reserveUntouchedOk`, the `braidOk` routing) are replaced by the FRAME, the tracked pair
-- riding through untouched. `oarms_unscaffold_window` is the anchor rule at the act's
-- closing state -- `windowStep` at the served block, keyed on the same router that splits
-- `BlockItem`'s two rows -- and `braidOk_pending_self` transports that router's verdict
-- back to the burst's OPENING pending list, which is the list `braidOk_sound` consumes.
-- `replay_burst_window` assembles them with `deliv_discharged`/`esc_discharged` unchanged:
-- premises are `hterr` and acceptance, and no model state appears.
#print axioms Reflect.OMenuFields
#print axioms Reflect.OMenuFields.rfl'
#print axioms Reflect.OMenuFields.trans
#print axioms Reflect.oarms_walk_frozen
#print axioms Reflect.oarms_ret_frozen
#print axioms Reflect.oarms_pillarChoice_frozen
#print axioms Reflect.oarms_pillarAbandon_frozen
#print axioms Reflect.oarms_scaffold_frozen
#print axioms Reflect.oarms_unscaffold_frozen
#print axioms Reflect.oarms_unscaffold_slots
#print axioms Reflect.oarms_unscaffold_window
#print axioms Reflect.obody_menu_of_scaf_ne
#print axioms Reflect.oburst_frozen
#print axioms Reflect.oarms_scaffold_track
#print axioms Reflect.obody_scaffold_track
#print axioms Reflect.OPlaceBurstDossier
#print axioms Reflect.oPlaceCommit_braid_ne
#print axioms Reflect.oPlaceCommit_dossier_ne
#print axioms Reflect.oPlaceLedger_dossier_ne
#print axioms Reflect.oPlaceServe_dossier_ne
#print axioms Reflect.oPlaceLock_dossier_ne
#print axioms Reflect.oPlaceRest_dossier_ne
#print axioms Reflect.oarms_place_dossier_ne
#print axioms Reflect.obody_place_dossier_ne
#print axioms Reflect.braidOk_pending_self
#print axioms Reflect.replay_burst_window
#print axioms Reflect.replay_burst_window_of_pass

-- (p1) The two menu tests a burst's served block now answers, and the two model-side
-- fields they buy. `entrySealOk` and `reserveUntouchedOk` each used to sit behind a
-- `scafLive.isEmpty &&` guard on their single call site, so for a burst target the checker
-- asked neither at any state; the guards are gone (a burst is ONE act judged at its opening
-- state, and both tests read `built`/`begun`/`pending` and nothing else, which
-- `oburst_frozen` freezes across the act's interior). `obody_place_untouched` and
-- `obody_place_entrySeal` are the two verdicts read off ANY accepted `.place`, chained up
-- the arm's six layers with NO scaffold hypothesis at all. `replay_burst_sep_entry` turns
-- them into `BraidConforming`'s `sep` and `entrySeal` at the burst's OPENING state, via
-- `replay_burst_window`'s interior freeze and three `replay_render` renders; the opening
-- model built set is read back through two of those renders rather than by an induction.
-- `checkPillarChoice`'s own seal loop is untouched and stays alongside: it tests the MIRROR
-- relation and carries no gate-box clause, so neither test implies the other.
#print axioms Reflect.oPlaceLedger_untouched
#print axioms Reflect.oPlaceServe_untouched
#print axioms Reflect.oPlaceLock_untouched
#print axioms Reflect.oPlaceRest_untouched
#print axioms Reflect.oarms_place_untouched
#print axioms Reflect.obody_place_untouched
#print axioms Reflect.oPlaceLock_entrySeal
#print axioms Reflect.oPlaceRest_entrySeal
#print axioms Reflect.oarms_place_entrySeal
#print axioms Reflect.obody_place_entrySeal
#print axioms Reflect.replay_burst_sep_entry
#print axioms Reflect.replay_burst_sep_entry_of_pass

-- (q1) THE FOLD. `replay_menu`'s first leg used to split at a scaffold-free instant and hand
-- a mid-burst placement to a separate arm — "it is the block the burst's own pillar column
-- was committed for", a fact about the checker's bookkeeping rather than an adjudication.
-- `replay_menu_folded` removes the split: EVERY schematic placement of an accepted trace is
-- one ACT (`mid₀ ++ .place … :: mid₁`, empty on both sides at a scaffold-free serve, the
-- burst's own span mid-burst) carrying exactly that placement, running from a scaffold-free
-- state to a scaffold-free state, and IS a `BlockItem` at the state it starts from — at the
-- same pending menu, live-lock population and tracked window on both sides of the old split.
-- `burst_serve_item` is the mid-burst half: `serve_item`'s field-by-field template rerun at
-- the burst's OPENING state, with `route` from `replay_burst_atom`'s `PlacedRun`, `sep` and
-- `entrySeal` from the two tests (p1) ungated, and `braid`/`certLe`/`guard`/`cont`/`wake`/
-- `unseals`/`esc` from the closing state's anchor rule and discharges. `burst_window_of_span`
-- is `replay_burst_window` with the span handed IN rather than derived — the same statement
-- is now its corollary at `oburst_span`'s own least span — which is what lets the atom's span
-- and the window's be the same one. `place_decomp_unique` identifies them (the atom proves
-- the span carries exactly ONE placement), `obody_scaf_grow` is the mirror of
-- `obody_scaf_shrink` (only a `.scaffold` takes the set from empty to non-empty), and
-- `last_flat_scaffold` walks a mid-burst placement BACK to the scaffold that opened its
-- burst — the greatest prefix at which the set is still empty, whose last conjunct is what
-- makes the recovered instant the right burst rather than a later one.
#print axioms Reflect.burst_window_of_span
#print axioms Reflect.place_decomp_unique
#print axioms Reflect.burst_serve_item
#print axioms Reflect.burst_serve_item_of_pass
#print axioms Reflect.obody_scaf_grow
#print axioms Reflect.last_flat_scaffold
#print axioms Reflect.replay_menu_folded
#print axioms Reflect.replay_menu_folded_of_pass
