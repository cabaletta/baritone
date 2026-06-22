import Proof3Splitters

open Proof3Splitters

-- Final tree-level / original-state theorems.
#print axioms Proof3Splitters.not_all_realThreeSplitters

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
