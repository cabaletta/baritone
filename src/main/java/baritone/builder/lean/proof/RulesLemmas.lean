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

/-- The exact stance repertoire scanned by `Work.potentialStances`. Schematic work gets
the jump stance and four cardinal side stances; scaffold work is restricted to the jump
stance. The proposition-valued kind keeps this definition aligned with `PhysicallyValid`. -/
def RegistrationStance (scaffold : Prop) (block stance : Pos) : Prop :=
  workStance block stance ∧ (scaffold → stance = block)

/-- The correctness-relevant candidate set of `Navmesh.registerNewlyUnlockedWork`.
`live` abstracts the union of its two preferred tests: connected to the player, or in a
component already carrying imprinted work. A live standable stance is eligible
unconditionally; `forceImprint` additionally admits an otherwise dead standable stance.
The loop's preference order among eligible stances is intentionally absent. -/
def RegistrationCandidate (σ : State) (scaffold : Prop) (live : Pos → Prop)
    (forceImprint : Prop) (block stance : Pos) : Prop :=
  RegistrationStance scaffold block stance ∧ stanceOK σ stance ∧
    (live stance ∨ forceImprint)

/-- A physical work witness is in Java's registration candidate set whenever its stance
is live or the caller forces imprinting. In particular, the loop cannot park a forced
scaffold/peel work when the witness exists. -/
theorem PhysicallyValid.registrationCandidate
    {schematic : Finset Pos} {σ : State} {scaffold forceImprint : Prop}
    {live : Pos → Prop} {w : ImprintedWork}
    (h : w.PhysicallyValid schematic σ scaffold)
    (hadmit : live w.stance ∨ forceImprint) :
    RegistrationCandidate σ scaffold live forceImprint w.block w.stance := by
  rcases h with ⟨hvalid, hstand, -, -, -, -, hkind, -⟩
  exact ⟨⟨hvalid, fun hs => (hkind hs).2⟩, hstand, hadmit⟩

/-- Java is free to select a different eligible stance from the same registration scan.
That cannot invalidate the work: all block-local freshness, headroom, gate, and ownership
facts transfer, while candidate membership supplies the selected stance's repertoire and
standability. This is the local implementation refinement for the body of
`registerNewlyUnlockedWork`; only its caller must establish live-or-force admission. -/
theorem PhysicallyValid.ofRegistrationCandidate
    {schematic : Finset Pos} {σ : State} {scaffold forceImprint : Prop}
    {live : Pos → Prop} {w : ImprintedWork} {stance : Pos}
    (h : w.PhysicallyValid schematic σ scaffold)
    (hcandidate :
      RegistrationCandidate σ scaffold live forceImprint w.block stance) :
    (⟨w.block, stance⟩ : ImprintedWork).PhysicallyValid schematic σ scaffold := by
  rcases h with ⟨-, -, hair, hup, huup, hgate, hkind, howner⟩
  rcases hcandidate with ⟨⟨hvalid, hscaffoldStance⟩, hstand, -⟩
  exact ⟨hvalid, hstand, hair, hup, huup, hgate,
    (fun hs => ⟨(hkind hs).1, hscaffoldStance hs⟩), howner⟩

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

/-- The exact-equality escape arm in `Navmesh.descentThreat`: when the ordinary
approach is one too high, a jump-form work can be reached by a flat leap onto its
own cell at the escape plane. -/
def CoveredAt (escapeY : ℤ) (w : ImprintedWork) : Prop :=
  w.approachY ≤ escapeY ∨ (w.stance = w.block ∧ escapeY = w.block.y)

/-- `t` is globally topmost in the Java return ordering: no owed work has a higher
imprinted stance. Ties are intentionally permitted. -/
def Topmost (t : ImprintedWork) (owed : Finset ImprintedWork) : Prop :=
  ∀ w ∈ owed, w.stance.y ≤ t.stance.y

/-- Global maximum by the work cell's own Y, the order stored in
`SubtreeSummary.maxWorkY`. Java applies this order only inside the current component;
the global form below is the one sufficient without a speculative check. -/
def BlockTopmost (t : ImprintedWork) (owed : Finset ImprintedWork) : Prop :=
  ∀ w ∈ owed, w.block.y ≤ t.block.y

/-- The numeric part of `imagineDescentThreatIfPlacedAt`'s retained escape update.
`stillConnected` is the result of the speculative post-placement connectivity query. -/
def escapeAfter (perchY escapeY : ℤ) (stillConnected : Bool) : ℤ :=
  if perchY ≥ escapeY then perchY else if stillConnected then escapeY else perchY

/-- Whether or not the speculative placement retains the old escape component, the
post-placement escape is never below the forced perch. -/
theorem le_escapeAfter (perchY escapeY : ℤ) (stillConnected : Bool) :
    perchY ≤ escapeAfter perchY escapeY stillConnected := by
  by_cases h : perchY ≥ escapeY
  · simp only [escapeAfter, h, if_true]
    omega
  · cases stillConnected <;> simp only [escapeAfter, h, Bool.false_eq_true,
      if_false, if_true] <;> omega

