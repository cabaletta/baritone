import Strategy

/-!
# The theorems: every conforming strategy succeeds

Any strategy drawn from the `Conforming` menu, black box or adversary, completes any
seeded schematic with a plan valid by `Rules` — concluding in a `WalkRun`, every
maneuver on foot. The tower, in file order:

* the order-free invariants of the plus constraint (`Inv.step`, `Inv.openSky`,
  `air_of_unbuilt_gate`) and the shape search (`shape_exists`, `ShapeFits.execute`);
* the returnManeuver-level scheduler (`SchedInv`): the maxY invariant with suspension —
  service, unconditional progress, completion (`buildable_conforming`, `buildable`) —
  and the wait-graph acyclicity (`no_wait_cycle`);
* the return maneuver made real: the static band flood transferred to live states
  (`FloodReach.escape`), peel accessibility (`peel_access`, `peel_leave`), and the
  walk-justified maneuvers (`Escape.walk_out`/`walk_in`, `return_maneuver`, `mount`,
  `peel_service`);
* the ledger generations and their service/sufficiency theorems, ending in the body
  discipline (`PeelSoundB.service`, `peel_progress`), plus the continuation, the
  direct-support reservation, and the gap-seeded wake services;
* the conforming class (`WalkSched`): the class step (`WalkSched.service`),
  unconditional progress (`min_level_unsuspended`, `bottom_thaw`,
  `WalkSched.progress`), and completion (`WalkSched.complete`, `ground_shape`,
  `WalkSched.init`, `walk_buildable_conforming`);
* the slicer (`component`, `theSlices`, `extOf`): the strategy's inputs computed and
  proven from the schematic — structure, connectivity, disjointness, coverage, and the
  drained-band rank existence (`band_drains`) — closing in the final theorem from the
  bare schematic and its physical premise alone, `buildable_on_foot`.

`AxiomCheck.lean` audits every declaration named above (and the rest of its list) down
to `[propext, Classical.choice, Quot.sound]`.
-/

namespace Builder

/-- Every cardinal direction has a cardinal inverse. -/
theorem dirs_neg {d : ℤ × ℤ} (hd : d ∈ dirs) :
    ∃ d' ∈ dirs, ∀ r : Pos, (r.side d).side d' = r := by
  have hmem : d = (1, 0) ∨ d = (-1, 0) ∨ d = (0, 1) ∨ d = (0, -1) := by
    simpa [dirs] using hd
  rcases hmem with rfl | rfl | rfl | rfl
  · exact ⟨(-1, 0), by simp [dirs], fun r => by ext <;> simp [Pos.side]⟩
  · exact ⟨(1, 0), by simp [dirs], fun r => by ext <;> simp [Pos.side]⟩
  · exact ⟨(0, -1), by simp [dirs], fun r => by ext <;> simp [Pos.side]⟩
  · exact ⟨(0, 1), by simp [dirs], fun r => by ext <;> simp [Pos.side]⟩

theorem inPlus_y {b c : Pos} (h : inPlus b c) : c.y = b.y := by
  rcases h with rfl | ⟨d, _, rfl⟩ <;> simp

theorem skyBox_y {b q : Pos} (h : skyBox b q) : q.y = b.y + 1 ∨ q.y = b.y + 2 := by
  obtain ⟨c, hc, rfl | rfl⟩ := h <;> have hy := inPlus_y hc <;> simp <;> omega

theorem gateBox_y {b q : Pos} (h : gateBox b q) : q.y = b.y - 1 ∨ q.y = b.y - 2 := by
  obtain ⟨c, hc, rfl | rfl⟩ := h <;> have hy := inPlus_y hc <;> simp <;> omega

/-- Dependencies point strictly downward: the minimum-level unplaced slice never waits on an
unplaced slice, which is the forward-progress argument in one line. -/
theorem gateBox_strictly_below {b q : Pos} (h : gateBox b q) : q.y < b.y := by
  have := gateBox_y h; omega

theorem skyBox_up (b : Pos) : skyBox b b.up := ⟨b, Or.inl rfl, Or.inl rfl⟩

theorem skyBox_upUp (b : Pos) : skyBox b b.up.up := ⟨b, Or.inl rfl, Or.inr rfl⟩

theorem skyBox_side_up {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) : skyBox b (b.side d).up :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩

theorem skyBox_side_upUp {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) : skyBox b (b.side d).up.up :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inr rfl⟩

theorem gateBox_down (b : Pos) : gateBox b b.down := ⟨b, Or.inl rfl, Or.inl rfl⟩

theorem gateBox_downDown (b : Pos) : gateBox b b.down.down := ⟨b, Or.inl rfl, Or.inr rfl⟩

theorem gateBox_side_down {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) :
    gateBox b (b.side d).down :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩

theorem gateBox_side_downDown {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) :
    gateBox b (b.side d).down.down :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inr rfl⟩

/-- **The transposition.** The sky box and the gate box are the same relation read in the
two directions: `p` sits in the sky box of `q` exactly when `q` sits in the gate box of
`p`. This is the whole reason the plus constraint keeps the sky open in any build order. -/
theorem gateBox_of_skyBox {b p : Pos} (h : skyBox b p) : gateBox p b := by
  obtain ⟨c, hc, rfl | rfl⟩ := h
  · rcases hc with hcb | ⟨d, hd, rfl⟩
    · rw [hcb]
      exact ⟨b.up, Or.inl rfl, Or.inl (by simp)⟩
    · obtain ⟨d', hd', hcanc⟩ := dirs_neg hd
      refine ⟨((b.side d).up).side d', Or.inr ⟨d', hd', rfl⟩, Or.inl ?_⟩
      have h1 : ((b.side d).up).side d' = b.up := hcanc b.up
      rw [h1, Pos.up_down]
  · rcases hc with hcb | ⟨d, hd, rfl⟩
    · rw [hcb]
      exact ⟨b.up.up, Or.inl rfl, Or.inr (by simp)⟩
    · obtain ⟨d', hd', hcanc⟩ := dirs_neg hd
      refine ⟨((b.side d).up.up).side d', Or.inr ⟨d', hd', rfl⟩, Or.inr ?_⟩
      have h1 : ((b.side d).up.up).side d' = b.up.up := hcanc b.up.up
      rw [h1]
      simp

theorem State.solid_mono {σ σ' : State} (hb : σ.built ⊆ σ'.built) (hs : σ.scaf ⊆ σ'.scaf)
    {p : Pos} (h : σ.solid p) : σ'.solid p := by
  rcases h with h | h | h
  · exact Or.inl h
  · exact Or.inr (Or.inl (hb h))
  · exact Or.inr (Or.inr (hs h))

theorem Run.append {schematic : Finset Pos} {I : State → Prop} {σ σ' σ'' : State}
    {l₁ l₂ : List Event} (h₁ : Run schematic I σ l₁ σ') :
    Run schematic I σ' l₂ σ'' → Run schematic I σ (l₁ ++ l₂) σ'' := by
  induction h₁ with
  | nil _ => exact fun h₂ => h₂
  | cons h hs _ ih => exact fun h₂ => .cons h hs (ih h₂)

theorem Run.last_inv {schematic : Finset Pos} {I : State → Prop} {σ σ' : State}
    {l : List Event} (h : Run schematic I σ l σ') : I σ' := by
  induction h with
  | nil h => exact h
  | cons _ _ _ ih => exact ih

theorem Run.weaken {schematic : Finset Pos} {I J : State → Prop} {σ σ' : State}
    {l : List Event} (h : ∀ τ, I τ → J τ) :
    Run schematic I σ l σ' → Run schematic J σ l σ' := by
  intro hr
  induction hr with
  | nil h' => exact .nil (h _ h')
  | cons h' hs _ ih => exact .cons (h _ h') hs ih

/-- **Any gate-respecting step preserves the invariant** — no ordering assumption. The new
cell is sound by its own step precondition; old cells only see `built` grow. -/
theorem Inv.step {schematic : Finset Pos} {σ σ' : State} {e : Event}
    (hI : Inv schematic σ) (hs : Step schematic σ e σ') : Inv schematic σ' := by
  cases hs with
  | returnManeuver hdesc hcell hhead hstand =>
    exact ⟨fun s hs q hq hgq => hI.gateSound s hs q hq hgq, fun p hp => hI.scafFree p hp⟩
  | climb hadj hy hstand hcell hhead hdesc hasc =>
    exact ⟨fun s hs q hq hgq => hI.gateSound s hs q hq hgq, fun p hp => hI.scafFree p hp⟩
  | scaffold hcell hschem hstand hhead1 hhead2 hgate =>
    constructor
    · intro s hs q hq hgq
      rcases hs with h | h
      · exact hI.gateSound s (Or.inl h) q hq hgq
      · rcases Finset.mem_insert.mp h with rfl | h
        · exact hgate q hq hgq
        · exact hI.gateSound s (Or.inr h) q hq hgq
    · intro p hp
      rcases Finset.mem_insert.mp hp with rfl | hp
      · exact hschem
      · exact hI.scafFree p hp
  | unscaffold hc =>
    constructor
    · intro s hs q hq hgq
      rcases hs with h | h
      · exact hI.gateSound s (Or.inl h) q hq hgq
      · exact hI.gateSound s (Or.inr (Finset.mem_of_mem_erase h)) q hq hgq
    · intro p hp
      exact hI.scafFree p (Finset.mem_of_mem_erase hp)
  | placeSlice hS hb hlevel hair hstance hstand hhead hgate =>
    constructor
    · intro s hs q hq hgq
      rcases hs with h | h
      · rcases Finset.mem_union.mp h with h | h
        · exact Finset.mem_union_left _ (hI.gateSound s (Or.inl h) q hq hgq)
        · exact Finset.mem_union_left _ (hgate s h q hq hgq)
      · exact Finset.mem_union_left _ (hI.gateSound s (Or.inr h) q hq hgq)
    · exact fun p hp => hI.scafFree p hp
  | placeBlock hb hair hstance hstand hhead hgate =>
    constructor
    · intro s hs q hq hgq
      rcases hs with h | h
      · rcases Finset.mem_insert.mp h with rfl | h
        · exact Finset.mem_insert_of_mem (hgate q hq hgq)
        · exact Finset.mem_insert_of_mem (hI.gateSound s (Or.inl h) q hq hgq)
      · exact Finset.mem_insert_of_mem (hI.gateSound s (Or.inr h) q hq hgq)
    · exact fun p hp => hI.scafFree p hp

/-- **The open-sky invariant is a consequence of the plus constraint, in any order.** A
solid cell in the sky box of an unplaced block would — by the transposition — have had
that block in its own gate box when it was placed, hence built. One line, no levels. -/
theorem Inv.openSky {schematic : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ) :
    OpenSky schematic σ := by
  intro q hq hqb p hp
  rintro (h | h | h)
  · have h1 := skyBox_y hp
    have h2 := habove q hq
    omega
  · exact hqb (hI.gateSound p (Or.inl h) q hq (gateBox_of_skyBox hp))
  · exact hqb (hI.gateSound p (Or.inr h) q hq (gateBox_of_skyBox hp))

/-- **Freshness.** Any cell whose gate box still holds an unbuilt schematic block is air:
an occupier would have been gated on that block. This is why the contact cells of a
freshly unlocked slice — all of which have the just-completed gate in their own gate
boxes — are guaranteed free at the moment of unlock. -/
theorem air_of_unbuilt_gate {schematic : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ) {q c : Pos}
    (hq : q ∈ schematic) (hqb : q ∉ σ.built) (hgb : gateBox c q) : ¬ σ.solid c := by
  rintro (h0 | h0 | h0)
  · have h1 := gateBox_strictly_below hgb
    have h2 := habove q hq
    omega
  · exact hqb (hI.gateSound c (Or.inl h0) q hq hgb)
  · exact hqb (hI.gateSound c (Or.inr h0) q hq hgb)

/-- **Exhaustiveness of the shape search, from the plus gate alone.** If any block of the
slice has anything solid in its gate box, some block of the slice admits a shape with
genuinely free pillar cells. The case promotions are the point: a pillar cell that turns
out solid is itself a support for a closer shape, and a pillar cell that turns out to be
schematic is either in the slice's own gate box — hence already built, contradiction — or,
by same-level closure, a block of this very slice with a better contact of its own. This
is why the Java scan (`touchesSlice` first, then `diagonalPillar` with `pillarViable`)
cannot run out of candidates. -/
theorem shape_exists (schematic : Finset Pos) (σ : State) (S : Finset Pos)
    (hgate : ∀ b ∈ S, ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
    (hclosed : ∀ a ∈ S, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ S)
    (hseed : ∃ b ∈ S, ∃ q, gateBox b q ∧ σ.solid q) :
    ∃ b ∈ S, ∃ sh, ShapeFits schematic σ b sh := by
  have own : ∀ b ∈ S, σ.solid b.down.down → ∃ sh, ShapeFits schematic σ b sh := by
    intro b hb hsupp
    by_cases h1 : σ.solid b.down
    · exact ⟨.direct, trivial, h1, by intro c hc; simp [Shape.cells] at hc⟩
    · refine ⟨.gap, trivial, hsupp, ?_⟩
      intro c hc
      simp [Shape.cells] at hc
      subst hc
      exact ⟨h1, fun hmem => h1 (Or.inr (Or.inl (hgate b hb _ hmem (gateBox_down b))))⟩
  obtain ⟨b, hb, q, ⟨c, hc, hq⟩, hqs⟩ := hseed
  rcases hc with hcb | ⟨d, hd, rfl⟩
  · -- own column
    rw [hcb] at hq
    rcases hq with rfl | rfl
    · exact ⟨b, hb, .direct, trivial, hqs, by intro c hc; simp [Shape.cells] at hc⟩
    · exact ⟨b, hb, own b hb hqs⟩
  · -- side column
    by_cases hcs : σ.solid (b.side d)
    · exact ⟨b, hb, .lateral d, hd, hcs, by intro c hc; simp [Shape.cells] at hc⟩
    by_cases hcm : b.side d ∈ schematic
    · -- the side cell is schematic: by closure it is a block of this slice, with the
      -- support in its own column — promote to that block's own shape
      have hcS : b.side d ∈ S := hclosed b hb _ hcm rfl ⟨d, hd, rfl⟩
      rcases hq with rfl | rfl
      · exact ⟨b.side d, hcS, .direct, trivial, hqs, by intro c hc; simp [Shape.cells] at hc⟩
      · exact ⟨b.side d, hcS, own _ hcS hqs⟩
    · rcases hq with rfl | rfl
      · refine ⟨b, hb, .diag1 d, hd, hqs, ?_⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hcs, hcm⟩
      · by_cases hc2 : σ.solid ((b.side d).down)
        · refine ⟨b, hb, .diag1 d, hd, hc2, ?_⟩
          intro c hc
          simp [Shape.cells] at hc
          subst hc
          exact ⟨hcs, hcm⟩
        · refine ⟨b, hb, .diag2 d, hd, hqs, ?_⟩
          intro c hc
          simp [Shape.cells] at hc
          rcases hc with rfl | rfl
          · exact ⟨hc2, fun hmem =>
              hc2 (Or.inr (Or.inl (hgate b hb _ hmem (gateBox_side_down b hd))))⟩
          · exact ⟨hcs, hcm⟩

/-- **The fresh-unlock shape, support pinned to the seed.** When nothing solid has the
seed in its gate box (true the instant the seed's slice completes, by
`air_of_unbuilt_gate` applied just before), the shape search never promotes away from the
seed: it returns a shape resting exactly on it. This is the forced connection: entry =
the top of the just-completed slice = the player's feet. -/
theorem shape_fresh {schematic : Finset Pos} {σ : State} {S : Finset Pos} {s b₀ : Pos}
    (hgate : ∀ b ∈ S, ∀ q ∈ schematic, gateBox b q → σ.solid q)
    (hclosed : ∀ a ∈ S, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ S)
    (hshield : ∀ c, gateBox c s → ¬ σ.solid c)
    (hb₀ : b₀ ∈ S) (hs : σ.solid s) (hseed : gateBox b₀ s) :
    ∃ b ∈ S, ∃ sh, ShapeFits schematic σ b sh ∧ sh.support b = s := by
  obtain ⟨c, hc, hq⟩ := hseed
  rcases hc with hcb | ⟨d, hd, rfl⟩
  · -- own column
    rw [hcb] at hq
    rcases hq with rfl | rfl
    · exact ⟨b₀, hb₀, .direct, ⟨trivial, hs, by intro c hc; simp [Shape.cells] at hc⟩, rfl⟩
    · have hns : ¬ σ.solid b₀.down := hshield _ (gateBox_down b₀.down)
      have hnm : b₀.down ∉ schematic := fun hmem => hns (hgate b₀ hb₀ _ hmem (gateBox_down b₀))
      refine ⟨b₀, hb₀, .gap, ⟨trivial, hs, ?_⟩, rfl⟩
      intro c hc
      simp [Shape.cells] at hc
      subst hc
      exact ⟨hns, hnm⟩
  · -- side column
    rcases hq with rfl | rfl
    · have hnsc : ¬ σ.solid (b₀.side d) := hshield _ (gateBox_down (b₀.side d))
      by_cases hcm : b₀.side d ∈ schematic
      · have hcS : b₀.side d ∈ S := hclosed b₀ hb₀ _ hcm rfl ⟨d, hd, rfl⟩
        exact ⟨b₀.side d, hcS, .direct,
          ⟨trivial, hs, by intro c hc; simp [Shape.cells] at hc⟩, rfl⟩
      · refine ⟨b₀, hb₀, .diag1 d, ⟨hd, hs, ?_⟩, rfl⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hnsc, hcm⟩
    · have hns1 : ¬ σ.solid ((b₀.side d).down) := hshield _ (gateBox_down ((b₀.side d).down))
      have hnm1 : (b₀.side d).down ∉ schematic := fun hmem =>
        hns1 (hgate b₀ hb₀ _ hmem (gateBox_side_down b₀ hd))
      have hns2 : ¬ σ.solid (b₀.side d) := hshield _ (gateBox_downDown (b₀.side d))
      by_cases hcm : b₀.side d ∈ schematic
      · have hcS : b₀.side d ∈ S := hclosed b₀ hb₀ _ hcm rfl ⟨d, hd, rfl⟩
        refine ⟨b₀.side d, hcS, .gap, ⟨trivial, hs, ?_⟩, rfl⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hns1, hnm1⟩
      · refine ⟨b₀, hb₀, .diag2 d, ⟨hd, hs, ?_⟩, rfl⟩
        intro c hc
        simp [Shape.cells] at hc
        rcases hc with rfl | rfl
        · exact ⟨hns1, hnm1⟩
        · exact ⟨hns2, hcm⟩

/-- The low row of a cell's gate box lies in the gate box of the cell beneath it. -/
theorem gateBox_down_of_low {c q : Pos} (h : gateBox c q) (hy : q.y = c.y - 2) :
    gateBox c.down q := by
  obtain ⟨c', hc', hq⟩ := h
  have hcy := inPlus_y hc'
  rcases hq with rfl | rfl
  · exfalso
    simp only [Pos.down_y] at hy
    omega
  · rcases hc' with hcb | ⟨d, hd, rfl⟩
    · rw [hcb]
      exact ⟨c.down, Or.inl rfl, Or.inl rfl⟩
    · exact ⟨(c.down).side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩

/-- **The dirt bound.** An unbuilt blocker in a fitting shape's pillar-cell gate box never
lies below the shape's support: everything one level under the support's plus is in the
support's own gate box, hence built by `GateSound`. This is why a waking slice's entry is
always at or below the feet that just cleared its last blocker — no step up is needed. -/
theorem dirt_bound {schematic : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ) {b : Pos} {sh : Shape}
    (hfit : ShapeFits schematic σ b sh) {c q : Pos} (hc : c ∈ sh.cells b)
    (hq : q ∈ schematic) (hgq : gateBox c q) (hqnb : q ∉ σ.built) :
    (sh.support b).y ≤ q.y := by
  have hqy := gateBox_y hgq
  have hcontra : ¬ gateBox (sh.support b) q := by
    intro h2
    rcases hfit.hsupp with h0 | h0 | h0
    · have h3 := habove q hq
      have h4 := gateBox_strictly_below h2
      omega
    · exact hqnb (hI.gateSound _ (Or.inl h0) q hq h2)
    · exact hqnb (hI.gateSound _ (Or.inr h0) q hq h2)
  cases sh with
  | direct => simp [Shape.cells] at hc
  | lateral d => simp [Shape.cells] at hc
  | gap =>
    simp [Shape.cells] at hc
    subst hc
    by_cases hlow : q.y = (b.down).y - 2
    · exact absurd (gateBox_down_of_low hgq hlow) hcontra
    · change (b.down.down).y ≤ q.y
      simp only [Pos.down_y] at hqy hlow ⊢
      omega
  | diag1 d =>
    simp [Shape.cells] at hc
    subst hc
    by_cases hlow : q.y = (b.side d).y - 2
    · exact absurd (gateBox_down_of_low hgq hlow) hcontra
    · change ((b.side d).down).y ≤ q.y
      simp only [Pos.down_y, Pos.side_y] at hqy hlow ⊢
      omega
  | diag2 d =>
    simp [Shape.cells] at hc
    rcases hc with rfl | rfl
    · by_cases hlow : q.y = ((b.side d).down).y - 2
      · exact absurd (gateBox_down_of_low hgq hlow) hcontra
      · change ((b.side d).down.down).y ≤ q.y
        simp only [Pos.down_y, Pos.side_y] at hqy hlow ⊢
        omega
    · change ((b.side d).down.down).y ≤ q.y
      simp only [Pos.down_y, Pos.side_y] at hqy ⊢
      omega

/-- **Reachability is monotone.** Growing the world can only *promote* a reachable
slice's shape, never strand it below the same height bound: the only cells a shape needs
free are non-schematic, so only a fresh scaffold (below `h`) can occupy one — and the
promoted shape (gap→direct, diag1→lateral, diag2→diag1 or lateral) rests on that very
scaffold, with fewer cells, all still clean. Whoever raises your entry is standing at
the raised entry. -/
theorem Reach.mono {schematic : Finset Pos} {σ σ' : State} {T : Finset Pos} {h : ℤ}
    (hbuilt : σ.built ⊆ σ'.built) (hscaf : σ.scaf ⊆ σ'.scaf)
    (hbs : σ'.built ⊆ schematic)
    (hnewscaf : ∀ p ∈ σ'.scaf, p ∉ σ.scaf → p.y < h)
    (hd : Reach schematic σ T h) : Reach schematic σ' T h := by
  obtain ⟨b, hb, sh, hfit, hclean, hy⟩ := hd
  have hblocked : ∀ c, freeCell schematic σ c → σ'.solid c → c.y < h := by
    intro c hfree hsol
    rcases hsol with h0 | h0 | h0
    · exact absurd (Or.inl h0) hfree.1
    · exact absurd (hbs h0) hfree.2
    · by_cases hc : c ∈ σ.scaf
      · exact absurd (Or.inr (Or.inr hc)) hfree.1
      · exact hnewscaf c h0 hc
  cases sh with
  | direct =>
    exact ⟨b, hb, .direct, ⟨trivial, State.solid_mono hbuilt hscaf hfit.hsupp,
      by intro c hc; simp [Shape.cells] at hc⟩,
      by intro c hc; simp [Shape.cells] at hc, hy⟩
  | lateral d =>
    exact ⟨b, hb, .lateral d, ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp,
      by intro c hc; simp [Shape.cells] at hc⟩,
      by intro c hc; simp [Shape.cells] at hc, hy⟩
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid b.down
    · refine ⟨b, hb, .direct, ⟨trivial, hsol, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · change (b.down).y < h
        exact hblocked _ hcell hsol
    · refine ⟨b, hb, .gap, ⟨trivial, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩, ?_, hy⟩
      · intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid (b.side d)
    · refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hsol, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · change (b.side d).y < h
        exact hblocked _ hcell hsol
    · refine ⟨b, hb, .diag1 d, ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩,
        ?_, hy⟩
      · intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hs2 : σ'.solid (b.side d)
    · refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hs2, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · change (b.side d).y < h
        exact hblocked _ hcell2 hs2
    · by_cases hs1 : σ'.solid ((b.side d).down)
      · refine ⟨b, hb, .diag1 d, ⟨hfit.hdir, hs1, ?_⟩, ?_, ?_⟩
        · intro c hc
          simp [Shape.cells] at hc
          subst hc
          exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          simp [Shape.cells] at hc
          subst hc
          exact hbuilt (hclean _ (by simp [Shape.cells]) q hq hgq)
        · change ((b.side d).down).y < h
          exact hblocked _ hcell1 hs1
      · refine ⟨b, hb, .diag2 d, ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩,
          ?_, hy⟩
        · intro c hc
          simp [Shape.cells] at hc
          rcases hc with rfl | rfl
          · exact ⟨hs1, hcell1.2⟩
          · exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          exact hbuilt (hclean c hc q hq hgq)

/-- **Waiting slices evolve safely.** After a placement at level `L` (blocks `ST`, new
scaffolds at or below `L`), a waiting slice either becomes reachable below the landing
feet `L + 1` — promoted onto a scaffold that blocked its pillar (which sits at or below
`L`), or woken by its blocker landing (the dirt bound keeps its support at or below `L`)
— or it is still waiting. This is `dependSliceOnScaffold`'s re-unlock, as a theorem. -/
theorem waiting_evolve {schematic : Finset Pos} {σ σ' : State} {T'' ST : Finset Pos}
    {L : ℤ} (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ)
    (hbuiltEq : σ'.built = σ.built ∪ ST)
    (hST : ∀ p ∈ ST, p.y = L)
    (hSTsub : ∀ p ∈ ST, p ∈ schematic)
    (hscafsub : σ.scaf ⊆ σ'.scaf)
    (hscafNew : ∀ p ∈ σ'.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ L))
    (hW : Waiting schematic σ T'') :
    Reach schematic σ' T'' (L + 1) ∨ Waiting schematic σ' T'' := by
  obtain ⟨b, hb, sh, hfit, c₀, hc₀, q₀, hq₀, hgq₀, hq₀nb⟩ := hW
  have hbuilt : σ.built ⊆ σ'.built := by
    rw [hbuiltEq]
    exact Finset.subset_union_left
  have hblocked : ∀ c, freeCell schematic σ c → σ'.solid c → c.y ≤ L := by
    intro c hfree hsol
    rcases hsol with h0 | h0 | h0
    · exact absurd (Or.inl h0) hfree.1
    · rw [hbuiltEq] at h0
      rcases Finset.mem_union.mp h0 with h0 | h0
      · exact absurd (Or.inr (Or.inl h0)) hfree.1
      · exact absurd (hSTsub c h0) hfree.2
    · rcases hscafNew c h0 with h1 | h1
      · exact absurd (Or.inr (Or.inr h1)) hfree.1
      · exact h1.2
  -- if the surviving shape is clean at σ', the blocker just landed: the dirt bound
  have hwake : (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ'.built) →
      (sh.support b).y < L + 1 := by
    intro hcl
    have h5 := hcl c₀ hc₀ q₀ hq₀ hgq₀
    rw [hbuiltEq] at h5
    rcases Finset.mem_union.mp h5 with h5 | h5
    · exact absurd h5 hq₀nb
    · have h6 := hST q₀ h5
      have h7 := dirt_bound habove hI hfit hc₀ hq₀ hgq₀ hq₀nb
      omega
  cases sh with
  | direct => simp [Shape.cells] at hc₀
  | lateral d => simp [Shape.cells] at hc₀
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid b.down
    · left
      refine ⟨b, hb, .direct, ⟨trivial, hsol, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · change (b.down).y < L + 1
        have := hblocked _ hcell hsol
        omega
    · have hfit' : ShapeFits schematic σ' b .gap := by
        refine ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      by_cases hcl : ∀ c ∈ (Shape.gap).cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ'.built
      · exact Or.inl ⟨b, hb, .gap, hfit', hcl, hwake hcl⟩
      · right
        push Not at hcl
        obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
        exact ⟨b, hb, .gap, hfit', c, hc, q, hq, hgq, hqnb⟩
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid (b.side d)
    · left
      refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hsol, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · change (b.side d).y < L + 1
        have := hblocked _ hcell hsol
        omega
    · have hfit' : ShapeFits schematic σ' b (.diag1 d) := by
        refine ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      by_cases hcl : ∀ c ∈ (Shape.diag1 d).cells b, ∀ q ∈ schematic,
          gateBox c q → q ∈ σ'.built
      · exact Or.inl ⟨b, hb, .diag1 d, hfit', hcl, hwake hcl⟩
      · right
        push Not at hcl
        obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
        exact ⟨b, hb, .diag1 d, hfit', c, hc, q, hq, hgq, hqnb⟩
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hs2 : σ'.solid (b.side d)
    · left
      refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hs2, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · change (b.side d).y < L + 1
        have := hblocked _ hcell2 hs2
        omega
    · by_cases hs1 : σ'.solid ((b.side d).down)
      · have hfit' : ShapeFits schematic σ' b (.diag1 d) := by
          refine ⟨hfit.hdir, hs1, ?_⟩
          intro c hc
          simp [Shape.cells] at hc
          subst hc
          exact ⟨hs2, hcell2.2⟩
        by_cases hcl : ∀ c ∈ (Shape.diag1 d).cells b, ∀ q ∈ schematic,
            gateBox c q → q ∈ σ'.built
        · refine Or.inl ⟨b, hb, .diag1 d, hfit', hcl, ?_⟩
          change ((b.side d).down).y < L + 1
          have := hblocked _ hcell1 hs1
          omega
        · right
          push Not at hcl
          obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
          exact ⟨b, hb, .diag1 d, hfit', c, hc, q, hq, hgq, hqnb⟩
      · have hfit' : ShapeFits schematic σ' b (.diag2 d) := by
          refine ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_⟩
          intro c hc
          simp [Shape.cells] at hc
          rcases hc with rfl | rfl
          · exact ⟨hs1, hcell1.2⟩
          · exact ⟨hs2, hcell2.2⟩
        by_cases hcl : ∀ c ∈ (Shape.diag2 d).cells b, ∀ q ∈ schematic,
            gateBox c q → q ∈ σ'.built
        · exact Or.inl ⟨b, hb, .diag2 d, hfit', hcl, hwake hcl⟩
        · right
          push Not at hcl
          obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
          exact ⟨b, hb, .diag2 d, hfit', c, hc, q, hq, hgq, hqnb⟩

/-! ## Executing a shape -/

/-- Stated on the raw disjunction (definitionally `State.solid` of the inserted-scaffold
state, for any feet) so that applications nest without mentioning a state. -/
theorem not_solid_insert {built scaf : Finset Pos} {c p : Pos} (hne : p ≠ c)
    (h0 : ¬ (p.y < 0 ∨ p ∈ built ∨ p ∈ scaf)) :
    ¬ (p.y < 0 ∨ p ∈ built ∨ p ∈ insert c scaf) := by
  rintro (h | h | h)
  · exact h0 (Or.inl h)
  · exact h0 (Or.inr (Or.inl h))
  · rcases Finset.mem_insert.mp h with rfl | h
    · exact absurd rfl hne
    · exact h0 (Or.inr (Or.inr h))

theorem solid_insert_self (built scaf : Finset Pos) (c : Pos) :
    c.y < 0 ∨ c ∈ built ∨ c ∈ insert c scaf :=
  Or.inr (Or.inr (Finset.mem_insert_self c scaf))

/-- **Every fitting shape is physically executable.** The entry returnManeuver lands on the
support's top (which the `hdesc` hypothesis puts at or below the feet — the altitude side
condition), each pillar cell is jump-placed at the feet, and every cell of headroom the
jumps need is supplied by the open-sky box of the very block being reached. `hgates` is
the slice's eligibility and `hcgate` the `addScaffold` gate of the pillar cells; both are
the plus constraint at the point of use. The pillar's climbing scaffolds are broken
again once the slice lands — the post-state's scaffold set is exactly the pre-state's.
The run maintains `Inv` at every state. -/
theorem ShapeFits.execute {schematic : Finset Pos} {σ : State} {S : Finset Pos} {b : Pos}
    {sh : Shape} {L : ℤ} (hfit : ShapeFits schematic σ b sh)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hS : S ⊆ schematic) (hb : b ∈ S) (hbL : b.y = L)
    (hlevel : ∀ p ∈ S, p.y = L)
    (hair : ∀ p ∈ S, ¬ σ.solid p)
    (hgates : ∀ p ∈ S, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hI : Inv schematic σ)
    (hdesc : (sh.support b).y < σ.feet.y) :
    ∃ (es : List Event) (σ' : State),
      Run schematic (Inv schematic) σ es σ' ∧
      σ'.built = σ.built ∪ S ∧ σ'.feet = b.up ∧
      σ'.scaf = σ.scaf ∧
      ∃ es₀, es = .returnManeuver ((sh.support b).up) :: es₀ ∧ ∀ t, Event.returnManeuver t ∉ es₀ := by
  have hopen : OpenSky schematic σ := hI.openSky habove
  have hsky : ∀ p, skyBox b p → ¬ σ.solid p :=
    hopen b (hS hb) (fun h => hair b hb (Or.inr (Or.inl h)))
  have hlevS : ∀ p ∈ S, p.y = b.y := fun p hp => (hlevel p hp).trans hbL.symm
  cases sh with
  | direct =>
    have hsupp : σ.solid b.down := hfit.hsupp
    have hdesc' : b.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y] at hdesc
      omega
    have s₁ : Step schematic σ (.returnManeuver b) ⟨σ.built, σ.scaf, b⟩ :=
      .returnManeuver hdesc' (hair b hb) (hsky _ (skyBox_up b)) hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b⟩ (.placeSlice S b) ⟨σ.built ∪ S, σ.scaf, b.up⟩ :=
      .placeSlice hS hb hlevS hair (Or.inl rfl) hsupp (hsky _ (skyBox_up b)) hgates
    exact ⟨[.returnManeuver b, .placeSlice S b], ⟨σ.built ∪ S, σ.scaf, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.nil ((hI.step s₁).step s₂))),
      rfl, rfl, rfl,
      [.placeSlice S b], by simp [Shape.support], by simp⟩
  | lateral d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid (b.side d) := hfit.hsupp
    have hdesc' : (b.side d).up.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.side_y] at hdesc
      simp only [Pos.up_y, Pos.side_y]
      omega
    have hstand : σ.solid ((b.side d).up.down) := by rw [Pos.up_down]; exact hsupp
    have s₁ : Step schematic σ (.returnManeuver (b.side d).up) ⟨σ.built, σ.scaf, (b.side d).up⟩ :=
      .returnManeuver hdesc' (hsky _ (skyBox_side_up b hd)) (hsky _ (skyBox_side_upUp b hd)) hstand
    have s₂ : Step schematic ⟨σ.built, σ.scaf, (b.side d).up⟩ (.placeSlice S b)
        ⟨σ.built ∪ S, σ.scaf, b.up⟩ :=
      .placeSlice hS hb hlevS hair (Or.inr ⟨d, hd, rfl⟩) hstand
        (hsky _ (skyBox_side_upUp b hd)) hgates
    exact ⟨[.returnManeuver (b.side d).up, .placeSlice S b], ⟨σ.built ∪ S, σ.scaf, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.nil ((hI.step s₁).step s₂))),
      rfl, rfl, rfl,
      [.placeSlice S b], by simp [Shape.support], by simp⟩
  | gap =>
    have hsupp : σ.solid b.down.down := hfit.hsupp
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨hcair, hcsch⟩ := hcell
    have hdesc' : b.down.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y] at hdesc
      simp only [Pos.down_y]
      omega
    have hbair : ¬ σ.solid b.down.up := by rw [Pos.down_up]; exact hair b hb
    have hbup : ¬ σ.solid b.down.up.up := by rw [Pos.down_up]; exact hsky _ (skyBox_up b)
    have hair2 : ∀ p ∈ S, ¬ (State.mk σ.built (insert b.down σ.scaf) b.down.up).solid p :=
      fun p hp => not_solid_insert (fun e => hcsch (e ▸ hS hp)) (hair p hp)
    have hstand2 : (State.mk σ.built (insert b.down σ.scaf) b.down.up).solid
        (b.down.up.down) := by
      rw [Pos.up_down]
      exact solid_insert_self σ.built σ.scaf b.down
    have hhead2 : ¬ (State.mk σ.built (insert b.down σ.scaf) b.down.up).solid
        (b.down.up.up) := by
      rw [Pos.down_up]
      exact not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y]; omega))
        (hsky _ (skyBox_up b))
    have s₁ : Step schematic σ (.returnManeuver b.down) ⟨σ.built, σ.scaf, b.down⟩ :=
      .returnManeuver hdesc' hcair hbair hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b.down⟩ .scaffold
        ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ :=
      .scaffold hcair hcsch hsupp hbair hbup (hcgate b.down (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ (.placeSlice S b)
        ⟨σ.built ∪ S, insert b.down σ.scaf, b.up⟩ :=
      .placeSlice hS hb hlevS hair2 (Or.inl (by simp)) hstand2 hhead2 hgates
    have hnotin : b.down ∉ σ.scaf := fun h => hcair (Or.inr (Or.inr h))
    have s₄ : Step schematic ⟨σ.built ∪ S, insert b.down σ.scaf, b.up⟩
        (.unscaffold b.down)
        ⟨σ.built ∪ S, (insert b.down σ.scaf).erase b.down, b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _)
    exact ⟨[.returnManeuver b.down, .scaffold, .placeSlice S b, .unscaffold b.down],
      ⟨σ.built ∪ S, (insert b.down σ.scaf).erase b.down, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.nil ((((hI.step s₁).step s₂).step s₃).step s₄))))),
      rfl, rfl, Finset.erase_insert hnotin,
      [.scaffold, .placeSlice S b, .unscaffold b.down], by simp [Shape.support], by simp⟩
  | diag1 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid ((b.side d).down) := hfit.hsupp
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨hcair, hcsch⟩ := hcell
    have hdesc' : (b.side d).y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y, Pos.side_y] at hdesc
      simp only [Pos.side_y]
      omega
    have hup : ¬ σ.solid (b.side d).up := hsky _ (skyBox_side_up b hd)
    have hupup : ¬ σ.solid (b.side d).up.up := hsky _ (skyBox_side_upUp b hd)
    have hair2 : ∀ p ∈ S, ¬ (State.mk σ.built (insert (b.side d) σ.scaf) (b.side d).up).solid p :=
      fun p hp => not_solid_insert (fun e => hcsch (e ▸ hS hp)) (hair p hp)
    have hstand2 : (State.mk σ.built (insert (b.side d) σ.scaf) (b.side d).up).solid
        ((b.side d).up.down) := by
      rw [Pos.up_down]
      exact solid_insert_self σ.built σ.scaf (b.side d)
    have hhead2 : ¬ (State.mk σ.built (insert (b.side d) σ.scaf) (b.side d).up).solid
        ((b.side d).up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega)) hupup
    have s₁ : Step schematic σ (.returnManeuver (b.side d)) ⟨σ.built, σ.scaf, b.side d⟩ :=
      .returnManeuver hdesc' hcair hup hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b.side d⟩ .scaffold
        ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ :=
      .scaffold hcair hcsch hsupp hup hupup (hcgate (b.side d) (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ (.placeSlice S b)
        ⟨σ.built ∪ S, insert (b.side d) σ.scaf, b.up⟩ :=
      .placeSlice hS hb hlevS hair2 (Or.inr ⟨d, hd, rfl⟩) hstand2 hhead2 hgates
    have hnotin : b.side d ∉ σ.scaf := fun h => hcair (Or.inr (Or.inr h))
    have s₄ : Step schematic ⟨σ.built ∪ S, insert (b.side d) σ.scaf, b.up⟩
        (.unscaffold (b.side d))
        ⟨σ.built ∪ S, (insert (b.side d) σ.scaf).erase (b.side d), b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _)
    exact ⟨[.returnManeuver (b.side d), .scaffold, .placeSlice S b, .unscaffold (b.side d)],
      ⟨σ.built ∪ S, (insert (b.side d) σ.scaf).erase (b.side d), b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.nil ((((hI.step s₁).step s₂).step s₃).step s₄))))),
      rfl, rfl, Finset.erase_insert hnotin,
      [.scaffold, .placeSlice S b, .unscaffold (b.side d)], by simp [Shape.support], by simp⟩
  | diag2 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid ((b.side d).down.down) := hfit.hsupp
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨h1air, h1sch⟩ := hcell1
    obtain ⟨h2air, h2sch⟩ := hcell2
    have hdesc' : (b.side d).down.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y, Pos.side_y] at hdesc
      simp only [Pos.down_y, Pos.side_y]
      omega
    have h2air' : ¬ σ.solid (b.side d).down.up := by rw [Pos.down_up]; exact h2air
    have h2sch' : (b.side d).down.up ∉ schematic := by rw [Pos.down_up]; exact h2sch
    have hup : ¬ σ.solid (b.side d).up := hsky _ (skyBox_side_up b hd)
    have hupup : ¬ σ.solid (b.side d).up.up := hsky _ (skyBox_side_upUp b hd)
    have hup' : ¬ σ.solid (b.side d).down.up.up := by rw [Pos.down_up]; exact hup
    have hupup3 : ¬ σ.solid (b.side d).down.up.up.up := by rw [Pos.down_up]; exact hupup
    have hcell3 : ¬ (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) h2air'
    have hstand3 : (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up.down) := by
      rw [Pos.up_down]
      exact solid_insert_self σ.built σ.scaf (b.side d).down
    have hhead3a : ¬ (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) hup'
    have hhead3b : ¬ (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up.up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) hupup3
    have hgate3 : ∀ q ∈ schematic, gateBox ((b.side d).down.up) q → q ∈ σ.built := by
      intro q hq hgq
      rw [Pos.down_up] at hgq
      exact hcgate (b.side d) (by simp [Shape.cells]) q hq hgq
    have hair4 : ∀ p ∈ S, ¬ (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).solid p := by
      intro p hp
      refine not_solid_insert (fun e => h2sch' (e ▸ hS hp)) ?_
      exact not_solid_insert (fun e => h1sch (e ▸ hS hp)) (hair p hp)
    have hstance4 : (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).feet = (b.side d).up := by simp
    have hstand4 : (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).solid ((b.side d).down.up.up.down) := by
      rw [Pos.up_down]
      exact solid_insert_self σ.built (insert (b.side d).down σ.scaf) (b.side d).down.up
    have hhead4 : ¬ (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).solid ((b.side d).down.up.up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega))
        (not_solid_insert
          (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) hupup3)
    have s₁ : Step schematic σ (.returnManeuver (b.side d).down)
        ⟨σ.built, σ.scaf, (b.side d).down⟩ :=
      .returnManeuver hdesc' h1air h2air' hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, (b.side d).down⟩ .scaffold
        ⟨σ.built, insert (b.side d).down σ.scaf, (b.side d).down.up⟩ :=
      .scaffold h1air h1sch hsupp h2air' hup'
        (hcgate (b.side d).down (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert (b.side d).down σ.scaf, (b.side d).down.up⟩
        .scaffold ⟨σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
          (b.side d).down.up.up⟩ :=
      .scaffold hcell3 h2sch' hstand3 hhead3a hhead3b hgate3
    have s₄ : Step schematic
        ⟨σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
          (b.side d).down.up.up⟩ (.placeSlice S b)
        ⟨σ.built ∪ S, insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩ :=
      .placeSlice hS hb hlevS hair4 (Or.inr ⟨d, hd, hstance4⟩) hstand4 hhead4 hgates
    have hnotin1 : (b.side d).down ∉ σ.scaf := fun h => h1air (Or.inr (Or.inr h))
    have hnotinA : (b.side d).down.up ∉ insert (b.side d).down σ.scaf := by
      intro h
      rcases Finset.mem_insert.mp h with h | h
      · exact absurd h (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y]; omega))
      · exact h2air' (Or.inr (Or.inr h))
    have hscafA : (insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up
        = insert (b.side d).down σ.scaf := Finset.erase_insert hnotinA
    have s₅ : Step schematic
        ⟨σ.built ∪ S, insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩
        (.unscaffold (b.side d).down.up)
        ⟨σ.built ∪ S, (insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up, b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _)
    have s₆ : Step schematic
        ⟨σ.built ∪ S, (insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up, b.up⟩
        (.unscaffold ((b.side d).down))
        ⟨σ.built ∪ S, ((insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
            ((b.side d).down), b.up⟩ := by
      refine .unscaffold ?_
      rw [hscafA]
      exact Finset.mem_insert_self _ _
    have hfinal : ((insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
          ((b.side d).down) = σ.scaf := by
      rw [hscafA]
      exact Finset.erase_insert hnotin1
    exact ⟨[.returnManeuver (b.side d).down, .scaffold, .scaffold, .placeSlice S b,
      .unscaffold (b.side d).down.up, .unscaffold ((b.side d).down)],
      ⟨σ.built ∪ S, ((insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
          ((b.side d).down), b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.cons ((((hI.step s₁).step s₂).step s₃).step s₄) s₅
            (.cons (((((hI.step s₁).step s₂).step s₃).step s₄).step s₅) s₆
              (.nil ((((((hI.step s₁).step s₂).step s₃).step s₄).step s₅).step s₆))))))),
      rfl, rfl, hfinal,
      [.scaffold, .scaffold, .placeSlice S b, .unscaffold (b.side d).down.up,
        .unscaffold ((b.side d).down)], by simp [Shape.support], by simp⟩

/-- The scheduler-level invariant. `deliv` is the maxY invariant with suspension: every
unlocked slice is either *reachable* — a clean shape entered at or below the player's
feet, an entry returnManeuver that only ever descends followed by feet-level jump-places — or
*waiting* on a pillar blocker, suspended from any altitude claim until the blocker lands
(the Java's `dependSliceOnScaffold`). -/
structure SchedInv (schematic : Finset Pos) (remaining : List (Finset Pos)) (σ : State) :
    Prop where
  good : ∀ T ∈ remaining, GoodSlice schematic T
  disj : List.Pairwise (fun A B => Disjoint A B) remaining
  cover : ∀ q ∈ schematic, q ∉ σ.built → ∃ T ∈ remaining, q ∈ T
  unbuilt : ∀ T ∈ remaining, ∀ p ∈ T, p ∉ σ.built
  builtSub : σ.built ⊆ schematic
  inv : Inv schematic σ
  deliv : ∀ T ∈ remaining, Gates schematic σ.built T →
    Reach schematic σ T σ.feet.y ∨ Waiting schematic σ T

/-- The invariant holds at the ground start: the initially unlocked slices are the ones
with no schematic gates at all, whose seeds are therefore ground, forcing their level to 0
or 1 — and the central ground column under a block always offers the direct or gap shape
with support top at the ground surface, level with the starting feet. -/
theorem SchedInv.init (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (slices : List (Finset Pos))
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hcover : ∀ p ∈ schematic, ∃ S ∈ slices, p ∈ S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (start : Pos) (hstart : start.y = 0) :
    SchedInv schematic slices ⟨∅, ∅, start⟩ := by
  refine ⟨hgood, hdisj,
    (fun q hq _ => hcover q hq),
    (fun S _ p _ => Finset.notMem_empty p),
    (fun p hp => absurd hp (Finset.notMem_empty p)),
    ⟨fun s hs => by rcases hs with h | h <;> exact absurd h (Finset.notMem_empty s),
      fun p hp => absurd hp (Finset.notMem_empty p)⟩,
    ?_⟩
  intro T hT hg
  left
  have hgT := hgood T hT
  obtain ⟨b₀, hb₀, q, hgq, hor⟩ := hgT.seeded
  have hq0 : q.y < 0 := by
    rcases hor with h | h
    · exact h
    · exact absurd (hg.1 b₀ hb₀ q h hgq) (Finset.notMem_empty q)
  have hL0 : 0 ≤ b₀.y := habove b₀ (hgT.sub b₀ hb₀)
  have hqy := gateBox_y hgq
  -- the seed is ground, so the slice sits at level 0 or 1: use the central ground column,
  -- whose shape is the direct or gap contact with everything overhead provably clean
  by_cases hL : b₀.y = 0
  · refine ⟨b₀, hb₀, .direct, ⟨trivial, ?_, ?_⟩, ?_, ?_⟩
    · exact Or.inl (by change (b₀.down).y < 0; simp only [Pos.down_y]; omega)
    · intro c hc
      simp [Shape.cells] at hc
    · intro c hc
      simp [Shape.cells] at hc
    · change (b₀.down).y < start.y
      simp only [Pos.down_y]
      omega
  · have hL1 : b₀.y = 1 := by omega
    refine ⟨b₀, hb₀, .gap, ⟨trivial, ?_, ?_⟩, ?_, ?_⟩
    · exact Or.inl (by change (b₀.down.down).y < 0; simp only [Pos.down_y]; omega)
    · intro c hc
      simp [Shape.cells] at hc
      subst hc
      constructor
      · rintro (h | h | h)
        · simp only [Pos.down_y] at h
          omega
        · exact absurd h (Finset.notMem_empty _)
        · exact absurd h (Finset.notMem_empty _)
      · intro hmem
        exact absurd (hg.1 b₀ hb₀ _ hmem (gateBox_down b₀)) (Finset.notMem_empty _)
    · intro c hc q' hq' hgq'
      simp [Shape.cells] at hc
      subst hc
      exfalso
      have h1 := gateBox_strictly_below hgq'
      have h2 := habove q' hq'
      simp only [Pos.down_y] at h1
      omega
    · change (b₀.down.down).y < start.y
      simp only [Pos.down_y]
      omega

/-- **Preservation: servicing any slice that satisfies the preemption inequality keeps the
invariant** — quantified over every legal choice, with no build order assumed. The chosen
slice `T` (split out of the remaining list as `pre ++ T :: post`) must be unlocked, have a
fitting shape below the feet with clean pillar gates, and satisfy the preemption
inequality: every other unlocked *reachable* slice stays reachable from the landing
height `b.y + 1` (the Java's preventive maxY guard — waiting slices are suspended and
claim nothing). Afterwards: previously reachable slices are still reachable by
monotonicity, previously waiting slices evolve by `waiting_evolve` (promoted, woken at or
below the landing by the dirt bound, or still waiting), and freshly unlocked slices —
whose last gate is `T` itself — get the seed shape by freshness, clean and level with the
landing, or visibly waiting. -/
theorem SchedInv.service {schematic : Finset Pos} {pre post : List (Finset Pos)}
    {T : Finset Pos} {σ : State}
    (hs : SchedInv schematic (pre ++ T :: post) σ)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hgT : Gates schematic σ.built T)
    {b : Pos} {sh : Shape} (hbT : b ∈ T)
    (hfit : ShapeFits schematic σ b sh)
    (hdesc : (sh.support b).y < σ.feet.y)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hpre : ∀ T' ∈ pre ++ post, Gates schematic σ.built T' →
      Reach schematic σ T' σ.feet.y → Reach schematic σ T' (b.y + 1)) :
    ∃ es σ', Run schematic (Inv schematic) σ es σ' ∧
      SchedInv schematic (pre ++ post) σ' ∧
      σ'.built = σ.built ∪ T ∧ σ'.feet.y = b.y + 1 := by
  have hTmem : T ∈ pre ++ T :: post := by simp
  have hgT' := hs.good T hTmem
  have hlevel : ∀ p ∈ T, p.y = b.y := fun p hp => hgT'.level p hp b hbT
  have hair : ∀ p ∈ T, ¬ σ.solid p := by
    intro p hp hsol
    have hps : p ∈ schematic := hgT'.sub p hp
    rcases hsol with h | h | h
    · have := habove p hps
      have := hlevel p hp
      have := habove b (hgT'.sub b hbT)
      omega
    · exact hs.unbuilt T hTmem p hp h
    · exact hs.inv.scafFree p h hps
  obtain ⟨es, σ', run₁, hbuilt₁, hfeet₁, hscafeq₁, -⟩ :=
    hfit.execute habove (fun _ hp => hgT'.sub _ hp) hbT rfl hlevel hair hgT.1 hcgate
      hs.inv hdesc
  have hscafsub₁ : σ.scaf ⊆ σ'.scaf := fun p hp => hscafeq₁.symm ▸ hp
  have hscaf₁ : ∀ p ∈ σ'.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ b.y) :=
    fun p hp => Or.inl (hscafeq₁ ▸ hp)
  have hfeet₁y : σ'.feet.y = b.y + 1 := by rw [hfeet₁]; simp
  -- membership and disjointness bookkeeping for the split list
  have hpairs := (List.pairwise_append.mp hs.disj)
  have hdisjT : ∀ T' ∈ pre ++ post, Disjoint T' T := by
    intro T' hT'
    rcases List.mem_append.mp hT' with h | h
    · exact hpairs.2.2 T' h T (by simp)
    · exact (Finset.disjoint_right.mpr fun {a} ha hb =>
        Finset.disjoint_left.mp ((List.pairwise_cons.mp hpairs.2.1).1 T' h) hb ha).symm
  have hmem' : ∀ T' ∈ pre ++ post, T' ∈ pre ++ T :: post := by
    intro T' hT'
    rcases List.mem_append.mp hT' with h | h
    · exact List.mem_append.mpr (Or.inl h)
    · exact List.mem_append.mpr (Or.inr (List.mem_cons_of_mem T h))
  refine ⟨es, σ', run₁, ⟨?_, ?_, ?_, ?_, ?_, run₁.last_inv, ?_⟩, hbuilt₁, hfeet₁y⟩
  · exact fun T' hT' => hs.good T' (hmem' T' hT')
  · refine List.pairwise_append.mpr ⟨hpairs.1, (List.pairwise_cons.mp hpairs.2.1).2, ?_⟩
    intro a ha b' hb'
    exact hpairs.2.2 a ha b' (List.mem_cons_of_mem T hb')
  · -- cover
    intro q hq hqb
    rw [hbuilt₁] at hqb
    have h1 : q ∉ σ.built := fun h => hqb (Finset.mem_union_left _ h)
    have h2 : q ∉ T := fun h => hqb (Finset.mem_union_right _ h)
    obtain ⟨T', hT', hqT'⟩ := hs.cover q hq h1
    rcases List.mem_append.mp hT' with h | h
    · exact ⟨T', List.mem_append.mpr (Or.inl h), hqT'⟩
    · rcases List.mem_cons.mp h with rfl | h
      · exact absurd hqT' h2
      · exact ⟨T', List.mem_append.mpr (Or.inr h), hqT'⟩
  · -- still-unbuilt
    intro T' hT' p hp
    rw [hbuilt₁]
    intro hmem
    rcases Finset.mem_union.mp hmem with h | h
    · exact hs.unbuilt T' (hmem' T' hT') p hp h
    · exact Finset.disjoint_left.mp (hdisjT T' hT') hp h
  · -- built inside the schematic
    rw [hbuilt₁]
    exact Finset.union_subset hs.builtSub fun p hp => hgT'.sub p hp
  · -- the reach-or-wait invariant, re-established for every unlocked slice
    intro T'' hT'' hg''
    rw [hfeet₁y]
    by_cases hgOld : Gates schematic σ.built T''
    · rcases hs.deliv T'' (hmem' T'' hT'') hgOld with hR | hWt
      · -- previously reachable: protected by the preemption inequality, moved by monotonicity
        left
        refine (hpre T'' hT'' hgOld hR).mono ?_ ?_ ?_ ?_
        · rw [hbuilt₁]; exact Finset.subset_union_left
        · exact hscafsub₁
        · rw [hbuilt₁]
          exact Finset.union_subset hs.builtSub fun p hp => hgT'.sub p hp
        · intro p hp hpn
          rcases hscaf₁ p hp with h1 | h1
          · exact absurd h1 hpn
          · have := h1.2
            omega
      · -- previously waiting: promoted, woken by the dirt bound, or still waiting
        exact waiting_evolve habove hs.inv hbuilt₁ hlevel (fun p hp => hgT'.sub p hp)
          hscafsub₁ hscaf₁ hWt
    · -- freshly unlocked: its last gate is T itself; the seed shape rests on it
      have hex : ∃ b₂ ∈ T'', ∃ q ∈ schematic, gateBox b₂ q ∧ q ∉ σ.built := by
        exact not_gates_box hgOld
      obtain ⟨b₂, hb₂, q, hq, hgb, hqnb⟩ := hex
      have hqT : q ∈ T := by
        have := hg''.1 b₂ hb₂ q hq hgb
        rw [hbuilt₁] at this
        rcases Finset.mem_union.mp this with h | h
        · exact absurd h hqnb
        · exact h
      have hqy : q.y = b.y := hlevel q hqT
      have hshield : ∀ c, gateBox c q → ¬ σ'.solid c := by
        intro c hgc hsol
        have hcy := gateBox_strictly_below hgc
        rcases hsol with h0 | h0 | h0
        · have := habove q hq
          omega
        · rw [hbuilt₁] at h0
          rcases Finset.mem_union.mp h0 with h0 | h0
          · exact hs.unbuilt T hTmem q hqT (hs.inv.gateSound c (Or.inl h0) q hq hgc)
          · have := hlevel c h0
            omega
        · rcases hscaf₁ c h0 with h1 | h1
          · exact hs.unbuilt T hTmem q hqT (hs.inv.gateSound c (Or.inr h1) q hq hgc)
          · have := h1.2
            omega
      have hgate'' : ∀ b' ∈ T'', ∀ q' ∈ schematic, gateBox b' q' → σ'.solid q' :=
        fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg''.1 b' hb' q' hq' hgq'))
      have hqb' : q ∈ σ'.built := by
        rw [hbuilt₁]
        exact Finset.mem_union_right _ hqT
      have hqsolid : σ'.solid q := Or.inr (Or.inl hqb')
      obtain ⟨b₃, hb₃, sh₃, hfit₃, hsupp₃⟩ :=
        shape_fresh hgate'' (hs.good T'' (hmem' T'' hT'')).closed hshield hb₂ hqsolid hgb
      by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q' ∈ schematic, gateBox c q' → q' ∈ σ'.built
      · left
        refine ⟨b₃, hb₃, sh₃, hfit₃, hcl, ?_⟩
        rw [hsupp₃]
        omega
      · right
        push Not at hcl
        obtain ⟨c, hc, q', hq', hgq', hq'nb⟩ := hcl
        exact ⟨b₃, hb₃, sh₃, hfit₃, c, hc, q', hq', hgq', hq'nb⟩

theorem lvl_eq {S : Finset Pos} {b : Pos} (hb : b ∈ S) (hlev : ∀ p ∈ S, p.y = b.y) :
    lvl S = b.y := by
  have hne : S.Nonempty := ⟨b, hb⟩
  have himg : S.image Pos.y = {b.y} := by
    ext t
    simp only [Finset.mem_image, Finset.mem_singleton]
    constructor
    · rintro ⟨p, hp, rfl⟩
      exact hlev p hp
    · rintro rfl
      exact ⟨b, hb, rfl⟩
  rw [lvl, dif_pos hne]
  simp [himg]

/-- A maximal-`lvl` element satisfying `P`, given any element satisfying `P`. -/
theorem exists_max_lvl {P : Finset Pos → Prop} :
    ∀ (l : List (Finset Pos)), (∃ x ∈ l, P x) →
      ∃ m ∈ l, P m ∧ ∀ a ∈ l, P a → lvl a ≤ lvl m := by
  intro l
  induction l with
  | nil =>
    rintro ⟨x, hx, _⟩
    cases hx
  | cons x xs ih =>
    rintro ⟨y, hy, hPy⟩
    by_cases hex : ∃ a ∈ xs, P a
    · obtain ⟨m, hm, hPm, hmax⟩ := ih hex
      by_cases hPx : P x
      · by_cases hle : lvl x ≤ lvl m
        · refine ⟨m, List.mem_cons_of_mem x hm, hPm, ?_⟩
          intro a ha hPa
          rcases List.mem_cons.mp ha with rfl | ha
          · exact hle
          · exact hmax a ha hPa
        · refine ⟨x, List.mem_cons.mpr (Or.inl rfl), hPx, ?_⟩
          intro a ha hPa
          rcases List.mem_cons.mp ha with rfl | ha
          · exact le_refl _
          · exact (hmax a ha hPa).trans (le_of_not_ge hle)
      · refine ⟨m, List.mem_cons_of_mem x hm, hPm, ?_⟩
        intro a ha hPa
        rcases List.mem_cons.mp ha with rfl | ha
        · exact absurd hPa hPx
        · exact hmax a ha hPa
    · rcases List.mem_cons.mp hy with rfl | hy'
      · refine ⟨y, List.mem_cons.mpr (Or.inl rfl), hPy, ?_⟩
        intro a ha hPa
        rcases List.mem_cons.mp ha with rfl | ha
        · exact le_refl _
        · exact absurd ⟨a, ha, hPa⟩ hex
      · exact absurd ⟨y, hy', hPy⟩ hex

/-- A minimal-`lvl` element of a nonempty list. -/
theorem exists_min_lvl :
    ∀ (l : List (Finset Pos)), l ≠ [] → ∃ m ∈ l, ∀ a ∈ l, lvl m ≤ lvl a := by
  intro l
  induction l with
  | nil => intro h; exact absurd rfl h
  | cons x xs ih =>
    intro _
    by_cases hxs : xs = []
    · subst hxs
      refine ⟨x, List.mem_cons.mpr (Or.inl rfl), ?_⟩
      intro a ha
      rcases List.mem_cons.mp ha with rfl | ha
      · exact le_refl _
      · cases ha
    · obtain ⟨m, hm, hmin⟩ := ih hxs
      by_cases hle : lvl m ≤ lvl x
      · refine ⟨m, List.mem_cons_of_mem x hm, ?_⟩
        intro a ha
        rcases List.mem_cons.mp ha with rfl | ha
        · exact hle
        · exact hmin a ha
      · refine ⟨x, List.mem_cons.mpr (Or.inl rfl), ?_⟩
        intro a ha
        rcases List.mem_cons.mp ha with rfl | ha
        · exact le_refl _
        · exact (le_of_not_ge hle).trans (hmin a ha)

/-- With no work remaining, everything is built. -/
theorem SchedInv.done {schematic : Finset Pos} {σ : State}
    (hs : SchedInv schematic [] σ) : σ.built = schematic := by
  refine Finset.Subset.antisymm hs.builtSub fun q hq => ?_
  by_contra hqb
  obtain ⟨T, hT, _⟩ := hs.cover q hq hqb
  cases hT

/-- **Progress, unconditional.** At any invariant state with work left, some conforming
move exists in full: an unlocked slice with a *clean* fitting shape below the feet,
satisfying the preemption inequality against every other reachable slice. The witness is
the maximal-level slice among the unlocked reachable ones — never an empty set, because a
minimal-level remaining slice is unlocked and cannot be waiting (its blockers would be
unbuilt strictly below the minimum) — and the preemption inequality holds outright
because a shape's support never rises above its own slice's level. -/
theorem SchedInv.progress {schematic : Finset Pos} {remaining : List (Finset Pos)}
    {σ : State} (hs : SchedInv schematic remaining σ) (hne : remaining ≠ []) :
    ∃ pre post T b sh, remaining = pre ++ T :: post ∧ Gates schematic σ.built T ∧ b ∈ T ∧
      ShapeFits schematic σ b sh ∧
      (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
      (sh.support b).y < σ.feet.y ∧
      (∀ T' ∈ pre ++ post, Gates schematic σ.built T' →
        Reach schematic σ T' σ.feet.y → Reach schematic σ T' (b.y + 1)) := by
  have hexR : ∃ m ∈ remaining, Gates schematic σ.built m ∧
      Reach schematic σ m σ.feet.y := by
    obtain ⟨m, hm, hmin⟩ := exists_min_lvl remaining hne
    have hgm' := hs.good m hm
    have hgm : Gates schematic σ.built m := by
      apply Gates.of_box
      intro b hb q hq hgq
      by_contra hqb
      obtain ⟨T', hT', hqT'⟩ := hs.cover q hq hqb
      have hgT' := hs.good T' hT'
      obtain ⟨c₀, hc₀⟩ := hgT'.nonempty
      have h1 : lvl T' = c₀.y := lvl_eq hc₀ fun p hp => hgT'.level p hp c₀ hc₀
      have h2 : q.y = c₀.y := hgT'.level q hqT' c₀ hc₀
      have h3 : lvl m = b.y := lvl_eq hb fun p hp => hgm'.level p hp b hb
      have h4 := hmin T' hT'
      have h5 := gateBox_strictly_below hgq
      omega
    rcases hs.deliv m hm hgm with hR | hW
    · exact ⟨m, hm, hgm, hR⟩
    · exfalso
      obtain ⟨b'', hb'', sh'', hfit'', c, hc, q, hq, hgq, hqnb⟩ := hW
      obtain ⟨T', hT', hqT'⟩ := hs.cover q hq hqnb
      have hgT' := hs.good T' hT'
      obtain ⟨c₀, hc₀⟩ := hgT'.nonempty
      have h1 : lvl T' = c₀.y := lvl_eq hc₀ fun p hp => hgT'.level p hp c₀ hc₀
      have h2 : q.y = c₀.y := hgT'.level q hqT' c₀ hc₀
      have h3 : lvl m = b''.y := lvl_eq hb'' fun p hp => hgm'.level p hp b'' hb''
      have h4 := hmin T' hT'
      have h5 := gateBox_strictly_below hgq
      have h6 := Shape.cells_y_le hc
      omega
  obtain ⟨m, hm, ⟨hgm, hRm⟩, hmax⟩ := exists_max_lvl remaining hexR
  obtain ⟨b, hb, sh, hfit, hclean, hy⟩ := hRm
  obtain ⟨pre, post, hsplit⟩ := List.append_of_mem hm
  have hgood_m := hs.good m hm
  have hlm : lvl m = b.y := lvl_eq hb fun p hp => hgood_m.level p hp b hb
  refine ⟨pre, post, m, b, sh, hsplit, hgm, hb, hfit, hclean, hy, ?_⟩
  intro T' hT' hgT'' hR'
  have hT'mem : T' ∈ remaining := by
    rw [hsplit]
    rcases List.mem_append.mp hT' with h | h
    · exact List.mem_append.mpr (Or.inl h)
    · exact List.mem_append.mpr (Or.inr (List.mem_cons_of_mem m h))
  have h3 := hmax T' hT'mem ⟨hgT'', hR'⟩
  obtain ⟨b', hb', sh', hfit', hclean', hy'⟩ := hR'
  refine ⟨b', hb', sh', hfit', hclean', ?_⟩
  have h1 := Shape.support_y_le (sh := sh') b'
  have hgood' := hs.good T' hT'mem
  have h2 : lvl T' = b'.y := lvl_eq hb' fun p hp => hgood'.level p hp b' hb'
  omega

/-- **Any conforming strategy completes — no hypotheses.** The recursion never fixes
which conforming move is taken: `SchedInv.progress` supplies one, but `SchedInv.service`
accepts every one of them, so every sequence of choices drawn from the conforming set
reaches `built = schematic`. -/
theorem SchedInv.complete {schematic : Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (σ : State), remaining.length ≤ n →
      SchedInv schematic remaining σ →
      ∃ es σ', Run schematic (Inv schematic) σ es σ' ∧ σ'.built = schematic := by
  intro n
  induction n with
  | zero =>
    intro remaining σ hlen hs
    have hnil : remaining = [] := List.eq_nil_of_length_eq_zero (Nat.le_zero.mp hlen)
    subst hnil
    exact ⟨[], σ, .nil hs.inv, hs.done⟩
  | succ n ih =>
    intro remaining σ hlen hs
    by_cases hne : remaining = []
    · subst hne
      exact ⟨[], σ, .nil hs.inv, hs.done⟩
    · obtain ⟨pre, post, T, b, sh, hsplit, hgT, hbT, hfit, hclean, hdesc, hpre⟩ :=
        hs.progress hne
      subst hsplit
      obtain ⟨es₁, σ₁, run₁, hSI', hbuilt', hfeet'⟩ :=
        hs.service habove hgT hbT hfit hdesc hclean hpre
      have hlen' : (pre ++ post).length ≤ n := by
        simp only [List.length_append, List.length_cons] at hlen ⊢
        omega
      obtain ⟨es₂, σ₂, run₂, hfin⟩ := ih (pre ++ post) σ₁ hlen' hSI'
      exact ⟨es₁ ++ es₂, σ₂, run₁.append run₂, hfin⟩

/-- **Completion from the ground start, for the whole conforming class.** -/
theorem buildable_conforming (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (slices : List (Finset Pos))
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hcover : ∀ p ∈ schematic, ∃ S ∈ slices, p ∈ S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (start : Pos) (hstart : start.y = 0) :
    ∃ es σ', Run schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ' ∧ σ'.built = schematic :=
  SchedInv.complete habove slices.length slices ⟨∅, ∅, start⟩ le_rfl
    (SchedInv.init schematic habove slices hgood hcover hdisj start hstart)

/-! ## Completion: the level-monotone witness -/

/-- The induction along a level-sorted list of slices — the *witness* schedule for the
existence theorem, chosen because it discharges the side conditions that genuinely depend
on scheduling (the altitude condition and the pillar-cell gates). The invariants
themselves (`Inv`, `OpenSky`, `SchedInv.deliv`) never use the order. -/
theorem build_sorted (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) :
    ∀ (rest : List (Finset Pos)) (σ : State),
      (∀ S ∈ rest, GoodSlice schematic S) →
      List.Pairwise (fun A B => lvl A ≤ lvl B) rest →
      List.Pairwise (fun A B => Disjoint A B) rest →
      (∀ q ∈ schematic, q ∉ σ.built → ∃ S ∈ rest, q ∈ S) →
      (∀ S ∈ rest, ∀ p ∈ S, p ∉ σ.built) →
      σ.built ⊆ schematic →
      Inv schematic σ →
      0 ≤ σ.feet.y →
      (∀ p, p ∈ σ.built ∨ p ∈ σ.scaf → p.y < σ.feet.y) →
      (∀ S ∈ rest, ∀ b ∈ S, σ.feet.y ≤ b.y + 1) →
      ∃ es σ', Run schematic (Inv schematic) σ es σ' ∧ σ'.built = schematic := by
  intro rest
  induction rest with
  | nil =>
    intro σ _ _ _ hcover _ hsub hI _ _ _
    refine ⟨[], σ, .nil hI, Finset.Subset.antisymm hsub fun q hq => ?_⟩
    by_contra hqb
    obtain ⟨T, hT, _⟩ := hcover q hq hqb
    cases hT
  | cons S rest' ih =>
    intro σ hgood hsortlvl hdisj hcover hnew hsub hI hfeet0 hlow hfeetle
    obtain ⟨hgS, hgood'⟩ := List.forall_mem_cons.mp hgood
    obtain ⟨hlvlS, hsortlvl'⟩ := List.pairwise_cons.mp hsortlvl
    obtain ⟨hdisjS, hdisj'⟩ := List.pairwise_cons.mp hdisj
    have hShead : S ∈ S :: rest' := List.mem_cons.mpr (Or.inl rfl)
    obtain ⟨b₀, hb₀⟩ := hgS.nonempty
    have hlevel : ∀ p ∈ S, p.y = b₀.y := fun p hp => hgS.level p hp b₀ hb₀
    have hL0 : 0 ≤ b₀.y := habove b₀ (hgS.sub b₀ hb₀)
    -- everything below this level is already built (the witness order is level-monotone)
    have hbelow : ∀ q ∈ schematic, q.y < b₀.y → q ∈ σ.built := by
      intro q hq hqy
      by_contra hqb
      obtain ⟨T, hT, hqT⟩ := hcover q hq hqb
      rcases List.mem_cons.mp hT with rfl | hT'
      · exact absurd (hlevel q hqT) (by omega)
      · have hgT := hgood' T hT'
        obtain ⟨c₀, hc₀⟩ := hgT.nonempty
        have h1 : lvl T = c₀.y := lvl_eq hc₀ fun p hp => hgT.level p hp c₀ hc₀
        have h2 : q.y = c₀.y := hgT.level q hqT c₀ hc₀
        have h3 := hlvlS T hT'
        have h4 : lvl S = b₀.y := lvl_eq hb₀ hlevel
        omega
    have hair : ∀ p ∈ S, ¬ σ.solid p := by
      intro p hp hsol
      have hpy : p.y = b₀.y := hlevel p hp
      have hps : p ∈ schematic := hgS.sub p hp
      rcases hsol with h | h | h
      · have := habove p hps
        omega
      · exact hnew S hShead p hp h
      · exact hI.scafFree p h hps
    -- the plus gates, discharged by the witness order
    have hgates : ∀ p ∈ S, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built := by
      intro p hp q hq hgq
      have h1 := gateBox_strictly_below hgq
      have h2 := hlevel p hp
      exact hbelow q hq (by omega)
    have hbelow_solid : ∀ q ∈ schematic, q.y < b₀.y → σ.solid q :=
      fun q hq hqy => Or.inr (Or.inl (hbelow q hq hqy))
    have hseed : ∃ b ∈ S, ∃ q, gateBox b q ∧ σ.solid q := by
      obtain ⟨b, hb, q, hgq, hor⟩ := hgS.seeded
      refine ⟨b, hb, q, hgq, ?_⟩
      rcases hor with h | h
      · exact Or.inl h
      · have h1 := gateBox_strictly_below hgq
        have h2 := hlevel b hb
        exact hbelow_solid q h (by omega)
    obtain ⟨b, hbS, sh, hfit⟩ := shape_exists schematic σ S hgates hgS.closed hseed
    have hdesc : (sh.support b).y < σ.feet.y := by
      rcases hfit.hsupp with h | h | h
      · omega
      · exact hlow _ (Or.inl h)
      · exact hlow _ (Or.inr h)
    have hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built := by
      intro c hc q hq hgq
      have h1 := gateBox_strictly_below hgq
      have h2 := Shape.cells_y_le hc
      have h3 := hlevel b hbS
      exact hbelow q hq (by omega)
    obtain ⟨es₁, σ₁, run₁, hbuilt₁, hfeet₁, hscafeq₁, -⟩ :=
      hfit.execute habove (fun _ hp => hgS.sub _ hp) hbS (hlevel b hbS) hlevel hair
        hgates hcgate hI hdesc
    have hscafsub₁ : σ.scaf ⊆ σ₁.scaf := fun p hp => hscafeq₁.symm ▸ hp
    have hscaf₁ : ∀ p ∈ σ₁.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ b₀.y) :=
      fun p hp => Or.inl (hscafeq₁ ▸ hp)
    have hfeet₁y : σ₁.feet.y = b₀.y + 1 := by
      have := hlevel b hbS
      rw [hfeet₁]
      simp only [Pos.up_y]
      omega
    have hfeetle_S : σ.feet.y ≤ b₀.y + 1 := hfeetle S hShead b₀ hb₀
    -- re-establish the invariants for the tail and recurse
    obtain ⟨es₂, σ₂, run₂, hfinal⟩ := ih σ₁ hgood' hsortlvl' hdisj'
      (by -- cover
        intro q hq hqb
        rw [hbuilt₁] at hqb
        have h1 : q ∉ σ.built := fun h => hqb (Finset.mem_union_left _ h)
        have h2 : q ∉ S := fun h => hqb (Finset.mem_union_right _ h)
        obtain ⟨T, hT, hqT⟩ := hcover q hq h1
        rcases List.mem_cons.mp hT with rfl | hT'
        · exact absurd hqT h2
        · exact ⟨T, hT', hqT⟩)
      (by -- still-unbuilt
        intro T hT p hp
        rw [hbuilt₁]
        intro hmem
        rcases Finset.mem_union.mp hmem with h | h
        · exact hnew T (List.mem_cons.mpr (Or.inr hT)) p hp h
        · exact Finset.disjoint_left.mp (hdisjS T hT) h hp)
      (by -- built inside the schematic
        rw [hbuilt₁]
        exact Finset.union_subset hsub fun p hp => hgS.sub p hp)
      run₁.last_inv
      (by omega)
      (by -- all solids strictly below the feet
        intro p hp
        rw [hfeet₁y]
        rcases hp with h | h
        · rw [hbuilt₁] at h
          rcases Finset.mem_union.mp h with h | h
          · have := hlow p (Or.inl h)
            omega
          · have := hlevel p h
            omega
        · rcases hscaf₁ p h with h' | h'
          · have := hlow p (Or.inr h')
            omega
          · have h2 := h'.2
            have h3 := hlevel b hbS
            omega)
      (by -- feet at most one above every remaining slice
        intro T hT c hc
        have hgT := hgood' T hT
        obtain ⟨c₀, hc₀⟩ := hgT.nonempty
        have h1 : lvl T = c₀.y := lvl_eq hc₀ fun p hp => hgT.level p hp c₀ hc₀
        have h2 : c.y = c₀.y := hgT.level c hc c₀ hc₀
        have h3 := hlvlS T hT
        have h4 : lvl S = b₀.y := lvl_eq hb₀ hlevel
        omega)
    exact ⟨es₁ ++ es₂, σ₂, run₁.append run₂, hfinal⟩

/-- **Completion.** In the plus-proximity model with a descent-only return maneuver:
any finite schematic above the ground, partitioned into same-level adjacency-closed slices
each of whose gate box meets the ground or the schematic, is entirely buildable by a legal
gate-respecting run — slices placed whole, scaffolds only ever the one- or two-cell
pillars of the five shapes, every returnManeuver a descent, and the invariant (gate soundness,
hence the open sky above every unplaced block) holding at every intermediate state. -/
theorem buildable (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (slices : List (Finset Pos))
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hcover : ∀ p ∈ schematic, ∃ S ∈ slices, p ∈ S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (start : Pos) (hstart : start.y = 0) :
    ∃ es σ', Run schematic
        (fun τ => Inv schematic τ ∧ OpenSky schematic τ) ⟨∅, ∅, start⟩ es σ' ∧
      σ'.built = schematic := by
  classical
  haveI : Std.Total (fun A B : Finset Pos => lvl A ≤ lvl B) := ⟨fun A B => le_total _ _⟩
  haveI : IsTrans (Finset Pos) (fun A B => lvl A ≤ lvl B) :=
    ⟨fun _ _ _ h₁ h₂ => le_trans h₁ h₂⟩
  have hperm : List.Perm (List.insertionSort (fun A B => lvl A ≤ lvl B) slices) slices :=
    List.perm_insertionSort _ slices
  have hsorted : List.Pairwise (fun A B => lvl A ≤ lvl B)
      (List.insertionSort (fun A B => lvl A ≤ lvl B) slices) :=
    List.pairwise_insertionSort _ slices
  obtain ⟨es, σ', hrun, hbuilt⟩ := build_sorted schematic habove
    (List.insertionSort (fun A B => lvl A ≤ lvl B) slices) ⟨∅, ∅, start⟩
    (fun S hS => hgood S (hperm.mem_iff.mp hS))
    hsorted
    ((hperm.pairwise_iff fun h => Disjoint.symm h).mpr hdisj)
    (fun q hq _ => by
      obtain ⟨S, hS, hqS⟩ := hcover q hq
      exact ⟨S, hperm.mem_iff.mpr hS, hqS⟩)
    (fun S _ p _ => Finset.notMem_empty p)
    (fun p hp => absurd hp (Finset.notMem_empty p))
    ⟨fun s hs => by rcases hs with h | h <;> exact absurd h (Finset.notMem_empty s),
      fun p hp => absurd hp (Finset.notMem_empty p)⟩
    (by change (0 : ℤ) ≤ start.y; omega)
    (fun p hp => by
      rcases hp with h | h <;> exact absurd h (Finset.notMem_empty p))
    (fun T hT c hc => by
      have h := habove c ((hgood T (hperm.mem_iff.mp hT)).sub c hc)
      change start.y ≤ c.y + 1
      omega)
  exact ⟨es, σ', hrun.weaken (fun τ hτ => ⟨hτ, hτ.openSky habove⟩), hbuilt⟩

/-! ## The wait order is well-founded: no dependency cycles

The four kinds of wait edges and their level behaviour — the argument that kills cycles:
a block waits on the schematic in its gate box (strictly below); a block waits on the
pillar cells of its shapes (at or below its own level — the one edge that can stay level,
and it crosses from block to scaffold only); a scaffold waits on the schematic in its own
gate box (strictly below — the `addScaffold` gate); an upper pillar cell waits on the one
beneath it (strictly below). Ranking a cell at twice its height plus one when it is a
block makes every edge strictly decreasing, so no chain of waits returns to its origin.
This is the termination measure for discharging progress with *waiting* pillars — the
model-side `dependSliceOnScaffold`. -/

/-- A node of the wait graph: a schematic block, or a scaffold cell. -/
inductive WaitNode where
  | block (p : Pos)
  | scaffold (p : Pos)

/-- The wait edges between nodes. -/
inductive Wait : WaitNode → WaitNode → Prop
  | blockGate {b q : Pos} (h : gateBox b q) : Wait (.block b) (.block q)
  | blockPillar {b c : Pos} {sh : Shape} (h : c ∈ sh.cells b) :
      Wait (.block b) (.scaffold c)
  | scaffoldGate {c q : Pos} (h : gateBox c q) : Wait (.scaffold c) (.block q)
  | scaffoldStack {c : Pos} : Wait (.scaffold c.up) (.scaffold c)

/-- Twice the height, plus one for blocks. -/
def WaitNode.rank : WaitNode → ℤ
  | .block p => 2 * p.y + 1
  | .scaffold p => 2 * p.y

/-- Every wait edge strictly lowers the rank: "slice before slice", "slice before
scaffold", and "scaffold before scaffold" all descend in height, and the only same-height
edge — a block waiting on a scaffold cell at its own level — descends across the
bipartition instead. -/
theorem Wait.rank_lt {a b : WaitNode} (h : Wait a b) : b.rank < a.rank := by
  cases h with
  | blockGate h =>
    have := gateBox_strictly_below h
    simp only [WaitNode.rank]
    omega
  | blockPillar h =>
    have := Shape.cells_y_le h
    simp only [WaitNode.rank]
    omega
  | scaffoldGate h =>
    have := gateBox_strictly_below h
    simp only [WaitNode.rank]
    omega
  | scaffoldStack =>
    simp only [WaitNode.rank, Pos.up_y]
    omega

/-- **No cycle of waits exists.** Transitively waiting on yourself is absurd, because the
rank strictly decreases along every edge. -/
theorem no_wait_cycle {a : WaitNode} (h : Relation.TransGen Wait a a) : False := by
  have hlt : ∀ {x y : WaitNode}, Relation.TransGen Wait x y → y.rank < x.rank := by
    intro x y hxy
    induction hxy with
    | single h => exact h.rank_lt
    | tail _ h ih => exact lt_trans h.rank_lt ih
  exact absurd (hlt h) (lt_irrefl _)

@[simp] theorem colPos_y (c : ℤ × ℤ) (y : ℤ) : (colPos c y).y = y := rfl

@[simp] theorem col_colPos (c : ℤ × ℤ) (y : ℤ) : (colPos c y).col = c := rfl

/-- The endpoint of a walk is itself open. -/
theorem Escape.openCol {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ} {c : ℤ × ℤ}
    (h : Escape Ext σ y c) : Builder.openCol σ y c := by
  cases h with
  | ext _ hopen => exact hopen
  | step _ _ hopen => exact hopen

/-- **`approachY = blockpos.y`.** The column of an unplaced schematic block is open at
the block's own level: the feet cell is the unplaced block itself, and a placed block in
the head cell would have had the unplaced block in its own gate box (`GateSound`). The
player may stand level with pending work — the level return maneuver is sound. -/
theorem openCol_of_unbuilt {schematic : Finset Pos} {σ : State}
    (hGS : GateSound schematic σ) {q : Pos}
    (hq : q ∈ schematic) (h0 : 0 ≤ q.y) (hqb : q ∉ σ.built) :
    openCol σ q.y q.col := by
  refine ⟨h0, ?_, ?_⟩
  · change q ∉ σ.built
    exact hqb
  · intro hb
    rw [show colPos q.col (q.y + 1) = q.up from rfl] at hb
    exact hqb (hGS q.up (Or.inl hb) q hq (by simpa using gateBox_down q.up))

/-- **The leave corridor.** At the moment a slice completes, the two rows above each of
its blocks are clear: both cells have the block in their own gate boxes, so anything
placed there earlier would have forced the block built first. The player atop the fresh
slice can always start the leave walk at `(y + 1, y + 2)`. -/
theorem openCol_above_completed {schematic : Finset Pos} {σ σ' : State}
    (hGS : GateSound schematic σ) {S : Finset Pos}
    (hσ' : σ'.built = σ.built ∪ S) {q : Pos}
    (hq : q ∈ schematic) (h0 : 0 ≤ q.y) (hqb : q ∉ σ.built)
    (hlevS : ∀ p ∈ S, p.y = q.y) :
    openCol σ' (q.y + 1) q.col := by
  refine ⟨by omega, ?_, ?_⟩
  · intro hb
    rw [show colPos q.col (q.y + 1) = q.up from rfl, hσ', Finset.mem_union] at hb
    rcases hb with hb | hb
    · exact hqb (hGS q.up (Or.inl hb) q hq (by simpa using gateBox_down q.up))
    · have h1 := hlevS _ hb
      rw [Pos.up_y] at h1
      omega
  · intro hb
    rw [show colPos q.col (q.y + 1 + 1) = q.up.up from rfl, hσ', Finset.mem_union] at hb
    rcases hb with hb | hb
    · exact hqb (hGS q.up.up (Or.inl hb) q hq (by simpa using gateBox_downDown q.up.up))
    · have h1 := hlevS _ hb
      rw [Pos.up_y, Pos.up_y] at h1
      omega

/-- Erasing more cells only extends the flood. -/
theorem FloodReach.mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    {E E' : Set Pos} (hE : E ⊆ E') {c : ℤ × ℤ}
    (h : FloodReach Ext schematic y E c) : FloodReach Ext schematic y E' c := by
  induction h with
  | ext hc => exact .ext hc
  | step _ hadj hfree ih =>
    refine .step ih hadj ?_
    rintro (⟨h1, h2⟩ | ⟨h1, h2⟩)
    · exact hfree (Or.inl ⟨h1, fun hm => h2 (hE hm)⟩)
    · exact hfree (Or.inr ⟨h1, fun hm => h2 (hE hm)⟩)

/-- **Static-to-dynamic transfer.** In any state whose built cells lie in the schematic,
with every erased cell unbuilt and exterior columns schematic-free, every column of the
static flood is dynamically open and level-walk connected to the exterior — the walk is
the flood's own path. Per column: a non-erased schematic cell would have blocked the
flood, an erased one is unbuilt by hypothesis, and a non-schematic cell is never built. -/
theorem FloodReach.escape {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {y : ℤ} {E : Set Pos}
    (h0 : 0 ≤ y)
    (hbuilt : σ.built ⊆ schematic)
    (hE : ∀ q ∈ E, q ∉ σ.built)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    {c : ℤ × ℤ} (h : FloodReach Ext schematic y E c) :
    Escape Ext σ y c := by
  have hopen : ∀ c', ¬ bandBlocked schematic y E c' → openCol σ y c' := by
    intro c' hfree
    refine ⟨h0, fun hb => ?_, fun hb => ?_⟩
    · by_cases hEq : colPos c' y ∈ E
      · exact hE _ hEq hb
      · exact hfree (Or.inl ⟨hbuilt hb, hEq⟩)
    · by_cases hEq : colPos c' (y + 1) ∈ E
      · exact hE _ hEq hb
      · exact hfree (Or.inr ⟨hbuilt hb, hEq⟩)
  induction h with
  | ext hc =>
    exact .ext hc ⟨h0, fun hb => hext _ hc _ (hbuilt hb), fun hb => hext _ hc _ (hbuilt hb)⟩
  | step _ hadj hfree ih => exact .step ih hadj (hopen _ hfree)

/-- Touching survives further erasure. -/
theorem Touched.mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    {E E' : Set Pos} (hE : E ⊆ E') {S : Finset Pos}
    (h : Touched Ext schematic y E S) : Touched Ext schematic y E' S := by
  obtain ⟨c, c', hr, hadj, hq⟩ := h
  exact ⟨c, c', hr.mono hE, hadj, hq⟩

theorem erasedUpTo_le_succ {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {k : ℕ} :
    erasedUpTo Ext schematic slices y k ⊆ erasedUpTo Ext schematic slices y (k + 1) := by
  intro q hq
  simp only [erasedUpTo]
  exact Set.mem_union_left _ hq

theorem erasedUpTo_mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {k k' : ℕ} (h : k ≤ k') :
    erasedUpTo Ext schematic slices y k ⊆ erasedUpTo Ext schematic slices y k' := by
  induction h with
  | refl => exact fun _ hq => hq
  | step _ ih => exact fun _ hq => erasedUpTo_le_succ (ih hq)

/-- A slice touched in some round has a peel: its first-contact round. -/
theorem exists_hasPeel {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {S : Finset Pos} {k : ℕ}
    (h : Touched Ext schematic y (erasedUpTo Ext schematic slices y k) S) :
    ∃ p ≤ k, HasPeel Ext schematic slices y S p := by
  classical
  have hex : ∃ n, Touched Ext schematic y (erasedUpTo Ext schematic slices y n) S := ⟨k, h⟩
  exact ⟨Nat.find hex, Nat.find_le h, Nat.find_spec hex, fun j hj => Nat.find_min hex hj⟩

/-- The erased set of round `p` is exactly the union of the slices of peel `< p`. -/
theorem mem_erasedUpTo_iff {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {p : ℕ} {q : Pos} :
    q ∈ erasedUpTo Ext schematic slices y p ↔
      ∃ S ∈ slices, q ∈ S ∧ ∃ p' < p, HasPeel Ext schematic slices y S p' := by
  induction p with
  | zero => simp [erasedUpTo]
  | succ k ih =>
    simp only [erasedUpTo, Set.mem_union, Set.mem_setOf_eq]
    constructor
    · rintro (hq | ⟨S, hS, hT, hqS⟩)
      · obtain ⟨S, hS, hqS, p', hp', hpeel⟩ := ih.mp hq
        exact ⟨S, hS, hqS, p', by omega, hpeel⟩
      · obtain ⟨p', hp'le, hpeel⟩ := exists_hasPeel hT
        exact ⟨S, hS, hqS, p', by omega, hpeel⟩
    · rintro ⟨S, hS, hqS, p', hp', hpeel⟩
      exact Or.inr ⟨S, hS, hpeel.1.mono (erasedUpTo_mono (by omega : p' ≤ k)), hqS⟩

/-! ## Peel accessibility -/

/-- **Peel accessibility, entering form, erased-set flavour.** If every cell erased
before `S`'s round is unbuilt, the flood path of `S`'s round is open in the live state:
the player can level-walk from the exterior to a contact cell of `S`, feet at the slice's
own level — the `(y, y + 1)` return. -/
theorem peel_enter {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {σ : State} {y : ℤ} {S : Finset Pos} {p : ℕ}
    (hGS : GateSound schematic σ)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ y)
    (hSsub : ∀ q ∈ S, q ∈ schematic)
    (hSlev : ∀ q ∈ S, q.y = y)
    (hSun : ∀ q ∈ S, q ∉ σ.built)
    (hp : HasPeel Ext schematic slices y S p)
    (hlow : ∀ q ∈ erasedUpTo Ext schematic slices y p, q ∉ σ.built) :
    ∃ q ∈ S, Escape Ext σ y q.col := by
  obtain ⟨⟨c, c', hr, hadj, q, hqS, hqcol, -⟩, -⟩ := hp
  refine ⟨q, hqS, ?_⟩
  have hesc : Escape Ext σ y c := hr.escape h0 hbuilt hlow hext
  have hopen : openCol σ y q.col := by
    have h := openCol_of_unbuilt hGS (hSsub q hqS)
      (by rw [hSlev q hqS]; exact h0) (hSun q hqS)
    rwa [hSlev q hqS] at h
  exact .step hesc (by rw [hqcol]; exact hadj) hopen

/-- **The peel invariant, as stated.** As long as every slice of strictly lower peel in
this band is not yet built, a slice of higher peel is accessible to the return maneuver:
the player can level-walk from the exterior to a contact cell of `S` with feet at the
slice's own level. -/
theorem peel_access {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {σ : State} {y : ℤ} {S : Finset Pos} {p : ℕ}
    (hGS : GateSound schematic σ)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ y)
    (hSsub : ∀ q ∈ S, q ∈ schematic)
    (hSlev : ∀ q ∈ S, q.y = y)
    (hSun : ∀ q ∈ S, q ∉ σ.built)
    (hp : HasPeel Ext schematic slices y S p)
    (hlow : ∀ S' ∈ slices, ∀ p' < p, HasPeel Ext schematic slices y S' p' →
      ∀ q ∈ S', q ∉ σ.built) :
    ∃ q ∈ S, Escape Ext σ y q.col := by
  refine peel_enter hGS hbuilt hext h0 hSsub hSlev hSun hp ?_
  intro q hq
  obtain ⟨S', hS', hqS', p', hp', hpeel⟩ := mem_erasedUpTo_iff.mp hq
  exact hlow S' hS' p' hp' hpeel q hqS'

/-- **Peel accessibility, leaving form.** At the moment slice `X` (level `ℓ`) completes,
the player stands atop it, body filling the `(ℓ + 1, ℓ + 2)` rows. If the leave-band
flood — under any erasure whose cells are unbuilt in the post-completion state — touches
`X`'s footprint, the touched column is level-walk connected to the exterior in the live
state: the flood path is open, and the last step onto `X`'s own column crosses the leave
corridor the fresh slice guarantees (`openCol_above_completed`). A wall that would
enclose `X`'s columns in this band reads shallower than `X`'s rank and must come strictly
after `X` — the discipline that supplies `hE`. -/
theorem peel_leave {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ σ' : State}
    {ℓ : ℤ} {X : Finset Pos} {E : Set Pos}
    (hGS : GateSound schematic σ)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ ℓ)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ)
    (hXun : ∀ q ∈ X, q ∉ σ.built)
    (hσ' : σ'.built = σ.built ∪ X)
    (hE : ∀ q ∈ E, q ∉ σ'.built)
    (htouch : LeaveTouched Ext schematic (ℓ + 1) E X) :
    ∃ q ∈ X, Escape Ext σ' (ℓ + 1) q.col := by
  obtain ⟨c, c', hr, hadj, q, hqX, hqcol⟩ := htouch
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    intro r hr'
    rcases Finset.mem_union.mp hr' with h | h
    · exact hbuilt h
    · exact hXsub r h
  refine ⟨q, hqX, ?_⟩
  have hesc : Escape Ext σ' (ℓ + 1) c := hr.escape (by omega) hbuilt' hE hext
  have hopen : openCol σ' (ℓ + 1) q.col := by
    have h := openCol_above_completed hGS hσ' (hXsub q hqX)
      (by rw [hXlev q hqX]; exact h0) (hXun q hqX)
      (fun s hsX => by rw [hXlev s hsX, hXlev q hqX])
    rwa [hXlev q hqX] at h
  exact .step hesc (by rw [hqcol]; exact hadj) hopen

/-! ## The return maneuver as a walk

The maneuver that replaces the returnManeuver. The player moves column to column in cardinal
steps, level or descending; a descending side-step of any height is justified by the
scaffold fiat (sneak-place a floor, break it behind, descend through passable
scaffolds), so a step needs exactly the 2-high corridor at the *landing*. Exterior
columns are all air at every height (schematic-free), and travel out there is free —
`Walk.free` moves between exterior columns, descending. -/

@[simp] theorem Pos.up_col (p : Pos) : p.up.col = p.col := rfl

/-- One cardinal step moves the column by a direction. -/
theorem colAdj_side (p : Pos) {d : ℤ × ℤ} (hd : d ∈ dirs) : colAdj p.col (p.side d).col :=
  ⟨d, hd, rfl⟩

theorem colAdj.symm {c c' : ℤ × ℤ} (h : colAdj c c') : colAdj c' c := by
  obtain ⟨d, hd, rfl⟩ := h
  have hmem : d = (1, 0) ∨ d = (-1, 0) ∨ d = (0, 1) ∨ d = (0, -1) := by
    simpa [dirs] using hd
  rcases hmem with rfl | rfl | rfl | rfl
  · exact ⟨(-1, 0), by simp [dirs], by apply Prod.ext <;> simp⟩
  · exact ⟨(1, 0), by simp [dirs], by apply Prod.ext <;> simp⟩
  · exact ⟨(0, -1), by simp [dirs], by apply Prod.ext <;> simp⟩
  · exact ⟨(0, 1), by simp [dirs], by apply Prod.ext <;> simp⟩

/-- Walks never ascend. -/
theorem Walk.y_le {Ext : ℤ × ℤ → Prop} {σ : State} {p q : Pos}
    (h : Walk Ext σ p q) : q.y ≤ p.y := by
  induction h with
  | refl => exact le_refl _
  | step _ _ hy _ ih => omega
  | free _ _ _ hy ih => omega

theorem Walk.trans {Ext : ℤ × ℤ → Prop} {σ : State} {p q r : Pos}
    (h1 : Walk Ext σ p q) (h2 : Walk Ext σ q r) : Walk Ext σ p r := by
  induction h2 with
  | refl => exact h1
  | step _ hadj hy hopen ih => exact .step ih hadj hy hopen
  | free _ hq hr hy ih => exact .free ih hq hr hy

/-- A walk survives any state change that leaves `built` unchanged: its corridors read
only the built set and the exterior — scaffolds are passable and feet are irrelevant. -/
theorem Walk.built_indifferent {Ext : ℤ × ℤ → Prop} {σ σ' : State} {p q : Pos}
    (hbuilt : σ'.built = σ.built) (h : Walk Ext σ p q) : Walk Ext σ' p q := by
  induction h with
  | refl => exact .refl
  | step _ hadj hy hopen ih =>
    exact .step ih hadj hy ⟨hopen.1, by rw [hbuilt]; exact hopen.2.1,
      by rw [hbuilt]; exact hopen.2.2⟩
  | free _ hq hr hy ih => exact .free ih hq hr hy

/-- An escape path, walked outward: from the path's endpoint the player reaches some
exterior column at the same height. -/
theorem Escape.walk_out {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ} {c : ℤ × ℤ}
    (h : Escape Ext σ y c) :
    ∃ c₀, Ext c₀ ∧ Walk Ext σ (colPos c y) (colPos c₀ y) := by
  induction h with
  | ext hc _ => exact ⟨_, hc, .refl⟩
  | step h hadj _ ih =>
    obtain ⟨c₀, hc₀, hw⟩ := ih
    exact ⟨c₀, hc₀,
      Walk.trans (Walk.step (r := colPos _ y) .refl hadj.symm rfl h.openCol) hw⟩

/-- An escape path, walked inward: from any exterior column at or above the path's
height, the player descends outside and walks the path in to its endpoint. -/
theorem Escape.walk_in {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ} {c : ℤ × ℤ}
    (h : Escape Ext σ y c) {p : Pos} (hp : Ext p.col) (hy : y ≤ p.y) :
    Walk Ext σ p (colPos c y) := by
  induction h with
  | ext hc _ => exact .free .refl hp hc hy
  | step _ hadj hopen ih => exact .step ih hadj rfl hopen

theorem sliceAdj_mem {S : Finset Pos} {a b : Pos}
    (h : Relation.ReflTransGen (sliceAdj S) a b) (ha : a ∈ S) : b ∈ S := by
  induction h with
  | refl => exact ha
  | tail _ hstep _ => exact hstep.1

/-- A connected path within a level-`ℓ` slice lifts to a walk one above it, through the
open rows the completed slice guarantees. -/
theorem walk_atop {Ext : ℤ × ℤ → Prop} {σ : State} {S : Finset Pos} {ℓ : ℤ}
    (hopen : ∀ q ∈ S, openCol σ (ℓ + 1) q.col) (hlev : ∀ q ∈ S, q.y = ℓ)
    {a b : Pos} (ha : a ∈ S) (hab : Relation.ReflTransGen (sliceAdj S) a b) :
    Walk Ext σ a.up b.up := by
  induction hab with
  | refl => exact .refl
  | @tail m mc h hstep ih =>
    obtain ⟨hc, d, hd, rfl⟩ := hstep
    have hm : m ∈ S := sliceAdj_mem h ha
    refine .step ih ?_ ?_ ?_
    · rw [Pos.up_col, Pos.up_col]
      exact colAdj_side m hd
    · simp only [Pos.up_y, Pos.side_y]
    · rw [Pos.up_col]
      rw [show (m.side d).up.y = ℓ + 1 by rw [Pos.up_y, Pos.side_y, hlev m hm]]
      exact hopen _ hc

/-! ## The return maneuver exists -/

/-- Erased cells stay unbuilt when the slice of the round itself is placed: an erased
cell belongs to a strictly shallower slice, which is a *different* slice (a slice's peel
is unique) and hence disjoint from the placed one. -/
theorem erased_unbuilt_after {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {X : Finset Pos} {p : ℕ} {σ σ' : State}
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices) (hXs : X ∈ slices)
    (hp : HasPeel Ext schematic slices y X p)
    (hσ' : σ'.built = σ.built ∪ X)
    (hlow : ∀ q ∈ erasedUpTo Ext schematic slices y p, q ∉ σ.built) :
    ∀ q ∈ erasedUpTo Ext schematic slices y p, q ∉ σ'.built := by
  intro q hq
  rw [hσ', Finset.mem_union]
  rintro (hb | hb)
  · exact hlow q hq hb
  · obtain ⟨S', hS', hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
    by_cases hSS : S' = X
    · subst hSS
      exact hp.2 p' hp' hpeel'.1
    · have hd : Disjoint S' X :=
        hdisj.forall hS' hXs hSS
      exact Finset.disjoint_left.mp hd hqS' hb

/-- **The return maneuver is always executable.** The player lands atop the
just-completed slice `X`, walks its open top (`openCol_above_completed` + connectivity)
to the column of `X` the leave-band flood touches (`LeaveTouched` — `X`'s escape-plane
rank, whose shallower walls are all unbuilt by the peel discipline supplying `hE`),
steps off onto the adjacent flood column, walks that path out to the exterior at
`ℓ + 1`, descends freely outside, and walks the target's escape path in at any height at
or below the landing feet. Every corridor is proven open in the post-completion state —
same-height re-entry needs no adjacency. -/
theorem return_maneuver {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ σ' : State} {ℓ : ℤ} {X : Finset Pos} {E : Set Pos}
    {b : Pos} {e : ℤ} {cT : ℤ × ℤ}
    (hGS : GateSound schematic σ)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ ℓ)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ)
    (hXun : ∀ q ∈ X, q ∉ σ.built)
    (hconn : SliceConn X)
    (hσ' : σ'.built = σ.built ∪ X)
    (hb : b ∈ X)
    (hE : ∀ q ∈ E, q ∉ σ'.built)
    (htouch : LeaveTouched Ext schematic (ℓ + 1) E X)
    (hT : Escape Ext σ' e cT) (he : e ≤ ℓ + 1) :
    Walk Ext σ' b.up (colPos cT e) := by
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    intro r hr'
    rcases Finset.mem_union.mp hr' with h | h
    · exact hbuilt h
    · exact hXsub r h
  obtain ⟨c, c', hr, hadj, q, hqX, hqcol⟩ := htouch
  have hesc : Escape Ext σ' (ℓ + 1) c := hr.escape (by omega) hbuilt' hE hext
  have htop : ∀ r ∈ X, openCol σ' (ℓ + 1) r.col := by
    intro r hrX
    have h := openCol_above_completed hGS hσ' (hXsub r hrX)
      (by rw [hXlev r hrX]; exact h0) (hXun r hrX)
      (fun s hsX => by rw [hXlev s hsX, hXlev r hrX])
    rwa [hXlev r hrX] at h
  have hwalkTop : Walk Ext σ' b.up q.up :=
    walk_atop htop hXlev hb (hconn b hb q hqX)
  have hqup : q.up = colPos c' (ℓ + 1) := by
    rw [← hqcol]
    ext <;> simp [Pos.up, hXlev q hqX]
  have hwalkAdj : Walk Ext σ' b.up (colPos c (ℓ + 1)) := by
    refine .step (hqup ▸ hwalkTop) ?_ ?_ ?_
    · rw [col_colPos, col_colPos]
      exact hadj.symm
    · exact rfl
    · exact hesc.openCol
  obtain ⟨c₀, hc₀, hout⟩ := hesc.walk_out
  have hin : Walk Ext σ' (colPos c₀ (ℓ + 1)) (colPos cT e) :=
    hT.walk_in (by rw [col_colPos]; exact hc₀) (by rw [colPos_y]; exact he)
  exact (hwalkAdj.trans hout).trans hin

/-! ## The escape-plane rank, and band ordering in slice form -/

theorem LeaveTouched.mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    {E E' : Set Pos} (hE : E ⊆ E') {X : Finset Pos}
    (h : LeaveTouched Ext schematic y E X) : LeaveTouched Ext schematic y E' X := by
  obtain ⟨c, c', hr, hadj, hq⟩ := h
  exact ⟨c, c', hr.mono hE, hadj, hq⟩

/-- A slice whose footprint the flood touches in some round has an escape-plane rank:
its first such round. -/
theorem exists_hasLeaveRank {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {X : Finset Pos} {k : ℕ}
    (h : LeaveTouched Ext schematic y (erasedUpTo Ext schematic slices y k) X) :
    ∃ d ≤ k, HasLeaveRank Ext schematic slices y X d := by
  classical
  have hex : ∃ n, LeaveTouched Ext schematic y (erasedUpTo Ext schematic slices y n) X :=
    ⟨k, h⟩
  exact ⟨Nat.find hex, Nat.find_le h, Nat.find_spec hex, fun j hj => Nat.find_min hex hj⟩

/-- **Band ordering, leaving form.** If every band slice of strictly lower peel is still
unbuilt after `X` completes, the flood path of `X`'s own escape rank is open in the live
state: the player atop the fresh slice reaches the exterior at `(ℓ + 1, ℓ + 2)`. The
flood is guaranteed to find the path because the rank *is* the flood — the derivation of
round `d` is the walk. -/
theorem leave_access {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {σ σ' : State} {ℓ : ℤ} {X : Finset Pos} {d : ℕ}
    (hGS : GateSound schematic σ)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ ℓ)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ)
    (hXun : ∀ q ∈ X, q ∉ σ.built)
    (hσ' : σ'.built = σ.built ∪ X)
    (hd : HasLeaveRank Ext schematic slices (ℓ + 1) X d)
    (hlow : ∀ S' ∈ slices, ∀ p' < d, HasPeel Ext schematic slices (ℓ + 1) S' p' →
      ∀ q ∈ S', q ∉ σ'.built) :
    ∃ q ∈ X, Escape Ext σ' (ℓ + 1) q.col := by
  refine peel_leave hGS hbuilt hext h0 hXsub hXlev hXun hσ' ?_ hd.1
  intro q hq
  obtain ⟨S', hS', hqS', p', hp', hpeel⟩ := mem_erasedUpTo_iff.mp hq
  exact hlow S' hS' p' hp' hpeel q hqS'

/-- **Every gates-complete block is a jump place or scaffoldable beneath.** If the
cell below is solid — built schematic (forced by the block's own gate box), a scaffold,
or ground — the direct shape fits and the block is a jump place. Otherwise the cell
below is provably free and outside the schematic: a legal scaffold cell, to be minted as
a scaffolding Work of its own (proximity-bound, peel-exempt) whose completion makes the
block a jump place. Either way the entry is level with the work, `(y, y + 1)`; the
lateral shape — and with it any raised entry — is never forced. -/
theorem jump_place_or_scaffoldable {schematic : Finset Pos} {σ : State} {b : Pos}
    (hgate : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built) :
    ShapeFits schematic σ b .direct ∨ freeCell schematic σ b.down := by
  by_cases hsolid : σ.solid b.down
  · exact Or.inl ⟨trivial, hsolid, fun c hc => by simp [Shape.cells] at hc⟩
  · refine Or.inr ⟨hsolid, fun hsch => ?_⟩
    exact hsolid (Or.inr (Or.inl (hgate b.down hsch (gateBox_down b))))

/-- **The dependency-role shield, at placement.** The `addScaffold` gate is exactly the
transpose of the open-sky protection: a scaffold cell whose gate box is complete
sits in the sky box of no pending block. Placing it disturbs no stance below. -/
theorem scaffold_sky_safe {schematic : Finset Pos} {σ : State} {c : Pos}
    (hgate : ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) :
    ∀ q ∈ schematic, q ∉ σ.built → ¬ skyBox q c :=
  fun q hq hqun hsky => hqun (hgate q hq (gateBox_of_skyBox hsky))

/-- **No dependent of a minted scaffold is ever already built.** Everything whose gate
box contains the cell beneath a pending block is itself unbuilt: at the block's own
level it is the block or a same-level cardinal neighbour — a slice-mate, pending by
closure — and one level up it has the pending block in its own gate box, so gate
soundness forbids it. The scaffolding Work beneath an unlocked block is minted with
every dependent strictly in its future: the proximity invariant holds for the new Work
in the dependency role from birth. -/
theorem mint_no_built_dependent {schematic : Finset Pos} {σ : State} {b : Pos}
    (hGS : GateSound schematic σ)
    (hbuiltSub : σ.built ⊆ schematic)
    (hb : b ∈ schematic) (hbun : b ∉ σ.built)
    (hclosed : ∀ q ∈ schematic, q.y = b.y → (∃ d ∈ dirs, q = b.side d) → q ∉ σ.built) :
    ∀ p, gateBox p b.down → p ∉ σ.built := by
  intro p hgb hpb
  obtain ⟨c, hc, hcd | hcd⟩ := hgb
  · -- b.down = c.down: c = b, at the block's own level
    have hcb : b = c := by
      have h := congrArg Pos.up hcd
      rwa [Pos.down_up, Pos.down_up] at h
    rcases hc with hcp | ⟨d, hd, hcp⟩
    · rw [← (hcb.trans hcp)] at hpb
      exact hbun hpb
    · have hbp : b = p.side d := hcb.trans hcp
      obtain ⟨d', hd', hinv⟩ := dirs_neg hd
      have hp : p = b.side d' := by
        rw [hbp]
        exact (hinv p).symm
      exact hclosed p (hbuiltSub hpb) (by rw [hp, Pos.side_y]) ⟨d', hd', hp⟩ hpb
  · -- b.down = c.down.down: c = b.up, one level above — p has b in its own gate box
    have hcb : c = b.up := by
      have h1 := congrArg Pos.up hcd
      rw [Pos.down_up, Pos.down_up] at h1
      have h2 := congrArg Pos.up h1
      rw [Pos.down_up] at h2
      exact h2.symm
    rw [hcb] at hc
    rcases hc with hcp | ⟨d, hd, hcp⟩
    · rw [← hcp] at hpb
      exact hbun (hGS b.up (Or.inl hpb) b hb (by simpa using gateBox_down b.up))
    · obtain ⟨d', hd', hinv⟩ := dirs_neg hd
      obtain ⟨d'', hd'', hinv'⟩ := dirs_neg hd'
      have hp : p = (b.up).side d' := by
        rw [hcp]
        exact (hinv p).symm
      have hps : p.side d'' = b.up := by
        rw [hp]
        exact hinv' b.up
      have hgb2 : gateBox p b := by
        have h := gateBox_side_down p hd''
        rwa [hps, Pos.up_down] at h
      exact hbun (hGS p (Or.inl hpb) b hb hgb2)

/-- Placing a cell that respected both kinds of pending airspace preserves the
kind-sensitive Work gate invariant. -/
theorem GateSoundW.placeSlice {schematicWorks scaffoldWorks placed : Finset Pos}
    (hGS : GateSoundW schematicWorks scaffoldWorks placed)
    {c : Pos}
    (hschematic : ∀ q ∈ schematicWorks, gateBox c q → q ∈ placed)
    (hscaffold : ∀ q ∈ scaffoldWorks, (c = q.up ∨ c = q.up.up) → q ∈ placed) :
    GateSoundW schematicWorks scaffoldWorks (insert c placed) := by
  intro s hs
  rcases Finset.mem_insert.mp hs with rfl | hs
  · exact ⟨fun q hq hgq => Finset.mem_insert_of_mem (hschematic q hq hgq),
      fun q hq hgq => Finset.mem_insert_of_mem (hscaffold q hq hgq)⟩
  · obtain ⟨hsch, hscaf⟩ := hGS s hs
    exact ⟨fun q hq hgq => Finset.mem_insert_of_mem (hsch q hq hgq),
      fun q hq hgq => Finset.mem_insert_of_mem (hscaf q hq hgq)⟩

/-- A pending schematic Work keeps its full two-high plus clear of every standing Work. -/
theorem openSky_schematicWorks {schematicWorks scaffoldWorks placed : Finset Pos}
    (habove : ∀ p ∈ schematicWorks, 0 ≤ p.y)
    (hGS : GateSoundW schematicWorks scaffoldWorks placed) :
    ∀ w ∈ schematicWorks, w ∉ placed → ∀ p, skyBox w p → 0 < p.y ∧ p ∉ placed := by
  intro w hw hwun p hsky
  constructor
  · have h1 := skyBox_y hsky
    have h2 := habove w hw
    omega
  · intro hp
    exact hwun ((hGS p hp).1 w hw (gateBox_of_skyBox hsky))

/-- A pending scaffold Work is jump-only, so exactly its two vertical jump cells stay
clear. No lateral or diagonal scaffold-scaffold antichain is claimed. -/
theorem openJumpColumn_scaffoldWorks
    {schematicWorks scaffoldWorks placed : Finset Pos}
    (hGS : GateSoundW schematicWorks scaffoldWorks placed) :
    ∀ w ∈ scaffoldWorks, w ∉ placed → w.up ∉ placed ∧ w.up.up ∉ placed := by
  intro w hw hwun
  exact ⟨fun hp => hwun ((hGS w.up hp).2 w hw (Or.inl rfl)),
    fun hp => hwun ((hGS w.up.up hp).2 w hw (Or.inr rfl))⟩

/-- **Scaffolding is exempt from the peel order** — as a fact of the model, not a rule:
the flood blocks on schematic cells only, corridors exclude built cells only, and the
ledger reads only `σ.built`, so any step that leaves `built` unchanged — scaffold
placement in particular — preserves peel soundness definitionally. Scaffolds remain
bound by the proximity gate (`Step.scaffold`'s own gate box): they are solid to stand
on, so they must respect the pending stances below them — but being passable, they can
never seal a return corridor, and the peel order has nothing to say about them. -/
theorem PeelSound.scaf_indifferent {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ σ' : State}
    (hbuilt : σ'.built = σ.built)
    (hPS : PeelSound Ext schematic slices remaining σ) :
    PeelSound Ext schematic slices remaining σ' :=
  fun W hWs hWb => hPS W hWs (fun q hq => hbuilt ▸ hWb q hq)

/-- Scaffold placement never closes a corridor: a walkable escape survives any step that
leaves `built` unchanged. -/
theorem Escape.scaf_indifferent {Ext : ℤ × ℤ → Prop} {σ σ' : State} {y : ℤ} {c : ℤ × ℤ}
    (hbuilt : σ'.built = σ.built) (h : Escape Ext σ y c) : Escape Ext σ' y c := by
  have hopen : ∀ c', Builder.openCol σ y c' → Builder.openCol σ' y c' := by
    intro c' ⟨h0, h1, h2⟩
    exact ⟨h0, by rw [hbuilt]; exact h1, by rw [hbuilt]; exact h2⟩
  induction h with
  | ext hc ho => exact .ext hc (hopen _ ho)
  | step _ hadj ho ih => exact .step ih hadj (hopen _ ho)

/-- **The invariant is maintained**: servicing any peel-eligible slice preserves it. The
newly built slice satisfies the bound by its own eligibility; the rest were already
sound, and the pending set only shrinks. -/
theorem PeelSound.service {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State} {T : Finset Pos}
    (hPS : PeelSound Ext schematic slices remaining σ)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hTs : T ∈ slices)
    (helig : PeelEligible Ext schematic slices remaining T)
    (hσ' : σ'.built = σ.built ∪ T)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hTnot : T ∉ remaining') :
    PeelSound Ext schematic slices remaining' σ' := by
  intro W hWs hWb y r hrank U hU d hcharge
  by_cases hWT : W = T
  · subst hWT
    exact helig y r hrank U (hsub U hU) (fun h => hTnot (h ▸ hU)) d hcharge
  · have hWbσ : ∀ q ∈ W, q ∈ σ.built := by
      intro q hq
      have hb := hWb q hq
      rw [hσ', Finset.mem_union] at hb
      rcases hb with h | h
      · exact h
      · exact absurd h (Finset.disjoint_left.mp (hdisj.forall hWs hTs hWT) hq)
    exact hPS W hWs hWbσ y r hrank U (hsub U hU) d hcharge

/-- **The invariant delivers every entry**: for a pending slice `T` with reach rank `d`,
everything the flood erased before round `d` is still unbuilt — `peel_enter`'s
discipline hypothesis. A built cell in the erased set would sit in a fully built slice
of strictly lower peel, ranked in `T`'s reach band against `T`'s own pending charge. -/
theorem PeelSound.reach {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {y : ℤ} {d : ℕ}
    (hPS : PeelSound Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = y)
    (hpT : HasPeel Ext schematic slices y T d) :
    ∀ q ∈ erasedUpTo Ext schematic slices y d, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rcases hatomic.2 S' hS's with hrem | hfull
  · exact hatomic.1 S' hrem q hqS' hb
  · exact absurd
      (hPS S' hS's hfull y p' (Or.inl hpeel') T hTr d (Or.inl ⟨hTlev, hpT⟩)) (by omega)

/-- **The invariant delivers every leave**: at the instant the pending slice `X`
completes, everything the flood erased before `X`'s escape rank is still unbuilt —
`peel_leave`'s discipline hypothesis. A built wall of strictly lower peel in `X`'s leave
band would have been built against `X`'s own pending leave charge; and no erased cell is
`X`'s (the band's slices live two rows above `X`'s level). -/
theorem PeelSound.leave {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ σ' : State} {X : Finset Pos} {ℓ : ℤ}
    {dX : ℕ}
    (hPS : PeelSound Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (hXlev : ∀ q ∈ X, q.y = ℓ)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hσ' : σ'.built = σ.built ∪ X) :
    ∀ q ∈ erasedUpTo Ext schematic slices (ℓ + 1) dX, q ∉ σ'.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rw [hσ', Finset.mem_union] at hb
  rcases hb with hb | hb
  · rcases hatomic.2 S' hS's with hrem | hfull
    · exact hatomic.1 S' hrem q hqS' hb
    · refine absurd (hPS S' hS's hfull (ℓ + 1) p' (Or.inl hpeel') X hXr dX
        (Or.inr ⟨?_, hdX⟩)) (by omega)
      intro r hr
      have := hXlev r hr
      omega
  · have hSX : S' ≠ X := by
      rintro rfl
      obtain ⟨⟨c, c', -, -, s, hsX, -, hsy⟩, -⟩ := hpeel'
      have := hXlev s hsX
      omega
    exact Finset.disjoint_left.mp (hdisj.forall hS's hXs hSX) hqS' hb

theorem PeelSound.toE {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State}
    (hPS : PeelSound Ext schematic slices remaining σ) :
    PeelSoundE Ext schematic slices remaining σ :=
  fun W hWs hWb y r hrank U hU d hch => Or.inl (hPS W hWs hWb y r hrank U hU d hch)

/-- The excused invariant is maintained by servicing any excused-eligible slice. -/
theorem PeelSoundE.service {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State} {T : Finset Pos}
    (hPS : PeelSoundE Ext schematic slices remaining σ)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hTs : T ∈ slices)
    (helig : PeelEligibleE Ext schematic slices remaining T)
    (hσ' : σ'.built = σ.built ∪ T)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hTnot : T ∉ remaining') :
    PeelSoundE Ext schematic slices remaining' σ' := by
  intro W hWs hWb y r hrank U hU d hcharge
  by_cases hWT : W = T
  · subst hWT
    exact helig y r hrank U (hsub U hU) (fun h => hTnot (h ▸ hU)) d hcharge
  · have hWbσ : ∀ q ∈ W, q ∈ σ.built := by
      intro q hq
      have hb := hWb q hq
      rw [hσ', Finset.mem_union] at hb
      rcases hb with h | h
      · exact h
      · exact absurd h (Finset.disjoint_left.mp (hdisj.forall hWs hTs hWT) hq)
    exact hPS W hWs hWbσ y r hrank U (hsub U hU) d hcharge

/-- **Reach sufficiency survives the excuse unweakened**: an excused slice is only
leave-ranked in the disputed band — its body sits at the baseline — while the erased set
consists of body-ranked slices, so the pardon never touches an entry corridor. -/
theorem PeelSoundE.reach {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {y : ℤ} {d : ℕ}
    (hPS : PeelSoundE Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = y)
    (hpT : HasPeel Ext schematic slices y T d) :
    ∀ q ∈ erasedUpTo Ext schematic slices y d, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rcases hatomic.2 S' hS's with hrem | hfull
  · exact hatomic.1 S' hrem q hqS' hb
  · rcases hPS S' hS's hfull y p' (Or.inl hpeel') T hTr d (Or.inl ⟨hTlev, hpT⟩) with
      h | hexc
    · omega
    · obtain ⟨⟨c, c', -, -, s, hsS', -, hsy⟩, -⟩ := hpeel'
      have := hexc.1 s hsS'
      omega

/-- **Leave sufficiency survives the excuse unweakened**: leave charges are never
pardoned — the excuse covers a dependent's reach charge one level up, and the leaving
slice sits at the band's baseline, not its feet row. -/
theorem PeelSoundE.leave {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ σ' : State} {X : Finset Pos} {ℓ : ℤ}
    {dX : ℕ}
    (hPS : PeelSoundE Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hXs : X ∈ slices) (hXr : X ∈ remaining) (hXne : X.Nonempty)
    (hXlev : ∀ q ∈ X, q.y = ℓ)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hσ' : σ'.built = σ.built ∪ X) :
    ∀ q ∈ erasedUpTo Ext schematic slices (ℓ + 1) dX, q ∉ σ'.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rw [hσ', Finset.mem_union] at hb
  rcases hb with hb | hb
  · rcases hatomic.2 S' hS's with hrem | hfull
    · exact hatomic.1 S' hrem q hqS' hb
    · have hch : Charges Ext schematic slices (ℓ + 1) X dX := by
        refine Or.inr ⟨?_, hdX⟩
        intro r hr
        have := hXlev r hr
        omega
      rcases hPS S' hS's hfull (ℓ + 1) p' (Or.inl hpeel') X hXr dX hch with h | hexc
      · omega
      · obtain ⟨x, hx⟩ := hXne
        have h1 := hexc.2.1 x hx
        have h2 := hXlev x hx
        omega
  · have hSX : S' ≠ X := by
      rintro rfl
      obtain ⟨⟨c, c', -, -, s, hsX, -, hsy⟩, -⟩ := hpeel'
      have := hXlev s hsX
      omega
    exact Finset.disjoint_left.mp (hdisj.forall hS's hXs hSX) hqS' hb

/-- Upper-approach sufficiency, excused form — same structure as `PeelSoundE.leave`,
for a still-pending slice's escape-plane rank. -/
theorem PeelSoundE.reach_above {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {yT : ℤ} {dT : ℕ}
    (hPS : PeelSoundE Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hTr : T ∈ remaining) (hTne : T.Nonempty) (hTlev : ∀ q ∈ T, q.y = yT)
    (hdT : HasLeaveRank Ext schematic slices (yT + 1) T dT) :
    ∀ q ∈ erasedUpTo Ext schematic slices (yT + 1) dT, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rcases hatomic.2 S' hS's with hrem | hfull
  · exact hatomic.1 S' hrem q hqS' hb
  · have hch : Charges Ext schematic slices (yT + 1) T dT := by
      refine Or.inr ⟨?_, hdT⟩
      intro r hr
      have := hTlev r hr
      omega
    rcases hPS S' hS's hfull (yT + 1) p' (Or.inl hpeel') T hTr dT hch with h | hexc
    · omega
    · obtain ⟨x, hx⟩ := hTne
      have h1 := hexc.2.1 x hx
      have h2 := hTlev x hx
      omega

/-- The body invariant is maintained by servicing any body-eligible slice. -/
theorem PeelSoundB.service {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State} {T : Finset Pos}
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hTs : T ∈ slices)
    (helig : PeelEligibleB Ext schematic slices remaining T)
    (hσ' : σ'.built = σ.built ∪ T)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hTnot : T ∉ remaining') :
    PeelSoundB Ext schematic slices remaining' σ' := by
  intro W hWs hWb y r hrank U hU d hcharge
  by_cases hWT : W = T
  · subst hWT
    exact helig y r hrank U (hsub U hU) (fun h => hTnot (h ▸ hU)) d hcharge
  · have hWbσ : ∀ q ∈ W, q ∈ σ.built := by
      intro q hq
      have hb := hWb q hq
      rw [hσ', Finset.mem_union] at hb
      rcases hb with h | h
      · exact h
      · exact absurd h (Finset.disjoint_left.mp (hdisj.forall hWs hTs hWT) hq)
    exact hPS W hWs hWbσ y r hrank U (hsub U hU) d hcharge

/-- Reach sufficiency from the body invariant alone. -/
theorem PeelSoundB.reach {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {y : ℤ} {d : ℕ}
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = y)
    (hpT : HasPeel Ext schematic slices y T d) :
    ∀ q ∈ erasedUpTo Ext schematic slices y d, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rcases hatomic.2 S' hS's with hrem | hfull
  · exact hatomic.1 S' hrem q hqS' hb
  · exact absurd (hPS S' hS's hfull y p' hpeel' T hTr d (Or.inl ⟨hTlev, hpT⟩)) (by omega)

/-- Leave sufficiency from the body invariant alone. -/
theorem PeelSoundB.leave {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ σ' : State} {X : Finset Pos} {ℓ : ℤ}
    {dX : ℕ}
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (hXlev : ∀ q ∈ X, q.y = ℓ)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hσ' : σ'.built = σ.built ∪ X) :
    ∀ q ∈ erasedUpTo Ext schematic slices (ℓ + 1) dX, q ∉ σ'.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rw [hσ', Finset.mem_union] at hb
  rcases hb with hb | hb
  · rcases hatomic.2 S' hS's with hrem | hfull
    · exact hatomic.1 S' hrem q hqS' hb
    · refine absurd (hPS S' hS's hfull (ℓ + 1) p' hpeel' X hXr dX
        (Or.inr ⟨?_, hdX⟩)) (by omega)
      intro r hr
      have := hXlev r hr
      omega
  · have hSX : S' ≠ X := by
      rintro rfl
      obtain ⟨⟨c, c', -, -, s, hsX, -, hsy⟩, -⟩ := hpeel'
      have := hXlev s hsX
      omega
    exact Finset.disjoint_left.mp (hdisj.forall hS's hXs hSX) hqS' hb

/-- Upper-approach sufficiency from the body invariant alone. -/
theorem PeelSoundB.reach_above {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {yT : ℤ} {dT : ℕ}
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = yT)
    (hdT : HasLeaveRank Ext schematic slices (yT + 1) T dT) :
    ∀ q ∈ erasedUpTo Ext schematic slices (yT + 1) dT, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rcases hatomic.2 S' hS's with hrem | hfull
  · exact hatomic.1 S' hrem q hqS' hb
  · refine absurd (hPS S' hS's hfull (yT + 1) p' hpeel' T hTr dT
      (Or.inr ⟨?_, hdT⟩)) (by omega)
    intro r hr
    have := hTlev r hr
    omega

/-- **The ledger menu never shrinks.** Once a pending slice is gates-complete and
body-eligible, it stays so as other work completes: placements only grow `built`, and
completing other slices only removes chargers from `remaining`. This is what licenses
the span-wide reading of an interleaved trace (a slice begun, others completing
meanwhile, the slice finished later): the conformance checker asserts the ledger menu
once, at the slice's first placement, and monotonicity carries it to every later state
of the span. The one designed exception is the reservation — another slice's
completion can hand a dangerous ring's last unbuilt gates to a begun slice (`Frozen`
exists for exactly this hand-off) — so the reserve rule alone is rechecked across the
span; the positional fields (`below`, the guard, the entry) are decision-time facts
and belong to the first placement by construction. -/
theorem menu_mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {built built' : Finset Pos}
    {T : Finset Pos}
    (hb : built ⊆ built') (hr : ∀ U ∈ remaining', U ∈ remaining)
    (hg : Gates schematic built T)
    (he : PeelEligibleB Ext schematic slices remaining T) :
    Gates schematic built' T ∧ PeelEligibleB Ext schematic slices remaining' T :=
  ⟨Gates.of_box fun b hbT q hq hgb => hb (hg.1 b hbT q hq hgb),
   fun y r hp U hU hUT d hch => he y r hp U (hr U hU) hUT d hch⟩

/-! ## The span linearization: an interleaved replay certifies its completion order

The plan validator's traces interleave slices — a slice begins, others finish, it
finishes later — while the model is slice-atomic. The honest reading of such a run is
a *span* audit: the full menu at each slice's first placement, the reservation
rechecked after every completion inside an open span. What that audit certifies is the
completion order: `menu_mono` carries gates and eligibility from a span's begin to its
finish, and — because begins do not move the slice-atomic state — the reservation at a
slice's finish is verbatim the one asserted at the last preceding completion (or at
its own begin, if none intervened). The positional fields of `Conforming` are facts of
the player's true position at the decision instant and are not transported; they are
checked at the begin and classified separately (PLAN §13's Δ3). -/

/-- One event of a span replay: a slice begins (its first block is placed) or finishes
(its last block lands and its cells join the built set). -/
inductive SpanEv where
  | begin (T : Finset Pos)
  | finish (T : Finset Pos)
deriving DecidableEq

/-- The slices finished in a replay prefix, in order. -/
def finishedOf (evs : List SpanEv) : List (Finset Pos) :=
  evs.filterMap fun e => match e with
    | .finish T => some T
    | .begin _ => none

/-- The built set of a replay prefix: everything finished so far. -/
def builtOf (evs : List SpanEv) : Finset Pos :=
  (finishedOf evs).foldr (· ∪ ·) ∅

/-- The pending slices of a replay prefix. -/
def remOf (slices : List (Finset Pos)) (evs : List SpanEv) : List (Finset Pos) :=
  slices.filter fun S => decide (S ∉ finishedOf evs)

@[simp] theorem finishedOf_nil : finishedOf [] = [] := rfl

@[simp] theorem finishedOf_cons_begin (T : Finset Pos) (l : List SpanEv) :
    finishedOf (SpanEv.begin T :: l) = finishedOf l := by
  simp [finishedOf]

@[simp] theorem finishedOf_cons_finish (T : Finset Pos) (l : List SpanEv) :
    finishedOf (SpanEv.finish T :: l) = T :: finishedOf l := by
  simp [finishedOf]

@[simp] theorem finishedOf_append (a b : List SpanEv) :
    finishedOf (a ++ b) = finishedOf a ++ finishedOf b :=
  List.filterMap_append

theorem mem_builtOf {evs : List SpanEv} {q : Pos} :
    q ∈ builtOf evs ↔ ∃ S ∈ finishedOf evs, q ∈ S := by
  unfold builtOf
  induction finishedOf evs with
  | nil => simp
  | cons S l ih => simp [ih]

theorem mem_remOf {slices : List (Finset Pos)} {evs : List SpanEv} {S : Finset Pos} :
    S ∈ remOf slices evs ↔ S ∈ slices ∧ S ∉ finishedOf evs := by
  simp [remOf]

/-- States are a function of the finished list alone: begins never move them. -/
theorem builtOf_congr {a b : List SpanEv} (h : finishedOf a = finishedOf b) :
    builtOf a = builtOf b := by
  unfold builtOf
  rw [h]

theorem remOf_congr {slices : List (Finset Pos)} {a b : List SpanEv}
    (h : finishedOf a = finishedOf b) : remOf slices a = remOf slices b := by
  unfold remOf
  rw [h]

theorem builtOf_prefix {a b : List SpanEv} : builtOf a ⊆ builtOf (a ++ b) := by
  intro q hq
  rw [mem_builtOf] at hq ⊢
  obtain ⟨S, hS, hqS⟩ := hq
  exact ⟨S, by rw [finishedOf_append]; exact List.mem_append_left _ hS, hqS⟩

theorem remOf_prefix {slices : List (Finset Pos)} {a b : List SpanEv} :
    ∀ S ∈ remOf slices (a ++ b), S ∈ remOf slices a := by
  intro S hS
  rw [mem_remOf] at hS ⊢
  exact ⟨hS.1, fun h => hS.2 (by
    rw [finishedOf_append]
    exact List.mem_append_left _ h)⟩

/-- A conforming choice is in particular a ledger step: `LedgerStep` is the
state-projected half of the bundle. -/
theorem Conforming.ledger {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {bT : Pos}
    {sh : Shape} (hc : Conforming Ext schematic slices remaining σ T bT sh) :
    LedgerStep Ext schematic slices remaining σ.built T :=
  ⟨hc.mem, hc.gates, hc.elig, hc.reserve⟩

/-- Every event list is finish-free or splits at its last finish. -/
theorem exists_last_finish (l : List SpanEv) :
    finishedOf l = [] ∨
    ∃ mid X tail, l = mid ++ SpanEv.finish X :: tail ∧ finishedOf tail = [] := by
  induction l with
  | nil => exact Or.inl rfl
  | cons e l ih =>
    rcases ih with h | ⟨mid, X, tail, rfl, htail⟩
    · cases e with
      | begin T => exact Or.inl (by simpa [finishedOf] using h)
      | finish T => exact Or.inr ⟨[], T, l, rfl, h⟩
    · exact Or.inr ⟨e :: mid, X, tail, rfl, htail⟩

/-- **The span linearization.** If a replay asserts the full ledger menu at every
slice's begin, and re-asserts the reservation for every open span after every finish,
then every slice satisfies the full ledger menu at its own finish — the completion
order is a ledger-conforming sequence. Gates and eligibility ride `menu_mono` from the
begin; the reservation is verbatim the last recheck (or the begin itself), because
begins do not move the slice-atomic state. -/
theorem span_linearize {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {evs : List SpanEv}
    (hbegin : ∀ pre T post, evs = pre ++ SpanEv.begin T :: post →
      LedgerStep Ext schematic slices (remOf slices pre) (builtOf pre) T)
    (hrecheck : ∀ pre X post T, evs = pre ++ SpanEv.finish X :: post →
      SpanEv.begin T ∈ pre → T ∉ finishedOf (pre ++ [SpanEv.finish X]) →
      ReserveFor Ext schematic slices (remOf slices (pre ++ [SpanEv.finish X]))
        (builtOf (pre ++ [SpanEv.finish X])) T) :
    ∀ pre T post, evs = pre ++ SpanEv.finish T :: post →
      SpanEv.begin T ∈ pre → T ∉ finishedOf pre →
      LedgerStep Ext schematic slices (remOf slices pre) (builtOf pre) T := by
  intro pre T post hsplit hbT hTnf
  obtain ⟨pre₀, post₀, rfl⟩ := List.append_of_mem hbT
  have hb := hbegin pre₀ T (post₀ ++ SpanEv.finish T :: post)
    (by rw [hsplit]; simp)
  rcases exists_last_finish post₀ with hnf | ⟨mid, X, tail, rfl, htail⟩
  · -- no finish since the begin: the state is unchanged, the begin's bundle stands
    have hfin : finishedOf (pre₀ ++ SpanEv.begin T :: post₀) = finishedOf pre₀ := by
      simp [hnf]
    rw [builtOf_congr hfin, remOf_congr hfin]
    exact hb
  · -- finishes intervened: gates/elig ride menu_mono; the reserve is the last recheck
    have hmono := menu_mono (built' := builtOf (pre₀ ++ SpanEv.begin T ::
        (mid ++ SpanEv.finish X :: tail)))
      (remaining' := remOf slices (pre₀ ++ SpanEv.begin T :: (mid ++ SpanEv.finish X :: tail)))
      (builtOf_prefix (a := pre₀) (b := SpanEv.begin T :: (mid ++ SpanEv.finish X :: tail)))
      (remOf_prefix (a := pre₀) (b := SpanEv.begin T :: (mid ++ SpanEv.finish X :: tail)))
      hb.gates hb.elig
    have hfin : finishedOf ((pre₀ ++ SpanEv.begin T :: mid) ++ [SpanEv.finish X]) =
        finishedOf (pre₀ ++ SpanEv.begin T :: (mid ++ SpanEv.finish X :: tail)) := by
      simp [htail]
    have hres := hrecheck (pre₀ ++ SpanEv.begin T :: mid) X (tail ++ SpanEv.finish T :: post) T
      (by rw [hsplit]; simp)
      (by simp)
      (by rw [hfin]; exact hTnf)
    rw [builtOf_congr hfin, remOf_congr hfin] at hres
    refine ⟨?_, hmono.1, hmono.2, hres⟩
    rw [mem_remOf]
    exact ⟨(mem_remOf.mp hb.mem).1, hTnf⟩

/-- Ranks are unique: the first-touch round is a function of the slice and band. -/
theorem HasPeel.unique {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {S : Finset Pos} {p p' : ℕ}
    (h1 : HasPeel Ext schematic slices y S p) (h2 : HasPeel Ext schematic slices y S p') :
    p = p' := by
  rcases lt_trichotomy p p' with h | h | h
  · exact absurd h1.1 (h2.2 p h)
  · exact h
  · exact absurd h2.1 (h1.2 p' h)

/-- Leave ranks are unique: the first touch round is a function of the slice and band. -/
theorem HasLeaveRank.unique {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {X : Finset Pos} {d d' : ℕ}
    (h1 : HasLeaveRank Ext schematic slices y X d)
    (h2 : HasLeaveRank Ext schematic slices y X d') : d = d' := by
  rcases lt_trichotomy d d' with h | h | h
  · exact absurd h1.1 (h2.2 d h)
  · exact h
  · exact absurd h2.1 (h1.2 d' h)

/-- A maximal-measure element satisfying `P`, given any element satisfying `P`. -/
theorem exists_max_measure {P : Finset Pos → Prop} (f : Finset Pos → ℕ) :
    ∀ (l : List (Finset Pos)), (∃ x ∈ l, P x) →
      ∃ m ∈ l, P m ∧ ∀ a ∈ l, P a → f a ≤ f m := by
  intro l
  induction l with
  | nil =>
    rintro ⟨x, hx, -⟩
    cases hx
  | cons x xs ih =>
    rintro ⟨y, hy, hPy⟩
    by_cases hex : ∃ a ∈ xs, P a
    · obtain ⟨m, hm, hPm, hmax⟩ := ih hex
      by_cases hPx : P x
      · by_cases hle : f x ≤ f m
        · refine ⟨m, List.mem_cons_of_mem x hm, hPm, ?_⟩
          intro a ha hPa
          rcases List.mem_cons.mp ha with rfl | ha
          · exact hle
          · exact hmax a ha hPa
        · refine ⟨x, List.mem_cons.mpr (Or.inl rfl), hPx, ?_⟩
          intro a ha hPa
          rcases List.mem_cons.mp ha with rfl | ha
          · exact le_refl _
          · exact (hmax a ha hPa).trans (le_of_not_ge hle)
      · refine ⟨m, List.mem_cons_of_mem x hm, hPm, ?_⟩
        intro a ha hPa
        rcases List.mem_cons.mp ha with rfl | ha
        · exact absurd hPa hPx
        · exact hmax a ha hPa
    · rcases List.mem_cons.mp hy with rfl | hy'
      · refine ⟨y, List.mem_cons.mpr (Or.inl rfl), hPy, ?_⟩
        intro a ha hPa
        rcases List.mem_cons.mp ha with rfl | ha
        · exact le_refl _
        · exact absurd ⟨a, ha, hPa⟩ hex
      · exact absurd ⟨y, hy', hPy⟩ hex

/-- **Progress: a serviceable slice always exists, no excuse needed.** Take the pending
slices of minimal level and among them one of maximal reach rank. Its gates are complete
(an unbuilt gate cell would live in a pending slice strictly below the minimum), and it
is body-eligible: a reach charge against it shares its band and level, so the max-rank
choice caps it; every other charge comes from strictly below the minimum. The witness's
level minimality is exposed — an existence fact for downstream witness selection, never
an ordering imposed on the strategy. -/
theorem peel_progress {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State}
    (hne : remaining ≠ [])
    (hgoodne : ∀ S ∈ remaining, S.Nonempty)
    (hlev : ∀ S ∈ remaining, ∀ q ∈ S, q.y = lvl S)
    (hcover : ∀ q ∈ schematic, q ∉ σ.built → ∃ T ∈ remaining, q ∈ T)
    (hrk : ∀ S ∈ remaining, ∃ d, HasPeel Ext schematic slices (lvl S) S d) :
    ∃ T ∈ remaining, Gates schematic σ.built T ∧
      PeelEligibleB Ext schematic slices remaining T ∧
      ∀ S ∈ remaining, lvl T ≤ lvl S := by
  classical
  have hrk' : ∀ S, ∃ d, S ∈ remaining → HasPeel Ext schematic slices (lvl S) S d := by
    intro S
    by_cases hS : S ∈ remaining
    · obtain ⟨d, hd⟩ := hrk S hS
      exact ⟨d, fun _ => hd⟩
    · exact ⟨0, fun h => absurd h hS⟩
  choose f hfP using hrk'
  obtain ⟨M, hM, hMmin⟩ := exists_min_lvl remaining hne
  obtain ⟨T, hTr, hTlvl, hTmax⟩ :=
    exists_max_measure (P := fun S => lvl S = lvl M) f remaining ⟨M, hM, rfl⟩
  refine ⟨T, hTr, ?_, ?_, fun S hS => hTlvl ▸ hMmin S hS⟩
  · apply Gates.of_box
    intro b hb q hq hgb
    by_contra hqb
    obtain ⟨U, hU, hqU⟩ := hcover q hq hqb
    have h1 := gateBox_strictly_below hgb
    have h2 := hlev T hTr b hb
    have h3 := hlev U hU q hqU
    have h4 := hMmin U hU
    omega
  · intro y r hrank U hU hUne d hch
    obtain ⟨c, c', -, -, s, hsT, -, hsy⟩ := hrank.1
    have hslev := hlev T hTr s hsT
    obtain ⟨u, hu⟩ := hgoodne U hU
    have h4 := hMmin U hU
    rcases hch with ⟨hUlev, hUpeel⟩ | ⟨hUlev, hUleave⟩
    · have h5 : y = lvl U := by
        rw [← hUlev u hu]
        exact hlev U hU u hu
      rcases hsy with h6 | h6
      · have h7 : lvl U = lvl M := by omega
        have hd : d = f U := HasPeel.unique (h5 ▸ hUpeel) (hfP U hU)
        have h8 : y = lvl T := by omega
        have hr : r = f T := HasPeel.unique (h8 ▸ hrank) (hfP T hTr)
        rw [hd, hr]
        exact hTmax U hU h7
      · omega
    · have h5 : y - 1 = lvl U := by
        rw [← hUlev u hu]
        exact hlev U hU u hu
      rcases hsy with h6 | h6 <;> omega

/-- **The scheduler's step, end to end.** In a peel-sound atomic state, service any
peel-eligible slice `X`: at the instant it completes, for every still-pending slice `T`
whose level is at or below the landing feet, the player walks from atop `X` to a contact
cell of `T` — out along `X`'s escape rank (its shallower walls unbuilt by pre-service
soundness), down and around the exterior, in along `T`'s reach rank (its shallower
band-mates unbuilt by the preserved invariant). Every discipline hypothesis of the
maneuver is discharged by the body invariant itself. -/
theorem peel_return {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State}
    {X T : Finset Pos} {ℓ yT : ℤ} {dX dT : ℕ} {b : Pos}
    (hGS : GateSound schematic σ) (hGS' : GateSound schematic σ')
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hrs : ∀ S ∈ remaining, S ∈ slices)
    (hPS : PeelSound Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (helig : PeelEligible Ext schematic slices remaining X)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ) (h0 : 0 ≤ ℓ)
    (hconn : SliceConn X) (hb : b ∈ X)
    (hσ' : σ'.built = σ.built ∪ X)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hXnot : X ∉ remaining')
    (hcov : ∀ S ∈ remaining, S = X ∨ S ∈ remaining')
    (hTr : T ∈ remaining')
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT) (h0T : 0 ≤ yT)
    (hpT : HasPeel Ext schematic slices yT T dT)
    (he : yT ≤ ℓ + 1) :
    ∃ q ∈ T, Walk Ext σ' b.up (colPos q.col yT) := by
  have hXun : ∀ q ∈ X, q ∉ σ.built := hatomic.1 X hXr
  have hPS' : PeelSound Ext schematic slices remaining' σ' :=
    hPS.service hdisj hXs helig hσ' hsub hXnot
  have hatomic' : Atomic slices remaining' σ' := by
    constructor
    · intro U hU q hq
      have hUX : U ≠ X := fun h => hXnot (h ▸ hU)
      rw [hσ', Finset.mem_union]
      rintro (hbq | hbq)
      · exact hatomic.1 U (hsub U hU) q hq hbq
      · exact Finset.disjoint_left.mp (hdisj.forall (hrs U (hsub U hU)) hXs hUX) hq hbq
    · intro S hSs
      rcases hatomic.2 S hSs with hrem | hfull
      · rcases hcov S hrem with rfl | h
        · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_right _ hq
        · exact Or.inl h
      · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_left _ (hfull q hq)
  have hTun' : ∀ q ∈ T, q ∉ σ'.built := hatomic'.1 T hTr
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    intro r hr
    rcases Finset.mem_union.mp hr with h | h
    · exact hbuilt h
    · exact hXsub r h
  have hlowT := hPS'.reach hatomic' hTr hTlev hpT
  obtain ⟨qT, hqT, hescT⟩ := peel_enter hGS' hbuilt' hext h0T hTsub hTlev hTun' hpT hlowT
  have hE := hPS.leave hatomic hdisj hXs hXr hXlev hdX hσ'
  exact ⟨qT, hqT, return_maneuver hGS hbuilt hext h0 hXsub hXlev hXun hconn hσ' hb
    hE hdX.1 hescT he⟩

/-- Forget the justifications. -/
theorem WalkRun.toRun {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ σ' : State} {es : List Event} (h : WalkRun Ext schematic I σ es σ') :
    Run schematic I σ es σ' := by
  induction h with
  | nil h => exact .nil h
  | cons h hstep _ _ ih => exact .cons h hstep ih

theorem WalkRun.append {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ σ' σ'' : State} {l₁ l₂ : List Event} (h₁ : WalkRun Ext schematic I σ l₁ σ') :
    WalkRun Ext schematic I σ' l₂ σ'' → WalkRun Ext schematic I σ (l₁ ++ l₂) σ'' := by
  induction h₁ with
  | nil _ => exact fun h₂ => h₂
  | cons h hs hj _ ih => exact fun h₂ => .cons h hs hj (ih h₂)

theorem WalkRun.last_inv {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ σ' : State} {l : List Event} (h : WalkRun Ext schematic I σ l σ') : I σ' := by
  induction h with
  | nil h => exact h
  | cons _ _ _ _ ih => exact ih

/-- A returnManeuver-free run is trivially walk-justified. -/
theorem WalkRun.of_run_no_returnManeuver {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {I : State → Prop} {σ σ' : State} {es : List Event}
    (hr : Run schematic I σ es σ') :
    (∀ t, Event.returnManeuver t ∉ es) → WalkRun Ext schematic I σ es σ' := by
  induction hr with
  | nil h => exact fun _ => .nil h
  | @cons σ₀ σ₁ σ₂ e es' h hstep _ ih =>
    intro hnone
    refine .cons h hstep ?_ (ih fun t ht => hnone t (List.mem_cons_of_mem _ ht))
    cases e with
    | returnManeuver t => exact absurd List.mem_cons_self (hnone t)
    | climb t => trivial
    | scaffold => trivial
    | unscaffold c => trivial
    | placeSlice S b => trivial
    | placeBlock b => trivial

/-- Lift a run whose head is its only returnManeuver, given a maneuver justifying it. -/
theorem WalkRun.of_head_walk {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {I : State → Prop} {σ σ'' : State} {t : Pos} {es : List Event}
    (hr : Run schematic I σ (.returnManeuver t :: es) σ'')
    (hw : Maneuver Ext σ σ.feet t)
    (hnone : ∀ t', Event.returnManeuver t' ∉ es) :
    WalkRun Ext schematic I σ (.returnManeuver t :: es) σ'' := by
  cases hr with
  | cons h hstep hrest => exact .cons h hstep hw (WalkRun.of_run_no_returnManeuver hrest hnone)

/-- **Every fitting shape is executable behind a walk**: `ShapeFits.execute` with its
entry returnManeuver justified by a walk to the support top. The scaffold jumps and the
placement move the feet by their own physics; the only travel is the walk. -/
theorem ShapeFits.executeWalk {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {S : Finset Pos} {b : Pos} {sh : Shape} {L : ℤ} (hfit : ShapeFits schematic σ b sh)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hS : S ⊆ schematic) (hb : b ∈ S) (hbL : b.y = L)
    (hlevel : ∀ p ∈ S, p.y = L)
    (hair : ∀ p ∈ S, ¬ σ.solid p)
    (hgates : ∀ p ∈ S, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hI : Inv schematic σ)
    (hdesc : (sh.support b).y < σ.feet.y)
    (hwalk : Maneuver Ext σ σ.feet ((sh.support b).up)) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = σ.built ∪ S ∧ σ'.feet = b.up ∧
      σ'.scaf = σ.scaf := by
  obtain ⟨es, σ', hrun, h1, h2, h3, es₀, hes, hnone⟩ :=
    hfit.execute habove hS hb hbL hlevel hair hgates hcgate hI hdesc
  subst hes
  exact ⟨_, σ', WalkRun.of_head_walk hrun hwalk hnone, h1, h2, h3⟩

/-! ## The block-granular refinement: an atomic slice place, cell by cell

The tower schedules whole slices; the honest execution places one block at a time. A
served slice fills from its entry block outward: each further cell is placed from a
perch atop an already-placed neighbour, the perch's headroom supplied by the *still
unbuilt* target's own sky box, and the player repositions atop the (fiat-floored) slice
top by `walk_atop`. `blocky` marks a run free of atomic `place`; `executeBlocks` shares
`executeWalk`'s exact conclusion (plus `blocky`), so it swaps into `WalkSched.service`
untouched. -/

/-- The head cell above a level-`ℓ` block is its `up`. -/
theorem colPos_up_of_lev {p : Pos} {ℓ : ℤ} (h : p.y = ℓ) : colPos p.col (ℓ + 1) = p.up := by
  subst h; rfl

/-- The second cell above a level-`ℓ` block is its `up.up`. -/
theorem colPos_upup_of_lev {p : Pos} {ℓ : ℤ} (h : p.y = ℓ) :
    colPos p.col (ℓ + 1 + 1) = p.up.up := by
  subst h; rfl

/-- **A connected set's built prefix has a frontier edge.** If a connected slice `S` has
a nonempty proper subset `P` (the cells built so far), some `P`-cell has a cardinal
neighbour in `S \ P` — the next cell to place, reached from atop the neighbour. -/
theorem frontier_edge {S P : Finset Pos} (hconn : SliceConn S) (hPS : P ⊆ S)
    {u : Pos} (hu : u ∈ P) {w : Pos} (hwS : w ∈ S) (hwP : w ∉ P) :
    ∃ q ∈ P, ∃ d ∈ dirs, q.side d ∈ S ∧ q.side d ∉ P := by
  by_contra hcon
  have h : ∀ q ∈ P, ∀ d ∈ dirs, q.side d ∈ S → q.side d ∈ P := by
    intro q hq d hd hqd
    by_contra hqdP
    exact hcon ⟨q, hq, d, hd, hqd, hqdP⟩
  have hclosed : ∀ x, Relation.ReflTransGen (sliceAdj S) u x → x ∈ P := by
    intro x hx
    induction hx with
    | refl => exact hu
    | @tail m x' hp hstep ih =>
      obtain ⟨hmem, d, hd, heq⟩ := hstep
      rw [heq]
      exact h m ih d hd (heq ▸ hmem)
  exact hwP (hclosed w (hconn u (hPS hu) w hwS))

/-- **Nothing sits above an all-unbuilt slice.** Before a slice is placed, the two rows
above each of its columns are unbuilt: a built schematic cell there would carry the
slice cell below it in its own gate box, forcing it built — but the slice is entirely
unbuilt. This seeds the fill's open-top invariant, preserved thereafter because the
fill only ever adds cells at the slice's own level. -/
theorem slice_tops_air {schematic : Finset Pos} {σ : State} {S : Finset Pos}
    (hI : Inv schematic σ)
    (hSsub : ∀ p ∈ S, p ∈ schematic) (hSun : ∀ p ∈ S, p ∉ σ.built)
    {q : Pos} (hq : q ∈ S) :
    q.up ∉ σ.built ∧ q.up.up ∉ σ.built := by
  refine ⟨fun hb => ?_, fun hb => ?_⟩
  · exact hSun q hq (hI.gateSound q.up (Or.inl hb) q (hSsub q hq)
      (by simpa using gateBox_down q.up))
  · exact hSun q hq (hI.gateSound q.up.up (Or.inl hb) q (hSsub q hq)
      (by simpa using gateBox_downDown q.up.up))

/-- **Filling a slice, cell by cell.** With a nonempty built prefix of a connected
level-`ℓ` slice `S` (the entry block placed), the player standing atop a built cell,
`S`'s tops clear and its gates met, the remaining cells are placed one at a time — each
from a perch atop a built neighbour, its headroom from the unplaced target's own sky
box — ending atop the entry block `b`. The run is `blocky`, adds exactly `S`, and leaves
the scaffolds untouched. -/
theorem fill_slice {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {S : Finset Pos}
    {ℓ : ℤ} {b : Pos}
    (hSsub : ∀ p ∈ S, p ∈ schematic) (hconn : SliceConn S)
    (hSlev : ∀ p ∈ S, p.y = ℓ) (h0 : 0 ≤ ℓ) (hbS : b ∈ S) :
    ∀ n (σ : State), (S \ σ.built).card = n →
    Inv schematic σ →
    (∀ p ∈ S, p ∉ σ.scaf ∧ p.up ∉ σ.scaf ∧ p.up.up ∉ σ.scaf) →
    (∀ p ∈ S, ∀ r ∈ schematic, gateBox p r → r ∈ σ.built) →
    (∀ q ∈ S, q.up ∉ σ.built ∧ q.up.up ∉ σ.built) →
    b ∈ σ.built → (∃ c ∈ S, σ.feet = c.up ∧ c ∈ σ.built) →
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = σ.built ∪ S ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧ blocky es := by
  intro n
  induction n with
  | zero =>
    intro σ hcard hI hscafS _hgates htops hbσ hfeet
    -- S ⊆ built already: nothing to place, just walk atop back to b
    have hSsub' : S ⊆ σ.built := by
      have : S \ σ.built = ∅ := Finset.card_eq_zero.mp hcard
      intro x hx
      by_contra hxb
      exact absurd (Finset.mem_sdiff.mpr ⟨hx, hxb⟩) (by rw [this]; exact Finset.notMem_empty x)
    obtain ⟨c, hcS, hfe, _hcb⟩ := hfeet
    -- open tops for the whole slice
    have hopen : ∀ q ∈ S, openCol σ (ℓ + 1) q.col := by
      intro q hqS
      refine ⟨by omega, ?_, ?_⟩
      · rw [colPos_up_of_lev (hSlev q hqS)]; exact (htops q hqS).1
      · rw [colPos_upup_of_lev (hSlev q hqS)]; exact (htops q hqS).2
    have hwalk : Walk Ext σ σ.feet b.up := by
      rw [hfe]; exact walk_atop hopen hSlev hcS (hconn c hcS b hbS)
    have hstep : Step schematic σ (.returnManeuver b.up) ⟨σ.built, σ.scaf, b.up⟩ := by
      refine Step.returnManeuver ?_ ?_ ?_ ?_
      · have hb' := hSlev b hbS; have hc' := hSlev c hcS
        rw [hfe]; simp only [Pos.up_y]; omega
      · rintro (h | h | h)
        · have := hSlev b hbS; simp only [Pos.up_y] at h; omega
        · exact (htops b hbS).1 h
        · exact (hscafS b hbS).2.1 h
      · rintro (h | h | h)
        · have := hSlev b hbS; simp only [Pos.up_y] at h; omega
        · exact (htops b hbS).2 h
        · exact (hscafS b hbS).2.2 h
      · exact Or.inr (Or.inl (by rw [Pos.up_down]; exact hbσ))
    refine ⟨[.returnManeuver b.up], ⟨σ.built, σ.scaf, b.up⟩,
      .cons hI hstep (.walk hwalk) (.nil (hI.step hstep)), ?_, rfl, rfl, ?_⟩
    · rw [Finset.union_eq_left.mpr hSsub']
    · exact blocky_cons (fun _ _ => by simp) blocky_nil
  | succ n ih =>
    intro σ hcard hI hscafS hgates htops hbσ hfeet
    -- there is an unbuilt cell of S; find a frontier edge from the built prefix
    have hne : (S \ σ.built).Nonempty := by
      rw [← Finset.card_pos, hcard]; omega
    obtain ⟨w, hw⟩ := hne
    obtain ⟨hwS, hwnb⟩ := Finset.mem_sdiff.mp hw
    have hPS : S ∩ σ.built ⊆ S := Finset.inter_subset_left
    have huP : b ∈ S ∩ σ.built := Finset.mem_inter.mpr ⟨hbS, hbσ⟩
    have hwP : w ∉ S ∩ σ.built := fun h => hwnb (Finset.mem_inter.mp h).2
    obtain ⟨q, hqP, d, hd, hrS, hrP⟩ := frontier_edge hconn hPS huP hwS hwP
    obtain ⟨hqS, hqb⟩ := Finset.mem_inter.mp hqP
    set r := q.side d with hr
    have hrnb : r ∉ σ.built := fun h => hrP (Finset.mem_inter.mpr ⟨hrS, h⟩)
    -- open tops for walking atop S
    have hopen : ∀ p ∈ S, openCol σ (ℓ + 1) p.col := by
      intro p hpS
      refine ⟨by omega, ?_, ?_⟩
      · rw [colPos_up_of_lev (hSlev p hpS)]; exact (htops p hpS).1
      · rw [colPos_upup_of_lev (hSlev p hpS)]; exact (htops p hpS).2
    -- reposition atop q
    obtain ⟨c, hcS, hfe, _hcb⟩ := hfeet
    have hwalkq : Walk Ext σ σ.feet q.up := by
      rw [hfe]; exact walk_atop hopen hSlev hcS (hconn c hcS q hqS)
    have htel : Step schematic σ (.returnManeuver q.up) ⟨σ.built, σ.scaf, q.up⟩ := by
      refine Step.returnManeuver ?_ ?_ ?_ ?_
      · have hq' := hSlev q hqS; have hc' := hSlev c hcS
        rw [hfe]; simp only [Pos.up_y]; omega
      · rintro (h | h | h)
        · have := hSlev q hqS; simp only [Pos.up_y] at h; omega
        · exact (htops q hqS).1 h
        · exact (hscafS q hqS).2.1 h
      · rintro (h | h | h)
        · have := hSlev q hqS; simp only [Pos.up_y] at h; omega
        · exact (htops q hqS).2 h
        · exact (hscafS q hqS).2.2 h
      · exact Or.inr (Or.inl (by rw [Pos.up_down]; exact hqb))
    set σ1 : State := ⟨σ.built, σ.scaf, q.up⟩ with hσ1
    have hI1 : Inv schematic σ1 := hI.step htel
    -- place r from the perch atop q (feet = q.up, and q = r.side d' for the reverse d')
    obtain ⟨d', hd', hrev⟩ := dirs_neg hd
    have hrq : r.side d' = q := by rw [hr]; exact hrev q
    have hstance : σ1.feet = (r.side d').up := by change q.up = (r.side d').up; rw [hrq]
    have hplace : Step schematic σ1 (.placeBlock r)
        ⟨insert r σ1.built, σ1.scaf, r.up⟩ := by
      refine Step.placeBlock (hSsub r hrS) ?_ (Or.inr ⟨d', hd', hstance⟩) ?_ ?_ ?_
      · show ¬ σ1.solid r
        rw [hσ1]; rintro (h | h | h)
        · have := hSlev r hrS; omega
        · exact hrnb h
        · exact (hscafS r hrS).1 h
      · show σ1.solid σ1.feet.down
        rw [hstance, Pos.up_down, hrq, hσ1]
        exact Or.inr (Or.inl hqb)
      · show ¬ σ1.solid σ1.feet.up
        rw [hstance]
        have hqu : (r.side d').up = q.up := by rw [hrq]
        rw [hqu, hσ1]; rintro (h | h | h)
        · have := hSlev q hqS; simp only [Pos.up_y] at h; omega
        · exact (htops q hqS).2 h
        · exact (hscafS q hqS).2.2 h
      · intro rr hrr hgr
        exact hgates r hrS rr hrr hgr
    set σ2 : State := ⟨insert r σ1.built, σ1.scaf, r.up⟩ with hσ2
    have hI2 : Inv schematic σ2 := hI1.step hplace
    -- recurse
    have hcard2 : (S \ σ2.built).card = n := by
      have hb2 : σ2.built = insert r σ.built := by rw [hσ2, hσ1]
      have hrsd : r ∈ S \ σ.built := Finset.mem_sdiff.mpr ⟨hrS, hrnb⟩
      have hsd : S \ insert r σ.built = (S \ σ.built).erase r := by
        ext x
        simp only [Finset.mem_sdiff, Finset.mem_erase, Finset.mem_insert, not_or]
        tauto
      rw [hb2, hsd, Finset.card_erase_of_mem hrsd]
      omega
    have hscafS2 : ∀ p ∈ S, p ∉ σ2.scaf ∧ p.up ∉ σ2.scaf ∧ p.up.up ∉ σ2.scaf :=
      fun p hp => hscafS p hp
    have hgates2 : ∀ p ∈ S, ∀ rr ∈ schematic, gateBox p rr → rr ∈ σ2.built := by
      intro p hpS rr hrr hgr
      rw [hσ2, hσ1]; exact Finset.mem_insert_of_mem (hgates p hpS rr hrr hgr)
    have htops2 : ∀ p ∈ S, p.up ∉ σ2.built ∧ p.up.up ∉ σ2.built := by
      intro p hpS
      rw [hσ2, hσ1]
      refine ⟨fun h => ?_, fun h => ?_⟩
      · rcases Finset.mem_insert.mp h with he | h
        · have hpy := hSlev p hpS; have hpr := hSlev r hrS
          rw [← he] at hpr; simp only [Pos.up_y] at hpr; omega
        · exact (htops p hpS).1 h
      · rcases Finset.mem_insert.mp h with he | h
        · have hpy := hSlev p hpS; have hpr := hSlev r hrS
          rw [← he] at hpr; simp only [Pos.up_y] at hpr; omega
        · exact (htops p hpS).2 h
    have hbσ2 : b ∈ σ2.built := by rw [hσ2, hσ1]; exact Finset.mem_insert_of_mem hbσ
    have hfeet2 : ∃ c ∈ S, σ2.feet = c.up ∧ c ∈ σ2.built :=
      ⟨r, hrS, by rw [hσ2], by rw [hσ2, hσ1]; exact Finset.mem_insert_self r σ.built⟩
    obtain ⟨es, σ', hrun, hb', hf', hs', hbl'⟩ :=
      ih σ2 hcard2 hI2 hscafS2 hgates2 htops2 hbσ2 hfeet2
    -- assemble: returnManeuver atop q, placeBlock r, then the recursive fill
    refine ⟨.returnManeuver q.up :: .placeBlock r :: es, σ',
      .cons hI htel (.walk hwalkq)
        (.cons hI1 hplace trivial hrun), ?_, hf', ?_, ?_⟩
    · rw [hb']
      have hb2 : σ2.built = insert r σ.built := by rw [hσ2, hσ1]
      rw [hb2, Finset.insert_union]
      exact Finset.insert_eq_self.mpr (Finset.mem_union_right _ hrS)
    · rw [hs', hσ2, hσ1]
    · exact blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) hbl')

/-- **Placing a slice's entry block, block-granularly.** `ShapeFits.execute` restricted
to the single block `b`: the same per-shape entry (returnManeuver onto the support, jump-place
the pillar, break it behind) but the block lands via `Step.placeBlock`, not an atomic
slice place. The run is `blocky` and its head is the entry returnManeuver. -/
theorem ShapeFits.placeEntryBlock {schematic : Finset Pos} {σ : State} {b : Pos}
    {sh : Shape} (hfit : ShapeFits schematic σ b sh)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbschem : b ∈ schematic) (hairb : ¬ σ.solid b)
    (hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hI : Inv schematic σ)
    (hdesc : (sh.support b).y < σ.feet.y) :
    ∃ (es : List Event) (σ' : State),
      Run schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧ blocky es ∧
      ∃ es₀, es = .returnManeuver ((sh.support b).up) :: es₀ ∧ ∀ t, Event.returnManeuver t ∉ es₀ := by
  have hsky : ∀ p, skyBox b p → ¬ σ.solid p :=
    hI.openSky habove b hbschem (fun h => hairb (Or.inr (Or.inl h)))
  cases sh with
  | direct =>
    have hsupp : σ.solid b.down := hfit.hsupp
    have hdesc' : b.y ≤ σ.feet.y := by simp only [Shape.support, Pos.down_y] at hdesc; omega
    have s₁ : Step schematic σ (.returnManeuver b) ⟨σ.built, σ.scaf, b⟩ :=
      .returnManeuver hdesc' hairb (hsky _ (skyBox_up b)) hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b⟩ (.placeBlock b)
        ⟨insert b σ.built, σ.scaf, b.up⟩ :=
      .placeBlock hbschem hairb (Or.inl rfl) hsupp (hsky _ (skyBox_up b)) hgateb
    exact ⟨[.returnManeuver b, .placeBlock b], ⟨insert b σ.built, σ.scaf, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.nil ((hI.step s₁).step s₂))),
      rfl, rfl, rfl,
      blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) blocky_nil),
      [.placeBlock b], by simp [Shape.support], by simp⟩
  | lateral d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid (b.side d) := hfit.hsupp
    have hdesc' : (b.side d).up.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.side_y] at hdesc
      simp only [Pos.up_y, Pos.side_y]; omega
    have hstand : σ.solid ((b.side d).up.down) := by rw [Pos.up_down]; exact hsupp
    have s₁ : Step schematic σ (.returnManeuver (b.side d).up) ⟨σ.built, σ.scaf, (b.side d).up⟩ :=
      .returnManeuver hdesc' (hsky _ (skyBox_side_up b hd)) (hsky _ (skyBox_side_upUp b hd)) hstand
    have s₂ : Step schematic ⟨σ.built, σ.scaf, (b.side d).up⟩ (.placeBlock b)
        ⟨insert b σ.built, σ.scaf, b.up⟩ :=
      .placeBlock hbschem hairb (Or.inr ⟨d, hd, rfl⟩) hstand
        (hsky _ (skyBox_side_upUp b hd)) hgateb
    exact ⟨[.returnManeuver (b.side d).up, .placeBlock b], ⟨insert b σ.built, σ.scaf, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.nil ((hI.step s₁).step s₂))),
      rfl, rfl, rfl,
      blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) blocky_nil),
      [.placeBlock b], by simp [Shape.support], by simp⟩
  | gap =>
    have hsupp : σ.solid b.down.down := hfit.hsupp
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨hcair, hcsch⟩ := hcell
    have hdesc' : b.down.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y] at hdesc; simp only [Pos.down_y]; omega
    have hbair : ¬ σ.solid b.down.up := by rw [Pos.down_up]; exact hairb
    have hbup : ¬ σ.solid b.down.up.up := by rw [Pos.down_up]; exact hsky _ (skyBox_up b)
    have hairb2 : ¬ (State.mk σ.built (insert b.down σ.scaf) b.down.up).solid b :=
      not_solid_insert (fun e => hcsch (e ▸ hbschem)) hairb
    have hstand2 : (State.mk σ.built (insert b.down σ.scaf) b.down.up).solid
        (b.down.up.down) := by
      rw [Pos.up_down]; exact solid_insert_self σ.built σ.scaf b.down
    have hhead2 : ¬ (State.mk σ.built (insert b.down σ.scaf) b.down.up).solid
        (b.down.up.up) := by
      rw [Pos.down_up]
      exact not_solid_insert (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y]; omega))
        (hsky _ (skyBox_up b))
    have s₁ : Step schematic σ (.returnManeuver b.down) ⟨σ.built, σ.scaf, b.down⟩ :=
      .returnManeuver hdesc' hcair hbair hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b.down⟩ .scaffold
        ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ :=
      .scaffold hcair hcsch hsupp hbair hbup (hcgate b.down (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ (.placeBlock b)
        ⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ :=
      .placeBlock hbschem hairb2 (Or.inl (by simp)) hstand2 hhead2 hgateb
    have hnotin : b.down ∉ σ.scaf := fun h => hcair (Or.inr (Or.inr h))
    have s₄ : Step schematic ⟨insert b σ.built, insert b.down σ.scaf, b.up⟩
        (.unscaffold b.down)
        ⟨insert b σ.built, (insert b.down σ.scaf).erase b.down, b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _)
    exact ⟨[.returnManeuver b.down, .scaffold, .placeBlock b, .unscaffold b.down],
      ⟨insert b σ.built, (insert b.down σ.scaf).erase b.down, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.nil ((((hI.step s₁).step s₂).step s₃).step s₄))))),
      rfl, rfl, Finset.erase_insert hnotin,
      blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp)
        (blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) blocky_nil))),
      [.scaffold, .placeBlock b, .unscaffold b.down], by simp [Shape.support], by simp⟩
  | diag1 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid ((b.side d).down) := hfit.hsupp
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨hcair, hcsch⟩ := hcell
    have hdesc' : (b.side d).y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y, Pos.side_y] at hdesc
      simp only [Pos.side_y]; omega
    have hup : ¬ σ.solid (b.side d).up := hsky _ (skyBox_side_up b hd)
    have hupup : ¬ σ.solid (b.side d).up.up := hsky _ (skyBox_side_upUp b hd)
    have hairb2 : ¬ (State.mk σ.built (insert (b.side d) σ.scaf) (b.side d).up).solid b :=
      not_solid_insert (fun e => hcsch (e ▸ hbschem)) hairb
    have hstand2 : (State.mk σ.built (insert (b.side d) σ.scaf) (b.side d).up).solid
        ((b.side d).up.down) := by
      rw [Pos.up_down]; exact solid_insert_self σ.built σ.scaf (b.side d)
    have hhead2 : ¬ (State.mk σ.built (insert (b.side d) σ.scaf) (b.side d).up).solid
        ((b.side d).up.up) :=
      not_solid_insert (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega)) hupup
    have s₁ : Step schematic σ (.returnManeuver (b.side d)) ⟨σ.built, σ.scaf, b.side d⟩ :=
      .returnManeuver hdesc' hcair hup hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b.side d⟩ .scaffold
        ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ :=
      .scaffold hcair hcsch hsupp hup hupup (hcgate (b.side d) (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩
        (.placeBlock b) ⟨insert b σ.built, insert (b.side d) σ.scaf, b.up⟩ :=
      .placeBlock hbschem hairb2 (Or.inr ⟨d, hd, rfl⟩) hstand2 hhead2 hgateb
    have hnotin : b.side d ∉ σ.scaf := fun h => hcair (Or.inr (Or.inr h))
    have s₄ : Step schematic ⟨insert b σ.built, insert (b.side d) σ.scaf, b.up⟩
        (.unscaffold (b.side d))
        ⟨insert b σ.built, (insert (b.side d) σ.scaf).erase (b.side d), b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _)
    exact ⟨[.returnManeuver (b.side d), .scaffold, .placeBlock b, .unscaffold (b.side d)],
      ⟨insert b σ.built, (insert (b.side d) σ.scaf).erase (b.side d), b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.nil ((((hI.step s₁).step s₂).step s₃).step s₄))))),
      rfl, rfl, Finset.erase_insert hnotin,
      blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp)
        (blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) blocky_nil))),
      [.scaffold, .placeBlock b, .unscaffold (b.side d)], by simp [Shape.support], by simp⟩
  | diag2 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid ((b.side d).down.down) := hfit.hsupp
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨h1air, h1sch⟩ := hcell1
    obtain ⟨h2air, h2sch⟩ := hcell2
    have hdesc' : (b.side d).down.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y, Pos.side_y] at hdesc
      simp only [Pos.down_y, Pos.side_y]; omega
    have h2air' : ¬ σ.solid (b.side d).down.up := by rw [Pos.down_up]; exact h2air
    have h2sch' : (b.side d).down.up ∉ schematic := by rw [Pos.down_up]; exact h2sch
    have hup : ¬ σ.solid (b.side d).up := hsky _ (skyBox_side_up b hd)
    have hupup : ¬ σ.solid (b.side d).up.up := hsky _ (skyBox_side_upUp b hd)
    have hup' : ¬ σ.solid (b.side d).down.up.up := by rw [Pos.down_up]; exact hup
    have hupup3 : ¬ σ.solid (b.side d).down.up.up.up := by rw [Pos.down_up]; exact hupup
    have hcell3 : ¬ (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) h2air'
    have hstand3 : (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up.down) := by
      rw [Pos.up_down]; exact solid_insert_self σ.built σ.scaf (b.side d).down
    have hhead3a : ¬ (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) hup'
    have hhead3b : ¬ (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up.up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) hupup3
    have hgate3 : ∀ q ∈ schematic, gateBox ((b.side d).down.up) q → q ∈ σ.built := by
      intro q hq hgq
      rw [Pos.down_up] at hgq
      exact hcgate (b.side d) (by simp [Shape.cells]) q hq hgq
    have hairb4 : ¬ (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).solid b := by
      refine not_solid_insert (fun e => h2sch' (e ▸ hbschem)) ?_
      exact not_solid_insert (fun e => h1sch (e ▸ hbschem)) hairb
    have hstance4 : (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).feet = (b.side d).up := by simp
    have hstand4 : (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).solid ((b.side d).down.up.up.down) := by
      rw [Pos.up_down]
      exact solid_insert_self σ.built (insert (b.side d).down σ.scaf) (b.side d).down.up
    have hhead4 : ¬ (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).solid ((b.side d).down.up.up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega))
        (not_solid_insert
          (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) hupup3)
    have s₁ : Step schematic σ (.returnManeuver (b.side d).down)
        ⟨σ.built, σ.scaf, (b.side d).down⟩ :=
      .returnManeuver hdesc' h1air h2air' hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, (b.side d).down⟩ .scaffold
        ⟨σ.built, insert (b.side d).down σ.scaf, (b.side d).down.up⟩ :=
      .scaffold h1air h1sch hsupp h2air' hup'
        (hcgate (b.side d).down (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert (b.side d).down σ.scaf, (b.side d).down.up⟩
        .scaffold ⟨σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
          (b.side d).down.up.up⟩ :=
      .scaffold hcell3 h2sch' hstand3 hhead3a hhead3b hgate3
    have s₄ : Step schematic
        ⟨σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
          (b.side d).down.up.up⟩ (.placeBlock b)
        ⟨insert b σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
          b.up⟩ :=
      .placeBlock hbschem hairb4 (Or.inr ⟨d, hd, hstance4⟩) hstand4 hhead4 hgateb
    have hnotin1 : (b.side d).down ∉ σ.scaf := fun h => h1air (Or.inr (Or.inr h))
    have hnotinA : (b.side d).down.up ∉ insert (b.side d).down σ.scaf := by
      intro h
      rcases Finset.mem_insert.mp h with h | h
      · exact absurd h (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y]; omega))
      · exact h2air' (Or.inr (Or.inr h))
    have hscafA : (insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up
        = insert (b.side d).down σ.scaf := Finset.erase_insert hnotinA
    have s₅ : Step schematic
        ⟨insert b σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩
        (.unscaffold (b.side d).down.up)
        ⟨insert b σ.built, (insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up, b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _)
    have s₆ : Step schematic
        ⟨insert b σ.built, (insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up, b.up⟩
        (.unscaffold ((b.side d).down))
        ⟨insert b σ.built, ((insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
            ((b.side d).down), b.up⟩ := by
      refine .unscaffold ?_
      rw [hscafA]
      exact Finset.mem_insert_self _ _
    have hfinal : ((insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
          ((b.side d).down) = σ.scaf := by
      rw [hscafA]
      exact Finset.erase_insert hnotin1
    exact ⟨[.returnManeuver (b.side d).down, .scaffold, .scaffold, .placeBlock b,
      .unscaffold (b.side d).down.up, .unscaffold ((b.side d).down)],
      ⟨insert b σ.built, ((insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
          ((b.side d).down), b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.cons ((((hI.step s₁).step s₂).step s₃).step s₄) s₅
            (.cons (((((hI.step s₁).step s₂).step s₃).step s₄).step s₅) s₆
              (.nil ((((((hI.step s₁).step s₂).step s₃).step s₄).step s₅).step s₆))))))),
      rfl, rfl, hfinal,
      blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp)
        (blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp)
          (blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) blocky_nil))))),
      [.scaffold, .scaffold, .placeBlock b, .unscaffold (b.side d).down.up,
        .unscaffold ((b.side d).down)], by simp [Shape.support], by simp⟩

/-- **A slice, executed block by block, behind a walk.** The entry block is placed by
`placeEntryBlock` (its returnManeuver justified by `hwalk`), then `fill_slice` completes the
slice one perch-placed cell at a time. Same net effect as `ShapeFits.executeWalk`
(built grows by `S`, feet atop `b`, scaffolds untouched) with a `blocky` run — so it
swaps into the tower wherever `executeWalk` was used. -/
theorem ShapeFits.executeBlocks {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {S : Finset Pos} {b : Pos} {sh : Shape} {L : ℤ} (hfit : ShapeFits schematic σ b sh)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hS : S ⊆ schematic) (hb : b ∈ S) (hbL : b.y = L)
    (hlevel : ∀ p ∈ S, p.y = L)
    (hair : ∀ p ∈ S, ¬ σ.solid p)
    (hgates : ∀ p ∈ S, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hI : Inv schematic σ)
    (hdesc : (sh.support b).y < σ.feet.y)
    (hwalk : Maneuver Ext σ σ.feet ((sh.support b).up))
    (hconn : SliceConn S) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = σ.built ∪ S ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧ blocky es := by
  -- place the entry block b
  obtain ⟨es1, σ1, hrun1, hb1, hf1, hs1, hbl1, es₀, hes, hnone⟩ :=
    hfit.placeEntryBlock habove (hS hb) (hair b hb)
      (fun q hq hgq => hgates b hb q hq hgq) hcgate hI hdesc
  have hW1 : WalkRun Ext schematic (Inv schematic) σ es1 σ1 :=
    hes ▸ WalkRun.of_head_walk (hes ▸ hrun1) hwalk hnone
  have hI1 : Inv schematic σ1 := hW1.last_inv
  -- fill the rest of the slice from atop b
  have hlevb : ∀ p ∈ S, p.y = b.y := fun p hp => (hlevel p hp).trans hbL.symm
  have h0 : 0 ≤ b.y := habove b (hS hb)
  have hSun : ∀ p ∈ S, p ∉ σ.built := fun p hp h => hair p hp (Or.inr (Or.inl h))
  have hscafS1 : ∀ p ∈ S, p ∉ σ1.scaf ∧ p.up ∉ σ1.scaf ∧ p.up.up ∉ σ1.scaf := by
    intro p hp
    have hpnb : p ∉ σ.built := fun h => hair p hp (Or.inr (Or.inl h))
    have hsky := hI.openSky habove p (hS hp) hpnb
    rw [hs1]
    exact ⟨fun h => hair p hp (Or.inr (Or.inr h)),
      fun h => hsky p.up ⟨p, Or.inl rfl, Or.inl rfl⟩ (Or.inr (Or.inr h)),
      fun h => hsky p.up.up ⟨p, Or.inl rfl, Or.inr rfl⟩ (Or.inr (Or.inr h))⟩
  -- gates of the whole slice still hold: built only grew
  have hgates1 : ∀ p ∈ S, ∀ r ∈ schematic, gateBox p r → r ∈ σ1.built := by
    intro p hp r hr hgr
    rw [hb1]; exact Finset.mem_insert_of_mem (hgates p hp r hr hgr)
  -- the slice tops are clear at σ (all unbuilt), and b (level ℓ) does not raise them
  have htops1 : ∀ q ∈ S, q.up ∉ σ1.built ∧ q.up.up ∉ σ1.built := by
    intro q hqS
    obtain ⟨ha, hc⟩ := slice_tops_air hI hS hSun hqS
    rw [hb1]
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with he | h
      · exact (Pos.ne_of_y (by rw [Pos.up_y, hlevb q hqS]; omega)) he
      · exact ha h
    · rcases Finset.mem_insert.mp h with he | h
      · exact (Pos.ne_of_y (by simp only [Pos.up_y]; rw [hlevb q hqS]; omega)) he
      · exact hc h
  have hbσ1 : b ∈ σ1.built := by rw [hb1]; exact Finset.mem_insert_self b σ.built
  have hfeet1 : ∃ c ∈ S, σ1.feet = c.up ∧ c ∈ σ1.built := ⟨b, hb, hf1, hbσ1⟩
  obtain ⟨es2, σ', hrun2, hb', hf', hs', hbl2⟩ :=
    fill_slice (Ext := Ext) hS hconn hlevb h0 hb (S \ σ1.built).card σ1 rfl hI1 hscafS1
      hgates1 htops1 hbσ1 hfeet1
  refine ⟨es1 ++ es2, σ', hW1.append hrun2, ?_, hf', ?_, blocky_append hbl1 hbl2⟩
  · rw [hb', hb1, Finset.insert_union]
    exact Finset.insert_eq_self.mpr (Finset.mem_union_right _ hb)
  · rw [hs', hs1]

/-! ## The access route, executed

`AccessibleFrom` (Rules.lean) is the anchored no-strand guard's reachability condition:
a climb to a stance of the owed block, or the full return maneuver — exit, escape,
descend outside, land at an owed approach corridor, climb. The theorems here realize
every arm of that predicate as an actual `WalkRun`: climbs become `Step.climb` events,
the maneuver becomes one walk-justified returnManeuver (the at-feet jump raised by a transient
feet scaffold, broken again behind), and the final stance places the block. This is what
lets the widened menu — reunion-served slices whose approach sits *above* the landing
band — keep the tower's conclusions honest: accessible means placeable. -/

/-- Each step of a `Climb` between explicit feet is one `Step.climb`. -/
theorem climb_run_aux {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {p t : Pos} (hI : Inv schematic σ) (h : Climb σ p t) :
    ∃ es, WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, p⟩ es
      ⟨σ.built, σ.scaf, t⟩ ∧ blocky es := by
  induction h with
  | refl => exact ⟨[], .nil ⟨hI.gateSound, hI.scafFree⟩, blocky_nil⟩
  | @step q r _ hadj hy hstand hcell hhead hdesc hasc ih =>
    obtain ⟨es, hrun, hbl⟩ := ih
    have hIq : Inv schematic (⟨σ.built, σ.scaf, q⟩ : State) :=
      ⟨hI.gateSound, hI.scafFree⟩
    have hstep : Step schematic ⟨σ.built, σ.scaf, q⟩ (.climb r)
        ⟨σ.built, σ.scaf, r⟩ :=
      .climb hadj hy hstand hcell hhead hdesc hasc
    have hone : WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, q⟩ [.climb r]
        ⟨σ.built, σ.scaf, r⟩ :=
      .cons hIq hstep trivial (.nil ⟨hI.gateSound, hI.scafFree⟩)
    exact ⟨es ++ [.climb r], hrun.append hone,
      blocky_append hbl (blocky_cons (fun _ _ => by simp) blocky_nil)⟩

/-- **A climb executes.** A `Climb` from the current feet is a walk run of climb
events: the built set and the scaffolds never change, and the feet end at the target. -/
theorem climb_run {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State} {t : Pos}
    (hI : Inv schematic σ) (h : Climb σ σ.feet t) :
    ∃ es, WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, t⟩ ∧
      blocky es :=
  climb_run_aux hI h

/-- **The landing leg of the return.** From the exit corridor's mouth the maneuver
walks out to the exterior, descends freely, walks the owed block's approach corridor
back in, and steps into the landing stance — down into the block's own cell from the
porch one above it, or level onto the side perch. -/
theorem walk_to_landing {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {ep : ℤ} {ec : ℤ × ℤ} {l sl : Pos}
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hlsch : l ∈ schematic) (hlub : l ∉ σ.built) (h0 : 0 ≤ l.y)
    (hesc : Escape Ext σ ep ec) (hl1 : l.y + 1 ≤ ep)
    (hescl : Escape Ext σ (l.y + 1) l.col)
    (hwsl : workStance l sl) (hsOK : stanceOK σ sl) :
    Maneuver Ext σ (colPos ec ep) sl := by
  obtain ⟨c₀, hc₀, hwout⟩ := hesc.walk_out
  rcases hwsl with rfl | ⟨d, hd, rfl⟩
  · -- the jump stance: drop into the block's own cell from the porch one above
    cases hescl with
    | ext hc _ => exact absurd hlsch (hext sl.col hc sl.y)
    | @step c _ hprev hadj hopen =>
      have hwin := hprev.walk_in (p := colPos c₀ ep) hc₀ hl1
      refine .drop (hwout.trans hwin) hadj (by change sl.y = sl.y + 1 - 1; omega) ?_
      exact ⟨h0, hlub, hopen.2.1⟩
  · -- the side perch: walk the corridor to the block's column, step level onto it
    have hwin := hescl.walk_in (p := colPos c₀ ep) hc₀ hl1
    refine .walk (.step (hwout.trans hwin) (colAdj_side l hd)
      (by simp only [Pos.up_y, Pos.side_y]) ?_)
    refine ⟨by simp only [Pos.up_y, Pos.side_y]; omega, ?_, ?_⟩
    · exact fun hb => hsOK.2.1 (Or.inr (Or.inl hb))
    · exact fun hb => hsOK.2.2 (Or.inr (Or.inl hb))

/-- **Accessible means placeable.** An `AccessibleFrom` route from the current feet to
an owed block `w` executes as a walk run: climbs are climb events; the return maneuver
is one walk-justified returnManeuver — out along the exit corridor (raised one plane by a
transient feet scaffold when the route uses the at-feet jump, broken again behind),
descending freely outside, in along the landing corridor, into the landing stance —
followed by the climb to a stance of `w`; and the stance places the block, the player
ending atop it. The run adds exactly `w` and leaves the scaffolds unchanged. -/
theorem access_place {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {owed : Set Pos} {w : Pos}
    (hI : Inv schematic σ)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (howed : ∀ l ∈ owed, l ∈ schematic ∧ l ∉ σ.built)
    (hfs : σ.solid σ.feet.down) (hfc : ¬ σ.solid σ.feet) (hfh : ¬ σ.solid σ.feet.up)
    (hw : w ∈ schematic) (hairw : ¬ σ.solid w)
    (hgatew : ∀ q ∈ schematic, gateBox w q → q ∈ σ.built)
    (hacc : AccessibleFrom Ext schematic σ owed σ.feet w) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert w σ.built ∧ σ'.feet = w.up ∧ σ'.scaf = σ.scaf ∧ blocky es := by
  classical
  -- the closing move, shared by every arm: place `w` from a standable stance
  have hplace : ∀ s : Pos, workStance w s →
      σ.solid s.down → ¬ σ.solid s.up →
      ∃ (es : List Event) (σ' : State),
        WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, s⟩ es σ' ∧
        σ'.built = insert w σ.built ∧ σ'.feet = w.up ∧ σ'.scaf = σ.scaf ∧
        blocky es := by
    intro s hws hstand hhead
    have hIs : Inv schematic (⟨σ.built, σ.scaf, s⟩ : State) :=
      ⟨hI.gateSound, hI.scafFree⟩
    have hstep : Step schematic ⟨σ.built, σ.scaf, s⟩ (.placeBlock w)
        ⟨insert w σ.built, σ.scaf, w.up⟩ := by
      rcases hws with rfl | ⟨d, hd, hsd⟩
      · exact .placeBlock hw hairw (Or.inl rfl) hstand hhead hgatew
      · exact .placeBlock hw hairw (Or.inr ⟨d, hd, hsd⟩) hstand hhead hgatew
    exact ⟨[.placeBlock w], _, .cons hIs hstep trivial (.nil (hIs.step hstep)),
      rfl, rfl, rfl, blocky_cons (fun _ _ => by simp) blocky_nil⟩
  -- an endpoint of a climb from the feet is standable (the feet themselves included)
  have hend : ∀ {s : Pos}, Climb σ σ.feet s →
      σ.solid s.down ∧ ¬ σ.solid s ∧ ¬ σ.solid s.up := by
    intro s hcl
    rcases hcl.endpoint with rfl | h
    · exact ⟨hfs, hfc, hfh⟩
    · exact h
  rcases hacc with ⟨s, hws, hcl⟩ | ⟨e, ep, hce, hep, hesc, l, hl, hl1, hescl, sl, sw,
    hwsl, hsOK, hwsw, hclsw⟩
  · -- the climb arm
    obtain ⟨es₁, hrun₁, hbl₁⟩ := climb_run (Ext := Ext) hI hcl
    obtain ⟨hstand, -, hhead⟩ := hend hcl
    obtain ⟨es₂, σ', hrun₂, hb, hf, hs, hbl₂⟩ := hplace s hws hstand hhead
    exact ⟨es₁ ++ es₂, σ', hrun₁.append hrun₂, hb, hf, hs, blocky_append hbl₁ hbl₂⟩
  by_cases hsle : sl = e
  · -- landing where the exit stands: the return collapses to the composed climb
    subst hsle
    have hcl := hce.trans hclsw
    obtain ⟨es₁, hrun₁, hbl₁⟩ := climb_run (Ext := Ext) hI hcl
    obtain ⟨hstand, -, hhead⟩ := hend hcl
    obtain ⟨es₂, σ', hrun₂, hb, hf, hs, hbl₂⟩ := hplace sw hwsw hstand hhead
    exact ⟨es₁ ++ es₂, σ', hrun₁.append hrun₂, hb, hf, hs, blocky_append hbl₁ hbl₂⟩
  · -- the genuine return: exit climb, one maneuver returnManeuver, landing climb, place
    obtain ⟨hse, hce', hhe⟩ := hend hce
    obtain ⟨hlsch, hlub⟩ := howed l hl
    have h0l : 0 ≤ l.y := habove l hlsch
    have hsly : sl.y ≤ l.y + 1 := by
      rcases hwsl with rfl | ⟨d, hd, rfl⟩
      · omega
      · exact le_of_eq (by simp only [Pos.up_y, Pos.side_y])
    obtain ⟨es₁, hrun₁, hbl₁⟩ := climb_run (Ext := Ext) hI hce
    have hIσ₁ : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
      ⟨hI.gateSound, hI.scafFree⟩
    -- both exit forms deliver the player to the landing stance
    have hmid : ∃ mid, WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, e⟩ mid
        (⟨σ.built, σ.scaf, sl⟩ : State) ∧ blocky mid := by
      rcases hep with hepA | ⟨hepB, hens, hehr, hegate⟩
      · -- the corridor runs at the exit stance's own plane
        subst hepA
        have hwalk : Maneuver Ext (⟨σ.built, σ.scaf, e⟩ : State) e sl :=
          walk_to_landing (σ := ⟨σ.built, σ.scaf, e⟩) hext hlsch hlub h0l
            (Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc) hl1
            (Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescl) hwsl hsOK
        have hstept : Step schematic ⟨σ.built, σ.scaf, e⟩ (.returnManeuver sl)
            ⟨σ.built, σ.scaf, sl⟩ :=
          .returnManeuver (by change sl.y ≤ e.y; omega) hsOK.2.1 hsOK.2.2 hsOK.1
        exact ⟨[.returnManeuver sl],
          .cons hIσ₁ hstept hwalk (.nil ⟨hI.gateSound, hI.scafFree⟩),
          blocky_cons (fun _ _ => by simp) blocky_nil⟩
      · -- the at-feet jump: a transient feet scaffold raises the corridor one plane
        subst hepB
        have hstepS : Step schematic ⟨σ.built, σ.scaf, e⟩ .scaffold
            ⟨σ.built, insert e σ.scaf, e.up⟩ :=
          .scaffold hce' hens hse hhe hehr hegate
        have hIσ₂ : Inv schematic (⟨σ.built, insert e σ.scaf, e.up⟩ : State) :=
          hIσ₁.step hstepS
        have hslup_ne : sl.up ≠ e := by
          intro hupe
          refine hsOK.2.1 ?_
          rw [← hupe, Pos.up_down] at hse
          exact hse
        have hcell₂ : ¬ (⟨σ.built, insert e σ.scaf, e.up⟩ : State).solid sl := by
          rintro (h | h | h)
          · exact hsOK.2.1 (Or.inl h)
          · exact hsOK.2.1 (Or.inr (Or.inl h))
          · rcases Finset.mem_insert.mp h with h | h
            · exact hsle h
            · exact hsOK.2.1 (Or.inr (Or.inr h))
        have hhead₂ : ¬ (⟨σ.built, insert e σ.scaf, e.up⟩ : State).solid sl.up := by
          rintro (h | h | h)
          · exact hsOK.2.2 (Or.inl h)
          · exact hsOK.2.2 (Or.inr (Or.inl h))
          · rcases Finset.mem_insert.mp h with h | h
            · exact hslup_ne h
            · exact hsOK.2.2 (Or.inr (Or.inr h))
        have hstand₂ : (⟨σ.built, insert e σ.scaf, e.up⟩ : State).solid sl.down := by
          rcases hsOK.1 with h | h | h
          · exact Or.inl h
          · exact Or.inr (Or.inl h)
          · exact Or.inr (Or.inr (Finset.mem_insert_of_mem h))
        have hwalk : Maneuver Ext (⟨σ.built, insert e σ.scaf, e.up⟩ : State) e.up sl :=
          walk_to_landing (σ := ⟨σ.built, insert e σ.scaf, e.up⟩) hext hlsch hlub h0l
            (Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, insert e σ.scaf, e.up⟩) rfl hesc)
            hl1
            (Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, insert e σ.scaf, e.up⟩) rfl hescl)
            hwsl ⟨hstand₂, hcell₂, hhead₂⟩
        have hstept : Step schematic ⟨σ.built, insert e σ.scaf, e.up⟩ (.returnManeuver sl)
            ⟨σ.built, insert e σ.scaf, sl⟩ :=
          .returnManeuver (by change sl.y ≤ e.up.y; simp only [Pos.up_y]; omega)
            hcell₂ hhead₂ hstand₂
        have hIσ₃ : Inv schematic (⟨σ.built, insert e σ.scaf, sl⟩ : State) :=
          hIσ₂.step hstept
        have hstepU : Step schematic ⟨σ.built, insert e σ.scaf, sl⟩ (.unscaffold e)
            ⟨σ.built, (insert e σ.scaf).erase e, sl⟩ :=
          .unscaffold (Finset.mem_insert_self e σ.scaf)
        have herase : (⟨σ.built, (insert e σ.scaf).erase e, sl⟩ : State)
            = ⟨σ.built, σ.scaf, sl⟩ := by
          rw [Finset.erase_insert fun h => hce' (Or.inr (Or.inr h))]
        refine ⟨[.scaffold, .returnManeuver sl, .unscaffold e],
          .cons hIσ₁ hstepS trivial (.cons hIσ₂ hstept hwalk
            (.cons hIσ₃ hstepU trivial ?_)),
          blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp)
            (blocky_cons (fun _ _ => by simp) blocky_nil))⟩
        rw [herase]
        exact .nil ⟨hI.gateSound, hI.scafFree⟩
    obtain ⟨mid, hrun₂, hbl₂⟩ := hmid
    -- climb from the landing stance to the work stance, and place
    have hclsw₃ : Climb (⟨σ.built, σ.scaf, sl⟩ : State) sl sw :=
      Climb.of_fields (σ := σ) (σ' := ⟨σ.built, σ.scaf, sl⟩) rfl rfl hclsw
    obtain ⟨es₃, hrun₃, hbl₃⟩ :=
      climb_run (Ext := Ext) (σ := ⟨σ.built, σ.scaf, sl⟩) ⟨hI.gateSound, hI.scafFree⟩
        hclsw₃
    have hstw : σ.solid sw.down ∧ ¬ σ.solid sw.up := by
      rcases hclsw.endpoint with rfl | h
      · exact ⟨hsOK.1, hsOK.2.2⟩
      · exact ⟨h.1, h.2.2⟩
    obtain ⟨es₄, σ', hrun₄, hb, hf, hs, hbl₄⟩ := hplace sw hwsw hstw.1 hstw.2
    exact ⟨es₁ ++ (mid ++ (es₃ ++ es₄)), σ',
      hrun₁.append (hrun₂.append (hrun₃.append hrun₄)), hb, hf, hs,
      blocky_append hbl₁ (blocky_append hbl₂ (blocky_append hbl₃ hbl₄))⟩

/-- **An accessible slice executes.** `ShapeFits.executeBlocks` with the entry replaced
by the access route: the player reaches and places the entry block by `access_place`,
then fills the rest of the slice cell by cell from atop it. The conclusion is
`executeWalk`'s exact form, so a reunion-served slice — approach above the landing
band, reached by climb or by the full return — swaps into the tower wherever a
shape-entered one does. -/
theorem access_serve_slice {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {owed : Set Pos} {S : Finset Pos} {b : Pos} {L : ℤ}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (howed : ∀ l ∈ owed, l ∈ schematic ∧ l ∉ σ.built)
    (hfs : σ.solid σ.feet.down) (hfc : ¬ σ.solid σ.feet) (hfh : ¬ σ.solid σ.feet.up)
    (hS : S ⊆ schematic) (hb : b ∈ S) (hbL : b.y = L)
    (hlevel : ∀ p ∈ S, p.y = L)
    (hair : ∀ p ∈ S, ¬ σ.solid p)
    (hgates : ∀ p ∈ S, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built)
    (hI : Inv schematic σ)
    (hacc : AccessibleFrom Ext schematic σ owed σ.feet b)
    (hconn : SliceConn S) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = σ.built ∪ S ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧ blocky es := by
  obtain ⟨es1, σ1, hrun1, hb1, hf1, hs1, hbl1⟩ := access_place hI habove hext howed
    hfs hfc hfh (hS hb) (hair b hb) (fun q hq hgq => hgates b hb q hq hgq) hacc
  have hI1 : Inv schematic σ1 := hrun1.last_inv
  have hlevb : ∀ p ∈ S, p.y = b.y := fun p hp => (hlevel p hp).trans hbL.symm
  have h0 : 0 ≤ b.y := habove b (hS hb)
  have hSun : ∀ p ∈ S, p ∉ σ.built := fun p hp h => hair p hp (Or.inr (Or.inl h))
  have hscafS1 : ∀ p ∈ S, p ∉ σ1.scaf ∧ p.up ∉ σ1.scaf ∧ p.up.up ∉ σ1.scaf := by
    intro p hp
    have hpnb : p ∉ σ.built := fun h => hair p hp (Or.inr (Or.inl h))
    have hsky := hI.openSky habove p (hS hp) hpnb
    rw [hs1]
    exact ⟨fun h => hair p hp (Or.inr (Or.inr h)),
      fun h => hsky p.up ⟨p, Or.inl rfl, Or.inl rfl⟩ (Or.inr (Or.inr h)),
      fun h => hsky p.up.up ⟨p, Or.inl rfl, Or.inr rfl⟩ (Or.inr (Or.inr h))⟩
  have hgates1 : ∀ p ∈ S, ∀ r ∈ schematic, gateBox p r → r ∈ σ1.built := by
    intro p hp r hr hgr
    rw [hb1]
    exact Finset.mem_insert_of_mem (hgates p hp r hr hgr)
  have htops1 : ∀ q ∈ S, q.up ∉ σ1.built ∧ q.up.up ∉ σ1.built := by
    intro q hqS
    obtain ⟨ha, hc⟩ := slice_tops_air hI hS hSun hqS
    rw [hb1]
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with he | h
      · exact (Pos.ne_of_y (by rw [Pos.up_y, hlevb q hqS]; omega)) he
      · exact ha h
    · rcases Finset.mem_insert.mp h with he | h
      · exact (Pos.ne_of_y (by simp only [Pos.up_y]; rw [hlevb q hqS]; omega)) he
      · exact hc h
  have hbσ1 : b ∈ σ1.built := by
    rw [hb1]
    exact Finset.mem_insert_self b σ.built
  have hfeet1 : ∃ c ∈ S, σ1.feet = c.up ∧ c ∈ σ1.built := ⟨b, hb, hf1, hbσ1⟩
  obtain ⟨es2, σ', hrun2, hb', hf', hs', hbl2⟩ :=
    fill_slice (Ext := Ext) hS hconn hlevb h0 hb (S \ σ1.built).card σ1 rfl hI1 hscafS1
      hgates1 htops1 hbσ1 hfeet1
  refine ⟨es1 ++ es2, σ', hrun1.append hrun2, ?_, hf', ?_, blocky_append hbl1 hbl2⟩
  · rw [hb', hb1, Finset.insert_union]
    exact Finset.insert_eq_self.mpr (Finset.mem_union_right _ hb)
  · rw [hs', hs1]

/-! ## The mount: from the contact to the shape's entry stance -/

@[simp] theorem Pos.down_col (p : Pos) : p.down.col = p.col := rfl

/-- From the flood's first contact, an escape ends beside ANY cell of the pending slice:
shuffle along the unbuilt footprint, each visited cell provably open, keeping one column
of separation until the end. -/
theorem porch_exists {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {T : Finset Pos} {yT : ℤ}
    (hGS : GateSound schematic σ)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ yT)
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT)
    (hTun : ∀ q ∈ T, q ∉ σ.built)
    {qT bT : Pos} (hqT : qT ∈ T)
    (hpath : Relation.ReflTransGen (sliceAdj T) qT bT)
    (hesc : Escape Ext σ yT qT.col) :
    ∃ n, colAdj n bT.col ∧ Escape Ext σ yT n := by
  induction hpath with
  | refl =>
    cases hesc with
    | ext hc _ =>
      have hq : colPos qT.col yT = qT := by
        ext <;> simp [hTlev qT hqT]
      exact absurd (hTsub qT hqT) (hq ▸ hext qT.col hc yT)
    | step h hadj _ => exact ⟨_, hadj, h⟩
  | @tail m mc h hstep ih =>
    obtain ⟨-, d, hd, rfl⟩ := hstep
    obtain ⟨n, hn, hescn⟩ := ih
    have hm : m ∈ T := sliceAdj_mem h hqT
    have hopenm : openCol σ yT m.col := by
      have hc := openCol_of_unbuilt hGS (hTsub m hm)
        (by rw [hTlev m hm]; exact h0) (hTun m hm)
      rwa [hTlev m hm] at hc
    exact ⟨m.col, colAdj_side m hd, .step hescn hn hopenm⟩

/-- **The mount.** From a walk ending in a column beside the block, the player steps
into the shape's entry stance: the block's own unbuilt cell and its sky box supply the
level entries, the pillar's free cells supply the one terminal drop (`Maneuver.drop` —
the descend-onto arrival). Ground shapes only — the support strictly below the block. A
lateral stance (support at the block's own level) is entered from the leave plane and
belongs to the promotion machinery, not here. -/
theorem mount {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {T : Finset Pos} {yT : ℤ} {bT : Pos} {sh : Shape} {p₀ : Pos} {n : ℤ × ℤ}
    (hI : Inv schematic σ) (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hfit : ShapeFits schematic σ bT sh)
    (hbT : bT ∈ T)
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT)
    (hTun : ∀ q ∈ T, q ∉ σ.built)
    (hground : (sh.support bT).y < bT.y)
    (hadj : colAdj n bT.col)
    (hw : Walk Ext σ p₀ (colPos n yT)) :
    Maneuver Ext σ p₀ ((sh.support bT).up) := by
  have hbsch : bT ∈ schematic := hTsub bT hbT
  have hbun : bT ∉ σ.built := hTun bT hbT
  have hby : bT.y = yT := hTlev bT hbT
  have hsky : ∀ p, skyBox bT p → ¬ σ.solid p := hI.openSky habove bT hbsch hbun
  have hopenb : openCol σ yT bT.col := by
    have h := openCol_of_unbuilt hI.gateSound hbsch (habove bT hbsch) hbun
    rwa [hby] at h
  have hwb : Walk Ext σ p₀ bT :=
    .step hw hadj (by simp [hby]) (by rw [hby]; exact hopenb)
  cases sh with
  | lateral d =>
    simp only [Shape.support, Pos.side_y] at hground
    exact absurd hground (lt_irrefl _)
  | direct =>
    have hstance : (Shape.direct.support bT).up = bT := by simp [Shape.support]
    rw [hstance]
    exact .walk hwb
  | gap =>
    have hcell : freeCell schematic σ bT.down := hfit.hcells _ (by simp [Shape.cells])
    have hstance : (Shape.gap.support bT).up = bT.down := by simp [Shape.support]
    rw [hstance]
    refine .drop hw hadj ?_ ⟨?_, ?_, ?_⟩
    · simp only [Pos.down_y, hby]
    · by_contra h
      exact hcell.1 (Or.inl (by omega))
    · change bT.down ∉ σ.built
      exact fun h => hcell.1 (Or.inr (Or.inl h))
    · change bT.down.up ∉ σ.built
      rw [Pos.down_up]
      exact hbun
  | diag1 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hcell : freeCell schematic σ (bT.side d) := hfit.hcells _ (by simp [Shape.cells])
    have hstance : ((Shape.diag1 d).support bT).up = bT.side d := by simp [Shape.support]
    rw [hstance]
    refine .walk (.step hwb (colAdj_side bT hd) (by simp) ⟨?_, ?_, ?_⟩)
    · simp only [Pos.side_y]
      exact habove bT hbsch
    · change bT.side d ∉ σ.built
      exact fun h => hcell.1 (Or.inr (Or.inl h))
    · change (bT.side d).up ∉ σ.built
      exact fun h => hsky _ (skyBox_side_up bT hd) (Or.inr (Or.inl h))
  | diag2 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hcell1 : freeCell schematic σ ((bT.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (bT.side d) := hfit.hcells _ (by simp [Shape.cells])
    have hstance : ((Shape.diag2 d).support bT).up = (bT.side d).down := by
      simp [Shape.support]
    rw [hstance]
    refine .drop hwb ?_ ?_ ⟨?_, ?_, ?_⟩
    · rw [Pos.down_col]
      exact colAdj_side bT hd
    · simp only [Pos.down_y, Pos.side_y]
    · by_contra h
      exact hcell1.1 (Or.inl (by omega))
    · change (bT.side d).down ∉ σ.built
      exact fun h => hcell1.1 (Or.inr (Or.inl h))
    · change (bT.side d).down.up ∉ σ.built
      rw [Pos.down_up]
      exact fun h => hcell2.1 (Or.inr (Or.inl h))

/-- **The scheduler's step, physically executed.** In a peel-sound atomic state, service
the peel-eligible slice `X`; then for any still-pending, gates-complete slice `T` at or
below the landing feet, fitted by a ground shape: the player walks from atop `X` out
along `X`'s escape rank, around the exterior, in along `T`'s reach rank, through `T`'s
unbuilt footprint into the shape's entry stance — and executes the shape. One `WalkRun`,
every returnManeuver justified, every corridor discharged by the peel invariant. -/
theorem peel_service {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State}
    {X T : Finset Pos} {ℓ yT : ℤ} {dX dT : ℕ} {b bT : Pos} {sh : Shape}
    (hI : Inv schematic σ) (hI' : Inv schematic σ')
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hrs : ∀ S ∈ remaining, S ∈ slices)
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (helig : PeelEligibleB Ext schematic slices remaining X)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ) (h0 : 0 ≤ ℓ)
    (hconn : SliceConn X) (hb : b ∈ X)
    (hσ' : σ'.built = σ.built ∪ X) (hfeet' : σ'.feet = b.up)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hXnot : X ∉ remaining')
    (hcov : ∀ S ∈ remaining, S = X ∨ S ∈ remaining')
    (hTr : T ∈ remaining')
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT) (h0T : 0 ≤ yT)
    (hconnT : SliceConn T)
    (hpT : HasPeel Ext schematic slices yT T dT)
    (he : yT ≤ ℓ + 1)
    (hfit : ShapeFits schematic σ' bT sh) (hbT : bT ∈ T)
    (hground : (sh.support bT).y < bT.y)
    (hgatesT : ∀ p ∈ T, ∀ q ∈ schematic, gateBox p q → q ∈ σ'.built)
    (hcgate : ∀ c ∈ sh.cells bT, ∀ q ∈ schematic, gateBox c q → q ∈ σ'.built) :
    ∃ (es : List Event) (σ'' : State),
      WalkRun Ext schematic (Inv schematic) σ' es σ'' ∧
      σ''.built = σ'.built ∪ T ∧ σ''.feet = bT.up ∧
      σ''.scaf = σ'.scaf ∧ blocky es := by
  have hXun : ∀ q ∈ X, q ∉ σ.built := hatomic.1 X hXr
  have hPS' : PeelSoundB Ext schematic slices remaining' σ' :=
    hPS.service hdisj hXs helig hσ' hsub hXnot
  have hatomic' : Atomic slices remaining' σ' := by
    constructor
    · intro U hU q hq
      have hUX : U ≠ X := fun h => hXnot (h ▸ hU)
      rw [hσ', Finset.mem_union]
      rintro (hbq | hbq)
      · exact hatomic.1 U (hsub U hU) q hq hbq
      · exact Finset.disjoint_left.mp (hdisj.forall (hrs U (hsub U hU)) hXs hUX) hq hbq
    · intro S hSs
      rcases hatomic.2 S hSs with hrem | hfull
      · rcases hcov S hrem with rfl | h
        · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_right _ hq
        · exact Or.inl h
      · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_left _ (hfull q hq)
  have hTun' : ∀ q ∈ T, q ∉ σ'.built := hatomic'.1 T hTr
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    intro r hr
    rcases Finset.mem_union.mp hr with h | h
    · exact hbuilt h
    · exact hXsub r h
  have hlowT := hPS'.reach hatomic' hTr hTlev hpT
  obtain ⟨qT, hqT, hescT⟩ :=
    peel_enter hI'.gateSound hbuilt' hext h0T hTsub hTlev hTun' hpT hlowT
  obtain ⟨n, hadjn, hescn⟩ := porch_exists hI'.gateSound hext h0T hTsub hTlev hTun'
    hqT (hconnT qT hqT bT hbT) hescT
  have hE := hPS.leave hatomic hdisj hXs hXr hXlev hdX hσ'
  have hwalk₀ : Walk Ext σ' b.up (colPos n yT) :=
    return_maneuver hI.gateSound hbuilt hext h0 hXsub hXlev hXun hconn hσ' hb
      hE hdX.1 hescn he
  have hwalkS : Maneuver Ext σ' σ'.feet ((sh.support bT).up) := by
    rw [hfeet']
    exact mount hI' habove hfit hbT hTsub hTlev hTun' hground hadjn hwalk₀
  have hair' : ∀ p ∈ T, ¬ σ'.solid p := by
    intro p hp
    rintro (h | h | h)
    · have h1 := habove p (hTsub p hp)
      omega
    · exact hTun' p hp h
    · exact hI'.scafFree p h (hTsub p hp)
  have hdesc : (sh.support bT).y < σ'.feet.y := by
    rw [hfeet']
    have h1 := hTlev bT hbT
    have h2 := hXlev b hb
    simp only [Pos.up_y, h2]
    omega
  exact hfit.executeBlocks habove (fun q hq => hTsub q hq) hbT (hTlev bT hbT) hTlev hair'
    hgatesT hcgate hI' hdesc hwalkS hconnT

/-! ## The stance-free approach: both bands are open for a pending slice

The return maneuver never depends on the imprinted stance. A pending slice is reachable
on its own band `(y, y + 1)` — its reach rank, `peel_enter` — AND on the band above,
`(y + 1, y + 2)` — its escape-plane rank, which it charges the whole time it is
outstanding, not merely at the instant it completes. Ground stances mount from the lower
band; a side stance mounts from the upper band with one step onto the support top,
through the block's own sky box. Whatever the stance, the walk is on the work's bands. -/

/-- **The invariant delivers the upper approach too**: while `T` is pending, its leave
charge holds every shallower wall of the band above it unbuilt — the flood path of `T`'s
own escape rank is open in the *current* state, before `T` is built. -/
theorem PeelSound.reach_above {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {yT : ℤ} {dT : ℕ}
    (hPS : PeelSound Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = yT)
    (hdT : HasLeaveRank Ext schematic slices (yT + 1) T dT) :
    ∀ q ∈ erasedUpTo Ext schematic slices (yT + 1) dT, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rcases hatomic.2 S' hS's with hrem | hfull
  · exact hatomic.1 S' hrem q hqS' hb
  · refine absurd (hPS S' hS's hfull (yT + 1) p' (Or.inl hpeel') T hTr dT
      (Or.inr ⟨?_, hdT⟩)) (by omega)
    intro r hr
    have := hTlev r hr
    omega

/-- The two rows above a *pending* schematic block, as an open column: anything placed
there would have had the block in its own gate box. -/
theorem openCol_above_unbuilt {schematic : Finset Pos} {σ : State}
    (hGS : GateSound schematic σ) {q : Pos}
    (hq : q ∈ schematic) (h0 : 0 ≤ q.y) (hqb : q ∉ σ.built) :
    openCol σ (q.y + 1) q.col := by
  refine ⟨by omega, ?_, ?_⟩
  · intro hb
    rw [show colPos q.col (q.y + 1) = q.up from rfl] at hb
    exact hqb (hGS q.up (Or.inl hb) q hq (by simpa using gateBox_down q.up))
  · intro hb
    rw [show colPos q.col (q.y + 1 + 1) = q.up.up from rfl] at hb
    exact hqb (hGS q.up.up (Or.inl hb) q hq (by simpa using gateBox_downDown q.up.up))

/-- **The upper approach.** A pending slice is reachable on the band above it as well:
if the flood of its escape rank touches its footprint and everything erased before that
round is unbuilt, the player level-walks from the exterior to over the slice at
`(yT + 1, yT + 2)` — no completion, no stance assumption. The last step, off the
adjacent flood column onto the slice's own column, crosses the rows `htop` holds open —
the slice's sky boxes while it pends, the leave corridor once it is built. -/
theorem peel_enter_above {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {yT : ℤ} {T : Finset Pos} {E : Set Pos}
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ yT)
    (htop : ∀ q ∈ T, openCol σ (yT + 1) q.col)
    (hE : ∀ q ∈ E, q ∉ σ.built)
    (htouch : LeaveTouched Ext schematic (yT + 1) E T) :
    ∃ q ∈ T, Escape Ext σ (yT + 1) q.col := by
  obtain ⟨c, c', hr, hadj, q, hqT, hqcol⟩ := htouch
  refine ⟨q, hqT, ?_⟩
  exact .step (hr.escape (by omega) hbuilt hE hext) (by rw [hqcol]; exact hadj)
    (htop q hqT)

/-- **The lateral mount.** A side stance is entered from the band above the block: walk
over the pending slice at `(yT + 1, yT + 2)` — its sky boxes — and step onto the support
top, whose two cells are again the block's own sky box. The walk never leaves the work's
bands; the stance's height is irrelevant to it. -/
theorem mount_lateral {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {T : Finset Pos} {yT : ℤ} {bT : Pos} {d : ℤ × ℤ} {p₀ qc : Pos}
    (hI : Inv schematic σ) (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hfit : ShapeFits schematic σ bT (.lateral d))
    (hbT : bT ∈ T) (hqc : qc ∈ T)
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT)
    (hTun : ∀ q ∈ T, q ∉ σ.built)
    (hconnT : SliceConn T)
    (hw : Walk Ext σ p₀ (colPos qc.col (yT + 1))) :
    Walk Ext σ p₀ (((Shape.lateral d).support bT).up) := by
  have hd : d ∈ dirs := hfit.hdir
  have h0 : 0 ≤ yT := by
    have := habove qc (hTsub qc hqc)
    have := hTlev qc hqc
    omega
  have htop : ∀ q ∈ T, openCol σ (yT + 1) q.col := by
    intro q hq
    have h := openCol_above_unbuilt hI.gateSound (hTsub q hq)
      (by rw [hTlev q hq]; exact h0) (hTun q hq)
    rwa [hTlev q hq] at h
  have hquc : qc.up = colPos qc.col (yT + 1) := by
    ext <;> simp [Pos.up, hTlev qc hqc]
  have hwq : Walk Ext σ p₀ qc.up := by
    rw [hquc]
    exact hw
  have hwb : Walk Ext σ p₀ bT.up :=
    hwq.trans (walk_atop htop hTlev hqc (hconnT qc hqc bT hbT))
  have hsky : ∀ p, skyBox bT p → ¬ σ.solid p :=
    hI.openSky habove bT (hTsub bT hbT) (hTun bT hbT)
  have hstance : ((Shape.lateral d).support bT).up = (bT.side d).up := by
    simp [Shape.support]
  rw [hstance]
  refine .step hwb ?_ ?_ ⟨?_, ?_, ?_⟩
  · rw [Pos.up_col, Pos.up_col]
    exact colAdj_side bT hd
  · simp
  · simp only [Pos.up_y, Pos.side_y]
    have := habove bT (hTsub bT hbT)
    omega
  · change (bT.side d).up ∉ σ.built
    exact fun h => hsky _ (skyBox_side_up bT hd) (Or.inr (Or.inl h))
  · change (bT.side d).up.up ∉ σ.built
    exact fun h => hsky _ (skyBox_side_upUp bT hd) (Or.inr (Or.inl h))

/-- **The scheduler's step for a side stance.** Identical to `peel_service`, but the
approach runs on the band *above* the work — the pending slice's own escape rank — and
mounts the support top from over the slice. Together the two theorems make the return
maneuver stance-free: whatever shape fits, the walk is on the work's bands, both of
which the peel invariant holds open. -/
theorem peel_service_lateral {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State}
    {X T : Finset Pos} {ℓ yT : ℤ} {dX dT : ℕ} {b bT : Pos} {d : ℤ × ℤ}
    (hI : Inv schematic σ) (hI' : Inv schematic σ')
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hrs : ∀ S ∈ remaining, S ∈ slices)
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (helig : PeelEligibleB Ext schematic slices remaining X)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ) (h0 : 0 ≤ ℓ)
    (hconn : SliceConn X) (hb : b ∈ X)
    (hσ' : σ'.built = σ.built ∪ X) (hfeet' : σ'.feet = b.up)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hXnot : X ∉ remaining')
    (hcov : ∀ S ∈ remaining, S = X ∨ S ∈ remaining')
    (hTr : T ∈ remaining')
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT) (h0T : 0 ≤ yT)
    (hconnT : SliceConn T)
    (hdT : HasLeaveRank Ext schematic slices (yT + 1) T dT)
    (he : yT + 1 ≤ ℓ + 1)
    (hfit : ShapeFits schematic σ' bT (.lateral d)) (hbT : bT ∈ T)
    (hgatesT : ∀ p ∈ T, ∀ q ∈ schematic, gateBox p q → q ∈ σ'.built) :
    ∃ (es : List Event) (σ'' : State),
      WalkRun Ext schematic (Inv schematic) σ' es σ'' ∧
      σ''.built = σ'.built ∪ T ∧ σ''.feet = bT.up ∧
      σ''.scaf = σ'.scaf ∧ blocky es := by
  have hXun : ∀ q ∈ X, q ∉ σ.built := hatomic.1 X hXr
  have hPS' : PeelSoundB Ext schematic slices remaining' σ' :=
    hPS.service hdisj hXs helig hσ' hsub hXnot
  have hatomic' : Atomic slices remaining' σ' := by
    constructor
    · intro U hU q hq
      have hUX : U ≠ X := fun h => hXnot (h ▸ hU)
      rw [hσ', Finset.mem_union]
      rintro (hbq | hbq)
      · exact hatomic.1 U (hsub U hU) q hq hbq
      · exact Finset.disjoint_left.mp (hdisj.forall (hrs U (hsub U hU)) hXs hUX) hq hbq
    · intro S hSs
      rcases hatomic.2 S hSs with hrem | hfull
      · rcases hcov S hrem with rfl | h
        · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_right _ hq
        · exact Or.inl h
      · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_left _ (hfull q hq)
  have hTun' : ∀ q ∈ T, q ∉ σ'.built := hatomic'.1 T hTr
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    intro r hr
    rcases Finset.mem_union.mp hr with h | h
    · exact hbuilt h
    · exact hXsub r h
  have hlowT := hPS'.reach_above hatomic' hTr hTlev hdT
  have htopT : ∀ q ∈ T, openCol σ' (yT + 1) q.col := by
    intro q hq
    have h := openCol_above_unbuilt hI'.gateSound (hTsub q hq)
      (by rw [hTlev q hq]; exact h0T) (hTun' q hq)
    rwa [hTlev q hq] at h
  obtain ⟨qc, hqc, hescT⟩ :=
    peel_enter_above hbuilt' hext h0T htopT hlowT hdT.1
  have hE := hPS.leave hatomic hdisj hXs hXr hXlev hdX hσ'
  have hwalk₀ : Walk Ext σ' b.up (colPos qc.col (yT + 1)) :=
    return_maneuver hI.gateSound hbuilt hext h0 hXsub hXlev hXun hconn hσ' hb
      hE hdX.1 hescT he
  have hwalkS : Walk Ext σ' σ'.feet (((Shape.lateral d).support bT).up) := by
    rw [hfeet']
    exact mount_lateral hI' habove hfit hbT hqc hTsub hTlev hTun' hconnT hwalk₀
  have hair' : ∀ p ∈ T, ¬ σ'.solid p := by
    intro p hp
    rintro (h | h | h)
    · have h1 := habove p (hTsub p hp)
      omega
    · exact hTun' p hp h
    · exact hI'.scafFree p h (hTsub p hp)
  have hdesc : ((Shape.lateral d).support bT).y < σ'.feet.y := by
    rw [hfeet']
    have h1 := hTlev bT hbT
    have h2 := hXlev b hb
    simp only [Shape.support, Pos.side_y, Pos.up_y, h2]
    omega
  exact hfit.executeBlocks habove (fun q hq => hTsub q hq) hbT (hTlev bT hbT) hTlev hair'
    hgatesT (fun c hc => by simp [Shape.cells] at hc) hI' hdesc (.walk hwalkS) hconnT

/-- **The continuation service.** `X` just landed and completed `T`'s gates, with the
seed `s ∈ X` in some block's gate box — the proximity unlock. The freshness shield is
derived, not assumed: anything solid with `s` in its gate box would have waited for `s`
(placed moments ago), and `X`'s own scaffolds sit too low to intrude. `shape_fresh` then
pins a shape to the seed, the player walks atop `X` from the landing to the seed's top —
no exterior, no flood, entry level with the feet — and executes it; or the shape's
pillar is dirty and `T` visibly waits (`Waiting`, the suspension track). -/
theorem peel_continue {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ σ' : State}
    {X T : Finset Pos} {ℓ yT : ℤ} {b s bT : Pos}
    (hI : Inv schematic σ) (hI' : Inv schematic σ')
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ)
    (hXun : ∀ q ∈ X, q ∉ σ.built)
    (hconn : SliceConn X)
    (hσ' : σ'.built = σ.built ∪ X) (hfeet' : σ'.feet = b.up)
    (hscafNew : ∀ p ∈ σ'.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ ℓ))
    (hb : b ∈ X) (hs : s ∈ X)
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT)
    (hTun' : ∀ q ∈ T, q ∉ σ'.built)
    (hTclosed : ∀ a ∈ T, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ T)
    (hbT : bT ∈ T) (hgb : gateBox bT s)
    (hgatesT : ∀ p ∈ T, ∀ q ∈ schematic, gateBox p q → q ∈ σ'.built)
    (hconnT : SliceConn T) :
    (∃ (es : List Event) (σ'' : State),
      WalkRun Ext schematic (Inv schematic) σ' es σ'' ∧
      σ''.built = σ'.built ∪ T ∧ (∃ bP ∈ T, σ''.feet = bP.up) ∧
      σ''.scaf = σ'.scaf ∧ blocky es) ∨
    Waiting schematic σ' T := by
  have h0 : 0 ≤ ℓ := by
    have h1 := habove b (hXsub b hb)
    have h2 := hXlev b hb
    omega
  have hsy : s.y = ℓ := hXlev s hs
  have hshield : ∀ c, gateBox c s → ¬ σ'.solid c := by
    intro c hgc
    have hcy : s.y < c.y := gateBox_strictly_below hgc
    rintro (h1 | h1 | h1)
    · omega
    · rw [hσ', Finset.mem_union] at h1
      rcases h1 with h1 | h1
      · exact hXun s hs (hI.gateSound c (Or.inl h1) s (hXsub s hs) hgc)
      · have := hXlev c h1
        omega
    · rcases hscafNew c h1 with h2 | h2
      · exact hXun s hs (hI.gateSound c (Or.inr h2) s (hXsub s hs) hgc)
      · have := h2.2
        omega
  have hgate'' : ∀ b' ∈ T, ∀ q ∈ schematic, gateBox b' q → σ'.solid q :=
    fun b' hb' q hq hgq => Or.inr (Or.inl (hgatesT b' hb' q hq hgq))
  have hssolid : σ'.solid s :=
    Or.inr (Or.inl (by rw [hσ']; exact Finset.mem_union_right _ hs))
  obtain ⟨b₃, hb₃, sh₃, hfit₃, hsupp₃⟩ :=
    shape_fresh hgate'' hTclosed hshield hbT hssolid hgb
  by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q ∈ schematic, gateBox c q → q ∈ σ'.built
  · left
    have htop : ∀ r ∈ X, openCol σ' (ℓ + 1) r.col := by
      intro r hrX
      have h := openCol_above_completed hI.gateSound hσ' (hXsub r hrX)
        (by rw [hXlev r hrX]; exact h0) (hXun r hrX)
        (fun t htX => by rw [hXlev t htX, hXlev r hrX])
      rwa [hXlev r hrX] at h
    have hwalkS : Walk Ext σ' σ'.feet ((sh₃.support b₃).up) := by
      rw [hfeet', hsupp₃]
      exact walk_atop htop hXlev hb (hconn b hb s hs)
    have hair' : ∀ p ∈ T, ¬ σ'.solid p := by
      intro p hp
      rintro (h1 | h1 | h1)
      · have h2 := habove p (hTsub p hp)
        omega
      · exact hTun' p hp h1
      · exact hI'.scafFree p h1 (hTsub p hp)
    have hdesc : (sh₃.support b₃).y < σ'.feet.y := by
      rw [hsupp₃, hfeet']
      simp only [Pos.up_y, hXlev b hb]
      omega
    obtain ⟨es, σ'', hrun, h1, h2, h3, hbl⟩ :=
      hfit₃.executeBlocks habove (fun q hq => hTsub q hq) hb₃ (hTlev b₃ hb₃) hTlev hair'
        hgatesT hcl hI' hdesc (.walk hwalkS) hconnT
    exact ⟨es, σ'', hrun, h1, ⟨b₃, hb₃, h2⟩, h3, hbl⟩
  · right
    push Not at hcl
    obtain ⟨c, hc, q', hq', hgq', hq'nb⟩ := hcl
    exact ⟨b₃, hb₃, sh₃, hfit₃, c, hc, q', hq', hgq', hq'nb⟩

/-- **The wake altitude.** A reserved direct support lies exactly one level below its
ring: when the dangerous hold drains at `lvl R - 1` and the reserve is finally placed,
the placing stance is the drain's landing plane itself — and the ring unlocks with the
player standing on its seed. No unlock arrives above the feet. -/
theorem reserved_below {R : Finset Pos} {b c : Pos}
    (hb : b ∈ R) (hlev : ∀ q ∈ R, q.y = lvl R) (hplus : inPlus b c) :
    c.down.y = lvl R - 1 := by
  have h1 := inPlus_y hplus
  have h2 := hlev b hb
  simp only [Pos.down_y]
  omega



/-- **Re-entry at a built support's leave plane.** Placements at a slice's own level
never touch the band above it, so a built slice's escape corridor persists: the same
flood data that carried the player out over `X` when it completed carries them back in
later, as long as everything erased at `X`'s rank is still unbuilt (`hE`, at the current
state) and the rows over `X` stayed clear (`htop`). The player departs the just-placed
`X'` as usual, descends outside, walks in over `X` at `(ℓ + 1, ℓ + 2)`, crosses its top
to the seed, and executes the ring's shape resting on it — the deferred, stanceless
unlock served from the very cell it was reserved on. -/
theorem peel_reenter {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ σ' : State}
    {X' X R : Finset Pos} {ℓ' ℓ yR : ℤ} {b : Pos} {E' E : Set Pos} {bR s : Pos}
    {sh : Shape}
    (hI : Inv schematic σ) (hI' : Inv schematic σ')
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0' : 0 ≤ ℓ')
    (hX'sub : ∀ q ∈ X', q ∈ schematic) (hX'lev : ∀ q ∈ X', q.y = ℓ')
    (hX'un : ∀ q ∈ X', q ∉ σ.built)
    (hconn' : SliceConn X')
    (hσ' : σ'.built = σ.built ∪ X') (hfeet' : σ'.feet = b.up) (hb : b ∈ X')
    (hE' : ∀ q ∈ E', q ∉ σ'.built)
    (htouch' : LeaveTouched Ext schematic (ℓ' + 1) E' X')
    (hXlev : ∀ q ∈ X, q.y = ℓ) (h0 : 0 ≤ ℓ)
    (hconn : SliceConn X)
    (hE : ∀ q ∈ E, q ∉ σ'.built)
    (htouch : LeaveTouched Ext schematic (ℓ + 1) E X)
    (htop : ∀ q ∈ X, openCol σ' (ℓ + 1) q.col)
    (he : ℓ + 1 ≤ ℓ' + 1)
    (hs : s ∈ X)
    (hfit : ShapeFits schematic σ' bR sh) (hbR : bR ∈ R)
    (hsupp : sh.support bR = s)
    (hRsub : ∀ q ∈ R, q ∈ schematic) (hRlev : ∀ q ∈ R, q.y = yR)
    (hRun' : ∀ q ∈ R, q ∉ σ'.built)
    (hgatesR : ∀ p ∈ R, ∀ q ∈ schematic, gateBox p q → q ∈ σ'.built)
    (hcgate : ∀ c ∈ sh.cells bR, ∀ q ∈ schematic, gateBox c q → q ∈ σ'.built)
    (hconnR : SliceConn R) :
    ∃ (es : List Event) (σ'' : State),
      WalkRun Ext schematic (Inv schematic) σ' es σ'' ∧
      σ''.built = σ'.built ∪ R ∧ σ''.feet = bR.up ∧
      σ''.scaf = σ'.scaf ∧ blocky es := by
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    intro r hr
    rcases Finset.mem_union.mp hr with h | h
    · exact hbuilt h
    · exact hX'sub r h
  obtain ⟨qc, hqc, hesc⟩ := peel_enter_above hbuilt' hext h0 htop hE htouch
  have hwalk₀ : Walk Ext σ' b.up (colPos qc.col (ℓ + 1)) :=
    return_maneuver hI.gateSound hbuilt hext h0' hX'sub hX'lev hX'un hconn' hσ' hb
      hE' htouch' hesc he
  have hquc : qc.up = colPos qc.col (ℓ + 1) := by
    ext <;> simp [Pos.up, hXlev qc hqc]
  have hwalkS : Walk Ext σ' σ'.feet ((sh.support bR).up) := by
    rw [hfeet', hsupp]
    refine Walk.trans ?_ (walk_atop htop hXlev hqc (hconn qc hqc s hs))
    rw [hquc]
    exact hwalk₀
  have hair' : ∀ p ∈ R, ¬ σ'.solid p := by
    intro p hp
    rintro (h1 | h1 | h1)
    · have h2 := habove p (hRsub p hp)
      omega
    · exact hRun' p hp h1
    · exact hI'.scafFree p h1 (hRsub p hp)
  have hdesc : (sh.support bR).y < σ'.feet.y := by
    rw [hsupp, hfeet']
    simp only [Pos.up_y, hX'lev b hb]
    have := hXlev s hs
    omega
  exact hfit.executeBlocks habove (fun q hq => hRsub q hq) hbR (hRlev bR hbR) hRlev hair'
    hgatesR hcgate hI' hdesc (.walk hwalkS) hconnR

/-- **The wake service, seeded form.** `X` — the ring's last drain — just completed
at level `ℓ` with the player atop it. Pending ring `R` two above is gates-complete,
and its head band `ℓ + 1` both ranks the ring at `r` and is `X`'s escape plane at
`dX`, with `r < dX` — the dangerous hold, at the very moment it drains. Every cell of
the band's erasure up to `dX` is unbuilt: a built band slice of shallower rank would
violate the body invariant against `X`'s own outstanding leave charge, so the ring's
own touch corridor survived `X`'s entire pendency. The player departs `X` as usual,
descends outside, walks that corridor in at `(ℓ + 1, ℓ + 2)` — ending in the seed's
stance column itself — and executes the ring's shape whose entry stance that is (the
gap in a ring column, or the two-tall diagonal beside one): the wake serves the ring
one below its approach band, with no reserve ever having been kept. -/
theorem peel_wake {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ σ' : State}
    {X R : Finset Pos} {ℓ : ℤ} {dX r : ℕ} {b bR c : Pos} {sh : Shape}
    (hI : Inv schematic σ) (hI' : Inv schematic σ')
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c', Ext c' → ∀ yy : ℤ, colPos c' yy ∉ schematic)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ) (h0 : 0 ≤ ℓ)
    (hconn : SliceConn X) (hb : b ∈ X)
    (hσ' : σ'.built = σ.built ∪ X) (hfeet' : σ'.feet = b.up)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hRsub : ∀ q ∈ R, q ∈ schematic) (hRlev : ∀ q ∈ R, q.y = ℓ + 2)
    (hRun' : ∀ q ∈ R, q ∉ σ'.built)
    (hrd : r < dX)
    (hflood : FloodReach Ext schematic (ℓ + 1)
      (erasedUpTo Ext schematic slices (ℓ + 1) (r + 1)) c.col)
    (hbR : bR ∈ R)
    (hfit : ShapeFits schematic σ' bR sh)
    (hclean : ∀ cc ∈ sh.cells bR, ∀ q ∈ schematic, gateBox cc q → q ∈ σ'.built)
    (hgates : ∀ p ∈ R, ∀ q ∈ schematic, gateBox p q → q ∈ σ'.built)
    (hstance : (sh.support bR).up = colPos c.col (ℓ + 1))
    (hconnR : SliceConn R) :
    ∃ (es : List Event) (σ'' : State),
      WalkRun Ext schematic (Inv schematic) σ' es σ'' ∧
      σ''.built = σ'.built ∪ R ∧ σ''.feet = bR.up ∧
      σ''.scaf = σ'.scaf ∧ blocky es := by
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    exact Finset.union_subset hbuilt fun q hq => hXsub q hq
  have hXun : ∀ q ∈ X, q ∉ σ.built := hatomic.1 X hXr
  -- the corridor of `X`'s escape rank is unbuilt, before and after the landing
  have hE : ∀ q ∈ erasedUpTo Ext schematic slices (ℓ + 1) dX, q ∉ σ'.built := by
    intro q hq
    obtain ⟨S', hS', hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
    have hSX : S' ≠ X := by
      rintro rfl
      obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
      have := hXlev q₂ hq₂
      omega
    rw [hσ', Finset.mem_union]
    rintro (hbq | hbq)
    · rcases hatomic.2 S' hS' with hrem | hfull
      · exact hatomic.1 S' hrem q hqS' hbq
      · have := hPS S' hS' hfull (ℓ + 1) p' hpeel' X hXr dX
          (Or.inr ⟨fun q₃ hq₃ => by have := hXlev q₃ hq₃; omega, hdX⟩)
        omega
    · exact Finset.disjoint_left.mp (hdisj.forall hS' hXs hSX) hqS' hbq
  -- the ring's touch corridor is contained in it and open in the live state
  have hesc : Escape Ext σ' (ℓ + 1) c.col :=
    (hflood.mono (erasedUpTo_mono (by omega : r + 1 ≤ dX))).escape (by omega) hbuilt'
      hE hext
  -- out over `X`, down outside, in along the corridor to the stance column itself
  have hwalk0 : Walk Ext σ' b.up (colPos c.col (ℓ + 1)) :=
    return_maneuver hI.gateSound hbuilt hext h0 hXsub hXlev hXun hconn hσ' hb hE hdX.1
      hesc (le_refl _)
  have hair' : ∀ p ∈ R, ¬ σ'.solid p := by
    intro p hp
    rintro (h1 | h1 | h1)
    · have := habove p (hRsub p hp)
      omega
    · exact hRun' p hp h1
    · exact hI'.scafFree p h1 (hRsub p hp)
  have hdesc : (sh.support bR).y < σ'.feet.y := by
    have h1 : (sh.support bR).up.y = ℓ + 1 := by rw [hstance, colPos_y]
    rw [hfeet']
    simp only [Pos.up_y] at h1 ⊢
    rw [hXlev b hb]
    omega
  refine hfit.executeBlocks habove (fun q hq => hRsub q hq) hbR (hRlev bR hbR) hRlev
    hair' hgates hclean hI' hdesc ?_ hconnR
  rw [hfeet', hstance]
  exact .walk hwalk0

/-! ## The conforming class: the strategy is a black box

The completion obligation is quantified over an arbitrary strategy. At every state the
menu is the set of `Conforming` choices — the Java's rules, verbatim, and NOTHING
else — and every invariant must be re-established whichever entry is picked. No lemma
in this development may constrain which conforming entry the strategy chooses.

In particular, ordering the pending slices by level ("3d printer order") is never an
acceptable assumption, neither as the strategy nor as an additional conforming rule.
It instantly discharges every obligation — nothing is ever standing above the work,
everything below the minimum pending level is built, `Waiting` is unreachable, every
corridor is open by pure altitude — and that is exactly why it validates nothing: the
load-bearing rules (the reservation above all) are never exercised, and the build
order is unshippable (two towers would be joined by a scaffolding bridge at every
single level).

The rules, from the Java plus the two agreed alterations: the plus gate (`Gates`);
body-band peel eligibility (`PeelEligibleB` — the alteration deleting the leave-rank
check and with it the excuse machinery); a clean fitting shape entered at or below the
feet (`ShapeFits`, pillar gates built, support strictly below the feet); the `maxY`
preemption guard in its `approachY = blockpos.y` reading (`WalkReach` — a slice's
approach band is its own level, one higher for a side stance); and the last-gate
reservation with its gap-seed exemption (the `horriblePeelAscendCounterexample`
alteration: a conforming placement leaves every ring that stays dangerously held —
via a drain other than the placement itself — with an unbuilt gate cell, unless the
ring is `GapSeeded` and carries its own wake).

Three suspension mechanisms complement the rules, and each revives covered. A *held*
slice — unlocked but body-ineligible, some pending charge deeper in a band it meets —
claims no altitude: the guard exempts it (pinning the player on work the ledger
forbids placing would deadlock against the holder's own chain), it keeps a clean
fitting shape (`Serviceable`), and its revival is a theorem: with no scaffolds
standing between placements a pending slice admits no side stance
(`ShapeFits.ground_of_pending`), so its approach is its own band, and the last
holder's landing always covers it — except when the holder is a leave charge in the
head band, which is exactly a drain. For a drained ring the mechanisms split by
geometry: a ring without its own wake stays *reserved* — locked, its dangerous wake
converted into a fresh unlock with the stance on the seed — while a gap-seeded ring
may lose its last reserve and revives *ripe* (`Ripe`): the head-band revival hands the
strategy the finished walk-run through the ring's own touch corridor (`peel_wake`), or
the gap pillar's dirty gates park it as `Waiting`. And a slice the reservation itself
forbids placing is *frozen* (`Frozen`): guard-exempt like the others, it thaws at the
ring's last foreign drain's landing, which covers its approach. Suspension for what is
already unlocked, the reservation for what must not unlock, the wake for what can
serve itself, the freeze for what the reservation defers — none replaces another.

Proven below: an arbitrary conforming choice preserves the entire ledger —
`PeelSoundB` (`Conforming.psound`), `Atomic` (`Atomic.service`), the reservation
(`Conforming.reserved`) — and is walk-realizable (`Conforming.serve`); the five-arm
delivery invariant survives every choice (`WalkSched.service`): reachable slices ride
the guard and `WalkReach.mono`, suspended ones `waiting_evolve_walk`, held ones keep
their shape and revive at the last holder's landing, a fresh unlock's seed shape rests
on the slice that unlocked it, and a ripe ring is served the moment it is picked. And
progress: the menu is never empty (`WalkSched.progress`), unconditionally — the
maximal-level pending slice among those free of all three suspensions is a conforming
available entry, and the bottom witness is never frozen (`bottom_thaw`, a level
comparison once reserves are direct supports). Completion closes the tower: the
induction over the class step
(`WalkSched.complete`), fed by the ground-served first placement from the exterior
start (`WalkSched.init`), gives `walk_buildable_conforming` — however the black-box
strategy chooses, the walk run finishes the schematic. And the slicer section at the
end of the file computes that theorem's inputs from the schematic itself — the
flood-fill components, their structure, and every band rank — so the final statement,
`buildable_on_foot`, assumes only the physical premise: blocks at or above ground,
each with a potential support in its own gate box, and a start outside and above. -/

/-- Every cell of a good slice sits at the slice's level. -/
theorem GoodSlice.lvl_lev {schematic S : Finset Pos} (h : GoodSlice schematic S) :
    ∀ q ∈ S, q.y = lvl S := by
  obtain ⟨b, hb⟩ := h.nonempty
  have hl : lvl S = b.y := lvl_eq hb fun p hp => h.level p hp b hb
  intro q hq
  rw [hl]
  exact h.level q hq b hb

@[simp] theorem approachY_direct (b : Pos) : approachY .direct b = b.y := rfl

@[simp] theorem approachY_gap (b : Pos) : approachY .gap b = b.y := rfl

@[simp] theorem approachY_lateral (d : ℤ × ℤ) (b : Pos) :
    approachY (.lateral d) b = b.y + 1 := rfl

@[simp] theorem approachY_diag1 (d : ℤ × ℤ) (b : Pos) : approachY (.diag1 d) b = b.y := rfl

@[simp] theorem approachY_diag2 (d : ℤ × ℤ) (b : Pos) : approachY (.diag2 d) b = b.y := rfl

/-- **Walk-reachability is monotone in band form.** Growing the world promotes a
reachable slice's shape; the only promotion that *raises* the approach band
(diag→lateral) rests on the intruding scaffold, whose level the placement bounds — so
the approach stays at or below the landing band. `h ≤ H` covers the untouched shapes,
`L + 1 ≤ H` the promoted ones. -/
theorem WalkReach.mono {schematic : Finset Pos} {σ σ' : State} {T : Finset Pos}
    {h H L : ℤ}
    (hbuilt : σ.built ⊆ σ'.built) (hscaf : σ.scaf ⊆ σ'.scaf)
    (hbs : σ'.built ⊆ schematic)
    (hnewscaf : ∀ p ∈ σ'.scaf, p ∉ σ.scaf → p.y ≤ L)
    (hh : h ≤ H) (hL : L + 1 ≤ H)
    (hd : WalkReach schematic σ T h) : WalkReach schematic σ' T H := by
  obtain ⟨b, hb, sh, hfit, hclean, hy⟩ := hd
  have hblocked : ∀ c, freeCell schematic σ c → σ'.solid c → c.y ≤ L := by
    intro c hfree hsol
    rcases hsol with h0 | h0 | h0
    · exact absurd (Or.inl h0) hfree.1
    · exact absurd (hbs h0) hfree.2
    · by_cases hc : c ∈ σ.scaf
      · exact absurd (Or.inr (Or.inr hc)) hfree.1
      · exact hnewscaf c h0 hc
  cases sh with
  | direct =>
    refine ⟨b, hb, .direct, ⟨trivial, State.solid_mono hbuilt hscaf hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc⟩,
      fun c hc => by simp [Shape.cells] at hc, ?_⟩
    simp only [approachY_direct] at hy ⊢
    omega
  | lateral d =>
    refine ⟨b, hb, .lateral d, ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc⟩,
      fun c hc => by simp [Shape.cells] at hc, ?_⟩
    simp only [approachY_lateral] at hy ⊢
    omega
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid b.down
    · refine ⟨b, hb, .direct, ⟨trivial, hsol, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc, ?_⟩
      simp only [approachY_gap] at hy
      simp only [approachY_direct]
      omega
    · refine ⟨b, hb, .gap,
        ⟨trivial, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩, ?_, ?_⟩
      · intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
      · simp only [approachY_gap] at hy ⊢
        omega
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid (b.side d)
    · refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hsol, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc, ?_⟩
      have h1 : (b.side d).y ≤ L := hblocked _ hcell hsol
      simp only [Pos.side_y] at h1
      simp only [approachY_lateral]
      omega
    · refine ⟨b, hb, .diag1 d,
        ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩, ?_, ?_⟩
      · intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
      · simp only [approachY_diag1] at hy ⊢
        omega
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hs2 : σ'.solid (b.side d)
    · refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hs2, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc, ?_⟩
      have h1 : (b.side d).y ≤ L := hblocked _ hcell2 hs2
      simp only [Pos.side_y] at h1
      simp only [approachY_lateral]
      omega
    · by_cases hs1 : σ'.solid ((b.side d).down)
      · refine ⟨b, hb, .diag1 d, ⟨hfit.hdir, hs1, ?_⟩, ?_, ?_⟩
        · intro c hc
          simp only [Shape.cells, List.mem_singleton] at hc
          subst hc
          exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          simp only [Shape.cells, List.mem_singleton] at hc
          subst hc
          exact hbuilt (hclean _ (by simp [Shape.cells]) q hq hgq)
        · simp only [approachY_diag2] at hy
          simp only [approachY_diag1]
          omega
      · refine ⟨b, hb, .diag2 d,
          ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩, ?_, ?_⟩
        · intro c hc
          simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
          rcases hc with rfl | rfl
          · exact ⟨hs1, hcell1.2⟩
          · exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          exact hbuilt (hclean c hc q hq hgq)
        · simp only [approachY_diag2] at hy ⊢
          omega

/-- **Anchored accessibility rides the span.** The player's position after every block
is forced — feet atop the block just placed — so "everything pending stays accessible"
is judged from that anchor, never from hidden planner state (a built-set alone cannot
carry it: the same cells with a different last placement can strand the player). At the
serve, `Conforming.preempt` asserts every other unlocked, unsuspended pending slice is
walk-reachable at the landing plane `bT.y + 1`; this transfers to *every* placement
instant inside the served slice's span: the feet plane is constant there (each cell of
the slice tops out at the same level), the built set only grows by schematic cells, and
any transient pillar scaffold sits at or below `bT.y` (`Shape.cells_y_le`), so
`WalkReach.mono` carries the witness. A slice guarded only by the wide arm keeps its
anchored fact instead: the no-strand judgment at the span's end state — exactly where
the next decision happens. Slices that unlock or wake *mid-span* are the continuation
forms — their seed rests on the gate-completing prefix cell — handled at the service
boundary today (`waiting_evolve_walk`, `Cont`); naming them per-block is the
block-state induction's remaining work. -/
theorem span_access {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ σ' : State}
    {T T' : Finset Pos} {bT : Pos} {sh : Shape}
    (hc : Conforming Ext schematic slices remaining σ T bT sh)
    (hgrow : σ.built ⊆ σ'.built) (hbs' : σ'.built ⊆ schematic)
    (hscafsub : σ.scaf ⊆ σ'.scaf)
    (hnew : ∀ p ∈ σ'.scaf, p ∉ σ.scaf → p.y ≤ bT.y)
    (hT' : T' ∈ remaining) (hne : T' ≠ T)
    (hg : Gates schematic σ.built T')
    (hnw : ¬ Waiting schematic σ T')
    (hnh : ¬ Held Ext schematic slices remaining T')
    (hnf : ¬ Frozen Ext schematic slices remaining σ.built T') :
    WalkReach schematic σ' T' (bT.y + 1) ∨
    AccessAll Ext schematic ⟨σ.built ∪ T, σ.scaf, bT.up⟩ T' := by
  rcases hc.preempt T' hT' hne hg hnw hnh hnf with hP | hP
  · exact Or.inl (hP.mono hgrow hscafsub hbs' hnew le_rfl le_rfl)
  · exact Or.inr hP

/-- **Waiting slices evolve safely, in band form.** After a placement at level `L`, a
waiting slice is walk-reachable at the landing band (promoted onto the scaffold that
blocked its pillar, or woken by its blocker landing with its approach band at or below
the landing), or its blocker just landed with the approach one above the landing — in
which case its support stands cardinally beside the landed blocker at level `L` and the
stance is one step off the fresh slice's top (`Cont`) — or it is still waiting. -/
theorem waiting_evolve_walk {schematic : Finset Pos} {σ σ' : State} {T'' ST : Finset Pos}
    {L : ℤ} (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ)
    (hbuiltEq : σ'.built = σ.built ∪ ST)
    (hST : ∀ p ∈ ST, p.y = L)
    (hSTsub : ∀ p ∈ ST, p ∈ schematic)
    (hscafsub : σ.scaf ⊆ σ'.scaf)
    (hscafNew : ∀ p ∈ σ'.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ L))
    (hW : Waiting schematic σ T'') :
    WalkReach schematic σ' T'' (L + 1) ∨ Cont schematic σ' ST T'' ∨
      Waiting schematic σ' T'' := by
  obtain ⟨b, hb, sh, hfit, c₀, hc₀, q₀, hq₀, hgq₀, hq₀nb⟩ := hW
  have hbuilt : σ.built ⊆ σ'.built := by
    rw [hbuiltEq]
    exact Finset.subset_union_left
  have hblocked : ∀ c, freeCell schematic σ c → σ'.solid c → c.y ≤ L := by
    intro c hfree hsol
    rcases hsol with h0 | h0 | h0
    · exact absurd (Or.inl h0) hfree.1
    · rw [hbuiltEq] at h0
      rcases Finset.mem_union.mp h0 with h0 | h0
      · exact absurd (Or.inr (Or.inl h0)) hfree.1
      · exact absurd (hSTsub c h0) hfree.2
    · rcases hscafNew c h0 with h1 | h1
      · exact absurd (Or.inr (Or.inr h1)) hfree.1
      · exact h1.2
  have hsupp_ne : ¬ σ.solid q₀ := by
    rintro (h1 | h1 | h1)
    · have := habove q₀ hq₀
      omega
    · exact hq₀nb h1
    · exact hI.scafFree q₀ h1 hq₀
  have hwake : (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ'.built) →
      q₀ ∈ ST ∧ (sh.support b).y ≤ L := by
    intro hcl
    have h5 := hcl c₀ hc₀ q₀ hq₀ hgq₀
    rw [hbuiltEq] at h5
    rcases Finset.mem_union.mp h5 with h5 | h5
    · exact absurd h5 hq₀nb
    · have h6 := hST q₀ h5
      have h7 := dirt_bound habove hI hfit hc₀ hq₀ hgq₀ hq₀nb
      exact ⟨h5, by omega⟩
  cases sh with
  | direct => simp [Shape.cells] at hc₀
  | lateral d => simp [Shape.cells] at hc₀
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid b.down
    · left
      refine ⟨b, hb, .direct, ⟨trivial, hsol, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc, ?_⟩
      have h1 := hblocked _ hcell hsol
      simp only [Pos.down_y] at h1
      simp only [approachY_direct]
      omega
    · have hfit' : ShapeFits schematic σ' b .gap := by
        refine ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_⟩
        intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      by_cases hcl : ∀ c ∈ (Shape.gap).cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ'.built
      · obtain ⟨hq₀ST, hsy⟩ := hwake hcl
        simp only [Shape.support, Pos.down_y] at hsy
        by_cases hlow : b.y ≤ L + 1
        · exact Or.inl ⟨b, hb, .gap, hfit', hcl, by simp only [approachY_gap]; omega⟩
        · -- the blocker landed at `L` beside the support: one step off the fresh top
          right; left
          refine ⟨b, hb, .gap, hfit', hcl, Or.inr ?_⟩
          have hq₀y : q₀.y = L := hST q₀ hq₀ST
          have hc₀' : c₀ = b.down := by
            have h := hc₀
            simp only [Shape.cells, List.mem_singleton] at h
            exact h
          rw [hc₀'] at hgq₀
          obtain ⟨c, hcp, hq⟩ := hgq₀
          have hcy : c.y = b.y - 1 := by
            have h := inPlus_y hcp
            simp only [Pos.down_y] at h
            omega
          rcases hq with rfl | rfl
          · rcases hcp with hcb | ⟨e, he, rfl⟩
            · exfalso
              apply hsupp_ne
              have hqe : c.down = Shape.gap.support b := by
                rw [hcb]
                rfl
              rw [hqe]
              exact hfit.hsupp
            · obtain ⟨e', he', hinv⟩ := dirs_neg he
              refine ⟨((b.down).side e).down, hq₀ST, e', he', ?_⟩
              rw [show ((b.down).side e).down = (b.down.down).side e from rfl, hinv]
              rfl
          · exfalso
            simp only [Pos.down_y] at hq₀y
            omega
      · right; right
        push Not at hcl
        obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
        exact ⟨b, hb, .gap, hfit', c, hc, q, hq, hgq, hqnb⟩
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid (b.side d)
    · left
      refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hsol, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc, ?_⟩
      have h1 := hblocked _ hcell hsol
      simp only [Pos.side_y] at h1
      simp only [approachY_lateral]
      omega
    · have hfit' : ShapeFits schematic σ' b (.diag1 d) := by
        refine ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_⟩
        intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      by_cases hcl : ∀ c ∈ (Shape.diag1 d).cells b, ∀ q ∈ schematic,
          gateBox c q → q ∈ σ'.built
      · obtain ⟨-, hsy⟩ := hwake hcl
        refine Or.inl ⟨b, hb, .diag1 d, hfit', hcl, ?_⟩
        simp only [Shape.support, Pos.down_y, Pos.side_y] at hsy
        simp only [approachY_diag1]
        omega
      · right; right
        push Not at hcl
        obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
        exact ⟨b, hb, .diag1 d, hfit', c, hc, q, hq, hgq, hqnb⟩
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hs2 : σ'.solid (b.side d)
    · left
      refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hs2, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc, ?_⟩
      have h1 := hblocked _ hcell2 hs2
      simp only [Pos.side_y] at h1
      simp only [approachY_lateral]
      omega
    · by_cases hs1 : σ'.solid ((b.side d).down)
      · have hfit' : ShapeFits schematic σ' b (.diag1 d) := by
          refine ⟨hfit.hdir, hs1, ?_⟩
          intro c hc
          simp only [Shape.cells, List.mem_singleton] at hc
          subst hc
          exact ⟨hs2, hcell2.2⟩
        by_cases hcl : ∀ c ∈ (Shape.diag1 d).cells b, ∀ q ∈ schematic,
            gateBox c q → q ∈ σ'.built
        · refine Or.inl ⟨b, hb, .diag1 d, hfit', hcl, ?_⟩
          have h1 := hblocked _ hcell1 hs1
          simp only [Pos.down_y, Pos.side_y] at h1
          simp only [approachY_diag1]
          omega
        · right; right
          push Not at hcl
          obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
          exact ⟨b, hb, .diag1 d, hfit', c, hc, q, hq, hgq, hqnb⟩
      · have hfit' : ShapeFits schematic σ' b (.diag2 d) := by
          refine ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_⟩
          intro c hc
          simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
          rcases hc with rfl | rfl
          · exact ⟨hs1, hcell1.2⟩
          · exact ⟨hs2, hcell2.2⟩
        by_cases hcl : ∀ c ∈ (Shape.diag2 d).cells b, ∀ q ∈ schematic,
            gateBox c q → q ∈ σ'.built
        · obtain ⟨hq₀ST, hsy⟩ := hwake hcl
          simp only [Shape.support, Pos.down_y, Pos.side_y] at hsy
          by_cases hlow : b.y ≤ L + 1
          · exact Or.inl ⟨b, hb, .diag2 d, hfit', hcl, by simp only [approachY_diag2]; omega⟩
          · right; left
            refine ⟨b, hb, .diag2 d, hfit', hcl, Or.inr ?_⟩
            have hq₀y : q₀.y = L := hST q₀ hq₀ST
            have hc₀' : c₀ = (b.side d).down ∨ c₀ = b.side d := by
              have h := hc₀
              simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at h
              exact h
            rcases hc₀' with hc₀' | hc₀' <;> rw [hc₀'] at hgq₀ <;>
              obtain ⟨c, hcp, hq⟩ := hgq₀
            · -- the blocker gates the lower pillar cell: it sits in the `c.down` row
              have hcy : c.y = b.y - 1 := by
                have h := inPlus_y hcp
                simp only [Pos.down_y, Pos.side_y] at h
                omega
              rcases hq with rfl | rfl
              · rcases hcp with hcb | ⟨e, he, rfl⟩
                · exfalso
                  apply hsupp_ne
                  have hqe : c.down = (Shape.diag2 d).support b := by
                    rw [hcb]
                    rfl
                  rw [hqe]
                  exact hfit.hsupp
                · obtain ⟨e', he', hinv⟩ := dirs_neg he
                  refine ⟨(((b.side d).down).side e).down, hq₀ST, e', he', ?_⟩
                  rw [show (((b.side d).down).side e).down
                        = (((b.side d).down).down).side e from rfl, hinv]
                  rfl
              · exfalso
                simp only [Pos.down_y] at hq₀y
                omega
            · -- the blocker gates the upper pillar cell: it sits in the `c.down.down` row
              have hcy : c.y = b.y := by
                have h := inPlus_y hcp
                simp only [Pos.side_y] at h
                omega
              rcases hq with rfl | rfl
              · exfalso
                simp only [Pos.down_y] at hq₀y
                omega
              · rcases hcp with hcb | ⟨e, he, rfl⟩
                · exfalso
                  apply hsupp_ne
                  have hqe : c.down.down = (Shape.diag2 d).support b := by
                    rw [hcb]
                    rfl
                  rw [hqe]
                  exact hfit.hsupp
                · obtain ⟨e', he', hinv⟩ := dirs_neg he
                  refine ⟨((b.side d).side e).down.down, hq₀ST, e', he', ?_⟩
                  rw [show ((b.side d).side e).down.down
                        = (((b.side d).down.down)).side e from rfl, hinv]
                  rfl
        · right; right
          push Not at hcl
          obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
          exact ⟨b, hb, .diag2 d, hfit', c, hc, q, hq, hgq, hqnb⟩

/-- A hold survives growing the menu it is stated against. -/
theorem Held.mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {T : Finset Pos}
    (h : Held Ext schematic slices remaining' T)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) :
    Held Ext schematic slices remaining T := by
  obtain ⟨y, r, hr, U, hU, hUT, d, hch, hrd⟩ := h
  exact ⟨y, r, hr, U, hsub U hU, hUT, d, hch, hrd⟩

/-- Not held is exactly body-eligible. -/
theorem not_held_iff_elig {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {T : Finset Pos} :
    ¬ Held Ext schematic slices remaining T ↔
      PeelEligibleB Ext schematic slices remaining T := by
  constructor
  · intro h y r hr U hU hUT d hch
    by_contra hlt
    exact h ⟨y, r, hr, U, hU, hUT, d, hch, by omega⟩
  · rintro helig ⟨y, r, hr, U, hU, hUT, d, hch, hviol⟩
    have h1 := helig y r hr U hU hUT d hch
    omega

/-- Serviceability is monotone: growing the world promotes the shape, and the promoted
shape's pillar gates are a subset of the old ones. -/
theorem Serviceable.mono {schematic : Finset Pos} {σ σ' : State} {T : Finset Pos}
    (hbuilt : σ.built ⊆ σ'.built) (hscaf : σ.scaf ⊆ σ'.scaf)
    (h : Serviceable schematic σ T) : Serviceable schematic σ' T := by
  obtain ⟨b, hb, sh, hfit, hclean⟩ := h
  cases sh with
  | direct =>
    exact ⟨b, hb, .direct, ⟨trivial, State.solid_mono hbuilt hscaf hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc⟩, fun c hc => by simp [Shape.cells] at hc⟩
  | lateral d =>
    exact ⟨b, hb, .lateral d, ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc⟩, fun c hc => by simp [Shape.cells] at hc⟩
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid b.down
    · exact ⟨b, hb, .direct, ⟨trivial, hsol, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc⟩
    · refine ⟨b, hb, .gap, ⟨trivial, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩, ?_⟩
      · intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid (b.side d)
    · exact ⟨b, hb, .lateral d, ⟨hfit.hdir, hsol, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc⟩
    · refine ⟨b, hb, .diag1 d,
        ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩, ?_⟩
      · intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hs2 : σ'.solid (b.side d)
    · exact ⟨b, hb, .lateral d, ⟨hfit.hdir, hs2, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc⟩
    · by_cases hs1 : σ'.solid ((b.side d).down)
      · refine ⟨b, hb, .diag1 d, ⟨hfit.hdir, hs1, ?_⟩, ?_⟩
        · intro c hc
          simp only [Shape.cells, List.mem_singleton] at hc
          subst hc
          exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          simp only [Shape.cells, List.mem_singleton] at hc
          subst hc
          exact hbuilt (hclean _ (by simp [Shape.cells]) q hq hgq)
      · refine ⟨b, hb, .diag2 d,
          ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩, ?_⟩
        · intro c hc
          simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
          rcases hc with rfl | rfl
          · exact ⟨hs1, hcell1.2⟩
          · exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          exact hbuilt (hclean c hc q hq hgq)

/-- **A fitting shape on pending work is ground or a lateral over a scaffold.** A
fitting lateral's support beside a pending block cannot be ground (the block sits at or
above the plane) and cannot be built schematic at the block's own level (a slice-mate
by closure, pending) — only a standing scaffold remains. This is the port-ready form:
in the persistent-pillar world the scaffold arm is real — Java's d1 mint places its
pillar beside the dependent at the block's own level and serves it from the perch atop
(the side-place whose floor is the pillar). The scaffold arm reports its shape's empty cell
set, because `lateral` is the only shape it is reachable through: a scaffold-supported fit
on pending work owes no pillar cells, so the suspension it witnesses is always a standing
dependent and never a mint. -/
theorem ShapeFits.ground_or_scaf_lateral {schematic : Finset Pos} {σ : State}
    {T : Finset Pos} {b : Pos} {sh : Shape}
    (hfit : ShapeFits schematic σ b sh)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuiltSub : σ.built ⊆ schematic)
    (hb : b ∈ T) (hTsub : ∀ q ∈ T, q ∈ schematic)
    (hTun : ∀ q ∈ T, q ∉ σ.built)
    (hclosed : ∀ a ∈ T, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ T) :
    (sh.support b).y < b.y ∨ (sh.support b ∈ σ.scaf ∧ sh.cells b = []) := by
  cases sh with
  | lateral d =>
    refine Or.inr ⟨?_, rfl⟩
    have hsupp : σ.solid (b.side d) := hfit.hsupp
    rcases hsupp with h | h | h
    · exfalso
      have h1 := habove b (hTsub b hb)
      simp only [Pos.side_y] at h
      omega
    · exfalso
      have h1 : b.side d ∈ T :=
        hclosed b hb _ (hbuiltSub h) (by simp only [Pos.side_y]) ⟨d, hfit.hdir, rfl⟩
      exact hTun _ h1 h
    · exact h
  | direct => exact Or.inl (by simp only [Shape.support, Pos.down_y]; omega)
  | gap => exact Or.inl (by simp only [Shape.support, Pos.down_y]; omega)
  | diag1 d => exact Or.inl (by simp only [Shape.support, Pos.down_y, Pos.side_y]; omega)
  | diag2 d => exact Or.inl (by simp only [Shape.support, Pos.down_y, Pos.side_y]; omega)

/-- **No side stances on pending work, scaffold-free form.** With no scaffolds standing
between placements the lateral arm is empty: every fitting shape on a pending slice is
a ground shape — support strictly below the block, approach level with the work. -/
theorem ShapeFits.ground_of_pending {schematic : Finset Pos} {σ : State} {T : Finset Pos}
    {b : Pos} {sh : Shape}
    (hfit : ShapeFits schematic σ b sh)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuiltSub : σ.built ⊆ schematic)
    (hscafE : σ.scaf = ∅)
    (hb : b ∈ T) (hTsub : ∀ q ∈ T, q ∈ schematic)
    (hTun : ∀ q ∈ T, q ∉ σ.built)
    (hclosed : ∀ a ∈ T, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ T) :
    (sh.support b).y < b.y := by
  rcases hfit.ground_or_scaf_lateral habove hbuiltSub hb hTsub hTun hclosed with h | h
  · exact h
  · rw [hscafE] at h
    exact absurd h.1 (Finset.notMem_empty _)

/-- A ground shape's approach is the block's own band. -/
theorem approachY_eq_of_ground {sh : Shape} {b : Pos} (h : (sh.support b).y < b.y) :
    approachY sh b = b.y := by
  cases sh with
  | lateral d =>
    exfalso
    simp only [Shape.support, Pos.side_y] at h
    omega
  | direct => rfl
  | gap => rfl
  | diag1 d => rfl
  | diag2 d => rfl

/-- A dangerous hold survives shrinking the menu it is stated against: the drain
pending in the smaller list is pending in the larger. -/
theorem DangerHold.mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {R : Finset Pos}
    (h : DangerHold Ext schematic slices remaining' R)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) :
    DangerHold Ext schematic slices remaining R := by
  obtain ⟨U, hU, hdr⟩ := h
  exact ⟨U, hsub U hU, hdr⟩

/-- Atomicity is preserved by placing any whole pending slice. -/
theorem Atomic.service {slices remaining remaining' : List (Finset Pos)} {σ σ' : State}
    {T : Finset Pos}
    (hatomic : Atomic slices remaining σ)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrs : ∀ U ∈ remaining, U ∈ slices) (hTs : T ∈ slices)
    (hσ' : σ'.built = σ.built ∪ T)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hTnot : T ∉ remaining')
    (hcov : ∀ S ∈ remaining, S = T ∨ S ∈ remaining') :
    Atomic slices remaining' σ' := by
  constructor
  · intro U hU q hq
    have hUT : U ≠ T := fun h => hTnot (h ▸ hU)
    rw [hσ', Finset.mem_union]
    rintro (hbq | hbq)
    · exact hatomic.1 U (hsub U hU) q hq hbq
    · exact Finset.disjoint_left.mp (hdisj.forall (hrs U (hsub U hU)) hTs hUT) hq hbq
  · intro S hSs
    rcases hatomic.2 S hSs with hrem | hfull
    · rcases hcov S hrem with rfl | h
      · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_right _ hq
      · exact Or.inl h
    · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_left _ (hfull q hq)

/-- **The reservation survives any conforming choice.** Whichever entry the strategy
picks, every ring left dangerously held — necessarily via a drain other than the
choice, since the choice is no longer pending — still keeps a direct support unbuilt
or carries its own wake. -/
theorem Conforming.reserved {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State}
    {T : Finset Pos} {bT : Pos} {sh : Shape}
    (hc : Conforming Ext schematic slices remaining σ T bT sh)
    (hσ' : σ'.built = σ.built ∪ T)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hTnot : T ∉ remaining') :
    Reserved Ext schematic slices remaining' σ'.built := by
  intro R hR hdanger
  have hRT : R ≠ T := fun h => hTnot (h ▸ hR)
  obtain ⟨U, hU, hdr⟩ := hdanger
  have hUT : U ≠ T := fun h => hTnot (h ▸ hU)
  rcases hc.reserve R (hsub R hR) hRT ⟨U, hsub U hU, hUT, hdr⟩ with
    ⟨b', hb', c, hplus, hcs, hs1, hs2⟩ | hseed
  · refine Or.inl ⟨b', hb', c, hplus, hcs, ?_⟩
    rw [hσ', Finset.mem_union]
    rintro (h | h)
    · exact hs1 h
    · exact hs2 h
  · exact Or.inr hseed

/-- **The peel ledger survives any conforming choice**: eligibility is a conforming
rule, and eligibility is all the body invariant's preservation needs. -/
theorem Conforming.psound {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State}
    {T : Finset Pos} {bT : Pos} {sh : Shape}
    (hc : Conforming Ext schematic slices remaining σ T bT sh)
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B)) (hTs : T ∈ slices)
    (hσ' : σ'.built = σ.built ∪ T)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hTnot : T ∉ remaining') :
    PeelSoundB Ext schematic slices remaining' σ' :=
  hPS.service hdisj hTs hc.elig hσ' hsub hTnot

/-- **The walk realization of a conforming choice with a low approach**: whenever the
choice's approach band sits at or below the departure band, the walk exists — out over
the just-placed slice, around the exterior, in on the target's own band, down the
porch into the stance — with no assumption on how the strategy chose. Ground stances
discharge into `peel_service` on the reach band, side stances into
`peel_service_lateral` on the band above. The complementary case is the gap-shaped
fresh unlock — the block one above the feet but the stance exactly at them, the
ordinary jump place — served by `peel_continue` from the seed. A slice never unlocks
with its *stance* above the feet: the one configuration that would do so
(`DangerHold`) is either kept locked by the reservation or, gap-seeded, wakes with the
stance exactly at the drain's landing (`peel_wake`). -/
theorem Conforming.serve_low {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State}
    {X T : Finset Pos} {ℓ yT : ℤ} {dX dT dTL : ℕ} {b bT : Pos} {sh : Shape}
    (hc : Conforming Ext schematic slices remaining' σ' T bT sh)
    (hI : Inv schematic σ) (hI' : Inv schematic σ')
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrs : ∀ S ∈ remaining, S ∈ slices)
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (heligX : PeelEligibleB Ext schematic slices remaining X)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ) (h0 : 0 ≤ ℓ)
    (hconn : SliceConn X) (hb : b ∈ X)
    (hσ' : σ'.built = σ.built ∪ X) (hfeet' : σ'.feet = b.up)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hXnot : X ∉ remaining')
    (hcov : ∀ S ∈ remaining, S = X ∨ S ∈ remaining')
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT) (h0T : 0 ≤ yT)
    (hconnT : SliceConn T)
    (hpT : HasPeel Ext schematic slices yT T dT)
    (hdT : HasLeaveRank Ext schematic slices (yT + 1) T dTL)
    (happroach : approachY sh bT ≤ ℓ + 1) :
    ∃ (es : List Event) (σ'' : State),
      WalkRun Ext schematic (Inv schematic) σ' es σ'' ∧
      σ''.built = σ'.built ∪ T ∧ σ''.feet = bT.up ∧
      σ''.scaf = σ'.scaf ∧ blocky es := by
  have hbTy : bT.y = yT := hTlev bT hc.block
  have hlat_or : (∃ d, sh = .lateral d) ∨
      ((sh.support bT).y < bT.y ∧ approachY sh bT = bT.y) := by
    cases sh with
    | lateral d => exact Or.inl ⟨d, rfl⟩
    | direct => exact Or.inr ⟨by simp only [Shape.support, Pos.down_y]; omega, rfl⟩
    | gap => exact Or.inr ⟨by simp only [Shape.support, Pos.down_y]; omega, rfl⟩
    | diag1 d =>
      exact Or.inr ⟨by simp only [Shape.support, Pos.down_y, Pos.side_y]; omega, rfl⟩
    | diag2 d =>
      exact Or.inr ⟨by simp only [Shape.support, Pos.down_y, Pos.side_y]; omega, rfl⟩
  rcases hlat_or with ⟨d, rfl⟩ | ⟨hground, happ⟩
  · have he : yT + 1 ≤ ℓ + 1 := by
      have h1 : approachY (.lateral d) bT = bT.y + 1 := rfl
      omega
    exact peel_service_lateral hI hI' habove hbuilt hext hdisj hrs hPS hatomic hXs hXr
      heligX hXsub hXlev h0 hconn hb hσ' hfeet' hdX hsub hXnot hcov hc.mem hTsub hTlev
      h0T hconnT hdT he hc.fit hc.block hc.gates.1
  · have he : yT ≤ ℓ + 1 := by omega
    exact peel_service hI hI' habove hbuilt hext hdisj hrs hPS hatomic hXs hXr heligX
      hXsub hXlev h0 hconn hb hσ' hfeet' hdX hsub hXnot hcov hc.mem hTsub hTlev h0T
      hconnT hpT he hc.fit hc.block hground hc.gates.1 hc.clean

/-- **The walk realization of an arbitrary conforming choice.** The menu offers only
stances the player can actually reach: an approach band at or below the feet — the
exterior return, `Conforming.serve_low` — or a support on or beside the just-placed
slice — the continuation: walk the fresh top, step onto the stance. Only the two-below
supports (gap and low diagonal) ever need the continuation; every other shape's stance
beside the fresh slice is already level with the feet. Whichever entry the black-box
strategy picked, the run exists. -/
theorem Conforming.serve {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State}
    {X T : Finset Pos} {ℓ yT : ℤ} {dX dT dTL : ℕ} {b bT : Pos} {sh : Shape}
    (hc : Conforming Ext schematic slices remaining' σ' T bT sh)
    (hI : Inv schematic σ) (hI' : Inv schematic σ')
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrs : ∀ S ∈ remaining, S ∈ slices)
    (hPS : PeelSoundB Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (heligX : PeelEligibleB Ext schematic slices remaining X)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ) (h0 : 0 ≤ ℓ)
    (hconn : SliceConn X) (hb : b ∈ X)
    (hσ' : σ'.built = σ.built ∪ X) (hfeet' : σ'.feet = b.up)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hXnot : X ∉ remaining')
    (hcov : ∀ S ∈ remaining, S = X ∨ S ∈ remaining')
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT) (h0T : 0 ≤ yT)
    (hconnT : SliceConn T)
    (hpT : HasPeel Ext schematic slices yT T dT)
    (hdT : HasLeaveRank Ext schematic slices (yT + 1) T dTL)
    (hentry : approachY sh bT ≤ σ'.feet.y ∨
      sh.support bT ∈ X ∨ ∃ x ∈ X, ∃ d ∈ dirs, sh.support bT = x.side d) :
    ∃ (es : List Event) (σ'' : State),
      WalkRun Ext schematic (Inv schematic) σ' es σ'' ∧
      σ''.built = σ'.built ∪ T ∧ σ''.feet = bT.up ∧
      σ''.scaf = σ'.scaf ∧ blocky es := by
  have hfeety : σ'.feet.y = ℓ + 1 := by
    rw [hfeet']
    simp only [Pos.up_y, hXlev b hb]
  by_cases happ : approachY sh bT ≤ ℓ + 1
  · exact hc.serve_low hI hI' habove hbuilt hext hdisj hrs hPS hatomic hXs hXr heligX
      hXsub hXlev h0 hconn hb hσ' hfeet' hdX hsub hXnot hcov hTsub hTlev h0T hconnT
      hpT hdT happ
  · -- the continuation entry: the stance is on or beside the fresh slice
    have hcont : sh.support bT ∈ X ∨ ∃ x ∈ X, ∃ d ∈ dirs, sh.support bT = x.side d := by
      rcases hentry with h | h
      · exact absurd (by omega : approachY sh bT ≤ ℓ + 1) happ
      · exact h
    have hXun : ∀ q ∈ X, q ∉ σ.built := hatomic.1 X hXr
    have hTun' : ∀ q ∈ T, q ∉ σ'.built := by
      intro q hq
      have hTrem : T ∈ remaining := hsub T hc.mem
      have hTX : T ≠ X := fun h => hXnot (h ▸ hc.mem)
      rw [hσ', Finset.mem_union]
      rintro (h1 | h1)
      · exact hatomic.1 T hTrem q hq h1
      · exact Finset.disjoint_left.mp (hdisj.forall (hrs T hTrem) hXs hTX) hq h1
    have htop : ∀ r ∈ X, openCol σ' (ℓ + 1) r.col := by
      intro r hrX
      have h := openCol_above_completed hI.gateSound hσ' (hXsub r hrX)
        (by rw [hXlev r hrX]; exact h0) (hXun r hrX)
        (fun t htX => by rw [hXlev t htX, hXlev r hrX])
      rwa [hXlev r hrX] at h
    have hsy : (sh.support bT).y = ℓ := by
      rcases hcont with hin | ⟨x, hx, d', hd', heq⟩
      · exact hXlev _ hin
      · rw [heq, Pos.side_y]
        exact hXlev x hx
    -- only the two-below supports have their approach above the feet
    have hstance2 : (sh.support bT).up ∉ σ'.built ∧ (sh.support bT).up.up ∉ σ'.built := by
      cases sh with
      | direct =>
        exfalso
        simp only [Shape.support, Pos.down_y] at hsy
        exact happ (by simp only [approachY_direct]; omega)
      | lateral d' =>
        exfalso
        simp only [Shape.support, Pos.side_y] at hsy
        exact happ (by simp only [approachY_lateral]; omega)
      | diag1 d' =>
        exfalso
        simp only [Shape.support, Pos.down_y, Pos.side_y] at hsy
        exact happ (by simp only [approachY_diag1]; omega)
      | gap =>
        constructor
        · have he : (Shape.gap.support bT).up = bT.down := by
            change bT.down.down.up = bT.down
            rw [Pos.down_up]
          rw [he]
          have hpc := hc.fit.hcells bT.down (by simp [Shape.cells])
          exact fun h => hpc.1 (Or.inr (Or.inl h))
        · have he : (Shape.gap.support bT).up.up = bT := by
            change bT.down.down.up.up = bT
            rw [Pos.down_up, Pos.down_up]
          rw [he]
          exact hTun' bT hc.block
      | diag2 d' =>
        constructor
        · have he : ((Shape.diag2 d').support bT).up = (bT.side d').down := by
            change (bT.side d').down.down.up = (bT.side d').down
            rw [Pos.down_up]
          rw [he]
          have hpc := hc.fit.hcells ((bT.side d').down) (by simp [Shape.cells])
          exact fun h => hpc.1 (Or.inr (Or.inl h))
        · have he : ((Shape.diag2 d').support bT).up.up = bT.side d' := by
            change (bT.side d').down.down.up.up = bT.side d'
            rw [Pos.down_up, Pos.down_up]
          rw [he]
          have hpc := hc.fit.hcells (bT.side d') (by simp [Shape.cells])
          exact fun h => hpc.1 (Or.inr (Or.inl h))
    have hwalkS : Walk Ext σ' σ'.feet ((sh.support bT).up) := by
      rw [hfeet']
      rcases hcont with hin | ⟨x, hx, d', hd', heq⟩
      · exact walk_atop htop hXlev hb (hconn b hb _ hin)
      · refine Walk.step (walk_atop htop hXlev hb (hconn b hb x hx)) ?_ ?_ ?_
        · rw [Pos.up_col, Pos.up_col, heq]
          exact colAdj_side x hd'
        · have h1 := hXlev x hx
          simp only [Pos.up_y, hsy, h1]
        · refine ⟨by simp only [Pos.up_y, hsy]; omega, ?_, ?_⟩
          · exact hstance2.1
          · exact hstance2.2
    have hair' : ∀ p ∈ T, ¬ σ'.solid p := by
      intro p hp
      rintro (h1 | h1 | h1)
      · have h2 := habove p (hTsub p hp)
        omega
      · exact hTun' p hp h1
      · exact hI'.scafFree p h1 (hTsub p hp)
    have hdesc : (sh.support bT).y < σ'.feet.y := by
      rw [hfeety, hsy]
      omega
    exact hc.fit.executeBlocks habove (fun q hq => hTsub q hq) hc.block (hTlev bT hc.block)
      hTlev hair' hc.gates.1 hc.clean hI' hdesc (.walk hwalkS) hconnT

/-- **The class invariant.** The scheduler core (cover, atomicity, the run invariant),
the peel ledger (`PeelSoundB`), the reservation, the band-form delivery — every
unlocked pending slice is walk-reachable at the feet, in continuation off the
just-placed slice `X`, visibly waiting, or accessible from the feet by climb-and-return
(the anchored no-strand arm, `AccessAll`) — and the departure pack around `X`. The
strategy is a black box over the `Conforming` menu; nothing here names an order. -/
structure WalkSched (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (X : Finset Pos) (σ : State) : Prop where
  inv : Inv schematic σ
  builtSub : σ.built ⊆ schematic
  cover : ∀ q ∈ schematic, q ∉ σ.built → ∃ T ∈ remaining, q ∈ T
  rsub : ∀ U ∈ remaining, U ∈ slices
  rdisj : remaining.Pairwise (fun A B => Disjoint A B)
  atomic : Atomic slices remaining σ
  psound : PeelSoundB Ext schematic slices remaining σ
  scafEmpty : σ.scaf = ∅
  reserved : Reserved Ext schematic slices remaining σ.built
  deliv : ∀ T ∈ remaining, Gates schematic σ.built T →
    WalkReach schematic σ T σ.feet.y ∨ Cont schematic σ X T ∨ Waiting schematic σ T ∨
      ((Held Ext schematic slices remaining T ∨
        Frozen Ext schematic slices remaining σ.built T) ∧
        Serviceable schematic σ T) ∨
      Ripe Ext schematic σ T ∨
      (Serviceable schematic σ T ∧ AccessAll Ext schematic σ T)
  depart : ∃ (σ₀ : State) (ℓ : ℤ) (b : Pos) (dX : ℕ),
    Inv schematic σ₀ ∧ σ₀.built ⊆ schematic ∧
    X ∈ slices ∧ (∀ q ∈ X, q.y = ℓ) ∧ 0 ≤ ℓ ∧
    PeelSoundB Ext schematic slices (X :: remaining) σ₀ ∧
    Atomic slices (X :: remaining) σ₀ ∧
    PeelEligibleB Ext schematic slices (X :: remaining) X ∧
    X ∉ remaining ∧
    σ.built = σ₀.built ∪ X ∧ b ∈ X ∧ σ.feet = b.up ∧
    HasLeaveRank Ext schematic slices (ℓ + 1) X dX

/-- **The class step.** Whichever conforming, available entry the black-box strategy
picks, the walk exists (`Conforming.serve`) and the entire invariant is re-established
around the landing: the ledger by the choice's own rules, and delivery by the guard
plus band monotonicity (previously reachable), band-form waiting evolution (suspended),
or the seed shape resting on the just-placed slice (freshly unlocked). -/
theorem WalkSched.service {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {X T : Finset Pos} {σ : State}
    {bT : Pos} {sh : Shape}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : WalkSched Ext schematic slices remaining X σ)
    (hc : Conforming Ext schematic slices remaining σ T bT sh)
    (hentry : approachY sh bT ≤ σ.feet.y ∨
      sh.support bT ∈ X ∨ (∃ x ∈ X, ∃ d ∈ dirs, sh.support bT = x.side d) ∨
      ∃ (es : List Event) (σ' : State),
        WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = σ.built ∪ T ∧ σ'.feet = bT.up ∧ σ'.scaf = σ.scaf ∧ blocky es) :
    ∃ (pre post : List (Finset Pos)) (es : List Event) (σ' : State),
      remaining = pre ++ T :: post ∧
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      WalkSched Ext schematic slices (pre ++ post) T σ' := by
  obtain ⟨σ₀, ℓ, b, dX, hI₀, hbuilt₀, hXs, hXlev, h0, hPS₀, hatomic₀, heligX, hXnot,
    hσ, hbX, hfeet, hdX⟩ := hW.depart
  have hTs : T ∈ slices := hW.rsub T hc.mem
  have hgoodT := hgood T hTs
  have hTsub : ∀ q ∈ T, q ∈ schematic := hgoodT.sub
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have hTconn : SliceConn T := hconnS T hTs
  have h0T : 0 ≤ lvl T := by
    obtain ⟨w, hw⟩ := hgoodT.nonempty
    have h1 := habove w (hTsub w hw)
    have h2 := hTlev w hw
    omega
  obtain ⟨dT, hpT⟩ := hrkP T hTs
  obtain ⟨dTL, hdT⟩ := hrkL T hTs
  have hXsub : ∀ q ∈ X, q ∈ schematic := (hgood X hXs).sub
  have hXconn : SliceConn X := hconnS X hXs
  have hrsX : ∀ S ∈ X :: remaining, S ∈ slices := by
    intro S hS
    rcases List.mem_cons.mp hS with rfl | h
    · exact hXs
    · exact hW.rsub S h
  have hserve := fun hent => hc.serve hI₀ hW.inv habove hbuilt₀ hext hdisj hrsX hPS₀
    hatomic₀ hXs List.mem_cons_self heligX hXsub hXlev h0 hXconn hbX hσ hfeet hdX
    (fun U hU => List.mem_cons_of_mem _ hU) hXnot (fun S hS => List.mem_cons.mp hS)
    hTsub hTlev h0T hTconn hpT hdT hent
  obtain ⟨es, σ', hrun, hbuilt', hfeet', hscafeq, hbl⟩ :
      ∃ (es : List Event) (σ' : State),
        WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = σ.built ∪ T ∧ σ'.feet = bT.up ∧ σ'.scaf = σ.scaf ∧ blocky es := by
    rcases hentry with h | h | h | h
    · exact hserve (Or.inl h)
    · exact hserve (Or.inr (Or.inl h))
    · exact hserve (Or.inr (Or.inr h))
    · exact h
  have hscafsub : σ.scaf ⊆ σ'.scaf := fun p hp => hscafeq.symm ▸ hp
  have hscafnew : ∀ p ∈ σ'.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ lvl T) :=
    fun p hp => Or.inl (hscafeq ▸ hp)
  have hbTy : bT.y = lvl T := hTlev bT hc.block
  have hfeety' : σ'.feet.y = lvl T + 1 := by
    rw [hfeet']
    simp only [Pos.up_y, hbTy]
  have hbuiltmono : σ.built ⊆ σ'.built := by
    rw [hbuilt']
    exact Finset.subset_union_left
  have hbuiltSub' : σ'.built ⊆ schematic := by
    rw [hbuilt']
    exact Finset.union_subset hW.builtSub fun p hp => hTsub p hp
  have hnewscaf : ∀ p ∈ σ'.scaf, p ∉ σ.scaf → p.y ≤ lvl T := by
    intro p hp hnp
    rcases hscafnew p hp with h | h
    · exact absurd h hnp
    · exact h.2
  obtain ⟨pre, post, hsplit⟩ := List.append_of_mem hc.mem
  have hmem_pp : ∀ U, U ∈ pre ++ post → U ∈ remaining := by
    intro U hU
    rw [hsplit]
    rcases List.mem_append.mp hU with h | h
    · exact List.mem_append.mpr (Or.inl h)
    · exact List.mem_append.mpr (Or.inr (List.mem_cons_of_mem _ h))
  have hcov_split : ∀ S ∈ remaining, S = T ∨ S ∈ pre ++ post := by
    intro S hS
    rw [hsplit] at hS
    rcases List.mem_append.mp hS with h | h
    · exact Or.inr (List.mem_append.mpr (Or.inl h))
    · rcases List.mem_cons.mp h with rfl | h
      · exact Or.inl rfl
      · exact Or.inr (List.mem_append.mpr (Or.inr h))
  have hmem_cons : ∀ U, U ∈ T :: (pre ++ post) → U ∈ remaining := by
    intro U hU
    rcases List.mem_cons.mp hU with rfl | hU
    · exact hc.mem
    · exact hmem_pp U hU
  have hTnotpp : T ∉ pre ++ post := by
    intro hmem
    have hrd := hW.rdisj
    rw [hsplit] at hrd
    have hpairs := List.pairwise_append.mp hrd
    have hTT : Disjoint T T := by
      rcases List.mem_append.mp hmem with h | h
      · exact hpairs.2.2 T h T List.mem_cons_self
      · exact (List.pairwise_cons.mp hpairs.2.1).1 T h
    obtain ⟨w, hw⟩ := hgoodT.nonempty
    exact (Finset.disjoint_left.mp hTT hw) hw
  have hatomic' : Atomic slices (pre ++ post) σ' :=
    Atomic.service hW.atomic hdisj hW.rsub hTs hbuilt' hmem_pp hTnotpp hcov_split
  refine ⟨pre, post, es, σ', hsplit, hrun, hbl, ?_⟩
  refine ⟨hrun.last_inv, hbuiltSub', ?_,
    fun U hU => hW.rsub U (hmem_pp U hU), ?_, hatomic',
    hc.psound hW.psound hdisj hTs hbuilt' hmem_pp hTnotpp,
    by rw [hscafeq]; exact hW.scafEmpty,
    hc.reserved hbuilt' hmem_pp hTnotpp, ?_, ?_⟩
  · -- cover
    intro q hq hqb
    rw [hbuilt'] at hqb
    have h1 : q ∉ σ.built := fun h => hqb (Finset.mem_union_left _ h)
    have h2 : q ∉ T := fun h => hqb (Finset.mem_union_right _ h)
    obtain ⟨U, hU, hqU⟩ := hW.cover q hq h1
    rcases hcov_split U hU with rfl | h
    · exact absurd hqU h2
    · exact ⟨U, h, hqU⟩
  · -- rdisj
    have hrd := hW.rdisj
    rw [hsplit] at hrd
    have hpairs := List.pairwise_append.mp hrd
    refine List.pairwise_append.mpr ⟨hpairs.1, (List.pairwise_cons.mp hpairs.2.1).2, ?_⟩
    intro a ha b' hb'
    exact hpairs.2.2 a ha b' (List.mem_cons_of_mem T hb')
  · -- delivery, re-established around the landing
    intro T' hT' hg'
    have hT'mem : T' ∈ remaining := hmem_pp T' hT'
    have hT'ne : T' ≠ T := fun h => hTnotpp (h ▸ hT')
    by_cases hgOld : Gates schematic σ.built T'
    · by_cases hWt : Waiting schematic σ T'
      · -- suspended: evolves in band form
        rcases waiting_evolve_walk habove hW.inv hbuilt' hTlev hTsub hscafsub
            hscafnew hWt with h | h | h
        · left
          rw [hfeety']
          exact h
        · right; left
          exact h
        · right; right; left
          exact h
      · have hserv : Serviceable schematic σ T' := by
          rcases hW.deliv T' hT'mem hgOld with hR | hC | hWt' | hH | hRp | hA
          · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
            exact ⟨b', hb', sh', hfit', hclean'⟩
          · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hC
            exact ⟨b', hb', sh', hfit', hclean'⟩
          · exact absurd hWt' hWt
          · exact hH.2
          · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hRp
            exact ⟨b', hb', sh', hfit', hclean'⟩
          · exact hA.1
        have hserv' : Serviceable schematic σ' T' := hserv.mono hbuiltmono hscafsub
        have hgoodT' := hgood T' (hW.rsub T' hT'mem)
        have hT'lev : ∀ q ∈ T', q.y = lvl T' := hgoodT'.lvl_lev
        have hT'un' : ∀ q ∈ T', q ∉ σ'.built := hatomic'.1 T' hT'
        have harm1 : lvl T' ≤ σ'.feet.y → WalkReach schematic σ' T' σ'.feet.y := by
          intro hle
          obtain ⟨b', hb', sh', hfit', hclean'⟩ := hserv'
          have hground' := hfit'.ground_of_pending habove hbuiltSub'
            (by rw [hscafeq]; exact hW.scafEmpty) hb' hgoodT'.sub hT'un'
            hgoodT'.closed
          refine ⟨b', hb', sh', hfit', hclean', ?_⟩
          rw [approachY_eq_of_ground hground']
          have hb'y : b'.y = lvl T' := hT'lev b' hb'
          omega
        by_cases hHeld : Held Ext schematic slices remaining T'
        · -- held: the clean shape rides along until the last holder completes and
          -- the landing covers the ground approach — the revival; a slice may also
          -- freeze on the way, and then it simply stays suspended
          by_cases hsusp' : Held Ext schematic slices (pre ++ post) T' ∨
              Frozen Ext schematic slices (pre ++ post) σ'.built T'
          · right; right; right; left
            exact ⟨hsusp', hserv'⟩
          · have hHeld' : ¬ Held Ext schematic slices (pre ++ post) T' :=
              fun h => hsusp' (Or.inl h)
            -- revived: the last holder was `T` itself
            obtain ⟨y, r, hr, U, hU, hUT, d, hch, hrd⟩ := hHeld
            have hUeq : U = T := by
              rcases hcov_split U hU with h | h
              · exact h
              · exact absurd ⟨y, r, hr, U, h, hUT, d, hch, hrd⟩ hHeld'
            obtain ⟨cc, cc', -, -, ss, hssT', -, hssy⟩ := hr.1
            have hlvlT' : lvl T' = ss.y := (hT'lev ss hssT').symm
            rcases hch with ⟨hUlev, -⟩ | ⟨hUlev, hlr⟩
            · -- a reach-form holder sits at the band's level: the landing is one above
              refine Or.inl (harm1 ?_)
              obtain ⟨w, hw⟩ := hgoodT.nonempty
              have h1 := hUlev w (hUeq.symm ▸ hw)
              have h2 := hTlev w hw
              omega
            · -- a leave-form holder: at the reach band the landing is level with the
              -- approach; at the head band it is the dangerous wake — the ring holds
              -- no reserve (its gates are complete), so the reservation invariant says
              -- it carries its own: a gap seed on its head-band touch corridor
              obtain ⟨w, hw⟩ := hgoodT.nonempty
              have h1 := hUlev w (hUeq.symm ▸ hw)
              have h2 := hTlev w hw
              rcases hssy with hss | hss
              · exact Or.inl (harm1 (by omega))
              · have hyT' : y = lvl T' - 1 := by omega
                have hdanger : DangerHold Ext schematic slices remaining T' :=
                  ⟨T, hc.mem, r, d, hyT' ▸ hr,
                    fun q hq => by have h3 := hTlev q hq; omega,
                    hyT' ▸ (hUeq ▸ hlr), hrd⟩
                rcases hW.reserved T' hT'mem hdanger with
                  ⟨bR, hbR, cP₀, hplus₀, hcs₀, hsnb⟩ | hseed
                · exact absurd (hgOld.1 bR hbR cP₀.down hcs₀ ⟨cP₀, hplus₀, Or.inl rfl⟩)
                    hsnb
                · -- the wake: the seed names a stance column of the ring's plus; the
                  -- fitting shape is the gap in a ring column (the seed block's own,
                  -- or a ring-mate's by same-level closure) or the two-tall diagonal
                  -- beside one — dirty, and the pillar waits on its blocker; clean,
                  -- and the run is already in hand
                  obtain ⟨r₂, hr₂, x, hx, cS, hplus, hflood, hcdns, hcdd⟩ := hseed
                  have hr₂r : r₂ = r := HasPeel.unique hr₂ (hyT' ▸ hr)
                  rw [hr₂r] at hflood
                  have hlvlT : lvl T = lvl T' - 2 := by omega
                  have hcy : cS.y = lvl T' := by
                    rcases hplus with heq | ⟨dP, hdP, heq⟩
                    · rw [heq]
                      exact hT'lev x hx
                    · rw [heq, Pos.side_y]
                      exact hT'lev x hx
                  have hfreeStance : freeCell schematic σ' cS.down := by
                    refine ⟨?_, hcdns⟩
                    rintro (h3 | h3 | h3)
                    · simp only [Pos.down_y, hcy] at h3
                      omega
                    · exact hcdns (hbuiltSub' h3)
                    · rw [hscafeq, hW.scafEmpty] at h3
                      exact absurd h3 (Finset.notMem_empty _)
                  have hsolidSupp : σ'.solid cS.down.down := by
                    rcases hcdd with hsch | hgnd
                    · exact Or.inr (Or.inl (hg'.1 x hx _ hsch ⟨cS, hplus, Or.inr rfl⟩))
                    · exact Or.inl hgnd
                  have hstanceEq : colPos cS.col (lvl T + 1) = cS.down := by
                    ext
                    · rfl
                    · simp only [Pos.down_y, hcy]
                      omega
                    · rfl
                  obtain ⟨bS, hbS, sh, hfitS, hstanceS⟩ :
                      ∃ bS ∈ T', ∃ sh : Shape, ShapeFits schematic σ' bS sh ∧
                        (sh.support bS).up = colPos cS.col (lvl T + 1) := by
                    by_cases hcS : cS ∈ schematic
                    · -- a ring column (the seed block's own, or a mate's by closure):
                      -- the gap shape in it
                      have hcT' : cS ∈ T' := by
                        rcases hplus with heq | ⟨dP, hdP, heq⟩
                        · rw [heq]
                          exact hx
                        · rw [heq]
                          exact hgoodT'.closed x hx _ (heq ▸ hcS) (Pos.side_y x dP)
                            ⟨dP, hdP, rfl⟩
                      refine ⟨cS, hcT', .gap, ⟨trivial, hsolidSupp, ?_⟩, ?_⟩
                      · intro cc₂ hcc₂
                        simp only [Shape.cells, List.mem_singleton] at hcc₂
                        subst hcc₂
                        exact hfreeStance
                      · rw [show (Shape.gap.support cS).up = cS.down by
                          simp [Shape.support]]
                        exact hstanceEq.symm
                    · -- a free side column: the two-tall diagonal beside the block
                      rcases hplus with heq | ⟨dP, hdP, heq⟩
                      · exact absurd (hgoodT'.sub x hx) (heq ▸ hcS)
                      · subst heq
                        refine ⟨x, hx, .diag2 dP, ⟨hdP, hsolidSupp, ?_⟩, ?_⟩
                        · intro cc₂ hcc₂
                          simp only [Shape.cells, List.mem_cons, List.not_mem_nil,
                            or_false] at hcc₂
                          rcases hcc₂ with rfl | rfl
                          · exact hfreeStance
                          · refine ⟨?_, hcS⟩
                            rintro (h3 | h3 | h3)
                            · simp only [Pos.side_y] at h3
                              have := hT'lev x hx
                              omega
                            · exact hcS (hbuiltSub' h3)
                            · rw [hscafeq, hW.scafEmpty] at h3
                              exact absurd h3 (Finset.notMem_empty _)
                        · rw [show ((Shape.diag2 dP).support x).up =
                              (x.side dP).down by simp [Shape.support]]
                          exact hstanceEq.symm
                  by_cases hcl : ∀ cc₂ ∈ sh.cells bS, ∀ q₂ ∈ schematic,
                      gateBox cc₂ q₂ → q₂ ∈ σ'.built
                  · -- ripe: `peel_wake` hands the strategy the finished run
                    right; right; right; right; left
                    refine ⟨bS, hbS, sh, hfitS, hcl, ?_, ?_⟩
                    · have h4 : (sh.support bS).up.y = lvl T + 1 := by
                        rw [hstanceS, colPos_y]
                      simp only [Pos.up_y] at h4
                      rw [hfeety']
                      omega
                    · have hdT' : HasLeaveRank Ext schematic slices (lvl T' - 1) T
                          dTL := by
                        rw [show lvl T' - 1 = lvl T + 1 by omega]
                        exact hdT
                      have hdeq : d = dTL :=
                        HasLeaveRank.unique (hyT' ▸ (hUeq ▸ hlr)) hdT'
                      have hflood' : FloodReach Ext schematic (lvl T + 1)
                          (erasedUpTo Ext schematic slices (lvl T + 1) (r + 1))
                          cS.col := by
                        rw [show lvl T + 1 = lvl T' - 1 by omega]
                        exact hflood
                      exact peel_wake hW.inv hrun.last_inv habove hW.builtSub hext
                        hdisj hW.psound hW.atomic hTs hc.mem hTsub hTlev h0T hTconn
                        hc.block hbuilt' hfeet' hdT hgoodT'.sub
                        (fun q hq => by have := hT'lev q hq; omega) hT'un'
                        (by omega) hflood' hbS hfitS hcl hg'.1 hstanceS
                        (hconnS T' (hW.rsub T' hT'mem))
                  · -- the seed's pillar waits on its blocker
                    right; right; left
                    push Not at hcl
                    obtain ⟨cc₂, hcc₂, q₂, hq₂, hgq₂, hq₂nb⟩ := hcl
                    exact ⟨bS, hbS, sh, hfitS, cc₂, hcc₂, q₂, hq₂, hgq₂, hq₂nb⟩
        · by_cases hFr : Frozen Ext schematic slices remaining σ.built T'
          · -- frozen: the reservation forbids placing it, so it claims no altitude —
            -- it stays suspended, or thaws because the placed slice was its ring's
            -- last foreign drain, whose landing plane covers the holder's approach
            by_cases hFr' : Frozen Ext schematic slices (pre ++ post) σ'.built T'
            · right; right; right; left
              exact ⟨Or.inr hFr', hserv'⟩
            · left
              refine harm1 ?_
              obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ :=
                hFr
              have hRnT : R ≠ T := by
                rintro rfl
                obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
                exact hsnb (hc.gates.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
              have hRpp : R ∈ pre ++ post := by
                rcases hcov_split R hRr with h | h
                · exact absurd h hRnT
                · exact h
              have hU₀T : U₀ = T := by
                rcases hcov_split U₀ hU₀r with h | h
                · exact h
                · exfalso
                  refine hFr' ⟨R, hRpp, hRT', ⟨U₀, h, hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
                  · obtain ⟨bR, hbR, cP, hplus, hcs, -, hsT'⟩ := hgex
                    exact ⟨bR, hbR, cP, hplus, hcs, hT'un' cP.down hsT', hsT'⟩
                  · intro bR hbR cP hplus hcs hsnb'
                    exact hall bR hbR cP hplus hcs fun h1 => hsnb' (hbuiltmono h1)
              obtain ⟨rR, dR, -, hTlev₂, -, -⟩ := hU₀T ▸ hdrU₀
              obtain ⟨w, hw⟩ := hgoodT.nonempty
              have h1 := hTlev₂ w hw
              have h2 := hTlev w hw
              obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩ := hgex
              have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
              have h3 : cP.down.y = lvl T' := hT'lev cP.down hsT'
              omega
          · -- unheld, unfrozen, not waiting: protected by the guard — moved by band
            -- monotonicity, or re-anchored at the landing by the no-strand arm, whose
            -- judged state is exactly the state the service lands in
            rcases hc.preempt T' hT'mem hT'ne hgOld hWt hHeld hFr with hP | hP
            · left
              exact WalkReach.mono hbuiltmono hscafsub hbuiltSub' hnewscaf
                (by omega) (by omega) hP
            · right; right; right; right; right
              refine ⟨hserv', ?_⟩
              have hσ'eq : σ' = (⟨σ.built ∪ T, σ.scaf, bT.up⟩ : State) :=
                State.ext hbuilt' hscafeq hfeet'
              rw [hσ'eq]
              exact hP
    · -- freshly unlocked: its last gate is `T` itself — the seed shape rests on it
      have hex : ∃ b₂ ∈ T', ∃ q ∈ schematic, gateBox b₂ q ∧ q ∉ σ.built := by
        exact not_gates_box hgOld
      obtain ⟨b₂, hb₂, q, hq, hgb, hqnb⟩ := hex
      have hqT : q ∈ T := by
        have h1 := hg'.1 b₂ hb₂ q hq hgb
        rw [hbuilt'] at h1
        rcases Finset.mem_union.mp h1 with h1 | h1
        · exact absurd h1 hqnb
        · exact h1
      have hqy : q.y = lvl T := hTlev q hqT
      have hshield : ∀ c, gateBox c q → ¬ σ'.solid c := by
        intro c hgc
        have hcy := gateBox_strictly_below hgc
        rintro (h1 | h1 | h1)
        · have := habove q hq
          omega
        · rw [hbuilt'] at h1
          rcases Finset.mem_union.mp h1 with h1 | h1
          · exact hqnb (hW.inv.gateSound c (Or.inl h1) q hq hgc)
          · have := hTlev c h1
            omega
        · rcases hscafnew c h1 with h1' | h1'
          · exact hqnb (hW.inv.gateSound c (Or.inr h1') q hq hgc)
          · have := h1'.2
            omega
      have hgatesolid : ∀ b' ∈ T', ∀ q' ∈ schematic, gateBox b' q' → σ'.solid q' :=
        fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg'.1 b' hb' q' hq' hgq'))
      have hqsolid : σ'.solid q := Or.inr (Or.inl (by
        rw [hbuilt']
        exact Finset.mem_union_right _ hqT))
      obtain ⟨b₃, hb₃, sh₃, hfit₃, hsupp₃⟩ :=
        shape_fresh hgatesolid (hgood T' (hW.rsub T' hT'mem)).closed hshield hb₂
          hqsolid hgb
      by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q' ∈ schematic, gateBox c q' → q' ∈ σ'.built
      · right; left
        exact ⟨b₃, hb₃, sh₃, hfit₃, hcl, Or.inl (by rw [hsupp₃]; exact hqT)⟩
      · right; right; left
        push Not at hcl
        obtain ⟨c, hc', q', hq', hgq', hq'nb⟩ := hcl
        exact ⟨b₃, hb₃, sh₃, hfit₃, c, hc', q', hq', hgq', hq'nb⟩
  · -- the departure pack around the landing
    refine ⟨σ, lvl T, bT, dTL, hW.inv, hW.builtSub, hTs, hTlev, h0T,
      ?_, ⟨?_, ?_⟩, ?_, hTnotpp, hbuilt', hc.block, hfeet', hdT⟩
    · exact fun W' hW' hWb y r hr U hU dd hch =>
        hW.psound W' hW' hWb y r hr U (hmem_cons U hU) dd hch
    · exact fun U hU => hW.atomic.1 U (hmem_cons U hU)
    · intro S hSs
      rcases hW.atomic.2 S hSs with hrem | hfull
      · rcases hcov_split S hrem with rfl | h
        · exact Or.inl List.mem_cons_self
        · exact Or.inl (List.mem_cons_of_mem _ h)
      · exact Or.inr hfull
    · exact fun y r hr U hU hUT dd hch => hc.elig y r hr U (hmem_cons U hU) hUT dd hch

/-- **The suspension-free witness at the bottom.** The pending slices of minimal
level hold a gates-complete, body-eligible, non-waiting member (`peel_progress`'s
witness): an unbuilt gate or a dirty pillar cell would gate on a pending slice
strictly below the minimum. Frozen-ness is the one suspension this does not settle —
that is the reservation's own geometry, and `bottom_thaw` settles it. -/
theorem min_level_unsuspended {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State}
    (hne : remaining ≠ [])
    (hgoodne : ∀ S ∈ remaining, S.Nonempty)
    (hlev : ∀ S ∈ remaining, ∀ q ∈ S, q.y = lvl S)
    (hcover : ∀ q ∈ schematic, q ∉ σ.built → ∃ T ∈ remaining, q ∈ T)
    (hrk : ∀ S ∈ remaining, ∃ d, HasPeel Ext schematic slices (lvl S) S d) :
    ∃ M ∈ remaining, Gates schematic σ.built M ∧
      PeelEligibleB Ext schematic slices remaining M ∧
      ¬ Waiting schematic σ M ∧ ∀ S ∈ remaining, lvl M ≤ lvl S := by
  obtain ⟨M, hM, hg, helig, hmin⟩ := peel_progress hne hgoodne hlev hcover hrk
  refine ⟨M, hM, hg, helig, ?_, hmin⟩
  rintro ⟨b, hb, sh, hfit, cc, hcc, q, hq, hgq, hqnb⟩
  obtain ⟨U, hU, hqU⟩ := hcover q hq hqnb
  have h1 := gateBox_strictly_below hgq
  have h2 := Shape.cells_y_le hcc
  have h3 := hlev M hM b hb
  have h4 := hlev U hU q hqU
  have h5 := hmin U hU
  omega

/-- **A drained ring with no direct supports is gap-seeded.** If nothing schematic
sits directly beneath any column of the ring's plus-dilated footprint, the head-band
flood one round past the ring's own rank walks the whole footprint unopposed — the
head row is the ring itself, erased whole at its rank, and the feet row is air by
hypothesis — and ends adjacent to the stance column over the depth-two support that
good-slice seeding guarantees (a depth-one seed would be a direct support, and ground
is out of reach at level one and above). This is why the direct-support reservation
never empties the menu: a drained ring either has a direct support to reserve or
carries its own wake. -/
theorem no_direct_support_seeded {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {R : Finset Pos} {r : ℕ}
    (hgoodR : GoodSlice schematic R) (hconnR : SliceConn R)
    (hRs : R ∈ slices)
    (h1R : 1 ≤ lvl R)
    (hrR : HasPeel Ext schematic slices (lvl R - 1) R r)
    (hnodir : ∀ b ∈ R, ∀ c, inPlus b c → c.down ∉ schematic) :
    GapSeeded Ext schematic slices R := by
  classical
  have hRlev : ∀ q ∈ R, q.y = lvl R := hgoodR.lvl_lev
  -- the ring erases whole at its own round
  have hRerased : ∀ x ∈ R, x ∈ erasedUpTo Ext schematic slices (lvl R - 1) (r + 1) :=
    fun x hx => mem_erasedUpTo_iff.mpr ⟨R, hRs, hx, r, Nat.lt_succ_self r, hrR⟩
  -- the touch column is walked one round after the touch
  obtain ⟨c₀, c₁, hfl₀, hadj₀, q₁, hq₁R, hq₁c, -⟩ := hrR.1
  have hflc₁ : FloodReach Ext schematic (lvl R - 1)
      (erasedUpTo Ext schematic slices (lvl R - 1) (r + 1)) c₁ := by
    refine .step (hfl₀.mono (erasedUpTo_mono (Nat.le_succ r))) hadj₀ ?_
    rintro (⟨h1, h2⟩ | ⟨h1, h2⟩)
    · refine hnodir q₁ hq₁R q₁ (Or.inl rfl) ?_
      have hcp : colPos c₁ (lvl R - 1) = q₁.down := by
        rw [← hq₁c]
        ext
        · rfl
        · simp only [Pos.down_y]
          have := hRlev q₁ hq₁R
          omega
        · rfl
      rwa [hcp] at h1
    · refine h2 (hRerased _ ?_) |>.elim
      show colPos c₁ (lvl R - 1 + 1) ∈ R
      have hcp : colPos c₁ (lvl R - 1 + 1) = q₁ := by
        rw [← hq₁c]
        ext
        · rfl
        · simp only []
          have := hRlev q₁ hq₁R
          omega
        · rfl
      rw [hcp]
      exact hq₁R
  -- the corridor sweeps every column of the connected ring
  have hsweep : ∀ x, Relation.ReflTransGen (sliceAdj R) q₁ x →
      FloodReach Ext schematic (lvl R - 1)
        (erasedUpTo Ext schematic slices (lvl R - 1) (r + 1)) x.col := by
    intro x hpath
    induction hpath with
    | refl => exact hq₁c ▸ hflc₁
    | tail hst hstep ih =>
      rename_i m x'
      obtain ⟨hx'R, dd, hdd, heq⟩ := hstep
      have hadj : colAdj m.col x'.col := heq ▸ colAdj_side m hdd
      refine .step ih hadj ?_
      rintro (⟨h1, h2⟩ | ⟨h1, h2⟩)
      · refine hnodir x' hx'R x' (Or.inl rfl) ?_
        have hcp : colPos x'.col (lvl R - 1) = x'.down := by
          ext
          · rfl
          · simp only [Pos.down_y]
            have := hRlev x' hx'R
            omega
          · rfl
        rwa [hcp] at h1
      · refine h2 (hRerased _ ?_) |>.elim
        show colPos x'.col (lvl R - 1 + 1) ∈ R
        have hxy := hRlev x' hx'R
        have hcp : colPos x'.col (lvl R - 1 + 1) = x' := by
          ext
          · rfl
          · simp only []
            omega
          · rfl
        rw [hcp]
        exact hx'R
  -- the guaranteed seed is at depth two, and its stance column is corridor-reached
  obtain ⟨b₀, hb₀, q, hgb₀, hq⟩ := hgoodR.seeded
  obtain ⟨cP, hplusP, hqeq⟩ := hgb₀
  have hcPy : cP.y = lvl R := by
    have h1 := inPlus_y hplusP
    have h2 := hRlev b₀ hb₀
    omega
  rcases hqeq with hq1 | hq2
  · exfalso
    rcases hq with hgnd | hsch
    · rw [hq1] at hgnd
      simp only [Pos.down_y, hcPy] at hgnd
      omega
    · exact hnodir b₀ hb₀ cP hplusP (hq1 ▸ hsch)
  · have hflP : FloodReach Ext schematic (lvl R - 1)
        (erasedUpTo Ext schematic slices (lvl R - 1) (r + 1)) cP.col := by
      have hpath := hconnR q₁ hq₁R b₀ hb₀
      rcases hplusP with heq | ⟨dd, hdd, heq⟩
      · rw [heq]
        exact hsweep b₀ hpath
      · have hadjP : colAdj b₀.col cP.col := heq ▸ colAdj_side b₀ hdd
        refine .step (hsweep b₀ hpath) hadjP ?_
        rintro (⟨h1, h2⟩ | ⟨h1, h2⟩)
        · refine hnodir b₀ hb₀ cP (Or.inr ⟨dd, hdd, heq⟩) ?_
          have hcp : colPos cP.col (lvl R - 1) = cP.down := by
            ext
            · rfl
            · simp only [Pos.down_y]
              omega
            · rfl
          rwa [hcp] at h1
        · refine h2 (hRerased _ ?_) |>.elim
          show colPos cP.col (lvl R - 1 + 1) ∈ R
          have hcp : colPos cP.col (lvl R - 1 + 1) = cP := by
            ext
            · rfl
            · simp only []
              omega
            · rfl
          rw [hcp] at h1 ⊢
          rw [heq] at h1 ⊢
          exact hgoodR.closed b₀ hb₀ _ h1
            (by simp [Pos.side_y, hRlev b₀ hb₀]) ⟨dd, hdd, rfl⟩
    exact ⟨r, hrR, b₀, hb₀, cP, hplusP, hflP, hnodir b₀ hb₀ cP hplusP,
      (hq2 ▸ hq).symm⟩

/-- **The bottom thaw.** A pending slice of minimum level is never frozen — a level
comparison, the payoff of restricting reserves to direct supports. A frozen `M` holds
some ring's reserve, a direct support at `lvl R - 1`, while the freeze demands a
foreign drain pending at `lvl R - 2`, strictly below `M`: no slice at the minimum has
anything pending beneath it. A reserve is never anyone's drain — drains live exactly
two below their ring, reserves exactly one — so freezes bottom out by level. Let any
gate cell carry the reserve instead and this is FALSE: `fortress.py`'s mutual
fortresses make each buried snake the last unbuilt gate of a ring the *other* snake
drains, the two freezes sustain each other at the bottom forever, and the whole
conforming class deadlocks in two placements (mutual_dynamic.py, 30/30). -/
theorem bottom_thaw {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {M : Finset Pos} {σ : State}
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hrs : ∀ S ∈ remaining, S ∈ slices)
    (hM : M ∈ remaining)
    (hmin : ∀ S ∈ remaining, lvl M ≤ lvl S) :
    ¬ Frozen Ext schematic slices remaining σ.built M := by
  rintro ⟨R, hR, hRM, ⟨U, hU, hUM, r, d, hrR, hUlev, hlrU, hrd⟩,
    ⟨b₀, hb₀, c₀, hplus₀, hc₀s, hc₀nb, hc₀M⟩, hall, hnseed⟩
  obtain ⟨u, hu⟩ := (hgood U (hrs U hU)).nonempty
  have h1 := hUlev u hu
  have h2 := (hgood U (hrs U hU)).lvl_lev u hu
  have h3 := reserved_below hb₀ (hgood R (hrs R hR)).lvl_lev hplus₀
  have h4 := (hgood M (hrs M hM)).lvl_lev c₀.down hc₀M
  have h5 := hmin U hU
  omega

/-- **The menu contains every top unsuspended slice.** A pending slice that is
gates-complete and free of all three suspensions, at maximal level among such
slices, is a conforming choice with an available entry: its own delivery arm
supplies the stance and the way in (reachable at the feet, in continuation off the
just-placed slice, or the finished wake run), level maximality discharges the guard
(every protected slice's ground approach sits at or below the landing band),
non-frozen-ness discharges the reservation (any dangerous ring keeps a reserve
outside this slice, or carries its own wake), and non-held-ness is body-eligibility
itself. Nothing here chooses FOR the strategy: this is existence, and the menu is
whatever conforms. -/
theorem WalkSched.available {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {X T : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hW : WalkSched Ext schematic slices remaining X σ)
    (hT : T ∈ remaining)
    (hg : Gates schematic σ.built T)
    (hnw : ¬ Waiting schematic σ T)
    (hnh : ¬ Held Ext schematic slices remaining T)
    (hnf : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hmax : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ T' → ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T) :
    ∃ bT sh, Conforming Ext schematic slices remaining σ T bT sh ∧
      (approachY sh bT ≤ σ.feet.y ∨
        sh.support bT ∈ X ∨ (∃ x ∈ X, ∃ d ∈ dirs, sh.support bT = x.side d) ∨
        ∃ (es : List Event) (σ' : State),
          WalkRun Ext schematic (Inv schematic) σ es σ' ∧
          σ'.built = σ.built ∪ T ∧ σ'.feet = bT.up ∧ σ'.scaf = σ.scaf ∧ blocky es) := by
  classical
  have hTun : ∀ q ∈ T, q ∉ σ.built := hW.atomic.1 T hT
  have hgoodT := hgood T (hW.rsub T hT)
  -- the delivery arm supplies the stance, its cleanliness, its descent, and its entry
  obtain ⟨bT, hbT, sh, hfit, hclean, hbelow, hentry⟩ :
      ∃ bT ∈ T, ∃ sh, ShapeFits schematic σ bT sh ∧
        (∀ c ∈ sh.cells bT, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
        ((sh.support bT).y < σ.feet.y ∨ AccessAll Ext schematic σ T) ∧
        (approachY sh bT ≤ σ.feet.y ∨
          sh.support bT ∈ X ∨ (∃ x ∈ X, ∃ d ∈ dirs, sh.support bT = x.side d) ∨
          ∃ (es : List Event) (σ' : State),
            WalkRun Ext schematic (Inv schematic) σ es σ' ∧
            σ'.built = σ.built ∪ T ∧ σ'.feet = bT.up ∧ σ'.scaf = σ.scaf ∧
            blocky es) := by
    rcases hW.deliv T hT hg with hR | hC | hWt | hH | hRp | hA
    · obtain ⟨b, hb, sh, hfit, hclean, happ⟩ := hR
      have hground := hfit.ground_of_pending habove hW.builtSub hW.scafEmpty hb
        hgoodT.sub hTun hgoodT.closed
      refine ⟨b, hb, sh, hfit, hclean, Or.inl ?_, Or.inl happ⟩
      have h5 := approachY_eq_of_ground hground
      omega
    · obtain ⟨b, hb, sh, hfit, hclean, hsupp⟩ := hC
      obtain ⟨σ₀, ℓ, bX, dX, -, -, -, hXlev, -, -, -, -, -, -, hbX, hfeet, -⟩ :=
        hW.depart
      have hfy : σ.feet.y = ℓ + 1 := by
        rw [hfeet]
        simp only [Pos.up_y, hXlev bX hbX]
      have hsy : (sh.support b).y = ℓ := by
        rcases hsupp with h | ⟨x, hx, d, hd, heq⟩
        · exact hXlev _ h
        · rw [heq, Pos.side_y]
          exact hXlev x hx
      refine ⟨b, hb, sh, hfit, hclean, Or.inl (by omega), ?_⟩
      rcases hsupp with h | h
      · exact Or.inr (Or.inl h)
      · exact Or.inr (Or.inr (Or.inl h))
    · exact absurd hWt hnw
    · rcases hH.1 with h | h
      · exact absurd h hnh
      · exact absurd h hnf
    · obtain ⟨b, hb, sh, hfit, hclean, hbelow, es, σ', hrun, hbuilt', hfeet', hscaf',
        hbl⟩ := hRp
      exact ⟨b, hb, sh, hfit, hclean, Or.inl hbelow,
        Or.inr (Or.inr (Or.inr ⟨es, σ', hrun, hbuilt', hfeet', hscaf', hbl⟩))⟩
    · -- the access arm: the route executes — reach and place the entry block by the
      -- climb or the return maneuver, then fill the slice from atop it
      obtain ⟨hservT, haccT⟩ := hA
      obtain ⟨b, hb, sh, hfit, hclean⟩ := hservT
      obtain ⟨σ₀, ℓ, bX, dX, hI₀, -, hXs, hXlev, h0ℓ, -, hatomic₀, -, -, hσX, hbX,
        hfeetX, -⟩ := hW.depart
      have hXsub : ∀ q ∈ X, q ∈ schematic := (hgood X hXs).sub
      have hXun : ∀ q ∈ X, q ∉ σ₀.built := hatomic₀.1 X List.mem_cons_self
      have hopen := openCol_above_completed hI₀.gateSound hσX (hXsub bX hbX)
        (by rw [hXlev bX hbX]; exact h0ℓ) (hXun bX hbX)
        (fun p hp => (hXlev p hp).trans (hXlev bX hbX).symm)
      have hfs : σ.solid σ.feet.down := by
        rw [hfeetX, Pos.up_down]
        exact Or.inr (Or.inl (by rw [hσX]; exact Finset.mem_union_right _ hbX))
      have hfc : ¬ σ.solid σ.feet := by
        rw [hfeetX]
        rintro (h | h | h)
        · simp only [Pos.up_y] at h
          have := habove bX (hXsub bX hbX)
          omega
        · exact hopen.2.1 h
        · rw [hW.scafEmpty] at h
          exact absurd h (Finset.notMem_empty _)
      have hfh : ¬ σ.solid σ.feet.up := by
        rw [hfeetX]
        rintro (h | h | h)
        · simp only [Pos.up_y] at h
          have := habove bX (hXsub bX hbX)
          omega
        · exact hopen.2.2 h
        · rw [hW.scafEmpty] at h
          exact absurd h (Finset.notMem_empty _)
      have hairT : ∀ p ∈ T, ¬ σ.solid p := by
        intro p hp
        rintro (h | h | h)
        · have := habove p (hgoodT.sub p hp)
          omega
        · exact hTun p hp h
        · rw [hW.scafEmpty] at h
          exact absurd h (Finset.notMem_empty _)
      obtain ⟨es, σ', hrun, hbuilt', hfeet', hscaf', hbl⟩ :=
        access_serve_slice (Ext := Ext) habove hext (fun l hl => hl) hfs hfc hfh
          (fun q hq => hgoodT.sub q hq) hb (hgoodT.lvl_lev b hb) hgoodT.lvl_lev
          hairT hg.1 hW.inv (haccT b hb (hTun b hb))
          (hconnS T (hW.rsub T hT))
      exact ⟨b, hb, sh, hfit, hclean, Or.inr haccT,
        Or.inr (Or.inr (Or.inr ⟨es, σ', hrun, hbuilt', hfeet', hscaf', hbl⟩))⟩
  have hbTy : bT.y = lvl T := hgoodT.lvl_lev bT hbT
  refine ⟨bT, sh, ⟨hT, hg, not_held_iff_elig.mp hnh, hbT, hfit, hclean, hbelow,
    ?_, ?_⟩, hentry⟩
  · -- the guard: every other unsuspended gated slice keeps a ground approach at or
    -- below the landing band, by level maximality
    intro T' hT' hne' hg' hnw' hnh' hnf'
    have hgoodT' := hgood T' (hW.rsub T' hT')
    have hT'un : ∀ q ∈ T', q ∉ σ.built := hW.atomic.1 T' hT'
    obtain ⟨b', hb', sh', hfit', hclean'⟩ : Serviceable schematic σ T' := by
      rcases hW.deliv T' hT' hg' with hR | hC | hWt | hH | hRp | hA
      · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
        exact ⟨b', hb', sh', hfit', hclean'⟩
      · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hC
        exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt hnw'
      · exact hH.2
      · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hRp
        exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact hA.1
    have hground' := hfit'.ground_of_pending habove hW.builtSub hW.scafEmpty hb'
      hgoodT'.sub hT'un hgoodT'.closed
    refine Or.inl ⟨b', hb', sh', hfit', hclean', ?_⟩
    rw [approachY_eq_of_ground hground']
    have h1 : b'.y = lvl T' := hgoodT'.lvl_lev b' hb'
    have h2 := hmax T' hT' hg' hnw' hnh' hnf'
    omega
  · -- the reservation: a dangerous ring keeps a reserve outside this slice, or
    -- carries its own wake — anything else would freeze this slice
    intro R hR hRT hdanger
    by_cases hseed : GapSeeded Ext schematic slices R
    · exact Or.inr hseed
    · left
      by_contra hnone
      push Not at hnone
      rcases hW.reserved R hR
          (by obtain ⟨U, hU, hUT, hdr⟩ := hdanger; exact ⟨U, hU, hdr⟩) with
        ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed'
      · exact hnf ⟨R, hR, hRT, hdanger, ⟨bR, hbR, cP, hplus, hcs, hsnb,
          hnone bR hbR cP hplus hcs hsnb⟩, hnone, hseed⟩
      · exact hseed hseed'

/-- **Progress: the menu is never empty.** In any class state with pending work, some
conforming entry is available — the maximal-level pending slice among those free of
all three suspensions, whose delivery arm is its way in. The bottom witness's gates,
eligibility, and non-waiting are `min_level_unsuspended`; its non-frozen-ness is the
`bottom_thaw` level comparison; and the top witness's whole menu entry is
`WalkSched.available`. -/
theorem WalkSched.progress {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {X : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hW : WalkSched Ext schematic slices remaining X σ)
    (hne : remaining ≠ []) :
    ∃ T bT sh, Conforming Ext schematic slices remaining σ T bT sh ∧
      (approachY sh bT ≤ σ.feet.y ∨
        sh.support bT ∈ X ∨ (∃ x ∈ X, ∃ d ∈ dirs, sh.support bT = x.side d) ∨
        ∃ (es : List Event) (σ' : State),
          WalkRun Ext schematic (Inv schematic) σ es σ' ∧
          σ'.built = σ.built ∪ T ∧ σ'.feet = bT.up ∧ σ'.scaf = σ.scaf ∧ blocky es) := by
  classical
  obtain ⟨M, hM, hgM, heligM, hnwM, hminM⟩ := min_level_unsuspended hne
    (fun S hS => (hgood S (hW.rsub S hS)).nonempty)
    (fun S hS => (hgood S (hW.rsub S hS)).lvl_lev)
    hW.cover (fun S hS => hrkP S (hW.rsub S hS))
  -- the maximal-level unsuspended slice, measuring levels up from the bottom witness
  obtain ⟨T, hTr, hTA, hTmax⟩ := exists_max_measure
    (P := fun S => Gates schematic σ.built S ∧ ¬ Waiting schematic σ S ∧
      ¬ Held Ext schematic slices remaining S ∧
      ¬ Frozen Ext schematic slices remaining σ.built S)
    (fun S => (lvl S - lvl M).toNat) remaining
    ⟨M, hM, hgM, hnwM, not_held_iff_elig.mpr heligM,
      bottom_thaw hgood hW.rsub hM hminM⟩
  obtain ⟨hgT, hnwT, hnhT, hnfT⟩ := hTA
  obtain ⟨bT, sh, hc, he⟩ := WalkSched.available habove hext hgood hconnS hW hTr hgT
    hnwT hnhT hnfT (by
      intro T' hT' hg' hnw' hnh' hnf'
      have h1 := hTmax T' hT' ⟨hg', hnw', hnh', hnf'⟩
      have h2 := hminM T' hT'
      have h3 := hminM T hTr
      omega)
  exact ⟨T, bT, sh, hc, he⟩

/-- **The block menu**, over the built set. A block `bb` is placeable next when its slice
`T` is a conforming choice served through `bb` by a fitting shape (whose support — the
solid `bb` lands against, `placed_against_solid` — sits below the feet). The state is
the built set alone: the pending slices `remaining` are derived, and this is the set of
blocks the black-box strategy may add. -/
def BlockMenu (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State) (bb : Pos) : Prop :=
  ∃ T sh, Conforming Ext schematic slices remaining σ T bb sh

/-- **The block menu is never empty while the build is incomplete.** At every reachable
slice-atomic state with work left, `progress` supplies a conforming choice, and its entry
block is a placeable, unbuilt schematic cell — a member of the block menu. This is the
block-granular reading of "the menu is never empty": the completion always has a next
block to place, drawn from the same conforming ledger, judged against the built world.
Within a slice, `fill_slice`/`frontier_edge` carry the same guarantee cell by cell. -/
theorem block_menu_nonempty {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {X : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hW : WalkSched Ext schematic slices remaining X σ)
    (hne : remaining ≠ []) :
    ∃ bb, BlockMenu Ext schematic slices remaining σ bb ∧ bb ∈ schematic ∧ bb ∉ σ.built := by
  obtain ⟨T, bT, sh, hc, -⟩ := WalkSched.progress habove hext hgood hconnS hrkP hW hne
  exact ⟨bT, ⟨T, sh, hc⟩,
    (hgood T (hW.rsub T hc.mem)).sub bT hc.block, hW.atomic.1 T hc.mem bT hc.block⟩

/-- Nothing pending means everything built: the cover has nowhere to send an unbuilt
cell. -/
theorem WalkSched.done {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {X : Finset Pos} {σ : State}
    (hW : WalkSched Ext schematic slices [] X σ) : σ.built = schematic := by
  refine Finset.Subset.antisymm hW.builtSub fun q hq => ?_
  by_contra hqb
  obtain ⟨T, hT, -⟩ := hW.cover q hq hqb
  cases hT

/-- **Completion, for the whole conforming class.** From any class state, however the
black-box strategy chooses among the conforming available entries — `progress`
guarantees the menu is never empty, `service` re-establishes the invariant around any
choice with one fewer slice pending — the physically-executed walk run finishes the
schematic. -/
theorem WalkSched.complete {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (X : Finset Pos) (σ : State),
      remaining.length ≤ n →
      WalkSched Ext schematic slices remaining X σ →
      ∃ es σ', WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = schematic ∧ blocky es := by
  intro n
  induction n with
  | zero =>
    intro remaining X σ hlen hW
    have hnil : remaining = [] := List.eq_nil_of_length_eq_zero (Nat.le_zero.mp hlen)
    subst hnil
    exact ⟨[], σ, .nil hW.inv, hW.done, blocky_nil⟩
  | succ n ih =>
    intro remaining X σ hlen hW
    by_cases hne : remaining = []
    · subst hne
      exact ⟨[], σ, .nil hW.inv, hW.done, blocky_nil⟩
    · obtain ⟨T, bT, sh, hc, hentry⟩ :=
        WalkSched.progress habove hext hgood hconnS hrkP hW hne
      obtain ⟨pre, post, es₁, σ₁, hsplit, hrun₁, hbl₁, hW₁⟩ :=
        WalkSched.service habove hext hgood hconnS hdisj hrkP hrkL hW hc hentry
      have hlen' : (pre ++ post).length ≤ n := by
        rw [hsplit] at hlen
        simp only [List.length_append, List.length_cons] at hlen ⊢
        omega
      obtain ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩ := ih (pre ++ post) T σ₁ hlen' hW₁
      exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, blocky_append hbl₁ hbl₂⟩

/-- **The ground serves the gateless.** In any scaffold-free schematic-built state, a
pending slice with no schematic gates at all is ground-seeded — level 0 or 1 — and its
seeded block admits a clean shape off the terrain: the direct shape on the ground, or
the gap shape over the provably-empty cell one above it. The approach is the slice's
own level and the support strictly beneath it. -/
theorem ground_shape {schematic : Finset Pos} {σ : State} {S : Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuiltSub : σ.built ⊆ schematic) (hscaf : σ.scaf = ∅)
    (hgoodS : GoodSlice schematic S)
    (hnogate : ∀ b ∈ S, ∀ q ∈ schematic, ¬ gateBox b q) :
    lvl S ≤ 1 ∧ ∃ b ∈ S, ∃ sh, ShapeFits schematic σ b sh ∧
      (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
      approachY sh b = lvl S ∧ (sh.support b).y < lvl S := by
  obtain ⟨b, hb, q, hgb, hq⟩ := hgoodS.seeded
  have hqg : q.y < 0 := by
    rcases hq with h | h
    · exact h
    · exact absurd hgb (hnogate b hb q h)
  have hby : b.y = lvl S := hgoodS.lvl_lev b hb
  have hb0 : 0 ≤ b.y := habove b (hgoodS.sub b hb)
  have hgy := gateBox_y hgb
  have hlvl : lvl S ≤ 1 := by omega
  refine ⟨hlvl, b, hb, ?_⟩
  by_cases h0 : b.y = 0
  · refine ⟨.direct, ⟨trivial, Or.inl (by simp only [Shape.support, Pos.down_y]; omega),
      fun c hc => by simp [Shape.cells] at hc⟩,
      fun c hc => by simp [Shape.cells] at hc, ?_, ?_⟩
    · rw [approachY_direct, hby]
    · simp only [Shape.support, Pos.down_y]
      omega
  · have hb1 : b.y = 1 := by omega
    have hbd : b.down ∉ schematic := fun hmem =>
      hnogate b hb b.down hmem (gateBox_down b)
    have hbdns : ¬ σ.solid b.down := by
      rintro (h | h | h)
      · simp only [Pos.down_y, hb1] at h
        omega
      · exact hbd (hbuiltSub h)
      · rw [hscaf] at h
        exact absurd h (Finset.notMem_empty _)
    refine ⟨.gap, ⟨trivial, Or.inl (by simp only [Shape.support, Pos.down_y]; omega), ?_⟩,
      ?_, ?_, ?_⟩
    · intro c hc
      simp only [Shape.cells, List.mem_singleton] at hc
      subst hc
      exact ⟨hbdns, hbd⟩
    · intro c hc q' hq' hgq'
      simp only [Shape.cells, List.mem_singleton] at hc
      subst hc
      have h1 := gateBox_y hgq'
      have h2 := habove q' hq'
      simp only [Pos.down_y] at h1
      omega
    · rw [approachY_gap, hby]
    · simp only [Shape.support, Pos.down_y]
      omega

/-- **The first placement, from the exterior start.** In the pristine state nothing is
built, so a gates-complete slice has no schematic gates at all: ground-seeded, level 0
or 1, served clean off the terrain (`ground_shape`). Take the maximal-level slice among
the gates-complete, non-waiting, unheld, unfrozen ones — nonempty by
`min_level_unsuspended` and `bottom_thaw` — and the choice conforms: the guard because
every protected slice is itself ground-served beneath the landing, the reservation
because the choice is not frozen. The run walks in from the exterior along the slice's
own reach corridor, mounts, and places it whole; the landing state carries the full
class invariant, and `WalkSched.complete` takes it from there. -/
theorem WalkSched.init {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {start : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hcovS : ∀ q ∈ schematic, ∃ S ∈ slices, q ∈ S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hne : slices ≠ [])
    (hstart : Ext start.col)
    -- `BottomSupported schematic slices`, stated inline because the definition and the
    -- slicer that computes it come later in the file
    (hbottom : ∀ S ∈ slices,
      (∀ b ∈ S, ∀ q ∈ schematic, ¬ gateBox b q) → ∀ p ∈ S, p.y = 0)
    (hstartY : 0 ≤ start.y) :
    ∃ (T : Finset Pos) (remaining' : List (Finset Pos)) (es : List Event) (σ₁ : State),
      remaining'.length + 1 = slices.length ∧
      WalkRun Ext schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ₁ ∧ blocky es ∧
      WalkSched Ext schematic slices remaining' T σ₁ := by
  classical
  set σ₀ : State := ⟨∅, ∅, start⟩ with hσ₀def
  have hbuilt₀ : σ₀.built = ∅ := rfl
  have hbsub₀ : σ₀.built ⊆ schematic := by
    rw [hbuilt₀]
    exact Finset.empty_subset _
  have hGS₀ : GateSound schematic σ₀ := by
    rintro s (h | h) <;> exact absurd h (Finset.notMem_empty s)
  have hI₀ : Inv schematic σ₀ :=
    ⟨hGS₀, fun p hp => absurd hp (Finset.notMem_empty p)⟩
  have hPS₀ : ∀ rem, PeelSoundB Ext schematic slices rem σ₀ := by
    intro rem W hWs hWb y r hrank U hU d hch
    obtain ⟨w, hw⟩ := (hgood W hWs).nonempty
    exact absurd (hWb w hw) (Finset.notMem_empty w)
  have hun₀ : ∀ (q : Pos), q ∉ σ₀.built := fun q hq => absurd hq (Finset.notMem_empty q)
  -- the pristine witness pool: gates-complete, non-waiting, unheld, unfrozen
  obtain ⟨M, hM, hgM, heligM, hnwM, hminM⟩ := min_level_unsuspended (σ := σ₀) hne
    (fun S hS => (hgood S hS).nonempty) (fun S hS => (hgood S hS).lvl_lev)
    (fun q hq _ => hcovS q hq) hrkP
  have hnfM : ¬ Frozen Ext schematic slices slices σ₀.built M :=
    bottom_thaw hgood (fun S hS => hS) hM hminM
  obtain ⟨T, hTs, hTA, hTmax⟩ := exists_max_measure
    (P := fun S => Gates schematic σ₀.built S ∧ ¬ Waiting schematic σ₀ S ∧
      ¬ Held Ext schematic slices slices S ∧
      ¬ Frozen Ext schematic slices slices σ₀.built S)
    (fun S => (lvl S - lvl M).toNat) slices
    ⟨M, hM, hgM, hnwM, not_held_iff_elig.mpr heligM, hnfM⟩
  obtain ⟨hgT, hnwT, hnhT, hnfT⟩ := hTA
  have hgoodT := hgood T hTs
  have hTsub : ∀ q ∈ T, q ∈ schematic := hgoodT.sub
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have hTnonempty := hgoodT.nonempty
  have h0T : 0 ≤ lvl T := by
    obtain ⟨w, hw⟩ := hTnonempty
    have h1 := habove w (hTsub w hw)
    have h2 := hTlev w hw
    omega
  have hnogateT : ∀ b ∈ T, ∀ q ∈ schematic, ¬ gateBox b q := fun b hb q hq hgb =>
    absurd (hgT.1 b hb q hq hgb) (Finset.notMem_empty _)
  -- the choice has no schematic gate at all, so the terrain check pins it to the floor:
  -- the whole walk in is level, and the entry support is the terrain beneath it
  have hlvl0T : lvl T = 0 := by
    obtain ⟨w, hw⟩ := hTnonempty
    have h1 := hTlev w hw
    have h2 := hbottom T hTs hnogateT w hw
    omega
  obtain ⟨hlvlT, bT, hbT, sh, hfit, hclean, happT, hsuppT⟩ :=
    ground_shape habove hbsub₀ rfl hgoodT hnogateT
  have hbTy : bT.y = lvl T := hTlev bT hbT
  -- the walk in: exterior descent to the slice's own reach corridor, porch, mount
  obtain ⟨dT, hpT⟩ := hrkP T hTs
  obtain ⟨qT, hqT, hescT⟩ := peel_access hGS₀ hbsub₀ hext h0T
    hTsub hTlev (fun q _ => hun₀ q) hpT
    (fun S' _ p' _ _ q _ => hun₀ q)
  obtain ⟨n, hadjn, hescn⟩ := porch_exists hGS₀ hext h0T hTsub hTlev
    (fun q _ => hun₀ q) hqT (hconnS T hTs qT hqT bT hbT) hescT
  have hwalkin : Walk Ext σ₀ start (colPos n (lvl T)) :=
    hescn.walk_in hstart (by omega)
  have hmountw : Maneuver Ext σ₀ σ₀.feet ((sh.support bT).up) :=
    mount hI₀ habove hfit hbT hTsub hTlev (fun q _ => hun₀ q)
      (by omega) hadjn hwalkin
  obtain ⟨es, σ₁, hrun, hbuilt₁, hfeet₁, hscaf₁, hbl⟩ := hfit.executeBlocks habove hTsub
    hbT hbTy hTlev
    (fun p hp => by
      rintro (h | h | h)
      · have h1 := habove p (hTsub p hp)
        omega
      · exact hun₀ p h
      · exact absurd h (Finset.notMem_empty p))
    (fun p hp q hq hgq => absurd hgq (hnogateT p hp q hq)) hclean hI₀
    (by change (sh.support bT).y < start.y
        omega)
    hmountw (hconnS T hTs)
  have hI₁ : Inv schematic σ₁ := hrun.last_inv
  have hbuilt₁' : σ₁.built = T := by
    rw [hbuilt₁, hbuilt₀]
    exact Finset.empty_union T
  have hbuiltSub₁ : σ₁.built ⊆ schematic := by
    rw [hbuilt₁']
    intro q hq
    exact hTsub q hq
  -- the split around the choice
  obtain ⟨pre, post, hsplit⟩ := List.append_of_mem hTs
  have hpairs := List.pairwise_append.mp (hsplit ▸ hdisj)
  have hTnot : T ∉ pre ++ post := by
    intro hmem
    have hdisjTT : Disjoint T T := by
      rcases List.mem_append.mp hmem with h | h
      · exact hpairs.2.2 T h T List.mem_cons_self
      · exact (List.pairwise_cons.mp hpairs.2.1).1 T h
    obtain ⟨w, hw⟩ := hTnonempty
    exact Finset.disjoint_left.mp hdisjTT hw hw
  have hmem_pp : ∀ S ∈ pre ++ post, S ∈ slices := by
    intro S hS
    rw [hsplit]
    rcases List.mem_append.mp hS with h | h
    · exact List.mem_append.mpr (Or.inl h)
    · exact List.mem_append.mpr (Or.inr (List.mem_cons_of_mem T h))
  have hcov_split : ∀ S ∈ slices, S = T ∨ S ∈ pre ++ post := by
    intro S hS
    rw [hsplit] at hS
    rcases List.mem_append.mp hS with h | h
    · exact Or.inr (List.mem_append.mpr (Or.inl h))
    · rcases List.mem_cons.mp h with h | h
      · exact Or.inl h
      · exact Or.inr (List.mem_append.mpr (Or.inr h))
  have hTun_pp : ∀ S ∈ pre ++ post, ∀ q ∈ S, q ∉ σ₁.built := by
    intro S hS q hq hqb
    rw [hbuilt₁'] at hqb
    have hSne : S ≠ T := fun h => hTnot (h ▸ hS)
    exact Finset.disjoint_left.mp (hdisj.forall (hmem_pp S hS) hTs hSne) hq hqb
  -- eligibility of the choice
  have heligT : PeelEligibleB Ext schematic slices slices T := not_held_iff_elig.mp hnhT
  -- the pristine reservation: a dangerous ring either has a direct support — unbuilt,
  -- since everything is — or has none anywhere and carries its own wake
  have hreserved₀ : Reserved Ext schematic slices slices σ₀.built := by
    intro R hR hdanger
    by_cases hdir : ∃ b ∈ R, ∃ c, inPlus b c ∧ c.down ∈ schematic
    · obtain ⟨b, hb, c, hplus, hcs⟩ := hdir
      exact Or.inl ⟨b, hb, c, hplus, hcs, hun₀ _⟩
    · push Not at hdir
      obtain ⟨U, hU, r', d', hrR, hUlev, -, -⟩ := hdanger
      refine Or.inr (no_direct_support_seeded (hgood R hR) (hconnS R hR) hR ?_ hrR
        hdir)
      obtain ⟨u, hu⟩ := (hgood U hU).nonempty
      have h1 := hUlev u hu
      have h2 := habove u ((hgood U hU).sub u hu)
      omega
  -- the conforming record for the pristine choice
  have hc : Conforming Ext schematic slices slices σ₀ T bT sh := by
    refine ⟨hTs, hgT, heligT, hbT, hfit, hclean, Or.inl ?_, ?_, ?_⟩
    · change (sh.support bT).y < start.y
      omega
    · -- the guard: every protected slice is ground-served beneath the landing
      intro T' hT' hne' hg' hnw' hnh' hnf'
      have hnogate' : ∀ b ∈ T', ∀ q ∈ schematic, ¬ gateBox b q := fun b hb q hq hgb =>
        absurd (hg'.1 b hb q hq hgb) (Finset.notMem_empty _)
      obtain ⟨hlvl', b', hb', sh', hfit', hclean', happ', -⟩ :=
        ground_shape habove hbsub₀ rfl (hgood T' hT') hnogate'
      exact Or.inl ⟨b', hb', sh', hfit', hclean', by omega⟩
    · -- the reservation: anything else would freeze the unfrozen choice
      intro R hR hRT hdanger
      by_cases hseed : GapSeeded Ext schematic slices R
      · exact Or.inr hseed
      · left
        by_contra hnone
        push Not at hnone
        rcases hreserved₀ R hR
            (by obtain ⟨U, hU, hUT, hdr⟩ := hdanger; exact ⟨U, hU, hdr⟩) with
          ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed'
        · exact hnfT ⟨R, hR, hRT, hdanger, ⟨bR, hbR, cP, hplus, hcs, hsnb,
            hnone bR hbR cP hplus hcs hsnb⟩, hnone, hseed⟩
        · exact hseed hseed'
  refine ⟨T, pre ++ post, es, σ₁, ?_, hrun, hbl, ?_⟩
  · rw [hsplit]
    simp only [List.length_append, List.length_cons]
    omega
  refine ⟨hI₁, hbuiltSub₁, ?_, hmem_pp, ?_, ⟨hTun_pp, ?_⟩,
    PeelSoundB.service (hPS₀ slices) hdisj hTs heligT hbuilt₁ hmem_pp hTnot,
    by rw [hscaf₁], Conforming.reserved hc hbuilt₁ hmem_pp hTnot, ?_, ?_⟩
  · -- cover
    intro q hq hqb
    obtain ⟨S, hS, hqS⟩ := hcovS q hq
    rcases hcov_split S hS with rfl | h
    · exact absurd (hbuilt₁' ▸ hqS) hqb
    · exact ⟨S, h, hqS⟩
  · -- rdisj
    refine List.pairwise_append.mpr ⟨hpairs.1, (List.pairwise_cons.mp hpairs.2.1).2, ?_⟩
    intro a ha b' hb'
    exact hpairs.2.2 a ha b' (List.mem_cons_of_mem T hb')
  · -- atomic: pending or fully built
    intro S hS
    rcases hcov_split S hS with rfl | h
    · right
      intro q hq
      rw [hbuilt₁']
      exact hq
    · exact Or.inl h
  · -- delivery at the landing
    intro T' hT' hg'
    have hT'mem : T' ∈ slices := hmem_pp T' hT'
    have hgoodT' := hgood T' hT'mem
    by_cases hno : ∀ b ∈ T', ∀ q ∈ schematic, ¬ gateBox b q
    · -- gateless: ground-served, in reach of the landing band
      obtain ⟨hlvl', b', hb', sh', hfit', hclean', happ', -⟩ :=
        ground_shape habove hbuiltSub₁ (by rw [hscaf₁]) hgoodT' hno
      left
      refine ⟨b', hb', sh', hfit', hclean', ?_⟩
      rw [happ', hfeet₁]
      simp only [Pos.up_y]
      omega
    · -- its gates just completed inside the choice: a fresh shape rests on it
      push Not at hno
      obtain ⟨b₂, hb₂, q, hq, hgb⟩ := hno
      have hqT : q ∈ T := by
        have h1 := hg'.1 b₂ hb₂ q hq hgb
        rwa [hbuilt₁'] at h1
      have hqy : q.y = lvl T := hTlev q hqT
      have hshield : ∀ c, gateBox c q → ¬ σ₁.solid c := by
        intro c hgc
        have hcy := gateBox_strictly_below hgc
        rintro (h1 | h1 | h1)
        · have := habove q hq
          omega
        · rw [hbuilt₁'] at h1
          have := hTlev c h1
          omega
        · rw [hscaf₁] at h1
          exact absurd h1 (Finset.notMem_empty c)
      have hgatesolid : ∀ b' ∈ T', ∀ q' ∈ schematic, gateBox b' q' → σ₁.solid q' :=
        fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg'.1 b' hb' q' hq' hgq'))
      have hqsolid : σ₁.solid q := Or.inr (Or.inl (by rw [hbuilt₁']; exact hqT))
      obtain ⟨b₃, hb₃, sh₃, hfit₃, hsupp₃⟩ :=
        shape_fresh hgatesolid hgoodT'.closed hshield hb₂ hqsolid hgb
      by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q' ∈ schematic, gateBox c q' → q' ∈ σ₁.built
      · right; left
        exact ⟨b₃, hb₃, sh₃, hfit₃, hcl, Or.inl (by rw [hsupp₃]; exact hqT)⟩
      · right; right; left
        push Not at hcl
        obtain ⟨c, hc', q', hq', hgq', hq'nb⟩ := hcl
        exact ⟨b₃, hb₃, sh₃, hfit₃, c, hc', q', hq', hgq', hq'nb⟩
  · -- the departure pack around the first landing
    obtain ⟨dTL, hdTL⟩ := hrkL T hTs
    refine ⟨σ₀, lvl T, bT, dTL, hI₀, hbsub₀, hTs, hTlev, h0T,
      hPS₀ _, ⟨fun S hS q hq => hun₀ q, ?_⟩, ?_, hTnot, hbuilt₁, hbT, hfeet₁, hdTL⟩
    · intro S hS
      refine Or.inl ?_
      rcases hcov_split S hS with rfl | h
      · exact List.mem_cons_self
      · exact List.mem_cons_of_mem _ h
    · intro y r hrank U hU hUT d hch
      refine heligT y r hrank U ?_ hUT d hch
      rcases List.mem_cons.mp hU with rfl | h
      · exact hTs
      · exact hmem_pp U h

/-- **Buildability, for the whole conforming class, on foot, block by block.** From an
exterior start standing on the terrain, however the black-box strategy chooses among the
conforming available entries — the reunion-served ones included — the
physically-executed walk run — cardinal steps, descending returns, single-jump navmesh
climbs, transient climbing scaffolds, and every placement a single block landed
against a solid face from a legal stance (`blocky`, `placed_against_solid`) — finishes
the schematic. `hbottom` is the terrain check; it also puts the first choice on the
floor, so `hstartY` asks only that the player not begin underground. -/
theorem walk_buildable_conforming {Ext : ℤ × ℤ → Prop} (schematic : Finset Pos)
    (slices : List (Finset Pos)) (start : Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hcovS : ∀ q ∈ schematic, ∃ S ∈ slices, q ∈ S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hstart : Ext start.col)
    -- `BottomSupported schematic slices`, stated inline because the definition and the
    -- slicer that computes it come later in the file
    (hbottom : ∀ S ∈ slices,
      (∀ b ∈ S, ∀ q ∈ schematic, ¬ gateBox b q) → ∀ p ∈ S, p.y = 0)
    (hstartY : 0 ≤ start.y) :
    ∃ es σ', WalkRun Ext schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ' ∧
      σ'.built = schematic ∧ blocky es := by
  by_cases hne : slices = []
  · subst hne
    refine ⟨[], _, .nil ⟨by rintro s (h | h) <;> exact absurd h (Finset.notMem_empty s),
      fun p hp => absurd hp (Finset.notMem_empty p)⟩, ?_, blocky_nil⟩
    change (∅ : Finset Pos) = schematic
    refine (Finset.eq_empty_iff_forall_notMem.mpr fun q hq => ?_).symm
    obtain ⟨S, hS, -⟩ := hcovS q hq
    cases hS
  · obtain ⟨T, remaining', es₁, σ₁, -, hrun₁, hbl₁, hW₁⟩ := WalkSched.init habove hext
      hgood hconnS hdisj hcovS hrkP hrkL hne hstart hbottom hstartY
    obtain ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩ := WalkSched.complete habove hext hgood hconnS
      hdisj hrkP hrkL remaining'.length remaining' T σ₁ le_rfl hW₁
    exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, blocky_append hbl₁ hbl₂⟩

/-! ## The slicer: the strategy's inputs, computed and proven from the schematic

Everything `walk_buildable_conforming` asks about the slice list — good structure,
connectivity, disjointness, coverage, and the existence of every band rank — is not
an assumption about the world: it is derived. `component` is the specification of the
Java `SliceManager`'s flood fill (the maximal same-level 4-connected chunk of the
schematic through a cell — `Pos.side` never moves `y`, so `sliceAdj schematic` chains
are same-level by construction), `theSlices` collects the components, and the flood
ranks exist because the band flood provably drains every band: whichever unerased
band cell sits easternmost is lapped from the free east, so every round erases
another whole slice. The exterior is instantiated as the canonical one — the open
plain beyond the schematic's xz-bounds. What remains of the input conditions is the
physical bottom premise: a slice with no schematic gate rests on the ground. Only ONE
seed is needed per connected slice. In particular, blocks in an overhang need not
individually have a block in their own gate box when another block of the same slice
connects the overhang to its support. -/

/-- The canonical exterior: every column beyond the schematic's xz-bounds — the open
plain around the whole footprint, freely walkable at ground level around the build.
An all-air column *inside* the bounds (an enclosed shaft) is deliberately not
exterior: `Walk.free` travels between exterior columns by fiat, which is honest only
out on the plain. This is also exactly the exterior the Java's band flood enters from
(`SliceManager.stampBandPeels` floods inward from the padded bounding box). -/
def extOf (schematic : Finset Pos) : ℤ × ℤ → Prop :=
  fun c => (∀ q ∈ schematic, c.1 < q.x) ∨ (∀ q ∈ schematic, q.x < c.1) ∨
    (∀ q ∈ schematic, c.2 < q.z) ∨ (∀ q ∈ schematic, q.z < c.2)

instance (schematic : Finset Pos) (c : ℤ × ℤ) : Decidable (extOf schematic c) := by
  unfold extOf
  exact inferInstance

open Classical in
/-- The slice through `p`: the maximal same-level 4-connected chunk of the schematic
containing it — the Java flood fill, as a specification. -/
noncomputable def component (schematic : Finset Pos) (p : Pos) : Finset Pos :=
  schematic.filter (Relation.ReflTransGen (sliceAdj schematic) p)

open Classical in
/-- All the slices: one component per schematic cell, deduplicated. -/
noncomputable def theSlices (schematic : Finset Pos) : List (Finset Pos) :=
  (schematic.image (component schematic)).toList

/-- The terrain-facing half of Java's initial intake, after mapping the terrain top to
the model's infinite plane below `y = 0`: every slice with no schematic gate lies on
that plane. Java checks every block of its unique initially unlocked slice with
`supportable`; under the flat-floor scope this is exactly `p.y = 0`. The proof below
only needs one such cell, but retaining the universal form mirrors the Java check and
makes the finite predicate directly useful to a trace importer. -/
def BottomSupported (schematic : Finset Pos) (slices : List (Finset Pos)) : Prop :=
  ∀ S ∈ slices,
    (∀ b ∈ S, ∀ q ∈ schematic, ¬ gateBox b q) →
    ∀ p ∈ S, p.y = 0

instance (schematic : Finset Pos) (slices : List (Finset Pos)) :
    Decidable (BottomSupported schematic slices) := by
  unfold BottomSupported
  infer_instance

theorem mem_component {schematic : Finset Pos} {p q : Pos} :
    q ∈ component schematic p ↔
      q ∈ schematic ∧ Relation.ReflTransGen (sliceAdj schematic) p q := by
  classical
  simp [component]

theorem self_mem_component {schematic : Finset Pos} {p : Pos} (hp : p ∈ schematic) :
    p ∈ component schematic p :=
  mem_component.mpr ⟨hp, .refl⟩

theorem mem_theSlices {schematic : Finset Pos} {S : Finset Pos} :
    S ∈ theSlices schematic ↔ ∃ p ∈ schematic, component schematic p = S := by
  classical
  simp [theSlices]

/-- A slice-adjacency step reverses over a member. -/
theorem sliceAdj_symm {S : Finset Pos} {a b : Pos} (ha : a ∈ S)
    (h : sliceAdj S a b) : sliceAdj S b a := by
  obtain ⟨hb, d, hd, rfl⟩ := h
  obtain ⟨d', hd', hinv⟩ := dirs_neg hd
  exact ⟨ha, d', hd', (hinv a).symm⟩

/-- Chains from a member reverse. -/
theorem sliceAdj_rtg_symm {S : Finset Pos} {p a : Pos} (hp : p ∈ S)
    (h : Relation.ReflTransGen (sliceAdj S) p a) :
    Relation.ReflTransGen (sliceAdj S) a p := by
  induction h with
  | refl => exact .refl
  | tail hchain hstep ih =>
    exact Relation.ReflTransGen.head (sliceAdj_symm (sliceAdj_mem hchain hp) hstep) ih

/-- Chains never change level: a cardinal side step preserves `y`. -/
theorem sliceAdj_rtg_level {S : Finset Pos} {p q : Pos}
    (h : Relation.ReflTransGen (sliceAdj S) p q) : q.y = p.y := by
  induction h with
  | refl => rfl
  | tail _ hstep ih =>
    obtain ⟨-, d, -, rfl⟩ := hstep
    rw [Pos.side_y, ih]

/-- Components are unambiguous: through any member, the same chunk. -/
theorem component_eq_of_mem {schematic : Finset Pos} {p q : Pos}
    (hq : q ∈ component schematic p) (hp : p ∈ schematic) :
    component schematic q = component schematic p := by
  obtain ⟨hqs, hpq⟩ := mem_component.mp hq
  ext x
  simp only [mem_component]
  constructor
  · rintro ⟨hxs, hqx⟩
    exact ⟨hxs, hpq.trans hqx⟩
  · rintro ⟨hxs, hpx⟩
    exact ⟨hxs, (sliceAdj_rtg_symm hp hpq).trans hpx⟩

/-- Every component is a good slice under the old, unnecessarily pointwise proximity
premise. Kept as a compatibility lemma for the span theorem below. -/
theorem theSlices_good {schematic : Finset Pos}
    (hseed : ∀ p ∈ schematic, ∃ q, gateBox p q ∧ (q.y < 0 ∨ q ∈ schematic)) :
    ∀ S ∈ theSlices schematic, GoodSlice schematic S := by
  intro S hS
  obtain ⟨p, hp, rfl⟩ := mem_theSlices.mp hS
  refine ⟨⟨p, self_mem_component hp⟩, fun q hq => (mem_component.mp hq).1, ?_, ?_, ?_⟩
  · intro a ha b hb
    rw [sliceAdj_rtg_level (mem_component.mp ha).2,
      sliceAdj_rtg_level (mem_component.mp hb).2]
  · intro a ha q hq hqy hside
    obtain ⟨d, hd, rfl⟩ := hside
    exact mem_component.mpr ⟨hq, (mem_component.mp ha).2.tail ⟨hq, d, hd, rfl⟩⟩
  · exact ⟨p, self_mem_component hp, hseed p hp⟩

/-- Every computed component is a good slice from Java's actual bottom-support scope.
A non-bottom component has a schematic gate somewhere, which is its seed. A component
with no schematic gate lies on the floor, so any of its cells is seeded by the ground
cell directly below it. No premise is imposed on every individual overhang block. -/
theorem theSlices_good_of_bottom {schematic : Finset Pos}
    (hbottom : BottomSupported schematic (theSlices schematic)) :
    ∀ S ∈ theSlices schematic, GoodSlice schematic S := by
  intro S hS
  obtain ⟨p, hp, rfl⟩ := mem_theSlices.mp hS
  refine ⟨⟨p, self_mem_component hp⟩, fun q hq => (mem_component.mp hq).1, ?_, ?_, ?_⟩
  · intro a ha b hb
    rw [sliceAdj_rtg_level (mem_component.mp ha).2,
      sliceAdj_rtg_level (mem_component.mp hb).2]
  · intro a ha q hq hqy hside
    obtain ⟨d, hd, rfl⟩ := hside
    exact mem_component.mpr ⟨hq, (mem_component.mp ha).2.tail ⟨hq, d, hd, rfl⟩⟩
  · by_cases hg : ∃ b ∈ component schematic p, ∃ q ∈ schematic, gateBox b q
    · obtain ⟨b, hb, q, hq, hgq⟩ := hg
      exact ⟨b, hb, q, hgq, Or.inr hq⟩
    · have hnogate :
          ∀ b ∈ component schematic p, ∀ q ∈ schematic, ¬ gateBox b q := by
        intro b hb q hq hgq
        exact hg ⟨b, hb, q, hq, hgq⟩
      have hpy : p.y = 0 :=
        hbottom (component schematic p)
          (mem_theSlices.mpr ⟨p, hp, rfl⟩) hnogate p (self_mem_component hp)
      refine ⟨p, self_mem_component hp, p.down, gateBox_down p, Or.inl ?_⟩
      simp only [Pos.down_y]
      omega

/-- Every component is 4-connected within itself: rebuild the schematic-level chain
inside the component (every prefix endpoint is a member), then reverse and compose. -/
theorem theSlices_conn {schematic : Finset Pos} :
    ∀ S ∈ theSlices schematic, SliceConn S := by
  intro S hS
  obtain ⟨p, hp, rfl⟩ := mem_theSlices.mp hS
  have key : ∀ x, Relation.ReflTransGen (sliceAdj schematic) p x →
      Relation.ReflTransGen (sliceAdj (component schematic p)) p x := by
    intro x hchain
    induction hchain with
    | refl => exact .refl
    | tail hc hstep ih =>
      exact ih.tail ⟨mem_component.mpr ⟨hstep.1, hc.tail hstep⟩, hstep.2⟩
  intro a ha b hb
  exact (sliceAdj_rtg_symm (self_mem_component hp)
    (key a (mem_component.mp ha).2)).trans (key b (mem_component.mp hb).2)

theorem theSlices_disj {schematic : Finset Pos} :
    (theSlices schematic).Pairwise (fun A B => Disjoint A B) := by
  classical
  refine (Finset.nodup_toList _).pairwise_of_forall_ne ?_
  intro A hA B hB hne
  rw [Finset.mem_toList] at hA hB
  obtain ⟨p, hp, rfl⟩ := Finset.mem_image.mp hA
  obtain ⟨q, hq, rfl⟩ := Finset.mem_image.mp hB
  rw [Finset.disjoint_left]
  intro x hxA hxB
  exact hne ((component_eq_of_mem hxA hp).symm.trans (component_eq_of_mem hxB hq))

theorem theSlices_cover {schematic : Finset Pos} :
    ∀ q ∈ schematic, ∃ S ∈ theSlices schematic, q ∈ S := by
  intro q hq
  exact ⟨component schematic q,
    mem_theSlices.mpr ⟨q, hq, rfl⟩, self_mem_component hq⟩

/-- A column whose whole eastern ray is unblocked is flood-reached: enter at the far
east, where every column is all air, and step west along the ray. -/
theorem flood_of_ray {schematic : Finset Pos} {y : ℤ} {E : Set Pos} {c : ℤ × ℤ}
    (hray : ∀ t : ℕ, ¬ bandBlocked schematic y E (c.1 + t, c.2)) :
    FloodReach (extOf schematic) schematic y E c := by
  classical
  obtain ⟨T, hT⟩ : ∃ T : ℕ, ∀ p ∈ schematic, p.x < c.1 + T := by
    by_cases hne : schematic.Nonempty
    · obtain ⟨b, hb, hmax⟩ := schematic.exists_max_image Pos.x hne
      refine ⟨(b.x - c.1).toNat + 1, fun p hp => ?_⟩
      have h1 := hmax p hp
      have h2 : b.x - c.1 ≤ ((b.x - c.1).toNat : ℤ) := Int.self_le_toNat _
      push_cast
      omega
    · exact ⟨1, fun p hp => absurd ⟨p, hp⟩ hne⟩
  suffices h : ∀ k : ℕ, k ≤ T →
      FloodReach (extOf schematic) schematic y E (c.1 + (T - k : ℕ), c.2) by
    have := h T le_rfl
    simpa using this
  intro k
  induction k with
  | zero =>
    intro _
    refine .ext (Or.inr (Or.inl fun q hq => ?_))
    have h1 := hT q hq
    change q.x < c.1 + ((T - 0 : ℕ) : ℤ)
    have h2 : ((T - 0 : ℕ) : ℤ) = (T : ℤ) := by simp
    omega
  | succ n ih =>
    intro hk
    have hstep : colAdj (c.1 + ((T - n : ℕ) : ℤ), c.2)
        (c.1 + ((T - (n + 1) : ℕ) : ℤ), c.2) := by
      refine ⟨(-1, 0), by simp [dirs], ?_⟩
      apply Prod.ext
      · simp only
        omega
      · simp
    exact .step (ih (by omega)) hstep (hray (T - (n + 1)))

/-- While any band cell is unerased, the flood touches a slice still holding one: the
easternmost unerased band cell's column is lapped from the free east. -/
theorem exists_touch_of_unerased {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {k : ℕ}
    (hcov : ∀ q ∈ schematic, ∃ S ∈ slices, q ∈ S)
    {z : Pos} (hz : z ∈ schematic) (hzy : z.y = y ∨ z.y = y + 1)
    (hzE : z ∉ erasedUpTo (extOf schematic) schematic slices y k) :
    ∃ V ∈ slices, ∃ z' ∈ V, z' ∈ schematic ∧ (z'.y = y ∨ z'.y = y + 1) ∧
      z' ∉ erasedUpTo (extOf schematic) schematic slices y k ∧
      Touched (extOf schematic) schematic y
        (erasedUpTo (extOf schematic) schematic slices y k) V := by
  classical
  obtain ⟨w, hwB, hwmax⟩ := Finset.exists_max_image
    (schematic.filter fun v =>
      (v.y = y ∨ v.y = y + 1) ∧ v ∉ erasedUpTo (extOf schematic) schematic slices y k)
    Pos.x ⟨z, Finset.mem_filter.mpr ⟨hz, hzy, hzE⟩⟩
  obtain ⟨hws, hwy, hwE⟩ := Finset.mem_filter.mp hwB
  have hray : ∀ t : ℕ, ¬ bandBlocked schematic y
      (erasedUpTo (extOf schematic) schematic slices y k)
      ((w.col.1 + 1) + t, w.col.2) := by
    rintro t (⟨h1, h2⟩ | ⟨h1, h2⟩)
    · have := hwmax _ (Finset.mem_filter.mpr ⟨h1, Or.inl rfl, h2⟩)
      simp only [] at this
      omega
    · have := hwmax _ (Finset.mem_filter.mpr ⟨h1, Or.inr rfl, h2⟩)
      simp only [] at this
      omega
  have hflood := flood_of_ray (c := (w.col.1 + 1, w.col.2)) hray
  have hadj : colAdj (w.col.1 + 1, w.col.2) w.col := by
    refine ⟨(-1, 0), by simp [dirs], ?_⟩
    apply Prod.ext
    · simp only
      omega
    · simp
  obtain ⟨V, hV, hwV⟩ := hcov w hws
  exact ⟨V, hV, w, hwV, hws, hwy, hwE, _, w.col, hflood, hadj, w, hwV, rfl, hwy⟩

/-- **The band drains.** The flood erases at least one whole slice per round while
anything in the band is unerased, so after as many rounds as the band has cells,
everything in the band is erased. -/
theorem band_drains {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    (hcov : ∀ q ∈ schematic, ∃ S ∈ slices, q ∈ S) :
    ∃ K : ℕ, ∀ z ∈ schematic, (z.y = y ∨ z.y = y + 1) →
      z ∈ erasedUpTo (extOf schematic) schematic slices y K := by
  classical
  let live : ℕ → Finset Pos := fun k => schematic.filter fun v =>
    (v.y = y ∨ v.y = y + 1) ∧ v ∉ erasedUpTo (extOf schematic) schematic slices y k
  have hsub : ∀ k, live (k + 1) ⊆ live k := by
    intro k v hv
    obtain ⟨h1, h2, h3⟩ := Finset.mem_filter.mp hv
    exact Finset.mem_filter.mpr ⟨h1, h2, fun hmem => h3 (erasedUpTo_le_succ hmem)⟩
  have hdec : ∀ k, (live k).card = 0 ∨ (live (k + 1)).card < (live k).card := by
    intro k
    by_cases h0 : (live k).card = 0
    · exact Or.inl h0
    · right
      obtain ⟨z, hzf⟩ := Finset.card_pos.mp (Nat.pos_of_ne_zero h0)
      obtain ⟨hz, hzy, hzE⟩ := Finset.mem_filter.mp hzf
      obtain ⟨V, hV, z', hz'V, hz's, hz'y, hz'E, htch⟩ :=
        exists_touch_of_unerased hcov hz hzy hzE
      obtain ⟨p, hple, hVp⟩ := exists_hasPeel htch
      refine Finset.card_lt_card ((Finset.ssubset_iff_of_subset (hsub k)).mpr
        ⟨z', Finset.mem_filter.mpr ⟨hz's, hz'y, hz'E⟩, fun hmem => ?_⟩)
      exact (Finset.mem_filter.mp hmem).2.2
        (mem_erasedUpTo_iff.mpr ⟨V, hV, hz'V, p, by omega, hVp⟩)
  have hall : ∀ n, (live n).card = 0 ∨ (live n).card + n ≤ (live 0).card := by
    intro n
    induction n with
    | zero => exact Or.inr (by omega)
    | succ m ih =>
      rcases hdec m with h | h
      · left
        have := Finset.card_le_card (hsub m)
        omega
      · rcases ih with h2 | h2
        · left
          omega
        · rcases Nat.eq_zero_or_pos ((live (m + 1)).card) with h3 | h3
          · exact Or.inl h3
          · right
            omega
  refine ⟨(live 0).card, fun z hz hzy => ?_⟩
  by_contra hzE
  have hz0 : z ∈ live ((live 0).card) := Finset.mem_filter.mpr ⟨hz, hzy, hzE⟩
  rcases hall ((live 0).card) with h | h
  · rw [Finset.card_eq_zero] at h
    rw [h] at hz0
    exact absurd hz0 (Finset.notMem_empty z)
  · have := Finset.card_pos.mpr ⟨z, hz0⟩
    omega

/-- Every slice has a reach-band rank: the band drains, so the slice is erased —
which is to say, touched at its first-contact round. -/
theorem theSlices_rkP {schematic : Finset Pos} :
    ∀ S ∈ theSlices schematic, ∃ d,
      HasPeel (extOf schematic) schematic (theSlices schematic) (lvl S) S d := by
  intro S hS
  obtain ⟨p, hp, rfl⟩ := mem_theSlices.mp hS
  have hpS := self_mem_component hp
  have hlev : lvl (component schematic p) = p.y :=
    lvl_eq hpS fun q hq => sliceAdj_rtg_level (mem_component.mp hq).2
  obtain ⟨K, hK⟩ := band_drains (slices := theSlices schematic)
    (y := lvl (component schematic p)) theSlices_cover
  obtain ⟨S', hS', hpS', d, hd, hpeel⟩ :=
    mem_erasedUpTo_iff.mp (hK p hp (Or.inl hlev.symm))
  have hSS : S' = component schematic p := by
    by_contra hne
    exact Finset.disjoint_left.mp (theSlices_disj.forall hS' hS hne) hpS' hpS
  rw [hSS] at hpeel
  exact ⟨d, hpeel⟩

/-- Every slice has a leave rank: once its leave band fully drains, nothing blocks,
and the flood laps the slice's own columns from the free east. -/
theorem theSlices_rkL {schematic : Finset Pos} :
    ∀ S ∈ theSlices schematic, ∃ d,
      HasLeaveRank (extOf schematic) schematic (theSlices schematic) (lvl S + 1) S d := by
  intro S hS
  obtain ⟨p, hp, rfl⟩ := mem_theSlices.mp hS
  obtain ⟨K, hK⟩ := band_drains (slices := theSlices schematic)
    (y := lvl (component schematic p) + 1) theSlices_cover
  have hflood : FloodReach (extOf schematic) schematic (lvl (component schematic p) + 1)
      (erasedUpTo (extOf schematic) schematic (theSlices schematic)
        (lvl (component schematic p) + 1) K) (p.col.1 + 1, p.col.2) := by
    refine flood_of_ray fun t => ?_
    rintro (⟨h1, h2⟩ | ⟨h1, h2⟩)
    · exact h2 (hK _ h1 (Or.inl rfl))
    · exact h2 (hK _ h1 (Or.inr rfl))
  have hadj : colAdj (p.col.1 + 1, p.col.2) p.col := by
    refine ⟨(-1, 0), by simp [dirs], ?_⟩
    apply Prod.ext
    · simp only
      omega
    · simp
  obtain ⟨d, -, hd⟩ := exists_hasLeaveRank
    ⟨(p.col.1 + 1, p.col.2), p.col, hflood, hadj, p, self_mem_component hp, rfl⟩
  exact ⟨d, hd⟩

/-- **Buildability, from the schematic alone.** The slices are computed (`theSlices`),
their structure and every band rank are theorems, and the exterior is the canonical
one — the open plain beyond the schematic's xz-bounds. What remains is the physical
premise: blocks at or above the ground, every schematic-gateless connected slice on
the floor, and a start out on the plain, standing on the terrain rather than
underground — the same row as the build is fine. However the
black-box strategy chooses among the conforming available entries, the walk run
finishes the build — block by block: the run is `blocky`, every placement one block
landed against a solid face from a legal stance. -/
theorem buildable_on_foot (schematic : Finset Pos) (start : Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbottom : BottomSupported schematic (theSlices schematic))
    (hstart : extOf schematic start.col)
    (hstartY : 0 ≤ start.y) :
    ∃ es σ', WalkRun (extOf schematic) schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ' ∧
      σ'.built = schematic ∧ blocky es := by
  exact walk_buildable_conforming schematic (theSlices schematic) start habove
    (fun c hc yy hmem => by rcases hc with h | h | h | h <;> · have h1 := h _ hmem; simp at h1)
    (theSlices_good_of_bottom hbottom) theSlices_conn theSlices_disj
    theSlices_cover theSlices_rkP theSlices_rkL hstart hbottom hstartY

/-! # The decidable menu

The ledger menu is decidable: `Decidable (LedgerStep (extOf schematic) …)` and
`Decidable (ReserveFor (extOf schematic) …)` are honest instances — no side
conditions, the bounding box computed internally from the cells in play — so a span
replay (`replayB`) is a decidable proposition stated wholly in the proven menu's own
vocabulary, and `replayB_sound` certifies, through `span_linearize`, that a passing
replay's completion order is a ledger-conforming sequence.

The instances rest on a bounded decision core proven *exact*, not mirrored: the band
flood as an iterated step function over a finite box of columns, equal to `FloodReach`
in both directions (`floodB_sound`/`floodB_complete` — a step entering the box from
beyond it lands on an exterior column, so nothing is missed); the erasure rounds equal
to `erasedUpTo`; and the ranks equal to `HasPeel`/`HasLeaveRank`, the bounded search
complete because a least first-contact round is at most the band's cell count — below
it the erasure grows strictly (`first_round_le_card`). Everything bounded is internal
to the instances; no exported statement mentions it. -/

/-! ## Option-guarded quantifiers and the bounded search -/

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

/-! ## The box and the bounded flood -/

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

/-- The cells of `S` sit strictly inside the box: every column beside one is in the
box, and every in-box column beside an outside-box one is exterior. -/
def InBox (S : Finset Pos) (lo hi : ℤ × ℤ) : Prop :=
  ∀ q ∈ S, lo.1 < q.x ∧ q.x < hi.1 ∧ lo.2 < q.z ∧ q.z < hi.2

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

theorem neighbor_in_box {lo hi : ℤ × ℤ} {q : Pos}
    (hq : lo.1 < q.x ∧ q.x < hi.1 ∧ lo.2 < q.z ∧ q.z < hi.2) {d : ℤ × ℤ}
    (hd : d ∈ dirs) : (q.col.1 + d.1, q.col.2 + d.2) ∈ boxB lo hi := by
  have hb := dirs_bound hd
  rw [mem_boxB]
  change lo.1 ≤ q.x + d.1 ∧ q.x + d.1 ≤ hi.1 ∧ lo.2 ≤ q.z + d.2 ∧ q.z + d.2 ≤ hi.2
  omega

theorem touchedB_iff {schematic E : Finset Pos} {y : ℤ} {lo hi : ℤ × ℤ}
    {S : Finset Pos} (hbox : InBox schematic lo hi) (hS : InBox S lo hi) :
    touchedB schematic E y lo hi S ↔ Touched (extOf schematic) schematic y ↑E S := by
  constructor
  · rintro ⟨q, hq, hrow, d, hd, hmem⟩
    exact ⟨(q.col.1 + d.1, q.col.2 + d.2), q.col, floodB_sound hmem,
      (show colAdj q.col _ from ⟨d, hd, rfl⟩).symm, q, hq, rfl, hrow⟩
  · rintro ⟨c, c', hr, hadj, q, hq, rfl, hrow⟩
    obtain ⟨d, hd, rfl⟩ := hadj.symm
    exact ⟨q, hq, hrow, d, hd,
      floodB_complete hbox hr (neighbor_in_box (hS q hq) hd)⟩

theorem touchedLB_iff {schematic E : Finset Pos} {y : ℤ} {lo hi : ℤ × ℤ}
    {S : Finset Pos} (hbox : InBox schematic lo hi) (hS : InBox S lo hi) :
    touchedLB schematic E y lo hi S ↔
      LeaveTouched (extOf schematic) schematic y ↑E S := by
  constructor
  · rintro ⟨q, hq, d, hd, hmem⟩
    exact ⟨(q.col.1 + d.1, q.col.2 + d.2), q.col, floodB_sound hmem,
      (show colAdj q.col _ from ⟨d, hd, rfl⟩).symm, q, hq, rfl⟩
  · rintro ⟨c, c', hr, hadj, q, hq, rfl⟩
    obtain ⟨d, hd, rfl⟩ := hadj.symm
    exact ⟨q, hq, d, hd, floodB_complete hbox hr (neighbor_in_box (hS q hq) hd)⟩

/-- The union of a slice list's cells. -/
def listUnion (l : List (Finset Pos)) : Finset Pos := l.foldr (· ∪ ·) ∅

theorem mem_listUnion {l : List (Finset Pos)} {q : Pos} :
    q ∈ listUnion l ↔ ∃ S ∈ l, q ∈ S := by
  unfold listUnion
  induction l with
  | nil => simp
  | cons S t ih => simp [ih]

/-- One erasure round (`erasedUpTo`'s step, as a function of the set). -/
def erasedStep (schematic : Finset Pos) (slices : List (Finset Pos)) (y : ℤ)
    (lo hi : ℤ × ℤ) (E : Finset Pos) : Finset Pos :=
  E ∪ listUnion (slices.filter fun S => decide (touchedB schematic E y lo hi S))

/-- The erasure rounds, bounded (`erasedUpTo`). -/
def erasedB (schematic : Finset Pos) (slices : List (Finset Pos)) (y : ℤ)
    (lo hi : ℤ × ℤ) : ℕ → Finset Pos
  | 0 => ∅
  | k + 1 => erasedStep schematic slices y lo hi (erasedB schematic slices y lo hi k)

theorem erasedB_eq {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} (hbox : InBox schematic lo hi)
    (hsub : ∀ S ∈ slices, InBox S lo hi) (k : ℕ) :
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
    {lo hi : ℤ × ℤ} (k : ℕ) :
    erasedB schematic slices y lo hi k ⊆ listUnion slices := by
  induction k with
  | zero => simp [erasedB]
  | succ n ih =>
    refine Finset.union_subset ih ?_
    intro q hq
    obtain ⟨S, hSf, hqS⟩ := mem_listUnion.mp hq
    exact mem_listUnion.mpr ⟨S, (List.mem_filter.mp hSf).1, hqS⟩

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

theorem erasedB_mono_succ {schematic : Finset Pos} {slices : List (Finset Pos)}
    {y : ℤ} {lo hi : ℤ × ℤ} (k : ℕ) :
    erasedB schematic slices y lo hi k ⊆ erasedB schematic slices y lo hi (k + 1) :=
  Finset.subset_union_left

/-- **The fuel bound**: a first-true round of any erasure-driven test is at most the
band's cell count — below it the erasure grows strictly, and it lives inside the
slices' union. -/
theorem first_round_le_card {schematic : Finset Pos} {slices : List (Finset Pos)}
    {y : ℤ} {lo hi : ℤ × ℤ} {P : Finset Pos → Prop} {p : ℕ}
    (hp : P (erasedB schematic slices y lo hi p))
    (hmin : ∀ j < p, ¬ P (erasedB schematic slices y lo hi j)) :
    p ≤ (listUnion slices).card := by
  by_contra hgt
  push Not at hgt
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
  have h2 := Finset.card_le_card
    (erasedB_subset (schematic := schematic) (slices := slices) (y := y)
      (lo := lo) (hi := hi) p)
  omega

/-- The rank fuel: every first-contact round is at most the band cells' count. -/
def fuelB (slices : List (Finset Pos)) : ℕ := (listUnion slices).card + 1

/-- The bounded reach rank (`HasPeel`): the first round whose flood touches `S`. -/
def peelB (schematic : Finset Pos) (slices : List (Finset Pos)) (y : ℤ)
    (lo hi : ℤ × ℤ) (S : Finset Pos) : Option ℕ :=
  firstSuch (fun k => touchedB schematic (erasedB schematic slices y lo hi k) y lo hi S)
    0 (fuelB slices)

/-- The bounded escape rank (`HasLeaveRank`). -/
def leaveB (schematic : Finset Pos) (slices : List (Finset Pos)) (y : ℤ)
    (lo hi : ℤ × ℤ) (S : Finset Pos) : Option ℕ :=
  firstSuch (fun k => touchedLB schematic (erasedB schematic slices y lo hi k) y lo hi S)
    0 (fuelB slices)

theorem peelB_sound {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} {S : Finset Pos} {p : ℕ} (hbox : InBox schematic lo hi)
    (hsub : ∀ T ∈ slices, InBox T lo hi) (hS : InBox S lo hi)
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
    (hsub : ∀ T ∈ slices, InBox T lo hi) (hS : InBox S lo hi)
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
      (P := fun E => touchedB schematic E y lo hi S) hp hmin
    unfold fuelB
    omega)

theorem leaveB_sound {schematic : Finset Pos} {slices : List (Finset Pos)} {y : ℤ}
    {lo hi : ℤ × ℤ} {S : Finset Pos} {d : ℕ} (hbox : InBox schematic lo hi)
    (hsub : ∀ T ∈ slices, InBox T lo hi) (hS : InBox S lo hi)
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
    (hsub : ∀ T ∈ slices, InBox T lo hi) (hS : InBox S lo hi)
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
      (P := fun E => touchedLB schematic E y lo hi S) hp hmin
    unfold fuelB
    omega)

/-! ## The ledger, decidably: everything quoted verbatim from the spec -/

/-- A ranked slice holds a band cell: the row witness of its first contact. -/
theorem HasPeel_row {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {S : Finset Pos} {r : ℕ}
    (h : HasPeel Ext schematic slices y S r) : ∃ q ∈ S, q.y = y ∨ q.y = y + 1 := by
  obtain ⟨⟨c, c', hr, hadj, q, hq, hcol, hrow⟩, -⟩ := h
  exact ⟨q, hq, hrow⟩

/-- The bands that can rank `T`: one of its cells sits at the band's feet or head row. -/
def bandsOfB (T : Finset Pos) : Finset ℤ :=
  T.image Pos.y ∪ (T.image Pos.y).image (· - 1)

theorem mem_bandsOfB_of_rank {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {T : Finset Pos} {r : ℕ}
    (h : HasPeel Ext schematic slices y T r) : y ∈ bandsOfB T := by
  obtain ⟨q, hq, hrow⟩ := HasPeel_row h
  rw [bandsOfB, Finset.mem_union]
  rcases hrow with h1 | h1
  · exact Or.inl (Finset.mem_image.mpr ⟨q, hq, h1⟩)
  · exact Or.inr (Finset.mem_image.mpr ⟨q.y, Finset.mem_image.mpr ⟨q, hq, rfl⟩, by omega⟩)

/-- One eligibility comparison: the spec's conclusion, quoted verbatim, against each
charge form the pending `U` can carry in band `y`. -/
def eligCheckB (schematic : Finset Pos) (slices : List (Finset Pos)) (lo hi : ℤ × ℤ)
    (y : ℤ) (r : ℕ) (U : Finset Pos) : Prop :=
  ((∀ q ∈ U, q.y = y) →
    onSome (peelB schematic slices y lo hi U) fun d => d ≤ r) ∧
  ((∀ q ∈ U, q.y = y - 1) →
    onSome (leaveB schematic slices y lo hi U) fun d => d ≤ r)

set_option maxSynthPendingDepth 20 in
instance (schematic : Finset Pos) (slices : List (Finset Pos)) (lo hi : ℤ × ℤ)
    (y : ℤ) (r : ℕ) (U : Finset Pos) :
    Decidable (eligCheckB schematic slices lo hi y r U) := by
  unfold eligCheckB
  haveI i2 : Decidable (onSome (peelB schematic slices y lo hi U) fun d => d ≤ r) :=
    inferInstance
  haveI i3 : Decidable (onSome (leaveB schematic slices y lo hi U) fun d => d ≤ r) :=
    inferInstance
  exact inferInstance

/-- Body eligibility, decidably: `PeelEligibleB` with the ranks computed, the spec's
conclusion quoted verbatim, and the `∀ y` collapsed onto the bands that can rank the
choice. -/
def eligB (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (lo hi : ℤ × ℤ) (T : Finset Pos) : Prop :=
  ∀ y ∈ bandsOfB T,
    onSome (peelB schematic slices y lo hi T) fun r =>
      ∀ U ∈ remaining, U ≠ T → eligCheckB schematic slices lo hi y r U

instance (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (lo hi : ℤ × ℤ) (T : Finset Pos) :
    Decidable (eligB schematic slices remaining lo hi T) := by
  unfold eligB
  exact inferInstance

theorem elig_iff {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {T : Finset Pos}
    (hbox : InBox schematic lo hi) (hsl : ∀ S ∈ slices, InBox S lo hi)
    (hrem : ∀ U ∈ remaining, InBox U lo hi) (hT : InBox T lo hi) :
    PeelEligibleB (extOf schematic) schematic slices remaining T ↔
      eligB schematic slices remaining lo hi T := by
  constructor
  · intro h y hy r hr U hU hUT
    have hp := peelB_sound hbox hsl hT hr
    constructor
    · intro hUlev d hd
      exact h y r hp U hU hUT d (Or.inl ⟨hUlev, peelB_sound hbox hsl (hrem U hU) hd⟩)
    · intro hUlev d hd
      exact h y r hp U hU hUT d (Or.inr ⟨hUlev, leaveB_sound hbox hsl (hrem U hU) hd⟩)
  · intro h y r hp U hU hUT d hch
    have h2 := h y (mem_bandsOfB_of_rank hp) r (peelB_complete hbox hsl hT hp) U hU hUT
    rcases hch with ⟨hUlev, hpU⟩ | ⟨hUlev, hlU⟩
    · exact h2.1 hUlev d (peelB_complete hbox hsl (hrem U hU) hpU)
    · exact h2.2 hUlev d (leaveB_complete hbox hsl (hrem U hU) hlU)

/-- The drain relation, decidably (`Drains`, quoted verbatim). -/
def drainsB (schematic : Finset Pos) (slices : List (Finset Pos)) (lo hi : ℤ × ℤ)
    (R U : Finset Pos) : Prop :=
  onSomeE (peelB schematic slices (lvl R - 1) lo hi R) fun r =>
    (∀ q ∈ U, q.y = lvl R - 2) ∧
      onSomeE (leaveB schematic slices (lvl R - 1) lo hi U) fun d => r < d

instance (schematic : Finset Pos) (slices : List (Finset Pos)) (lo hi : ℤ × ℤ)
    (R U : Finset Pos) : Decidable (drainsB schematic slices lo hi R U) := by
  unfold drainsB
  exact inferInstance

theorem drains_iff {schematic : Finset Pos} {slices : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {R U : Finset Pos}
    (hbox : InBox schematic lo hi) (hsl : ∀ S ∈ slices, InBox S lo hi)
    (hR : InBox R lo hi) (hU : InBox U lo hi) :
    Drains (extOf schematic) schematic slices R U ↔
      drainsB schematic slices lo hi R U := by
  constructor
  · rintro ⟨r, d, hpR, hUlev, hlU, hrd⟩
    exact ⟨r, peelB_complete hbox hsl hR hpR, hUlev,
      d, leaveB_complete hbox hsl hU hlU, hrd⟩
  · rintro ⟨r, hr, hUlev, d, hd, hrd⟩
    exact ⟨r, d, peelB_sound hbox hsl hR hr, hUlev, leaveB_sound hbox hsl hU hd, hrd⟩

/-- A plus cell sits within one of its centre. -/
theorem inPlus_close {x c : Pos} (hc : inPlus x c) :
    x.x - 1 ≤ c.x ∧ c.x ≤ x.x + 1 ∧ x.z - 1 ≤ c.z ∧ c.z ≤ x.z + 1 := by
  rcases hc with rfl | ⟨d, hd, rfl⟩
  · omega
  · have hb := dirs_bound hd
    change x.x - 1 ≤ x.x + d.1 ∧ x.x + d.1 ≤ x.x + 1 ∧
      x.z - 1 ≤ x.z + d.2 ∧ x.z + d.2 ≤ x.z + 1
    omega

theorem plus_col_in_box {lo hi : ℤ × ℤ} {x c : Pos}
    (hx : lo.1 < x.x ∧ x.x < hi.1 ∧ lo.2 < x.z ∧ x.z < hi.2) (hc : inPlus x c) :
    c.col ∈ boxB lo hi := by
  have h5 := inPlus_close hc
  obtain ⟨h1, h2, h3, h4⟩ := hx
  rw [mem_boxB]
  change lo.1 ≤ c.x ∧ c.x ≤ hi.1 ∧ lo.2 ≤ c.z ∧ c.z ≤ hi.2
  omega

/-- The seed exemption, decidably (`GapSeeded`, quoted verbatim). -/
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

theorem gapSeeded_iff {schematic : Finset Pos} {slices : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {R : Finset Pos}
    (hbox : InBox schematic lo hi) (hsl : ∀ S ∈ slices, InBox S lo hi)
    (hR : InBox R lo hi) :
    GapSeeded (extOf schematic) schematic slices R ↔
      gapSeededB schematic slices lo hi R := by
  constructor
  · rintro ⟨r, hp, x, hx, c, hin, hfl, h1, h2⟩
    refine ⟨r, peelB_complete hbox hsl hR hp, x, hx, c, inPlus_iff_mem.mp hin, ?_,
      h1, h2⟩
    have h3 : FloodReach (extOf schematic) schematic (lvl R - 1)
        ↑(erasedB schematic slices (lvl R - 1) lo hi (r + 1)) c.col := by
      rw [erasedB_eq hbox hsl]
      exact hfl
    exact floodB_complete hbox h3 (plus_col_in_box (hR x hx) hin)
  · rintro ⟨r, hp, x, hx, c, hin, hfl, h1, h2⟩
    refine ⟨r, peelB_sound hbox hsl hR hp, x, hx, c, inPlus_iff_mem.mpr hin, ?_,
      h1, h2⟩
    have h3 := floodB_sound hfl
    rwa [erasedB_eq hbox hsl] at h3

/-- The reservation, decidably (`ReserveFor`, quoted verbatim). -/
def reserveB (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (lo hi : ℤ × ℤ) (built : Finset Pos) (T : Finset Pos) : Prop :=
  ∀ R ∈ remaining, R ≠ T →
    (∃ U ∈ remaining, U ≠ T ∧ drainsB schematic slices lo hi R U) →
    (∃ b ∈ R, ∃ c ∈ plusList b, c.down ∈ schematic ∧ c.down ∉ built ∧ c.down ∉ T) ∨
    gapSeededB schematic slices lo hi R

instance (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (lo hi : ℤ × ℤ) (built : Finset Pos) (T : Finset Pos) :
    Decidable (reserveB schematic slices remaining lo hi built T) := by
  unfold reserveB
  exact inferInstance

theorem reserveFor_iff {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {built T : Finset Pos}
    (hbox : InBox schematic lo hi) (hsl : ∀ S ∈ slices, InBox S lo hi)
    (hrem : ∀ U ∈ remaining, InBox U lo hi) :
    ReserveFor (extOf schematic) schematic slices remaining built T ↔
      reserveB schematic slices remaining lo hi built T := by
  constructor
  · intro h R hR hRT hdr
    obtain ⟨U, hU, hUT, hdrB⟩ := hdr
    rcases h R hR hRT
        ⟨U, hU, hUT, (drains_iff hbox hsl (hrem R hR) (hrem U hU)).mpr hdrB⟩ with
      h1 | h1
    · obtain ⟨b, hb, c, hin, h2, h3, h4⟩ := h1
      exact Or.inl ⟨b, hb, c, inPlus_iff_mem.mp hin, h2, h3, h4⟩
    · exact Or.inr ((gapSeeded_iff hbox hsl (hrem R hR)).mp h1)
  · intro h R hR hRT hdr
    obtain ⟨U, hU, hUT, hdrS⟩ := hdr
    rcases h R hR hRT
        ⟨U, hU, hUT, (drains_iff hbox hsl (hrem R hR) (hrem U hU)).mp hdrS⟩ with
      h1 | h1
    · obtain ⟨b, hb, c, hin, h2, h3, h4⟩ := h1
      exact Or.inl ⟨b, hb, c, inPlus_iff_mem.mpr hin, h2, h3, h4⟩
    · exact Or.inr ((gapSeeded_iff hbox hsl (hrem R hR)).mpr h1)

/-- The ledger step against a box holding everything in play. -/
theorem ledgerStep_iff {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {lo hi : ℤ × ℤ} {built T : Finset Pos}
    (hbox : InBox schematic lo hi) (hsl : ∀ S ∈ slices, InBox S lo hi)
    (hrem : ∀ U ∈ remaining, InBox U lo hi) (hT : InBox T lo hi) :
    LedgerStep (extOf schematic) schematic slices remaining built T ↔
      T ∈ remaining ∧ Gates schematic built T ∧
        eligB schematic slices remaining lo hi T ∧
        reserveB schematic slices remaining lo hi built T := by
  constructor
  · intro h
    exact ⟨h.mem, h.gates, (elig_iff hbox hsl hrem hT).mp h.elig,
      (reserveFor_iff hbox hsl hrem).mp h.reserve⟩
  · rintro ⟨h1, h2, h3, h4⟩
    exact ⟨h1, h2, (elig_iff hbox hsl hrem hT).mpr h3,
      (reserveFor_iff hbox hsl hrem).mpr h4⟩

/-! ## The instances: the box computed from the cells in play -/

/-- The padded lower corner of a cell set's bounds. -/
def loOf (cells : Finset Pos) : ℤ × ℤ :=
  if h : cells.Nonempty
  then ((cells.image Pos.x).min' (h.image _) - 1, (cells.image Pos.z).min' (h.image _) - 1)
  else (0, 0)

/-- The padded upper corner of a cell set's bounds. -/
def hiOf (cells : Finset Pos) : ℤ × ℤ :=
  if h : cells.Nonempty
  then ((cells.image Pos.x).max' (h.image _) + 1, (cells.image Pos.z).max' (h.image _) + 1)
  else (0, 0)

theorem inBox_of_subset {cells S : Finset Pos} (hS : S ⊆ cells) :
    InBox S (loOf cells) (hiOf cells) := by
  intro q hq
  have hne : cells.Nonempty := ⟨q, hS hq⟩
  unfold loOf hiOf
  rw [dif_pos hne, dif_pos hne]
  have h1 := Finset.min'_le (cells.image Pos.x) q.x (Finset.mem_image_of_mem _ (hS hq))
  have h2 := Finset.le_max' (cells.image Pos.x) q.x (Finset.mem_image_of_mem _ (hS hq))
  have h3 := Finset.min'_le (cells.image Pos.z) q.z (Finset.mem_image_of_mem _ (hS hq))
  have h4 := Finset.le_max' (cells.image Pos.z) q.z (Finset.mem_image_of_mem _ (hS hq))
  dsimp only
  refine ⟨by omega, by omega, by omega, by omega⟩

/-- Everything a ledger decision touches. -/
def hullOf (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (T : Finset Pos) : Finset Pos :=
  ((schematic ∪ listUnion slices) ∪ listUnion remaining) ∪ T

theorem hull_schematic {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {T : Finset Pos} : schematic ⊆ hullOf schematic slices remaining T := fun _ hq =>
  Finset.mem_union_left _ (Finset.mem_union_left _ (Finset.mem_union_left _ hq))

theorem hull_slices {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {T S : Finset Pos} (hS : S ∈ slices) :
    S ⊆ hullOf schematic slices remaining T := fun _ hq =>
  Finset.mem_union_left _ (Finset.mem_union_left _
    (Finset.mem_union_right _ (mem_listUnion.mpr ⟨S, hS, hq⟩)))

theorem hull_remaining {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {T U : Finset Pos} (hU : U ∈ remaining) :
    U ⊆ hullOf schematic slices remaining T := fun _ hq =>
  Finset.mem_union_left _ (Finset.mem_union_right _ (mem_listUnion.mpr ⟨U, hU, hq⟩))

theorem hull_T {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {T : Finset Pos} : T ⊆ hullOf schematic slices remaining T :=
  Finset.subset_union_right

/-- **The ledger menu is decidable.** No side conditions: the box is computed from the
cells in play, and `ledgerStep_iff` carries the decision to the proven menu. -/
instance (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (built T : Finset Pos) :
    Decidable (LedgerStep (extOf schematic) schematic slices remaining built T) :=
  decidable_of_iff _ (ledgerStep_iff
    (inBox_of_subset hull_schematic)
    (fun _ hS => inBox_of_subset (hull_slices hS))
    (fun _ hU => inBox_of_subset (hull_remaining hU))
    (inBox_of_subset hull_T)).symm

/-- **The reservation is decidable.** -/
instance (schematic : Finset Pos) (slices remaining : List (Finset Pos))
    (built T : Finset Pos) :
    Decidable (ReserveFor (extOf schematic) schematic slices remaining built T) :=
  decidable_of_iff _ (reserveFor_iff
    (hbox := inBox_of_subset (hull_schematic (slices := slices)
      (remaining := remaining) (T := T)))
    (fun _ hS => inBox_of_subset (hull_slices hS))
    (fun _ hU => inBox_of_subset (hull_remaining hU))).symm

/-! ## The certified replay -/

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

/-- One replay event's obligation, in the proven menu's own vocabulary: the full
ledger step at a begin, the reservation re-asserted for every open span at a finish. -/
def replayCheckB (schematic : Finset Pos) (slices : List (Finset Pos))
    (evs : List SpanEv) (i : ℕ) : SpanEv → Prop
  | .begin T =>
    LedgerStep (extOf schematic) schematic slices (remOf slices (evs.take i))
      (builtOf (evs.take i)) T
  | .finish _ =>
    ∀ T ∈ remOf slices (evs.take (i + 1)),
      SpanEv.begin T ∈ evs.take i →
      ReserveFor (extOf schematic) schematic slices (remOf slices (evs.take (i + 1)))
        (builtOf (evs.take (i + 1))) T

instance (schematic : Finset Pos) (slices : List (Finset Pos)) (evs : List SpanEv)
    (i : ℕ) (e : SpanEv) : Decidable (replayCheckB schematic slices evs i e) :=
  match e with
  | .begin T => inferInstanceAs (Decidable (LedgerStep _ _ _ _ _ T))
  | .finish _ => inferInstanceAs (Decidable (∀ T ∈ _, _ ∈ _ → ReserveFor _ _ _ _ _ T))

/-- The span replay, as one decidable proposition over the proven menu. -/
def replayB (schematic : Finset Pos) (slices : List (Finset Pos))
    (evs : List SpanEv) : Prop :=
  ∀ i < evs.length, onSome evs[i]? (replayCheckB schematic slices evs i)

instance (schematic : Finset Pos) (slices : List (Finset Pos)) (evs : List SpanEv) :
    Decidable (replayB schematic slices evs) := by
  unfold replayB
  exact inferInstance

/-- **The certified replay.** A passing replay certifies, through `span_linearize`,
that every slice satisfies the full ledger menu at its own finish: the completion
order is a ledger-conforming sequence of the proven menu. -/
theorem replayB_sound {schematic : Finset Pos} {slices : List (Finset Pos)}
    {evs : List SpanEv} (hrep : replayB schematic slices evs) :
    ∀ pre T post, evs = pre ++ SpanEv.finish T :: post →
      SpanEv.begin T ∈ pre → T ∉ finishedOf pre →
      LedgerStep (extOf schematic) schematic slices (remOf slices pre)
        (builtOf pre) T := by
  refine span_linearize ?_ ?_
  · intro pre T post hsplit
    have hlen : pre.length < evs.length := by
      rw [hsplit, List.length_append, List.length_cons]
      omega
    have h := hrep pre.length hlen (SpanEv.begin T)
      (by rw [hsplit]; exact getElem?_split pre _ post)
    replace h : LedgerStep (extOf schematic) schematic slices
        (remOf slices (evs.take pre.length)) (builtOf (evs.take pre.length)) T := h
    rwa [show evs.take pre.length = pre by rw [hsplit]; exact take_split pre _] at h
  · intro pre X post T hsplit hbT hTnf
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
    replace h₀ : LedgerStep (extOf schematic) schematic slices
        (remOf slices (evs.take pre₀.length)) (builtOf (evs.take pre₀.length)) T := h₀
    have hTs : T ∈ slices := (mem_remOf.mp h₀.mem).1
    have hlen : pre.length < evs.length := by
      rw [hsplit, List.length_append, List.length_cons]
      omega
    have h := hrep pre.length hlen (SpanEv.finish X)
      (by rw [hsplit]; exact getElem?_split pre _ post)
    replace h : ∀ T' ∈ remOf slices (evs.take (pre.length + 1)),
        SpanEv.begin T' ∈ evs.take pre.length →
        ReserveFor (extOf schematic) schematic slices
          (remOf slices (evs.take (pre.length + 1)))
          (builtOf (evs.take (pre.length + 1))) T' := h
    rw [show evs.take pre.length = pre by rw [hsplit]; exact take_split pre _,
      show evs.take (pre.length + 1) = pre ++ [SpanEv.finish X] by
        rw [hsplit]; exact take_split_succ pre _ post] at h
    exact h T (mem_remOf.mpr ⟨hTs, hTnf⟩) hbT

end Builder
