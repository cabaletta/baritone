import Proof3Splitters
import Progress
import Interleave
import Braid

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
-- completion theorem below does not require that lift.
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
