import GuaranteedProgress
import TraceSoundness
import Proof3Splitters

/-!
# The axiom audit

    lake env lean AxiomCheck.lean

prints the axioms under every theorem `README.md` links — the seven headline theorems of
`GuaranteedProgress.lean` and `TraceSoundness.lean`, plus the separate `ThreeSplitters/`
development's headliner. Each line must report exactly

    [propext, Classical.choice, Quot.sound]

— mathlib's three standard axioms. Anything else, above all `sorryAx`, means a hole
somewhere beneath the statement, and this file is how it surfaces.

Auditing only these declarations is deliberate: every claim the README makes is one of
these theorems, and `#print axioms` is transitive — it reports the axioms of everything
a proof uses, all the way down. A `sorry`, a project-specific `axiom`, or a
`native_decide` anywhere in the tens of thousands of lines these theorems rest on would
show up here. (The finite regressions in `DeepPavedCounterexample.lean` do use
`native_decide`; they are not imported here and enter no soundness theorem.)
-/

-- The strategy guarantee (`GuaranteedProgress.lean`)
#print axioms Builder.menu_nonempty
#print axioms Builder.any_menu_choice_safe
#print axioms Builder.any_retained_choice_safe
#print axioms Builder.strategy_completes_any_schematic

-- Trace soundness (`TraceSoundness.lean`)
#print axioms Reflect.accepted_trace_builds_the_schematic
#print axioms Reflect.accepted_trace_on_the_menu
#print axioms Reflect.accepted_trace_never_stuck

-- The separate `ThreeSplitters/` development (its own README/OUTLINE live there)
#print axioms Proof3Splitters.not_all_realThreeSplitters
