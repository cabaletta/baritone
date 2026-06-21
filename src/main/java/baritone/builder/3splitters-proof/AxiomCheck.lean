import Proof3Splitters

open ProofCodex

-- Final tree-level / original-state theorems.
#print axioms ProofCodex.not_all_realThreeSplitters

-- §9.6 liveness-hint: order-independent wake, both grounded mechanisms.
#print axioms ProofCodex.OriginalState.wake_downgraded_grounded
#print axioms ProofCodex.OriginalState.stanceProbe_wakes
#print axioms ProofCodex.OriginalState.cutProbe_wakes
#print axioms ProofCodex.OriginalState.stanceProbe_wakes_concrete

-- §9.6 mechanism dichotomy: exhaustive cases on the placement.
#print axioms ProofCodex.OriginalState.placement_trichotomy
#print axioms ProofCodex.OriginalState.severs_abandonedComponent
#print axioms ProofCodex.OriginalState.downgrade_mechanism
#print axioms ProofCodex.OriginalState.severed_fires_probe
#print axioms ProofCodex.OriginalState.mechanism_fires_probe
