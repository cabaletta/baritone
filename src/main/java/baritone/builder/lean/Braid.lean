import Interleave

/-!
# The level braid: co-open slices, interleaved block by block

`Interleave.lean` proves the per-block chooser for one open span at a time. This file
widens the proven class to the **level braid**: any number of slices at one level may be
open at once, their blocks interleaved in any order the routes allow, with fresh
same-level slices entered mid-window. The single-span prefix `X ∩ built` generalizes to
the **window** `W` — the cells placed since the current level opened — and every anchored
fact of the span class re-anchors on it: the window's tops are provably open (historic
terrain cannot seal a window cell, because anything above it would have gated on it while
it was pending), pending slices' built cells all lie inside it, the feet sit one above
it, and the fresh `+1`/`+2` unlocks ride window cells and are consumed through their seed
slice's own leave corridor at the window plane. A placement at a *new* level requires
every begun slice complete (`BraidConforming.braid`); this is what a menu of blocks from
several slices costs — the vertical braid (building over a still-open slice) is the
checker's superposition footing, outside this class.

The reservation rides along the Java way. A ring's direct-support reservation could
braid catastrophically with mid-fill begun-ness — a same-level interleave freezing a
*begun* slice, whose thaw lands the feet one below its frontier plane, where no braid
corridor re-enters it. Java never hits this because slice-atomicity makes the tower's
reserve rule ("the ring keeps a support outside the chosen slice") implicitly an
untouched-slice reserve: every pending slice is untouched. The braid states that
implicit fact as its per-block rendering — **`ReserveUntouched`**: every dangered ring
keeps an unbuilt direct support inside an untouched pending slice (or carries its own
wake). It is vacuous on span schedules, free for frontier continuations and boundary
entries, and it bars exactly the braids that would trap a reserve inside part-built
work. Under it a frozen slice is provably untouched (`begun_not_frozen`), so the whole
span-tower thaw machinery applies, and the braid's only scope hypothesis is the span
tower's own `hnogap` (gap-seeded ring wakes need the run-armed window, as ever).
-/

namespace Builder

/-- The window after placing `b`: `b` joins, and the old window survives exactly when the
placement stays at its level — at a level change the filter empties and the fresh block
opens a new window alone. -/
def windowStep (W : Finset Pos) (b : Pos) : Finset Pos :=
  insert b (W.filter (fun q => q.y = b.y))

theorem mem_windowStep_self {W : Finset Pos} {b : Pos} : b ∈ windowStep W b :=
  Finset.mem_insert_self _ _

/-- A same-level window survives a same-level placement whole. -/
theorem windowStep_of_level {W : Finset Pos} {b : Pos} {h : ℤ}
    (hW : ∀ q ∈ W, q.y + 1 = h) (hb : b.y + 1 = h) :
    windowStep W b = insert b W := by
  unfold windowStep
  congr 1
  apply Finset.filter_true_of_mem
  intro q hq
  have := hW q hq
  omega

/-- **The untouched reserve** — the braid rendering of `Conforming.reserve`. Every
dangered pending ring keeps an unbuilt direct support inside an *untouched* pending
slice, or carries its own wake. In a slice-atomic schedule every pending slice is
untouched, so this coincides with the tower's reservation there; in a braid it bars
exactly the placements that would trap a ring's reserve inside part-built work — the
configuration whose thaw the braid's corridors cannot re-enter. -/
def ReserveUntouched (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State) : Prop :=
  ∀ R ∈ remaining, DangerHold Ext schematic slices remaining R →
    (∃ bR ∈ R, ∃ cP, inPlus bR cP ∧ cP.down ∈ schematic ∧ cP.down ∉ σ.built ∧
      ∃ E ∈ remaining, cP.down ∈ E ∧ ¬ Begun σ E) ∨
    GapSeeded Ext schematic slices R

/-- The untouched reserve implies the Java reservation outright. -/
theorem ReserveUntouched.reserved {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State}
    (h : ReserveUntouched Ext schematic slices remaining σ) :
    Reserved Ext schematic slices remaining σ.built := by
  intro R hR hd
  rcases h R hR hd with ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ | hseed
  · exact Or.inl ⟨bR, hbR, cP, hplus, hcs, hsnb⟩
  · exact Or.inr hseed

/-- **A begun slice is never frozen.** A freeze puts *all* of a dangered ring's unbuilt
supports inside the frozen slice, while the untouched reserve keeps one inside an
untouched slice — disjoint from any begun one. So frozen slices are untouched, exactly
the span-tower world, and every thaw lands in `ground_of_pending` territory. -/
theorem begun_not_frozen {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos}
    (hrdisj : remaining.Pairwise (fun A B => Disjoint A B))
    (hsep : ReserveUntouched Ext schematic slices remaining σ)
    (hT : T ∈ remaining) (hbeg : Begun σ T) :
    ¬ Frozen Ext schematic slices remaining σ.built T := by
  rintro ⟨R, hRr, hRT, ⟨U₀, hU₀r, hU₀T, hdrU₀⟩, -, hall, hnseed⟩
  rcases hsep R hRr ⟨U₀, hU₀r, hdrU₀⟩ with
    ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun⟩ | hseed
  · have hsT : cP.down ∈ T := hall bR hbR cP hplus hcs hsnb
    have hET : E ≠ T := fun h => hEun (h ▸ hbeg)
    exact (Finset.disjoint_left.mp (hrdisj.forall hE hT hET) hsE) hsT
  · exact hnseed hseed

