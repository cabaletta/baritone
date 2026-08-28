import Strategy

/-!
# The foundation layer: invariants, corridors, the ledger's facts, and the slicer

What the braid scheduler (`Braid.lean`/`Planes.lean`) consumes, proved order-free
from the rules alone. In file order:

* the order-free invariants of the plus constraint (`Inv.step`, `Inv.openSky`) and the
  shape search (`shape_exists`);
* the return maneuver made real: the static band flood transferred to live states
  (`FloodReach.escape`), peel accessibility (`peel_access`), and the walk-justified
  maneuvers (`Escape.walk_out`/`walk_in`, `mount`);
* the ledger's facts: the suspension mechanisms (`Held`, `Frozen`, `Waiting`,
  `GapSeeded`) with their revival lemmas, the direct-support reservation, and the
  progress ingredients (`min_level_unsuspended`, `bottom_thaw`, `exists_max_measure`,
  `peel_progress`, `ground_shape`);
* block-granular placement and access (`ShapeFits.placeEntryBlock`, `walk_to_landing`,
  `move_run`, `access_place`);
* the slicer (`component`, `theSlices`, `extOf`): the strategy's inputs computed and
  proven from the schematic — structure, connectivity, disjointness, coverage
  (`theSlices_good_of_bottom`, `theSlices_conn`, `theSlices_disj`, `theSlices_cover`),
  and the drained-band rank existence (`band_drains`, `theSlices_rkP`,
  `theSlices_rkL`).

`AxiomCheck.lean` audits the headline theorems that rest on this file down to
`[propext, Classical.choice, Quot.sound]`.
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

theorem skyBox_side_up {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) : skyBox b (b.side d).up :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩

theorem skyBox_side_upUp {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) : skyBox b (b.side d).up.up :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inr rfl⟩

theorem gateBox_down (b : Pos) : gateBox b b.down := ⟨b, Or.inl rfl, Or.inl rfl⟩

theorem gateBox_downDown (b : Pos) : gateBox b b.down.down := ⟨b, Or.inl rfl, Or.inr rfl⟩

theorem gateBox_side_down {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) :
    gateBox b (b.side d).down :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩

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

