import Proof3Splitters
import PlusTeleport
import PeelWalk

open Proof3Splitters

-- Final tree-level / original-state theorems.
#print axioms Proof3Splitters.not_all_realThreeSplitters

-- Plus-proximity model with a teleporting return: order-free invariants, the maxY
-- invariant with suspension (reach-or-wait), unconditional progress and completion for
-- every conforming strategy, and the wait-graph acyclicity.
#print axioms PlusTeleport.gateBox_of_skyBox
#print axioms PlusTeleport.Inv.openSky
#print axioms PlusTeleport.air_of_unbuilt_gate
#print axioms PlusTeleport.shape_exists
#print axioms PlusTeleport.shape_fresh
#print axioms PlusTeleport.ShapeFits.execute
#print axioms PlusTeleport.dirt_bound
#print axioms PlusTeleport.Reach.mono
#print axioms PlusTeleport.waiting_evolve
#print axioms PlusTeleport.SchedInv.init
#print axioms PlusTeleport.SchedInv.service
#print axioms PlusTeleport.SchedInv.progress
#print axioms PlusTeleport.SchedInv.complete
#print axioms PlusTeleport.buildable_conforming
#print axioms PlusTeleport.no_wait_cycle
#print axioms PlusTeleport.buildable

-- Return-maneuver layer: level walks, the band flood, peel accessibility.
#print axioms PlusTeleport.openCol_of_unbuilt
#print axioms PlusTeleport.openCol_above_completed
#print axioms PlusTeleport.FloodReach.escape
#print axioms PlusTeleport.mem_erasedUpTo_iff
#print axioms PlusTeleport.peel_enter
#print axioms PlusTeleport.peel_access
#print axioms PlusTeleport.peel_leave

-- The return maneuver as a walk: leave along the persisting entry path, free exterior
-- descent, enter along the target's path.
#print axioms PlusTeleport.Escape.walk_out
#print axioms PlusTeleport.Escape.walk_in
#print axioms PlusTeleport.walk_atop
#print axioms PlusTeleport.erased_unbuilt_after
#print axioms PlusTeleport.return_maneuver

-- The band ordering in slice form, and the peel ledger as a state invariant:
-- preservation under eligible service, and sufficiency for every entry and leave.
#print axioms PlusTeleport.leave_access
#print axioms PlusTeleport.PeelSound.service
#print axioms PlusTeleport.PeelSound.reach
#print axioms PlusTeleport.PeelSound.leave
#print axioms PlusTeleport.peel_return

-- Walk-justified runs: every teleport in a run carries a walk, and every fitting shape
-- executes behind one.
#print axioms PlusTeleport.WalkRun.toRun
#print axioms PlusTeleport.WalkRun.of_head_walk
#print axioms PlusTeleport.ShapeFits.executeWalk

-- The mount and the full physically-executed scheduler step.
#print axioms PlusTeleport.porch_exists
#print axioms PlusTeleport.mount
#print axioms PlusTeleport.peel_service

-- The stance-free approach: both bands open for any pending slice; side stances mount
-- from the band above.
#print axioms PlusTeleport.PeelSound.reach_above
#print axioms PlusTeleport.peel_enter_above
#print axioms PlusTeleport.mount_lateral
#print axioms PlusTeleport.peel_service_lateral

-- Scaffolding is exempt from the peel order, as facts of the model: soundness and
-- corridors are indifferent to scaffold placement.
#print axioms PlusTeleport.PeelSound.scaf_indifferent
#print axioms PlusTeleport.Escape.scaf_indifferent

-- The side-scaffold Work: every gates-complete block is a jump place or side-
-- scaffoldable beneath; the Work executes from an existing stance, keeps the proximity
-- invariant in both roles, and no dependent of it is ever already built.
#print axioms PlusTeleport.jump_place_or_scaffoldable
#print axioms PlusTeleport.sidePlace_execute
#print axioms PlusTeleport.sidePlace_sky_safe
#print axioms PlusTeleport.sidePlace_no_built_dependent

