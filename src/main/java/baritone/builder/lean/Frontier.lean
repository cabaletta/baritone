import TwoPlane

/-!
Adversarial probe for `BraidSchedE.complete`: is a deep `ParkedE` / a wide `escY..certY`
gap a PHYSICAL obstruction?  These two lemmas say no: from any state carrying an escape
certificate the player relocates to ground level at an exterior column, and from there
raises a scaffold tower to one plane above the work frontier — neither step mentions
`atop`, `escY`, `certY`, `W`, `owed`, or the feet's altitude.
-/

namespace Builder

theorem scratch_gateBox_y {b q : Pos} (h : gateBox b q) : q.y = b.y - 1 ∨ q.y = b.y - 2 := by
  obtain ⟨c, hc, hq⟩ := h
  have hcy : c.y = b.y := by
    rcases hc with rfl | ⟨d, hd, rfl⟩
    · rfl
    · simp
  rcases hq with rfl | rfl
  · left; simp [hcy]
  · right; simp [hcy]; omega

/-- **The canonical relocation.** Any state with an escape certificate, a schematic-free
exterior and no standing scaffold puts the player at ground level in an exterior column by
a blocky walk-run.  Nothing about `σ.feet`'s altitude, the anchor, or the certified plane
is used: `ParkedE`'s missing lower bound costs the physics nothing. -/
theorem scratch_relocate {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hsub : σ.built ⊆ schematic) (hscaf : σ.scaf = ∅)
    (hI : Inv schematic σ) (hstance : ¬ σ.solid σ.feet)
    (hcert : EscapeCert Ext σ) :
    ∃ (es : List Event) (c₀ : ℤ × ℤ), Ext c₀ ∧
      WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, colPos c₀ 0⟩ ∧
      blocky es := by
  obtain ⟨e, hclimb, hfe, hesc⟩ := hcert
  obtain ⟨es₁, hrun₁, hbl₁⟩ := climb_run (Ext := Ext) hI hclimb
  obtain ⟨c₀, hc₀, hwalk⟩ := hesc.walk_out
  have hfy : 0 ≤ σ.feet.y := by
    by_contra h
    exact hstance (Or.inl (by omega))
  have hey : (0 : ℤ) ≤ e.y := le_trans hfy hfe
  have hnb : ∀ yy : ℤ, colPos c₀ yy ∉ σ.built := fun yy h => hext c₀ hc₀ yy (hsub h)
  have hns : ∀ yy : ℤ, colPos c₀ yy ∉ σ.scaf := by
    intro yy h; rw [hscaf] at h; exact absurd h (by simp)
  have hI₁ : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) := ⟨hI.gateSound, hI.scafFree⟩
  have hwalk₁ : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) e (colPos c₀ 0) := by
    have h0 : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos e.col e.y) (colPos c₀ e.y) :=
      Walk.built_indifferent (σ := σ) (σ' := (⟨σ.built, σ.scaf, e⟩ : State)) rfl hwalk
    exact Walk.free h0 hc₀ hc₀ (by simpa using hey)
  have hstep : Step schematic (⟨σ.built, σ.scaf, e⟩ : State) (.teleport (colPos c₀ 0))
      ⟨σ.built, σ.scaf, colPos c₀ 0⟩ := by
    refine Step.teleport (by simpa using hey) ?_ ?_ (Or.inl (by norm_num))
    · rintro (h | h | h)
      · exact absurd h (by norm_num)
      · exact hnb 0 h
      · exact hns 0 h
    · rintro (h | h | h)
      · exact absurd h (by norm_num)
      · exact hnb 1 h
      · exact hns 1 h
  have hI₂ : Inv schematic (⟨σ.built, σ.scaf, colPos c₀ 0⟩ : State) :=
    ⟨hI.gateSound, hI.scafFree⟩
  have hj : Justified Ext (⟨σ.built, σ.scaf, e⟩ : State) (.teleport (colPos c₀ 0)) :=
    Maneuver.walk hwalk₁
  refine ⟨es₁ ++ [.teleport (colPos c₀ 0)], c₀, hc₀,
    hrun₁.append (.cons hI₁ hstep hj (.nil hI₂)), ?_⟩
  exact blocky_append hbl₁ (blocky_cons (fun _ _ => by simp) blocky_nil)

/-- **The exterior tower.** With every schematic cell below plane `L` already built, the
player standing at ground level in an exterior column raises a scaffold tower to feet plane
`k` for any `k ≤ L + 1`: the gate box of a scaffold at level `j ≤ L` only ever reaches
planes `j - 1, j - 2 < L`, and an exterior column holds nothing at all.  So the work
frontier's own perch plane is always attainable, from any starting altitude. -/
theorem scratch_tower {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {built : Finset Pos}
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hsub : built ⊆ schematic) {c₀ : ℤ × ℤ} (hc₀ : Ext c₀) {L : ℤ}
    (hL : ∀ q ∈ schematic, q.y < L → q ∈ built)
    (hgs : GateSound schematic (⟨built, ∅, colPos c₀ 0⟩ : State)) :
    ∀ k : ℕ, (k : ℤ) ≤ L + 1 →
      ∃ es : List Event,
        WalkRun Ext schematic (Inv schematic) ⟨built, ∅, colPos c₀ 0⟩ es
          ⟨built, (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)),
            colPos c₀ (k : ℤ)⟩ ∧
        blocky es := by
  have hnb : ∀ yy : ℤ, colPos c₀ yy ∉ built := fun yy h => hext c₀ hc₀ yy (hsub h)
  have hmem : ∀ (k : ℕ) (p : Pos),
      p ∈ (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)) →
      ∃ j : ℕ, j < k ∧ p = colPos c₀ (j : ℤ) := by
    intro k p hp
    obtain ⟨j, hj, rfl⟩ := Finset.mem_image.mp hp
    exact ⟨j, Finset.mem_range.mp hj, rfl⟩
  have hgate : ∀ j : ℕ, (j : ℤ) ≤ L → ∀ q ∈ schematic, gateBox (colPos c₀ (j : ℤ)) q →
      q ∈ built := by
    intro j hj q hq hg
    have h2 := scratch_gateBox_y hg
    refine hL q hq ?_
    have : (colPos c₀ (j : ℤ)).y = (j : ℤ) := rfl
    omega
  have hInv : ∀ k : ℕ, (k : ℤ) ≤ L + 1 →
      Inv schematic (⟨built, (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)),
        colPos c₀ (k : ℤ)⟩ : State) := by
    intro k hk
    constructor
    · intro s hs q hq hg
      rcases hs with hs | hs
      · exact hgs s (Or.inl hs) q hq hg
      · obtain ⟨j, hjk, rfl⟩ := hmem k s hs
        refine hgate j ?_ q hq hg
        have : (j : ℤ) < (k : ℤ) := by exact_mod_cast hjk
        omega
    · intro p hp
      obtain ⟨j, -, rfl⟩ := hmem k p hp
      exact hext c₀ hc₀ _
  intro k
  induction k with
  | zero =>
    intro _
    exact ⟨[], .nil (by simpa using hInv 0 (by omega)), blocky_nil⟩
  | succ k ih =>
    intro hk
    have hk1 : (k : ℤ) ≤ L + 1 := by push_cast at hk; omega
    have hkL : (k : ℤ) ≤ L := by push_cast at hk; omega
    obtain ⟨es, hrun, hbl⟩ := ih hk1
    have hne : ∀ (m : ℕ) (j : ℕ), j < k →
        colPos c₀ ((k : ℤ) + (m : ℤ)) ≠ colPos c₀ (j : ℤ) := by
      intro m j hj hcon
      have h1 : (k : ℤ) + (m : ℤ) = (j : ℤ) := congrArg Pos.y hcon
      have h2 : (j : ℤ) < (k : ℤ) := by exact_mod_cast hj
      have h3 : (0 : ℤ) ≤ (m : ℤ) := Int.ofNat_nonneg m
      omega
    have hbase : Step schematic
        (⟨built, (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)),
          colPos c₀ (k : ℤ)⟩ : State) .scaffold
        ⟨built, insert (colPos c₀ (k : ℤ))
          ((Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ))),
          (colPos c₀ (k : ℤ)).up⟩ := by
      refine Step.scaffold ?_ (hext c₀ hc₀ _) ?_ ?_ ?_ (hgate k hkL)
      · rintro (h | h | h)
        · exact absurd h (by simp)
        · exact hnb _ h
        · obtain ⟨j, hj, hjj⟩ := hmem k _ h
          exact hne 0 j hj (by simpa using hjj)
      · rcases Nat.eq_zero_or_pos k with rfl | hpos
        · exact Or.inl (by simp [Pos.down])
        · refine Or.inr (Or.inr ?_)
          refine Finset.mem_image.mpr ⟨k - 1, Finset.mem_range.mpr (by omega), ?_⟩
          have hc : ((k - 1 : ℕ) : ℤ) = (k : ℤ) - 1 := by
            have h1 : 1 ≤ k := hpos
            omega
          simp only [Pos.down, colPos, hc]
      · rintro (h | h | h)
        · exact absurd h (by simp [Pos.up]; omega)
        · exact hnb _ h
        · obtain ⟨j, hj, hjj⟩ := hmem k _ h
          have h1 : (k : ℤ) + 1 = (j : ℤ) := by simpa [Pos.up, colPos] using hjj
          have h2 : (j : ℤ) < (k : ℤ) := by exact_mod_cast hj
          omega
      · rintro (h | h | h)
        · exact absurd h (by simp [Pos.up]; omega)
        · exact hnb _ h
        · obtain ⟨j, hj, hjj⟩ := hmem k _ h
          have h1 : (k : ℤ) + 1 + 1 = (j : ℤ) := by simpa [Pos.up, colPos] using hjj
          have h2 : (j : ℤ) < (k : ℤ) := by exact_mod_cast hj
          omega
    have hins : insert (colPos c₀ (k : ℤ))
        ((Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)))
        = (Finset.range (k + 1)).image (fun j : ℕ => colPos c₀ (j : ℤ)) := by
      ext p
      simp only [Finset.mem_insert, Finset.mem_image, Finset.mem_range]
      constructor
      · rintro (rfl | ⟨j, hj, rfl⟩)
        · exact ⟨k, by omega, rfl⟩
        · exact ⟨j, by omega, rfl⟩
      · rintro ⟨j, hj, rfl⟩
        rcases Nat.lt_succ_iff_lt_or_eq.mp hj with h | rfl
        · exact Or.inr ⟨j, h, rfl⟩
        · exact Or.inl rfl
    have hfeet : (colPos c₀ (k : ℤ)).up = colPos c₀ ((k + 1 : ℕ) : ℤ) := by
      have hc : ((k + 1 : ℕ) : ℤ) = (k : ℤ) + 1 := by push_cast; ring
      simp [Pos.up, colPos, hc]
    rw [hins, hfeet] at hbase
    have hjs : Justified Ext (⟨built,
        (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)),
        colPos c₀ (k : ℤ)⟩ : State) Event.scaffold := trivial
    refine ⟨es ++ [.scaffold],
      hrun.append (.cons (hInv k hk1) hbase hjs (.nil (hInv (k + 1) hk))),
      blocky_append hbl (blocky_cons (fun _ _ => by simp) blocky_nil)⟩