/-- **Any gate-respecting step preserves the invariant** — no ordering assumption. The new
cell is sound by its own step precondition; old cells only see `built` grow. -/
theorem Inv.step {schematic : Finset Pos} {σ σ' : State} {e : Event}
    (hI : Inv schematic σ) (hs : Step schematic σ e σ') : Inv schematic σ' := by
  cases hs with
  | returnManeuver hdesc hcell hhead hstand hscaf =>
    exact ⟨fun s hs q hq hgq => hI.gateSound s hs q hq hgq, fun p hp => hI.scafFree p hp⟩
  | move hadj hy hstand hcell hhead hdesc hasc =>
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
  | unscaffold hc hsight =>
    constructor
    · intro s hs q hq hgq
      rcases hs with h | h
      · exact hI.gateSound s (Or.inl h) q hq hgq
      · exact hI.gateSound s (Or.inr (Finset.mem_of_mem_erase h)) q hq hgq
    · intro p hp
      exact hI.scafFree p (Finset.mem_of_mem_erase hp)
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

/-- **Standing is an invariant of `Run`.** From a standable stance, every state a
gate-respecting run visits — the endpoint included — leaves the player standing: each
step preserves the stance (`Step.standing`), with the open sky each visited state's own
invariant supplies (`Inv.openSky`). This is the model twin of the validator's
`canStand(player)` checks — standing holds from step zero and is re-checked at every
placement, scaffold, and break. -/
theorem Run.standing {schematic : Finset Pos} {σ σ' : State} {es : List Event}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (h : Run schematic (Inv schematic) σ es σ')
    (hst : stanceOK σ σ.feet) : stanceOK σ' σ'.feet := by
  induction h with
  | nil _ => exact hst
  | cons hI hstep _ ih => exact ih (hstep.standing (hI.openSky habove) hst)

/-! ## Transport across a single placement, and flood construction

The access guard's self-landing route — reach the owed block's own corridor or leap
plane and land at one of its stances, `l := w` in `AccessibleFrom`'s reunion — runs on
four generic pieces of placement physics: a stance and a plane flood survive a placement
that avoids their cells, a fully open plane floods everywhere, and an imprintable
unplaced block always offers a standable stance under the open sky. Nothing here names a
slice order or a menu; these are the pieces any re-establishment argument spends. -/

/-- A standable stance survives a placement that lands in neither of its two body cells:
the footing only accretes, and the placed cell is excluded per hypothesis. The scaffold
set and the feet ride along untouched. -/
theorem stanceOK_insert_built {σ : State} {s b f : Pos}
    (h : stanceOK σ s) (h1 : b ≠ s) (h2 : b ≠ s.up) :
    stanceOK (⟨insert b σ.built, σ.scaf, f⟩ : State) s := by
  refine ⟨State.solid_mono (σ := σ) (σ' := ⟨insert b σ.built, σ.scaf, f⟩)
    (Finset.subset_insert _ _) Finset.Subset.rfl h.1, ?_, ?_⟩
  · rintro (hy | hb | hs)
    · exact h.2.1 (Or.inl hy)
    · rcases Finset.mem_insert.mp hb with rfl | hb
      · exact h1 rfl
      · exact h.2.1 (Or.inr (Or.inl hb))
    · exact h.2.1 (Or.inr (Or.inr hs))
  · rintro (hy | hb | hs)
    · exact h.2.2 (Or.inl hy)
    · rcases Finset.mem_insert.mp hb with rfl | hb
      · exact h2 rfl
      · exact h.2.2 (Or.inr (Or.inl hb))
    · exact h.2.2 (Or.inr (Or.inr hs))

/-- An open column survives a placement that lands in neither of its two cells at the
plane — `openCol` is scaffold-blind and reads exactly those two cells. -/
theorem openCol_insert_built {σ : State} {y : ℤ} {c : ℤ × ℤ} {b f : Pos}
    {S : Finset Pos} (h : openCol σ y c) (h1 : b ≠ colPos c y) (h2 : b ≠ colPos c (y + 1)) :
    openCol (⟨insert b σ.built, S, f⟩ : State) y c := by
  refine ⟨h.1, fun hb => ?_, fun hb => ?_⟩
  · rcases Finset.mem_insert.mp hb with he | hb
    · exact h1 he.symm
    · exact h.2.1 hb
  · rcases Finset.mem_insert.mp hb with he | hb
    · exact h2 he.symm
    · exact h.2.2 hb

/-- The plane form: a placement at any other plane misses both of the column's cells
outright. -/
theorem openCol_insert_offplane {σ : State} {y : ℤ} {c : ℤ × ℤ} {b f : Pos}
    {S : Finset Pos} (h : openCol σ y c) (hb1 : b.y ≠ y) (hb2 : b.y ≠ y + 1) :
    openCol (⟨insert b σ.built, S, f⟩ : State) y c :=
  openCol_insert_built h (fun he => hb1 (by rw [he])) (fun he => hb2 (by rw [he]))

/-- A plane flood survives a placement at any other plane: every column of the chain is
read only at the flood's own two rows. This is the two-sided form of
`escape_mono_built_below` (`proof/Braid.lean`) for a single placed cell — the fresh
block may also sit ABOVE the flood, which is where a landing's corridors live relative
to the blocks beneath it. -/
theorem escape_insert_offplane {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ} {c : ℤ × ℤ}
    {b f : Pos} {S : Finset Pos}
    (h : Escape Ext σ y c) (hb1 : b.y ≠ y) (hb2 : b.y ≠ y + 1) :
    Escape Ext (⟨insert b σ.built, S, f⟩ : State) y c := by
  induction h with
  | ext hc hopen => exact .ext hc (openCol_insert_offplane hopen hb1 hb2)
  | step _ hadj hopen ih => exact .step ih hadj (openCol_insert_offplane hopen hb1 hb2)

/-- Distance-descending path construction on an open plane: with every column open,
a flooded column floods every other, one cardinal step at a time. -/
theorem escape_of_all_open_aux {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ}
    (hopen : ∀ c, openCol σ y c) :
    ∀ (n : ℕ) (c c' : ℤ × ℤ), (c'.1 - c.1).natAbs + (c'.2 - c.2).natAbs = n →
      Escape Ext σ y c → Escape Ext σ y c' := by
  intro n
  induction n with
  | zero =>
    intro c c' hd h
    have h1 : c'.1 = c.1 := by omega
    have h2 : c'.2 = c.2 := by omega
    have he : c' = c := Prod.ext h1 h2
    rwa [he]
  | succ n ih =>
    intro c c' hd h
    rcases lt_trichotomy c'.1 c.1 with hlt | heq | hgt
    · refine ih (c.1 - 1, c.2) c' (by simp only; omega)
        (.step h ⟨(-1, 0), by simp [dirs], by simp [sub_eq_add_neg]⟩ (hopen _))
    · rcases lt_trichotomy c'.2 c.2 with hzlt | hzeq | hzgt
      · refine ih (c.1, c.2 - 1) c' (by simp only; omega)
          (.step h ⟨(0, -1), by simp [dirs], by simp [sub_eq_add_neg]⟩ (hopen _))
      · omega
      · refine ih (c.1, c.2 + 1) c' (by simp only; omega)
          (.step h ⟨(0, 1), by simp [dirs], by simp⟩ (hopen _))
    · refine ih (c.1 + 1, c.2) c' (by simp only; omega)
        (.step h ⟨(1, 0), by simp [dirs], by simp⟩ (hopen _))

/-- **A fully open plane floods everywhere.** With every column open at plane `y` and
any exterior column at all, the level walk reaches every column — the plain's own
freedom, spent at pristine and near-pristine states where a whole plane is clear of
placements. -/
theorem escape_of_all_open {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ} {c₀ : ℤ × ℤ}
    (hex : Ext c₀) (hopen : ∀ c, openCol σ y c) (c : ℤ × ℤ) : Escape Ext σ y c :=
  escape_of_all_open_aux hopen _ c₀ c rfl (.ext hex (hopen c₀))

/-- **An imprintable unplaced block offers a standable stance.** Java registers work by
face contact and imprints it on a standable stance; under the open sky the model's
counterpart is unconditional: a solid cell below gives the jump stance, a solid cardinal
side gives that side's perch, and a solid cell above an unplaced schematic block is
impossible outright (`Inv.openSky`). This is the stance the self-landing arms of
`AccessibleFrom` run on. -/
theorem imprintable_stance {schematic : Finset Pos} {σ : State} {w : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ)
    (hw : w ∈ schematic) (hwb : w ∉ σ.built)
    (himp : σ.solid w.down ∨ σ.solid w.up ∨ ∃ d ∈ dirs, σ.solid (w.side d)) :
    ∃ s, workStance w s ∧ stanceOK σ s := by
  have hsky := hI.openSky habove
  have hwair : ¬ σ.solid w := by
    rintro (hy | hb | hs)
    · have := habove w hw
      omega
    · exact hwb hb
    · exact hI.scafFree w hs hw
  rcases himp with hdn | hup | ⟨d, hd, hside⟩
  · exact ⟨w, Or.inl rfl, hdn, hwair, hsky w hw hwb _ (skyBox_up w)⟩
  · exact absurd hup (hsky w hw hwb _ (skyBox_up w))
  · refine ⟨(w.side d).up, Or.inr ⟨d, hd, rfl⟩, ?_, ?_, ?_⟩
    · rw [Pos.up_down]
      exact hside
    · exact hsky w hw hwb _ (skyBox_side_up w hd)
    · exact hsky w hw hwb _ (skyBox_side_upUp w hd)

/-- The self-landing corridor arm of `AccessibleFrom`, packaged: land at the owed block
itself along its own approach corridor — the reunion with `l := w` and no walk after
the landing. -/
theorem AccessibleFrom.of_self_corridor {Ext : ℤ × ℤ → Prop} {σ : State}
    {owed : Set Pos} {perch w e s : Pos} (hw : w ∈ owed) (he : Move σ perch e)
    (hee : Escape Ext σ e.y e.col) (hle : w.y + 1 ≤ e.y)
    (hesc : Escape Ext σ (w.y + 1) w.col) (hs : workStance w s) (hst : stanceOK σ s) :
    AccessibleFrom Ext σ owed perch w :=
  Or.inr ⟨e, he, hee, w, hw, s, Or.inl ⟨hle, hesc, hs, hst⟩, s, hs, .refl⟩

/-- The self-landing flat-leap arm of `AccessibleFrom`, packaged: land ON the owed
block's own standable jump stance through the flat corridor at its plane. -/
theorem AccessibleFrom.of_self_leap {Ext : ℤ × ℤ → Prop} {σ : State} {owed : Set Pos}
    {perch w e : Pos} (hw : w ∈ owed) (he : Move σ perch e)
    (hee : Escape Ext σ e.y e.col) (hle : w.y ≤ e.y)
    (hesc : Escape Ext σ w.y w.col) (hst : stanceOK σ w) :
    AccessibleFrom Ext σ owed perch w :=
  Or.inr ⟨e, he, hee, w, hw, w, Or.inr ⟨rfl, hle, hesc, hst⟩, w, Or.inl rfl, .refl⟩

/-- `HandleAccessibleFrom`'s approach-corridor arm, packaged. -/
theorem HandleAccessibleFrom.of_corridor {Ext : ℤ × ℤ → Prop} {σ : State}
    {owed : Set Pos} {perch a e : Pos} (he : Move σ perch e)
    (hee : Escape Ext σ e.y e.col) (hle : a.y + 1 ≤ e.y)
    (hesc : Escape Ext σ (a.y + 1) a.col) (hst : stanceOK σ a) :
    HandleAccessibleFrom Ext σ owed perch a :=
  Or.inr ⟨e, he, hee, Or.inl ⟨hle, hesc, hst⟩⟩

/-- `HandleAccessibleFrom`'s flat-leap arm, packaged. -/
theorem HandleAccessibleFrom.of_leap {Ext : ℤ × ℤ → Prop} {σ : State}
    {owed : Set Pos} {perch a e : Pos} (he : Move σ perch e)
    (hee : Escape Ext σ e.y e.col) (hle : a.y ≤ e.y)
    (hesc : Escape Ext σ a.y a.col) (hst : stanceOK σ a) :
    HandleAccessibleFrom Ext σ owed perch a :=
  Or.inr ⟨e, he, hee, Or.inr (Or.inl ⟨hle, hesc, hst⟩)⟩

/-- **Exhaustiveness of the shape search, from the plus gate alone.** If any block of the
slice has anything solid in its gate box, some block of the slice admits a shape with
genuinely free pillar cells. The case promotions are the point: a pillar cell that turns
out solid is itself a support for a closer shape, and a pillar cell that turns out to be
schematic is either in the slice's own gate box — hence already built, contradiction — or,
by same-level closure, a block of this very slice with a better contact of its own. The
gap arm carries `gapEverBreakable`, and its failure promotes the same way: with no sneak
direction ever open, the probed direction's own cells serve — a solid side is a lateral
contact, a solid side-down is the diag1 footing, and a schematic side over that footing
is a slice-mate resting directly on it. This
is why the Java scan (`touchesSlice` first, then `offerDiagonalPillars` with `pillarViable`)
cannot run out of candidates. -/
theorem shape_exists (schematic : Finset Pos) (σ : State) (S : Finset Pos)
    (hgate : ∀ b ∈ S, ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
    (hclosed : ∀ a ∈ S, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ S)
    (hseed : ∃ b ∈ S, ∃ q, gateBox b q ∧ σ.solid q) :
    ∃ b ∈ S, ∃ sh, ShapeFits schematic σ b sh := by
  have own : ∀ b ∈ S, σ.solid b.down.down →
      ∃ b' ∈ S, ∃ sh, ShapeFits schematic σ b' sh := by
    intro b hb hsupp
    by_cases h1 : σ.solid b.down
    · exact ⟨b, hb, .direct, trivial, h1, by intro c hc; simp [Shape.cells] at hc, trivial⟩
    by_cases hbr : ∃ d ∈ dirs, 0 ≤ (b.side d).down.y ∧ (b.side d) ∉ σ.built ∧
        (b.side d).down ∉ σ.built ∧ (b.side d).down ∉ schematic
    · refine ⟨b, hb, .gap, trivial, hsupp, ?_, hbr⟩
      intro c hc
      simp [Shape.cells] at hc
      subst hc
      exact ⟨h1, fun hmem => h1 (Or.inr (Or.inl (hgate b hb _ hmem (gateBox_down b))))⟩
    · -- no sneak direction ever opens: the probed direction's cells promote instead
      have hd0 : ((1 : ℤ), (0 : ℤ)) ∈ dirs := by simp [dirs]
      by_cases hside : σ.solid (b.side (1, 0))
      · exact ⟨b, hb, .lateral (1, 0), hd0, hside,
          by intro c hc; simp [Shape.cells] at hc, trivial⟩
      · have hsd : σ.solid (b.side (1, 0)).down := by
          by_contra hnsd
          by_cases hmem : (b.side (1, 0)).down ∈ schematic
          · exact hnsd (Or.inr (Or.inl (hgate b hb _ hmem (gateBox_side_down b hd0))))
          · refine hbr ⟨(1, 0), hd0, ?_, fun h => hside (Or.inr (Or.inl h)),
              fun h => hnsd (Or.inr (Or.inl h)), hmem⟩
            by_contra h0
            exact hnsd (Or.inl (by omega))
        by_cases hmem : b.side (1, 0) ∈ schematic
        · -- the side cell is a slice-mate resting directly on the diag1 footing
          exact ⟨b.side (1, 0), hclosed b hb _ hmem rfl ⟨(1, 0), hd0, rfl⟩, .direct,
            trivial, hsd, by intro c hc; simp [Shape.cells] at hc, trivial⟩
        · refine ⟨b, hb, .diag1 (1, 0), hd0, hsd, ?_, trivial⟩
          intro c hc
          simp [Shape.cells] at hc
          subst hc
          exact ⟨hside, hmem⟩
  obtain ⟨b, hb, q, ⟨c, hc, hq⟩, hqs⟩ := hseed
  rcases hc with hcb | ⟨d, hd, rfl⟩
  · -- own column
    rw [hcb] at hq
    rcases hq with rfl | rfl
    · exact ⟨b, hb, .direct, trivial, hqs, by intro c hc; simp [Shape.cells] at hc, trivial⟩
    · exact own b hb hqs
  · -- side column
    by_cases hcs : σ.solid (b.side d)
    · exact ⟨b, hb, .lateral d, hd, hcs, by intro c hc; simp [Shape.cells] at hc, trivial⟩
    by_cases hcm : b.side d ∈ schematic
    · -- the side cell is schematic: by closure it is a block of this slice, with the
      -- support in its own column — promote to that block's own shape
      have hcS : b.side d ∈ S := hclosed b hb _ hcm rfl ⟨d, hd, rfl⟩
      rcases hq with rfl | rfl
      · exact ⟨b.side d, hcS, .direct, trivial, hqs,
          by intro c hc; simp [Shape.cells] at hc, trivial⟩
      · exact own _ hcS hqs
    · rcases hq with rfl | rfl
      · refine ⟨b, hb, .diag1 d, hd, hqs, ?_, trivial⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hcs, hcm⟩
      · by_cases hc2 : σ.solid ((b.side d).down)
        · refine ⟨b, hb, .diag1 d, hd, hc2, ?_, trivial⟩
          intro c hc
          simp [Shape.cells] at hc
          subst hc
          exact ⟨hcs, hcm⟩
        · refine ⟨b, hb, .diag2 d, hd, hqs, ?_, trivial⟩
          intro c hc
          simp [Shape.cells] at hc
          rcases hc with rfl | rfl
          · exact ⟨hc2, fun hmem =>
              hc2 (Or.inr (Or.inl (hgate b hb _ hmem (gateBox_side_down b hd))))⟩
          · exact ⟨hcs, hcm⟩

/-- **The fresh-unlock shape, support pinned to the seed.** When nothing solid has the
seed in its gate box (true the instant the seed's slice completes), the shape search
never promotes away from the
seed: it returns a shape resting exactly on it. This is the forced connection: entry =
the top of the just-completed slice = the player's feet. -/
theorem shape_fresh {schematic : Finset Pos} {σ : State} {S : Finset Pos} {s b₀ : Pos}
    (hgate : ∀ b ∈ S, ∀ q ∈ schematic, gateBox b q → σ.solid q)
    (hclosed : ∀ a ∈ S, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ S)
    (hshield : ∀ c, gateBox c s → ¬ σ.solid c)
    (hb₀ : b₀ ∈ S) (hs : σ.solid s) (hseed : gateBox b₀ s) :
    ∃ b ∈ S, ∃ sh, ShapeFits schematic σ b sh ∧ sh.support b = s := by
  -- the shield opens every sneak direction of a gap resting on the seed: both lower
  -- sight cells hold the seed in their own gate boxes, and a schematic side-down would
  -- be solid by the slice's gates — `gapEverBreakable`, for free
  have hbr : ∀ b' ∈ S, s = b'.down.down → Shape.gap.everBreakable schematic σ b' := by
    intro b' hb'S hs_eq
    subst hs_eq
    have hd0 : ((1 : ℤ), (0 : ℤ)) ∈ dirs := by simp [dirs]
    obtain ⟨d', hd', hinv⟩ := dirs_neg hd0
    have h1 : ¬ σ.solid (b'.side (1, 0)) := by
      refine hshield _ ⟨(b'.side (1, 0)).side d', Or.inr ⟨d', hd', rfl⟩, Or.inr ?_⟩
      rw [hinv b']
    have h2 : ¬ σ.solid ((b'.side (1, 0)).down) := by
      refine hshield _ ⟨((b'.side (1, 0)).down).side d', Or.inr ⟨d', hd', rfl⟩, Or.inl ?_⟩
      rw [show ((b'.side (1, 0)).down).side d' = ((b'.side (1, 0)).side d').down from rfl,
        hinv b']
    refine ⟨(1, 0), hd0, ?_, fun h => h1 (Or.inr (Or.inl h)),
      fun h => h2 (Or.inr (Or.inl h)), fun hmem =>
      h2 (hgate b' hb'S _ hmem (gateBox_side_down b' hd0))⟩
    by_contra h0
    exact h2 (Or.inl (by simp only [Pos.down_y, Pos.side_y] at h0 ⊢; omega))
  obtain ⟨c, hc, hq⟩ := hseed
  rcases hc with hcb | ⟨d, hd, rfl⟩
  · -- own column
    rw [hcb] at hq
    rcases hq with rfl | rfl
    · exact ⟨b₀, hb₀, .direct,
        ⟨trivial, hs, by intro c hc; simp [Shape.cells] at hc, trivial⟩, rfl⟩
    · have hns : ¬ σ.solid b₀.down := hshield _ (gateBox_down b₀.down)
      have hnm : b₀.down ∉ schematic := fun hmem => hns (hgate b₀ hb₀ _ hmem (gateBox_down b₀))
      refine ⟨b₀, hb₀, .gap, ⟨trivial, hs, ?_, hbr b₀ hb₀ rfl⟩, rfl⟩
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
          ⟨trivial, hs, by intro c hc; simp [Shape.cells] at hc, trivial⟩, rfl⟩
      · refine ⟨b₀, hb₀, .diag1 d, ⟨hd, hs, ?_, trivial⟩, rfl⟩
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
        refine ⟨b₀.side d, hcS, .gap, ⟨trivial, hs, ?_, hbr _ hcS rfl⟩, rfl⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hns1, hnm1⟩
      · refine ⟨b₀, hb₀, .diag2 d, ⟨hd, hs, ?_, trivial⟩, rfl⟩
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

/-- **Reachability is monotone across placements.** Between scheduler states the
scaffold set is unchanged and the built set grows only by blocks standing strictly below
the bound: a shape's free cells are non-schematic and stay free, so every shape keeps
fitting verbatim — except the sneak direction of a gap, whose side cell a fresh
slice-mate can fill, and that mate is itself a lateral contact at the height the new
block supplies. Whoever raises your entry is standing at the raised entry. -/
theorem Reach.mono {schematic : Finset Pos} {σ σ' : State} {T : Finset Pos} {h : ℤ}
    (hbuilt : σ.built ⊆ σ'.built) (hscaf : σ'.scaf = σ.scaf)
    (hbs : σ'.built ⊆ schematic)
    (hnewbuilt : ∀ p ∈ σ'.built, p ∉ σ.built → p.y < h)
    (hd : Reach schematic σ T h) : Reach schematic σ' T h := by
  obtain ⟨b, hb, sh, hfit, hclean, hy⟩ := hd
  have hscafsub : σ.scaf ⊆ σ'.scaf := by rw [hscaf]
  have hstable : ∀ c, freeCell schematic σ c → ¬ σ'.solid c := by
    intro c hfree
    rintro (h0 | h0 | h0)
    · exact hfree.1 (Or.inl h0)
    · exact hfree.2 (hbs h0)
    · rw [hscaf] at h0
      exact hfree.1 (Or.inr (Or.inr h0))
  cases sh with
  | direct =>
    exact ⟨b, hb, .direct, ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp,
      by intro c hc; simp [Shape.cells] at hc, trivial⟩,
      by intro c hc; simp [Shape.cells] at hc, hy⟩
  | lateral d =>
    exact ⟨b, hb, .lateral d, ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp,
      by intro c hc; simp [Shape.cells] at hc, trivial⟩,
      by intro c hc; simp [Shape.cells] at hc, hy⟩
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨d₀, hd₀, hb0, hb1, hb2, hb3⟩ := hfit.hbreak
    by_cases hside : b.side d₀ ∈ σ'.built
    · -- the sneak side filled: a fresh slice-mate, standing below `h` — lateral contact
      have hylat := hnewbuilt _ hside hb1
      refine ⟨b, hb, .lateral d₀, ⟨hd₀, Or.inr (Or.inl hside),
        by intro c hc; simp [Shape.cells] at hc, trivial⟩,
        by intro c hc; simp [Shape.cells] at hc, ?_⟩
      change (b.side d₀).y < h
      omega
    · refine ⟨b, hb, .gap, ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_,
        ⟨d₀, hd₀, hb0, hside, fun h0 => hb3 (hbs h0), hb3⟩⟩, ?_, hy⟩
      · intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hstable _ hcell, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    refine ⟨b, hb, .diag1 d, ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_,
      trivial⟩, ?_, hy⟩
    · intro c hc
      simp [Shape.cells] at hc
      subst hc
      exact ⟨hstable _ hcell, hcell.2⟩
    · intro c hc q hq hgq
      exact hbuilt (hclean c hc q hq hgq)
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    refine ⟨b, hb, .diag2 d, ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_,
      trivial⟩, ?_, hy⟩
    · intro c hc
      simp [Shape.cells] at hc
      rcases hc with rfl | rfl
      · exact ⟨hstable _ hcell1, hcell1.2⟩
      · exact ⟨hstable _ hcell2, hcell2.2⟩
    · intro c hc q hq hgq
      exact hbuilt (hclean c hc q hq hgq)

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

/-- The built-set twin of `not_solid_insert`, for the block a burst has just served. -/
theorem not_solid_insert_built {built scaf : Finset Pos} {b p : Pos} (hne : p ≠ b)
    (h0 : ¬ (p.y < 0 ∨ p ∈ built ∨ p ∈ scaf)) :
    ¬ (p.y < 0 ∨ p ∈ insert b built ∨ p ∈ scaf) := by
  rintro (h | h | h)
  · exact h0 (Or.inl h)
  · rcases Finset.mem_insert.mp h with rfl | h
    · exact absurd rfl hne
    · exact h0 (Or.inr (Or.inl h))
  · exact h0 (Or.inr (Or.inr h))

theorem solid_insert_self (built scaf : Finset Pos) (c : Pos) :
    c.y < 0 ∨ c ∈ built ∨ c ∈ insert c scaf :=
  Or.inr (Or.inr (Finset.mem_insert_self c scaf))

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

/-! ## Completion: the level-monotone witness -/

/-! ## The wait order is well-founded: no dependency cycles

The four kinds of wait edges and their level behaviour — the argument that kills cycles:
a block waits on the schematic in its gate box (strictly below); a block waits on the
pillar cells of its shapes (at or below its own level — the one edge that can stay level,
and it crosses from block to scaffold only); a scaffold waits on the schematic in its own
gate box (strictly below — the `cellGateBoxClear` gate); an upper pillar cell waits on the one
beneath it (strictly below). Ranking a cell at twice its height plus one when it is a
block makes every edge strictly decreasing, so no chain of waits returns to its origin.
This is the termination measure for discharging progress with *waiting* pillars — the
model-side `SliceManager.pillarCommitted`. -/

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

/-- A flood-reached column is never band-blocked: an interior column carries its own
step's freedom, and an exterior column holds no schematic at all. -/
theorem FloodReach.not_blocked {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    {E : Set Pos} {c : ℤ × ℤ}
    (hext : ∀ c', Ext c' → ∀ yy : ℤ, colPos c' yy ∉ schematic)
    (h : FloodReach Ext schematic y E c) : ¬ bandBlocked schematic y E c := by
  cases h with
  | ext hc => rintro (⟨h1, -⟩ | ⟨h1, -⟩) <;> exact hext _ hc _ h1
  | step _ _ hfree => exact hfree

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

/-! ## The return maneuver exists -/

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

/-- Removing built cells cannot close a flat escape corridor.  Feet and scaffolds are
irrelevant to `openCol`; this is the backwards transport used to read a post-placement
leave band in the burst's pre-placement world. -/
theorem Escape.antitone_built {Ext : ℤ × ℤ → Prop} {σ σ' : State}
    {y : ℤ} {c : ℤ × ℤ} (hbuilt : σ.built ⊆ σ'.built)
    (h : Escape Ext σ' y c) : Escape Ext σ y c := by
  have hopen : ∀ c', Builder.openCol σ' y c' → Builder.openCol σ y c' := by
    intro c' ⟨h0, h1, h2⟩
    exact ⟨h0, fun hb => h1 (hbuilt hb), fun hb => h2 (hbuilt hb)⟩
  induction h with
  | ext hc ho => exact .ext hc (hopen _ ho)
  | step _ hadj ho ih => exact .step ih hadj (hopen _ ho)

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

theorem WalkRun.append {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ σ' σ'' : State} {l₁ l₂ : List Event} (h₁ : WalkRun Ext schematic I σ l₁ σ') :
    WalkRun Ext schematic I σ' l₂ σ'' → WalkRun Ext schematic I σ (l₁ ++ l₂) σ'' := by
  induction h₁ with
  | nil _ => exact fun h₂ => h₂
  | cons h hs hj _ ih => exact fun h₂ => .cons h hs hj (ih h₂)

theorem AmbientRun.append {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ σ' σ'' : State} {l₁ l₂ : List Event} (h₁ : AmbientRun Ext schematic σ l₁ σ') :
    AmbientRun Ext schematic σ' l₂ σ'' →
      AmbientRun Ext schematic σ (l₁ ++ l₂) σ'' := by
  induction h₁ with
  | nil => exact fun h₂ => h₂
  | cons hs ha _ ih => exact fun h₂ => .cons hs ha (ih h₂)

theorem ValidatorRun.append {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {I : State → Prop} {σ σ' σ'' : State} {l₁ l₂ : List Event}
    (h₁ : ValidatorRun Ext schematic I σ l₁ σ')
    (h₂ : ValidatorRun Ext schematic I σ' l₂ σ'') :
    ValidatorRun Ext schematic I σ (l₁ ++ l₂) σ'' :=
  ⟨h₁.walk.append h₂.walk, h₁.ambient.append h₂.ambient⟩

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
    | move t => trivial
    | scaffold => trivial
    | unscaffold c => trivial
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

/-! ## Placing a slice, cell by cell

The tower schedules whole slices; the execution places one block at a time. A served
slice fills from its entry block outward: each further cell is placed from a perch atop
an already-placed neighbour, the perch's headroom supplied by the *still unbuilt*
target's own sky box, and the player repositions atop the (fiat-floored) slice top. -/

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

/-- The pre-placement corridor rows actually consumed by one entry shape.  This is
shape-sensitive so the abstract proof does not demand irrelevant side columns merely
to establish the validator's ambient checks. -/
def EntryAmbientBands (Ext : ℤ × ℤ → Prop) (σ : State) (b : Pos) : Shape → Prop
  | .direct => Escape Ext σ b.y b.col
  | .lateral d => Escape Ext σ (b.y + 1) (b.side d).col
  | .gap => Escape Ext σ b.y b.col
  | .diag1 d =>
      Escape Ext σ b.y (b.side d).col ∧
        Escape Ext σ (b.y + 1) (b.side d).col
  | .diag2 d =>
      Escape Ext σ b.y (b.side d).col ∧
        Escape Ext σ (b.y + 1) (b.side d).col

/-- **Placing a slice's entry block.** The per-shape entry
(returnManeuver onto the support, jump-place
the pillar, break it behind), the block landing via `Step.placeBlock`. Every break has
its stance's real sight: the diagonal pillars vanish from atop the fresh block through
its own sky box, top cell first, and the gap cell by the sneak the fit's
`gapEverBreakable` direction holds open — the window is scaffold-blind, so the burst
re-checks its scaffold part here, against its own state (`hsneakscaf`: the fit's window
directions carry no standing scaffold; every caller reads it off its own suspension
exclusions, or off scaffold-freeness outright — with `hscaf` in hand it is vacuous,
kept as the burst's own named re-check). The run's head is
the entry returnManeuver — launched scaffold-free (`hscaf`), which is also why the run's
event list is one whole burst atom of the burst grammar (`BurstShape`). -/
theorem ShapeFits.placeEntryBlock {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ : State} {b : Pos}
    {sh : Shape} (hfit : ShapeFits schematic σ b sh)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbschem : b ∈ schematic) (hairb : ¬ σ.solid b)
    (hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hsneakscaf : ∀ d ∈ dirs, b.side d ∉ σ.built → (b.side d).down ∉ schematic →
      b.side d ∉ σ.scaf ∧ (b.side d).down ∉ σ.scaf)
    (hfresh : sh.cells b ≠ [] → SliceFresh schematic σ b)
    (hI : Inv schematic σ) (hscaf : σ.scaf = ∅)
    (hdesc : (sh.support b).y < σ.feet.y) :
    ∃ (es : List Event) (σ' : State),
      Run schematic (Inv schematic) σ es σ' ∧
      (((sh.support b).up = σ.feet ∨ Escape Ext σ σ.feet.y σ.feet.col) →
        EntryAmbientBands Ext σ b sh →
        Escape Ext σ (b.y + 1) b.col →
        AmbientRun Ext schematic σ es σ') ∧
      σ'.built = insert b σ.built ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧
      BurstShape es ∧
      ∃ es₀, es = .returnManeuver ((sh.support b).up) :: es₀ ∧
        ∀ t, Event.returnManeuver t ∉ es₀ := by
  have hsky : ∀ p, skyBox b p → ¬ σ.solid p :=
    hI.openSky habove b hbschem (fun h => hairb (Or.inr (Or.inl h)))
  have hleavePost : Escape Ext σ (b.y + 1) b.col → ∀ (S : Finset Pos) (f : Pos),
      Escape Ext (⟨insert b σ.built, S, f⟩ : State) (b.y + 1) b.col := by
    intro hleave S f
    exact escape_insert_offplane hleave (by omega) (by omega)
  cases sh with
  | direct =>
    have hsupp : σ.solid b.down := hfit.hsupp
    have hdesc' : b.y ≤ σ.feet.y := by simp only [Shape.support, Pos.down_y] at hdesc; omega
    have s₁ : Step schematic σ (.returnManeuver b) ⟨σ.built, σ.scaf, b⟩ :=
      .returnManeuver hdesc' hairb (hsky _ (skyBox_up b)) hsupp hscaf
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b⟩ (.placeBlock b)
        ⟨insert b σ.built, σ.scaf, b.up⟩ :=
      .placeBlock hbschem hairb (Or.inl rfl) hsupp (hsky _ (skyBox_up b)) hgateb
        (fun hne => absurd hscaf hne)
    have hamb : (b = σ.feet ∨ Escape Ext σ σ.feet.y σ.feet.col) →
        EntryAmbientBands Ext σ b .direct → Escape Ext σ (b.y + 1) b.col →
        AmbientRun Ext schematic σ [.returnManeuver b, .placeBlock b]
          ⟨insert b σ.built, σ.scaf, b.up⟩ := by
      intro hsource hpeel hleave
      have ha₁ : AmbientAfter Ext σ (.returnManeuver b) ⟨σ.built, σ.scaf, b⟩ :=
        hsource.elim Or.inl (fun h => Or.inr ⟨h, Or.inl hpeel⟩)
      have ha₂ : AmbientAfter Ext ⟨σ.built, σ.scaf, b⟩ (.placeBlock b)
          ⟨insert b σ.built, σ.scaf, b.up⟩ := by
        change Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1) b.col
        exact hleavePost hleave σ.scaf b.up
      exact .cons s₁ ha₁ (.cons s₂ ha₂ .nil)
    exact ⟨[.returnManeuver b, .placeBlock b], ⟨insert b σ.built, σ.scaf, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.nil ((hI.step s₁).step s₂))),
      (fun hsrc => hamb (hsrc.imp (by simpa [Shape.support]) id)),
      rfl, rfl, rfl, .skip nofun (.skip nofun .nil),
      [.placeBlock b], by simp [Shape.support], by simp⟩
  | lateral d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid (b.side d) := hfit.hsupp
    have hdesc' : (b.side d).up.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.side_y] at hdesc
      simp only [Pos.up_y, Pos.side_y]; omega
    have hstand : σ.solid ((b.side d).up.down) := by rw [Pos.up_down]; exact hsupp
    have s₁ : Step schematic σ (.returnManeuver (b.side d).up) ⟨σ.built, σ.scaf, (b.side d).up⟩ :=
      .returnManeuver hdesc' (hsky _ (skyBox_side_up b hd)) (hsky _ (skyBox_side_upUp b hd))
        hstand hscaf
    have s₂ : Step schematic ⟨σ.built, σ.scaf, (b.side d).up⟩ (.placeBlock b)
        ⟨insert b σ.built, σ.scaf, b.up⟩ :=
      .placeBlock hbschem hairb (Or.inr ⟨d, hd, rfl⟩) hstand
        (hsky _ (skyBox_side_upUp b hd)) hgateb (fun hne => absurd hscaf hne)
    have hamb : ((b.side d).up = σ.feet ∨ Escape Ext σ σ.feet.y σ.feet.col) →
        EntryAmbientBands Ext σ b (.lateral d) → Escape Ext σ (b.y + 1) b.col →
        AmbientRun Ext schematic σ [.returnManeuver (b.side d).up, .placeBlock b]
          ⟨insert b σ.built, σ.scaf, b.up⟩ := by
      intro hsource hleaveSide hleave
      change Escape Ext σ (b.y + 1) (b.side d).col at hleaveSide
      have ha₁ : AmbientAfter Ext σ (.returnManeuver (b.side d).up)
          ⟨σ.built, σ.scaf, (b.side d).up⟩ := by
        rcases hsource with hnoop | hsource
        · exact Or.inl hnoop
        · refine Or.inr ⟨hsource, Or.inl ?_⟩
          simpa only [Pos.up_y, Pos.side_y, Pos.up_col] using hleaveSide
      have ha₂ : AmbientAfter Ext ⟨σ.built, σ.scaf, (b.side d).up⟩ (.placeBlock b)
          ⟨insert b σ.built, σ.scaf, b.up⟩ := by
        change Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1) b.col
        exact hleavePost hleave σ.scaf b.up
      exact .cons s₁ ha₁ (.cons s₂ ha₂ .nil)
    exact ⟨[.returnManeuver (b.side d).up, .placeBlock b], ⟨insert b σ.built, σ.scaf, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.nil ((hI.step s₁).step s₂))),
      (fun hsrc => hamb (hsrc.imp (by simpa [Shape.support]) id)),
      rfl, rfl, rfl, .skip nofun (.skip nofun .nil),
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
      .returnManeuver hdesc' hcair hbair hsupp hscaf
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b.down⟩ .scaffold
        ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ :=
      .scaffold hcair hcsch hsupp hbair hbup (hcgate b.down (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ (.placeBlock b)
        ⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ :=
      .placeBlock hbschem hairb2 (Or.inl (by simp)) hstand2 hhead2 hgateb
        (fun _ => hfresh (by simp [Shape.cells]))
    have hnotin : b.down ∉ σ.scaf := fun h => hcair (Or.inr (Or.inr h))
    -- the sneak sight: atop the fresh block, the fit's `gapEverBreakable` direction is
    -- open at the two lower cells — the burst's own scaffold re-check closing the
    -- window's scaffold-blind half — and the two upper ones are the block's own sky box
    obtain ⟨d₀, hd₀, hbs0, hbs1', hbs2', hbs3⟩ := hfit.hbreak
    obtain ⟨hns1, hns2⟩ := hsneakscaf d₀ hd₀ hbs1' hbs3
    have hbs1 : ¬ σ.solid (b.side d₀) := by
      rintro (h | h | h)
      · simp only [Pos.down_y, Pos.side_y] at hbs0
        simp only [Pos.side_y] at h
        omega
      · exact hbs1' h
      · exact hns1 h
    have hbs2 : ¬ σ.solid (b.side d₀).down := by
      rintro (h | h | h)
      · simp only [Pos.down_y, Pos.side_y] at hbs0 h
        omega
      · exact hbs2' h
      · exact hns2 h
    have hsight₄ : BreakSight (⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ : State)
        b.down := by
      refine Or.inr (Or.inr ⟨?_, d₀, hd₀, ?_, ?_, ?_, ?_⟩)
      · change b.down = b.up.down.down
        rw [Pos.up_down]
      · change ¬ (⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ : State).solid
          ((b.side d₀).up)
        exact not_solid_insert
          (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y, Pos.down_y]; omega))
          (not_solid_insert_built
            (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega))
            (hsky _ (skyBox_side_up b hd₀)))
      · change ¬ (⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ : State).solid
          ((b.side d₀).up.up)
        exact not_solid_insert
          (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y, Pos.down_y]; omega))
          (not_solid_insert_built
            (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega))
            (hsky _ (skyBox_side_upUp b hd₀)))
      · change ¬ (⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ : State).solid
          ((b.side d₀).up.down)
        rw [Pos.up_down]
        exact not_solid_insert
          (Pos.ne_of_y (by simp only [Pos.side_y, Pos.down_y]; omega))
          (not_solid_insert_built (side_ne_self hd₀) hbs1)
      · change ¬ (⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ : State).solid
          ((b.side d₀).up.down.down)
        rw [Pos.up_down]
        refine not_solid_insert ?_ (not_solid_insert_built
          (Pos.ne_of_y (by simp only [Pos.side_y, Pos.down_y]; omega)) hbs2)
        intro he
        have h2 := congrArg Pos.up he
        rw [Pos.down_up, Pos.down_up] at h2
        exact side_ne_self hd₀ h2
    have s₄ : Step schematic ⟨insert b σ.built, insert b.down σ.scaf, b.up⟩
        (.unscaffold b.down)
        ⟨insert b σ.built, (insert b.down σ.scaf).erase b.down, b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _) hsight₄
    have hamb : (b.down = σ.feet ∨ Escape Ext σ σ.feet.y σ.feet.col) →
        EntryAmbientBands Ext σ b .gap → Escape Ext σ (b.y + 1) b.col →
        AmbientRun Ext schematic σ
          [.returnManeuver b.down, .scaffold, .placeBlock b, .unscaffold b.down]
          ⟨insert b σ.built, (insert b.down σ.scaf).erase b.down, b.up⟩ := by
      intro hsource hpeel hleave
      change Escape Ext σ b.y b.col at hpeel
      have ha₁ : AmbientAfter Ext σ (.returnManeuver b.down)
          ⟨σ.built, σ.scaf, b.down⟩ := by
        rcases hsource with hnoop | hsource
        · exact Or.inl hnoop
        · refine Or.inr ⟨hsource, Or.inr ?_⟩
          simpa [Pos.down, Pos.col] using hpeel
      have ha₂ : AmbientAfter Ext ⟨σ.built, σ.scaf, b.down⟩ .scaffold
          ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ := by
        simp only [AmbientAfter]
        simpa [Pos.down, Pos.up, Pos.col] using
          (Escape.scaf_indifferent (σ := σ)
            (σ' := (⟨σ.built, insert b.down σ.scaf, b.down.up⟩ : State)) rfl hpeel)
      have ha₃ : AmbientAfter Ext
          ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ (.placeBlock b)
          ⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ := by
        change Escape Ext (⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ : State)
          (b.y + 1) b.col
        exact hleavePost hleave (insert b.down σ.scaf) b.up
      exact .cons s₁ ha₁ (.cons s₂ ha₂ (.cons s₃ ha₃ (.cons s₄ trivial .nil)))
    exact ⟨[.returnManeuver b.down, .scaffold, .placeBlock b, .unscaffold b.down],
      ⟨insert b σ.built, (insert b.down σ.scaf).erase b.down, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.nil ((((hI.step s₁).step s₂).step s₃).step s₄))))),
      (fun hsrc => hamb (hsrc.imp (by simpa [Shape.support]) id)),
      rfl, rfl, Finset.erase_insert hnotin, .skip nofun (.burst1 .nil),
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
      .returnManeuver hdesc' hcair hup hsupp hscaf
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b.side d⟩ .scaffold
        ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ :=
      .scaffold hcair hcsch hsupp hup hupup (hcgate (b.side d) (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩
        (.placeBlock b) ⟨insert b σ.built, insert (b.side d) σ.scaf, b.up⟩ :=
      .placeBlock hbschem hairb2 (Or.inr ⟨d, hd, rfl⟩) hstand2 hhead2 hgateb
        (fun _ => hfresh (by simp [Shape.cells]))
    have hnotin : b.side d ∉ σ.scaf := fun h => hcair (Or.inr (Or.inr h))
    -- the edge sight: the pillar stands beside the fresh block, one below the feet, and
    -- both sight cells over it are the block's own sky box
    have hsight₄ : BreakSight (⟨insert b σ.built, insert (b.side d) σ.scaf, b.up⟩ : State)
        (b.side d) := by
      refine Or.inl ⟨d, hd, ?_, ?_, ?_⟩
      · change b.side d = (b.up.side d).down
        ext <;> simp [Pos.side, Pos.up, Pos.down]
      · change ¬ (⟨insert b σ.built, insert (b.side d) σ.scaf, b.up⟩ : State).solid
          ((b.side d).up)
        exact not_solid_insert (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega))
          (not_solid_insert_built
            (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega)) hup)
      · change ¬ (⟨insert b σ.built, insert (b.side d) σ.scaf, b.up⟩ : State).solid
          ((b.side d).up.up)
        exact not_solid_insert (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega))
          (not_solid_insert_built
            (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega)) hupup)
    have s₄ : Step schematic ⟨insert b σ.built, insert (b.side d) σ.scaf, b.up⟩
        (.unscaffold (b.side d))
        ⟨insert b σ.built, (insert (b.side d) σ.scaf).erase (b.side d), b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _) hsight₄
    have hamb : (b.side d = σ.feet ∨ Escape Ext σ σ.feet.y σ.feet.col) →
        EntryAmbientBands Ext σ b (.diag1 d) → Escape Ext σ (b.y + 1) b.col →
        AmbientRun Ext schematic σ
          [.returnManeuver (b.side d), .scaffold, .placeBlock b,
            .unscaffold (b.side d)]
          ⟨insert b σ.built, (insert (b.side d) σ.scaf).erase (b.side d), b.up⟩ := by
      intro hsource hbands hleave
      have ha₁ : AmbientAfter Ext σ (.returnManeuver (b.side d))
          ⟨σ.built, σ.scaf, b.side d⟩ := by
        rcases hsource with hnoop | hsource
        · exact Or.inl hnoop
        · refine Or.inr ⟨hsource, Or.inl ?_⟩
          simpa only [Pos.side_y] using hbands.1
      have ha₂ : AmbientAfter Ext ⟨σ.built, σ.scaf, b.side d⟩ .scaffold
          ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ := by
        change Escape Ext (⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ : State)
          (b.y + 1) (b.side d).col
        exact Escape.scaf_indifferent (σ := σ) rfl hbands.2
      have ha₃ : AmbientAfter Ext
          ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ (.placeBlock b)
          ⟨insert b σ.built, insert (b.side d) σ.scaf, b.up⟩ := by
        change Escape Ext (⟨insert b σ.built, insert (b.side d) σ.scaf, b.up⟩ : State)
          (b.y + 1) b.col
        exact hleavePost hleave (insert (b.side d) σ.scaf) b.up
      exact .cons s₁ ha₁ (.cons s₂ ha₂ (.cons s₃ ha₃ (.cons s₄ trivial .nil)))
    exact ⟨[.returnManeuver (b.side d), .scaffold, .placeBlock b, .unscaffold (b.side d)],
      ⟨insert b σ.built, (insert (b.side d) σ.scaf).erase (b.side d), b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.nil ((((hI.step s₁).step s₂).step s₃).step s₄))))),
      (fun hsrc => hamb (hsrc.imp (by simpa [Shape.support]) id)),
      rfl, rfl, Finset.erase_insert hnotin, .skip nofun (.burst1 .nil),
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
      .returnManeuver hdesc' h1air h2air' hsupp hscaf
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
        (fun _ => hfresh (by simp [Shape.cells]))
    have hnotin1 : (b.side d).down ∉ σ.scaf := fun h => h1air (Or.inr (Or.inr h))
    have hnotinA : (b.side d).down.up ∉ insert (b.side d).down σ.scaf := by
      intro h
      rcases Finset.mem_insert.mp h with h | h
      · exact absurd h (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y]; omega))
      · exact h2air' (Or.inr (Or.inr h))
    have hscafA : (insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up
        = insert (b.side d).down σ.scaf := Finset.erase_insert hnotinA
    -- the two-tall column vanishes top cell first, each break with the edge sight the
    -- fresh block's sky box holds open — the lower break's extra cell is the upper
    -- cell's own spot, just erased
    have hsight₅ : BreakSight (⟨insert b σ.built,
        insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩ : State)
        ((b.side d).down.up) := by
      refine Or.inl ⟨d, hd, ?_, ?_, ?_⟩
      · change (b.side d).down.up = (b.up.side d).down
        ext <;> simp [Pos.side, Pos.up, Pos.down]
      · change ¬ (⟨insert b σ.built,
            insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩ : State).solid
          ((b.side d).up)
        exact not_solid_insert
          (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega))
          (not_solid_insert
            (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega))
            (not_solid_insert_built
              (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega)) hup))
      · change ¬ (⟨insert b σ.built,
            insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩ : State).solid
          ((b.side d).up.up)
        exact not_solid_insert
          (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega))
          (not_solid_insert
            (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega))
            (not_solid_insert_built
              (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega)) hupup))
    have s₅ : Step schematic
        ⟨insert b σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩
        (.unscaffold (b.side d).down.up)
        ⟨insert b σ.built, (insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up, b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _) hsight₅
    have s₆ : Step schematic
        ⟨insert b σ.built, (insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up, b.up⟩
        (.unscaffold ((b.side d).down))
        ⟨insert b σ.built, ((insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
            ((b.side d).down), b.up⟩ := by
      refine .unscaffold ?_ ?_
      · rw [hscafA]
        exact Finset.mem_insert_self _ _
      · rw [hscafA]
        refine Or.inr (Or.inl ⟨d, hd, ?_, ?_, ?_, ?_⟩)
        · change (b.side d).down = (b.up.side d).down.down
          ext <;> simp [Pos.side, Pos.up, Pos.down]
        · change ¬ (⟨insert b σ.built, insert (b.side d).down σ.scaf, b.up⟩ : State).solid
            ((b.side d).up)
          exact not_solid_insert
            (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega))
            (not_solid_insert_built
              (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega)) hup)
        · change ¬ (⟨insert b σ.built, insert (b.side d).down σ.scaf, b.up⟩ : State).solid
            ((b.side d).up.up)
          exact not_solid_insert
            (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega))
            (not_solid_insert_built
              (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega)) hupup)
        · change ¬ (⟨insert b σ.built, insert (b.side d).down σ.scaf, b.up⟩ : State).solid
            ((b.side d).up.down)
          rw [Pos.up_down]
          exact not_solid_insert
            (Pos.ne_of_y (by simp only [Pos.down_y, Pos.side_y]; omega))
            (not_solid_insert_built (side_ne_self hd) h2air)
    have hfinal : ((insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
          ((b.side d).down) = σ.scaf := by
      rw [hscafA]
      exact Finset.erase_insert hnotin1
    have hamb : ((b.side d).down = σ.feet ∨ Escape Ext σ σ.feet.y σ.feet.col) →
        EntryAmbientBands Ext σ b (.diag2 d) → Escape Ext σ (b.y + 1) b.col →
        AmbientRun Ext schematic σ
          [.returnManeuver (b.side d).down, .scaffold, .scaffold, .placeBlock b,
            .unscaffold (b.side d).down.up, .unscaffold (b.side d).down]
          ⟨insert b σ.built, ((insert (b.side d).down.up
            (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
              (b.side d).down, b.up⟩ := by
      intro hsource hbands hleave
      have ha₁ : AmbientAfter Ext σ (.returnManeuver (b.side d).down)
          ⟨σ.built, σ.scaf, (b.side d).down⟩ := by
        rcases hsource with hnoop | hsource
        · exact Or.inl hnoop
        · refine Or.inr ⟨hsource, Or.inr ?_⟩
          simpa [Pos.down, Pos.col] using hbands.1
      have ha₂ : AmbientAfter Ext ⟨σ.built, σ.scaf, (b.side d).down⟩ .scaffold
          ⟨σ.built, insert (b.side d).down σ.scaf, (b.side d).down.up⟩ := by
        simp only [AmbientAfter]
        simpa [Pos.down, Pos.up, Pos.side, Pos.col] using
          (Escape.scaf_indifferent (σ := σ)
            (σ' := (⟨σ.built, insert (b.side d).down σ.scaf,
              (b.side d).down.up⟩ : State)) rfl hbands.1)
      have ha₃ : AmbientAfter Ext
          ⟨σ.built, insert (b.side d).down σ.scaf, (b.side d).down.up⟩ .scaffold
          ⟨σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
            (b.side d).down.up.up⟩ := by
        simp only [AmbientAfter]
        simpa [Pos.down, Pos.up, Pos.side, Pos.col] using
          (Escape.scaf_indifferent (σ := σ)
            (σ' := (⟨σ.built,
              insert (b.side d).down.up (insert (b.side d).down σ.scaf),
              (b.side d).down.up.up⟩ : State)) rfl hbands.2)
      have ha₄ : AmbientAfter Ext
          ⟨σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
            (b.side d).down.up.up⟩ (.placeBlock b)
          ⟨insert b σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
            b.up⟩ := by
        change Escape Ext
          (⟨insert b σ.built,
            insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩ : State)
          (b.y + 1) b.col
        exact hleavePost hleave
          (insert (b.side d).down.up (insert (b.side d).down σ.scaf)) b.up
      exact .cons s₁ ha₁ (.cons s₂ ha₂ (.cons s₃ ha₃ (.cons s₄ ha₄
        (.cons s₅ trivial (.cons s₆ trivial .nil)))))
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
      (fun hsrc => hamb (hsrc.imp (by simpa [Shape.support]) id)),
      rfl, rfl, hfinal, .skip nofun (.burst2 .nil),
      [.scaffold, .scaffold, .placeBlock b, .unscaffold (b.side d).down.up,
        .unscaffold ((b.side d).down)], by simp [Shape.support], by simp⟩

/-! ## The burst grammar, satisfied

`BurstShape` (`Rules.lean`) is the validator's burst-discipline state machine as a list
predicate. `ShapeFits.placeEntryBlock`'s own conclusion carries it burst by burst — each
emitted list is one burst atom under skips — a scaffold-free event list satisfies it
vacuously, and the shape composes under concatenation: the burst atoms are explicit
constructors, so segments never straddle a seam. -/

theorem BurstShape.append {l₁ l₂ : List Event} (h₁ : BurstShape l₁) (h₂ : BurstShape l₂) :
    BurstShape (l₁ ++ l₂) := by
  induction h₁ with
  | nil => exact h₂
  | skip he _ ih => exact .skip he ih
  | burst1 _ ih => exact .burst1 ih
  | burst2 _ ih => exact .burst2 ih

theorem BurstShape.of_no_scaffold {l : List Event} (h : Event.scaffold ∉ l) :
    BurstShape l := by
  induction l with
  | nil => exact .nil
  | cons e es ih =>
    refine .skip (fun he => h ?_) (ih fun hm => h (List.mem_cons_of_mem _ hm))
    rw [he]
    exact List.mem_cons_self

/-! ## The access route, executed

`AccessibleFrom` (Rules.lean) is the anchored no-strand guard's reachability condition:
a move to a stance of the owed block, or the full return maneuver — exit, escape,
descend outside, land at an owed block (its approach corridor, or its own jump stance
through the flat leap), move. The theorems here realize
every arm of that predicate as an actual `WalkRun`: moves become `Step.move` events,
the maneuver becomes one walk-justified returnManeuver, and the final stance places the
block. This is what
lets the widened menu — reunion-served slices whose approach sits *above* the landing
band — keep the tower's conclusions honest: accessible means placeable. -/

/-- Each step of a `Move` between explicit feet is one `Step.move`. -/
theorem move_run_aux {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {p t : Pos} (hI : Inv schematic σ) (h : Move σ p t) :
    ∃ es, WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, p⟩ es
      ⟨σ.built, σ.scaf, t⟩ ∧
      AmbientRun Ext schematic ⟨σ.built, σ.scaf, p⟩ es
        ⟨σ.built, σ.scaf, t⟩ ∧
      Event.scaffold ∉ es := by
  induction h with
  | refl => exact ⟨[], .nil ⟨hI.gateSound, hI.scafFree⟩, .nil, by simp⟩
  | @step q r _ hadj hy hstand hcell hhead hdesc hasc ih =>
    obtain ⟨es, hrun, hamb, hnone⟩ := ih
    have hIq : Inv schematic (⟨σ.built, σ.scaf, q⟩ : State) :=
      ⟨hI.gateSound, hI.scafFree⟩
    have hstep : Step schematic ⟨σ.built, σ.scaf, q⟩ (.move r)
        ⟨σ.built, σ.scaf, r⟩ :=
      .move hadj hy hstand hcell hhead hdesc hasc
    have hone : WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, q⟩ [.move r]
        ⟨σ.built, σ.scaf, r⟩ :=
      .cons hIq hstep trivial (.nil ⟨hI.gateSound, hI.scafFree⟩)
    have hambOne : AmbientRun Ext schematic ⟨σ.built, σ.scaf, q⟩ [.move r]
        ⟨σ.built, σ.scaf, r⟩ := .cons hstep trivial .nil
    exact ⟨es ++ [.move r], hrun.append hone, hamb.append hambOne, by simpa using hnone⟩

/-- **A move executes.** A `Move` from the current feet is a walk run of move
events: the built set and the scaffolds never change, and the feet end at the target. -/
theorem move_run {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State} {t : Pos}
    (hI : Inv schematic σ) (h : Move σ σ.feet t) :
    ∃ es, WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, t⟩ := by
  obtain ⟨es, hrun, -, -⟩ := move_run_aux hI h
  exact ⟨es, hrun⟩

/-- `move_run` with the syntactic fact used by strategy-act composition: navmesh moves
emit only `.move` events, never a scaffold event. -/
theorem move_run_clean {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State} {t : Pos}
    (hI : Inv schematic σ) (h : Move σ σ.feet t) :
    ∃ es, WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, t⟩ ∧
      Event.scaffold ∉ es := by
  obtain ⟨es, hrun, -, hclean⟩ := move_run_aux hI h
  exact ⟨es, hrun, hclean⟩

/-- `move_run_clean` together with the validator row for the identical event list.
Move events carry no ambient obligation, so this is the neutral piece used when a
placement act is assembled from movement prefixes. -/
theorem move_run_clean_ambient {Ext : ℤ × ℤ → Prop}
    {schematic : Finset Pos} {σ : State} {t : Pos}
    (hI : Inv schematic σ) (h : Move σ σ.feet t) :
    ∃ es, WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, t⟩ ∧
      AmbientRun Ext schematic σ es ⟨σ.built, σ.scaf, t⟩ ∧
      Event.scaffold ∉ es :=
  move_run_aux hI h

/-- **The landing leg of the return.** From the exit corridor's mouth the maneuver
walks out to the exterior, descends freely, walks the owed block's approach corridor
back in, and steps into the landing stance — down into the block's own cell from the
porch one above it, or level onto the side perch. -/
theorem walk_to_landing {Ext : ℤ × ℤ → Prop} {σ : State}
    {ep : ℤ} {ec : ℤ × ℤ} {l sl : Pos}
    (hlub : l ∉ σ.built) (h0 : 0 ≤ l.y)
    (hesc : Escape Ext σ ep ec) (hl1 : l.y + 1 ≤ ep)
    (hescl : Escape Ext σ (l.y + 1) l.col)
    (hwsl : workStance l sl) (hsOK : stanceOK σ sl) :
    Maneuver Ext σ (colPos ec ep) sl := by
  obtain ⟨c₀, hc₀, hwout⟩ := hesc.walk_out
  rcases hwsl with rfl | ⟨d, hd, rfl⟩
  · -- the jump stance: drop into the block's own cell from the porch one above
    cases hescl with
    | ext hc _ =>
      exact .walk (hwout.free hc₀ hc (by simp only [colPos]; omega))
    | @step c _ hprev hadj hopen =>
      have hwin := hprev.walk_in (p := colPos c₀ ep) hc₀ hl1
      refine .drop (hwout.trans hwin) hadj (by change sl.y = sl.y + 1 - 1; omega) ?_ hopen
      exact ⟨h0, hlub, hopen.2.1⟩
  · -- the side perch: walk the corridor to the block's column, step level onto it
    have hwin := hescl.walk_in (p := colPos c₀ ep) hc₀ hl1
    refine .walk (.step (hwout.trans hwin) (colAdj_side l hd)
      (by simp only [Pos.up_y, Pos.side_y]) ?_)
    refine ⟨by simp only [Pos.up_y, Pos.side_y]; omega, ?_, ?_⟩
    · exact fun hb => hsOK.2.1 (Or.inr (Or.inl hb))
    · exact fun hb => hsOK.2.2 (Or.inr (Or.inl hb))

/-- **Accessible means placeable.** An `AccessibleFrom` route from the current feet to
an owed block `w` executes as a walk run, scaffold-neutral end to end. The move arm and
the collapsed landing place the block outright: moves are move events, the return
maneuver is one walk-justified returnManeuver — out along the exit corridor at the exit
stance's own plane, descending freely outside, in along the landing corridor, into the
landing stance — then the move to a stance of `w`, and the stance places the block, the
player ending atop it with the scaffolds unchanged. The flat-leap landing is the same
walk one band lower: in along the corridor at the owed block's own plane and column,
the returnManeuver ending in the block's own jump stance — the `+1` is consumed by the
landing's own placement, never by raised travel. -/
theorem access_place {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {owed : Set Pos} {w : Pos}
    (hI : Inv schematic σ) (hscaf : σ.scaf = ∅)
    (_habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (_hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (howed : ∀ l ∈ owed, l ∉ σ.built ∧ 0 ≤ l.y)
    (hfs : σ.solid σ.feet.down) (hfc : ¬ σ.solid σ.feet) (hfh : ¬ σ.solid σ.feet.up)
    (hw : w ∈ schematic) (hairw : ¬ σ.solid w)
    (hgatew : ∀ q ∈ schematic, gateBox w q → q ∈ σ.built)
    (hacc : AccessibleFrom Ext σ owed σ.feet w) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert w σ.built ∧ σ'.feet = w.up ∧ σ'.scaf = σ.scaf ∧
      BurstShape es ∧ Event.scaffold ∉ es ∧
      (Escape Ext σ' (w.y + 1) w.col → AmbientRun Ext schematic σ es σ') := by
  classical
  -- the closing move, shared by every arm: place `w` from a standable stance
  have hplace : ∀ s : Pos, workStance w s →
      σ.solid s.down → ¬ σ.solid s.up →
      ∃ (es : List Event) (σ' : State),
        WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, s⟩ es σ' ∧
        σ'.built = insert w σ.built ∧ σ'.feet = w.up ∧ σ'.scaf = σ.scaf ∧
        BurstShape es ∧ Event.scaffold ∉ es ∧
        (Escape Ext σ' (w.y + 1) w.col →
          AmbientRun Ext schematic ⟨σ.built, σ.scaf, s⟩ es σ') := by
    intro s hws hstand hhead
    have hIs : Inv schematic (⟨σ.built, σ.scaf, s⟩ : State) :=
      ⟨hI.gateSound, hI.scafFree⟩
    have hstep : Step schematic ⟨σ.built, σ.scaf, s⟩ (.placeBlock w)
        ⟨insert w σ.built, σ.scaf, w.up⟩ := by
      rcases hws with rfl | ⟨d, hd, hsd⟩
      · exact .placeBlock hw hairw (Or.inl rfl) hstand hhead hgatew
          (fun hne => absurd hscaf hne)
      · exact .placeBlock hw hairw (Or.inr ⟨d, hd, hsd⟩) hstand hhead hgatew
          (fun hne => absurd hscaf hne)
    have hamb : Escape Ext (⟨insert w σ.built, σ.scaf, w.up⟩ : State)
        (w.y + 1) w.col →
        AmbientRun Ext schematic ⟨σ.built, σ.scaf, s⟩ [.placeBlock w]
          ⟨insert w σ.built, σ.scaf, w.up⟩ := by
      intro hpost
      exact .cons hstep (by simpa only [AmbientAfter, Pos.up_y, Pos.up_col] using hpost) .nil
    exact ⟨[.placeBlock w], _, .cons hIs hstep trivial (.nil (hIs.step hstep)),
      rfl, rfl, rfl, .skip nofun .nil, by simp, hamb⟩
  -- an endpoint of a move from the feet is standable (the feet themselves included)
  have hend : ∀ {s : Pos}, Move σ σ.feet s →
      σ.solid s.down ∧ ¬ σ.solid s ∧ ¬ σ.solid s.up := by
    intro s hcl
    rcases hcl.endpoint with rfl | h
    · exact ⟨hfs, hfc, hfh⟩
    · exact h
  rcases hacc with ⟨s, hws, hcl⟩ | ⟨e, hce, hesc, l, hl, sl, hland, sw, hwsw, hclsw⟩
  · -- the move arm
    obtain ⟨es₁, hrun₁, hamb₁, hno₁⟩ := move_run_clean_ambient (Ext := Ext) hI hcl
    obtain ⟨hstand, -, hhead⟩ := hend hcl
    obtain ⟨es₂, σ', hrun₂, hb, hf, hs, -, hno₂, hamb₂⟩ :=
      hplace s hws hstand hhead
    have hno : Event.scaffold ∉ es₁ ++ es₂ := by simpa [hno₁, hno₂]
    exact ⟨es₁ ++ es₂, σ', hrun₁.append hrun₂, hb, hf, hs,
      BurstShape.of_no_scaffold hno, hno, fun hpost => hamb₁.append (hamb₂ hpost)⟩
  · -- the return: exit move, one maneuver returnManeuver, land, move, place
    obtain ⟨hlub, h0l⟩ := howed l hl
    obtain ⟨es₁, hrun₁, hamb₁, hno₁⟩ := move_run_clean_ambient (Ext := Ext) hI hce
    have hIσ₁ : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
      ⟨hI.gateSound, hI.scafFree⟩
    -- the landing maneuver and the stance facts, per landing form
    obtain ⟨hwalk, hsOK, hsley, hescsl⟩ :
        Maneuver Ext (⟨σ.built, σ.scaf, e⟩ : State) e sl ∧ stanceOK σ sl ∧
          sl.y ≤ e.y ∧
          (Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) sl.y sl.col ∨
            Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) (sl.y + 1) sl.col) := by
      rcases hland with ⟨hl1, hescl, hwsl, hsOK⟩ | ⟨rfl, hlle, hescl, hsOK⟩
      · -- the ordinary landing: in along the approach corridor one above the block
        have hescl_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State)
            (l.y + 1) l.col :=
          Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescl
        have hsly : sl.y ≤ l.y + 1 := by
          rcases hwsl with rfl | ⟨d, hd, rfl⟩
          · omega
          · exact le_of_eq (by simp only [Pos.up_y, Pos.side_y])
        have htarget : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) sl.y sl.col ∨
            Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) (sl.y + 1) sl.col := by
          rcases hwsl with rfl | ⟨d, hd, rfl⟩
          · exact Or.inr (by simpa only [Pos.col] using hescl_e)
          · refine Or.inl ?_
            have hopenSide : openCol (⟨σ.built, σ.scaf, e⟩ : State)
                (l.side d).up.y (l.side d).up.col := by
              refine ⟨by simp only [Pos.up_y, Pos.side_y]; omega, ?_, ?_⟩
              · exact fun hb => hsOK.2.1 (Or.inr (Or.inl hb))
              · exact fun hb => hsOK.2.2 (Or.inr (Or.inl hb))
            simpa only [Pos.up_y, Pos.side_y, Pos.up_col] using
              (Escape.step hescl_e (colAdj_side l hd) hopenSide)
        exact ⟨walk_to_landing (σ := ⟨σ.built, σ.scaf, e⟩) hlub h0l
          (Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc) hl1
          hescl_e hwsl hsOK, hsOK, by omega, htarget⟩
      · -- the flat leap: in along the corridor at the block's own plane and column,
        -- the returnManeuver landing in its jump stance — the `+1` is consumed by the
        -- landing's own placement
        obtain ⟨c₀, hc₀, hwout⟩ :=
          (Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl
            hesc).walk_out
        have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₀ e.y)
            (colPos sl.col sl.y) :=
          (Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl
            hescl).walk_in hc₀ hlle
        exact ⟨.walk (hwout.trans hwin), hsOK, hlle,
          Or.inl (Escape.scaf_indifferent (σ := σ)
            (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescl)⟩
    have hstept : Step schematic ⟨σ.built, σ.scaf, e⟩ (.returnManeuver sl)
        ⟨σ.built, σ.scaf, sl⟩ :=
      .returnManeuver (by change sl.y ≤ e.y; exact hsley) hsOK.2.1 hsOK.2.2 hsOK.1 hscaf
    have hrun₂ : WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, e⟩
        [.returnManeuver sl] (⟨σ.built, σ.scaf, sl⟩ : State) :=
      .cons hIσ₁ hstept hwalk (.nil ⟨hI.gateSound, hI.scafFree⟩)
    have hamb₂ : AmbientRun Ext schematic ⟨σ.built, σ.scaf, e⟩
        [.returnManeuver sl] (⟨σ.built, σ.scaf, sl⟩ : State) :=
      .cons hstept (Or.inr ⟨Escape.scaf_indifferent (σ := σ)
        (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc, hescsl⟩) .nil
    -- move from the landing stance to the work stance, and place
    have hclsw₃ : Move (⟨σ.built, σ.scaf, sl⟩ : State) sl sw :=
      Move.of_fields (σ := σ) (σ' := ⟨σ.built, σ.scaf, sl⟩) rfl rfl hclsw
    obtain ⟨es₃, hrun₃, hamb₃, hno₃⟩ :=
      move_run_clean_ambient (Ext := Ext) (σ := ⟨σ.built, σ.scaf, sl⟩)
        ⟨hI.gateSound, hI.scafFree⟩
        hclsw₃
    have hstw : σ.solid sw.down ∧ ¬ σ.solid sw.up := by
      rcases hclsw.endpoint with rfl | h
      · exact ⟨hsOK.1, hsOK.2.2⟩
      · exact ⟨h.1, h.2.2⟩
    obtain ⟨es₄, σ', hrun₄, hb, hf, hs, -, hno₄, hamb₄⟩ :=
      hplace sw hwsw hstw.1 hstw.2
    have hno : Event.scaffold ∉ es₁ ++ ([.returnManeuver sl] ++ (es₃ ++ es₄)) := by
      simpa [hno₁, hno₃, hno₄]
    exact ⟨es₁ ++ ([.returnManeuver sl] ++ (es₃ ++ es₄)), σ',
      hrun₁.append (hrun₂.append (hrun₃.append hrun₄)), hb, hf, hs,
      BurstShape.of_no_scaffold hno, hno,
      fun hpost => hamb₁.append (hamb₂.append (hamb₃.append (hamb₄ hpost)))⟩

/-- **Handle-accessible means burst-placeable.** A `HandleAccessibleFrom` route from the
current feet to a fitting pillar shape's base stance executes exactly as `access_place`'s
arms do — moves become move events, the return maneuver one walk-justified
returnManeuver, the reunion landing the reunion's own — and the burst itself is
`ShapeFits.placeEntryBlock` launched at the route's end: its head returnManeuver descends
onto the support (from the base's jump stance that is the one jump-place height; from a
corridor or leap exit it is the arm's own plane bound), the pillar jump-places bottom-up,
the block lands, the cells break under `BreakSight`. The handle's two self-landing arms
are the jump-stance forms: the corridor at the base's approach plane in its OWN column
ends in `walk_to_landing`'s one drop — or lands outright where the base's column is
itself exterior — and the leap enters at the base's plane and column with the
returnManeuver ending in the stance itself. Cleanliness (`hcgate`) is the caller's,
read off its own suspension exclusions. -/
theorem handle_place {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {owed : Set Pos} {b : Pos} {sh : Shape}
    (hI : Inv schematic σ) (hscaf : σ.scaf = ∅)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (_hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (howed : ∀ l ∈ owed, l ∉ σ.built ∧ 0 ≤ l.y)
    (hfit : ShapeFits schematic σ b sh) (hcne : sh.cells b ≠ [])
    (hbschem : b ∈ schematic) (hairb : ¬ σ.solid b)
    (hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hfresh : SliceFresh schematic σ b)
    (hacc : HandleAccessibleFrom Ext σ owed σ.feet ((sh.support b).up)) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧
      BurstShape es ∧
      (EntryAmbientBands Ext σ b sh →
        Escape Ext σ' (b.y + 1) b.col →
        AmbientRun Ext schematic σ es σ') := by
  classical
  -- the base is the head pillar cell, so it is a free cell above ground on the support
  have hbase : (sh.support b).up ∈ sh.cells b := by
    cases sh with
    | direct => simp [Shape.cells] at hcne
    | lateral d => simp [Shape.cells] at hcne
    | gap => simp [Shape.cells, Shape.support, Pos.down_up]
    | diag1 d => simp [Shape.cells, Shape.support, Pos.down_up]
    | diag2 d => simp [Shape.cells, Shape.support, Pos.down_up]
  have hfree : freeCell schematic σ ((sh.support b).up) := hfit.hcells _ hbase
  have h0a : 0 ≤ (sh.support b).up.y := by
    by_contra h
    exact hfree.1 (Or.inl (by omega))
  -- run the burst from a launch stance `x`, its head returnManeuver justified by `hm`
  have hburst : ∀ x : Pos,
      Maneuver Ext (⟨σ.built, σ.scaf, x⟩ : State) x ((sh.support b).up) →
      (sh.support b).y < x.y →
      ∃ (es : List Event) (σ' : State),
        WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, x⟩ es σ' ∧
        σ'.built = insert b σ.built ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧
        BurstShape es ∧
        (((sh.support b).up = x ∨
            Escape Ext (⟨σ.built, σ.scaf, x⟩ : State) x.y x.col) →
          EntryAmbientBands Ext σ b sh →
          Escape Ext σ' (b.y + 1) b.col →
          AmbientRun Ext schematic (⟨σ.built, σ.scaf, x⟩ : State) es σ') := by
    intro x hm hdesc
    have hIx : Inv schematic (⟨σ.built, σ.scaf, x⟩ : State) := ⟨hI.gateSound, hI.scafFree⟩
    have hfitx : ShapeFits schematic (⟨σ.built, σ.scaf, x⟩ : State) b sh :=
      ⟨hfit.hdir, hfit.hsupp, hfit.hcells, hfit.hbreak⟩
    obtain ⟨es, σ', hrun, hamb, hb', hf', hs', hshape, es₀, hes, hnone⟩ :=
      hfitx.placeEntryBlock (Ext := Ext) habove hbschem hairb hgateb hcgate
        (fun d _ _ _ => by
          rw [show (⟨σ.built, σ.scaf, x⟩ : State).scaf = σ.scaf from rfl, hscaf]
          exact ⟨Finset.notMem_empty _, Finset.notMem_empty _⟩)
        (fun _ => hfresh)
        hIx hscaf hdesc
    have hsub : (⟨σ.built, σ.scaf, x⟩ : State).built ⊆ σ'.built := by
      rw [hb']
      exact Finset.subset_insert _ _
    have hamb' : ((sh.support b).up = x ∨
          Escape Ext (⟨σ.built, σ.scaf, x⟩ : State) x.y x.col) →
        EntryAmbientBands Ext σ b sh →
        Escape Ext σ' (b.y + 1) b.col →
        AmbientRun Ext schematic (⟨σ.built, σ.scaf, x⟩ : State) es σ' := by
      intro hsource hbands hpost
      have hbandsx : EntryAmbientBands Ext (⟨σ.built, σ.scaf, x⟩ : State) b sh := by
        cases sh with
        | direct =>
          change Escape Ext σ b.y b.col at hbands
          change Escape Ext (⟨σ.built, σ.scaf, x⟩ : State) b.y b.col
          exact Escape.scaf_indifferent (σ := σ)
            (σ' := ⟨σ.built, σ.scaf, x⟩) rfl hbands
        | lateral d =>
          change Escape Ext σ (b.y + 1) (b.side d).col at hbands
          change Escape Ext (⟨σ.built, σ.scaf, x⟩ : State)
            (b.y + 1) (b.side d).col
          exact Escape.scaf_indifferent (σ := σ)
            (σ' := ⟨σ.built, σ.scaf, x⟩) rfl hbands
        | gap =>
          change Escape Ext σ b.y b.col at hbands
          change Escape Ext (⟨σ.built, σ.scaf, x⟩ : State) b.y b.col
          exact Escape.scaf_indifferent (σ := σ)
            (σ' := ⟨σ.built, σ.scaf, x⟩) rfl hbands
        | diag1 d =>
          change Escape Ext σ b.y (b.side d).col ∧
            Escape Ext σ (b.y + 1) (b.side d).col at hbands
          change Escape Ext (⟨σ.built, σ.scaf, x⟩ : State) b.y (b.side d).col ∧
            Escape Ext (⟨σ.built, σ.scaf, x⟩ : State) (b.y + 1) (b.side d).col
          exact ⟨Escape.scaf_indifferent (σ := σ)
              (σ' := ⟨σ.built, σ.scaf, x⟩) rfl hbands.1,
            Escape.scaf_indifferent (σ := σ)
              (σ' := ⟨σ.built, σ.scaf, x⟩) rfl hbands.2⟩
        | diag2 d =>
          change Escape Ext σ b.y (b.side d).col ∧
            Escape Ext σ (b.y + 1) (b.side d).col at hbands
          change Escape Ext (⟨σ.built, σ.scaf, x⟩ : State) b.y (b.side d).col ∧
            Escape Ext (⟨σ.built, σ.scaf, x⟩ : State) (b.y + 1) (b.side d).col
          exact ⟨Escape.scaf_indifferent (σ := σ)
              (σ' := ⟨σ.built, σ.scaf, x⟩) rfl hbands.1,
            Escape.scaf_indifferent (σ := σ)
              (σ' := ⟨σ.built, σ.scaf, x⟩) rfl hbands.2⟩
      exact hamb hsource hbandsx (Escape.antitone_built hsub hpost)
    exact ⟨es, σ', hes ▸ WalkRun.of_head_walk (hes ▸ hrun) hm hnone,
      hb', hf', hs', hshape, hamb'⟩
  have hdesc_a : (sh.support b).y < (sh.support b).up.y := by
    simp only [Pos.up_y]
    omega
  rcases hacc with hmv | ⟨e, hce, hesc, harm⟩
  · -- the direct move: walk to the base's jump stance, burst from it
    obtain ⟨es₁, hrun₁, hamb₁, hno₁⟩ := move_run_clean_ambient (Ext := Ext) hI hmv
    obtain ⟨es₂, σ', hrun₂, hb', hf', hs', hshape₂, hamb₂⟩ :=
      hburst _ (.walk .refl) hdesc_a
    exact ⟨es₁ ++ es₂, σ', hrun₁.append hrun₂, hb', hf', hs',
      (BurstShape.of_no_scaffold hno₁).append hshape₂,
      fun hbands hpost => hamb₁.append (hamb₂ (Or.inl rfl) hbands hpost)⟩
  · obtain ⟨es₁, hrun₁, hamb₁, hno₁⟩ := move_run_clean_ambient (Ext := Ext) hI hce
    have hesc_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) e.y e.col :=
      Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc
    obtain ⟨c₀, hc₀, hwout⟩ := hesc_e.walk_out
    have he_eq : colPos e.col e.y = e := rfl
    rcases harm with ⟨hl1, hescl, hsOK⟩ | ⟨hlle, hescl, hsOK⟩ | ⟨l, hl, sl, hland, hmv2⟩
    · -- the corridor at the base's approach plane, own column: `walk_to_landing`'s
      -- jump-stance drop, or the outright walk where the base's column is exterior
      have hescl_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State)
          ((sh.support b).up.y + 1) (sh.support b).up.col :=
        Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescl
      have hdesc_e : (sh.support b).y < e.y := by
        simp only [Pos.up_y] at hl1
        omega
      have hman : Maneuver Ext (⟨σ.built, σ.scaf, e⟩ : State) e ((sh.support b).up) := by
        cases hescl_e with
        | ext hc _ =>
          exact .walk ((he_eq ▸ hwout).free hc₀ hc
            (by change (sh.support b).up.y ≤ e.y; omega))
        | @step c _ hprev hadj hopen =>
          have hwin := hprev.walk_in (p := colPos c₀ e.y) hc₀
            (by change (sh.support b).up.y + 1 ≤ e.y; omega)
          refine .drop ((he_eq ▸ hwout).trans hwin) hadj
            (by change (sh.support b).up.y = (sh.support b).up.y + 1 - 1; omega) ?_ hopen
          exact ⟨h0a, fun hmem => hfree.1 (Or.inr (Or.inl hmem)), hopen.2.1⟩
      obtain ⟨es₂, σ', hrun₂, hb', hf', hs', hshape₂, hamb₂⟩ :=
        hburst e hman hdesc_e
      exact ⟨es₁ ++ es₂, σ', hrun₁.append hrun₂, hb', hf', hs',
        (BurstShape.of_no_scaffold hno₁).append hshape₂,
        fun hbands hpost => hamb₁.append (hamb₂ (Or.inr hesc_e) hbands hpost)⟩
    · -- the flat leap: in along the corridor at the base's own plane and column, the
      -- returnManeuver ending in the stance itself
      have hescl_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State)
          ((sh.support b).up.y) (sh.support b).up.col :=
        Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescl
      have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₀ e.y)
          (colPos (sh.support b).up.col (sh.support b).up.y) :=
        hescl_e.walk_in hc₀ hlle
      have hdesc_e : (sh.support b).y < e.y := by
        simp only [Pos.up_y] at hlle
        omega
      obtain ⟨es₂, σ', hrun₂, hb', hf', hs', hshape₂, hamb₂⟩ :=
        hburst e (.walk ((he_eq ▸ hwout).trans hwin)) hdesc_e
      exact ⟨es₁ ++ es₂, σ', hrun₁.append hrun₂, hb', hf', hs',
        (BurstShape.of_no_scaffold hno₁).append hshape₂,
        fun hbands hpost => hamb₁.append (hamb₂ (Or.inr hesc_e) hbands hpost)⟩
    · -- the reunion: land at an owed block either way, move to the base, burst from it
      obtain ⟨hlub, h0l⟩ := howed l hl
      have hIσ₁ : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
        ⟨hI.gateSound, hI.scafFree⟩
      obtain ⟨hwalk, hsOK, hsley, hescsl⟩ :
          Maneuver Ext (⟨σ.built, σ.scaf, e⟩ : State) e sl ∧ stanceOK σ sl ∧
            sl.y ≤ e.y ∧
            (Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) sl.y sl.col ∨
              Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) (sl.y + 1) sl.col) := by
        rcases hland with ⟨hl1, hescl, hwsl, hsOK⟩ | ⟨rfl, hlle, hescl, hsOK⟩
        · have hsly : sl.y ≤ l.y + 1 := by
            rcases hwsl with rfl | ⟨d, hd, rfl⟩
            · omega
            · exact le_of_eq (by simp only [Pos.up_y, Pos.side_y])
          have hescl_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State)
              (l.y + 1) l.col :=
            Escape.scaf_indifferent (σ := σ) rfl hescl
          have htarget : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) sl.y sl.col ∨
              Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) (sl.y + 1) sl.col := by
            rcases hwsl with rfl | ⟨d, hd, rfl⟩
            · exact Or.inr (by simpa only [Pos.col] using hescl_e)
            · refine Or.inl ?_
              have hopenSide : openCol (⟨σ.built, σ.scaf, e⟩ : State)
                  (l.side d).up.y (l.side d).up.col := by
                refine ⟨by simp only [Pos.up_y, Pos.side_y]; omega, ?_, ?_⟩
                · exact fun hb => hsOK.2.1 (Or.inr (Or.inl hb))
                · exact fun hb => hsOK.2.2 (Or.inr (Or.inl hb))
              simpa only [Pos.up_y, Pos.side_y, Pos.up_col] using
                (Escape.step hescl_e (colAdj_side l hd) hopenSide)
          exact ⟨walk_to_landing (σ := ⟨σ.built, σ.scaf, e⟩) hlub h0l
            (Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc) hl1
            hescl_e hwsl hsOK, hsOK, by omega, htarget⟩
        · have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₀ e.y)
              (colPos sl.col sl.y) :=
            (Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl
              hescl).walk_in hc₀ hlle
          exact ⟨.walk ((he_eq ▸ hwout).trans hwin), hsOK, hlle,
            Or.inl (Escape.scaf_indifferent (σ := σ) rfl hescl)⟩
      have hstept : Step schematic ⟨σ.built, σ.scaf, e⟩ (.returnManeuver sl)
          ⟨σ.built, σ.scaf, sl⟩ :=
        .returnManeuver (by change sl.y ≤ e.y; exact hsley) hsOK.2.1 hsOK.2.2 hsOK.1 hscaf
      have hrun₂ : WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, e⟩
          [.returnManeuver sl] (⟨σ.built, σ.scaf, sl⟩ : State) :=
        .cons hIσ₁ hstept hwalk (.nil ⟨hI.gateSound, hI.scafFree⟩)
      have hamb₂ : AmbientRun Ext schematic ⟨σ.built, σ.scaf, e⟩
          [.returnManeuver sl] (⟨σ.built, σ.scaf, sl⟩ : State) :=
        .cons hstept (Or.inr ⟨hesc_e, hescsl⟩) .nil
      have hmv₃ : Move (⟨σ.built, σ.scaf, sl⟩ : State) sl ((sh.support b).up) :=
        Move.of_fields (σ := σ) (σ' := ⟨σ.built, σ.scaf, sl⟩) rfl rfl hmv2
      obtain ⟨es₃, hrun₃, hamb₃, hno₃⟩ :=
        move_run_clean_ambient (Ext := Ext) (σ := ⟨σ.built, σ.scaf, sl⟩)
          ⟨hI.gateSound, hI.scafFree⟩
          hmv₃
      obtain ⟨es₄, σ', hrun₄, hb', hf', hs', hshape₄, hamb₄⟩ :=
        hburst _ (.walk .refl) hdesc_a
      have hno : Event.scaffold ∉ es₁ ++ ([.returnManeuver sl] ++ es₃) := by
        simpa [hno₁, hno₃]
      exact ⟨es₁ ++ ([.returnManeuver sl] ++ (es₃ ++ es₄)), σ',
        hrun₁.append (hrun₂.append (hrun₃.append hrun₄)), hb', hf', hs',
        by simpa only [List.append_assoc] using
          (BurstShape.of_no_scaffold hno).append hshape₄,
        fun hbands hpost => hamb₁.append
          (hamb₂.append (hamb₃.append (hamb₄ (Or.inl rfl) hbands hpost)))⟩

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

/-- A peel corridor arriving beside an untouched slice cell opens the cell's own column
and every cardinal side column in the peel band. Same-level schematic neighbours are
members of the same closed slice and hence unbuilt; the upper side cells are in the
target's open sky. These are exactly the lower-band rows consumed by gap/diagonal
scaffold bursts. -/
theorem peel_porch_band {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {T : Finset Pos} {y : ℤ} {b : Pos} {n : ℤ × ℤ}
    (hI : Inv schematic σ)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuiltSub : σ.built ⊆ schematic)
    (hTsub : ∀ q ∈ T, q ∈ schematic)
    (hTlev : ∀ q ∈ T, q.y = y)
    (hTun : ∀ q ∈ T, q ∉ σ.built)
    (hclosed : ∀ a ∈ T, ∀ q ∈ schematic, q.y = a.y →
      (∃ d ∈ dirs, q = a.side d) → q ∈ T)
    (hb : b ∈ T) (hadj : colAdj n b.col) (hesc : Escape Ext σ y n) :
    Escape Ext σ y b.col ∧
      ∀ d ∈ dirs, Escape Ext σ y (b.side d).col := by
  have hbs : b ∈ schematic := hTsub b hb
  have h0 : 0 ≤ y := by
    have := habove b hbs
    rw [hTlev b hb] at this
    exact this
  have hopenb : openCol σ y b.col := by
    have h := openCol_of_unbuilt hI.gateSound hbs
      (by rw [hTlev b hb]; exact h0) (hTun b hb)
    rwa [hTlev b hb] at h
  have hescb : Escape Ext σ y b.col := .step hesc hadj hopenb
  refine ⟨hescb, ?_⟩
  intro d hd
  have hopenside : openCol σ y (b.side d).col := by
    refine ⟨h0, ?_, ?_⟩
    · rw [show colPos (b.side d).col y = b.side d by
        apply Pos.ext <;> simp [Pos.side, Pos.col, hTlev b hb]]
      intro hbuilt
      have hsideT : b.side d ∈ T :=
        hclosed b hb _ (hbuiltSub hbuilt) (by simp only [Pos.side_y]) ⟨d, hd, rfl⟩
      exact hTun _ hsideT hbuilt
    · rw [show colPos (b.side d).col (y + 1) = (b.side d).up by
        apply Pos.ext <;> simp [Pos.side, Pos.up, Pos.col, hTlev b hb]]
      exact fun hbuilt =>
        (hI.openSky habove b hbs (hTun b hb) _ (skyBox_side_up b hd))
          (Or.inr (Or.inl hbuilt))
  exact .step hescb (colAdj_side b hd) hopenside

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
    refine .drop hw hadj ?_ ⟨?_, ?_, ?_⟩ ?_
    · simp only [Pos.down_y, hby]
    · by_contra h
      exact hcell.1 (Or.inl (by omega))
    · change bT.down ∉ σ.built
      exact fun h => hcell.1 (Or.inr (Or.inl h))
    · change bT.down.up ∉ σ.built
      rw [Pos.down_up]
      exact hbun
    · -- the corridor row over the landing is the block's own open column
      rw [show bT.down.y + 1 = yT by simp only [Pos.down_y]; omega, Pos.down_col]
      exact hopenb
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
    refine .drop hwb ?_ ?_ ⟨?_, ?_, ?_⟩ ⟨?_, ?_, ?_⟩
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
    -- the corridor row over the landing: the pillar's upper free cell under the block's
    -- own sky box
    · have h0b := habove bT hbsch
      simp only [Pos.down_y, Pos.side_y]
      omega
    · rw [show colPos (bT.side d).down.col ((bT.side d).down.y + 1) = bT.side d by
        ext <;> simp [Pos.side, Pos.down]]
      exact fun h => hcell2.1 (Or.inr (Or.inl h))
    · rw [show colPos (bT.side d).down.col ((bT.side d).down.y + 1 + 1) = (bT.side d).up by
        ext <;> simp [Pos.side, Pos.down, Pos.up]]
      exact fun h => hsky _ (skyBox_side_up bT hd) (Or.inr (Or.inl h))

/-! ## The stance-free approach: both bands are open for a pending slice

The return maneuver never depends on the imprinted stance. A pending slice is reachable
on its own band `(y, y + 1)` — its reach rank, `peel_enter` — AND on the band above,
`(y + 1, y + 2)` — its escape-plane rank, which it charges the whole time it is
outstanding, not merely at the instant it completes. Ground stances mount from the lower
band; a side stance mounts from the upper band with one step onto the support top,
through the block's own sky box. Whatever the stance, the walk is on the work's bands. -/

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
standing between placements a pending slice admits no side stance,
so its approach is its own band, and the last
holder's landing always covers it — except when the holder is a leave charge in the
head band, which is exactly a drain. For a drained ring the mechanisms split by
geometry: a ring without its own wake stays *reserved* — locked, its dangerous wake
converted into a fresh unlock with the stance on the seed — while a gap-seeded ring
may lose its last reserve and revives ripe: the head-band revival hands the
strategy the finished walk-run through the ring's own touch corridor, or
the gap pillar's dirty gates park it as `Waiting`. And a slice the reservation itself
forbids placing is *frozen* (`Frozen`): guard-exempt like the others, it thaws at the
ring's last foreign drain's landing, which covers its approach. Suspension for what is
already unlocked, the reservation for what must not unlock, the wake for what can
serve itself, the freeze for what the reservation defers — none replaces another.

Proven below: the progress ingredients the braid scheduler's menu-nonemptiness rests
on — the menu is never empty because the maximal-level pending slice among those free
of all three suspensions is a conforming available entry (`peel_progress`,
`exists_max_measure`, `min_level_unsuspended`), and the bottom witness is never frozen
(`bottom_thaw`, a level comparison once reserves are direct supports). The slicer
section at the end of the file computes the scheduler's inputs from the schematic
itself — the flood-fill components, their structure, and every band rank. -/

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

/-- **Walk-reachability is monotone across placements, in band form.** Between
scheduler states the scaffold set is unchanged and the built set grows only by blocks
at or below `L`: every shape's free cells are non-schematic and stay free, so the fit
and its approach transport verbatim — except the sneak direction of a gap, whose side
cell a fresh slice-mate can fill, and that mate is itself a lateral contact whose
approach the landing band `L + 1 ≤ H` covers. -/
theorem WalkReach.mono {schematic : Finset Pos} {σ σ' : State} {T : Finset Pos}
    {h H L : ℤ}
    (hbuilt : σ.built ⊆ σ'.built) (hscaf : σ'.scaf = σ.scaf)
    (hbs : σ'.built ⊆ schematic)
    (hnewbuilt : ∀ p ∈ σ'.built, p ∉ σ.built → p.y ≤ L)
    (hh : h ≤ H) (hL : L + 1 ≤ H)
    (hd : WalkReach schematic σ T h) : WalkReach schematic σ' T H := by
  obtain ⟨b, hb, sh, hfit, hclean, hy⟩ := hd
  have hscafsub : σ.scaf ⊆ σ'.scaf := by rw [hscaf]
  have hstable : ∀ c, freeCell schematic σ c → ¬ σ'.solid c := by
    intro c hfree
    rintro (h0 | h0 | h0)
    · exact hfree.1 (Or.inl h0)
    · exact hfree.2 (hbs h0)
    · rw [hscaf] at h0
      exact hfree.1 (Or.inr (Or.inr h0))
  cases sh with
  | direct =>
    refine ⟨b, hb, .direct, ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc, trivial⟩,
      fun c hc => by simp [Shape.cells] at hc, ?_⟩
    simp only [approachY_direct] at hy ⊢
    omega
  | lateral d =>
    refine ⟨b, hb, .lateral d, ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc, trivial⟩,
      fun c hc => by simp [Shape.cells] at hc, ?_⟩
    simp only [approachY_lateral] at hy ⊢
    omega
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨d₀, hd₀, hbr0, hbr1, hbr2, hbr3⟩ := hfit.hbreak
    by_cases hside : b.side d₀ ∈ σ'.built
    · -- the sneak side filled: a fresh slice-mate at or below `L` — lateral contact
      have hylat := hnewbuilt _ hside hbr1
      refine ⟨b, hb, .lateral d₀, ⟨hd₀, Or.inr (Or.inl hside),
        fun c hc => by simp [Shape.cells] at hc, trivial⟩,
        fun c hc => by simp [Shape.cells] at hc, ?_⟩
      simp only [Pos.side_y] at hylat
      simp only [approachY_lateral]
      omega
    · refine ⟨b, hb, .gap, ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_,
        ⟨d₀, hd₀, hbr0, hside, fun h0 => hbr3 (hbs h0), hbr3⟩⟩, ?_, ?_⟩
      · intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hstable _ hcell, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
      · simp only [approachY_gap] at hy ⊢
        omega
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    refine ⟨b, hb, .diag1 d,
      ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_, trivial⟩, ?_, ?_⟩
    · intro c hc
      simp only [Shape.cells, List.mem_singleton] at hc
      subst hc
      exact ⟨hstable _ hcell, hcell.2⟩
    · intro c hc q hq hgq
      exact hbuilt (hclean c hc q hq hgq)
    · simp only [approachY_diag1] at hy ⊢
      omega
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    refine ⟨b, hb, .diag2 d,
      ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_, trivial⟩, ?_, ?_⟩
    · intro c hc
      simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact ⟨hstable _ hcell1, hcell1.2⟩
      · exact ⟨hstable _ hcell2, hcell2.2⟩
    · intro c hc q hq hgq
      exact hbuilt (hclean c hc q hq hgq)
    · simp only [approachY_diag2] at hy ⊢
      omega

/-- **Waiting slices evolve safely, in band form.** After a placement of the slice `ST`
at level `L`, the scaffolds unchanged, a waiting slice is walk-reachable at the landing
band (woken by its blocker landing with its approach band at or below the landing, or
its gap's sneak side gained a fresh slice-mate — itself a lateral contact at the
landing), or its blocker just landed with the approach one above the landing — in
which case its support stands cardinally beside the landed blocker at level `L` and the
stance is one step off the fresh slice's top (`Cont`) — or it is still waiting. -/
theorem waiting_evolve_walk {schematic : Finset Pos} {σ σ' : State} {T'' ST : Finset Pos}
    {L : ℤ} (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ)
    (hbuiltEq : σ'.built = σ.built ∪ ST)
    (hST : ∀ p ∈ ST, p.y = L)
    (hSTsub : ∀ p ∈ ST, p ∈ schematic)
    (hscafEq : σ'.scaf = σ.scaf)
    (hW : Waiting schematic σ T'') :
    WalkReach schematic σ' T'' (L + 1) ∨ Cont schematic σ' ST T'' ∨
      Waiting schematic σ' T'' := by
  obtain ⟨b, hb, sh, hfit, c₀, hc₀, q₀, hq₀, hgq₀, hq₀nb⟩ := hW
  have hbuilt : σ.built ⊆ σ'.built := by
    rw [hbuiltEq]
    exact Finset.subset_union_left
  have hscafsub : σ.scaf ⊆ σ'.scaf := by rw [hscafEq]
  have hstable : ∀ c, freeCell schematic σ c → ¬ σ'.solid c := by
    intro c hfree
    rintro (h0 | h0 | h0)
    · exact hfree.1 (Or.inl h0)
    · rw [hbuiltEq] at h0
      rcases Finset.mem_union.mp h0 with h0 | h0
      · exact hfree.1 (Or.inr (Or.inl h0))
      · exact hfree.2 (hSTsub c h0)
    · rw [hscafEq] at h0
      exact hfree.1 (Or.inr (Or.inr h0))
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
    obtain ⟨d₀, hd₀, hbr0, hbr1, hbr2, hbr3⟩ := hfit.hbreak
    by_cases hside : b.side d₀ ∈ ST
    · -- the sneak side gained a fresh slice-mate: a lateral contact at the landing band
      left
      have hylat : (b.side d₀).y = L := hST _ hside
      refine ⟨b, hb, .lateral d₀, ⟨hd₀, ?_, fun c hc => by simp [Shape.cells] at hc,
        trivial⟩, fun c hc => by simp [Shape.cells] at hc, ?_⟩
      · exact Or.inr (Or.inl (by rw [hbuiltEq]; exact Finset.mem_union_right _ hside))
      · simp only [Pos.side_y] at hylat
        simp only [approachY_lateral]
        omega
    · have hfit' : ShapeFits schematic σ' b .gap := by
        refine ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_,
          ⟨d₀, hd₀, hbr0, ?_, ?_, hbr3⟩⟩
        · intro c hc
          simp only [Shape.cells, List.mem_singleton] at hc
          subst hc
          exact ⟨hstable _ hcell, hcell.2⟩
        · intro h0
          rw [hbuiltEq] at h0
          rcases Finset.mem_union.mp h0 with h0 | h0
          · exact hbr1 h0
          · exact hside h0
        · intro h0
          rw [hbuiltEq] at h0
          rcases Finset.mem_union.mp h0 with h0 | h0
          · exact hbr2 h0
          · exact hbr3 (hSTsub _ h0)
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
    have hfit' : ShapeFits schematic σ' b (.diag1 d) := by
      refine ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_, trivial⟩
      intro c hc
      simp only [Shape.cells, List.mem_singleton] at hc
      subst hc
      exact ⟨hstable _ hcell, hcell.2⟩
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
    have hfit' : ShapeFits schematic σ' b (.diag2 d) := by
      refine ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_, trivial⟩
      intro c hc
      simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact ⟨hstable _ hcell1, hcell1.2⟩
      · exact ⟨hstable _ hcell2, hcell2.2⟩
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

/-- Serviceability is monotone across placements: between scheduler states the scaffold
set is unchanged and only schematic blocks land, so every shape's non-schematic free
cells stay free and the fit transports verbatim — except a gap whose sneak side gained
the fresh slice-mate, which is itself a lateral contact. -/
theorem Serviceable.mono {schematic : Finset Pos} {σ σ' : State} {T : Finset Pos}
    (hbuilt : σ.built ⊆ σ'.built) (hscaf : σ'.scaf = σ.scaf)
    (hbs : σ'.built ⊆ schematic)
    (h : Serviceable schematic σ T) : Serviceable schematic σ' T := by
  obtain ⟨b, hb, sh, hfit, hclean⟩ := h
  have hscafsub : σ.scaf ⊆ σ'.scaf := by rw [hscaf]
  have hstable : ∀ c, freeCell schematic σ c → ¬ σ'.solid c := by
    intro c hfree
    rintro (h0 | h0 | h0)
    · exact hfree.1 (Or.inl h0)
    · exact hfree.2 (hbs h0)
    · rw [hscaf] at h0
      exact hfree.1 (Or.inr (Or.inr h0))
  cases sh with
  | direct =>
    exact ⟨b, hb, .direct, ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc, trivial⟩,
      fun c hc => by simp [Shape.cells] at hc⟩
  | lateral d =>
    exact ⟨b, hb, .lateral d, ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc, trivial⟩,
      fun c hc => by simp [Shape.cells] at hc⟩
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨d₀, hd₀, hbr0, hbr1, hbr2, hbr3⟩ := hfit.hbreak
    by_cases hside : σ'.solid (b.side d₀)
    · exact ⟨b, hb, .lateral d₀, ⟨hd₀, hside, fun c hc => by simp [Shape.cells] at hc,
        trivial⟩, fun c hc => by simp [Shape.cells] at hc⟩
    · refine ⟨b, hb, .gap, ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_,
        ⟨d₀, hd₀, hbr0, fun h0 => hside (Or.inr (Or.inl h0)),
          fun h0 => hbr3 (hbs h0), hbr3⟩⟩, ?_⟩
      · intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hstable _ hcell, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    refine ⟨b, hb, .diag1 d,
      ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_, trivial⟩, ?_⟩
    · intro c hc
      simp only [Shape.cells, List.mem_singleton] at hc
      subst hc
      exact ⟨hstable _ hcell, hcell.2⟩
    · intro c hc q hq hgq
      exact hbuilt (hclean c hc q hq hgq)
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    refine ⟨b, hb, .diag2 d,
      ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_, trivial⟩, ?_⟩
    · intro c hc
      simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact ⟨hstable _ hcell1, hcell1.2⟩
      · exact ⟨hstable _ hcell2, hcell2.2⟩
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
  rintro ⟨-, R, hR, hRM, ⟨U, hU, hUM, r, d, hrR, hUlev, hlrU, hrd⟩,
    ⟨b₀, hb₀, c₀, hplus₀, hc₀s, hc₀nb, hc₀M⟩, hall, hnseed⟩
  obtain ⟨u, hu⟩ := (hgood U (hrs U hU)).nonempty
  have h1 := hUlev u hu
  have h2 := (hgood U (hrs U hU)).lvl_lev u hu
  have h3 := reserved_below hb₀ (hgood R (hrs R hR)).lvl_lev hplus₀
  have h4 := (hgood M (hrs M hM)).lvl_lev c₀.down hc₀M
  have h5 := hmin U hU
  omega

/-- **The ground serves the gateless.** In any scaffold-free schematic-built state, an
untouched pending slice with no schematic gates at all is ground-seeded — level 0 or
1 — and its seeded block admits a clean shape off the terrain: the direct shape on the
ground, or the gap shape over the provably-empty cell one above it, its sneak direction
open because every side-down cell is gate-box air and every side cell an unbuilt mate or
free sky. The approach is the slice's own level and the support strictly beneath it. -/
theorem ground_shape {schematic : Finset Pos} {σ : State} {S : Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuiltSub : σ.built ⊆ schematic) (hscaf : σ.scaf = ∅)
    (hgoodS : GoodSlice schematic S)
    (hSun : ∀ q ∈ S, q ∉ σ.built)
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
      fun c hc => by simp [Shape.cells] at hc, trivial⟩,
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
    have hd0 : ((1 : ℤ), (0 : ℤ)) ∈ dirs := by simp [dirs]
    have hsd : (b.side (1, 0)).down ∉ schematic := fun hmem =>
      hnogate b hb _ hmem (gateBox_side_down b hd0)
    have hbreak : Shape.gap.everBreakable schematic σ b := by
      refine ⟨(1, 0), hd0, ?_, ?_, ?_, hsd⟩
      · simp only [Pos.down_y, Pos.side_y]
        omega
      · intro h
        exact hSun _ (hgoodS.closed b hb _ (hbuiltSub h)
          (by simp only [Pos.side_y]) ⟨(1, 0), hd0, rfl⟩) h
      · exact fun h => hsd (hbuiltSub h)
    refine ⟨.gap, ⟨trivial, Or.inl (by simp only [Shape.support, Pos.down_y]; omega), ?_,
      hbreak⟩, ?_, ?_, ?_⟩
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

/-! ## The slicer: the strategy's inputs, computed and proven from the schematic

Everything the completion theorems ask about the slice list — good structure,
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

end Builder
