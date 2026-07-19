import Progress

/-!
# The verified conformance core: the bounded ledger and its soundness

The executable half of the conformance harness, in the trust chain. Everything here is
a *bounded, decidable* mirror of `Strategy.lean`'s ledger — the flood as an iterated
step function over a finite box of columns, the erasure rounds as `Finset`s, the ranks
as bounded first-index searches — together with the soundness theorems that carry a
passing check back to the proven menu: `ledgerStepB_sound` certifies one choice as a
`LedgerStep`, and `replayB_sound` certifies a whole span replay, through
`span_linearize`, as a ledger-conforming completion order.

Only the sound direction is claimed (a passing check implies the menu; a failing check
implies nothing), which is all a certificate needs. Internally, though, the rank
computations are proven *exact* — both flood inclusions, and a strict-growth pigeonhole
bounding every first-contact round by the schematic's size — because the eligibility
and reservation obligations quantify over the true ranks on both sides.

The box `[lo.1, hi.1] × [lo.2, hi.2]` is a parameter with the schematic strictly
inside (`InBox`); the driver passes the bounding box padded by one. The exterior is
`extOf` — the open plain beyond the schematic's xz-bounds — whose in-box part is
decidable and seeds the flood; a step entering the box from beyond it lands on an
exterior column, so the bounded flood misses nothing (`floodB_complete`).

The positional fields of `Conforming` (shapes, the guard, the entry) are deliberately
not certified here: they are facts of the player's true position, the axis PLAN §13
classifies as Δ3 and audits separately.
-/

namespace Builder

/-! ## Decidability of the finite vocabulary -/

/-- The plus of a block, as a list. -/
def plusList (b : Pos) : List Pos := b :: dirs.map (b.side ·)

theorem inPlus_iff_mem {b c : Pos} : inPlus b c ↔ c ∈ plusList b := by
  unfold inPlus plusList
  simp only [List.mem_cons, List.mem_map]
  constructor
  · rintro (rfl | ⟨d, hd, rfl⟩)
    · exact Or.inl rfl
    · exact Or.inr ⟨d, hd, rfl⟩
  · rintro (rfl | ⟨d, hd, rfl⟩)
    · exact Or.inl rfl
    · exact Or.inr ⟨d, hd, rfl⟩

instance (b c : Pos) : Decidable (inPlus b c) :=
  decidable_of_iff _ inPlus_iff_mem.symm

theorem gateBox_iff_mem {b q : Pos} :
    gateBox b q ↔ ∃ c ∈ plusList b, q = c.down ∨ q = c.down.down := by
  constructor
  · rintro ⟨c, hc, h⟩
    exact ⟨c, inPlus_iff_mem.mp hc, h⟩
  · rintro ⟨c, hc, h⟩
    exact ⟨c, inPlus_iff_mem.mpr hc, h⟩

instance (b q : Pos) : Decidable (gateBox b q) :=
  decidable_of_iff _ gateBox_iff_mem.symm

instance (schematic : Finset Pos) (c : ℤ × ℤ) : Decidable (extOf schematic c) := by
  unfold extOf
  exact inferInstance

instance (c c' : ℤ × ℤ) : Decidable (colAdj c c') := by
  unfold colAdj
  exact inferInstance

instance (schematic built T : Finset Pos) : Decidable (Gates schematic built T) := by
  unfold Gates
  exact inferInstance

instance (E : Finset Pos) (p : Pos) : Decidable (p ∈ (↑E : Set Pos)) :=
  decidable_of_iff (p ∈ E) Finset.mem_coe.symm

instance (schematic E : Finset Pos) (y : ℤ) (c : ℤ × ℤ) :
    Decidable (bandBlocked schematic y ↑E c) := by
  unfold bandBlocked
  exact inferInstance

/-- Cardinal offsets are unit steps. -/
theorem dirs_bound {d : ℤ × ℤ} (hd : d ∈ dirs) :
    -1 ≤ d.1 ∧ d.1 ≤ 1 ∧ -1 ≤ d.2 ∧ d.2 ≤ 1 := by
  simp [dirs] at hd
  rcases hd with rfl | rfl | rfl | rfl <;> decide

/-! ## The bounded first-index search -/

/-- The first `j ∈ [k, k + fuel)` with `P j`. -/
def firstSuch (P : ℕ → Prop) [DecidablePred P] : ℕ → ℕ → Option ℕ
  | _, 0 => none
  | k, fuel + 1 => if P k then some k else firstSuch P (k + 1) fuel

theorem firstSuch_some {P : ℕ → Prop} [DecidablePred P] {k fuel p : ℕ}
    (h : firstSuch P k fuel = some p) :
    P p ∧ k ≤ p ∧ ∀ j, k ≤ j → j < p → ¬ P j := by
  induction fuel generalizing k with
  | zero => simp [firstSuch] at h
  | succ n ih =>
    by_cases hk : P k
    · simp [firstSuch, hk] at h
      subst h
      exact ⟨hk, le_refl _, fun j h1 h2 => absurd h1 (by omega)⟩
    · simp [firstSuch, hk] at h
      obtain ⟨hp, hkp, hmin⟩ := ih h
      refine ⟨hp, by omega, fun j h1 h2 => ?_⟩
      rcases eq_or_lt_of_le h1 with rfl | h3
      · exact hk
      · exact hmin j h3 h2

theorem firstSuch_complete {P : ℕ → Prop} [DecidablePred P] {p : ℕ} (hp : P p)
    (hmin : ∀ j < p, ¬ P j) {fuel : ℕ} (hlt : p < fuel) :
    firstSuch P 0 fuel = some p := by
  suffices h : ∀ f k, k ≤ p → p < k + f → firstSuch P k f = some p from
    h fuel 0 (by omega) (by omega)
  intro f
  induction f with
  | zero => intro k h1 h2; omega
  | succ n ih =>
    intro k h1 h2
    by_cases hkp : k = p
    · subst hkp
      simp [firstSuch, hp]
    · have h3 : ¬ P k := hmin k (by omega)
      simp [firstSuch, h3]
      exact ih (k + 1) (by omega) (by omega)

/-! ## The iterate fixpoint -/