/-- **The punchline.**  From ANY state of the three-plane class with nothing standing, the
player reaches feet plane `k` at an exterior column, for every `k` at or below one above
the work frontier `L` — by a legal blocky walk-run.  `atop`, `escY`, `certY`, `W`, `owed`
and `σ.feet.y` appear nowhere in the proof: only `Inv`, `builtSub`, `feetOK` and the
certificate's EXIT are used.  So neither the `escY`/`certY` gap nor a deep `ParkedE` can
strand the player below the frontier. -/
theorem scratch_frontier_perch {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    {L : ℤ} (hL : ∀ q ∈ schematic, q.y < L → q ∈ σ.built)
    (k : ℕ) (hk : (k : ℤ) ≤ L + 1) :
    ∃ (es : List Event) (c₀ : ℤ × ℤ) (S : Finset Pos), Ext c₀ ∧
      WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, S, colPos c₀ (k : ℤ)⟩ ∧
      blocky es := by
  obtain ⟨es₁, c₀, hc₀, hrun₁, hbl₁⟩ :=
    scratch_relocate hext hW.builtSub hscaf hW.inv hW.feetOK.2.1
      hW.escape.toEscapeCert
  have hgs : GateSound schematic (⟨σ.built, ∅, colPos c₀ 0⟩ : State) := by
    intro s hs q hq hg
    refine hW.inv.gateSound s ?_ q hq hg
    rcases hs with hs | hs
    · exact Or.inl hs
    · exact absurd hs (by simp)
  obtain ⟨es₂, hrun₂, hbl₂⟩ :=
    scratch_tower (Ext := Ext) hext hW.builtSub hc₀ hL hgs k hk
  rw [hscaf] at hrun₁
  exact ⟨es₁ ++ es₂, c₀, _, hc₀, hrun₁.append hrun₂, blocky_append hbl₁ hbl₂⟩

/-- **The frontier slice keeps its fit at ANY certified plane.**  For a pending slice at
the minimum unbuilt level, `Waiting` and `SealedOn` are impossible (their blockers sit
strictly below the frontier, hence are built), the pillar arm is dead at `σ.scaf = ∅`, and
both surviving arms carry a clean fitting shape — `DeliveredB.serviceable` is plane-free.
So inflating `certY` costs `deliv` its PLANE content and nothing else. -/
theorem scratch_frontier_serviceable {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hscaf : σ.scaf = ∅)
    {L : ℤ} (hL : ∀ q ∈ schematic, q.y < L → q ∈ σ.built)
    {T : Finset Pos} (hT : T ∈ remaining) (hlev : ∀ q ∈ T, q.y = L) :
    Serviceable schematic σ (T \ σ.built) := by
  have hgates : Gates schematic σ.built T := by
    refine Gates.of_box ?_
    intro b hb q hq hg
    have h1 := scratch_gateBox_y hg
    have h2 := hlev b hb
    exact hL q hq (by omega)
  rcases hW.deliv T hT hgates with hd | hw | hs | ⟨-, hsv⟩ | ⟨hne, -⟩
  · exact hd.serviceable
  · exfalso
    obtain ⟨b, hb, sh, hfit, c, hc, q, hq, hgq, hqnb⟩ := hw
    have hpb := cells_mem_pillarBox hfit.hdir hc
    have hcy : c.y = b.y ∨ c.y = b.y - 1 := by
      rcases hpb with rfl | ⟨d, hd, hcd | hcd⟩
      · right; simp
      · left; rw [hcd]; simp
      · right; rw [hcd]; simp
    have h1 := scratch_gateBox_y hgq
    have h2 := hlev b (Finset.mem_sdiff.mp hb).1
    exact hqnb (hL q hq (by omega))
  · exfalso
    obtain ⟨C, hC, hne, hbeg, p, hp, q, hq, hgq⟩ := hs
    obtain ⟨q', hq', hq'nb⟩ := hW.pend C hC
    have hCg := hgood C (hW.rsub C hC)
    have hlvC : q'.y = q.y := hCg.level q' hq' q hq
    have h1 := scratch_gateBox_y hgq
    have h2 := hlev p hp
    exact hq'nb (hL q' (hCg.sub q' hq') (by omega))
  · exact hsv
  · exact absurd hscaf (Finset.nonempty_iff_ne_empty.mp hne)