-- The uniform discipline: scaffolding Works are works — clear sky for every pending
-- work of either kind, both roles, by the same transposition.
#print axioms PlusTeleport.GateSoundW.place
#print axioms PlusTeleport.openSky_works

-- The excuse: the proximity/peel cycle pardoned, with no side condition — the excused
-- invariant is maintained and still delivers every entry and leave; the two service
-- theorems run on it.
#print axioms PlusTeleport.PeelSound.toE
#print axioms PlusTeleport.PeelSoundE.service
#print axioms PlusTeleport.PeelSoundE.reach
#print axioms PlusTeleport.PeelSoundE.leave
#print axioms PlusTeleport.PeelSoundE.reach_above

-- The body discipline: eligibility over the two body bands only — the cycle-creating
-- leave-rank check was never needed. Maintained, sufficient in both directions, and
-- progress holds unconditionally: min-level max-rank is always serviceable.
#print axioms PlusTeleport.PeelSoundB.service
#print axioms PlusTeleport.PeelSoundB.reach
#print axioms PlusTeleport.PeelSoundB.leave
#print axioms PlusTeleport.PeelSoundB.reach_above
#print axioms PlusTeleport.HasPeel.unique
#print axioms PlusTeleport.HasLeaveRank.unique
#print axioms PlusTeleport.peel_progress

-- The continuation service (proximity unlock, stance on the seed), the reservation
-- that dissolves the horrible ascend counterexample, and the gap-seeded wake that
-- serves a broken ring through its own head-band touch corridor.
#print axioms PlusTeleport.peel_continue
#print axioms PlusTeleport.reserved_below
#print axioms PlusTeleport.peel_reenter
#print axioms PlusTeleport.peel_wake

-- The conforming class: the strategy is a black box over the menu of Java-rule
-- conforming choices; any choice preserves the entire ledger.
#print axioms PlusTeleport.DangerHold.mono
#print axioms PlusTeleport.Atomic.service
#print axioms PlusTeleport.Conforming.reserved
#print axioms PlusTeleport.Conforming.psound
#print axioms PlusTeleport.Conforming.serve_low
#print axioms PlusTeleport.WalkReach.mono
#print axioms PlusTeleport.waiting_evolve_walk
#print axioms PlusTeleport.Conforming.serve
#print axioms PlusTeleport.Held.mono
#print axioms PlusTeleport.not_held_iff_elig
#print axioms PlusTeleport.Serviceable.mono
#print axioms PlusTeleport.ShapeFits.ground_of_pending
#print axioms PlusTeleport.WalkSched.service

-- Progress: the menu is never empty, unconditionally. The bottom thaw — a
-- minimum-level pending slice is never frozen — is the strict leave floor's theorem:
-- rank-tied walls beside the corridor are forbidden, so the corridor sweeps the
-- frozen ring's footprint to a seed.
#print axioms PlusTeleport.min_level_unsuspended
#print axioms PlusTeleport.bottom_thaw
#print axioms PlusTeleport.WalkSched.available
#print axioms PlusTeleport.WalkSched.progress

-- Completion, on foot, for the whole conforming class: the induction over the class
-- step, the ground-served first placement from the exterior start, and the composed
-- end-to-end theorem.
#print axioms PlusTeleport.WalkSched.done
#print axioms PlusTeleport.WalkSched.complete
#print axioms PlusTeleport.ground_shape
#print axioms PlusTeleport.WalkSched.init
#print axioms PlusTeleport.walk_buildable_conforming

-- The slicer: the strategy's inputs computed and proven from the schematic — the
-- flood-fill components with their structure, the drained-band rank existence, and
-- the final theorem from the bare schematic and its physical premise alone.
#print axioms PlusTeleport.theSlices_good
#print axioms PlusTeleport.theSlices_conn
#print axioms PlusTeleport.theSlices_disj
#print axioms PlusTeleport.theSlices_cover
#print axioms PlusTeleport.band_drains
#print axioms PlusTeleport.theSlices_rkP
#print axioms PlusTeleport.theSlices_rkL
#print axioms PlusTeleport.buildable_on_foot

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