/-- A valid work's approach is either one above its stance (jump form) or exactly
at its stance (side form). -/
theorem approach_eq_stance_or_succ {w : ImprintedWork} (hvalid : w.Valid) :
    w.approachY = w.stance.y ∨ w.approachY = w.stance.y + 1 := by
  rcases hvalid with h | ⟨d, -, h⟩
  · right
    simp only [approachY, h]
  · left
    simp only [approachY, h, Pos.up_y, Pos.side_y]

/-- **The descent guard's self-justification.** Place a globally highest imprinted
work and stand on the forced perch above its block. At every escape level retained
at or above that perch, every remaining valid work is covered by one of the first
or last arithmetic arms of `Navmesh.descentThreat`:

* lower stances, and side stances tied at the top, have their ordinary approach at
  or below the escape;
* a jump stance tied with a topmost side placement is the sole one-higher case. If
  the escape rose, its ordinary approach is covered; otherwise it is exactly the
  flat-leap arm.

The proof never inspects connectivity, component reunions, or work kind. Those can
only make the Java guard return `null` earlier. -/
theorem topmost_placement_covers (t : ImprintedWork) (owed : Finset ImprintedWork)
    (ht : t.Valid) (htop : t.Topmost owed) {escapeAfter : ℤ}
    (hperch : t.block.y + 1 ≤ escapeAfter) :
    ∀ w ∈ owed, w.Valid → w.CoveredAt escapeAfter := by
  intro w hw hvalid
  have hwy := htop w hw
  rcases ht with htJump | ⟨dt, -, htSide⟩
  · left
    simp only [htJump] at hwy
    rcases approach_eq_stance_or_succ hvalid with happ | happ <;>
      simp only [approachY] at happ ⊢
    · omega
    · omega
  · rcases hvalid with hwJump | ⟨dw, -, hwSide⟩
    · simp only [CoveredAt, approachY]
      by_cases heq : escapeAfter = w.block.y
      · exact Or.inr ⟨hwJump, heq⟩
      · left
        simp only [htSide, hwJump, Pos.up_y, Pos.side_y] at hwy
        omega
    · left
      simp only [approachY, htSide, hwSide, Pos.up_y, Pos.side_y] at hwy ⊢
      omega

/-- Global maximum block Y is an even simpler sufficient condition: every ordinary
approach is directly at or below the new perch, so neither stance form nor the flat
leap is needed. This does not justify Java's component-local `maxWorkY` selection
against higher foreign-component work; that is why the general placement path still
simulates the guard. -/
theorem blockTopmost_placement_covers (t : ImprintedWork)
    (owed : Finset ImprintedWork) (htop : t.BlockTopmost owed) {escapeAfter : ℤ}
    (hperch : t.block.y + 1 ≤ escapeAfter) :
    ∀ w ∈ owed, w.CoveredAt escapeAfter := by
  intro w hw
  left
  have hwy := htop w hw
  simp only [approachY]
  omega

/-- The exact speculative-escape specialization of `topmost_placement_covers`.
The connectivity result remains arbitrary because it affects neither the conclusion
nor the proof. -/
theorem topmost_placement_covers_after_rebase (t : ImprintedWork)
    (owed : Finset ImprintedWork) (ht : t.Valid) (htop : t.Topmost owed)
    (escapeY : ℤ) (stillConnected : Bool) :
    ∀ w ∈ owed, w.Valid →
      w.CoveredAt (escapeAfter (t.block.y + 1) escapeY stillConnected) :=
  topmost_placement_covers t owed ht htop
    (le_escapeAfter (t.block.y + 1) escapeY stillConnected)

/-- The part of the speculative descent guard that is sufficient independently of
connectivity and component reunions. The selected work is consumed; every other work
must be covered after the candidate-specific escape rebase. -/
def HeightGuardSafe (owed : Finset ImprintedWork) (oldEscapeY : ℤ)
    (stillConnected : ImprintedWork → Bool) (t : ImprintedWork) : Prop :=
  ∀ w ∈ owed.erase t,
    w.CoveredAt (escapeAfter (t.block.y + 1) oldEscapeY (stillConnected t))

/-- Every nonempty finite work population has a globally highest-stance member. This
is a mathematical witness for menu nonemptiness; it says nothing about which ordering
an implementation uses to select a candidate. -/
theorem exists_topmost {owed : Finset ImprintedWork} (hne : owed.Nonempty) :
    ∃ t ∈ owed, t.Topmost owed := by
  classical
  induction owed using Finset.induction_on with
  | empty => exact absurd hne Finset.not_nonempty_empty
  | @insert a owed ha ih =>
      by_cases hrest : owed.Nonempty
      · obtain ⟨t, ht, htop⟩ := ih hrest
        by_cases hta : t.stance.y ≤ a.stance.y
        · refine ⟨a, Finset.mem_insert_self _ _, ?_⟩
          intro w hw
          rw [Finset.mem_insert] at hw
          rcases hw with rfl | hw
          · omega
          · exact (htop w hw).trans hta
        · refine ⟨t, Finset.mem_insert_of_mem ht, ?_⟩
          intro w hw
          rw [Finset.mem_insert] at hw
          rcases hw with rfl | hw
          · omega
          · exact htop w hw
      · refine ⟨a, Finset.mem_insert_self _ _, ?_⟩
        intro w hw
        rw [Finset.mem_insert] at hw
        rcases hw with rfl | hw
        · omega
        · exact absurd ⟨w, hw⟩ hrest