/-- **The frontier stance of a begun slice.** Any begun, still-pending slice keeps a
lateral stance on a built frontier support: `frontier_edge` on the built prefix. Its
approach is the slice's own leave plane — the begun-slice delivery form, derivable at
every true state with no carried arm at all. -/
theorem frontier_reach {schematic : Finset Pos} {σ : State} {T : Finset Pos}
    (hconn : SliceConn T) (hlev : ∀ p ∈ T, p.y = lvl T)
    (hbeg : Begun σ T) {w₀ : Pos} (hw₀ : w₀ ∈ T) (hw₀nb : w₀ ∉ σ.built) :
    WalkReach schematic σ (T \ σ.built) (lvl T + 1) := by
  obtain ⟨bA, hbAT, hbAb⟩ := hbeg
  obtain ⟨q, hqP, d, hd, hwT, hwP⟩ := frontier_edge hconn Finset.inter_subset_left
    (Finset.mem_inter.mpr ⟨hbAT, hbAb⟩) hw₀
    (fun h => hw₀nb (Finset.mem_inter.mp h).2)
  obtain ⟨hqT, hqb⟩ := Finset.mem_inter.mp hqP
  obtain ⟨d', hd', hrev⟩ := dirs_neg hd
  refine ⟨q.side d, ?_, .lateral d',
    ⟨hd', ?_, fun c hc => by simp [Shape.cells] at hc⟩,
    fun c hc => by simp [Shape.cells] at hc, ?_⟩
  · refine Finset.mem_sdiff.mpr ⟨hwT, ?_⟩
    intro h
    exact hwP (Finset.mem_inter.mpr ⟨hwT, h⟩)
  · rw [show (Shape.lateral d').support (q.side d) = (q.side d).side d' from rfl, hrev q]
    exact Or.inr (Or.inl hqb)
  · rw [show approachY (.lateral d') (q.side d) = (q.side d).y + 1 from rfl]
    have := hlev _ hwT
    omega

/-- An escape corridor survives any built growth strictly below its plane: the corridor
reads only the two body rows. This is what keeps a rider's carried corridor alive across
a whole window — every in-window placement lands one below the plane. -/
theorem escape_mono_built_below {Ext : ℤ × ℤ → Prop} {σ σ' : State} {h : ℤ} {c : ℤ × ℤ}
    (hb : ∀ p ∈ σ'.built, p ∉ σ.built → p.y < h)
    (he : Escape Ext σ h c) : Escape Ext σ' h c := by
  have hcol : ∀ c', openCol σ h c' → openCol σ' h c' := by
    intro c' hopen
    refine ⟨hopen.1, fun hm => ?_, fun hm => ?_⟩
    · by_cases hp : colPos c' h ∈ σ.built
      · exact hopen.2.1 hp
      · have := hb _ hm hp
        change h < h at this
        omega
    · by_cases hp : colPos c' (h + 1) ∈ σ.built
      · exact hopen.2.2 hp
      · have := hb _ hm hp
        change h + 1 < h at this
        omega
  induction he with
  | ext hc hopen => exact .ext hc (hcol _ hopen)
  | step _ hadj hopen ih => exact .step ih hadj (hcol _ hopen)

/-- **The continuation arm of braid delivery, corridor in hand.** A clean fitting shape
riding the window (`Cont` re-anchored), bundled with the escape corridor at the delivery
plane that reaches its stance column. The span tower re-derives this corridor at
consumption from the seed slice's live leave charge; a completed seed's charge is gone,
so the braid *carries* the corridor — born with the unlock, stable across the window. -/
def ContB (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State) (h : ℤ)
    (P R : Finset Pos) : Prop :=
  ∃ b ∈ R, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    (sh.support b ∈ P ∨ ∃ x ∈ P, ∃ d ∈ dirs, sh.support b = x.side d) ∧
    Escape Ext σ h (sh.support b).col

/-- Braid delivery of a remainder at plane `h`, anchored at window `P`: a clean fitting
stance at or below `h`, or a window rider with its corridor. -/
def DeliveredB (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State) (h : ℤ)
    (P R : Finset Pos) : Prop :=
  WalkReach schematic σ R h ∨ ContB Ext schematic σ h P R

/-- A rider survives a same-window placement: the shape's pillar cells are
non-schematic (never placed), the support stays solid, the window only grows, and the
corridor rides `Escape.mono_built_below`. -/
theorem ContB.mono_level {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ σ' : State}
    {h : ℤ} {P P' R : Finset Pos}
    (hbuilt : ∀ p ∈ σ'.built, p ∈ σ.built ∨ (p ∈ schematic ∧ p.y < h))
    (hbmono : σ.built ⊆ σ'.built) (hscaf : σ'.scaf = σ.scaf)
    (hP : P ⊆ P')
    (hc : ContB Ext schematic σ h P R) : ContB Ext schematic σ' h P' R := by
  obtain ⟨b, hb, sh, hfit, hclean, hsupp, hesc⟩ := hc
  have hscafsub : σ.scaf ⊆ σ'.scaf := by rw [hscaf]
  refine ⟨b, hb, sh, ⟨hfit.hdir, State.solid_mono hbmono hscafsub hfit.hsupp, ?_⟩,
    fun c hc' q hq hgq => hbmono (hclean c hc' q hq hgq), ?_, ?_⟩
  · intro c hc'
    have hfree := hfit.hcells c hc'
    refine ⟨?_, hfree.2⟩
    rintro (h0 | h0 | h0)
    · exact hfree.1 (Or.inl h0)
    · rcases hbuilt c h0 with h1 | h1
      · exact hfree.1 (Or.inr (Or.inl h1))
      · exact hfree.2 h1.1
    · rw [hscaf] at h0
      exact hfree.1 (Or.inr (Or.inr h0))
  · rcases hsupp with h1 | ⟨x, hx, d, hd, heq⟩
    · exact Or.inl (hP h1)
    · exact Or.inr ⟨x, hP hx, d, hd, heq⟩
  · refine escape_mono_built_below ?_ hesc
    intro p hp hnp
    rcases hbuilt p hp with h1 | h1
    · exact absurd h1 hnp
    · exact h1.2

/-- **The braid-level class invariant.** The state is the true built set with the feet
atop the last placement, which lies in the window `W` — the cells placed since the
current level opened, the multi-slice generalization of the span prefix. The ledger
fields are the span class's, unchanged. The window fields carry what the braid's
corridors need: `Wtops` (nothing sits above a window cell — the walk-atop and leave
corridors over every co-open slice), `builtInW` (a pending slice's built cells all lie
in the window: at a level change nothing is begun, so new windows start clean),
`sliceW` (a slice touching the window is wholly windowed in its built part — the
consumed seed slices of `Cont` riders), and `braidLev` (every begun pending slice sits
exactly one below the feet — the one open level). `deliv` is the span tower's delivery
disjunction with the `Cont` prefix re-anchored on the window. -/
structure BraidSched (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (σ : State) : Prop where
  inv : Inv schematic σ
  builtSub : σ.built ⊆ schematic
  scafEmpty : σ.scaf = ∅
  cover : ∀ q ∈ schematic, q ∉ σ.built → ∃ T ∈ remaining, q ∈ T
  pend : ∀ T ∈ remaining, ∃ q ∈ T, q ∉ σ.built
  rsub : ∀ U ∈ remaining, U ∈ slices
  rdisj : remaining.Pairwise (fun A B => Disjoint A B)
  full : ∀ S ∈ slices, S ∈ remaining ∨ ∀ q ∈ S, q ∈ σ.built
  psound : PeelSoundBlk Ext schematic slices remaining σ
  begunGates : ∀ T ∈ remaining, Begun σ T → Gates schematic σ.built T
  sep : ReserveUntouched Ext schematic slices remaining σ
  Wsub : W ⊆ σ.built
  Wlev : ∀ q ∈ W, q.y + 1 = σ.feet.y
  Wtops : ∀ q ∈ W, q.up ∉ σ.built ∧ q.up.up ∉ σ.built
  anchorW : ∃ b ∈ W, σ.feet = b.up
  builtInW : ∀ T ∈ remaining, ∀ p ∈ T, p ∈ σ.built → p ∈ W
  sliceW : ∀ S ∈ slices, (∃ p ∈ S, p ∈ W) → ∀ p ∈ S, p ∈ σ.built → p ∈ W
  braidLev : ∀ T ∈ remaining, Begun σ T → lvl T + 1 = σ.feet.y
  feetOK : σ.solid σ.feet.down ∧ ¬ σ.solid σ.feet ∧ ¬ σ.solid σ.feet.up
  escape : EscapeCert Ext schematic σ
  deliv : ∀ T ∈ remaining, Gates schematic σ.built T →
    DeliveredB Ext schematic σ σ.feet.y W (T \ σ.built) ∨
    Waiting schematic σ (T \ σ.built) ∨
    ((Held Ext schematic slices remaining T ∨
      Frozen Ext schematic slices remaining σ.built T) ∧
      Serviceable schematic σ (T \ σ.built))

/-- **The braid menu.** One entry per legal next block `b` of pending slice `T`, judged
at the true state — the span menu (`BlockConforming`) with the one-open-span field
replaced by the level discipline: `braid` demands every *other* begun pending slice sit
at the placement's own level, so blocks of every co-open slice conform at once and a
level change waits for the open level to finish. The anchored fields (`guard`, `cont`,
`wake`, `esc`) are judged at the placement's own post-state, with the delivery prefix
the stepped window `windowStep W b`. `sep` is the untouched-reserve rendering of the
Java reservation (it implies `Reserved` outright, `ReserveUntouched.reserved`) — with
`braid`, the two recorded narrowings that define this class. Nothing else may be
strengthened to ease a proof. -/
structure BraidConforming (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining remaining' : List (Finset Pos)) (W : Finset Pos) (σ : State)
    (T : Finset Pos) (b : Pos) : Prop where
  mem : T ∈ remaining
  block : b ∈ T
  unbuilt : b ∉ σ.built
  gates : Gates schematic σ.built T
  elig : PeelEligibleB Ext schematic slices remaining T
  post : ((T \ insert b σ.built).Nonempty ∧ remaining' = remaining) ∨
    (T \ insert b σ.built = ∅ ∧ remaining' = remaining.filter (· ≠ T))
  sep : ReserveUntouched Ext schematic slices remaining' ⟨insert b σ.built, σ.scaf, b.up⟩
  braid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C = b.y
  nf : ¬ Frozen Ext schematic slices remaining σ.built T
  route : AccessibleFrom Ext schematic σ {q | q ∈ schematic ∧ q ∉ σ.built} σ.feet b ∨
    PlacedRun Ext schematic σ b
  guard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
    ¬ Waiting schematic σ (T' \ σ.built) →
    ¬ Held Ext schematic slices remaining T' →
    ¬ Frozen Ext schematic slices remaining σ.built T' →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
      (windowStep W b) (T' \ σ.built)
  cont : ∀ w ∈ T, w ∉ σ.built → w ≠ b →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
      (windowStep W b) (T \ insert b σ.built)
  wake : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
    ¬ Waiting schematic σ (T' \ σ.built) →
    (Held Ext schematic slices remaining T' ∨
      Frozen Ext schematic slices remaining σ.built T') →
    ¬ Held Ext schematic slices remaining' T' →
    ¬ Frozen Ext schematic slices remaining' (insert b σ.built) T' →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
      (windowStep W b) (T' \ σ.built)
  esc : EscapeCert Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩

/-- The braid menu over the built set: the blocks the black-box strategy may place next.
Blocks of every co-open slice — and of fresh same-level slices — conform at once. -/
def BraidMenu (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (σ : State) (b : Pos) :
    Prop :=
  ∃ T remaining', BraidConforming Ext schematic slices remaining remaining' W σ T b

/-! ## The class step -/

/-- **The class step.** Whichever menu block the black-box strategy picks — from any
co-open slice — one placement run executes and the whole invariant is re-established
around the forced landing, the window stepped by the placed cell. The ledger and
delivery re-establishment are the span step's; the window fields ride the level
discipline: a begun pending slice pins the placement to its own level (`braid`), so a
level change only ever happens with nothing begun, and the fresh window starts clean. -/
theorem BraidSched.step {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W σ)
    (hc : BraidConforming Ext schematic slices remaining remaining' W σ T b) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧
      BraidSched Ext schematic slices remaining' (windowStep W b) σ' := by
  classical
  have hTs : T ∈ slices := hW.rsub T hc.mem
  have hbs : b ∈ schematic := (hgood T hTs).sub b hc.block
  have hby : b.y = lvl T := (hgood T hTs).lvl_lev b hc.block
  have hb0 : 0 ≤ b.y := habove b hbs
  have hbair : ¬ σ.solid b := by
    rintro (h | h | h)
    · omega
    · exact hc.unbuilt h
    · rw [hW.scafEmpty] at h
      exact absurd h (Finset.notMem_empty _)
  have hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built :=
    fun q hq hgq => hc.gates b hc.block q hq hgq
  -- the run: one placement, reached by the route
  obtain ⟨es, σ', hrun, hbuilt', hfeet', hscaf', hbl⟩ :
      ∃ (es : List Event) (σ' : State),
        WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = insert b σ.built ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧ blocky es := by
    rcases hc.route with hacc | ⟨es, σ', hrun, h1, h2, h3, h4⟩
    · exact access_place hW.inv habove hext (fun l hl => hl) hW.feetOK.1 hW.feetOK.2.1
        hW.feetOK.2.2 hbs hbair hgateb hacc
    · exact ⟨es, σ', hrun, h1, h2, h3, h4⟩
  have hσ'eq : σ' = (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
    State.ext hbuilt' hscaf' hfeet'
  subst hσ'eq
  have hbmono : σ.built ⊆ insert b σ.built := Finset.subset_insert _ _
  have hbSub' : insert b σ.built ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbs, hW.builtSub⟩
  -- the post-placement pending list, bridged to the pre list
  have hsub' : ∀ U ∈ remaining', U ∈ remaining := by
    rcases hc.post with ⟨-, rfl⟩ | ⟨-, rfl⟩
    · exact fun U hU => hU
    · exact fun U hU => (List.mem_filter.mp hU).1
  have hTpend' : T ∈ remaining' → (T \ insert b σ.built).Nonempty := by
    rcases hc.post with ⟨hne, rfl⟩ | ⟨-, rfl⟩
    · exact fun _ => hne
    · intro h
      have := (List.mem_filter.mp h).2
      simp at this
  have hmem' : ∀ U ∈ remaining, U ≠ T → U ∈ remaining' := by
    rcases hc.post with ⟨-, rfl⟩ | ⟨-, rfl⟩
    · exact fun U hU _ => hU
    · intro U hU hne
      exact List.mem_filter.mpr ⟨hU, by simpa using hne⟩
  have hTmem' : (T \ insert b σ.built).Nonempty → T ∈ remaining' := by
    rcases hc.post with ⟨-, rfl⟩ | ⟨hemp, rfl⟩
    · exact fun _ => hc.mem
    · intro h
      exact absurd (hemp ▸ h) (by simp)
  have hdisjr : ∀ U ∈ remaining, U ≠ T → Disjoint T U := by
    intro U hU hne
    exact hW.rdisj.forall hc.mem hU (fun h => hne h.symm)
  have htops := tops_air_of_unbuilt hW.inv hbs hc.unbuilt
  -- the fresh leave corridor: what the placement unlocks rides out over its own slice
  have hconnT : SliceConn T := hconnS T hTs
  have hlevT : ∀ p ∈ T, p.y = lvl T := (hgood T hTs).lvl_lev
  have hsubT : ∀ p ∈ T, p ∈ schematic := (hgood T hTs).sub
  have htopsT' : ∀ p ∈ T, p.up ∉ insert b σ.built ∧ p.up.up ∉ insert b σ.built := by
    intro p hp
    have hlevp := hlevT p hp
    have hpre : p.up ∉ σ.built ∧ p.up.up ∉ σ.built := by
      by_cases hpb : p ∈ σ.built
      · exact hW.Wtops p (hW.builtInW T hc.mem p hp hpb)
      · exact tops_air_of_unbuilt hW.inv (hsubT p hp) hpb
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact hpre.1 h
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact hpre.2 h
  have hopenT' : ∀ p ∈ T,
      openCol (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hlevT p hp)]
      exact (htopsT' p hp).1
    · rw [colPos_upup_of_lev (hlevT p hp)]
      exact (htopsT' p hp).2
  obtain ⟨dT, hdT⟩ := hrkL T hTs
  obtain ⟨cF, cF', hfl, hadjF, q₀, hq₀T, hq₀c⟩ := hdT.1
  have hET : ∀ p ∈ erasedUpTo Ext schematic slices (lvl T + 1) dT,
      p ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built := by
    intro p hp hpb
    obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hp
    have hSX : S' ≠ T := by
      rintro rfl
      obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
      have := hlevT q₂ hq₂
      omega
    rcases Finset.mem_insert.mp hpb with rfl | hpb
    · exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hc.block
    · have hch : Charges Ext schematic slices (lvl T + 1) T dT :=
        Or.inr ⟨fun q₂ hq₂ => by have := hlevT q₂ hq₂; omega, hdT⟩
      have := hW.psound S' hS's ⟨p, hpS', hpb⟩ (lvl T + 1) p' hpeel' T hc.mem
        (fun h => hSX h.symm) dT hch
      omega
  have hesc0T : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1) cF :=
    hfl.escape (by omega) hbSub' hET hext
  have hcorrT : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1)
      b.col :=
    escape_along_top hopenT' (hconnT q₀ hq₀T b hc.block)
      (.step hesc0T (by rw [hq₀c]; exact hadjF) (hopenT' q₀ hq₀T))
  have hcorrb : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
      b.col := by
    rw [show b.y + 1 = lvl T + 1 by omega]
    exact hcorrT
  have hsky := hW.inv.openSky habove b hbs hc.unbuilt
  have hcorrside : ∀ d ∈ dirs,
      Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1) (b.side d).col := by
    intro d hd
    refine .step hcorrb (colAdj_side b hd) ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (Pos.side_y b d)]
      intro h
      rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega))
      · exact hsky _ (skyBox_side_up b hd) (Or.inr (Or.inl h))
    · rw [colPos_upup_of_lev (Pos.side_y b d)]
      intro h
      rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega))
      · exact hsky _ (skyBox_side_upUp b hd) (Or.inr (Or.inl h))
  -- any begun pending slice forces the placement onto the open level
  have hsame : ∀ C ∈ remaining, Begun σ C → b.y + 1 = σ.feet.y := by
    intro C hC hbegC
    by_cases hCT : C = T
    · subst hCT
      have h1 := hW.braidLev C hC hbegC
      have h2 := (hgood C (hW.rsub C hC)).lvl_lev b hc.block
      omega
    · have h1 := hW.braidLev C hC hbegC
      have h2 := hc.braid C hC hCT hbegC
      omega
  refine ⟨es, _, hrun, hbl, rfl, ?_⟩
  refine ⟨hrun.last_inv, hbSub', hW.scafEmpty, ?_, ?_,
    fun U hU => hW.rsub U (hsub' U hU), ?_, ?_, ?_, ?_, hc.sep, ?_, ?_, ?_,
    ⟨b, mem_windowStep_self, rfl⟩, ?_, ?_, ?_, ?_, hc.esc, ?_⟩
  · -- cover
    intro q hq hqb
    have hq1 : q ∉ σ.built := fun h => hqb (Finset.mem_insert_of_mem h)
    obtain ⟨U, hU, hqU⟩ := hW.cover q hq hq1
    rcases eq_or_ne U T with rfl | hne
    · exact ⟨U, hTmem' ⟨q, Finset.mem_sdiff.mpr ⟨hqU, hqb⟩⟩, hqU⟩
    · exact ⟨U, hmem' U hU hne, hqU⟩
  · -- pend
    intro U hU'
    rcases eq_or_ne U T with rfl | hne
    · obtain ⟨q, hq⟩ := hTpend' hU'
      obtain ⟨hq1, hq2⟩ := Finset.mem_sdiff.mp hq
      exact ⟨q, hq1, hq2⟩
    · obtain ⟨q, hqU, hqnb⟩ := hW.pend U (hsub' U hU')
      have hbU : b ∉ U := Finset.disjoint_left.mp (hdisjr U (hsub' U hU') hne) hc.block
      refine ⟨q, hqU, ?_⟩
      intro h
      rcases Finset.mem_insert.mp h with rfl | h
      · exact hbU hqU
      · exact hqnb h
  · -- rdisj
    rcases hc.post with ⟨-, rfl⟩ | ⟨-, rfl⟩
    · exact hW.rdisj
    · exact hW.rdisj.sublist List.filter_sublist
  · -- full: what leaves the pending list is complete
    intro S hSs
    rcases hW.full S hSs with hrem | hfull
    · rcases hc.post with ⟨-, rfl⟩ | ⟨hemp, rfl⟩
      · exact Or.inl hrem
      · rcases eq_or_ne S T with rfl | hne
        · refine Or.inr fun q hq => ?_
          by_contra hqb
          exact absurd (Finset.mem_sdiff.mpr ⟨hq, hqb⟩)
            (by rw [hemp]; exact Finset.notMem_empty q)
        · exact Or.inl (List.mem_filter.mpr ⟨hrem, by simpa using hne⟩)
    · exact Or.inr fun q hq => Finset.mem_insert_of_mem (hfull q hq)
  · -- psound: the fresh begun slice is the choice, whose eligibility was the rule
    intro W' hWs hbeg y r hr U hU' hUW d hch
    have hU : U ∈ remaining := hsub' U hU'
    by_cases hWT : W' = T
    · subst hWT
      exact hc.elig y r hr U hU hUW d hch
    · obtain ⟨p, hpW, hpb⟩ := hbeg
      have hpre : Begun σ W' := by
        rcases Finset.mem_insert.mp hpb with rfl | h
        · exact absurd hpW (Finset.disjoint_left.mp (hdisj.forall hTs hWs
            (fun h => hWT h.symm)) hc.block)
        · exact ⟨p, hpW, h⟩
      exact hW.psound W' hWs hpre y r hr U hU hUW d hch
  · -- begun gates
    intro U hU' hbeg
    rcases eq_or_ne U T with rfl | hne
    · exact Gates.mono hbmono hc.gates
    · have hbU : b ∉ U := Finset.disjoint_left.mp (hdisjr U (hsub' U hU') hne) hc.block
      obtain ⟨p, hpU, hpb⟩ := hbeg
      have hpre : Begun σ U := by
        rcases Finset.mem_insert.mp hpb with rfl | h
        · exact absurd hpU hbU
        · exact ⟨p, hpU, h⟩
      exact Gates.mono hbmono (hW.begunGates U (hsub' U hU') hpre)
  · -- the stepped window sits in the built set
    intro q hq
    rcases Finset.mem_insert.mp hq with rfl | hq
    · exact Finset.mem_insert_self _ _
    · exact Finset.mem_insert_of_mem (hW.Wsub (Finset.mem_filter.mp hq).1)
  · -- the stepped window's level is the fresh landing's
    intro q hq
    rcases Finset.mem_insert.mp hq with rfl | hq
    · rfl
    · have := (Finset.mem_filter.mp hq).2
      change q.y + 1 = b.y + 1
      omega
  · -- nothing sits above a window cell
    intro q hq
    rcases Finset.mem_insert.mp hq with rfl | hq
    · refine ⟨fun h => ?_, fun h => ?_⟩
      · rcases Finset.mem_insert.mp h with h | h
        · exact absurd h (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact htops.1 h
      · rcases Finset.mem_insert.mp h with h | h
        · exact absurd h (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact htops.2 h
    · obtain ⟨hqW, hqy⟩ := Finset.mem_filter.mp hq
      have hpre := hW.Wtops q hqW
      refine ⟨fun h => ?_, fun h => ?_⟩
      · rcases Finset.mem_insert.mp h with h | h
        · exact absurd h (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact hpre.1 h
      · rcases Finset.mem_insert.mp h with h | h
        · exact absurd h (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact hpre.2 h
  · -- a pending slice's built cells lie in the stepped window
    intro T' hT'r p hpT' hpb
    have hT'mem : T' ∈ remaining := hsub' T' hT'r
    rcases Finset.mem_insert.mp hpb with rfl | hpb
    · exact mem_windowStep_self
    · have hpW := hW.builtInW T' hT'mem p hpT' hpb
      have h1 := hW.Wlev p hpW
      have h2 := hsame T' hT'mem ⟨p, hpT', hpb⟩
      exact Finset.mem_insert_of_mem (Finset.mem_filter.mpr ⟨hpW, by omega⟩)
  · -- a slice touching the stepped window is wholly windowed in its built part
    intro S hSs hex p hpS hpb
    obtain ⟨p₀, hp₀S, hp₀W'⟩ := hex
    rcases Finset.mem_insert.mp hpb with rfl | hpmem
    · exact mem_windowStep_self
    · rcases Finset.mem_insert.mp hp₀W' with heq | hp₀f
      · have hbS : b ∈ S := heq ▸ hp₀S
        have hST : S = T := by
          by_contra hne
          exact (Finset.disjoint_left.mp (hdisj.forall hSs hTs hne) hbS) hc.block
        have hpT : p ∈ T := hST ▸ hpS
        have hpW := hW.builtInW T hc.mem p hpT hpmem
        have h1 := hW.Wlev p hpW
        have h2 := hsame T hc.mem ⟨p, hpT, hpmem⟩
        exact Finset.mem_insert_of_mem (Finset.mem_filter.mpr ⟨hpW, by omega⟩)
      · obtain ⟨hp₀W, hp₀y⟩ := Finset.mem_filter.mp hp₀f
        have hpW := hW.sliceW S hSs ⟨p₀, hp₀S, hp₀W⟩ p hpS hpmem
        have hlevS := (hgood S hSs).level p hpS p₀ hp₀S
        exact Finset.mem_insert_of_mem (Finset.mem_filter.mpr ⟨hpW, by omega⟩)
  · -- one open level: every begun pending slice sits one below the fresh landing
    intro C hC' hbegC'
    have hCmem : C ∈ remaining := hsub' C hC'
    by_cases hCT : C = T
    · subst hCT
      change lvl C + 1 = b.y + 1
      omega
    · obtain ⟨p, hpC, hpb⟩ := hbegC'
      have hpre : Begun σ C := by
        rcases Finset.mem_insert.mp hpb with rfl | h
        · exact absurd hpC (Finset.disjoint_left.mp (hdisjr C hCmem hCT) hc.block)
        · exact ⟨p, hpC, h⟩
      have := hc.braid C hCmem hCT hpre
      change lvl C + 1 = b.y + 1
      omega
  · -- feet standability atop the fresh block
    refine ⟨?_, ?_, ?_⟩
    · show State.solid _ _
      rw [show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet.down = b from Pos.up_down b]
      exact Or.inr (Or.inl (Finset.mem_insert_self _ _))
    · rintro (h | h | h)
      · simp only [Pos.up_y] at h
        omega
      · rcases Finset.mem_insert.mp h with heq | h
        · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact htops.1 h
      · rw [hW.scafEmpty] at h
        exact absurd h (Finset.notMem_empty _)
    · rintro (h | h | h)
      · simp only [Pos.up_y] at h
        omega
      · rcases Finset.mem_insert.mp h with heq | h
        · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact htops.2 h
      · rw [hW.scafEmpty] at h
        exact absurd h (Finset.notMem_empty _)
  · -- delivery, re-established around the landing
    intro T'' hT''r hg''
    have hT''mem : T'' ∈ remaining := hsub' T'' hT''r
    by_cases hTT : T'' = T
    · -- the chooser's own slice: its continuation field, judged where it lands
      subst hTT
      obtain ⟨w, hw⟩ := hTpend' hT''r
      obtain ⟨hw1, hw2⟩ := Finset.mem_sdiff.mp hw
      have hwb : w ∉ σ.built := fun h => hw2 (Finset.mem_insert_of_mem h)
      have hwne : w ≠ b := fun h => hw2 (h ▸ Finset.mem_insert_self b σ.built)
      left
      have := hc.cont w hw1 hwb hwne
      simpa using this
    · have hbT'' : b ∉ T'' := Finset.disjoint_left.mp (hdisjr T'' hT''mem hTT) hc.block
      have hR'' : T'' \ insert b σ.built = T'' \ σ.built := sdiff_insert_of_notMem hbT''
      by_cases hgOld : Gates schematic σ.built T''
      · by_cases hWt : Waiting schematic σ (T'' \ σ.built)
        · -- suspended on a pillar blocker: evolves in band form
          have hev := waiting_evolve_walk (σ := σ)
            (σ' := ⟨insert b σ.built, σ.scaf, b.up⟩) (ST := {b}) (L := b.y) habove hW.inv
            (by change insert b σ.built = σ.built ∪ {b}
                rw [Finset.insert_eq, Finset.union_comm])
            (by intro p hp; rw [Finset.mem_singleton] at hp; rw [hp])
            (by intro p hp; rw [Finset.mem_singleton] at hp; rw [hp]; exact hbs)
            (fun p hp => hp) (fun p hp => Or.inl hp) hWt
          have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
              = T'' \ σ.built := hR''
          rw [hset]
          rcases hev with h | h | h
          · exact Or.inl (Or.inl (by simpa using h))
          · refine Or.inl (Or.inr ?_)
            obtain ⟨b', hb', sh, hfit, hclean, hsupp⟩ := h
            refine ⟨b', hb', sh, hfit, hclean, ?_, ?_⟩
            · rcases hsupp with h1 | ⟨x, hx, d, hd, heq⟩
              · rw [Finset.mem_singleton] at h1
                exact Or.inl (by rw [h1]; exact mem_windowStep_self)
              · rw [Finset.mem_singleton] at hx
                exact Or.inr ⟨b, mem_windowStep_self, d, hd, heq.trans (by rw [hx])⟩
            · rcases hsupp with h1 | ⟨x, hx, d, hd, heq⟩
              · rw [Finset.mem_singleton] at h1
                rw [h1]
                exact hcorrb
              · rw [Finset.mem_singleton] at hx
                rw [heq, hx]
                exact hcorrside d hd
          · exact Or.inr (Or.inl h)
        · by_cases hHF : Held Ext schematic slices remaining T'' ∨
              Frozen Ext schematic slices remaining σ.built T''
          · by_cases hHF' : Held Ext schematic slices remaining' T'' ∨
                Frozen Ext schematic slices remaining'
                  (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built T''
            · -- still suspended: the clean shape rides along
              have hserv : Serviceable schematic σ (T'' \ σ.built) := by
                rcases hW.deliv T'' hT''mem hgOld with hD | hWt' | hH
                · rcases hD with hR | hC
                  · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
                    exact ⟨b', hb', sh', hfit', hclean'⟩
                  · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
                    exact ⟨b', hb', sh', hfit', hclean'⟩
                · exact absurd hWt' hWt
                · exact hH.2
              right; right
              have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                  = T'' \ σ.built := hR''
              rw [hset]
              exact ⟨hHF', hserv.mono hbmono (fun p hp => hp)⟩
            · -- the placement itself unsuspends it: the wake rule covers it
              push Not at hHF'
              left
              have := hc.wake T'' hT''mem hTT hgOld hWt hHF hHF'.1 hHF'.2
              have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                  = T'' \ σ.built := hR''
              rw [hset]
              simpa using this
          · -- unlocked and unsuspended before the placement: the guard carries it
            push Not at hHF
            left
            have := hc.guard T'' hT''mem hTT hgOld hWt hHF.1 hHF.2
            have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                = T'' \ σ.built := hR''
            rw [hset]
            simpa using this
      · -- freshly unlocked: its last gate is `b` itself — the seed shape rests on it
        have huntouched : ¬ Begun σ T'' := fun h => hgOld (hW.begunGates T'' hT''mem h)
        have hex : ∃ b₂ ∈ T'', ∃ q ∈ schematic, gateBox b₂ q ∧ q ∉ σ.built := by
          simp only [Gates] at hgOld
          push Not at hgOld
          exact hgOld
        obtain ⟨b₂, hb₂, q, hq, hgb, hqnb⟩ := hex
        have hqb : q = b := by
          have h1 := hg'' b₂ hb₂ q hq hgb
          rcases Finset.mem_insert.mp h1 with h | h
          · exact h
          · exact absurd h hqnb
        subst hqb
        have hshield : ∀ c, gateBox c q →
            ¬ (⟨insert q σ.built, σ.scaf, q.up⟩ : State).solid c := by
          intro c hgc
          have hcy := gateBox_strictly_below hgc
          rintro (h | h | h)
          · omega
          · rcases Finset.mem_insert.mp h with rfl | h
            · omega
            · exact hqnb (hW.inv.gateSound c (Or.inl h) q hbs hgc)
          · rw [hW.scafEmpty] at h
            exact absurd h (Finset.notMem_empty _)
        have hgatesolid : ∀ b' ∈ T'', ∀ q' ∈ schematic, gateBox b' q' →
            (⟨insert q σ.built, σ.scaf, q.up⟩ : State).solid q' :=
          fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg'' b' hb' q' hq' hgq'))
        have hqsolid : (⟨insert q σ.built, σ.scaf, q.up⟩ : State).solid q :=
          Or.inr (Or.inl (Finset.mem_insert_self _ _))
        obtain ⟨b₃, hb₃, sh₃, hfit₃, hsupp₃⟩ :=
          shape_fresh hgatesolid (hgood T'' (hW.rsub T'' hT''mem)).closed hshield hb₂
            hqsolid hgb
        have hb₃nb : b₃ ∉ insert q σ.built := by
          intro h
          rcases Finset.mem_insert.mp h with rfl | h
          · exact hbT'' hb₃
          · exact huntouched ⟨b₃, hb₃, h⟩
        by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q' ∈ schematic, gateBox c q' →
            q' ∈ insert q σ.built
        · refine Or.inl (Or.inr ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃,
            hfit₃, hcl, Or.inl ?_, ?_⟩)
          · rw [hsupp₃]
            exact mem_windowStep_self
          · rw [hsupp₃]
            exact hcorrb
        · right; left
          push Not at hcl
          obtain ⟨c, hc', q', hq', hgq', hq'nb⟩ := hcl
          exact ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃, hfit₃, c, hc', q', hq', hgq',
            hq'nb⟩

/-! ## The menu is never empty: the co-open witnesses -/

/-- **Any begun slice continues.** At any class state, every begun pending slice keeps a
conforming next block: the route runs out through the escape certificate, in along the
slice's own leave corridor at the window plane (open mid-fill by the begun-slice
discipline), across the slice's open top to a frontier support, and places the frontier
cell from the lateral stance — no porch and no mount, because the landing *is* the
stance. This is the multi-slice heart of the braid: the witness works for every begun
slice at once, so blocks of all co-open slices sit on the menu together. -/
theorem braid_frontier {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hnogap : ∀ R ∈ slices, ¬ GapSeeded Ext schematic slices R)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W σ)
    (hT : T ∈ remaining) (hbegT : Begun σ T) :
    ∃ b remaining', BraidConforming Ext schematic slices remaining remaining' W σ T b := by
  classical
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hsubT : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hconnT : SliceConn T := hconnS T hTs
  have hgatesT : Gates schematic σ.built T := hW.begunGates T hT hbegT
  have hfy : σ.feet.y = lvl T + 1 := (hW.braidLev T hT hbegT).symm
  have h0 : 0 ≤ lvl T := by
    obtain ⟨p, hp⟩ := hgoodT.nonempty
    have h1 := habove p (hsubT p hp)
    have h2 := hlev p hp
    omega
  -- the whole top of the slice is open: built cells by the window, unbuilt by the gate
  have htopsT : ∀ p ∈ T, p.up ∉ σ.built ∧ p.up.up ∉ σ.built := by
    intro p hp
    by_cases hpb : p ∈ σ.built
    · exact hW.Wtops p (hW.builtInW T hT p hp hpb)
    · exact tops_air_of_unbuilt hW.inv (hsubT p hp) hpb
  have hopen : ∀ p ∈ T, openCol σ (lvl T + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hlev p hp)]
      exact (htopsT p hp).1
    · rw [colPos_upup_of_lev (hlev p hp)]
      exact (htopsT p hp).2
  -- the frontier edge from the built prefix
  obtain ⟨w₀, hw₀T, hw₀nb⟩ := hW.pend T hT
  obtain ⟨bA, hbAT, hbAb⟩ := hbegT
  have hbegT : Begun σ T := ⟨bA, hbAT, hbAb⟩
  obtain ⟨q, hqP, d, hd, hwX, hwP⟩ := frontier_edge hconnT Finset.inter_subset_left
    (Finset.mem_inter.mpr ⟨hbAT, hbAb⟩) hw₀T
    (fun h => hw₀nb (Finset.mem_inter.mp h).2)
  obtain ⟨hqX, hqb⟩ := Finset.mem_inter.mp hqP
  set w := q.side d with hwdef
  have hwnb : w ∉ σ.built := fun h => hwP (Finset.mem_inter.mpr ⟨hwX, h⟩)
  have hwy : w.y = lvl T := hlev w hwX
  have hwschem : w ∈ schematic := hsubT w hwX
  have hbSub' : insert w σ.built ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hwschem, hW.builtSub⟩
  -- the leave corridor at the window plane, open mid-fill by the begun-slice discipline
  obtain ⟨dX, hdX⟩ := hrkL T hTs
  obtain ⟨c, c', hfl, hadj, q₀, hq₀X, hq₀c⟩ := hdX.1
  have hEpre : ∀ p ∈ erasedUpTo Ext schematic slices (lvl T + 1) dX, p ∉ σ.built := by
    intro p hp hpb
    obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hp
    have hSX : S' ≠ T := by
      rintro rfl
      obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
      have := hlev q₂ hq₂
      omega
    have hch : Charges Ext schematic slices (lvl T + 1) T dX :=
      Or.inr ⟨fun q₂ hq₂ => by have := hlev q₂ hq₂; omega, hdX⟩
    have := hW.psound S' hS's ⟨p, hpS', hpb⟩ (lvl T + 1) p' hpeel' T hT
      (fun h => hSX h.symm) dX hch
    omega
  have hesc0 : Escape Ext σ (lvl T + 1) c := hfl.escape (by omega) hW.builtSub hEpre hext
  have hescq₀ : Escape Ext σ (lvl T + 1) q₀.col :=
    .step hesc0 (by rw [hq₀c]; exact hadj) (hopen q₀ hq₀X)
  have hescq : Escape Ext σ (lvl T + 1) q.col :=
    escape_along_top hopen (hconnT q₀ hq₀X q hqX) hescq₀
  -- the run: out through the certificate, in along the corridor, land on the support
  obtain ⟨es₁, e, hrun₁, hbl₁, hfe, hesc⟩ :=
    hW.escape.exit_run hW.inv hW.scafEmpty hW.feetOK
  have hIe : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
    ⟨hW.inv.gateSound, hW.inv.scafFree⟩
  have hesc_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) e.y e.col :=
    Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc
  have hescq_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) (lvl T + 1) q.col :=
    Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescq
  obtain ⟨c₀, hc₀, hwout⟩ := hesc_e.walk_out
  have he_eq : colPos e.col e.y = e := rfl
  have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₀ e.y)
      (colPos q.col (lvl T + 1)) :=
    hescq_e.walk_in hc₀ (by change lvl T + 1 ≤ e.y; omega)
  have hqup : colPos q.col (lvl T + 1) = q.up := colPos_up_of_lev (hlev q hqX)
  have hwalk : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) e q.up :=
    (he_eq ▸ hwout).trans (hqup ▸ hwin)
  have htel : Step schematic (⟨σ.built, σ.scaf, e⟩ : State) (.teleport q.up)
      ⟨σ.built, σ.scaf, q.up⟩ := by
    refine Step.teleport ?_ ?_ ?_ ?_
    · have hq' := hlev q hqX
      change q.up.y ≤ e.y
      simp only [Pos.up_y]
      omega
    · rintro (h | h | h)
      · have := hlev q hqX
        simp only [Pos.up_y] at h
        omega
      · exact (htopsT q hqX).1 h
      · rw [hW.scafEmpty] at h
        exact absurd h (Finset.notMem_empty _)
    · rintro (h | h | h)
      · have := hlev q hqX
        simp only [Pos.up_y] at h
        omega
      · exact (htopsT q hqX).2 h
      · rw [hW.scafEmpty] at h
        exact absurd h (Finset.notMem_empty _)
    · exact Or.inr (Or.inl (by rw [Pos.up_down]; exact hqb))
  have hI1 : Inv schematic (⟨σ.built, σ.scaf, q.up⟩ : State) := hIe.step htel
  obtain ⟨d', hd', hrev⟩ := dirs_neg hd
  have hplace : Step schematic ⟨σ.built, σ.scaf, q.up⟩ (.placeBlock w)
      ⟨insert w σ.built, σ.scaf, w.up⟩ := by
    refine Step.placeBlock hwschem ?_
      (Or.inr ⟨d', hd', by change q.up = (w.side d').up; rw [hrev q]⟩) ?_ ?_ ?_
    · rintro (h | h | h)
      · omega
      · exact hwnb h
      · rw [hW.scafEmpty] at h
        exact absurd h (Finset.notMem_empty _)
    · rw [show (⟨σ.built, σ.scaf, q.up⟩ : State).feet.down = q from Pos.up_down q]
      exact Or.inr (Or.inl hqb)
    · rintro (h | h | h)
      · have := hlev q hqX
        simp only [Pos.up_y] at h
        omega
      · exact (htopsT q hqX).2 h
      · rw [hW.scafEmpty] at h
        exact absurd h (Finset.notMem_empty _)
    · exact fun r hr hgr => hgatesT w hwX r hr hgr
  set σ' : State := ⟨insert w σ.built, σ.scaf, w.up⟩ with hσ'def
  have hrun : WalkRun Ext schematic (Inv schematic) σ
      (es₁ ++ [.teleport q.up, .placeBlock w]) σ' :=
    hrun₁.append (.cons hIe htel hwalk (.cons hI1 hplace trivial (.nil (hI1.step hplace))))
  have hbl : blocky (es₁ ++ [.teleport q.up, .placeBlock w]) :=
    blocky_append hbl₁
      (blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) blocky_nil))
  have hroute : PlacedRun Ext schematic σ w :=
    ⟨es₁ ++ [.teleport q.up, .placeBlock w], σ', hrun, rfl, rfl, rfl, hbl⟩
  -- the post-placement top, corridor, and certificate
  have htops' : ∀ p ∈ T, p.up ∉ insert w σ.built ∧ p.up.up ∉ insert w σ.built := by
    intro p hp
    have h1 := hlev p hp
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact (htopsT p hp).1 h
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact (htopsT p hp).2 h
  have hopen' : ∀ p ∈ T, openCol σ' (lvl T + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hlev p hp)]
      exact (htops' p hp).1
    · rw [colPos_upup_of_lev (hlev p hp)]
      exact (htops' p hp).2
  have hesc' : EscapeCert Ext schematic σ' := by
    have hE : ∀ p ∈ erasedUpTo Ext schematic slices (lvl T + 1) dX, p ∉ σ'.built := by
      intro p hp hpb
      rcases Finset.mem_insert.mp hpb with rfl | hpb
      · obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hp
        have hSX : S' ≠ T := by
          rintro rfl
          obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
          have := hlev q₂ hq₂
          omega
        exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hwX
      · exact hEpre p hp hpb
    have hesc0' : Escape Ext σ' (lvl T + 1) c := hfl.escape (by omega) hbSub' hE hext
    have hescq₀' : Escape Ext σ' (lvl T + 1) q₀.col :=
      .step hesc0' (by rw [hq₀c]; exact hadj) (hopen' q₀ hq₀X)
    have hescw : Escape Ext σ' (lvl T + 1) w.col :=
      escape_along_top hopen' (hconnT q₀ hq₀X w hwX) hescq₀'
    refine ⟨w.up, w.up.y, Climb.refl, le_refl _, Or.inl rfl, ?_⟩
    rw [Pos.up_col, show w.up.y = lvl T + 1 by simp only [Pos.up_y]; omega]
    exact hescw
  -- the ledger and the window bookkeeping
  have hWsub : W ⊆ windowStep W w := by
    intro q' hq'
    have := hW.Wlev q' hq'
    exact Finset.mem_insert_of_mem (Finset.mem_filter.mpr ⟨hq', by omega⟩)
  have hnfT : ¬ Frozen Ext schematic slices remaining σ.built T :=
    begun_not_frozen hW.rdisj hW.sep hT hbegT
  -- the untouched reserve survives: the holder is never the begun slice being continued
  have hsep' : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ remaining) →
      (∀ U ∈ remaining, U ≠ T → U ∈ rem') →
      ReserveUntouched Ext schematic slices rem' σ' := by
    intro rem' hsub' hmem' R hRr hd
    have hRmem : R ∈ remaining := hsub' R hRr
    have hd₀ : DangerHold Ext schematic slices remaining R := by
      obtain ⟨U, hU, hdr⟩ := hd
      exact ⟨U, hsub' U hU, hdr⟩
    rcases hW.sep R hRmem hd₀ with
      ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun⟩ | hseed
    · have hET : E ≠ T := fun h => hEun (h ▸ hbegT)
      have hwE : w ∉ E := Finset.disjoint_left.mp
        (hW.rdisj.forall hT hE (fun h => hET h.symm)) hwX
      refine Or.inl ⟨bR, hbR, cP, hplus, hcs, ?_, E, hmem' E hE hET, hsE, ?_⟩
      · intro h
        rcases Finset.mem_insert.mp h with h | h
        · exact hwE (h ▸ hsE)
        · exact hsnb h
      · rintro ⟨p, hpE, hpb⟩
        rcases Finset.mem_insert.mp hpb with rfl | hpb
        · exact hwE hpE
        · exact hEun ⟨p, hpE, hpb⟩
    · exact Or.inr hseed
  have heligT : PeelEligibleB Ext schematic slices remaining T :=
    fun y r hr U hU hne dd hch => hW.psound T hTs ⟨bA, hbAT, hbAb⟩ y r hr U hU hne dd hch
  have hbraid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C = w.y := by
    intro C hC hne hbeg
    have h1 := hW.braidLev C hC hbeg
    omega
  -- the guard: plane- and window-transport across the placement
  have hguard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w) (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hnh' hnf'
    rcases hW.deliv T' hT' hg' with hD | hWt' | hH
    · rcases hD with hR | hC
      · left
        refine WalkReach.mono (σ := σ) (σ' := σ') (L := w.y) (Finset.subset_insert _ _)
          (fun p hp => hp) hbSub' (fun p hp hnp => absurd hp hnp) ?_ ?_ hR
        · omega
        · omega
      · right
        rw [show w.y + 1 = σ.feet.y by omega]
        refine ContB.mono_level (σ := σ) (σ' := σ') ?_ (Finset.subset_insert _ _)
          rfl hWsub hC
        intro p hp
        rcases Finset.mem_insert.mp hp with rfl | hp
        · exact Or.inr ⟨hwschem, by omega⟩
        · exact Or.inl hp
    · exact absurd hWt' hnw'
    · rcases hH.1 with h | h
      · exact absurd h hnh'
      · exact absurd h hnf'
  -- the continuation: the next frontier edge, a lateral stance atop the grown prefix
  have hcont : ∀ w' ∈ T, w' ∉ σ.built → w' ≠ w →
      DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w) (T \ insert w σ.built) := by
    intro w' hw'X hw'nb hw'ne
    have hw'P : w' ∉ T ∩ insert w σ.built := by
      intro h
      rcases Finset.mem_insert.mp (Finset.mem_inter.mp h).2 with h1 | h1
      · exact hw'ne h1
      · exact hw'nb h1
    obtain ⟨q₂, hq₂P, d₂, hd₂, hq₂dX, hq₂dP⟩ := frontier_edge hconnT
      Finset.inter_subset_left
      (Finset.mem_inter.mpr ⟨hwX, Finset.mem_insert_self _ _⟩) hw'X hw'P
    obtain ⟨hq₂X, hq₂b⟩ := Finset.mem_inter.mp hq₂P
    obtain ⟨d₃, hd₃, hrev₃⟩ := dirs_neg hd₂
    left
    refine ⟨q₂.side d₂, ?_, .lateral d₃,
      ⟨hd₃, ?_, fun c₂ hc₂ => by simp [Shape.cells] at hc₂⟩,
      fun c₂ hc₂ => by simp [Shape.cells] at hc₂, ?_⟩
    · refine Finset.mem_sdiff.mpr ⟨hq₂dX, ?_⟩
      intro h
      exact hq₂dP (Finset.mem_inter.mpr ⟨hq₂dX, h⟩)
    · rw [show (Shape.lateral d₃).support (q₂.side d₂) = (q₂.side d₂).side d₃ from rfl,
        hrev₃ q₂]
      exact Or.inr (Or.inl hq₂b)
    · rw [show approachY (.lateral d₃) (q₂.side d₂) = (q₂.side d₂).y + 1 from rfl]
      have := hlev _ hq₂dX
      omega
  by_cases hfin : (T \ insert w σ.built).Nonempty
  · -- the slice stays open: nothing unsuspends, the wake is vacuous
    refine ⟨w, remaining, hT, hwX, hwnb, hgatesT, heligT, Or.inl ⟨hfin, rfl⟩,
      hsep' remaining (fun U hU => hU) (fun U hU _ => hU), hbraid, hnfT, Or.inr hroute,
      hguard, hcont, ?_, hesc'⟩
    intro T' hT' hne' hg' hnw' hHF hnh' hnf'
    exfalso
    rcases hHF with hHeld | hFr
    · exact hnh' hHeld
    · obtain ⟨R, hRr, hRT', hdrc, ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩, hall,
        hnseed⟩ := hFr
      refine hnf' ⟨R, hRr, hRT', hdrc, ⟨bR, hbR, cP, hplus, hcs, ?_, hsT'⟩, ?_, hnseed⟩
      · intro h
        rcases Finset.mem_insert.mp h with heq | h
        · exact (Finset.disjoint_left.mp (hW.rdisj.forall hT' hT hne') hsT')
            (by rw [heq]; exact hwX)
        · exact hsnb h
      · intro bR' hbR' cP' hplus' hcs' hsnb'
        exact hall bR' hbR' cP' hplus' hcs' fun h => hsnb' (Finset.mem_insert_of_mem h)
  · -- the slice completes: what the completion wakes is re-delivered on the ground
    refine ⟨w, remaining.filter (· ≠ T), hT, hwX, hwnb, hgatesT, heligT,
      Or.inr ⟨Finset.not_nonempty_iff_eq_empty.mp hfin, rfl⟩,
      hsep' _ (fun U hU => (List.mem_filter.mp hU).1)
        (fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩),
      hbraid, hnfT, Or.inr hroute, hguard, hcont, ?_, hesc'⟩
    intro T' hT' hne' hg' hnw' hHF hnh' hnf'
    have hT'un : ∀ p ∈ T', p ∉ σ.built := by
      intro p hp hpb
      rcases hHF with hHeld | hFr
      · exact (not_held_iff_elig.mpr (fun y r hr U hU hne dd hch =>
          hW.psound T' (hW.rsub T' hT') ⟨p, hp, hpb⟩ y r hr U hU hne dd hch)) hHeld
      · exact begun_not_frozen hW.rdisj hW.sep hT' ⟨p, hp, hpb⟩ hFr
    have hbT' : w ∉ T' :=
      Finset.disjoint_left.mp (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hwX
    have hT'un' : ∀ p ∈ T', p ∉ insert w σ.built := by
      intro p hp h
      rcases Finset.mem_insert.mp h with rfl | h
      · exact hbT' hp
      · exact hT'un p hp h
    have hgoodT' := hgood T' (hW.rsub T' hT')
    have hservT' : Serviceable schematic σ (T' \ σ.built) := by
      rcases hW.deliv T' hT' hg' with hD | hWt' | hH
      · rcases hD with hR | hC
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact hH.2
    have hserv' : Serviceable schematic σ' (T' \ σ.built) :=
      hservT'.mono (Finset.subset_insert _ _) (fun p hp => hp)
    have harm1 : lvl T' ≤ w.y + 1 →
        DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w) (T' \ σ.built) := by
      intro hle
      obtain ⟨b', hb', sh', hfit', hclean'⟩ := hserv'
      obtain ⟨hb'T', -⟩ := Finset.mem_sdiff.mp hb'
      have hground' := hfit'.ground_of_pending habove hbSub' hW.scafEmpty hb'T'
        hgoodT'.sub hT'un' hgoodT'.closed
      left
      refine ⟨b', hb', sh', hfit', hclean', ?_⟩
      rw [approachY_eq_of_ground hground']
      have := hgoodT'.lvl_lev b' hb'T'
      omega
    rcases hHF with hHeld | hFr
    · -- revived: the last holder was the completing slice itself
      obtain ⟨y, r, hr, U, hU, hUT', dch, hch, hrd⟩ := hHeld
      have hUeq : U = T := by
        by_contra hUX
        exact hnh' ⟨y, r, hr, U, List.mem_filter.mpr ⟨hU, by simpa using hUX⟩, hUT',
          dch, hch, hrd⟩
      subst hUeq
      obtain ⟨cc, cc', -, -, ss, hssT', -, hssy⟩ := hr.1
      have hlvlss : ss.y = lvl T' := hgoodT'.lvl_lev ss hssT'
      rcases hch with ⟨hUlev, -⟩ | ⟨hUlev, hlr⟩
      · have h1 := hUlev w hwX
        exact harm1 (by omega)
      · have h1 := hUlev w hwX
        rcases hssy with hss | hss
        · exact harm1 (by omega)
        · exfalso
          have hdangerT' : DangerHold Ext schematic slices remaining T' := by
            refine ⟨U, hT, r, dch, ?_, ?_, ?_, hrd⟩
            · rw [show lvl T' - 1 = y by omega]
              exact hr
            · intro q₂ hq₂
              have := hUlev q₂ hq₂
              omega
            · rw [show lvl T' - 1 = y by omega]
              exact hlr
          rcases ReserveUntouched.reserved hW.sep T' hT' hdangerT' with
            ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed
          · exact hsnb (hg' bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          · exact hnogap T' (hW.rsub T' hT') hseed
    · -- thawed: the completing slice was the ring's last foreign drain
      obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hFr
      have hU₀X : U₀ = T := by
        by_contra hU₀X
        refine hnf' ⟨R, ?_, hRT', ⟨U₀, List.mem_filter.mpr ⟨hU₀r, by simpa using hU₀X⟩,
          hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
        · have hRX : R ≠ T := by
            rintro rfl
            obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
            exact hsnb (hgatesT bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          exact List.mem_filter.mpr ⟨hRr, by simpa using hRX⟩
        · obtain ⟨bR, hbR, cP, hplus, hcs, -, hsT'⟩ := hgex
          exact ⟨bR, hbR, cP, hplus, hcs, hT'un' cP.down hsT', hsT'⟩
        · intro bR hbR cP hplus hcs hsnb'
          exact hall bR hbR cP hplus hcs fun h1 => hsnb' (Finset.mem_insert_of_mem h1)
      obtain ⟨rR, dR, -, hXlev₂, -, -⟩ := hU₀X ▸ hdrU₀
      have h1 := hXlev₂ w hwX
      obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩ := hgex
      have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
      have h3 : cP.down.y = lvl T' := hgoodT'.lvl_lev cP.down hsT'
      exact harm1 (by omega)

/-- **A fresh slice is entered.** An untouched, gates-complete, unsuspended pending
slice with a delivery arm is served from the state's own feet: reachable arms by the
full return maneuver — out through the escape certificate, in along the slice's own
peel corridor (open mid-fill by the begun-slice discipline), porch, mount, per-shape
entry — and window riders by their carried corridor, whose landing *is* the entry
stance. The dispatch hypothesis names the two proven modes: a mid-window entry at the
open level (the guard moves by plane- and window-transport), or a boundary entry of a
maximal-level unsuspended slice with nothing begun (the guard is rebuilt on the
ground). -/
theorem braid_entry {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hnogap : ∀ R ∈ slices, ¬ GapSeeded Ext schematic slices R)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W σ)
    (hT : T ∈ remaining)
    (hTun : ∀ p ∈ T, p ∉ σ.built)
    (hgT : Gates schematic σ.built T)
    (hnwT : ¬ Waiting schematic σ (T \ σ.built))
    (hnhT : ¬ Held Ext schematic slices remaining T)
    (hnfT : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hdisp : (lvl T + 1 = σ.feet.y ∧
        ∀ R ∈ remaining, DangerHold Ext schematic slices remaining R →
          (∃ bR ∈ R, ∃ cP, inPlus bR cP ∧ cP.down ∈ schematic ∧ cP.down ∉ σ.built ∧
            ∃ E ∈ remaining, cP.down ∈ E ∧ ¬ Begun σ E ∧ E ≠ T) ∨
          GapSeeded Ext schematic slices R) ∨
      ((∀ C ∈ remaining, C ≠ T → ¬ Begun σ C) ∧
        ∀ T' ∈ remaining, Gates schematic σ.built T' →
          ¬ Waiting schematic σ (T' \ σ.built) →
          ¬ Held Ext schematic slices remaining T' →
          ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T)) :
    ∃ b remaining', BraidConforming Ext schematic slices remaining remaining' W σ T b := by
  classical
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTsub : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hTlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hconnT : SliceConn T := hconnS T hTs
  have h0T : 0 ≤ lvl T := by
    obtain ⟨p, hp⟩ := hgoodT.nonempty
    have h1 := habove p (hTsub p hp)
    have h2 := hTlev p hp
    omega
  -- the untouched reserve keeps a holder other than the entered slice: given at the
  -- open level, and at a boundary the alternative is a pristine freeze of the witness
  have hsepT : ∀ R ∈ remaining, DangerHold Ext schematic slices remaining R →
      (∃ bR ∈ R, ∃ cP, inPlus bR cP ∧ cP.down ∈ schematic ∧ cP.down ∉ σ.built ∧
        ∃ E ∈ remaining, cP.down ∈ E ∧ ¬ Begun σ E ∧ E ≠ T) ∨
      GapSeeded Ext schematic slices R := by
    rcases hdisp with ⟨-, h⟩ | ⟨hnobeg, -⟩
    · exact h
    · intro R hRr hd
      rcases hW.sep R hRr hd with
        ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun⟩ | hs
      · by_cases hET : E = T
        · by_cases hout : ∃ bR' ∈ R, ∃ cP', inPlus bR' cP' ∧ cP'.down ∈ schematic ∧
              cP'.down ∉ σ.built ∧ cP'.down ∉ T
          · obtain ⟨bR', hbR', cP', hplus', hcs', hsnb', hnT⟩ := hout
            obtain ⟨E', hE', hsE'⟩ := hW.cover cP'.down hcs' hsnb'
            have hE'T : E' ≠ T := fun h => hnT (h ▸ hsE')
            exact Or.inl ⟨bR', hbR', cP', hplus', hcs', hsnb', E', hE', hsE',
              hnobeg E' hE' hE'T, hE'T⟩
          · exfalso
            push Not at hout
            obtain ⟨U₀, hU₀r, hdrU₀⟩ := hd
            obtain ⟨rr, dd, hp1, hU₀lev, hp3, hp4⟩ := hdrU₀
            have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
            have hsT : cP.down ∈ T := hET ▸ hsE
            have h2 := hTlev cP.down hsT
            have hU₀T : U₀ ≠ T := by
              rintro rfl
              have := hU₀lev cP.down hsT
              omega
            have hRT : R ≠ T := by
              rintro rfl
              omega
            exact hnfT ⟨R, hRr, hRT, ⟨U₀, hU₀r, hU₀T, rr, dd, hp1, hU₀lev, hp3, hp4⟩,
              ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT⟩, hout, hnogap R (hW.rsub R hRr)⟩
        · exact Or.inl ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun, hET⟩
      · exact Or.inr hs
  -- the entry block and the run placing it, from the slice's own delivery arm
  obtain ⟨b, hbT, hbnb, hroute⟩ :
      ∃ b, b ∈ T ∧ b ∉ σ.built ∧ PlacedRun Ext schematic σ b := by
    rcases hW.deliv T hT hgT with hD | hWt | hH
    · rcases hD with hR | hC
      · -- reachable: the full return maneuver, then the per-shape entry
        obtain ⟨b, hb, sh, hfit, hclean, happ⟩ := hR
        obtain ⟨hbT, hbnb⟩ := Finset.mem_sdiff.mp hb
        have hground := hfit.ground_of_pending habove hW.builtSub hW.scafEmpty hbT
          hTsub hTun hgoodT.closed
        have happ' : b.y ≤ σ.feet.y := by
          rw [approachY_eq_of_ground hground] at happ
          exact happ
        have hby : b.y = lvl T := hTlev b hbT
        obtain ⟨es₁, e, hrun₁, hbl₁, hfe, hesc⟩ :=
          hW.escape.exit_run hW.inv hW.scafEmpty hW.feetOK
        have hIe : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
          ⟨hW.inv.gateSound, hW.inv.scafFree⟩
        obtain ⟨dT, hpT⟩ := hrkP T hTs
        have hlow : ∀ S' ∈ slices, ∀ p' < dT,
            HasPeel Ext schematic slices (lvl T) S' p' → ∀ q ∈ S', q ∉ σ.built := by
          intro S' hS' p' hp' hpeel' q hq hqb
          by_cases hST : S' = T
          · subst hST
            have := HasPeel.unique hpeel' hpT
            omega
          · have := hW.psound S' hS' ⟨q, hq, hqb⟩ (lvl T) p' hpeel' T hT
              (fun h => hST h.symm) dT (Or.inl ⟨hTlev, hpT⟩)
            omega
        obtain ⟨qT, hqT, hescT⟩ := peel_access hW.inv.gateSound hW.builtSub hext h0T
          hTsub hTlev hTun hpT hlow
        obtain ⟨n, hadjn, hescn⟩ := porch_exists hW.inv.gateSound hext h0T hTsub hTlev
          hTun hqT (hconnT qT hqT b hbT) hescT
        have hesc_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) e.y e.col :=
          Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc
        have hescn_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) (lvl T) n :=
          Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescn
        obtain ⟨c₀, hc₀, hwout⟩ := hesc_e.walk_out
        have he_eq : colPos e.col e.y = e := rfl
        have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₀ e.y)
            (colPos n (lvl T)) :=
          hescn_e.walk_in hc₀ (by change lvl T ≤ e.y; omega)
        have hfit_e : ShapeFits schematic (⟨σ.built, σ.scaf, e⟩ : State) b sh :=
          ⟨hfit.hdir, hfit.hsupp, hfit.hcells⟩
        have hmountw : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) e ((sh.support b).up) :=
          mount hIe habove hfit_e hbT hTsub hTlev hTun hground hadjn
            ((he_eq ▸ hwout).trans hwin)
        have hairb : ¬ (⟨σ.built, σ.scaf, e⟩ : State).solid b := by
          rintro (h | h | h)
          · have := habove b (hTsub b hbT)
            omega
          · exact hbnb h
          · rw [hW.scafEmpty] at h
            exact absurd h (Finset.notMem_empty _)
        obtain ⟨es₂, σ₂, hrun₂, hb₂, hf₂, hs₂, hbl₂, es₀, hes, hnone⟩ :=
          hfit_e.placeEntryBlock habove (hTsub b hbT) hairb
            (fun r hr hgr => hgT b hbT r hr hgr) hclean hIe
            (by change (sh.support b).y < e.y
                omega)
        have hW₂ : WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, e⟩ es₂ σ₂ :=
          hes ▸ WalkRun.of_head_walk (hes ▸ hrun₂) hmountw hnone
        exact ⟨b, hbT, hbnb, es₁ ++ es₂, σ₂, hrun₁.append hW₂,
          hb₂, hf₂, hs₂, blocky_append hbl₁ hbl₂⟩
      · -- a window rider: its carried corridor lands on the entry stance itself
        obtain ⟨b, hb, sh, hfit, hclean, hsuppW, hescS⟩ := hC
        obtain ⟨hbT, hbnb⟩ := Finset.mem_sdiff.mp hb
        have hsy : (sh.support b).y + 1 = σ.feet.y := by
          rcases hsuppW with h1 | ⟨x, hx, dS, hdS, heq⟩
          · exact hW.Wlev _ h1
          · rw [heq, Pos.side_y]
            exact hW.Wlev x hx
        obtain ⟨es₁, e, hrun₁, hbl₁, hfe, hesc⟩ :=
          hW.escape.exit_run hW.inv hW.scafEmpty hW.feetOK
        have hIe : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
          ⟨hW.inv.gateSound, hW.inv.scafFree⟩
        have hesc_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) e.y e.col :=
          Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc
        have hescS_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) σ.feet.y
            (sh.support b).col :=
          Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescS
        obtain ⟨c₀, hc₀, hwout⟩ := hesc_e.walk_out
        have he_eq : colPos e.col e.y = e := rfl
        have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₀ e.y)
            (colPos (sh.support b).col σ.feet.y) :=
          hescS_e.walk_in hc₀ hfe
        have hstance_eq : colPos (sh.support b).col σ.feet.y = (sh.support b).up := by
          rw [← hsy]
          exact colPos_up_of_lev rfl
        have hwalk : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) e ((sh.support b).up) :=
          (he_eq ▸ hwout).trans (hstance_eq ▸ hwin)
        have hairb : ¬ (⟨σ.built, σ.scaf, e⟩ : State).solid b := by
          rintro (h | h | h)
          · have := habove b (hTsub b hbT)
            omega
          · exact hbnb h
          · rw [hW.scafEmpty] at h
            exact absurd h (Finset.notMem_empty _)
        have hfit_e : ShapeFits schematic (⟨σ.built, σ.scaf, e⟩ : State) b sh :=
          ⟨hfit.hdir, hfit.hsupp, hfit.hcells⟩
        obtain ⟨es₂, σ₂, hrun₂, hb₂, hf₂, hs₂, hbl₂, es₀, hes, hnone⟩ :=
          hfit_e.placeEntryBlock habove (hTsub b hbT) hairb
            (fun r hr hgr => hgT b hbT r hr hgr) hclean hIe
            (by change (sh.support b).y < e.y
                omega)
        have hW₂ : WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, e⟩ es₂ σ₂ :=
          hes ▸ WalkRun.of_head_walk (hes ▸ hrun₂) hwalk hnone
        exact ⟨b, hbT, hbnb, es₁ ++ es₂, σ₂, hrun₁.append hW₂,
          hb₂, hf₂, hs₂, blocky_append hbl₁ hbl₂⟩
    · exact absurd hWt hnwT
    · rcases hH.1 with h | h
      · exact absurd h hnhT
      · exact absurd h hnfT
  have hby : b.y = lvl T := hTlev b hbT
  have hbschem : b ∈ schematic := hTsub b hbT
  have hbSub' : insert b σ.built ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbschem, hW.builtSub⟩
  -- the fresh escape and corridor over the entered slice's open top
  have htopsT : ∀ p ∈ T, p.up ∉ σ.built ∧ p.up.up ∉ σ.built :=
    fun p hp => tops_air_of_unbuilt hW.inv (hTsub p hp) (hTun p hp)
  have htops' : ∀ p ∈ T, p.up ∉ insert b σ.built ∧ p.up.up ∉ insert b σ.built := by
    intro p hp
    have h1 := hTlev p hp
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact (htopsT p hp).1 h
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact (htopsT p hp).2 h
  have hopen' : ∀ p ∈ T,
      openCol (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hTlev p hp)]
      exact (htops' p hp).1
    · rw [colPos_upup_of_lev (hTlev p hp)]
      exact (htops' p hp).2
  obtain ⟨dX', hdX'⟩ := hrkL T hTs
  have hesc' : EscapeCert Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ := by
    obtain ⟨c, c', hfl, hadj, q₀, hq₀X, hq₀c⟩ := hdX'.1
    have hE : ∀ p ∈ erasedUpTo Ext schematic slices (lvl T + 1) dX',
        p ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built := by
      intro p hp
      obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hp
      have hSX : S' ≠ T := by
        rintro rfl
        obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
        have := hTlev q₂ hq₂
        omega
      intro hpb
      rcases Finset.mem_insert.mp hpb with rfl | hpb
      · exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hbT
      · have hch : Charges Ext schematic slices (lvl T + 1) T dX' :=
          Or.inr ⟨fun q₂ hq₂ => by have := hTlev q₂ hq₂; omega, hdX'⟩
        have := hW.psound S' hS's ⟨p, hpS', hpb⟩ (lvl T + 1) p' hpeel' T hT
          (fun h => hSX h.symm) dX' hch
        omega
    have hesc0 : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1) c :=
      hfl.escape (by omega) hbSub' hE hext
    have hescq₀ : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1)
        q₀.col :=
      .step hesc0 (by rw [hq₀c]; exact hadj) (hopen' q₀ hq₀X)
    have hescw : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1)
        b.col :=
      escape_along_top hopen' (hconnT q₀ hq₀X b hbT) hescq₀
    refine ⟨b.up, b.up.y, Climb.refl, le_refl _, Or.inl rfl, ?_⟩
    rw [Pos.up_col, show b.up.y = lvl T + 1 by simp only [Pos.up_y]; omega]
    exact hescw
  have heligT : PeelEligibleB Ext schematic slices remaining T :=
    not_held_iff_elig.mp hnhT
  have hbraid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C = b.y := by
    intro C hC hne hbeg
    rcases hdisp with ⟨hsame, -⟩ | ⟨hnobeg, -⟩
    · have h1 := hW.braidLev C hC hbeg
      omega
    · exact absurd hbeg (hnobeg C hC hne)
  -- the untouched reserve survives the entry: the holder is never the entered slice
  have hsep' : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ remaining) →
      (∀ U ∈ remaining, U ≠ T → U ∈ rem') →
      ReserveUntouched Ext schematic slices rem' ⟨insert b σ.built, σ.scaf, b.up⟩ := by
    intro rem' hsub' hmem' R hRr hd
    have hRmem : R ∈ remaining := hsub' R hRr
    have hd₀ : DangerHold Ext schematic slices remaining R := by
      obtain ⟨U, hU, hdr⟩ := hd
      exact ⟨U, hsub' U hU, hdr⟩
    rcases hsepT R hRmem hd₀ with
      ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun, hET⟩ | hseed
    · have hbE : b ∉ E := Finset.disjoint_left.mp
        (hW.rdisj.forall hT hE (fun h => hET h.symm)) hbT
      refine Or.inl ⟨bR, hbR, cP, hplus, hcs, ?_, E, hmem' E hE hET, hsE, ?_⟩
      · intro h
        rcases Finset.mem_insert.mp h with h | h
        · exact hbE (h ▸ hsE)
        · exact hsnb h
      · rintro ⟨p, hpE, hpb⟩
        rcases Finset.mem_insert.mp hpb with rfl | hpb
        · exact hbE hpE
        · exact hEun ⟨p, hpE, hpb⟩
    · exact Or.inr hseed
  -- the guard: transport at the open level, or the ground rebuild at a boundary
  have hguard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (windowStep W b) (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hnh' hnf'
    rcases hdisp with ⟨hsame, -⟩ | ⟨hnobeg, hmax⟩
    · rcases hW.deliv T' hT' hg' with hD | hWt' | hH
      · rcases hD with hR | hC
        · left
          refine WalkReach.mono (σ := σ)
            (σ' := ⟨insert b σ.built, σ.scaf, b.up⟩) (L := b.y)
            (Finset.subset_insert _ _) (fun p hp => hp) hbSub'
            (fun p hp hnp => absurd hp hnp) ?_ ?_ hR
          · omega
          · omega
        · right
          rw [show b.y + 1 = σ.feet.y by omega]
          refine ContB.mono_level (σ := σ)
            (σ' := ⟨insert b σ.built, σ.scaf, b.up⟩) ?_ (Finset.subset_insert _ _)
            rfl ?_ hC
          · intro p hp
            rcases Finset.mem_insert.mp hp with rfl | hp
            · exact Or.inr ⟨hbschem, by omega⟩
            · exact Or.inl hp
          · intro q' hq'
            have := hW.Wlev q' hq'
            exact Finset.mem_insert_of_mem (Finset.mem_filter.mpr ⟨hq', by omega⟩)
      · exact absurd hWt' hnw'
      · rcases hH.1 with h | h
        · exact absurd h hnh'
        · exact absurd h hnf'
    · -- boundary: every protected slice keeps a ground stance under the landing
      have hservT' : Serviceable schematic σ (T' \ σ.built) := by
        rcases hW.deliv T' hT' hg' with hD | hWt' | hH
        · rcases hD with hR | hC
          · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
            exact ⟨b', hb', sh', hfit', hclean'⟩
          · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
            exact ⟨b', hb', sh', hfit', hclean'⟩
        · exact absurd hWt' hnw'
        · exact hH.2
      obtain ⟨b', hb', sh', hfit', hclean'⟩ :=
        hservT'.mono (σ' := ⟨insert b σ.built, σ.scaf, b.up⟩)
          (Finset.subset_insert b σ.built) (fun p hp => hp)
      obtain ⟨hb'T', -⟩ := Finset.mem_sdiff.mp hb'
      have hT'un' : ∀ p ∈ T', p ∉ insert b σ.built := by
        intro p hp h
        rcases Finset.mem_insert.mp h with rfl | h
        · exact Finset.disjoint_left.mp (hW.rdisj.forall hT' hT hne') hp hbT
        · exact hnobeg T' hT' hne' ⟨p, hp, h⟩
      have hground' := hfit'.ground_of_pending habove hbSub' hW.scafEmpty hb'T'
        (hgood T' (hW.rsub T' hT')).sub hT'un'
        (hgood T' (hW.rsub T' hT')).closed
      left
      refine ⟨b', hb', sh', hfit', hclean', ?_⟩
      rw [approachY_eq_of_ground hground']
      have h1 := (hgood T' (hW.rsub T' hT')).lvl_lev b' hb'T'
      have h2 := hmax T' hT' hg' hnw' hnh' hnf'
      omega
  -- the continuation: the next frontier edge, a lateral stance beside the entry
  have hcont : ∀ w' ∈ T, w' ∉ σ.built → w' ≠ b →
      DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (windowStep W b) (T \ insert b σ.built) := by
    intro w' hw'X hw'nb hw'ne
    have hw'P : w' ∉ T ∩ insert b σ.built := by
      intro h
      rcases Finset.mem_insert.mp (Finset.mem_inter.mp h).2 with h1 | h1
      · exact hw'ne h1
      · exact hw'nb h1
    obtain ⟨q₂, hq₂P, d₂, hd₂, hq₂dX, hq₂dP⟩ := frontier_edge hconnT
      Finset.inter_subset_left
      (Finset.mem_inter.mpr ⟨hbT, Finset.mem_insert_self _ _⟩) hw'X hw'P
    obtain ⟨hq₂X, hq₂b⟩ := Finset.mem_inter.mp hq₂P
    obtain ⟨d₃, hd₃, hrev₃⟩ := dirs_neg hd₂
    left
    refine ⟨q₂.side d₂, ?_, .lateral d₃,
      ⟨hd₃, ?_, fun c₂ hc₂ => by simp [Shape.cells] at hc₂⟩,
      fun c₂ hc₂ => by simp [Shape.cells] at hc₂, ?_⟩
    · refine Finset.mem_sdiff.mpr ⟨hq₂dX, ?_⟩
      intro h
      exact hq₂dP (Finset.mem_inter.mpr ⟨hq₂dX, h⟩)
    · rw [show (Shape.lateral d₃).support (q₂.side d₂) = (q₂.side d₂).side d₃ from rfl,
        hrev₃ q₂]
      exact Or.inr (Or.inl hq₂b)
    · rw [show approachY (.lateral d₃) (q₂.side d₂) = (q₂.side d₂).y + 1 from rfl]
      have := hTlev _ hq₂dX
      omega
  by_cases hfin : (T \ insert b σ.built).Nonempty
  · refine ⟨b, remaining, hT, hbT, hbnb, hgT, heligT, Or.inl ⟨hfin, rfl⟩,
      hsep' remaining (fun U hU => hU) (fun U hU _ => hU), hbraid, hnfT, Or.inr hroute,
      hguard, hcont, ?_, hesc'⟩
    intro T' hT' hne' hg' hnw' hHF hnh' hnf'
    exfalso
    rcases hHF with hHeld | hFr
    · exact hnh' hHeld
    · obtain ⟨R, hRr, hRT', hdrc, ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩, hall,
        hnseed⟩ := hFr
      refine hnf' ⟨R, hRr, hRT', hdrc, ⟨bR, hbR, cP, hplus, hcs, ?_, hsT'⟩, ?_, hnseed⟩
      · intro h
        rcases Finset.mem_insert.mp h with heq | h
        · exact (Finset.disjoint_left.mp (hW.rdisj.forall hT' hT hne') hsT')
            (by rw [heq]; exact hbT)
        · exact hsnb h
      · intro bR' hbR' cP' hplus' hcs' hsnb'
        exact hall bR' hbR' cP' hplus' hcs' fun h => hsnb' (Finset.mem_insert_of_mem h)
  · refine ⟨b, remaining.filter (· ≠ T), hT, hbT, hbnb, hgT, heligT,
      Or.inr ⟨Finset.not_nonempty_iff_eq_empty.mp hfin, rfl⟩,
      hsep' _ (fun U hU => (List.mem_filter.mp hU).1)
        (fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩),
      hbraid, hnfT, Or.inr hroute, hguard, hcont, ?_, hesc'⟩
    intro T' hT' hne' hg' hnw' hHF hnh' hnf'
    have hT'un : ∀ p ∈ T', p ∉ σ.built := by
      intro p hp hpb
      rcases hHF with hHeld | hFr
      · exact (not_held_iff_elig.mpr (fun y r hr U hU hne dd hch =>
          hW.psound T' (hW.rsub T' hT') ⟨p, hp, hpb⟩ y r hr U hU hne dd hch)) hHeld
      · exact begun_not_frozen hW.rdisj hW.sep hT' ⟨p, hp, hpb⟩ hFr
    have hbT' : b ∉ T' :=
      Finset.disjoint_left.mp (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hbT
    have hT'un' : ∀ p ∈ T', p ∉ insert b σ.built := by
      intro p hp h
      rcases Finset.mem_insert.mp h with rfl | h
      · exact hbT' hp
      · exact hT'un p hp h
    have hgoodT' := hgood T' (hW.rsub T' hT')
    have hservT' : Serviceable schematic σ (T' \ σ.built) := by
      rcases hW.deliv T' hT' hg' with hD | hWt' | hH
      · rcases hD with hR | hC
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact hH.2
    have hserv' : Serviceable schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T' \ σ.built) :=
      hservT'.mono (Finset.subset_insert _ _) (fun p hp => hp)
    have harm1 : lvl T' ≤ b.y + 1 →
        DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
          (windowStep W b) (T' \ σ.built) := by
      intro hle
      obtain ⟨b', hb', sh', hfit', hclean'⟩ := hserv'
      obtain ⟨hb'T', -⟩ := Finset.mem_sdiff.mp hb'
      have hground' := hfit'.ground_of_pending habove hbSub' hW.scafEmpty hb'T'
        hgoodT'.sub hT'un' hgoodT'.closed
      left
      refine ⟨b', hb', sh', hfit', hclean', ?_⟩
      rw [approachY_eq_of_ground hground']
      have := hgoodT'.lvl_lev b' hb'T'
      omega
    rcases hHF with hHeld | hFr
    · -- revived: the last holder was the entered singleton itself
      obtain ⟨y, r, hr, U, hU, hUT', dch, hch, hrd⟩ := hHeld
      have hUeq : U = T := by
        by_contra hUX
        exact hnh' ⟨y, r, hr, U, List.mem_filter.mpr ⟨hU, by simpa using hUX⟩, hUT',
          dch, hch, hrd⟩
      subst hUeq
      obtain ⟨cc, cc', -, -, ss, hssT', -, hssy⟩ := hr.1
      have hlvlss : ss.y = lvl T' := hgoodT'.lvl_lev ss hssT'
      rcases hch with ⟨hUlev, -⟩ | ⟨hUlev, hlr⟩
      · have h1 := hUlev b hbT
        exact harm1 (by omega)
      · have h1 := hUlev b hbT
        rcases hssy with hss | hss
        · exact harm1 (by omega)
        · exfalso
          have hdangerT' : DangerHold Ext schematic slices remaining T' := by
            refine ⟨U, hT, r, dch, ?_, ?_, ?_, hrd⟩
            · rw [show lvl T' - 1 = y by omega]
              exact hr
            · intro q₂ hq₂
              have := hUlev q₂ hq₂
              omega
            · rw [show lvl T' - 1 = y by omega]
              exact hlr
          rcases ReserveUntouched.reserved hW.sep T' hT' hdangerT' with
            ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed
          · exact hsnb (hg' bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          · exact hnogap T' (hW.rsub T' hT') hseed
    · -- thawed: the entered singleton was the ring's last foreign drain
      obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hFr
      have hU₀X : U₀ = T := by
        by_contra hU₀X
        refine hnf' ⟨R, ?_, hRT', ⟨U₀, List.mem_filter.mpr ⟨hU₀r, by simpa using hU₀X⟩,
          hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
        · have hRX : R ≠ T := by
            rintro rfl
            obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
            exact hsnb (hgT bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          exact List.mem_filter.mpr ⟨hRr, by simpa using hRX⟩
        · obtain ⟨bR, hbR, cP, hplus, hcs, -, hsT'⟩ := hgex
          exact ⟨bR, hbR, cP, hplus, hcs, hT'un' cP.down hsT', hsT'⟩
        · intro bR hbR cP hplus hcs hsnb'
          exact hall bR hbR cP hplus hcs fun h1 => hsnb' (Finset.mem_insert_of_mem h1)
      obtain ⟨rR, dR, -, hXlev₂, -, -⟩ := hU₀X ▸ hdrU₀
      have h1 := hXlev₂ b hbT
      obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩ := hgex
      have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
      have h3 : cP.down.y = lvl T' := hgoodT'.lvl_lev cP.down hsT'
      exact harm1 (by omega)

/-- **Progress: the braid menu is never empty.** In any braid-level class state with
pending work, some conforming block is on the menu — and while any slices are co-open,
*every* begun slice's frontier is on it at once (`braid_frontier` needs nothing but
begun-ness). At a boundary, the maximal-level unsuspended slice's entry serves, exactly
as in the span tower. -/
theorem BraidSched.progress {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hnogap : ∀ R ∈ slices, ¬ GapSeeded Ext schematic slices R)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W σ)
    (hne : remaining ≠ []) :
    ∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' W σ T b := by
  classical
  by_cases hbeg : ∃ T ∈ remaining, Begun σ T
  · obtain ⟨T, hT, hbegT⟩ := hbeg
    obtain ⟨b, remaining', hc⟩ :=
      braid_frontier habove hext hgood hconnS hdisj hnogap hrkL hW hT hbegT
    exact ⟨T, b, remaining', hc⟩
  · push Not at hbeg
    obtain ⟨M, hM, hgM, heligM, hnwM, hminM⟩ := min_level_unsuspended hne
      (fun S hS => (hgood S (hW.rsub S hS)).nonempty)
      (fun S hS => (hgood S (hW.rsub S hS)).lvl_lev)
      hW.cover (fun S hS => hrkP S (hW.rsub S hS))
    obtain ⟨T, hTr, hTA, hTmax⟩ := exists_max_measure
      (P := fun S => Gates schematic σ.built S ∧ ¬ Waiting schematic σ (S \ σ.built) ∧
        ¬ Held Ext schematic slices remaining S ∧
        ¬ Frozen Ext schematic slices remaining σ.built S)
      (fun S => (lvl S - lvl M).toNat) remaining
      ⟨M, hM, hgM,
        (fun hw => by
          obtain ⟨b0, hb0, hrest⟩ := hw
          exact hnwM ⟨b0, (Finset.mem_sdiff.mp hb0).1, hrest⟩),
        not_held_iff_elig.mpr heligM, bottom_thaw hgood hW.rsub hM hminM⟩
    obtain ⟨hgT, hnwT, hnhT, hnfT⟩ := hTA
    obtain ⟨b, remaining', hc⟩ := braid_entry habove hext hgood hconnS hdisj hnogap
      hrkP hrkL hW hTr (fun p hp hpb => hbeg T hTr ⟨p, hp, hpb⟩) hgT hnwT hnhT hnfT
      (Or.inr ⟨fun C hC _ hb => hbeg C hC hb, by
        intro T' hT' hg' hnw' hnh' hnf'
        have h1 := hTmax T' hT' ⟨hg', hnw', hnh', hnf'⟩
        have h2 := hminM T' hT'
        have h3 := hminM T hTr
        omega⟩)
    exact ⟨T, b, remaining', hc⟩

/-- **Completion, block by block, for the whole braid class.** From any braid-level
class state, however the black-box strategy chooses among the menu blocks — across all
co-open slices — the physically executed, walk-justified run finishes the schematic.
The induction is on the unbuilt-cell count: every step is one block, the window stepped
alongside. -/
theorem BraidSched.complete {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hnogap : ∀ R ∈ slices, ¬ GapSeeded Ext schematic slices R)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (W : Finset Pos) (σ : State),
      (schematic \ σ.built).card ≤ n →
      BraidSched Ext schematic slices remaining W σ →
      ∃ es σ', WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = schematic ∧ blocky es := by
  intro n
  induction n with
  | zero =>
    intro remaining W σ hlen hW
    have hall : schematic ⊆ σ.built := by
      intro q hq
      by_contra hqb
      have h1 := Finset.card_pos.mpr ⟨q, Finset.mem_sdiff.mpr ⟨hq, hqb⟩⟩
      omega
    exact ⟨[], σ, .nil hW.inv, Finset.Subset.antisymm hW.builtSub hall, blocky_nil⟩
  | succ n ih =>
    intro remaining W σ hlen hW
    by_cases hne : remaining = []
    · subst hne
      have hall : schematic ⊆ σ.built := by
        intro q hq
        by_contra hqb
        obtain ⟨U, hU, -⟩ := hW.cover q hq hqb
        cases hU
      exact ⟨[], σ, .nil hW.inv, Finset.Subset.antisymm hW.builtSub hall, blocky_nil⟩
    · obtain ⟨T, b, remaining', hc⟩ := BraidSched.progress habove hext hgood hconnS
        hdisj hnogap hrkP hrkL hW hne
      obtain ⟨es₁, σ₁, hrun₁, hbl₁, hbuilt₁, hW₁⟩ :=
        BraidSched.step habove hext hgood hconnS hdisj hrkL hW hc
      have hbs : b ∈ schematic := (hgood T (hW.rsub T hc.mem)).sub b hc.block
      have hlen₁ : (schematic \ σ₁.built).card ≤ n := by
        have hmem : b ∈ schematic \ σ.built := Finset.mem_sdiff.mpr ⟨hbs, hc.unbuilt⟩
        have hsd : schematic \ σ₁.built = (schematic \ σ.built).erase b := by
          rw [hbuilt₁]
          ext x
          simp only [Finset.mem_sdiff, Finset.mem_erase, Finset.mem_insert, not_or]
          tauto
        rw [hsd, Finset.card_erase_of_mem hmem]
        have := Finset.card_pos.mpr ⟨b, hmem⟩
        omega
      obtain ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩ := ih remaining' (windowStep W b) σ₁ hlen₁ hW₁
      exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, blocky_append hbl₁ hbl₂⟩

/-- **The first block, from the exterior start.** The pristine minimal-level witness of
the span tower, landing in the braid class: the window opens as the single placed entry,
every other unlocked slice is ground-served beneath the landing or seeds on the fresh
block with the fresh leave corridor carried, and the escape certificate runs down the
served slice's own leave corridor. -/
theorem BraidSched.init {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {start : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hnogap : ∀ R ∈ slices, ¬ GapSeeded Ext schematic slices R)
    (hcovS : ∀ q ∈ schematic, ∃ S ∈ slices, q ∈ S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hne : slices ≠ [])
    (hstart : Ext start.col)
    (hhigh : ∀ S ∈ slices, lvl S + 1 ≤ start.y) :
    ∃ (remaining' : List (Finset Pos)) (W : Finset Pos)
      (es : List Event) (σ₁ : State),
      WalkRun Ext schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ₁ ∧ blocky es ∧
      BraidSched Ext schematic slices remaining' W σ₁ := by
  classical
  set σ₀ : State := ⟨∅, ∅, start⟩ with hσ₀def
  have hun₀ : ∀ (q : Pos), q ∉ σ₀.built := fun q hq => absurd hq (Finset.notMem_empty q)
  have hGS₀ : GateSound schematic σ₀ := by
    rintro s (h | h) <;> exact absurd h (Finset.notMem_empty s)
  have hI₀ : Inv schematic σ₀ :=
    ⟨hGS₀, fun p hp => absurd hp (Finset.notMem_empty p)⟩
  have hbsub₀ : σ₀.built ⊆ schematic := fun q hq => absurd hq (Finset.notMem_empty q)
  -- the pristine witness: minimal-level, gates-complete, unheld, unfrozen
  obtain ⟨T, hTs, hgT, heligT, hnwT, hminT⟩ := min_level_unsuspended (σ := σ₀) hne
    (fun S hS => (hgood S hS).nonempty) (fun S hS => (hgood S hS).lvl_lev)
    (fun q hq _ => hcovS q hq) hrkP
  have hnhT : ¬ Held Ext schematic slices slices T := not_held_iff_elig.mpr heligT
  have hgoodT := hgood T hTs
  have hTsub : ∀ q ∈ T, q ∈ schematic := hgoodT.sub
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have hconnT : SliceConn T := hconnS T hTs
  have h0T : 0 ≤ lvl T := by
    obtain ⟨w, hw⟩ := hgoodT.nonempty
    have h1 := habove w (hTsub w hw)
    have h2 := hTlev w hw
    omega
  have hnogateT : ∀ b ∈ T, ∀ q ∈ schematic, ¬ gateBox b q := fun b hb q hq hgb =>
    absurd (hgT b hb q hq hgb) (Finset.notMem_empty _)
  obtain ⟨hlvlT, bT, hbT, sh, hfit, hclean, happT, hsuppT⟩ :=
    ground_shape habove hbsub₀ rfl hgoodT hnogateT
  have hbTy : bT.y = lvl T := hTlev bT hbT
  -- the walk in: exterior descent to the slice's reach corridor, porch, mount
  obtain ⟨dT, hpT⟩ := hrkP T hTs
  obtain ⟨qT, hqT, hescT⟩ := peel_access hGS₀ hbsub₀ hext h0T hTsub hTlev
    (fun q _ => hun₀ q) hpT (fun S' _ p' _ _ q _ => hun₀ q)
  obtain ⟨n, hadjn, hescn⟩ := porch_exists hGS₀ hext h0T hTsub hTlev
    (fun q _ => hun₀ q) hqT (hconnT qT hqT bT hbT) hescT
  have hwalkin : Walk Ext σ₀ start (colPos n (lvl T)) :=
    hescn.walk_in hstart (by have := hhigh T hTs; omega)
  have hmountw : Walk Ext σ₀ σ₀.feet ((sh.support bT).up) :=
    mount hI₀ habove hfit hbT hTsub hTlev (fun q _ => hun₀ q) (by omega) hadjn hwalkin
  have hairT : ¬ σ₀.solid bT := by
    rintro (h | h | h)
    · have := habove bT (hTsub bT hbT)
      omega
    · exact hun₀ bT h
    · exact absurd h (Finset.notMem_empty _)
  obtain ⟨es₂, σ₁, hrun₂, hb₁, hf₁, hs₁, hbl₂, es₀, hes, hnone⟩ :=
    hfit.placeEntryBlock habove (hTsub bT hbT) hairT
      (fun r hr hgr => hgT bT hbT r hr hgr) hclean hI₀
      (by change (sh.support bT).y < start.y
          have := hhigh T hTs
          omega)
  have hrun : WalkRun Ext schematic (Inv schematic) σ₀ es₂ σ₁ :=
    hes ▸ WalkRun.of_head_walk (hes ▸ hrun₂) hmountw hnone
  have hσ₁eq : σ₁ = (⟨insert bT ∅, ∅, bT.up⟩ : State) := by
    refine State.ext ?_ ?_ ?_
    · rw [hb₁]
    · rw [hs₁]
    · rw [hf₁]
  subst hσ₁eq
  have hbschem : bT ∈ schematic := hTsub bT hbT
  have hb0 : 0 ≤ bT.y := habove bT hbschem
  have hbSub₁ : insert bT (∅ : Finset Pos) ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbschem, Finset.empty_subset _⟩
  have hbegun₁ : ∀ U ∈ slices, Begun (⟨insert bT ∅, ∅, bT.up⟩ : State) U → U = T := by
    intro U hU hbeg
    obtain ⟨p, hpU, hpb⟩ := hbeg
    rcases Finset.mem_insert.mp hpb with rfl | h
    · by_contra hne'
      exact Finset.disjoint_left.mp (hdisj.forall hU hTs hne') hpU hbT
    · exact absurd h (Finset.notMem_empty _)
  -- the untouched reserve at the first landing: a holder outside the served slice
  -- exists, or the served slice was frozen pristine — refuted at the minimum level
  have hnfT₀ : ¬ Frozen Ext schematic slices slices σ₀.built T :=
    bottom_thaw hgood (fun S hS => hS) hTs hminT
  have hsepI : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ slices) →
      (∀ U ∈ slices, U ≠ T → U ∈ rem') →
      ReserveUntouched Ext schematic slices rem' ⟨insert bT ∅, ∅, bT.up⟩ := by
    intro rem' hsub' hmem' R hRr hd
    have hRs : R ∈ slices := hsub' R hRr
    by_cases hout : ∃ bR' ∈ R, ∃ cP', inPlus bR' cP' ∧ cP'.down ∈ schematic ∧
        cP'.down ∉ (insert bT (∅ : Finset Pos)) ∧ cP'.down ∉ T
    · obtain ⟨bR', hbR', cP', hplus', hcs', hsnb', hnT⟩ := hout
      obtain ⟨E', hE', hsE'⟩ := hcovS cP'.down hcs'
      have hE'T : E' ≠ T := fun h => hnT (h ▸ hsE')
      refine Or.inl ⟨bR', hbR', cP', hplus', hcs', hsnb', E', hmem' E' hE' hE'T,
        hsE', ?_⟩
      intro hbeg
      exact hE'T (hbegun₁ E' hE' hbeg)
    · exfalso
      push Not at hout
      obtain ⟨U₀, hU₀r, hdrU₀⟩ := hd
      have hU₀s : U₀ ∈ slices := hsub' U₀ hU₀r
      obtain ⟨rr, dd, hp1, hU₀lev, hp3, hp4⟩ := hdrU₀
      by_cases hall : ∃ b' ∈ R, ∃ c, inPlus b' c ∧ c.down ∈ schematic
      · obtain ⟨b', hb', c, hplus, hcs⟩ := hall
        have hcT : c.down ∈ T := by
          by_cases hcb : c.down = bT
          · rw [hcb]
            exact hbT
          · refine hout b' hb' c hplus hcs ?_
            intro h
            rcases Finset.mem_insert.mp h with h | h
            · exact hcb h
            · exact absurd h (Finset.notMem_empty _)
        have hsy := reserved_below hb' (hgood R hRs).lvl_lev hplus
        have h2 := hTlev c.down hcT
        have hU₀T : U₀ ≠ T := by
          rintro rfl
          have := hU₀lev c.down hcT
          omega
        have hRT : R ≠ T := by
          rintro rfl
          omega
        refine hnfT₀ ⟨R, hRs, hRT, ⟨U₀, hU₀s, hU₀T, rr, dd, hp1, hU₀lev, hp3, hp4⟩,
          ⟨b', hb', c, hplus, hcs, hun₀ _, hcT⟩, ?_, hnogap R hRs⟩
        intro bR' hbR' cP' hplus' hcs' _
        by_cases hcb : cP'.down = bT
        · rw [hcb]
          exact hbT
        · refine hout bR' hbR' cP' hplus' hcs' ?_
          intro h
          rcases Finset.mem_insert.mp h with h | h
          · exact hcb h
          · exact absurd h (Finset.notMem_empty _)
      · push Not at hall
        refine hnogap R hRs (no_direct_support_seeded (hgood R hRs) (hconnS R hRs)
          hRs ?_ hp1 hall)
        obtain ⟨u, hu⟩ := (hgood U₀ hU₀s).nonempty
        have h1 := hU₀lev u hu
        have h2 := habove u ((hgood U₀ hU₀s).sub u hu)
        omega
  -- the fresh leave corridor to the placed entry, and its side columns
  have htopsI : ∀ p ∈ T, p.up ∉ insert bT (∅ : Finset Pos) ∧
      p.up.up ∉ insert bT (∅ : Finset Pos) := by
    intro p hp
    have h1 := hTlev p hp
    constructor
    · intro h
      rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact absurd h (Finset.notMem_empty _)
    · intro h
      rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact absurd h (Finset.notMem_empty _)
  have hopenI : ∀ p ∈ T,
      openCol (⟨insert bT ∅, ∅, bT.up⟩ : State) (lvl T + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hTlev p hp)]
      exact (htopsI p hp).1
    · rw [colPos_upup_of_lev (hTlev p hp)]
      exact (htopsI p hp).2
  obtain ⟨dL, hdL⟩ := hrkL T hTs
  obtain ⟨cL, cL', hflL, hadjL, q₀L, hq₀L, hq₀cL⟩ := hdL.1
  have hEI : ∀ p ∈ erasedUpTo Ext schematic slices (lvl T + 1) dL,
      p ∉ (⟨insert bT ∅, ∅, bT.up⟩ : State).built := by
    intro p hp h
    obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hp
    have hSX : S' ≠ T := by
      rintro rfl
      obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
      have := hTlev q₂ hq₂
      omega
    rcases Finset.mem_insert.mp h with rfl | h
    · exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hbT
    · exact absurd h (Finset.notMem_empty _)
  have hesc0I : Escape Ext (⟨insert bT ∅, ∅, bT.up⟩ : State) (lvl T + 1) cL :=
    hflL.escape (by omega) hbSub₁ hEI hext
  have hcorrTI : Escape Ext (⟨insert bT ∅, ∅, bT.up⟩ : State) (lvl T + 1) bT.col :=
    escape_along_top hopenI (hconnT q₀L hq₀L bT hbT)
      (.step hesc0I (by rw [hq₀cL]; exact hadjL) (hopenI q₀L hq₀L))
  have hcorrbI : Escape Ext (⟨insert bT ∅, ∅, bT.up⟩ : State) (bT.y + 1) bT.col := by
    rw [show bT.y + 1 = lvl T + 1 by omega]
    exact hcorrTI
  have hcorrsideI : ∀ d ∈ dirs,
      Escape Ext (⟨insert bT ∅, ∅, bT.up⟩ : State) (bT.y + 1) (bT.side d).col := by
    intro d hd
    refine .step hcorrbI (colAdj_side bT hd) ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (Pos.side_y bT d)]
      intro h
      rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega))
      · exact absurd h (Finset.notMem_empty _)
    · rw [colPos_upup_of_lev (Pos.side_y bT d)]
      intro h
      rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega))
      · exact absurd h (Finset.notMem_empty _)
  -- delivery of every other unlocked slice, upgraded with the carried corridor
  have hdelivOther : ∀ T' ∈ slices, T' ≠ T →
      Gates schematic (⟨insert bT ∅, ∅, bT.up⟩ : State).built T' →
      DeliveredB Ext schematic ⟨insert bT ∅, ∅, bT.up⟩
        ((⟨insert bT ∅, ∅, bT.up⟩ : State).feet.y) (insert bT ∅)
        (T' \ (⟨insert bT ∅, ∅, bT.up⟩ : State).built) ∨
      Waiting schematic ⟨insert bT ∅, ∅, bT.up⟩
        (T' \ (⟨insert bT ∅, ∅, bT.up⟩ : State).built) := by
    intro T' hT's hT'ne hg''
    rcases init_deliv habove hgood hdisj hTs hbT hbschem h0T hbTy T' hT's hT'ne hg''
      with h | h
    · rcases h with hR | hC
      · exact Or.inl (Or.inl hR)
      · obtain ⟨b₃, hb₃, sh₃, hfit₃, hclean₃, hsupp₃⟩ := hC
        refine Or.inl (Or.inr ⟨b₃, hb₃, sh₃, hfit₃, hclean₃, ?_, ?_⟩)
        · rcases hsupp₃ with h1 | ⟨x, hx, d, hd, heq⟩
          · have hx1 : sh₃.support b₃ = bT := by
              have h2 := (Finset.mem_inter.mp h1).2
              rcases Finset.mem_insert.mp h2 with h3 | h3
              · exact h3
              · exact absurd h3 (Finset.notMem_empty _)
            exact Or.inl (by rw [hx1]; exact Finset.mem_insert_self _ _)
          · have hx1 : x = bT := by
              have h2 := (Finset.mem_inter.mp hx).2
              rcases Finset.mem_insert.mp h2 with h3 | h3
              · exact h3
              · exact absurd h3 (Finset.notMem_empty _)
            exact Or.inr ⟨bT, Finset.mem_insert_self _ _, d, hd,
              heq.trans (by rw [hx1])⟩
        · rcases hsupp₃ with h1 | ⟨x, hx, d, hd, heq⟩
          · have hx1 : sh₃.support b₃ = bT := by
              have h2 := (Finset.mem_inter.mp h1).2
              rcases Finset.mem_insert.mp h2 with h3 | h3
              · exact h3
              · exact absurd h3 (Finset.notMem_empty _)
            rw [hx1]
            exact hcorrbI
          · have hx1 : x = bT := by
              have h2 := (Finset.mem_inter.mp hx).2
              rcases Finset.mem_insert.mp h2 with h3 | h3
              · exact h3
              · exact absurd h3 (Finset.notMem_empty _)
            rw [heq, hx1]
            exact hcorrsideI d hd
    · exact Or.inr h
  by_cases hfin : (T \ insert bT (∅ : Finset Pos)).Nonempty
  case neg =>
    -- the entry completed a singleton slice
    refine ⟨slices.filter (· ≠ T), insert bT ∅, es₂, _, hrun, hbl₂, ?_⟩
    have hTsingle : ∀ p ∈ T, p = bT := by
      intro p hp
      by_contra hpne
      refine hfin ⟨p, Finset.mem_sdiff.mpr ⟨hp, ?_⟩⟩
      intro h
      rcases Finset.mem_insert.mp h with h | h
      · exact hpne h
      · exact absurd h (Finset.notMem_empty _)
    refine ⟨hrun.last_inv, hbSub₁, rfl, ?_, ?_, fun U hU => (List.mem_filter.mp hU).1,
      hdisj.sublist List.filter_sublist, ?_, ?_, ?_,
      hsepI _ (fun U hU => (List.mem_filter.mp hU).1)
        (fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩),
      fun q hq => hq, ?_, ?_,
      ⟨bT, Finset.mem_insert_self _ _, rfl⟩, fun T' hT' p hp hpb => hpb,
      fun S hS hex p hpS hpb => hpb, ?_, ?_, ?_, ?_⟩
    · -- cover
      intro q hq hqb
      obtain ⟨S, hSs, hqS⟩ := hcovS q hq
      have hST : S ≠ T := by
        rintro rfl
        exact hqb (by rw [hTsingle q hqS]; exact Finset.mem_insert_self _ _)
      exact ⟨S, List.mem_filter.mpr ⟨hSs, by simpa using hST⟩, hqS⟩
    · -- pend
      intro U hU'
      obtain ⟨hU, hUT⟩ := List.mem_filter.mp hU'
      have hUT' : U ≠ T := by simpa using hUT
      obtain ⟨p, hp⟩ := (hgood U hU).nonempty
      refine ⟨p, hp, ?_⟩
      intro h
      rcases Finset.mem_insert.mp h with rfl | h
      · exact Finset.disjoint_left.mp (hdisj.forall hU hTs hUT') hp hbT
      · exact absurd h (Finset.notMem_empty _)
    · -- full
      intro S hSs
      rcases eq_or_ne S T with rfl | hne'
      · refine Or.inr fun q hq => ?_
        rw [hTsingle q hq]
        exact Finset.mem_insert_self _ _
      · exact Or.inl (List.mem_filter.mpr ⟨hSs, by simpa using hne'⟩)
    · -- psound
      intro W' hWs hbeg y r hr U hU' hUW dd hch
      have hWT := hbegun₁ W' hWs hbeg
      subst hWT
      exact heligT y r hr U (List.mem_filter.mp hU').1 hUW dd hch
    · -- begun gates
      intro U hU' hbeg
      have := hbegun₁ U ((List.mem_filter.mp hU').1) hbeg
      subst this
      exact absurd hU' (by
        intro h
        have := (List.mem_filter.mp h).2
        simp at this)
    · -- window level
      intro q hq
      rcases Finset.mem_insert.mp hq with rfl | hq
      · rfl
      · exact absurd hq (Finset.notMem_empty _)
    · -- window tops
      intro q hq
      rcases Finset.mem_insert.mp hq with rfl | hq
      · exact htopsI _ hbT
      · exact absurd hq (Finset.notMem_empty _)
    · -- one open level: the completed singleton is out of the pending list
      intro U hU' hbeg
      have := hbegun₁ U ((List.mem_filter.mp hU').1) hbeg
      subst this
      exact absurd hU' (by
        intro h
        have := (List.mem_filter.mp h).2
        simp at this)
    · -- feet standability atop the fresh block
      refine ⟨?_, ?_, ?_⟩
      · rw [show (⟨insert bT ∅, ∅, bT.up⟩ : State).feet.down = bT from Pos.up_down bT]
        exact Or.inr (Or.inl (Finset.mem_insert_self _ _))
      · rintro (h | h | h)
        · simp only [Pos.up_y] at h
          omega
        · rcases Finset.mem_insert.mp h with heq | h
          · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
          · exact absurd h (Finset.notMem_empty _)
        · exact absurd h (Finset.notMem_empty _)
      · rintro (h | h | h)
        · simp only [Pos.up_y] at h
          omega
        · rcases Finset.mem_insert.mp h with heq | h
          · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
          · exact absurd h (Finset.notMem_empty _)
        · exact absurd h (Finset.notMem_empty _)
    · -- the escape: the slice's own leave corridor
      exact init_escape hext hdisj hTs hTlev hconnT hbT hbschem h0T (hrkL T hTs)
    · -- delivery at the landing
      intro T' hT'r hg''
      have hT'ne : T' ≠ T := by
        have := (List.mem_filter.mp hT'r).2
        simpa using this
      rcases hdelivOther T' ((List.mem_filter.mp hT'r).1) hT'ne hg'' with h | h
      · exact Or.inl h
      · exact Or.inr (Or.inl h)
  case pos =>
    refine ⟨slices, insert bT ∅, es₂, _, hrun, hbl₂, ?_⟩
    refine ⟨hrun.last_inv, hbSub₁, rfl, ?_, ?_, fun U hU => hU, hdisj, fun S hS =>
      Or.inl hS, ?_, ?_, hsepI slices (fun U hU => hU) (fun U hU _ => hU),
      fun q hq => hq, ?_, ?_,
      ⟨bT, Finset.mem_insert_self _ _, rfl⟩, fun T' hT' p hp hpb => hpb,
      fun S hS hex p hpS hpb => hpb, ?_, ?_, ?_, ?_⟩
    · -- cover
      intro q hq hqb
      exact hcovS q hq
    · -- pend
      intro U hU
      rcases eq_or_ne U T with rfl | hne'
      · obtain ⟨p, hp⟩ := hfin
        obtain ⟨hp1, hp2⟩ := Finset.mem_sdiff.mp hp
        exact ⟨p, hp1, hp2⟩
      · obtain ⟨p, hp⟩ := (hgood U hU).nonempty
        refine ⟨p, hp, ?_⟩
        intro h
        rcases Finset.mem_insert.mp h with rfl | h
        · exact Finset.disjoint_left.mp (hdisj.forall hU hTs hne') hp hbT
        · exact absurd h (Finset.notMem_empty _)
    · -- psound
      intro W' hWs hbeg y r hr U hU hUW dd hch
      have hWT := hbegun₁ W' hWs hbeg
      subst hWT
      exact heligT y r hr U hU hUW dd hch
    · -- begun gates
      intro U hU hbeg
      have := hbegun₁ U hU hbeg
      subst this
      exact Gates.mono (Finset.empty_subset _) hgT
    · -- window level
      intro q hq
      rcases Finset.mem_insert.mp hq with rfl | hq
      · rfl
      · exact absurd hq (Finset.notMem_empty _)
    · -- window tops
      intro q hq
      rcases Finset.mem_insert.mp hq with rfl | hq
      · exact htopsI _ hbT
      · exact absurd hq (Finset.notMem_empty _)
    · -- one open level
      intro U hU hbeg
      have := hbegun₁ U hU hbeg
      subst this
      change lvl U + 1 = bT.y + 1
      omega
    · -- feet standability atop the fresh block
      refine ⟨?_, ?_, ?_⟩
      · rw [show (⟨insert bT ∅, ∅, bT.up⟩ : State).feet.down = bT from Pos.up_down bT]
        exact Or.inr (Or.inl (Finset.mem_insert_self _ _))
      · rintro (h | h | h)
        · simp only [Pos.up_y] at h
          omega
        · rcases Finset.mem_insert.mp h with heq | h
          · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
          · exact absurd h (Finset.notMem_empty _)
        · exact absurd h (Finset.notMem_empty _)
      · rintro (h | h | h)
        · simp only [Pos.up_y] at h
          omega
        · rcases Finset.mem_insert.mp h with heq | h
          · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
          · exact absurd h (Finset.notMem_empty _)
        · exact absurd h (Finset.notMem_empty _)
    · -- the escape
      exact init_escape hext hdisj hTs hTlev hconnT hbT hbschem h0T (hrkL T hTs)
    · -- delivery at the landing
      intro T' hT'r hg''
      by_cases hTT : T' = T
      · subst hTT
        obtain ⟨p, hp⟩ := hfin
        obtain ⟨hp1, hp2⟩ := Finset.mem_sdiff.mp hp
        obtain ⟨q₂, hq₂P, d₂, hd₂, hq₂dX, hq₂dP⟩ := frontier_edge hconnT
          Finset.inter_subset_left
          (Finset.mem_inter.mpr ⟨hbT, Finset.mem_insert_self _ _⟩) hp1
          (fun h => hp2 (Finset.mem_inter.mp h).2)
        obtain ⟨hq₂X, hq₂b⟩ := Finset.mem_inter.mp hq₂P
        obtain ⟨d₃, hd₃, hrev₃⟩ := dirs_neg hd₂
        left
        left
        refine ⟨q₂.side d₂, ?_, .lateral d₃,
          ⟨hd₃, ?_, fun c hc => by simp [Shape.cells] at hc⟩,
          fun c hc => by simp [Shape.cells] at hc, ?_⟩
        · refine Finset.mem_sdiff.mpr ⟨hq₂dX, ?_⟩
          intro h
          exact hq₂dP (Finset.mem_inter.mpr ⟨hq₂dX, h⟩)
        · rw [show (Shape.lateral d₃).support (q₂.side d₂) = (q₂.side d₂).side d₃
              from rfl, hrev₃ q₂]
          exact Or.inr (Or.inl hq₂b)
        · rw [show approachY (.lateral d₃) (q₂.side d₂) = (q₂.side d₂).y + 1 from rfl]
          have h1 := hTlev _ hq₂dX
          simp only [Pos.up_y]
          omega
      · rcases hdelivOther T' hT'r hTT hg'' with h | h
        · exact Or.inl h
        · exact Or.inr (Or.inl h)

end Builder
