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