/-- **Existential nonemptiness after the common guard filter.** For any candidate-
dependent connectivity simulation result, a nonempty finite population of valid works
contains a work that passes `HeightGuardSafe`: choose a globally highest stance.
The proof treats schematic and scaffold works identically and does not assert that
Java's sort chooses this witness. -/
theorem exists_heightGuardSafe {owed : Finset ImprintedWork} (hne : owed.Nonempty)
    (hvalid : ∀ w ∈ owed, w.Valid) (oldEscapeY : ℤ)
    (stillConnected : ImprintedWork → Bool) :
    ∃ t ∈ owed, HeightGuardSafe owed oldEscapeY stillConnected t := by
  obtain ⟨t, ht, htop⟩ := exists_topmost hne
  refine ⟨t, ht, ?_⟩
  have htop' : t.Topmost (owed.erase t) := fun w hw =>
    htop w (Finset.mem_of_mem_erase hw)
  have hcovered := topmost_placement_covers_after_rebase t (owed.erase t)
    (hvalid t ht) htop' oldEscapeY (stillConnected t)
  intro w hw
  exact hcovered w hw (hvalid w (Finset.mem_of_mem_erase hw))

end ImprintedWork

/-! ## The stance-free existential guard

The abstract progress proof does not need to reproduce the stance chosen by Java.
Its population consists only of work cells that already have some executable menu
entry.  The one candidate needed for progress can therefore be selected by block
height alone. -/

namespace WorkCell

/-- Maximum block height in a finite population of actual menu cells. -/
def Topmost (t : Pos) (works : Finset Pos) : Prop :=
  ∀ w ∈ works, w.y ≤ t.y

/-- The stance-independent sufficient part of the speculative descent guard. The
selected cell is consumed; every remaining work's ordinary approach plane is at or
below the escape retained after placing it. -/
def HeightGuardSafe (works : Finset Pos) (oldEscapeY : ℤ)
    (stillConnected : Pos → Bool) (t : Pos) : Prop :=
  ∀ w ∈ works.erase t,
    w.y + 1 ≤ ImprintedWork.escapeAfter (t.y + 1) oldEscapeY (stillConnected t)

/-- A maximum-height work cell passes the speculative descent guard regardless of
whether placing it preserves the old escape component. -/
theorem topmost_heightGuardSafe {works : Finset Pos} {t : Pos}
    (htop : Topmost t works) (oldEscapeY : ℤ)
    (stillConnected : Pos → Bool) :
    HeightGuardSafe works oldEscapeY stillConnected t := by
  intro w hw
  have hwy : w.y ≤ t.y := htop w (Finset.mem_of_mem_erase hw)
  have hperch := ImprintedWork.le_escapeAfter (t.y + 1) oldEscapeY (stillConnected t)
  omega

/-- Every nonempty finite population of actual menu cells has a maximum-height member.
No Java stance, splitter imprint, or candidate ordering occurs in this statement. -/
theorem exists_topmost {works : Finset Pos} (hne : works.Nonempty) :
    ∃ t ∈ works, Topmost t works := by
  classical
  induction works using Finset.induction_on with
  | empty => exact absurd hne Finset.not_nonempty_empty
  | @insert a works ha ih =>
      by_cases hrest : works.Nonempty
      · obtain ⟨t, ht, htop⟩ := ih hrest
        by_cases hta : t.y ≤ a.y
        · refine ⟨a, Finset.mem_insert_self _ _, ?_⟩
          intro w hw
          rw [Finset.mem_insert] at hw
          rcases hw with rfl | hw
          · omega
          · exact (htop w hw).trans hta
        · refine ⟨t, Finset.mem_insert_of_mem ht, ?_⟩
          intro w hw
          rw [Finset.mem_insert] at hw
          rcases hw with rfl | hw
          · omega
          · exact htop w hw
      · refine ⟨a, Finset.mem_insert_self _ _, ?_⟩
        intro w hw
        rw [Finset.mem_insert] at hw
        rcases hw with rfl | hw
        · omega
        · exact absurd ⟨w, hw⟩ hrest

/-- **The arbitrary-connectivity filter cannot empty a nonempty work-cell menu.** -/
theorem exists_heightGuardSafe {works : Finset Pos} (hne : works.Nonempty)
    (oldEscapeY : ℤ) (stillConnected : Pos → Bool) :
    ∃ t ∈ works, HeightGuardSafe works oldEscapeY stillConnected t := by
  obtain ⟨t, ht, htop⟩ := exists_topmost hne
  exact ⟨t, ht, topmost_heightGuardSafe htop oldEscapeY stillConnected⟩

end WorkCell

end Builder