#print axioms scratch_frontier_serviceable
#print axioms scratch_relocate
#print axioms scratch_tower
#print axioms scratch_frontier_perch

/-! # TARGET 1 — the frontier corridor

The claim under test: for a pending slice `T` at the MINIMUM unbuilt level, `PeelSoundBlk`
alone (no `Atomic`, no whole-slice unbuiltness) opens `T`'s leave band `lvl T + 1` in the
LIVE state.  The two ingredients are (i) the erased set of `T`'s leave round is unbuilt —
the block-granular twin of `PeelSoundB.reach_above` — and (ii) `T` is never its own
blocker, because a band-`(lvl T + 1)` peel demands a cell in rows `lvl T + 1` or
`lvl T + 2` and `T`'s cells all sit at `lvl T`.
-/

/-- **The leave band's erased set is unbuilt, block-granularly.** `PeelSoundB.reach_above`
(`Progress.lean:2413`) with `Atomic` deleted: a slice that erased before `T`'s leave round
has a strictly shallower peel in that band, so if any of its cells were built it would be
`Begun`, and `PeelSoundBlk` would floor `T`'s leave charge at that shallower peel.  The
`U ≠ W` side condition `PeelSoundBlk` carries (and `PeelSoundB` does not) is discharged by
the row test: the erased slice is band-peel-ranked, hence has a cell one or two rows above
`T`'s own level. -/
theorem peelSoundBlk_leave_erased {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {L : ℤ} {d : ℕ}
    (hPS : PeelSoundBlk Ext schematic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = L)
    (hd : HasLeaveRank Ext schematic slices (L + 1) T d) :
    ∀ q ∈ erasedUpTo Ext schematic slices (L + 1) d, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  have hTS : T ≠ S' := by
    rintro rfl
    obtain ⟨⟨c, c', -, -, s, hsT, -, hsy⟩, -⟩ := hpeel'
    have := hTlev s hsT
    omega
  refine absurd (hPS S' hS's ⟨q, hqS', hb⟩ (L + 1) p' hpeel' T hTr hTS d
    (Or.inr ⟨?_, hd⟩)) (by omega)
  intro r hr
  have := hTlev r hr
  omega

/-- **The reach band's erased set is unbuilt, block-granularly.** The same argument in the
slice's own band; here `T` *is* band-ranked, so the `U ≠ W` side condition is discharged by
uniqueness of the peel instead of by the row test. -/
theorem peelSoundBlk_reach_erased {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {L : ℤ} {p : ℕ}
    (hPS : PeelSoundBlk Ext schematic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = L)
    (hp : HasPeel Ext schematic slices L T p) :
    ∀ q ∈ erasedUpTo Ext schematic slices L p, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  have hTS : T ≠ S' := by
    rintro rfl
    exact absurd (HasPeel.unique hp hpeel') (by omega)
  exact absurd (hPS S' hS's ⟨q, hqS', hb⟩ L p' hpeel' T hTr hTS p (Or.inl ⟨hTlev, hp⟩))
    (by omega)

/-- **A pending slice's whole top is open at its leave plane.** Unbuilt cells hold their
own two rows open (`openCol_above_unbuilt` — anything up there would have been gated on
them); built cells of a *pending* slice hold them open by `BraidSched.opensTops`
(`Braid.lean:4400`), which is the hypothesis `htops` here. -/
theorem slice_tops_open {schematic : Finset Pos} {σ : State} {T : Finset Pos} {L : ℤ}
    (hI : Inv schematic σ) (h0 : 0 ≤ L)
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = L)
    (htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built) :
    ∀ q ∈ T, openCol σ (L + 1) q.col := by
  intro q hq
  have hqy : q.y = L := hTlev q hq
  by_cases hb : q ∈ σ.built
  · obtain ⟨h1, h2⟩ := htops q hq hb
    have h : openCol σ (q.y + 1) q.col := by
      refine ⟨by omega, ?_, ?_⟩
      · rw [show colPos q.col (q.y + 1) = q.up from rfl]; exact h1
      · rw [show colPos q.col (q.y + 1 + 1) = q.up.up from rfl]; exact h2
    rwa [hqy] at h
  · have h := openCol_above_unbuilt hI.gateSound (hTsub q hq) (by omega) hb
    rwa [hqy] at h

/-- An escape corridor slides along a slice whose columns are all open at that plane. -/
theorem escape_along {Ext : ℤ × ℤ → Prop} {σ : State} {T : Finset Pos} {y : ℤ}
    (hopen : ∀ q ∈ T, openCol σ y q.col) {a b : Pos}
    (hpath : Relation.ReflTransGen (sliceAdj T) a b)
    (h : Escape Ext σ y a.col) : Escape Ext σ y b.col := by
  induction hpath with
  | refl => exact h
  | @tail m z _ hstep ih =>
    obtain ⟨hmem, dd, hdd, rfl⟩ := hstep
    exact .step ih (colAdj_side m hdd) (hopen _ hmem)

/-- **TARGET 1, formalised.** For a pending slice `T` whose tops are open (every pending
slice of a `BraidSched` state — `opensTops` plus freshness), the leave-band flood of `T`'s
own escape rank is live: EVERY column of `T` is level-walk connected to the exterior at
plane `lvl T + 1`.  No `Atomic`, no whole-slice unbuiltness, no minimum-level hypothesis —
only `PeelSoundBlk`, `T ∈ remaining`, and `T`'s leave rank.

The corridor is `Escape`, so `Escape.walk_in` walks it inward from any exterior column at
or above the plane and `Escape.walk_out` walks it back out. -/
theorem frontier_corridor {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {L : ℤ} {d : ℕ}
    (hbuiltSub : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hI : Inv schematic σ) (h0 : 0 ≤ L)
    (hPS : PeelSoundBlk Ext schematic slices remaining σ)
    (hTr : T ∈ remaining)
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = L)
    (hconn : SliceConn T)
    (htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built)
    (hd : HasLeaveRank Ext schematic slices (L + 1) T d) :
    ∀ b ∈ T, Escape Ext σ (L + 1) b.col := by
  have hopen := slice_tops_open hI h0 hTsub hTlev htops
  obtain ⟨q, hqT, hesc⟩ :=
    peel_enter_above hbuiltSub hext h0 hopen (peelSoundBlk_leave_erased hPS hTr hTlev hd) hd.1
  exact fun b hb => escape_along hopen (hconn q hqT b hb) hesc

/-! # TARGET 2 — the last mile

From a perch at an exterior column at feet plane `lvl T + 1` the player reaches an actual
stance of a frontier block of `T` and places it.  There are exactly two dispatches:

* `T` already **begun** — some cell built, some not.  Connectivity puts an unbuilt block
  cardinally beside a built one, so the `lateral` shape fits on `T`'s own prefix and its
  stance sits AT the leave plane: Target 1's corridor plus one sidestep through the
  block's own sky box reaches it, with no descent at all.
* `T` **untouched**.  Then no lateral support of `T`'s own level can be built (same-level
  schematic neighbours are `GoodSlice.closed`-forced into `T` itself), and the shape search
  returns a ground shape, entered by `mount` off the slice's REACH band — a second corridor,
  `HasPeel` at `lvl T`, discharged by the same `PeelSoundBlk`.  A `lateral` fit on standing
  scaffold is possible in principle and is routed through the leave plane as above, so no
  scaffold-freeness hypothesis is needed.

The `gap`/`diag2` stances sit at `lvl T - 1`, TWO planes under the perch; `Maneuver` has
only one terminal drop, so they are unreachable from the leave plane and are exactly why
the reach-band corridor is needed as well.

Spelled out at the hardest fit, `diag2` at level `Y = lvl T`: its pillar cells are
`(b.side d).down` and `b.side d`, at rows `Y - 1` and `Y`, and its stance is `(b.side d).down`
— feet at `Y - 1`. The slice is untouched, so `peel_enter` opens the REACH band at plane `Y`
— rows `(Y, Y + 1)`, the slice's own footprint row and the row above it — and `porch_exists`
slides that corridor along the untouched footprint to a column beside `b`. `mount`'s `diag2`
branch then walks in at plane `Y` and spends its ONE terminal drop descending `Y → Y - 1`
onto the stance. So the higher approach corridor plus a single final descent is the whole
access argument, and the two-corridor split above is exactly the case distinction that
supplies it.
-/

/-- **The frontier of a begun slice.** A connected slice with a built cell and an unbuilt
cell has an unbuilt cell cardinally beside a built one — the lateral stance's support. -/
theorem slice_crossing {T : Finset Pos} {σ : State} (hconn : SliceConn T)
    {a : Pos} (ha : a ∈ T) (hab : a ∈ σ.built)
    {z : Pos} (hz : z ∈ T) (hzb : z ∉ σ.built) :
    ∃ b ∈ T, b ∉ σ.built ∧ ∃ dd ∈ dirs, b.side dd ∈ T ∧ b.side dd ∈ σ.built := by
  have key : ∀ w, Relation.ReflTransGen (sliceAdj T) a w → w ∉ σ.built →
      ∃ b ∈ T, b ∉ σ.built ∧ ∃ dd ∈ dirs, b.side dd ∈ T ∧ b.side dd ∈ σ.built := by
    intro w hpath
    induction hpath with
    | refl => exact fun hc => absurd hab hc
    | @tail m z' hp hstep ih =>
      intro hz'
      obtain ⟨hmemz, dd, hdd, rfl⟩ := hstep
      by_cases hmb : m ∈ σ.built
      · obtain ⟨d', hd', hinv⟩ := dirs_neg hdd
        refine ⟨m.side dd, hmemz, hz', d', hd', ?_, ?_⟩
        · rw [hinv]; exact sliceAdj_mem hp ha
        · rw [hinv]; exact hmb
      · exact ih hmb
  exact key z (hconn a ha z hz) hzb

/-- **The lateral stance, entered at the leave plane.** The support is beside the block, so
the stance `(b.side d).up` is one of the block's own sky cells — open while `b` pends — and
the sidestep off `b`'s column is a flat `Walk`. No descent, no drop, no gate condition. -/
theorem lateral_maneuver {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {b : Pos} {dd : ℤ × ℤ} {L : ℤ}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ)
    (hbs : b ∈ schematic) (hbu : b ∉ σ.built) (hby : b.y = L) (hd : dd ∈ dirs)
    (hesc : Escape Ext σ (L + 1) b.col)
    (hfeetExt : Ext σ.feet.col) (hfeetY : L + 1 ≤ σ.feet.y) :
    Maneuver Ext σ σ.feet (((Shape.lateral dd).support b).up) := by
  have hsky := hI.openSky habove b hbs hbu
  have hup : colPos (b.side dd).col (L + 1) = (b.side dd).up := by ext <;> simp [Pos.up, hby]
  have hupup : colPos (b.side dd).col (L + 1 + 1) = (b.side dd).up.up := by
    ext <;> simp [Pos.up, hby]
  have hopen : openCol σ (L + 1) (b.side dd).col := by
    refine ⟨by have := habove b hbs; omega, ?_, ?_⟩
    · rw [hup]; exact fun h => hsky _ (skyBox_side_up b hd) (Or.inr (Or.inl h))
    · rw [hupup]; exact fun h => hsky _ (skyBox_side_upUp b hd) (Or.inr (Or.inl h))
  have hw := (Escape.step hesc (colAdj_side b hd) hopen).walk_in hfeetExt hfeetY
  rw [hup] at hw
  rw [show ((Shape.lateral dd).support b).up = (b.side dd).up by simp [Shape.support]]
  exact .walk hw

/-- **The placement itself.** Everything below `L` built (the minimum-unbuilt-level fact)
discharges the block's gates and its pillar cells' gates outright, so a fitting shape whose
stance is walkable executes as one blocky `WalkRun` landing exactly `b`. -/
theorem frontier_step {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {T : Finset Pos} {b : Pos} {sh : Shape} {L : ℤ}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ)
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = L)
    (hbelow : ∀ q ∈ schematic, q.y < L → q ∈ σ.built)
    (hb : b ∈ T) (hbu : b ∉ σ.built)
    (hfit : ShapeFits schematic σ b sh)
    (hfeetY : L + 1 ≤ σ.feet.y)
    (hman : Maneuver Ext σ σ.feet ((sh.support b).up)) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧ blocky es := by
  have hbs : b ∈ schematic := hTsub b hb
  have hby : b.y = L := hTlev b hb
  have hairb : ¬ σ.solid b := by
    rintro (h | h | h)
    · have := habove b hbs; omega
    · exact hbu h
    · exact hI.scafFree b h hbs
  have hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built := by
    intro q hq hg
    have := gateBox_strictly_below hg
    exact hbelow q hq (by omega)
  have hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built := by
    intro c hc q hq hg
    have h1 := gateBox_strictly_below hg
    have h2 := Shape.cells_y_le hc
    exact hbelow q hq (by omega)
  have hdesc : (sh.support b).y < σ.feet.y := by
    have := Shape.support_y_le (sh := sh) b
    omega
  obtain ⟨es, σ', hrun, hb', hf', hs', hbl, es₀, hes, hnone⟩ :=
    hfit.placeEntryBlock habove hbs hairb hgateb hcgate hI hdesc
  exact ⟨es, σ', hes ▸ WalkRun.of_head_walk (hes ▸ hrun) hman hnone, hb', hf', hs', hbl⟩

/-- **TARGET 2, formalised.** From a perch at an exterior column at feet plane at or above
`lvl T + 1`, a pending slice `T` at the minimum unbuilt level gives up one frontier block:
the player walks in, mounts a stance, and lands the block by a blocky `WalkRun` that leaves
the scaffolds exactly as it found them and parks the feet atop the fresh block.

Both corridors are Target 1's argument at the two bands, so `PeelSoundBlk` is the only
ledger hypothesis. `hbelow` is the minimum-unbuilt-level fact; `htops` is
`BraidSched.opensTops`; `hP`/`hL` are `hrkP`/`hrkL` at `T`. -/
theorem frontier_place {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {L : ℤ} {dP dL : ℕ}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hI : Inv schematic σ) (hbuiltSub : σ.built ⊆ schematic)
    (hPS : PeelSoundBlk Ext schematic slices remaining σ)
    (hTr : T ∈ remaining)
    (hgoodT : GoodSlice schematic T) (hconnT : SliceConn T)
    (hTlev : ∀ q ∈ T, q.y = L)
    (hbelow : ∀ q ∈ schematic, q.y < L → q ∈ σ.built)
    (htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built)
    (hP : HasPeel Ext schematic slices L T dP)
    (hL : HasLeaveRank Ext schematic slices (L + 1) T dL)
    (hunb : ∃ q ∈ T, q ∉ σ.built)
    (hfeetExt : Ext σ.feet.col) (hfeetY : L + 1 ≤ σ.feet.y) :
    ∃ (b : Pos) (es : List Event) (σ' : State), b ∈ T ∧ b ∉ σ.built ∧
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧ blocky es := by
  classical
  have hTsub : ∀ q ∈ T, q ∈ schematic := hgoodT.sub
  obtain ⟨t₀, ht₀⟩ := hgoodT.nonempty
  have h0 : 0 ≤ L := by
    have := habove t₀ (hTsub t₀ ht₀)
    have := hTlev t₀ ht₀
    omega
  have hcorr := frontier_corridor hbuiltSub hext hI h0 hPS hTr hTsub hTlev hconnT htops hL
  have hgateT : ∀ p ∈ T, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built := by
    intro p hp q hq hg
    have h1 := gateBox_strictly_below hg
    have h2 := hTlev p hp
    exact hbelow q hq (by omega)
  by_cases hbeg : ∃ p ∈ T, p ∈ σ.built
  · -- BEGUN: the lateral shape rides `T`'s own built prefix, stance at the leave plane
    obtain ⟨a, ha, hab⟩ := hbeg
    obtain ⟨z, hz, hzb⟩ := hunb
    obtain ⟨b, hb, hbu, dd, hdd, hsideT, hsideb⟩ := slice_crossing hconnT ha hab hz hzb
    have hfit : ShapeFits schematic σ b (.lateral dd) :=
      ⟨hdd, Or.inr (Or.inl hsideb), by intro c hc; simp [Shape.cells] at hc⟩
    have hman := lateral_maneuver habove hI (hTsub b hb) hbu (hTlev b hb) hdd
      (hcorr b hb) hfeetExt hfeetY
    obtain ⟨es, σ', hrun, h1, h2, h3, h4⟩ :=
      frontier_step habove hI hTsub hTlev hbelow hb hbu hfit hfeetY hman
    exact ⟨b, es, σ', hb, hbu, hrun, h1, h2, h3, h4⟩
  · -- UNTOUCHED: the shape search off the seed, entered from the reach band
    push_neg at hbeg
    have hTun : ∀ q ∈ T, q ∉ σ.built := hbeg
    have hseed : ∃ b ∈ T, ∃ q, gateBox b q ∧ σ.solid q := by
      obtain ⟨b, hb, q, hgq, hor⟩ := hgoodT.seeded
      refine ⟨b, hb, q, hgq, ?_⟩
      rcases hor with h | h
      · exact Or.inl h
      · have h1 := gateBox_strictly_below hgq
        have h2 := hTlev b hb
        exact Or.inr (Or.inl (hbelow q h (by omega)))
    obtain ⟨b, hb, sh, hfit⟩ := shape_exists schematic σ T hgateT hgoodT.closed hseed
    have hbu : b ∉ σ.built := hTun b hb
    have hman : Maneuver Ext σ σ.feet ((sh.support b).up) := by
      by_cases hlat : ∃ dd, sh = Shape.lateral dd
      · obtain ⟨dd, rfl⟩ := hlat
        exact lateral_maneuver habove hI (hTsub b hb) hbu (hTlev b hb) hfit.hdir
          (hcorr b hb) hfeetExt hfeetY
      · have hground : (sh.support b).y < b.y := by
          cases sh with
          | direct => simp only [Shape.support, Pos.down_y]; omega
          | gap => simp only [Shape.support, Pos.down_y]; omega
          | lateral dd => exact absurd ⟨dd, rfl⟩ hlat
          | diag1 dd => simp only [Shape.support, Pos.down_y, Pos.side_y]; omega
          | diag2 dd => simp only [Shape.support, Pos.down_y, Pos.side_y]; omega
        obtain ⟨q, hqT, hesc⟩ :=
          peel_enter hI.gateSound hbuiltSub hext h0 hTsub hTlev hTun hP
            (peelSoundBlk_reach_erased hPS hTr hTlev hP)
        obtain ⟨n, hadjn, hescn⟩ :=
          porch_exists hI.gateSound hext h0 hTsub hTlev hTun hqT (hconnT q hqT b hb) hesc
        exact mount hI habove hfit hb hTsub hTlev hTun hground hadjn
          (hescn.walk_in hfeetExt (by omega))
    obtain ⟨es, σ', hrun, h1, h2, h3, h4⟩ :=
      frontier_step habove hI hTsub hTlev hbelow hb hbu hfit hfeetY hman
    exact ⟨b, es, σ', hb, hbu, hrun, h1, h2, h3, h4⟩

/-- **What `frontier_place` gives the menu: the `route` field.** The run it produces places
exactly `b`, parks the feet on `b.up` and returns the scaffold set it started with, which is
`PlacedRun` (`Interleave.lean:57`) on the nose — and `PlacedRun Ext schematic σ b` is the
second disjunct of `BraidConforming.route` (`Braid.lean:4886`). So at a state already perched
at an exterior column at the frontier's leave plane, one of the menu item's fifteen fields is
discharged by the frontier machinery outright, with no ledger input beyond `PeelSoundBlk`.

`braidE_step` below reaches its perch by a scaffold TOWER, so its composite run ends with
`σ'.scaf ≠ σ.scaf` as written; `braidE_step_route` closes that by breaking the tower again
(`scaf_teardown`), and the result IS a `PlacedRun` from the class's own scaffold-free state.
What separates all of this from `BraidSchedE.progress` is therefore not the route but the
rest of the item: the block named here is at the MINIMUM unbuilt level, which is exactly
where `BraidConforming.guard` and `BraidConforming.braid` refuse to be served. -/
theorem frontier_place_route {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {L : ℤ} {dP dL : ℕ}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hI : Inv schematic σ) (hbuiltSub : σ.built ⊆ schematic)
    (hPS : PeelSoundBlk Ext schematic slices remaining σ)
    (hTr : T ∈ remaining)
    (hgoodT : GoodSlice schematic T) (hconnT : SliceConn T)
    (hTlev : ∀ q ∈ T, q.y = L)
    (hbelow : ∀ q ∈ schematic, q.y < L → q ∈ σ.built)
    (htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built)
    (hP : HasPeel Ext schematic slices L T dP)
    (hL : HasLeaveRank Ext schematic slices (L + 1) T dL)
    (hunb : ∃ q ∈ T, q ∉ σ.built)
    (hfeetExt : Ext σ.feet.col) (hfeetY : L + 1 ≤ σ.feet.y) :
    ∃ b ∈ T, b ∉ σ.built ∧ PlacedRun Ext schematic σ b := by
  obtain ⟨b, es, σ', hbT, hbu, hrun, hb₁, hb₂, hb₃, hbl⟩ :=
    frontier_place habove hext hI hbuiltSub hPS hTr hgoodT hconnT hTlev hbelow htops hP hL
      hunb hfeetExt hfeetY
  exact ⟨b, hbT, hbu, es, σ', hrun, hb₁, hb₂, hb₃, hbl⟩

/-! # The hypothesis audit: one step, from `BraidSchedE` alone

Every hypothesis of `frontier_corridor` and `frontier_place` is discharged from
`BraidSchedE` plus the geometric premises `BraidSchedE.complete` already carries — nothing
else. `ParkedE` is NOT used; neither are `atop`, `escY`, `certY`, `W`, `owed`, `deliv`,
`sep`, `javaGatesInv`, `braidLe`, `certLe`, `committed` or `owedLive`.

Used from the theorem's premise list: `habove`, `hext`, `hgood`, `hconnS`, `hrkP`, `hrkL`,
`σ.scaf = ∅`.  Used from the class: `base.inv`, `base.builtSub`, `base.cover`, `base.pend`,
`base.rsub`, `base.psound`, `base.opensTops`, `base.feetOK.2.1`, `base.escape`.

The perch is `scratch_frontier_perch`'s tower, which leaves scaffold standing; that is
harmless — `frontier_place` has no scaffold-freeness hypothesis, `openCol`/`Escape` do not
see scaffolds, and a `lateral` fit landing on tower scaffold is routed through the leave
plane like any other. The standing scaffold is also not permanent: `braidE_step_route`
breaks it again after the block lands, at which point the composite run is scaffold-neutral
and is a `PlacedRun`. -/
theorem braidE_step {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ owed)
    (hne : remaining ≠ []) :
    ∃ (es : List Event) (σ' : State) (b : Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      b ∈ schematic ∧ b ∉ σ.built ∧ σ'.built = insert b σ.built := by
  classical
  obtain ⟨T, hTr, hTmin⟩ := exists_min_lvl remaining hne
  have hTs : T ∈ slices := hW.base.rsub T hTr
  have hgoodT : GoodSlice schematic T := hgood T hTs
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  -- the minimum-unbuilt-level fact, from minimality in `remaining` and `cover`
  have hbelow : ∀ q ∈ schematic, q.y < lvl T → q ∈ σ.built := by
    intro q hq hqy
    by_contra hqb
    obtain ⟨U, hU, hqU⟩ := hW.base.cover q hq hqb
    have h1 : q.y = lvl U := (hgood U (hW.base.rsub U hU)).lvl_lev q hqU
    have h2 := hTmin U hU
    omega
  obtain ⟨t₀, ht₀⟩ := hgoodT.nonempty
  have h0 : 0 ≤ lvl T := by
    have := habove t₀ (hgoodT.sub t₀ ht₀)
    have := hTlev t₀ ht₀
    omega
  -- `opensTops`, instantiated: a slice with a built cell is `Begun`
  have htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built :=
    fun p hp hpb => hW.base.opensTops T hTr ⟨p, hp, hpb⟩ p hp hpb
  obtain ⟨dP, hP⟩ := hrkP T hTs
  obtain ⟨dL, hL⟩ := hrkL T hTs
  -- the perch: relocate on the certificate, then tower to the frontier's own leave plane
  set k : ℕ := (lvl T + 1).toNat with hkdef
  have hkval : (k : ℤ) = lvl T + 1 := by rw [hkdef]; omega
  obtain ⟨es₁, c₀, S₁, hc₀, hrun₁, hbl₁⟩ :=
    scratch_frontier_perch hext hscaf hW.base hbelow k (by omega)
  set σ₁ : State := ⟨σ.built, S₁, colPos c₀ (k : ℤ)⟩ with hσ₁
  obtain ⟨b, es₂, σ₂, hbT, hbu, hrun₂, hb₂, -, -, hbl₂⟩ :=
    frontier_place (Ext := Ext) (σ := σ₁) (T := T) (L := lvl T) habove hext
      hrun₁.last_inv hW.base.builtSub hW.base.psound hTr hgoodT (hconnS T hTs) hTlev
      hbelow htops hP hL (hW.base.pend T hTr) hc₀ (by rw [hσ₁]; simp [hkval])
  exact ⟨es₁ ++ es₂, σ₂, b, hrun₁.append hrun₂, blocky_append hbl₁ hbl₂,
    hgoodT.sub b hbT, hbu, hb₂⟩

/-! # The tower comes down again

`braidE_step` was recorded above as forfeiting `PlacedRun` because its perch is a scaffold
TOWER and the composite run therefore ends with `σ'.scaf ≠ σ.scaf`. That is a fact about
the run as written, not about the physics: `Step.unscaffold` (`Rules.lean:83-85`) has NO
precondition beyond `c ∈ σ.scaf`, does not move the feet, and is `Justified` outright
(`Justified` constrains teleports only). So the tower can simply be erased after the block
lands, and the composite IS scaffold-neutral.

This is Java's own `scaffoldOnto` shape — pillar up, place, break the pillar behind you —
and the model's `Walk`/`Maneuver` vocabulary is untouched by it: the ascent is
`Event.scaffold`, which `scratch_tower` already uses, not a new movement constructor. -/

/-- Shrinking the scaffold set preserves the run invariant: `GateSound` quantifies over
solids positively and `scafFree` over the scaffolds. -/
theorem inv_scaf_mono {schematic built S S' : Finset Pos} {f : Pos}
    (hsub : S' ⊆ S) (hI : Inv schematic (⟨built, S, f⟩ : State)) :
    Inv schematic (⟨built, S', f⟩ : State) := by
  constructor
  · intro s hs q hq hg
    refine hI.gateSound s ?_ q hq hg
    rcases hs with h | h
    · exact Or.inl h
    · exact Or.inr (hsub h)
  · intro p hp
    exact hI.scafFree p (hsub hp)

/-- **Any standing scaffold comes down, feet unmoved.** One `unscaffold` event per cell:
each is a legal `Step` with no side condition, each is trivially justified, and none of
them is a slice placement, so the run is blocky. -/
theorem scaf_teardown {Ext : ℤ × ℤ → Prop} {schematic built : Finset Pos} {f : Pos} :
    ∀ S : Finset Pos, Inv schematic (⟨built, S, f⟩ : State) →
      ∃ es, WalkRun Ext schematic (Inv schematic) ⟨built, S, f⟩ es ⟨built, ∅, f⟩ ∧
        blocky es := by
  classical
  intro S
  induction S using Finset.induction_on with
  | empty => exact fun hI => ⟨[], .nil hI, blocky_nil⟩
  | @insert a S ha ih =>
    intro hI
    obtain ⟨es, hrun, hbl⟩ := ih (inv_scaf_mono (Finset.subset_insert a S) hI)
    have hstep : Step schematic (⟨built, insert a S, f⟩ : State) (.unscaffold a)
        ⟨built, (insert a S).erase a, f⟩ :=
      Step.unscaffold (Finset.mem_insert_self a S)
    rw [Finset.erase_insert ha] at hstep
    exact ⟨.unscaffold a :: es, .cons hI hstep trivial hrun,
      blocky_cons (fun _ _ => by simp) hbl⟩

/-- **`braidE_step` DOES supply `PlacedRun`.** From any state of the three-plane class with
nothing standing and work outstanding, the player relocates on the certificate, raises a
tower to the frontier's leave plane, places a frontier block, and then breaks the tower
behind him. The composite run adds exactly `b`, parks the feet on `b.up`, and returns the
scaffold set it started with — `PlacedRun Ext schematic σ b` on the nose
(`Interleave.lean:57-60`), hence the second disjunct of `BraidConforming.route`
(`Braid.lean:4857`).

So the tower is not disqualified by scaffold-neutrality. What it does NOT supply is the
rest of the menu item: the block it names is at the MINIMUM unbuilt level, and
`BraidConforming.guard` (`Braid.lean:4863`) makes every other unsuspended ready slice owe
delivery at the item's own plane `b.y + 1` — dead for any ready slice above `b.y + 2`,
since `WalkReach`'s approach is at least the slice's level, `ContB`'s anchors pin a support
at `b.y`, and `MintTouch` wants exactly `b.y + 2`. A minimum-level serve therefore fails
`guard` whenever the ready set is more than two planes tall, and `BraidConforming.braid`
(`:4846`) fails it whenever anything begun sits higher. That, and not the scaffolds, is why
this lemma is not `BraidSchedE.progress`. -/
theorem braidE_step_route {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ owed)
    (hne : remaining ≠ []) :
    ∃ b, b ∈ schematic ∧ b ∉ σ.built ∧ PlacedRun Ext schematic σ b := by
  classical
  obtain ⟨T, hTr, hTmin⟩ := exists_min_lvl remaining hne
  have hTs : T ∈ slices := hW.base.rsub T hTr
  have hgoodT : GoodSlice schematic T := hgood T hTs
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have hbelow : ∀ q ∈ schematic, q.y < lvl T → q ∈ σ.built := by
    intro q hq hqy
    by_contra hqb
    obtain ⟨U, hU, hqU⟩ := hW.base.cover q hq hqb
    have h1 : q.y = lvl U := (hgood U (hW.base.rsub U hU)).lvl_lev q hqU
    have h2 := hTmin U hU
    omega
  obtain ⟨t₀, ht₀⟩ := hgoodT.nonempty
  have h0 : 0 ≤ lvl T := by
    have := habove t₀ (hgoodT.sub t₀ ht₀)
    have := hTlev t₀ ht₀
    omega
  have htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built :=
    fun p hp hpb => hW.base.opensTops T hTr ⟨p, hp, hpb⟩ p hp hpb
  obtain ⟨dP, hP⟩ := hrkP T hTs
  obtain ⟨dL, hL⟩ := hrkL T hTs
  set k : ℕ := (lvl T + 1).toNat with hkdef
  have hkval : (k : ℤ) = lvl T + 1 := by rw [hkdef]; omega
  obtain ⟨es₁, c₀, S₁, hc₀, hrun₁, hbl₁⟩ :=
    scratch_frontier_perch hext hscaf hW.base hbelow k (by omega)
  obtain ⟨b, es₂, σ₂, hbT, hbu, hrun₂, hb₂, hf₂, hs₂, hbl₂⟩ :=
    frontier_place (Ext := Ext) (σ := ⟨σ.built, S₁, colPos c₀ (k : ℤ)⟩) (T := T)
      (L := lvl T) habove hext
      hrun₁.last_inv hW.base.builtSub hW.base.psound hTr hgoodT (hconnS T hTs) hTlev
      hbelow htops hP hL (hW.base.pend T hTr) hc₀ (by simp [hkval])
  have hσ₂ : σ₂ = (⟨insert b σ.built, S₁, b.up⟩ : State) := State.ext hb₂ hs₂ hf₂
  subst hσ₂
  obtain ⟨es₃, hrun₃, hbl₃⟩ :=
    scaf_teardown (Ext := Ext) (schematic := schematic) S₁ hrun₂.last_inv
  refine ⟨b, hgoodT.sub b hbT, hbu, es₁ ++ es₂ ++ es₃, ⟨insert b σ.built, ∅, b.up⟩,
    (hrun₁.append hrun₂).append hrun₃, rfl, rfl, hscaf.symm, ?_⟩
  exact blocky_append (blocky_append hbl₁ hbl₂) hbl₃

#print axioms scaf_teardown
#print axioms braidE_step_route

/-! # Non-vacuity

Both targets are exhibited at a genuine model of their hypotheses: the pristine state over
the computed slices (`theSlices`) of any schematic that passes the terrain check, with the
feet parked out on the canonical plain. Nothing is built, so `PeelSoundBlk` and `opensTops`
hold because nothing is `Begun`, and the ranks are theorems (`theSlices_rkP`/`_rkL`). -/

/-- **Target 1 is not vacuous**: a real state, a real slice, a real corridor. -/
theorem frontier_corridor_nonvacuous (schematic : Finset Pos) (start : Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbottom : BottomSupported schematic (theSlices schematic))
    {T : Finset Pos} (hT : T ∈ theSlices schematic) :
    ∀ b ∈ T, Escape (extOf schematic) (⟨∅, ∅, start⟩ : State) (lvl T + 1) b.col := by
  have hext : ∀ c, extOf schematic c → ∀ yy : ℤ, colPos c yy ∉ schematic :=
    fun c hc yy hmem => by rcases hc with h | h | h | h <;> · have h1 := h _ hmem; simp at h1
  have hgoodT := theSlices_good_of_bottom hbottom T hT
  obtain ⟨t₀, ht₀⟩ := hgoodT.nonempty
  obtain ⟨dL, hdL⟩ := theSlices_rkL T hT
  refine frontier_corridor (Finset.empty_subset _) hext
    ⟨by rintro s (h | h) <;> exact absurd h (Finset.notMem_empty s),
      fun p hp => absurd hp (Finset.notMem_empty p)⟩
    (by have := habove t₀ (hgoodT.sub t₀ ht₀); have := hgoodT.lvl_lev t₀ ht₀; omega)
    ?_ hT hgoodT.sub hgoodT.lvl_lev (theSlices_conn T hT)
    (fun p _ hpb => absurd hpb (Finset.notMem_empty p)) hdL
  intro W hWs hbegun
  obtain ⟨w, -, hwb⟩ := hbegun
  exact absurd hwb (Finset.notMem_empty w)

/-- **Target 2 is not vacuous**: from the plain at the minimum level's leave plane, the
pristine state really does give up a block. -/
theorem frontier_place_nonvacuous (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbottom : BottomSupported schematic (theSlices schematic))
    {T : Finset Pos} (hT : T ∈ theSlices schematic)
    (hmin : ∀ U ∈ theSlices schematic, lvl T ≤ lvl U)
    {c₀ : ℤ × ℤ} (hc₀ : extOf schematic c₀) :
    ∃ (b : Pos) (es : List Event) (σ' : State), b ∈ T ∧ b ∉ (∅ : Finset Pos) ∧
      WalkRun (extOf schematic) schematic (Inv schematic)
        ⟨∅, ∅, colPos c₀ (lvl T + 1)⟩ es σ' ∧
      σ'.built = insert b ∅ ∧ σ'.feet = b.up ∧ σ'.scaf = ∅ ∧ blocky es := by
  have hext : ∀ c, extOf schematic c → ∀ yy : ℤ, colPos c yy ∉ schematic :=
    fun c hc yy hmem => by rcases hc with h | h | h | h <;> · have h1 := h _ hmem; simp at h1
  have hgoodT := theSlices_good_of_bottom hbottom T hT
  obtain ⟨dP, hdP⟩ := theSlices_rkP T hT
  obtain ⟨dL, hdL⟩ := theSlices_rkL T hT
  obtain ⟨t₀, ht₀⟩ := hgoodT.nonempty
  refine frontier_place (Ext := extOf schematic) (T := T) (L := lvl T)
    (σ := ⟨∅, ∅, colPos c₀ (lvl T + 1)⟩)
    (remaining := theSlices schematic) habove hext
    ⟨by rintro s (h | h) <;> exact absurd h (Finset.notMem_empty s),
      fun p hp => absurd hp (Finset.notMem_empty p)⟩
    (Finset.empty_subset _) ?_ hT hgoodT (theSlices_conn T hT) hgoodT.lvl_lev ?_
    (fun p _ hpb => absurd hpb (Finset.notMem_empty p)) hdP hdL
    ⟨t₀, ht₀, Finset.notMem_empty t₀⟩ hc₀ (le_refl _)
  · intro W hWs hbegun
    obtain ⟨w, -, hwb⟩ := hbegun
    exact absurd hwb (Finset.notMem_empty w)
  · intro q hq hqy
    exfalso
    obtain ⟨U, hU, hqU⟩ := theSlices_cover q hq
    have h1 : q.y = lvl U := (theSlices_good_of_bottom hbottom U hU).lvl_lev q hqU
    have h2 := hmin U hU
    omega

#print axioms frontier_corridor
#print axioms frontier_place
#print axioms frontier_place_route
#print axioms braidE_step
#print axioms frontier_corridor_nonvacuous
#print axioms frontier_place_nonvacuous

end Builder
