import Rules

/-!
# Lemmas about the rules, and the descent-guard arithmetic

Everything here is *derived* from `Rules.lean`; nothing adds a rule. `Rules.lean` is
kept free of proofs so it can be read side by side with `PlanValidator.java`; this file
holds

* the small facts the towers use about the rule relations themselves — a placed block
  lands against an existing solid face (`placed_against_solid`), climbs compose and end
  standably and survive feet moves, `blocky` is closed under composition;
* the arithmetic model of the Java planner's descent guard (`ImprintedWork`,
  `WorkCell`): the work record, `Navmesh.descentThreat`'s covering arithmetic, and the
  maximum-height witnesses that keep an arbitrary candidate-specific connectivity
  filter from emptying a nonempty work population.
-/

namespace Builder

/-- **Every placed block lands against an existing solid face** — the placement physics
made explicit. A `placeBlock` step stands the player either at the block's own cell
(jump stance: the solid footing is the cell directly below) or one above a cardinal
neighbour (perch stance: the solid footing is that same-level neighbour). Either way
`b` has a solid cell below it or cardinally beside it in the pre-state. This is
Minecraft's "a block cannot float"; the model derives it from the stance, not the other
way round. -/
theorem placed_against_solid {schematic : Finset Pos} {σ σ' : State} {b : Pos}
    (h : Step schematic σ (.placeBlock b) σ') :
    σ.solid b.down ∨ ∃ d ∈ dirs, σ.solid (b.side d) := by
  cases h with
  | placeBlock hb hair hstance hstand hhead hgate =>
    rcases hstance with hf | ⟨d, hd, hf⟩
    · exact Or.inl (by rw [hf] at hstand; exact hstand)
    · exact Or.inr ⟨d, hd, by rw [hf, Pos.up_down] at hstand; exact hstand⟩

theorem Climb.trans {σ : State} {p q r : Pos}
    (h1 : Climb σ p q) (h2 : Climb σ q r) : Climb σ p r := by
  induction h2 with
  | refl => exact h1
  | step _ hadj hy hstand hcell hhead hdesc hasc ih =>
    exact .step ih hadj hy hstand hcell hhead hdesc hasc

/-- A climb ends standably — or never left the start. -/
theorem Climb.endpoint {σ : State} {p t : Pos} (h : Climb σ p t) :
    t = p ∨ stanceOK σ t := by
  cases h with
  | refl => exact Or.inl rfl
  | step _ _ _ hstand hcell hhead _ _ => exact Or.inr ⟨hstand, hcell, hhead⟩

/-- A climb reads only the state's solids: it survives any state change that leaves the
built set and the scaffolds unchanged — in particular, a feet move. -/
theorem Climb.of_fields {σ σ' : State} (hb : σ'.built = σ.built)
    (hs : σ'.scaf = σ.scaf) {p q : Pos} (h : Climb σ p q) : Climb σ' p q := by
  have hsol : ∀ x, σ'.solid x ↔ σ.solid x := by
    intro x
    change x.y < 0 ∨ x ∈ σ'.built ∨ x ∈ σ'.scaf ↔ x.y < 0 ∨ x ∈ σ.built ∨ x ∈ σ.scaf
    rw [hb, hs]
  induction h with
  | refl => exact .refl
  | step _ hadj hy hstand hcell hhead hdesc hasc ih =>
    exact .step ih hadj hy ((hsol _).mpr hstand) (fun hc => hcell ((hsol _).mp hc))
      (fun hc => hhead ((hsol _).mp hc)) (fun hyy hc => hdesc hyy ((hsol _).mp hc))
      (fun hyy hc => hasc hyy ((hsol _).mp hc))

theorem blocky_nil : blocky [] := by intro e he; simp at he

theorem blocky_cons {e : Event} {es : List Event}
    (he : ∀ S b, e ≠ Event.placeSlice S b) (hes : blocky es) : blocky (e :: es) := by
  intro e' he' S b
  rcases List.mem_cons.mp he' with rfl | h
  · exact he S b
  · exact hes e' h S b

theorem blocky_append {a b : List Event} (ha : blocky a) (hb : blocky b) :
    blocky (a ++ b) := by
  intro e he S b'
  rcases List.mem_append.mp he with h | h
  · exact ha e h S b'
  · exact hb e h S b'

/-! ## The descent guard's arithmetic -/

/-- The part of Java's mutable `Work` record relevant to the descent guard. There is
deliberately no schematic/scaffold tag: `imagineDescentThreatIfPlacedAt` receives only
the work cell. A scaffold uses the jump subset of this stance repertoire, but the guard
and forced perch do not branch on that fact. -/
@[ext] structure ImprintedWork where
  block : Pos
  stance : Pos
deriving DecidableEq

namespace ImprintedWork

/-- The record names one geometrically possible stance. Actual Java imprinting also
requires that stance to be standable in the current navmesh; arithmetic guard lemmas
below do not need that state-dependent fact. -/
def Valid (w : ImprintedWork) : Prop := workStance w.block w.stance

/-- The complete state-local validity of one Java work record. The work kind changes
only ownership and the allowed stance subset: scaffold work is non-schematic and
jump-only; schematic work belongs to the target. Both kinds share standability,
freshness, landing headroom, and the ten-cell schematic gate. -/
def PhysicallyValid (schematic : Finset Pos) (σ : State) (scaffold : Prop)
    (w : ImprintedWork) : Prop :=
  w.Valid ∧ stanceOK σ w.stance ∧ ¬ σ.solid w.block ∧
    ¬ σ.solid w.block.up ∧ ¬ σ.solid w.block.up.up ∧
    (∀ q ∈ schematic, gateBox w.block q → q ∈ σ.built) ∧
    (scaffold → w.block ∉ schematic ∧ w.stance = w.block) ∧
    (¬ scaffold → w.block ∈ schematic)

/-- Read the same physical world with the player delivered to the imprinted stance. -/
def atStance (σ : State) (w : ImprintedWork) : State :=
  ⟨σ.built, σ.scaf, w.stance⟩

/-- **A physically valid registry entry is a real next placement once its stance is
delivered.** This is the exact local boundary between Java's work producer and the
return scheduler: no route or policy is hidden here. Scaffold and schematic records
use different state deltas but the same stance, support, headroom, and gate facts. -/
theorem PhysicallyValid.step {schematic : Finset Pos} {σ : State}
    {scaffold : Prop} {w : ImprintedWork}
    (h : w.PhysicallyValid schematic σ scaffold) :
    (scaffold ∧ Step schematic (atStance σ w) .scaffold
      ⟨σ.built, insert w.block σ.scaf, w.block.up⟩) ∨
    (¬ scaffold ∧ Step schematic (atStance σ w) (.placeBlock w.block)
      ⟨insert w.block σ.built, σ.scaf, w.block.up⟩) := by
  rcases h with ⟨hstance, hstand, hair, hup, huup, hgate, hscaf, hschem⟩
  by_cases hs : scaffold
  · left
    refine ⟨hs, ?_⟩
    have hkind := hscaf hs
    rw [hkind.2] at hstand
    unfold atStance
    rw [hkind.2]
    exact .scaffold hair hkind.1 hstand.1 hup huup hgate
  · right
    refine ⟨hs, ?_⟩
    unfold atStance
    exact .placeBlock (hschem hs) hair hstance hstand.1 hstand.2.2 hgate

/-- Java's `approachOf`: both a jump stance and a side stance are entered on the
uniform plane one above the work's block. -/
def approachY (w : ImprintedWork) : ℤ := w.block.y + 1

end ImprintedWork

/-! ## The stance-free existential guard

The abstract progress proof does not need to reproduce the stance chosen by Java.
Its population consists only of work cells that already have some executable menu
entry.  The one candidate needed for progress can therefore be selected by block
height alone. -/


end Builder