/-- An inflationary step function bounded by a finite universe reaches a fixpoint
within `U.card` iterations: strict growth costs a card each round. -/
theorem iterate_fix {α : Type} {f : Finset α → Finset α}
    (hf : ∀ R, R ⊆ f R) {U : Finset α} (hU : ∀ R, R ⊆ U → f R ⊆ U)
    {R₀ : Finset α} (h₀ : R₀ ⊆ U) :
    f (f^[U.card] R₀) = f^[U.card] R₀ := by
  have hsub : ∀ k, f^[k] R₀ ⊆ U := by
    intro k
    induction k with
    | zero => exact h₀
    | succ n ih =>
      rw [Function.iterate_succ_apply']
      exact hU _ ih
  by_cases hstab : ∃ k ≤ U.card, f (f^[k] R₀) = f^[k] R₀
  · obtain ⟨k, hk, hfix⟩ := hstab
    have hprop : ∀ m, k ≤ m → f^[m] R₀ = f^[k] R₀ := by
      intro m hm
      induction m with
      | zero =>
        have hz : k = 0 := by omega
        subst hz
        rfl
      | succ n ih =>
        rcases Nat.lt_or_ge k (n + 1) with h | h
        · have h2 := ih (by omega)
          rw [Function.iterate_succ_apply', h2, hfix]
        · have hz : k = n + 1 := by omega
          subst hz
          rfl
    rw [hprop U.card hk]
    exact hfix
  · push Not at hstab
    have hgrow : ∀ k, k ≤ U.card → k ≤ (f^[k] R₀).card := by
      intro k
      induction k with
      | zero => omega
      | succ n ih =>
        intro hn
        have h1 := ih (by omega)
        have h2 : f^[n] R₀ ⊂ f^[n + 1] R₀ := by
          rw [Function.iterate_succ_apply']
          exact Finset.ssubset_iff_subset_ne.mpr
            ⟨hf _, fun h => hstab n (by omega) h.symm⟩
        have := Finset.card_lt_card h2
        omega
    have h1 := hgrow U.card (le_refl _)
    have h3 := hstab U.card (le_refl _)
    have h4 : f^[U.card] R₀ ⊂ f (f^[U.card] R₀) :=
      Finset.ssubset_iff_subset_ne.mpr ⟨hf _, fun h => h3 h.symm⟩
    have h5 := Finset.card_lt_card h4
    have h6 := Finset.card_le_card (hU _ (hsub U.card))
    omega

/-! ## The bounded flood -/

/-- The `n` integers starting at `a`, as a list. -/
def intRangeB (a : ℤ) : ℕ → List ℤ
  | 0 => []
  | n + 1 => a :: intRangeB (a + 1) n

theorem mem_intRangeB {x : ℤ} : ∀ {n : ℕ} {a : ℤ},
    x ∈ intRangeB a n ↔ a ≤ x ∧ x < a + n := by
  intro n
  induction n with
  | zero => simp [intRangeB]
  | succ m ih =>
    intro a
    simp only [intRangeB, List.mem_cons, ih]
    constructor
    · rintro (rfl | ⟨h1, h2⟩) <;> constructor <;> omega
    · intro ⟨h1, h2⟩
      rcases eq_or_lt_of_le h1 with rfl | h3
      · exact Or.inl rfl
      · exact Or.inr ⟨by omega, by omega⟩

/-- The box of columns the flood runs over. -/
def boxB (lo hi : ℤ × ℤ) : Finset (ℤ × ℤ) :=
  ((intRangeB lo.1 (hi.1 + 1 - lo.1).toNat).flatMap fun x =>
    (intRangeB lo.2 (hi.2 + 1 - lo.2).toNat).map fun z => (x, z)).toFinset

theorem mem_boxB {lo hi c : ℤ × ℤ} :
    c ∈ boxB lo hi ↔ lo.1 ≤ c.1 ∧ c.1 ≤ hi.1 ∧ lo.2 ≤ c.2 ∧ c.2 ≤ hi.2 := by
  simp only [boxB, List.mem_toFinset, List.mem_flatMap, List.mem_map, mem_intRangeB]
  constructor
  · rintro ⟨x, hx, z, hz, rfl⟩
    refine ⟨hx.1, by omega, hz.1, by omega⟩
  · intro ⟨h1, h2, h3, h4⟩
    exact ⟨c.1, ⟨h1, by omega⟩, c.2, ⟨h3, by omega⟩, Prod.mk.eta⟩

/-- The schematic sits strictly inside the box, so every column beside a schematic
column is in the box, and every in-box column beside an outside-box one is exterior. -/
def InBox (schematic : Finset Pos) (lo hi : ℤ × ℤ) : Prop :=
  ∀ q ∈ schematic, lo.1 < q.x ∧ q.x < hi.1 ∧ lo.2 < q.z ∧ q.z < hi.2

/-- The exterior seeds: the in-box part of `extOf`. -/
def seedsB (schematic : Finset Pos) (lo hi : ℤ × ℤ) : Finset (ℤ × ℤ) :=
  (boxB lo hi).filter fun c => extOf schematic c

/-- One flood round: everything reached, plus every unblocked box column beside it. -/
def floodStep (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ)
    (R : Finset (ℤ × ℤ)) : Finset (ℤ × ℤ) :=
  R ∪ (boxB lo hi).filter fun c =>
    ¬ bandBlocked schematic y ↑E c ∧ ∃ c' ∈ R, colAdj c' c

/-- The bounded flood: the step function run to its fixpoint. -/
def floodB (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ) : Finset (ℤ × ℤ) :=
  (floodStep schematic E y lo hi)^[(boxB lo hi).card] (seedsB schematic lo hi)

theorem floodStep_infl (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ)
    (R : Finset (ℤ × ℤ)) : R ⊆ floodStep schematic E y lo hi R :=
  Finset.subset_union_left

theorem floodStep_bounded (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ)
    (R : Finset (ℤ × ℤ)) (hR : R ⊆ boxB lo hi) :
    floodStep schematic E y lo hi R ⊆ boxB lo hi :=
  Finset.union_subset hR (Finset.filter_subset _ _)

theorem floodB_fixed (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ) :
    floodStep schematic E y lo hi (floodB schematic E y lo hi) =
      floodB schematic E y lo hi :=
  iterate_fix (U := boxB lo hi) (floodStep_infl schematic E y lo hi)
    (floodStep_bounded schematic E y lo hi) (Finset.filter_subset _ _)

theorem seedsB_subset_floodB (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ) :
    seedsB schematic lo hi ⊆ floodB schematic E y lo hi := by
  unfold floodB
  generalize (boxB lo hi).card = n
  induction n with
  | zero => exact subset_rfl
  | succ k ih =>
    rw [Function.iterate_succ_apply']
    exact ih.trans (floodStep_infl _ _ _ _ _ _)

/-- **Flood soundness**: every bounded-flood column is genuinely flood-reached. -/
theorem floodB_sound {schematic E : Finset Pos} {y : ℤ} {lo hi : ℤ × ℤ} {c : ℤ × ℤ}
    (h : c ∈ floodB schematic E y lo hi) :
    FloodReach (extOf schematic) schematic y ↑E c := by
  unfold floodB at h
  generalize hn : (boxB lo hi).card = n at h
  clear hn
  induction n generalizing c with
  | zero =>
    rw [Function.iterate_zero_apply] at h
    exact .ext (Finset.mem_filter.mp h).2
  | succ k ih =>
    rw [Function.iterate_succ_apply'] at h
    rcases Finset.mem_union.mp h with h | h
    · exact ih h
    · have h2 := Finset.mem_filter.mp h
      obtain ⟨hfree, c', hc', hadj⟩ := h2.2
      exact .step (ih hc') hadj hfree

/-- One cardinal step into the box from beyond it lands on an exterior column. -/
theorem ext_of_step_in {schematic : Finset Pos} {lo hi : ℤ × ℤ}
    (hbox : InBox schematic lo hi) {c c' : ℤ × ℤ}
    (hout : c ∉ boxB lo hi) (hin : c' ∈ boxB lo hi) (hadj : colAdj c c') :
    extOf schematic c' := by
  obtain ⟨d, hd, rfl⟩ := hadj
  have hb := dirs_bound hd
  unfold extOf
  by_cases h1 : c.1 < lo.1
  · refine Or.inl fun q hq => ?_
    have h2 := (hbox q hq).1
    change c.1 + d.1 < q.x
    omega
  by_cases h2 : hi.1 < c.1
  · refine Or.inr (Or.inl fun q hq => ?_)
    have h3 := (hbox q hq).2.1
    change q.x < c.1 + d.1
    omega
  by_cases h3 : c.2 < lo.2
  · refine Or.inr (Or.inr (Or.inl fun q hq => ?_))
    have h4 := (hbox q hq).2.2.1
    change c.2 + d.2 < q.z
    omega
  by_cases h4 : hi.2 < c.2
  · refine Or.inr (Or.inr (Or.inr fun q hq => ?_))
    have h5 := (hbox q hq).2.2.2
    change q.z < c.2 + d.2
    omega
  · exact absurd (mem_boxB.mpr ⟨by omega, by omega, by omega, by omega⟩) hout

/-- **Flood completeness**: every genuinely flood-reached in-box column is found. -/
theorem floodB_complete {schematic E : Finset Pos} {y : ℤ} {lo hi : ℤ × ℤ}
    (hbox : InBox schematic lo hi) {c : ℤ × ℤ}
    (h : FloodReach (extOf schematic) schematic y ↑E c) (hc : c ∈ boxB lo hi) :
    c ∈ floodB schematic E y lo hi := by
  induction h with
  | ext hext =>
    exact seedsB_subset_floodB _ _ _ _ _ (Finset.mem_filter.mpr ⟨hc, hext⟩)
  | @step c₀ c₁ h hadj hfree ih =>
    by_cases hc₀ : c₀ ∈ boxB lo hi
    · have hmem := ih hc₀
      rw [← floodB_fixed schematic E y lo hi]
      exact Finset.mem_union_right _
        (Finset.mem_filter.mpr ⟨hc, hfree, c₀, hmem, hadj⟩)
    · exact seedsB_subset_floodB _ _ _ _ _
        (Finset.mem_filter.mpr ⟨hc, ext_of_step_in hbox hc₀ hc hadj⟩)

/-! ## The bounded bands: touches, erasure rounds, ranks -/

/-- Bounded first contact (`Touched`): the flood holds a column beside a band cell of
`S`, the flood column expressed from the cell's side so the search is finite. -/
def touchedB (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ) (S : Finset Pos) :
    Prop :=
  ∃ q ∈ S, (q.y = y ∨ q.y = y + 1) ∧
    ∃ d ∈ dirs, (q.col.1 + d.1, q.col.2 + d.2) ∈ floodB schematic E y lo hi

/-- Bounded escape-plane contact (`LeaveTouched`): the same, without the row test. -/
def touchedLB (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ) (S : Finset Pos) :
    Prop :=
  ∃ q ∈ S, ∃ d ∈ dirs, (q.col.1 + d.1, q.col.2 + d.2) ∈ floodB schematic E y lo hi

instance (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ) (S : Finset Pos) :
    Decidable (touchedB schematic E y lo hi S) := by
  unfold touchedB
  exact inferInstance

instance (schematic E : Finset Pos) (y : ℤ) (lo hi : ℤ × ℤ) (S : Finset Pos) :
    Decidable (touchedLB schematic E y lo hi S) := by
  unfold touchedLB
  exact inferInstance

theorem neighbor_in_box {schematic : Finset Pos} {lo hi : ℤ × ℤ}
    (hbox : InBox schematic lo hi) {q : Pos} (hq : q ∈ schematic) {d : ℤ × ℤ}
    (hd : d ∈ dirs) : (q.col.1 + d.1, q.col.2 + d.2) ∈ boxB lo hi := by
  have h := hbox q hq
  have hb := dirs_bound hd
  rw [mem_boxB]
  change lo.1 ≤ q.x + d.1 ∧ q.x + d.1 ≤ hi.1 ∧ lo.2 ≤ q.z + d.2 ∧ q.z + d.2 ≤ hi.2
  omega

theorem touchedB_iff {schematic E : Finset Pos} {y : ℤ} {lo hi : ℤ × ℤ}
    {S : Finset Pos} (hbox : InBox schematic lo hi) (hS : ∀ q ∈ S, q ∈ schematic) :
    touchedB schematic E y lo hi S ↔ Touched (extOf schematic) schematic y ↑E S := by
  constructor
  · rintro ⟨q, hq, hrow, d, hd, hmem⟩
    exact ⟨(q.col.1 + d.1, q.col.2 + d.2), q.col, floodB_sound hmem,
      (show colAdj q.col _ from ⟨d, hd, rfl⟩).symm, q, hq, rfl, hrow⟩
  · rintro ⟨c, c', hr, hadj, q, hq, rfl, hrow⟩
    obtain ⟨d, hd, rfl⟩ := hadj.symm
    exact ⟨q, hq, hrow, d, hd,
      floodB_complete hbox hr (neighbor_in_box hbox (hS q hq) hd)⟩

theorem touchedLB_iff {schematic E : Finset Pos} {y : ℤ} {lo hi : ℤ × ℤ}
    {S : Finset Pos} (hbox : InBox schematic lo hi) (hS : ∀ q ∈ S, q ∈ schematic) :
    touchedLB schematic E y lo hi S ↔
      LeaveTouched (extOf schematic) schematic y ↑E S := by
  constructor
  · rintro ⟨q, hq, d, hd, hmem⟩
    exact ⟨(q.col.1 + d.1, q.col.2 + d.2), q.col, floodB_sound hmem,
      (show colAdj q.col _ from ⟨d, hd, rfl⟩).symm, q, hq, rfl⟩
  · rintro ⟨c, c', hr, hadj, q, hq, rfl⟩
    obtain ⟨d, hd, rfl⟩ := hadj.symm
    exact ⟨q, hq, d, hd,
      floodB_complete hbox hr (neighbor_in_box hbox (hS q hq) hd)⟩

/-- One erasure round (`erasedUpTo`'s step, as a function of the set). -/
def erasedStep (schematic : Finset Pos) (slices : List (Finset Pos)) (y : ℤ)
    (lo hi : ℤ × ℤ) (E : Finset Pos) : Finset Pos :=
  E ∪ (slices.filter fun S => decide (touchedB schematic E y lo hi S)).foldr
    (· ∪ ·) ∅

/-- The erasure rounds, bounded (`erasedUpTo`). -/
def erasedB (schematic : Finset Pos) (slices : List (Finset Pos)) (y : ℤ)
    (lo hi : ℤ × ℤ) : ℕ → Finset Pos
  | 0 => ∅
  | k + 1 => erasedStep schematic slices y lo hi (erasedB schematic slices y lo hi k)

theorem mem_listUnion {l : List (Finset Pos)} {q : Pos} :
    q ∈ l.foldr (· ∪ ·) ∅ ↔ ∃ S ∈ l, q ∈ S := by
  induction l with
  | nil => simp
  | cons S t ih => simp [ih]

theorem erasedB_eq {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} (hbox : InBox schematic lo hi)
    (hsub : ∀ S ∈ slices, ∀ q ∈ S, q ∈ schematic) (k : ℕ) :
    ↑(erasedB schematic slices y lo hi k) =
      erasedUpTo (extOf schematic) schematic slices y k := by
  induction k with
  | zero => simp [erasedB, erasedUpTo]
  | succ n ih =>
    ext q
    simp only [erasedB, erasedStep, erasedUpTo, Finset.coe_union, Set.mem_union,
      Finset.mem_coe, Set.mem_setOf_eq]
    constructor
    · rintro (h | h)
      · exact Or.inl (by rw [← ih]; exact h)
      · obtain ⟨S, hSf, hq⟩ := mem_listUnion.mp h
        obtain ⟨hSl, hT⟩ := List.mem_filter.mp hSf
        refine Or.inr ⟨S, hSl, ?_, hq⟩
        rw [← ih]
        exact (touchedB_iff hbox (hsub S hSl)).mp (of_decide_eq_true hT)
    · rintro (h | h)
      · exact Or.inl (by rw [← ih] at h; exact h)
      · obtain ⟨S, hSl, hT, hq⟩ := h
        refine Or.inr (mem_listUnion.mpr ⟨S, List.mem_filter.mpr ⟨hSl, ?_⟩, hq⟩)
        exact decide_eq_true
          ((touchedB_iff hbox (hsub S hSl)).mpr (by rw [ih]; exact hT))

theorem erasedB_subset {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} (hsub : ∀ S ∈ slices, ∀ q ∈ S, q ∈ schematic) (k : ℕ) :
    erasedB schematic slices y lo hi k ⊆ schematic := by
  induction k with
  | zero => simp [erasedB]
  | succ n ih =>
    refine Finset.union_subset ih ?_
    intro q hq
    obtain ⟨S, hSf, hqS⟩ := mem_listUnion.mp hq
    exact hsub S (List.mem_filter.mp hSf).1 q hqS

/-- Stagnation of the erasure propagates: each round is a function of the set. -/
theorem erasedB_stab {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} {k : ℕ}
    (h : erasedB schematic slices y lo hi (k + 1) =
      erasedB schematic slices y lo hi k) :
    ∀ m, k ≤ m →
      erasedB schematic slices y lo hi m = erasedB schematic slices y lo hi k := by
  intro m hm
  induction m with
  | zero =>
    have hz : k = 0 := by omega
    subst hz
    rfl
  | succ n ih =>
    rcases Nat.lt_or_ge k (n + 1) with h2 | h2
    · have h3 := ih (by omega)
      calc erasedB schematic slices y lo hi (n + 1)
          = erasedStep schematic slices y lo hi
            (erasedB schematic slices y lo hi n) := rfl
        _ = erasedStep schematic slices y lo hi
            (erasedB schematic slices y lo hi k) := by rw [h3]
        _ = erasedB schematic slices y lo hi (k + 1) := rfl
        _ = erasedB schematic slices y lo hi k := h
    · have hz : k = n + 1 := by omega
      subst hz
      rfl

/-- Erasure grows round by round. -/
theorem erasedB_mono_succ {schematic : Finset Pos} {slices : List (Finset Pos)}
    {y : ℤ} {lo hi : ℤ × ℤ} (k : ℕ) :
    erasedB schematic slices y lo hi k ⊆ erasedB schematic slices y lo hi (k + 1) :=
  Finset.subset_union_left

/-- **The fuel bound**: a first-true round of any erasure-monotone test is at most the
schematic's size — below it the erasure grows strictly, and it lives inside the
schematic. -/
theorem first_round_le_card {schematic : Finset Pos} {slices : List (Finset Pos)}
    {y : ℤ} {lo hi : ℤ × ℤ} (hsub : ∀ S ∈ slices, ∀ q ∈ S, q ∈ schematic)
    {P : Finset Pos → Prop} {p : ℕ}
    (hp : P (erasedB schematic slices y lo hi p))
    (hmin : ∀ j < p, ¬ P (erasedB schematic slices y lo hi j)) :
    p ≤ schematic.card := by
  by_contra hgt
  push Not at hgt
  -- below p the erasure must grow strictly: stagnation freezes the test forever
  have hstrict : ∀ k, k + 1 ≤ p →
      erasedB schematic slices y lo hi k ⊂ erasedB schematic slices y lo hi (k + 1) := by
    intro k hk
    refine Finset.ssubset_iff_subset_ne.mpr ⟨erasedB_mono_succ k, fun he => ?_⟩
    have hstab := erasedB_stab he.symm p (by omega)
    rcases Nat.lt_or_ge k p with h2 | h2
    · exact hmin k h2 (by rw [← hstab]; exact hp)
    · omega
  have hcard : ∀ k, k ≤ p → k ≤ (erasedB schematic slices y lo hi k).card := by
    intro k
    induction k with
    | zero => omega
    | succ n ih =>
      intro hn
      have h1 := ih (by omega)
      have h2 := Finset.card_lt_card (hstrict n (by omega))
      omega
  have h1 := hcard p (le_refl _)
  have h2 := Finset.card_le_card (erasedB_subset (y := y) (lo := lo) (hi := hi) hsub p)
  omega

/-! ## The bounded ranks -/

/-- The rank fuel: every first-contact round is `≤ schematic.card`. -/
def fuelB (schematic : Finset Pos) : ℕ := schematic.card + 1

/-- The bounded reach rank (`HasPeel`): the first round whose flood touches `S`. -/
def peelB (schematic : Finset Pos) (slices : List (Finset Pos)) (y : ℤ)
    (lo hi : ℤ × ℤ) (S : Finset Pos) : Option ℕ :=
  firstSuch (fun k => touchedB schematic (erasedB schematic slices y lo hi k) y lo hi S)
    0 (fuelB schematic)

/-- The bounded escape rank (`HasLeaveRank`). -/
def leaveB (schematic : Finset Pos) (slices : List (Finset Pos)) (y : ℤ)
    (lo hi : ℤ × ℤ) (S : Finset Pos) : Option ℕ :=
  firstSuch (fun k => touchedLB schematic (erasedB schematic slices y lo hi k) y lo hi S)
    0 (fuelB schematic)

theorem peelB_sound {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} {S : Finset Pos} {p : ℕ} (hbox : InBox schematic lo hi)
    (hsub : ∀ T ∈ slices, ∀ q ∈ T, q ∈ schematic) (hS : ∀ q ∈ S, q ∈ schematic)
    (h : peelB schematic slices y lo hi S = some p) :
    HasPeel (extOf schematic) schematic slices y S p := by
  obtain ⟨hp, -, hmin⟩ := firstSuch_some h
  refine ⟨?_, fun k hk => ?_⟩
  · rw [← erasedB_eq hbox hsub]
    exact (touchedB_iff hbox hS).mp hp
  · rw [← erasedB_eq hbox hsub]
    intro hT
    exact hmin k (by omega) hk ((touchedB_iff hbox hS).mpr hT)

theorem peelB_complete {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} {S : Finset Pos} {p : ℕ} (hbox : InBox schematic lo hi)
    (hsub : ∀ T ∈ slices, ∀ q ∈ T, q ∈ schematic) (hS : ∀ q ∈ S, q ∈ schematic)
    (h : HasPeel (extOf schematic) schematic slices y S p) :
    peelB schematic slices y lo hi S = some p := by
  have hp : touchedB schematic (erasedB schematic slices y lo hi p) y lo hi S := by
    refine (touchedB_iff hbox hS).mpr ?_
    rw [erasedB_eq hbox hsub]
    exact h.1
  have hmin : ∀ j < p,
      ¬ touchedB schematic (erasedB schematic slices y lo hi j) y lo hi S := by
    intro j hj hT
    refine h.2 j hj ?_
    rw [← erasedB_eq hbox hsub]
    exact (touchedB_iff hbox hS).mp hT
  exact firstSuch_complete hp hmin (by
    have := first_round_le_card
      (P := fun E => touchedB schematic E y lo hi S) hsub hp hmin
    unfold fuelB
    omega)

theorem leaveB_sound {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} {S : Finset Pos} {d : ℕ} (hbox : InBox schematic lo hi)
    (hsub : ∀ T ∈ slices, ∀ q ∈ T, q ∈ schematic) (hS : ∀ q ∈ S, q ∈ schematic)
    (h : leaveB schematic slices y lo hi S = some d) :
    HasLeaveRank (extOf schematic) schematic slices y S d := by
  obtain ⟨hp, -, hmin⟩ := firstSuch_some h
  refine ⟨?_, fun k hk => ?_⟩
  · rw [← erasedB_eq hbox hsub]
    exact (touchedLB_iff hbox hS).mp hp
  · rw [← erasedB_eq hbox hsub]
    intro hT
    exact hmin k (by omega) hk ((touchedLB_iff hbox hS).mpr hT)

theorem leaveB_complete {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} {S : Finset Pos} {d : ℕ} (hbox : InBox schematic lo hi)
    (hsub : ∀ T ∈ slices, ∀ q ∈ T, q ∈ schematic) (hS : ∀ q ∈ S, q ∈ schematic)
    (h : HasLeaveRank (extOf schematic) schematic slices y S d) :
    leaveB schematic slices y lo hi S = some d := by
  have hp : touchedLB schematic (erasedB schematic slices y lo hi d) y lo hi S := by
    refine (touchedLB_iff hbox hS).mpr ?_
    rw [erasedB_eq hbox hsub]
    exact h.1
  have hmin : ∀ j < d,
      ¬ touchedLB schematic (erasedB schematic slices y lo hi j) y lo hi S := by
    intro j hj hT
    refine h.2 j hj ?_
    rw [← erasedB_eq hbox hsub]
    exact (touchedLB_iff hbox hS).mp hT
  exact firstSuch_complete hp hmin (by
    have := first_round_le_card
      (P := fun E => touchedLB schematic E y lo hi S) hsub hp hmin
    unfold fuelB
    omega)

/-! ## The bounded ledger -/

/-- Guarded Option elimination, decidably: the property holds of the payload if any. -/
def onSome {α : Type} (o : Option α) (P : α → Prop) : Prop :=
  ∀ a, o = some a → P a

instance {α : Type} (o : Option α) (P : α → Prop) [DecidablePred P] :
    Decidable (onSome o P) :=
  match o with
  | none => isTrue fun _ h => nomatch h
  | some b =>
    decidable_of_iff (P b) ⟨fun hb a ha => by cases ha; exact hb, fun h => h b rfl⟩

/-- Guarded Option introduction, decidably: the payload exists and satisfies `P`. -/
def onSomeE {α : Type} (o : Option α) (P : α → Prop) : Prop :=
  ∃ a, o = some a ∧ P a

instance {α : Type} (o : Option α) (P : α → Prop) [DecidablePred P] :
    Decidable (onSomeE o P) :=
  match o with
  | none => isFalse fun ⟨_, h, _⟩ => nomatch h
  | some b =>
    decidable_of_iff (P b)
      ⟨fun hb => ⟨b, rfl, hb⟩, fun ⟨a, ha, h⟩ => by cases ha; exact h⟩

/-- The structural facts the mirrors need, decidable: every slice's cells sit in the
schematic at the slice's own level. -/
def structB (schematic : Finset Pos) (slices : List (Finset Pos)) : Prop :=
  ∀ S ∈ slices, ∀ q ∈ S, q ∈ schematic ∧ q.y = lvl S

instance (schematic : Finset Pos) (slices : List (Finset Pos)) :
    Decidable (structB schematic slices) := by
  unfold structB
  exact inferInstance

/-- A ranked slice holds a band cell: the row witness of its first contact. -/
theorem HasPeel_row {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {S : Finset Pos} {r : ℕ}
    (h : HasPeel Ext schematic slices y S r) : ∃ q ∈ S, q.y = y ∨ q.y = y + 1 := by
  obtain ⟨⟨c, c', hr, hadj, q, hq, hcol, hrow⟩, -⟩ := h
  exact ⟨q, hq, hrow⟩

/-- An escape-ranked slice is nonempty. -/
theorem HasLeaveRank_witness {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {S : Finset Pos} {d : ℕ}
    (h : HasLeaveRank Ext schematic slices y S d) : ∃ q, q ∈ S := by
  obtain ⟨⟨c, c', hr, hadj, q, hq, hcol⟩, -⟩ := h
  exact ⟨q, hq⟩

/-- The bounded charge of pending `U` in band `y` (`Charges`): reach form at its own
level, leave form one below. -/
def chargeB (schematic : Finset Pos) (slices : List (Finset Pos)) (lo hi : ℤ × ℤ)
    (y : ℤ) (U : Finset Pos) : Option (ℕ × Bool) :=
  if lvl U = y then (peelB schematic slices y lo hi U).map ((·, false))
  else if lvl U = y - 1 then (leaveB schematic slices y lo hi U).map ((·, true))
  else none

theorem chargeB_complete {schematic : Finset Pos} {slices : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {y : ℤ} {U : Finset Pos} {d : ℕ}
    (hbox : InBox schematic lo hi) (hstruct : structB schematic slices)
    (hUs : U ∈ slices)
    (hch : Charges (extOf schematic) schematic slices y U d) :
    (chargeB schematic slices lo hi y U = some (d, false) ∧ ∀ q ∈ U, q.y = y) ∨
    (chargeB schematic slices lo hi y U = some (d, true) ∧ ∀ q ∈ U, q.y = y - 1) := by
  have hsub : ∀ S ∈ slices, ∀ q ∈ S, q ∈ schematic :=
    fun S hS q hq => (hstruct S hS q hq).1
  rcases hch with ⟨hUlev, hp⟩ | ⟨hUlev, hl⟩
  · left
    obtain ⟨q, hq, -⟩ := HasPeel_row hp
    have h1 : lvl U = y := by
      have h2 := (hstruct U hUs q hq).2
      have h3 := hUlev q hq
      omega
    refine ⟨?_, hUlev⟩
    unfold chargeB
    rw [if_pos h1, peelB_complete hbox hsub (hsub U hUs) hp]
    rfl
  · right
    obtain ⟨q, hq⟩ := HasLeaveRank_witness hl
    have h1 : lvl U = y - 1 := by
      have h2 := (hstruct U hUs q hq).2
      have h3 := hUlev q hq
      omega
    refine ⟨?_, hUlev⟩
    unfold chargeB
    rw [if_neg (by omega), if_pos h1, leaveB_complete hbox hsub (hsub U hUs) hl]
    rfl

/-- The bounded body eligibility (`PeelEligibleB`), checked on the two bands the
choice's body meets — every spec band collapses onto them through the contact row. -/
def eligB (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (lo hi : ℤ × ℤ) (T : Finset Pos) : Prop :=
  ∀ y ∈ [lvl T, lvl T - 1],
    onSome (peelB schematic slices y lo hi T) fun r =>
      ∀ U ∈ remaining, U ≠ T →
        onSome (chargeB schematic slices lo hi y U) fun p =>
          p.1 ≤ r ∧ (0 < p.1 → p.2 = true → y = lvl T → p.1 < r)

instance (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (lo hi : ℤ × ℤ) (T : Finset Pos) :
    Decidable (eligB schematic slices remaining lo hi T) := by
  unfold eligB
  exact inferInstance

theorem eligB_sound {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {T : Finset Pos}
    (hbox : InBox schematic lo hi) (hstruct : structB schematic slices)
    (hrs : ∀ U ∈ remaining, U ∈ slices) (hTs : T ∈ slices)
    (h : eligB schematic slices remaining lo hi T) :
    PeelEligibleB (extOf schematic) schematic slices remaining T := by
  intro y r hp U hU hUT d hch
  have hsub : ∀ S ∈ slices, ∀ q ∈ S, q ∈ schematic :=
    fun S hS q hq => (hstruct S hS q hq).1
  obtain ⟨q, hqT, hrow⟩ := HasPeel_row hp
  have hqy := (hstruct T hTs q hqT).2
  have hmem : y ∈ [lvl T, lvl T - 1] := by
    have hy : y = lvl T ∨ y = lvl T - 1 := by rcases hrow with h1 | h1 <;> omega
    rcases hy with rfl | h2
    · simp
    · rw [h2]
      simp
  have h3 := h y hmem r (peelB_complete hbox hsub (hsub T hTs) hp) U hU hUT
  rcases chargeB_complete hbox hstruct (hrs U hU) hch with ⟨hcb, hUlev⟩ | ⟨hcb, hUlev⟩
  · have h5 := h3 (d, false) hcb
    refine ⟨h5.1, fun hd0 hTlev hUlev' => ?_⟩
    obtain ⟨q₀, hq₀, -⟩ :=
      HasPeel_row (hch.resolve_right fun hc => by
        obtain ⟨q₁, hq₁⟩ := HasLeaveRank_witness hc.2
        have := hc.1 q₁ hq₁
        have := hUlev q₁ hq₁
        omega).2
    have h6 := hUlev q₀ hq₀
    have h7 := hUlev' q₀ hq₀
    omega
  · have h5 := h3 (d, true) hcb
    refine ⟨h5.1, fun hd0 hTlev hUlev' => ?_⟩
    have h6 := hTlev q hqT
    exact h5.2 hd0 rfl (by omega)

/-- The bounded drain relation (`Drains`). -/
def drainsB (schematic : Finset Pos) (slices : List (Finset Pos)) (lo hi : ℤ × ℤ)
    (R U : Finset Pos) : Prop :=
  lvl U = lvl R - 2 ∧
    onSomeE (peelB schematic slices (lvl R - 1) lo hi R) fun r =>
      onSomeE (leaveB schematic slices (lvl R - 1) lo hi U) fun d => r < d

instance (schematic : Finset Pos) (slices : List (Finset Pos)) (lo hi : ℤ × ℤ)
    (R U : Finset Pos) : Decidable (drainsB schematic slices lo hi R U) := by
  unfold drainsB
  exact inferInstance

theorem drainsB_of {schematic : Finset Pos} {slices : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {R U : Finset Pos}
    (hbox : InBox schematic lo hi) (hstruct : structB schematic slices)
    (hRs : R ∈ slices) (hUs : U ∈ slices)
    (h : Drains (extOf schematic) schematic slices R U) :
    drainsB schematic slices lo hi R U := by
  obtain ⟨r, d, hpR, hUlev, hlr, hrd⟩ := h
  have hsub : ∀ S ∈ slices, ∀ q ∈ S, q ∈ schematic :=
    fun S hS q hq => (hstruct S hS q hq).1
  obtain ⟨q, hq⟩ := HasLeaveRank_witness hlr
  refine ⟨?_, r, peelB_complete hbox hsub (hsub R hRs) hpR,
    d, leaveB_complete hbox hsub (hsub U hUs) hlr, hrd⟩
  have h2 := (hstruct U hUs q hq).2
  have h3 := hUlev q hq
  omega

/-- The bounded seed exemption (`GapSeeded`). -/
def gapSeededB (schematic : Finset Pos) (slices : List (Finset Pos)) (lo hi : ℤ × ℤ)
    (R : Finset Pos) : Prop :=
  onSomeE (peelB schematic slices (lvl R - 1) lo hi R) fun r =>
    ∃ x ∈ R, ∃ c ∈ plusList x,
      c.col ∈ floodB schematic (erasedB schematic slices (lvl R - 1) lo hi (r + 1))
        (lvl R - 1) lo hi ∧
      c.down ∉ schematic ∧ (c.down.down ∈ schematic ∨ c.down.down.y < 0)

instance (schematic : Finset Pos) (slices : List (Finset Pos)) (lo hi : ℤ × ℤ)
    (R : Finset Pos) : Decidable (gapSeededB schematic slices lo hi R) := by
  unfold gapSeededB
  exact inferInstance

theorem gapSeededB_sound {schematic : Finset Pos} {slices : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {R : Finset Pos}
    (hbox : InBox schematic lo hi) (hstruct : structB schematic slices)
    (hRs : R ∈ slices)
    (h : gapSeededB schematic slices lo hi R) :
    GapSeeded (extOf schematic) schematic slices R := by
  obtain ⟨r, hpB, x, hx, c, hc, hflood, hdown, hsupp⟩ := h
  have hsub : ∀ S ∈ slices, ∀ q ∈ S, q ∈ schematic :=
    fun S hS q hq => (hstruct S hS q hq).1
  refine ⟨r, peelB_sound hbox hsub (hsub R hRs) hpB, x, hx, c,
    inPlus_iff_mem.mpr hc, ?_, hdown, hsupp⟩
  have h2 := floodB_sound hflood
  rwa [erasedB_eq hbox hsub] at h2

/-- The bounded reservation (`ReserveFor`). -/
def reserveB (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (lo hi : ℤ × ℤ) (built : Finset Pos) (T : Finset Pos) : Prop :=
  ∀ R ∈ remaining, R ≠ T →
    (∃ U ∈ remaining, U ≠ T ∧ drainsB schematic slices lo hi R U) →
    (∃ b ∈ R, ∃ s ∈ schematic, gateBox b s ∧ s ∉ built ∧ s ∉ T) ∨
    gapSeededB schematic slices lo hi R

instance (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (lo hi : ℤ × ℤ) (built : Finset Pos) (T : Finset Pos) :
    Decidable (reserveB schematic slices remaining lo hi built T) := by
  unfold reserveB
  exact inferInstance

theorem reserveB_sound {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {built : Finset Pos} {T : Finset Pos}
    (hbox : InBox schematic lo hi) (hstruct : structB schematic slices)
    (hrs : ∀ U ∈ remaining, U ∈ slices)
    (h : reserveB schematic slices remaining lo hi built T) :
    ReserveFor (extOf schematic) schematic slices remaining built T := by
  intro R hR hRT hdanger
  obtain ⟨U, hU, hUT, hdr⟩ := hdanger
  rcases h R hR hRT ⟨U, hU, hUT, drainsB_of hbox hstruct (hrs R hR) (hrs U hU) hdr⟩ with
    hcell | hseed
  · exact Or.inl hcell
  · exact Or.inr (gapSeededB_sound hbox hstruct (hrs R hR) hseed)

/-! ## The certified step and the certified replay -/

/-- The bounded ledger step: the decidable check whose success certifies
`LedgerStep`. -/
def ledgerStepB (schematic : Finset Pos) (lo hi : ℤ × ℤ)
    (slices remaining : List (Finset Pos)) (built : Finset Pos) (T : Finset Pos) :
    Prop :=
  structB schematic slices ∧ (∀ U ∈ remaining, U ∈ slices) ∧ T ∈ remaining ∧
    Gates schematic built T ∧
    eligB schematic slices remaining lo hi T ∧
    reserveB schematic slices remaining lo hi built T

instance (schematic : Finset Pos) (lo hi : ℤ × ℤ)
    (slices remaining : List (Finset Pos)) (built : Finset Pos) (T : Finset Pos) :
    Decidable (ledgerStepB schematic lo hi slices remaining built T) := by
  unfold ledgerStepB
  exact inferInstance

/-- **The certified step.** A passing bounded check is a `LedgerStep` of the proven
menu. -/
theorem ledgerStepB_sound {schematic : Finset Pos} {lo hi : ℤ × ℤ}
    {slices remaining : List (Finset Pos)} {built : Finset Pos} {T : Finset Pos}
    (hbox : InBox schematic lo hi)
    (h : ledgerStepB schematic lo hi slices remaining built T) :
    LedgerStep (extOf schematic) schematic slices remaining built T := by
  obtain ⟨hstruct, hrs, hmem, hgates, helig, hres⟩ := h
  exact ⟨hmem, hgates, eligB_sound hbox hstruct hrs (hrs T hmem) helig,
    reserveB_sound hbox hstruct hrs hres⟩

/-- The list prefix of a split. -/
theorem take_split {α : Type} :
    ∀ (pre : List α) (l : List α), (pre ++ l).take pre.length = pre
  | [], _ => rfl
  | a :: t, l => congrArg (a :: ·) (take_split t l)

theorem take_split_succ {α : Type} :
    ∀ (pre : List α) (e : α) (l : List α),
      (pre ++ e :: l).take (pre.length + 1) = pre ++ [e]
  | [], _, _ => rfl
  | a :: t, e, l => congrArg (a :: ·) (take_split_succ t e l)

theorem getElem?_split {α : Type} (pre : List α) (e : α) (post : List α) :
    (pre ++ e :: post)[pre.length]? = some e := by
  simp

/-- One event's obligation: the full ledger check at a begin, the reservation
rechecked for every open span at a finish. -/
def replayCheckB (schematic : Finset Pos) (lo hi : ℤ × ℤ)
    (slices : List (Finset Pos)) (evs : List SpanEv) (i : ℕ) : SpanEv → Prop
  | .begin T =>
    ledgerStepB schematic lo hi slices (remOf slices (evs.take i))
      (builtOf (evs.take i)) T
  | .finish _ =>
    ∀ T ∈ remOf slices (evs.take (i + 1)),
      SpanEv.begin T ∈ evs.take i →
      reserveB schematic slices (remOf slices (evs.take (i + 1))) lo hi
        (builtOf (evs.take (i + 1))) T

instance (schematic : Finset Pos) (lo hi : ℤ × ℤ) (slices : List (Finset Pos))
    (evs : List SpanEv) (i : ℕ) (e : SpanEv) :
    Decidable (replayCheckB schematic lo hi slices evs i e) :=
  match e with
  | .begin T => inferInstanceAs (Decidable (ledgerStepB _ _ _ _ _ _ T))
  | .finish _ => inferInstanceAs (Decidable (∀ T ∈ _, _ ∈ _ → reserveB _ _ _ _ _ _ T))

/-- The bounded span replay. -/
def replayB (schematic : Finset Pos) (lo hi : ℤ × ℤ) (slices : List (Finset Pos))
    (evs : List SpanEv) : Prop :=
  ∀ i < evs.length, onSome evs[i]? (replayCheckB schematic lo hi slices evs i)

instance (schematic : Finset Pos) (lo hi : ℤ × ℤ) (slices : List (Finset Pos))
    (evs : List SpanEv) : Decidable (replayB schematic lo hi slices evs) := by
  unfold replayB
  exact inferInstance

/-- **The certified replay.** A passing bounded span replay certifies, through
`span_linearize`, that every slice satisfies the full ledger menu at its own finish:
the completion order is a ledger-conforming sequence of the proven menu. -/
theorem replayB_sound {schematic : Finset Pos} {lo hi : ℤ × ℤ}
    {slices : List (Finset Pos)} {evs : List SpanEv}
    (hbox : InBox schematic lo hi)
    (hrep : replayB schematic lo hi slices evs) :
    ∀ pre T post, evs = pre ++ SpanEv.finish T :: post →
      SpanEv.begin T ∈ pre → T ∉ finishedOf pre →
      LedgerStep (extOf schematic) schematic slices (remOf slices pre)
        (builtOf pre) T := by
  refine span_linearize ?_ ?_
  · -- every begin passes the bounded check
    intro pre T post hsplit
    have hlen : pre.length < evs.length := by
      rw [hsplit, List.length_append, List.length_cons]
      omega
    have h := hrep pre.length hlen (SpanEv.begin T)
      (by rw [hsplit]; exact getElem?_split pre _ post)
    replace h : ledgerStepB schematic lo hi slices
        (remOf slices (evs.take pre.length)) (builtOf (evs.take pre.length)) T := h
    rw [show evs.take pre.length = pre by rw [hsplit]; exact take_split pre _] at h
    exact ledgerStepB_sound hbox h
  · -- every finish re-asserts the reservation for every open span
    intro pre X post T hsplit hbT hTnf
    -- T is a slice: its own begin passed the bounded check
    obtain ⟨pre₀, post₀, hpre⟩ := List.append_of_mem hbT
    have hsplit₀ : evs = pre₀ ++ SpanEv.begin T ::
        (post₀ ++ SpanEv.finish X :: post) := by
      rw [hsplit, hpre]
      simp
    have hlen₀ : pre₀.length < evs.length := by
      rw [hsplit₀, List.length_append, List.length_cons]
      omega
    have h₀ := hrep pre₀.length hlen₀ (SpanEv.begin T)
      (by rw [hsplit₀]; exact getElem?_split pre₀ _ _)
    replace h₀ : ledgerStepB schematic lo hi slices
        (remOf slices (evs.take pre₀.length)) (builtOf (evs.take pre₀.length)) T := h₀
    have hTs : T ∈ slices := (mem_remOf.mp h₀.2.2.1).1
    -- the finish event's recheck, transported to the split's state
    have hlen : pre.length < evs.length := by
      rw [hsplit, List.length_append, List.length_cons]
      omega
    have h := hrep pre.length hlen (SpanEv.finish X)
      (by rw [hsplit]; exact getElem?_split pre _ post)
    replace h : ∀ T' ∈ remOf slices (evs.take (pre.length + 1)),
        SpanEv.begin T' ∈ evs.take pre.length →
        reserveB schematic slices (remOf slices (evs.take (pre.length + 1))) lo hi
          (builtOf (evs.take (pre.length + 1))) T' := h
    rw [show evs.take pre.length = pre by rw [hsplit]; exact take_split pre _,
      show evs.take (pre.length + 1) = pre ++ [SpanEv.finish X] by
        rw [hsplit]; exact take_split_succ pre _ post] at h
    have hres := h T (mem_remOf.mpr ⟨hTs, hTnf⟩) hbT
    have hrs : ∀ U ∈ remOf slices (pre ++ [SpanEv.finish X]), U ∈ slices :=
      fun U hU => (mem_remOf.mp hU).1
    exact reserveB_sound hbox h₀.1 hrs hres

end Builder
