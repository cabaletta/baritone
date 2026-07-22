import Progress

/-!
# The per-block chooser: interleaving across slices

The walk tower schedules whole slices: `WalkSched` states are slice-atomic, the black box
picks a `Conforming` slice, and `executeBlocks` places it block by block within one span.
This file lifts the *choice* to blocks. A `BlockSched` state is any true mid-fill state —
several slices may be begun at once — and the menu (`BlockConforming`) offers individual
blocks: the entry of a conforming untouched slice or any accessible next block of a begun
one, arbitrarily interleaved. Each menu step is one `placeBlock`, reached by an
`AccessibleFrom` route from the state's own feet (`access_place`), and lands atop the
fresh block.

The state carries no slice-atomicity and no departure fiction. Its ledger is the
conformance checker's per-block recheck, stated order-free: whole-slice gates, body
eligibility against the current pending list, the reservation as a built-set fact, and
`PeelSoundBlk` — every *begun* slice placed its first block while eligible, so its band
peels floor every other pending charge. That last fact is what keeps every pending
slice's static flood corridors open at every true state: a shallower slice that had begun
would contradict the eligibility that admitted it, so the unbuilt-shallower hypotheses of
`peel_enter`/`peel_access` are derivable mid-fill, with no `Atomic` anywhere.

Movement is anchored, never transported. The menu's guard is `Conforming.preempt` at
block granularity: judged at the placement's own post-state (feet atop the fresh block),
every other unlocked, unsuspended pending slice keeps a stance at or below the landing
plane or stays accessible from the forced perch, and the state retains an escape
certificate (`EscapeCert` — the model twin of the Java planner's maintained
`escapeStance`/`escapeY`, verified per placement by the conformance movement pass). The
class invariant is then re-established by identity at every step; nothing fragile is
carried across placements.
-/

namespace Builder

/-- Slice `T` has begun: some cell of it is built. Begun-and-pending slices are the open
spans of the interleaving; a state may hold any number of them at once. -/
def Begun (σ : State) (T : Finset Pos) : Prop := ∃ q ∈ T, q ∈ σ.built

/-- **The begun-slice ledger discipline** — `PeelSoundB` at block granularity. Every
slice with any built cell placed that cell while body-eligible, so its band peels sit at
or above every *other* pending charge. This is the conformance checker's per-block
eligibility recheck as an order-free fact of the state, and it is the load-bearing
corridor guarantee of the mid-fill world: a slice of strictly lower peel than a pending
charge cannot have begun, so it is wholly unbuilt and the charge's static flood corridor
is open in the live state. -/
def PeelSoundBlk (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State) : Prop :=
  ∀ W ∈ slices, Begun σ W →
    ∀ y r, HasPeel Ext schematic slices y W r →
      ∀ U ∈ remaining, U ≠ W → ∀ d, Charges Ext schematic slices y U d → d ≤ r

/-- A finished run placing exactly `w`, in hand: from the current state some blocky,
walk-justified run adds `w` alone and parks the player atop it. This is `Ripe` at block
granularity — the entry form the head-band wake constructs, where the walk-in runs
*below* the block's approach band and no `AccessibleFrom` arm speaks it. -/
def PlacedRun (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State) (w : Pos) : Prop :=
  ∃ (es : List Event) (σ' : State),
    WalkRun Ext schematic (Inv schematic) σ es σ' ∧
    σ'.built = insert w σ.built ∧ σ'.feet = w.up ∧ σ'.scaf = σ.scaf ∧ blocky es

/-- **Delivery of a remainder at plane `h`, anchored at prefix `P`** — the unsuspended
arms, bundled: a clean fitting stance at or below `h` (`WalkReach` — fully robust to
schematic growth and to the plane never dropping, `WalkReach.mono`), or a shape riding
the anchor slice's built prefix (`Cont` — the fresh `+1`/`+2` unlocks, entered from atop
the prefix, the one form whose approach may sit above the landing plane). Both arms are
plane- or prefix-anchored, so a single placement transports them; nothing fragile is
ever parked here. The woken ring's gap seed is the `WalkReach` arm too — its approach is
the ring's own level, at or below any conforming landing. -/
def Delivered (schematic : Finset Pos) (σ : State) (h : ℤ) (P R : Finset Pos) : Prop :=
  WalkReach schematic σ R h ∨ Cont schematic σ P R

/-- **The escape certificate** — the one piece of maintained history the built world
cannot reconstruct, the model twin of the Java planner's `escapeStance`/`escapeY`. From
the state's feet a climb reaches an exit stance whose corridor is flood-open to the
exterior at the stance's own plane or one above — the raised at-feet jump, `escapeY =
stance.y + 1`, carrying exactly what its execution by a transient feet scaffold
requires (a non-schematic, gate-clean feet cell with jump headroom), mirroring
`AccessibleFrom`'s raised arm. The corridor plane is at or above the feet; every return
maneuver a menu step needs departs through this exit (`EscapeCert.exit_run`). -/
def EscapeCert (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State) : Prop :=
  ∃ e ep, Climb σ σ.feet e ∧ σ.feet.y ≤ ep ∧
    (ep = e.y ∨ (ep = e.y + 1 ∧ e ∉ schematic ∧ ¬ σ.solid e.up.up ∧
      ∀ q ∈ schematic, gateBox e q → q ∈ σ.built)) ∧
    Escape Ext σ ep e.col

/-- **The certificate's exit, executed.** A certificate yields a blocky run to an exit
whose feet plane carries the escape corridor: the climb alone for the flat form, and
for the raised at-feet jump a transient scaffold hop — placed at the exit stance under
the certificate's own side conditions and removed at once, feet retained, since the
corridors are scaffold-blind (`openCol` reads the built set alone). The landing state
keeps the built set and the scaffolds; only the feet move. -/
theorem EscapeCert.exit_run {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    (hI : Inv schematic σ) (hscaf : σ.scaf = ∅)
    (hfeet : σ.solid σ.feet.down ∧ ¬ σ.solid σ.feet ∧ ¬ σ.solid σ.feet.up)
    (hcert : EscapeCert Ext schematic σ) :
    ∃ (es : List Event) (ex : Pos),
      WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, ex⟩ ∧ blocky es ∧
      σ.feet.y ≤ ex.y ∧ Escape Ext σ ex.y ex.col := by
  obtain ⟨e, ep, hclimb, hfe, hform, hesc⟩ := hcert
  obtain ⟨es₁, hrun₁, hbl₁⟩ := climb_run (Ext := Ext) hI hclimb
  have hstance : σ.solid e.down ∧ ¬ σ.solid e ∧ ¬ σ.solid e.up := by
    rcases hclimb.endpoint with rfl | hOK
    · exact hfeet
    · exact hOK
  rcases hform with rfl | ⟨hep, hesch, hhead2, hgate⟩
  · exact ⟨es₁, e, hrun₁, hbl₁, hfe, hesc⟩
  · subst hep
    have hIe : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
      ⟨hI.gateSound, hI.scafFree⟩
    have hstep1 : Step schematic (⟨σ.built, σ.scaf, e⟩ : State) .scaffold
        ⟨σ.built, insert e σ.scaf, e.up⟩ :=
      Step.scaffold hstance.2.1 hesch hstance.1 hstance.2.2 hhead2 hgate
    have hIs : Inv schematic (⟨σ.built, insert e σ.scaf, e.up⟩ : State) := hIe.step hstep1
    have herase : (insert e σ.scaf).erase e = σ.scaf := by
      rw [hscaf]
      exact Finset.erase_insert (Finset.notMem_empty e)
    have hstep2 : Step schematic (⟨σ.built, insert e σ.scaf, e.up⟩ : State)
        (.unscaffold e) ⟨σ.built, σ.scaf, e.up⟩ := by
      have h := Step.unscaffold (schematic := schematic)
        (σ := ⟨σ.built, insert e σ.scaf, e.up⟩) (Finset.mem_insert_self e σ.scaf)
      rw [herase] at h
      exact h
    have hrun₂ : WalkRun Ext schematic (Inv schematic) (⟨σ.built, σ.scaf, e⟩ : State)
        [.scaffold, .unscaffold e] ⟨σ.built, σ.scaf, e.up⟩ :=
      .cons hIe hstep1 trivial (.cons hIs hstep2 trivial
        (.nil ⟨hI.gateSound, hI.scafFree⟩))
    refine ⟨es₁ ++ [.scaffold, .unscaffold e], e.up, hrun₁.append hrun₂,
      blocky_append hbl₁ (blocky_cons (fun _ _ => by simp)
        (blocky_cons (fun _ _ => by simp) blocky_nil)), ?_, hesc⟩
    change σ.feet.y ≤ e.y + 1
    omega

/-- **The block-level class invariant.** The state is the true built set with the feet
atop the last placement (`anchor`); `remaining` is the not-fully-built slices, with no
atomicity — begun slices stay listed until their last cell lands. The ledger fields are
the checker's per-block world: `psound` (begun slices respected every pending charge),
`reserved` (a built-set fact, unchanged from the slice tower), and whole-slice gates for
every begun slice. `span` is the one-open-span discipline: at most one pending slice —
the anchor's — is ever partially built, which is what keeps the open prefix's tops
provably seal-free (a completed slice over them would have needed them built before the
span opened). `deliv` is the walk tower's delivery disjunction over each pending slice's
*remainder*: `Delivered` at the feet plane anchored at the open prefix (the unsuspended
forms, re-established at every step by the per-block guard), or suspended (`Waiting`, or
`Held`/`Frozen` with a clean shape retained). `escape` is the maintained exit. -/
structure BlockSched (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (X : Finset Pos) (σ : State) : Prop where
  inv : Inv schematic σ
  builtSub : σ.built ⊆ schematic
  scafEmpty : σ.scaf = ∅
  cover : ∀ q ∈ schematic, q ∉ σ.built → ∃ T ∈ remaining, q ∈ T
  pend : ∀ T ∈ remaining, ∃ q ∈ T, q ∉ σ.built
  rsub : ∀ U ∈ remaining, U ∈ slices
  rdisj : remaining.Pairwise (fun A B => Disjoint A B)
  full : ∀ S ∈ slices, S ∈ remaining ∨ ∀ q ∈ S, q ∈ σ.built
  psound : PeelSoundBlk Ext schematic slices remaining σ
  reserved : Reserved Ext schematic slices remaining σ.built
  begunGates : ∀ T ∈ remaining, Begun σ T → Gates schematic σ.built T
  span : ∀ T ∈ remaining, Begun σ T → T = X
  spanTops : ∀ p ∈ X, p.up ∉ σ.built ∧ p.up.up ∉ σ.built
  openNF : X ∈ remaining → ¬ Frozen Ext schematic slices remaining σ.built X
  anchor : ∃ b ∈ X, σ.feet = b.up ∧ b ∈ σ.built ∧ X ∈ slices
  feetOK : σ.solid σ.feet.down ∧ ¬ σ.solid σ.feet ∧ ¬ σ.solid σ.feet.up
  escape : EscapeCert Ext schematic σ
  deliv : ∀ T ∈ remaining, Gates schematic σ.built T →
    Delivered schematic σ σ.feet.y (X ∩ σ.built) (T \ σ.built) ∨
    Waiting schematic σ (T \ σ.built) ∨
    ((Held Ext schematic slices remaining T ∨
      Frozen Ext schematic slices remaining σ.built T) ∧
      Serviceable schematic σ (T \ σ.built))

/-- **The block menu.** One entry per legal next block `b` of pending slice `T`, judged
entirely at the true state — the conformance checker's per-block order pass, in the
model's vocabulary. `remaining'` is the pending list the placement leaves behind (`post`
pins it: unchanged, or with `T` dropped when `b` is its last cell). The ledger half is
the checker's recheck: membership, whole-slice gates, body eligibility against the
current pending list, and the reservation re-judged at the placement's own post-world.
The movement half is anchored: `route` reaches `b` from the state's own feet
(`access_place` executes it, or the run is already in hand), and the remaining fields
are judged at the forced landing `⟨insert b built, scaf, b.up⟩` — `guard` is
`Conforming.preempt` at block granularity over the pre-unlocked, pre-unsuspended slices,
`cont` keeps the chooser's own slice continuable while it is unfinished, `wake` covers
what the placement itself unsuspends, and `esc` re-establishes the escape certificate.
Nothing here may be strengthened to ease a proof. -/
structure BlockConforming (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining remaining' : List (Finset Pos)) (σ : State)
    (T : Finset Pos) (b : Pos) : Prop where
  mem : T ∈ remaining
  block : b ∈ T
  unbuilt : b ∉ σ.built
  gates : Gates schematic σ.built T
  elig : PeelEligibleB Ext schematic slices remaining T
  post : ((T \ insert b σ.built).Nonempty ∧ remaining' = remaining) ∨
    (T \ insert b σ.built = ∅ ∧ remaining' = remaining.filter (· ≠ T))
  reserve : Reserved Ext schematic slices remaining' (insert b σ.built)
  span : Begun σ T ∨ ∀ U ∈ remaining, U ≠ T → ¬ Begun σ U
  nf : ¬ Frozen Ext schematic slices remaining σ.built T
  route : AccessibleFrom Ext schematic σ {q | q ∈ schematic ∧ q ∉ σ.built} σ.feet b ∨
    PlacedRun Ext schematic σ b
  guard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
    ¬ Waiting schematic σ (T' \ σ.built) →
    ¬ Held Ext schematic slices remaining T' →
    ¬ Frozen Ext schematic slices remaining σ.built T' →
    Delivered schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
      (T ∩ insert b σ.built) (T' \ σ.built)
  cont : ∀ w ∈ T, w ∉ σ.built → w ≠ b →
    Delivered schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
      (T ∩ insert b σ.built) (T \ insert b σ.built)
  wake : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
    ¬ Waiting schematic σ (T' \ σ.built) →
    (Held Ext schematic slices remaining T' ∨
      Frozen Ext schematic slices remaining σ.built T') →
    ¬ Held Ext schematic slices remaining' T' →
    ¬ Frozen Ext schematic slices remaining' (insert b σ.built) T' →
    Delivered schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
      (T ∩ insert b σ.built) (T' \ σ.built)
  esc : EscapeCert Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩

/-- The per-block menu over the built set: the blocks the black-box strategy may place
next, block-granular `BlockMenu`. -/
def BlockMenuB (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State) (b : Pos) : Prop :=
  ∃ T remaining', BlockConforming Ext schematic slices remaining remaining' σ T b

/-! ## Transport lemmas: what a single placement cannot disturb -/

/-- Body eligibility survives any shrink of the pending list: fewer pending slices,
fewer charges. -/
theorem PeelEligibleB.anti {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {T : Finset Pos}
    (hsub : ∀ U ∈ remaining', U ∈ remaining)
    (h : PeelEligibleB Ext schematic slices remaining T) :
    PeelEligibleB Ext schematic slices remaining' T :=
  fun y r hr U hU hne d hch => h y r hr U (hsub U hU) hne d hch

/-- The begun-slice discipline survives any shrink of the pending list. -/
theorem PeelSoundBlk.anti {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ : State}
    (hsub : ∀ U ∈ remaining', U ∈ remaining)
    (h : PeelSoundBlk Ext schematic slices remaining σ) :
    PeelSoundBlk Ext schematic slices remaining' σ :=
  fun W hW hb y r hr U hU hne d hch => h W hW hb y r hr U (hsub U hU) hne d hch

/-- Begun-ness is monotone in the built set. -/
theorem Begun.mono {σ σ' : State} {T : Finset Pos}
    (hbuilt : σ.built ⊆ σ'.built) (h : Begun σ T) : Begun σ' T := by
  obtain ⟨q, hq, hqb⟩ := h
  exact ⟨q, hq, hbuilt hqb⟩

/-- `Cont` is monotone in the prefix set it rides. -/
theorem Cont.mono_X {schematic : Finset Pos} {σ : State} {X X' R : Finset Pos}
    (hX : X ⊆ X') (h : Cont schematic σ X R) : Cont schematic σ X' R := by
  obtain ⟨b, hb, sh, hfit, hclean, hsupp⟩ := h
  refine ⟨b, hb, sh, hfit, hclean, ?_⟩
  rcases hsupp with h1 | ⟨x, hx, d, hd, heq⟩
  · exact Or.inl (hX h1)
  · exact Or.inr ⟨x, hX hx, d, hd, heq⟩

/-- A block outside `t` leaves `t`'s remainder untouched. -/
theorem sdiff_insert_of_notMem {t s : Finset Pos} {b : Pos} (hb : b ∉ t) :
    t \ insert b s = t \ s := by
  ext q
  simp only [Finset.mem_sdiff, Finset.mem_insert, not_or]
  exact ⟨fun ⟨hq, _, h2⟩ => ⟨hq, h2⟩, fun ⟨hq, h2⟩ => ⟨hq, fun h => hb (h ▸ hq), h2⟩⟩

/-- Gates are monotone in the built set. -/
theorem Gates.mono {schematic built built' T : Finset Pos}
    (h : built ⊆ built') (hg : Gates schematic built T) : Gates schematic built' T :=
  fun b hb q hq hgq => h (hg b hb q hq hgq)

/-- The two cells above an unbuilt schematic block are unbuilt: a built cell there would
carry the block in its own gate box. The per-block reading of `slice_tops_air`. -/
theorem tops_air_of_unbuilt {schematic : Finset Pos} {σ : State} {b : Pos}
    (hI : Inv schematic σ) (hb : b ∈ schematic) (hnb : b ∉ σ.built) :
    b.up ∉ σ.built ∧ b.up.up ∉ σ.built := by
  refine ⟨fun h => ?_, fun h => ?_⟩
  · exact hnb (hI.gateSound b.up (Or.inl h) b hb (by simpa using gateBox_down b.up))
  · exact hnb (hI.gateSound b.up.up (Or.inl h) b hb (by simpa using gateBox_downDown b.up.up))

/-! ## The class step -/

/-- **The class step.** Whichever menu block the black-box strategy picks, one placement
run executes — `access_place` on the anchored route, or the run already in hand — and
the entire invariant is re-established around the forced landing: the ledger by the
choice's own recheck, the anchored fields by the choice's own post-state judgments, and
delivery by the guard (pre-unlocked unsuspended slices), the continuation (the chooser's
own slice), the wake (what the placement unsuspends), band-form waiting evolution, or
the seed shape resting on the fresh block (`shape_fresh` — the mid-fill unlock). -/
theorem BlockSched.step {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {X T : Finset Pos} {σ : State}
    {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hW : BlockSched Ext schematic slices remaining X σ)
    (hc : BlockConforming Ext schematic slices remaining remaining' σ T b) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧
      BlockSched Ext schematic slices remaining' T σ' := by
  classical
  have hTs : T ∈ slices := hW.rsub T hc.mem
  have hbs : b ∈ schematic := (hgood T hTs).sub b hc.block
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
  refine ⟨es, _, hrun, hbl, rfl, ?_⟩
  refine ⟨hrun.last_inv, hbSub', hW.scafEmpty, ?_, ?_,
    fun U hU => hW.rsub U (hsub' U hU), ?_, ?_, ?_, hc.reserve, ?_, ?_, ?_, ?_, ?_, ?_,
    hc.esc, ?_⟩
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
    intro W hWs hbeg y r hr U hU' hUW d hch
    have hU : U ∈ remaining := hsub' U hU'
    by_cases hWT : W = T
    · subst hWT
      exact hc.elig y r hr U hU hUW d hch
    · obtain ⟨p, hpW, hpb⟩ := hbeg
      have hpre : Begun σ W := by
        rcases Finset.mem_insert.mp hpb with rfl | h
        · exact absurd hpW (Finset.disjoint_left.mp (hdisj.forall hTs hWs
            (fun h => hWT h.symm)) hc.block)
        · exact ⟨p, hpW, h⟩
      exact hW.psound W hWs hpre y r hr U hU hUW d hch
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
  · -- span: the choice is the only open slice left
    intro U hU' hbeg
    by_contra hne
    have hbU : b ∉ U := Finset.disjoint_left.mp (hdisjr U (hsub' U hU') hne) hc.block
    obtain ⟨p, hpU, hpb⟩ := hbeg
    have hpre : Begun σ U := by
      rcases Finset.mem_insert.mp hpb with rfl | h
      · exact absurd hpU hbU
      · exact ⟨p, hpU, h⟩
    rcases hc.span with hbT | hnone
    · have h1 := hW.span U (hsub' U hU') hpre
      have h2 := hW.span T hc.mem hbT
      exact hne (h1.trans h2.symm)
    · exact hnone U (hsub' U hU') hne hpre
  · -- the open span's tops stay clear: the fresh block sits at its own level
    intro p hp
    have hlev := (hgood T hTs).lvl_lev
    have hne1 : p.up ≠ b := Pos.ne_of_y (by
      have h1 := hlev p hp
      have h2 := hlev b hc.block
      simp only [Pos.up_y]
      omega)
    have hne2 : p.up.up ≠ b := Pos.ne_of_y (by
      have h1 := hlev p hp
      have h2 := hlev b hc.block
      simp only [Pos.up_y]
      omega)
    have hpre : p.up ∉ σ.built ∧ p.up.up ∉ σ.built := by
      by_cases hbeg : Begun σ T
      · have hXT := hW.span T hc.mem hbeg
        exact hW.spanTops p (hXT ▸ hp)
      · rcases eq_or_ne p b with rfl | hpb
        · exact htops
        · exact tops_air_of_unbuilt hW.inv ((hgood T hTs).sub p hp)
            (fun h => hbeg ⟨p, hp, h⟩)
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with h | h
      · exact hne1 h
      · exact hpre.1 h
    · rcases Finset.mem_insert.mp h with h | h
      · exact hne2 h
      · exact hpre.2 h
  · -- the open span stays unfrozen: a post-freeze pulls back along the placement
    intro hT' hFr
    obtain ⟨R, hR', hRT, ⟨U, hU', hUT, hdr⟩, ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT⟩,
      hall, hnseed⟩ := hFr
    refine hc.nf ⟨R, hsub' R hR', hRT, ⟨U, hsub' U hU', hUT, hdr⟩,
      ⟨bR, hbR, cP, hplus, hcs, fun h => hsnb (Finset.mem_insert_of_mem h), hsT⟩,
      ?_, hnseed⟩
    intro bR' hbR' cP' hplus' hcs' hsnb'
    rcases eq_or_ne cP'.down b with heq | hne
    · exact heq ▸ hc.block
    · refine hall bR' hbR' cP' hplus' hcs' ?_
      intro h
      rcases Finset.mem_insert.mp h with h | h
      · exact hne h
      · exact hsnb' h
  · -- anchor
    exact ⟨b, hc.block, rfl, Finset.mem_insert_self _ _, hTs⟩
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
          · refine Or.inl (Or.inr (h.mono_X ?_))
            intro p hp
            rw [Finset.mem_singleton] at hp
            subst hp
            exact Finset.mem_inter.mpr ⟨hc.block, Finset.mem_insert_self _ _⟩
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
                  · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hC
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
            hfit₃, hcl, Or.inl ?_⟩)
          rw [hsupp₃]
          exact Finset.mem_inter.mpr ⟨hc.block, Finset.mem_insert_self _ _⟩
        · right; left
          push Not at hcl
          obtain ⟨c, hc', q', hq', hgq', hq'nb⟩ := hcl
          exact ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃, hfit₃, c, hc', q', hq', hgq',
            hq'nb⟩

/-! ## The menu is never empty: the open span's witness -/

/-- An escape at a slice's band plane extends across its open top, column by column. -/
theorem escape_along_top {Ext : ℤ × ℤ → Prop} {σ : State} {S : Finset Pos} {ℓ : ℤ}
    (hopen : ∀ q ∈ S, openCol σ (ℓ + 1) q.col)
    {a b : Pos} (hab : Relation.ReflTransGen (sliceAdj S) a b)
    (hesc : Escape Ext σ (ℓ + 1) a.col) : Escape Ext σ (ℓ + 1) b.col := by
  induction hab with
  | refl => exact hesc
  | @tail m mc h hstep ih =>
    obtain ⟨hc, d, hd, rfl⟩ := hstep
    exact .step ih (colAdj_side m hd) (hopen _ hc)

/-- `Cont` survives one schematic placement whose cell joins the prefix: a shape whose
pillar cell fills in downgrades to its solid-contact form, and the fresh support is
exactly the placed cell. -/
theorem Cont.mono_ins {schematic : Finset Pos} {σ σ' : State} {P P' R : Finset Pos}
    {w : Pos}
    (hbuilt : σ'.built = insert w σ.built) (hscaf : σ'.scaf = σ.scaf)
    (hP : P ⊆ P') (hw : w ∈ P')
    (h : Cont schematic σ P R) : Cont schematic σ' P' R := by
  obtain ⟨b, hb, sh, hfit, hclean, hsupp⟩ := h
  have hbmono : σ.built ⊆ σ'.built := by
    rw [hbuilt]
    exact Finset.subset_insert _ _
  have hscafsub : σ.scaf ⊆ σ'.scaf := by rw [hscaf]
  have hsupp' : sh.support b ∈ P' ∨ ∃ x ∈ P', ∃ d ∈ dirs, sh.support b = x.side d := by
    rcases hsupp with h1 | ⟨x, hx, d, hd, heq⟩
    · exact Or.inl (hP h1)
    · exact Or.inr ⟨x, hP hx, d, hd, heq⟩
  have hfresh : ∀ c : Pos, ¬ σ.solid c → σ'.solid c → c = w := by
    intro c hns hs
    rcases hs with h0 | h0 | h0
    · exact absurd (Or.inl h0) hns
    · rw [hbuilt] at h0
      rcases Finset.mem_insert.mp h0 with rfl | h0
      · rfl
      · exact absurd (Or.inr (Or.inl h0)) hns
    · rw [hscaf] at h0
      exact absurd (Or.inr (Or.inr h0)) hns
  cases sh with
  | direct =>
    exact ⟨b, hb, .direct, ⟨trivial, State.solid_mono hbmono hscafsub hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc⟩,
      fun c hc => by simp [Shape.cells] at hc, hsupp'⟩
  | lateral d =>
    exact ⟨b, hb, .lateral d, ⟨hfit.hdir, State.solid_mono hbmono hscafsub hfit.hsupp,
      fun c hc => by simp [Shape.cells] at hc⟩,
      fun c hc => by simp [Shape.cells] at hc, hsupp'⟩
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid b.down
    · refine ⟨b, hb, .direct, ⟨trivial, hsol, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc, Or.inl ?_⟩
      have heq := hfresh b.down hcell.1 hsol
      rw [show Shape.direct.support b = b.down from rfl, heq]
      exact hw
    · refine ⟨b, hb, .gap, ⟨trivial, State.solid_mono hbmono hscafsub hfit.hsupp, ?_⟩,
        ?_, hsupp'⟩
      · intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbmono (hclean c hc q hq hgq)
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid (b.side d)
    · refine ⟨b, hb, .lateral d,
        ⟨hfit.hdir, hsol, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc, Or.inl ?_⟩
      have heq := hfresh (b.side d) hcell.1 hsol
      rw [show (Shape.lateral d).support b = b.side d from rfl, heq]
      exact hw
    · refine ⟨b, hb, .diag1 d,
        ⟨hfit.hdir, State.solid_mono hbmono hscafsub hfit.hsupp, ?_⟩, ?_, hsupp'⟩
      · intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbmono (hclean c hc q hq hgq)
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hs2 : σ'.solid (b.side d)
    · refine ⟨b, hb, .lateral d,
        ⟨hfit.hdir, hs2, fun c hc => by simp [Shape.cells] at hc⟩,
        fun c hc => by simp [Shape.cells] at hc, Or.inl ?_⟩
      have heq := hfresh (b.side d) hcell2.1 hs2
      rw [show (Shape.lateral d).support b = b.side d from rfl, heq]
      exact hw
    · by_cases hs1 : σ'.solid ((b.side d).down)
      · refine ⟨b, hb, .diag1 d, ⟨hfit.hdir, hs1, ?_⟩, ?_, Or.inl ?_⟩
        · intro c hc
          simp only [Shape.cells, List.mem_singleton] at hc
          subst hc
          exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          simp only [Shape.cells, List.mem_singleton] at hc
          subst hc
          exact hbmono (hclean _ (by simp [Shape.cells]) q hq hgq)
        · have heq := hfresh ((b.side d).down) hcell1.1 hs1
          rw [show (Shape.diag1 d).support b = (b.side d).down from rfl, heq]
          exact hw
      · refine ⟨b, hb, .diag2 d,
          ⟨hfit.hdir, State.solid_mono hbmono hscafsub hfit.hsupp, ?_⟩, ?_, hsupp'⟩
        · intro c hc
          simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
          rcases hc with rfl | rfl
          · exact ⟨hs1, hcell1.2⟩
          · exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          exact hbmono (hclean c hc q hq hgq)

/-- **The open span continues.** At any class state whose anchor slice is still pending,
the walk atop the open prefix (seal-free by the span discipline) reaches a frontier edge
and places its next cell — a complete menu record for the span's own slice, with the run
in hand. The ledger is the begun-slice discipline read back; the guard moves every other
unsuspended slice by plane- and prefix-transport (the feet plane is constant across the
span); the fresh escape certificate runs down the span's own leave corridor, which the
begun-slice discipline keeps open; and what a completion wakes is re-delivered on the
ground at the landing plane, `WalkSched.service`'s revival argument at block
granularity. Gap-seeded rings are excluded by hypothesis — their wake window needs the
run-armed invariant, the recorded v2 extension. -/
theorem span_continue {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {X : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hnogap : ∀ R ∈ slices, ¬ GapSeeded Ext schematic slices R)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BlockSched Ext schematic slices remaining X σ)
    (hX : X ∈ remaining) :
    ∃ b remaining', BlockConforming Ext schematic slices remaining remaining' σ X b := by
  classical
  obtain ⟨bA, hbAX, hfeet, hbAb, hXs⟩ := hW.anchor
  have hgoodX := hgood X hXs
  have hlev : ∀ p ∈ X, p.y = lvl X := hgoodX.lvl_lev
  have hsubX : ∀ p ∈ X, p ∈ schematic := hgoodX.sub
  have hconnX : SliceConn X := hconnS X hXs
  have hbegX : Begun σ X := ⟨bA, hbAX, hbAb⟩
  have hgatesX : Gates schematic σ.built X := hW.begunGates X hX hbegX
  have h0 : 0 ≤ lvl X := by
    have h1 := habove bA (hsubX bA hbAX)
    have h2 := hlev bA hbAX
    omega
  have htopsX := hW.spanTops
  have hopen : ∀ p ∈ X, openCol σ (lvl X + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hlev p hp)]
      exact (htopsX p hp).1
    · rw [colPos_upup_of_lev (hlev p hp)]
      exact (htopsX p hp).2
  have hfy : σ.feet.y = lvl X + 1 := by
    rw [hfeet]
    simp only [Pos.up_y]
    rw [hlev bA hbAX]
  -- the frontier edge from the built prefix
  obtain ⟨w₀, hw₀X, hw₀nb⟩ := hW.pend X hX
  obtain ⟨q, hqP, d, hd, hwX, hwP⟩ := frontier_edge hconnX Finset.inter_subset_left
    (Finset.mem_inter.mpr ⟨hbAX, hbAb⟩) hw₀X
    (fun h => hw₀nb (Finset.mem_inter.mp h).2)
  obtain ⟨hqX, hqb⟩ := Finset.mem_inter.mp hqP
  set w := q.side d with hwdef
  have hwnb : w ∉ σ.built := fun h => hwP (Finset.mem_inter.mpr ⟨hwX, h⟩)
  have hwy : w.y = lvl X := hlev w hwX
  have hwschem : w ∈ schematic := hsubX w hwX
  -- the run: walk atop the prefix to the edge, place the frontier cell from the perch
  have hwalkq : Walk Ext σ σ.feet q.up := by
    rw [hfeet]
    exact walk_atop hopen hlev hbAX (hconnX bA hbAX q hqX)
  have htel : Step schematic σ (.teleport q.up) ⟨σ.built, σ.scaf, q.up⟩ := by
    refine Step.teleport ?_ ?_ ?_ ?_
    · have hq' := hlev q hqX
      rw [hfy]
      simp only [Pos.up_y]
      omega
    · rintro (h | h | h)
      · have := hlev q hqX
        simp only [Pos.up_y] at h
        omega
      · exact (htopsX q hqX).1 h
      · rw [hW.scafEmpty] at h
        exact absurd h (Finset.notMem_empty _)
    · rintro (h | h | h)
      · have := hlev q hqX
        simp only [Pos.up_y] at h
        omega
      · exact (htopsX q hqX).2 h
      · rw [hW.scafEmpty] at h
        exact absurd h (Finset.notMem_empty _)
    · exact Or.inr (Or.inl (by rw [Pos.up_down]; exact hqb))
  have hI1 : Inv schematic (⟨σ.built, σ.scaf, q.up⟩ : State) := hW.inv.step htel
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
      · exact (htopsX q hqX).2 h
      · rw [hW.scafEmpty] at h
        exact absurd h (Finset.notMem_empty _)
    · exact fun r hr hgr => hgatesX w hwX r hr hgr
  set σ' : State := ⟨insert w σ.built, σ.scaf, w.up⟩ with hσ'def
  have hrun : WalkRun Ext schematic (Inv schematic) σ [.teleport q.up, .placeBlock w] σ' :=
    .cons hW.inv htel hwalkq (.cons hI1 hplace trivial (.nil (hI1.step hplace)))
  have hbl : blocky [.teleport q.up, .placeBlock w] :=
    blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) blocky_nil)
  have hbSub' : insert w σ.built ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hwschem, hW.builtSub⟩
  have htops' : ∀ p ∈ X, p.up ∉ insert w σ.built ∧ p.up.up ∉ insert w σ.built := by
    intro p hp
    have h1 := hlev p hp
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact (htopsX p hp).1 h
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact (htopsX p hp).2 h
  have hopen' : ∀ p ∈ X, openCol σ' (lvl X + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hlev p hp)]
      exact (htops' p hp).1
    · rw [colPos_upup_of_lev (hlev p hp)]
      exact (htops' p hp).2
  -- the fresh escape: the span's own leave corridor, extended across its open top
  obtain ⟨dX, hdX⟩ := hrkL X hXs
  have hesc' : EscapeCert Ext schematic σ' := by
    obtain ⟨c, c', hfl, hadj, q₀, hq₀X, hq₀c⟩ := hdX.1
    have hE : ∀ p ∈ erasedUpTo Ext schematic slices (lvl X + 1) dX, p ∉ σ'.built := by
      intro p hp
      obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hp
      have hSX : S' ≠ X := by
        rintro rfl
        obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
        have := hlev q₂ hq₂
        omega
      intro hpb
      rcases Finset.mem_insert.mp hpb with rfl | hpb
      · exact Finset.disjoint_left.mp (hdisj.forall hS's hXs hSX) hpS' hwX
      · have hch : Charges Ext schematic slices (lvl X + 1) X dX :=
          Or.inr ⟨fun q₂ hq₂ => by have := hlev q₂ hq₂; omega, hdX⟩
        have := hW.psound S' hS's ⟨p, hpS', hpb⟩ (lvl X + 1) p' hpeel' X hX
          (fun h => hSX h.symm) dX hch
        omega
    have hesc0 : Escape Ext σ' (lvl X + 1) c := hfl.escape (by omega) hbSub' hE hext
    have hescq₀ : Escape Ext σ' (lvl X + 1) q₀.col :=
      .step hesc0 (by rw [hq₀c]; exact hadj) (hopen' q₀ hq₀X)
    have hescw : Escape Ext σ' (lvl X + 1) w.col :=
      escape_along_top hopen' (hconnX q₀ hq₀X w hwX) hescq₀
    refine ⟨w.up, w.up.y, Climb.refl, le_refl _, Or.inl rfl, ?_⟩
    rw [Pos.up_col, show w.up.y = lvl X + 1 by simp only [Pos.up_y]; omega]
    exact hescw
  -- the reservation at the post-world, for any shrink of the pending list
  have hreserve : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ remaining) →
      Reserved Ext schematic slices rem' (insert w σ.built) := by
    intro rem' hsub' R hRr hdanger
    have hRmem : R ∈ remaining := hsub' R hRr
    have hdanger₀ : DangerHold Ext schematic slices remaining R := by
      obtain ⟨U, hU, hdr⟩ := hdanger
      exact ⟨U, hsub' U hU, hdr⟩
    rcases hW.reserved R hRmem hdanger₀ with ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed'
    · by_cases hsw : cP.down = w
      · by_cases hother : ∃ bR' ∈ R, ∃ cP', inPlus bR' cP' ∧ cP'.down ∈ schematic ∧
            cP'.down ∉ σ.built ∧ cP'.down ≠ w
        · obtain ⟨bR', hbR', cP', hplus', hcs', hsnb', hne'⟩ := hother
          refine Or.inl ⟨bR', hbR', cP', hplus', hcs', ?_⟩
          intro h
          rcases Finset.mem_insert.mp h with h | h
          · exact hne' h
          · exact hsnb' h
        · exfalso
          push Not at hother
          have hsy := reserved_below hbR (hgood R (hW.rsub R hRmem)).lvl_lev hplus
          have hRX : lvl R = lvl X + 1 := by
            rw [hsw] at hsy
            omega
          obtain ⟨U, hU, hdr⟩ := hdanger₀
          obtain ⟨rr, dd, hpeelR, hUlev₂, hlrU, hrdd⟩ := hdr
          have hUX : U ≠ X := by
            rintro rfl
            have h1 := hUlev₂ bA hbAX
            have h2 := hlev bA hbAX
            omega
          have hRneX : R ≠ X := by
            rintro rfl
            omega
          refine hW.openNF hX ⟨R, hRmem, hRneX,
            ⟨U, hU, hUX, rr, dd, hpeelR, hUlev₂, hlrU, hrdd⟩,
            ⟨bR, hbR, cP, hplus, hcs, hsnb, by rw [hsw]; exact hwX⟩, ?_,
            hnogap R (hW.rsub R hRmem)⟩
          intro bR' hbR' cP' hplus' hcs' hsnb'
          rw [hother bR' hbR' cP' hplus' hcs' hsnb']
          exact hwX
      · refine Or.inl ⟨bR, hbR, cP, hplus, hcs, ?_⟩
        intro h
        rcases Finset.mem_insert.mp h with h | h
        · exact hsw h
        · exact hsnb h
    · exact absurd hseed' (hnogap R (hW.rsub R hRmem))
  -- the guard: plane- and prefix-transport across the span's own placement
  have hguard : ∀ T' ∈ remaining, T' ≠ X → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      Delivered schematic σ' (w.y + 1) (X ∩ insert w σ.built) (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hnh' hnf'
    rcases hW.deliv T' hT' hg' with hD | hWt' | hH
    · rcases hD with hR | hC
      · left
        refine WalkReach.mono (σ := σ) (σ' := σ') (L := w.y) (Finset.subset_insert _ _)
          (fun p hp => hp) hbSub' (fun p hp hnp => absurd hp hnp) ?_ ?_ hR
        · omega
        · omega
      · right
        exact Cont.mono_ins (σ := σ) (σ' := σ') rfl rfl
          (Finset.inter_subset_inter (Finset.Subset.refl X) (Finset.subset_insert _ _))
          (Finset.mem_inter.mpr ⟨hwX, Finset.mem_insert_self _ _⟩) hC
    · exact absurd hWt' hnw'
    · rcases hH.1 with h | h
      · exact absurd h hnh'
      · exact absurd h hnf'
  -- the continuation: the next frontier edge, a lateral stance atop the grown prefix
  have hcont : ∀ w' ∈ X, w' ∉ σ.built → w' ≠ w →
      Delivered schematic σ' (w.y + 1) (X ∩ insert w σ.built)
        (X \ insert w σ.built) := by
    intro w' hw'X hw'nb hw'ne
    have hw'P : w' ∉ X ∩ insert w σ.built := by
      intro h
      rcases Finset.mem_insert.mp (Finset.mem_inter.mp h).2 with h1 | h1
      · exact hw'ne h1
      · exact hw'nb h1
    obtain ⟨q₂, hq₂P, d₂, hd₂, hq₂dX, hq₂dP⟩ := frontier_edge hconnX
      Finset.inter_subset_left
      (Finset.mem_inter.mpr ⟨hwX, Finset.mem_insert_self _ _⟩) hw'X hw'P
    obtain ⟨hq₂X, hq₂b⟩ := Finset.mem_inter.mp hq₂P
    obtain ⟨d₃, hd₃, hrev₃⟩ := dirs_neg hd₂
    left
    refine ⟨q₂.side d₂, ?_, .lateral d₃,
      ⟨hd₃, ?_, fun c hc => by simp [Shape.cells] at hc⟩,
      fun c hc => by simp [Shape.cells] at hc, ?_⟩
    · refine Finset.mem_sdiff.mpr ⟨hq₂dX, ?_⟩
      intro h
      exact hq₂dP (Finset.mem_inter.mpr ⟨hq₂dX, h⟩)
    · rw [show (Shape.lateral d₃).support (q₂.side d₂) = (q₂.side d₂).side d₃ from rfl,
        hrev₃ q₂]
      exact Or.inr (Or.inl hq₂b)
    · rw [show approachY (.lateral d₃) (q₂.side d₂) = (q₂.side d₂).y + 1 from rfl]
      have := hlev _ hq₂dX
      omega
  have heligX : PeelEligibleB Ext schematic slices remaining X :=
    fun y r hr U hU hne dd hch => hW.psound X hXs hbegX y r hr U hU hne dd hch
  by_cases hfin : (X \ insert w σ.built).Nonempty
  · -- the span stays open: nothing unsuspends, the wake is vacuous
    refine ⟨w, remaining, hX, hwX, hwnb, hgatesX, heligX, Or.inl ⟨hfin, rfl⟩,
      hreserve remaining (fun U hU => hU), Or.inl hbegX, hW.openNF hX,
      Or.inr ⟨[.teleport q.up, .placeBlock w], σ', hrun, rfl, rfl, rfl, hbl⟩,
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
        · exact (Finset.disjoint_left.mp (hW.rdisj.forall hT' hX hne') hsT')
            (by rw [heq]; exact hwX)
        · exact hsnb h
      · intro bR' hbR' cP' hplus' hcs' hsnb'
        exact hall bR' hbR' cP' hplus' hcs' fun h => hsnb' (Finset.mem_insert_of_mem h)
  · -- the span completes: what the completion wakes is re-delivered on the ground
    refine ⟨w, remaining.filter (· ≠ X), hX, hwX, hwnb, hgatesX, heligX,
      Or.inr ⟨Finset.not_nonempty_iff_eq_empty.mp hfin, rfl⟩,
      hreserve _ (fun U hU => (List.mem_filter.mp hU).1), Or.inl hbegX, hW.openNF hX,
      Or.inr ⟨[.teleport q.up, .placeBlock w], σ', hrun, rfl, rfl, rfl, hbl⟩,
      hguard, hcont, ?_, hesc'⟩
    intro T' hT' hne' hg' hnw' hHF hnh' hnf'
    have hT'un : ∀ p ∈ T', p ∉ σ.built := by
      intro p hp hpb
      exact hne' (hW.span T' hT' ⟨p, hp, hpb⟩)
    have hbT' : w ∉ T' :=
      Finset.disjoint_left.mp (hW.rdisj.forall hX hT' (fun h => hne' h.symm)) hwX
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
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact hH.2
    have hserv' : Serviceable schematic σ' (T' \ σ.built) :=
      hservT'.mono (Finset.subset_insert _ _) (fun p hp => hp)
    have harm1 : lvl T' ≤ w.y + 1 →
        Delivered schematic σ' (w.y + 1) (X ∩ insert w σ.built) (T' \ σ.built) := by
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
    · -- revived: the last holder was the span itself
      obtain ⟨y, r, hr, U, hU, hUT', dch, hch, hrd⟩ := hHeld
      have hUeq : U = X := by
        by_contra hUX
        exact hnh' ⟨y, r, hr, U, List.mem_filter.mpr ⟨hU, by simpa using hUX⟩, hUT',
          dch, hch, hrd⟩
      subst hUeq
      obtain ⟨cc, cc', -, -, ss, hssT', -, hssy⟩ := hr.1
      have hlvlss : ss.y = lvl T' := hgoodT'.lvl_lev ss hssT'
      rcases hch with ⟨hUlev, -⟩ | ⟨hUlev, hlr⟩
      · have h1 := hUlev bA hbAX
        have h2 := hlev bA hbAX
        exact harm1 (by omega)
      · have h1 := hUlev bA hbAX
        have h2 := hlev bA hbAX
        rcases hssy with hss | hss
        · exact harm1 (by omega)
        · exfalso
          have hdangerT' : DangerHold Ext schematic slices remaining T' := by
            refine ⟨U, hU, r, dch, ?_, ?_, ?_, hrd⟩
            · rw [show lvl T' - 1 = y by omega]
              exact hr
            · intro q₂ hq₂
              have := hUlev q₂ hq₂
              omega
            · rw [show lvl T' - 1 = y by omega]
              exact hlr
          rcases hW.reserved T' hT' hdangerT' with
            ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed
          · exact hsnb (hg' bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          · exact hnogap T' (hW.rsub T' hT') hseed
    · -- thawed: the span was the ring's last foreign drain, landing at its underside
      obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hFr
      have hU₀X : U₀ = X := by
        by_contra hU₀X
        refine hnf' ⟨R, ?_, hRT', ⟨U₀, List.mem_filter.mpr ⟨hU₀r, by simpa using hU₀X⟩,
          hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
        · have hRX : R ≠ X := by
            rintro rfl
            obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
            exact hsnb (hgatesX bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          exact List.mem_filter.mpr ⟨hRr, by simpa using hRX⟩
        · obtain ⟨bR, hbR, cP, hplus, hcs, -, hsT'⟩ := hgex
          exact ⟨bR, hbR, cP, hplus, hcs, hT'un' cP.down hsT', hsT'⟩
        · intro bR hbR cP hplus hcs hsnb'
          exact hall bR hbR cP hplus hcs fun h1 => hsnb' (Finset.mem_insert_of_mem h1)
      obtain ⟨rR, dR, -, hXlev₂, -, -⟩ := hU₀X ▸ hdrU₀
      have h1 := hXlev₂ bA hbAX
      have h2 := hlev bA hbAX
      obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩ := hgex
      have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
      have h3 : cP.down.y = lvl T' := hgoodT'.lvl_lev cP.down hsT'
      exact harm1 (by omega)

/-- **A fresh slice is served at a boundary.** With no span open, the maximal-level
unsuspended pending slice's delivery arm executes from the state's own feet: reachable
arms by the full return maneuver — out through the escape certificate's exit, descending
outside, in along the slice's own peel corridor (open mid-build by the begun-slice
discipline), porch, mount, and the per-shape entry (`placeEntryBlock`) — and
continuation arms by walking atop the completed anchor to the seed's stance. The guard,
wake, and reservation are `WalkSched.available`'s constructions at block granularity. -/
theorem entry_serve {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {X T : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hnogap : ∀ R ∈ slices, ¬ GapSeeded Ext schematic slices R)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BlockSched Ext schematic slices remaining X σ)
    (hXout : X ∉ remaining)
    (hT : T ∈ remaining)
    (hgT : Gates schematic σ.built T)
    (hnwT : ¬ Waiting schematic σ (T \ σ.built))
    (hnhT : ¬ Held Ext schematic slices remaining T)
    (hnfT : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hmax : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T) :
    ∃ b remaining', BlockConforming Ext schematic slices remaining remaining' σ T b := by
  classical
  have hunAll : ∀ U ∈ remaining, ∀ p ∈ U, p ∉ σ.built := by
    intro U hU p hp hpb
    exact hXout ((hW.span U hU ⟨p, hp, hpb⟩) ▸ hU)
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTsub : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hTlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hTun : ∀ p ∈ T, p ∉ σ.built := hunAll T hT
  have hconnT : SliceConn T := hconnS T hTs
  have h0T : 0 ≤ lvl T := by
    obtain ⟨p, hp⟩ := hgoodT.nonempty
    have h1 := habove p (hTsub p hp)
    have h2 := hTlev p hp
    omega
  obtain ⟨bA, hbAX, hfeet, hbAb, hXs⟩ := hW.anchor
  have hlevX : ∀ p ∈ X, p.y = lvl X := (hgood X hXs).lvl_lev
  have hconnX : SliceConn X := hconnS X hXs
  have hfy : σ.feet.y = lvl X + 1 := by
    rw [hfeet]
    simp only [Pos.up_y]
    rw [hlevX bA hbAX]
  -- the entry block, its shape, and the run placing it
  obtain ⟨b, hbT, hbnb, sh, hfit, hclean, hroute⟩ :
      ∃ b, b ∈ T ∧ b ∉ σ.built ∧ ∃ sh, ShapeFits schematic σ b sh ∧
        (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
        PlacedRun Ext schematic σ b := by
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
        exact ⟨b, hbT, hbnb, sh, hfit, hclean, es₁ ++ es₂, σ₂, hrun₁.append hW₂,
          hb₂, hf₂, hs₂, blocky_append hbl₁ hbl₂⟩
      · -- riding the completed anchor: walk atop it to the seed's stance
        obtain ⟨b, hb, sh, hfit, hclean, hsupp⟩ := hC
        obtain ⟨hbT, hbnb⟩ := Finset.mem_sdiff.mp hb
        have htopsX := hW.spanTops
        have h0X : 0 ≤ lvl X := by
          have h1 := habove bA ((hgood X hXs).sub bA hbAX)
          have h2 := hlevX bA hbAX
          omega
        have hopenX : ∀ p ∈ X, openCol σ (lvl X + 1) p.col := by
          intro p hp
          refine ⟨by omega, ?_, ?_⟩
          · rw [colPos_up_of_lev (hlevX p hp)]
            exact (htopsX p hp).1
          · rw [colPos_upup_of_lev (hlevX p hp)]
            exact (htopsX p hp).2
        have hsky : ∀ p, skyBox b p → ¬ σ.solid p :=
          hW.inv.openSky habove b (hTsub b hbT) hbnb
        have hsuppy : (sh.support b).y = lvl X := by
          rcases hsupp with h1 | ⟨x, hx, dS, hdS, heq⟩
          · exact hlevX _ (Finset.mem_inter.mp h1).1
          · rw [heq, Pos.side_y]
            exact hlevX x (Finset.mem_inter.mp hx).1
        have hb0 : 0 ≤ b.y := habove b (hTsub b hbT)
        have hbair : ¬ σ.solid b := by
          rintro (h | h | h)
          · omega
          · exact hbnb h
          · rw [hW.scafEmpty] at h
            exact absurd h (Finset.notMem_empty _)
        have hstance_clear : ¬ σ.solid (sh.support b).up ∧
            ¬ σ.solid (sh.support b).up.up := by
          cases sh with
          | direct =>
            refine ⟨?_, ?_⟩
            · rw [show Shape.direct.support b = b.down from rfl, Pos.down_up]
              exact hbair
            · rw [show Shape.direct.support b = b.down from rfl, Pos.down_up]
              exact hsky _ (skyBox_up b)
          | lateral d =>
            exact ⟨hsky _ ⟨b.side d, Or.inr ⟨d, hfit.hdir, rfl⟩, Or.inl rfl⟩,
              hsky _ ⟨b.side d, Or.inr ⟨d, hfit.hdir, rfl⟩, Or.inr rfl⟩⟩
          | gap =>
            have hcell : freeCell schematic σ b.down :=
              hfit.hcells _ (by simp [Shape.cells])
            refine ⟨?_, ?_⟩
            · rw [show Shape.gap.support b = b.down.down from rfl, Pos.down_up]
              exact hcell.1
            · rw [show Shape.gap.support b = b.down.down from rfl, Pos.down_up,
                Pos.down_up]
              exact hbair
          | diag1 d =>
            have hcell : freeCell schematic σ (b.side d) :=
              hfit.hcells _ (by simp [Shape.cells])
            refine ⟨?_, ?_⟩
            · rw [show (Shape.diag1 d).support b = (b.side d).down from rfl,
                Pos.down_up]
              exact hcell.1
            · rw [show (Shape.diag1 d).support b = (b.side d).down from rfl,
                Pos.down_up]
              exact hsky _ ⟨b.side d, Or.inr ⟨d, hfit.hdir, rfl⟩, Or.inl rfl⟩
          | diag2 d =>
            have hcell1 : freeCell schematic σ ((b.side d).down) :=
              hfit.hcells _ (by simp [Shape.cells])
            have hcell2 : freeCell schematic σ (b.side d) :=
              hfit.hcells _ (by simp [Shape.cells])
            refine ⟨?_, ?_⟩
            · rw [show (Shape.diag2 d).support b = (b.side d).down.down from rfl,
                Pos.down_up]
              exact hcell1.1
            · rw [show (Shape.diag2 d).support b = (b.side d).down.down from rfl,
                Pos.down_up, Pos.down_up]
              exact hcell2.1
        have hwalk : Walk Ext σ σ.feet ((sh.support b).up) := by
          rcases hsupp with h1 | ⟨x, hx, dS, hdS, heq⟩
          · obtain ⟨hsX, -⟩ := Finset.mem_inter.mp h1
            rw [hfeet]
            exact walk_atop hopenX hlevX hbAX (hconnX bA hbAX _ hsX)
          · obtain ⟨hxX, -⟩ := Finset.mem_inter.mp hx
            have hwx : Walk Ext σ σ.feet x.up := by
              rw [hfeet]
              exact walk_atop hopenX hlevX hbAX (hconnX bA hbAX x hxX)
            refine .step hwx ?_ ?_ ?_
            · rw [Pos.up_col, Pos.up_col, heq]
              exact colAdj_side x hdS
            · simp only [Pos.up_y, heq, Pos.side_y]
              omega
            · refine ⟨by simp only [Pos.up_y]; omega, ?_, ?_⟩
              · exact fun h => hstance_clear.1 (Or.inr (Or.inl h))
              · exact fun h => hstance_clear.2 (Or.inr (Or.inl h))
        obtain ⟨es₂, σ₂, hrun₂, hb₂, hf₂, hs₂, hbl₂, es₀, hes, hnone⟩ :=
          hfit.placeEntryBlock habove (hTsub b hbT) hbair
            (fun r hr hgr => hgT b hbT r hr hgr) hclean hW.inv (by omega)
        exact ⟨b, hbT, hbnb, sh, hfit, hclean, es₂, σ₂,
          hes ▸ WalkRun.of_head_walk (hes ▸ hrun₂) hwalk hnone, hb₂, hf₂, hs₂, hbl₂⟩
    · exact absurd hWt hnwT
    · rcases hH.1 with h | h
      · exact absurd h hnhT
      · exact absurd h hnfT
  clear hfit hclean
  have hby : b.y = lvl T := hTlev b hbT
  have hbschem : b ∈ schematic := hTsub b hbT
  have hbSub' : insert b σ.built ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbschem, hW.builtSub⟩
  have hT'un' : ∀ T' ∈ remaining, T' ≠ T → ∀ p ∈ T', p ∉ insert b σ.built := by
    intro T' hT' hne' p hp h
    rcases Finset.mem_insert.mp h with rfl | h
    · exact Finset.disjoint_left.mp (hW.rdisj.forall hT' hT hne') hp hbT
    · exact hunAll T' hT' p hp h
  -- the guard: every other unsuspended slice keeps a ground stance under the landing
  have hguard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      Delivered schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (T ∩ insert b σ.built) (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hnh' hnf'
    have hservT' : Serviceable schematic σ (T' \ σ.built) := by
      rcases hW.deliv T' hT' hg' with hD | hWt' | hH
      · rcases hD with hR | hC
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact hH.2
    obtain ⟨b', hb', sh', hfit', hclean'⟩ :=
      hservT'.mono (σ' := ⟨insert b σ.built, σ.scaf, b.up⟩)
        (Finset.subset_insert b σ.built) (fun p hp => hp)
    obtain ⟨hb'T', -⟩ := Finset.mem_sdiff.mp hb'
    have hground' := hfit'.ground_of_pending habove hbSub' hW.scafEmpty hb'T'
      (hgood T' (hW.rsub T' hT')).sub (hT'un' T' hT' hne')
      (hgood T' (hW.rsub T' hT')).closed
    left
    refine ⟨b', hb', sh', hfit', hclean', ?_⟩
    rw [approachY_eq_of_ground hground']
    have h1 := (hgood T' (hW.rsub T' hT')).lvl_lev b' hb'T'
    have h2 := hmax T' hT' hg' hnw' hnh' hnf'
    omega
  -- the continuation: the next frontier edge, a lateral stance beside the entry
  have hcont : ∀ w' ∈ T, w' ∉ σ.built → w' ≠ b →
      Delivered schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (T ∩ insert b σ.built) (T \ insert b σ.built) := by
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
      ⟨hd₃, ?_, fun c hc => by simp [Shape.cells] at hc⟩,
      fun c hc => by simp [Shape.cells] at hc, ?_⟩
    · refine Finset.mem_sdiff.mpr ⟨hq₂dX, ?_⟩
      intro h
      exact hq₂dP (Finset.mem_inter.mpr ⟨hq₂dX, h⟩)
    · rw [show (Shape.lateral d₃).support (q₂.side d₂) = (q₂.side d₂).side d₃ from rfl,
        hrev₃ q₂]
      exact Or.inr (Or.inl hq₂b)
    · rw [show approachY (.lateral d₃) (q₂.side d₂) = (q₂.side d₂).y + 1 from rfl]
      have := hTlev _ hq₂dX
      omega
  -- the fresh escape: the slice's own leave corridor across its open top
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
  -- the reservation at the post-world
  have hreserve : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ remaining) →
      Reserved Ext schematic slices rem' (insert b σ.built) := by
    intro rem' hsub' R hRr hdanger
    have hRmem : R ∈ remaining := hsub' R hRr
    have hdanger₀ : DangerHold Ext schematic slices remaining R := by
      obtain ⟨U, hU, hdr⟩ := hdanger
      exact ⟨U, hsub' U hU, hdr⟩
    rcases hW.reserved R hRmem hdanger₀ with ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed'
    · by_cases hsw : cP.down = b
      · by_cases hother : ∃ bR' ∈ R, ∃ cP', inPlus bR' cP' ∧ cP'.down ∈ schematic ∧
            cP'.down ∉ σ.built ∧ cP'.down ≠ b
        · obtain ⟨bR', hbR', cP', hplus', hcs', hsnb', hne'⟩ := hother
          refine Or.inl ⟨bR', hbR', cP', hplus', hcs', ?_⟩
          intro h
          rcases Finset.mem_insert.mp h with h | h
          · exact hne' h
          · exact hsnb' h
        · exfalso
          push Not at hother
          have hsy := reserved_below hbR (hgood R (hW.rsub R hRmem)).lvl_lev hplus
          have hRX : lvl R = lvl T + 1 := by
            rw [hsw] at hsy
            omega
          obtain ⟨U, hU, hdr⟩ := hdanger₀
          obtain ⟨rr, dd, hpeelR, hUlev₂, hlrU, hrdd⟩ := hdr
          have hUX : U ≠ T := by
            rintro rfl
            have h1 := hUlev₂ b hbT
            omega
          have hRneX : R ≠ T := by
            rintro rfl
            omega
          refine hnfT ⟨R, hRmem, hRneX,
            ⟨U, hU, hUX, rr, dd, hpeelR, hUlev₂, hlrU, hrdd⟩,
            ⟨bR, hbR, cP, hplus, hcs, hsnb, by rw [hsw]; exact hbT⟩, ?_,
            hnogap R (hW.rsub R hRmem)⟩
          intro bR' hbR' cP' hplus' hcs' hsnb'
          rw [hother bR' hbR' cP' hplus' hcs' hsnb']
          exact hbT
      · refine Or.inl ⟨bR, hbR, cP, hplus, hcs, ?_⟩
        intro h
        rcases Finset.mem_insert.mp h with h | h
        · exact hsw h
        · exact hsnb h
    · exact absurd hseed' (hnogap R (hW.rsub R hRmem))
  have heligT : PeelEligibleB Ext schematic slices remaining T :=
    not_held_iff_elig.mp hnhT
  have hspanF : ∀ U ∈ remaining, U ≠ T → ¬ Begun σ U := by
    intro U hU _ hbeg
    exact hXout ((hW.span U hU hbeg) ▸ hU)
  by_cases hfin : (T \ insert b σ.built).Nonempty
  · refine ⟨b, remaining, hT, hbT, hbnb, hgT, heligT, Or.inl ⟨hfin, rfl⟩,
      hreserve remaining (fun U hU => hU), Or.inr hspanF, hnfT,
      Or.inr hroute, hguard, hcont, ?_, hesc'⟩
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
      hreserve _ (fun U hU => (List.mem_filter.mp hU).1), Or.inr hspanF, hnfT,
      Or.inr hroute, hguard, hcont, ?_, hesc'⟩
    intro T' hT' hne' hg' hnw' hHF hnh' hnf'
    have hgoodT' := hgood T' (hW.rsub T' hT')
    have hservT' : Serviceable schematic σ (T' \ σ.built) := by
      rcases hW.deliv T' hT' hg' with hD | hWt' | hH
      · rcases hD with hR | hC
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact hH.2
    have hserv' : Serviceable schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T' \ σ.built) :=
      hservT'.mono (Finset.subset_insert _ _) (fun p hp => hp)
    have harm1 : lvl T' ≤ b.y + 1 →
        Delivered schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
          (T ∩ insert b σ.built) (T' \ σ.built) := by
      intro hle
      obtain ⟨b', hb', sh', hfit', hclean'⟩ := hserv'
      obtain ⟨hb'T', -⟩ := Finset.mem_sdiff.mp hb'
      have hground' := hfit'.ground_of_pending habove hbSub' hW.scafEmpty hb'T'
        hgoodT'.sub (hT'un' T' hT' hne') hgoodT'.closed
      left
      refine ⟨b', hb', sh', hfit', hclean', ?_⟩
      rw [approachY_eq_of_ground hground']
      have := hgoodT'.lvl_lev b' hb'T'
      omega
    rcases hHF with hHeld | hFr
    · -- revived: the last holder was the served slice itself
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
            refine ⟨U, hU, r, dch, ?_, ?_, ?_, hrd⟩
            · rw [show lvl T' - 1 = y by omega]
              exact hr
            · intro q₂ hq₂
              have := hUlev q₂ hq₂
              omega
            · rw [show lvl T' - 1 = y by omega]
              exact hlr
          rcases hW.reserved T' hT' hdangerT' with
            ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed
          · exact hsnb (hg' bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          · exact hnogap T' (hW.rsub T' hT') hseed
    · -- thawed: the served slice was the ring's last foreign drain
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
          exact ⟨bR, hbR, cP, hplus, hcs, hT'un' T' hT' hne' cP.down hsT', hsT'⟩
        · intro bR hbR cP hplus hcs hsnb'
          exact hall bR hbR cP hplus hcs fun h1 => hsnb' (Finset.mem_insert_of_mem h1)
      obtain ⟨rR, dR, -, hXlev₂, -, -⟩ := hU₀X ▸ hdrU₀
      have h1 := hXlev₂ b hbT
      obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩ := hgex
      have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
      have h3 : cP.down.y = lvl T' := hgoodT'.lvl_lev cP.down hsT'
      exact harm1 (by omega)

/-- **Progress: the block menu is never empty.** In any block-level class state with
pending work, some conforming block is on the menu: the open span's next frontier cell
while a span is open, and otherwise the entry of the maximal-level unsuspended pending
slice — the bottom witness's suspension-freeness is `min_level_unsuspended` and
`bottom_thaw`, and the top witness's whole menu record is `entry_serve`. -/
theorem BlockSched.progress {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {X : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hnogap : ∀ R ∈ slices, ¬ GapSeeded Ext schematic slices R)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BlockSched Ext schematic slices remaining X σ)
    (hne : remaining ≠ []) :
    ∃ T b remaining',
      BlockConforming Ext schematic slices remaining remaining' σ T b := by
  classical
  by_cases hX : X ∈ remaining
  · obtain ⟨b, remaining', hc⟩ :=
      span_continue habove hext hgood hconnS hdisj hnogap hrkL hW hX
    exact ⟨X, b, remaining', hc⟩
  · obtain ⟨M, hM, hgM, heligM, hnwM, hminM⟩ := min_level_unsuspended hne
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
    obtain ⟨b, remaining', hc⟩ := entry_serve habove hext hgood hconnS hdisj hnogap
      hrkP hrkL hW hX hTr hgT hnwT hnhT hnfT (by
        intro T' hT' hg' hnw' hnh' hnf'
        have h1 := hTmax T' hT' ⟨hg', hnw', hnh', hnf'⟩
        have h2 := hminM T' hT'
        have h3 := hminM T hTr
        omega)
    exact ⟨T, b, remaining', hc⟩

/-- **Completion, block by block, for the whole conforming class.** From any block-level
class state, however the black-box strategy chooses among the menu blocks — `progress`
guarantees the menu is never empty, `step` re-establishes the invariant around any
choice with one more cell built — the physically executed, walk-justified run finishes
the schematic. The induction is on the unbuilt-cell count: every step is one block. -/
theorem BlockSched.complete {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hnogap : ∀ R ∈ slices, ¬ GapSeeded Ext schematic slices R)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (X : Finset Pos) (σ : State),
      (schematic \ σ.built).card ≤ n →
      BlockSched Ext schematic slices remaining X σ →
      ∃ es σ', WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = schematic ∧ blocky es := by
  intro n
  induction n with
  | zero =>
    intro remaining X σ hlen hW
    have hall : schematic ⊆ σ.built := by
      intro q hq
      by_contra hqb
      have h1 := Finset.card_pos.mpr ⟨q, Finset.mem_sdiff.mpr ⟨hq, hqb⟩⟩
      omega
    exact ⟨[], σ, .nil hW.inv, Finset.Subset.antisymm hW.builtSub hall, blocky_nil⟩
  | succ n ih =>
    intro remaining X σ hlen hW
    by_cases hne : remaining = []
    · subst hne
      have hall : schematic ⊆ σ.built := by
        intro q hq
        by_contra hqb
        obtain ⟨U, hU, -⟩ := hW.cover q hq hqb
        cases hU
      exact ⟨[], σ, .nil hW.inv, Finset.Subset.antisymm hW.builtSub hall, blocky_nil⟩
    · obtain ⟨T, b, remaining', hc⟩ := BlockSched.progress habove hext hgood hconnS
        hdisj hnogap hrkP hrkL hW hne
      obtain ⟨es₁, σ₁, hrun₁, hbl₁, hbuilt₁, hW₁⟩ :=
        BlockSched.step habove hext hgood hdisj hW hc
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
      obtain ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩ := ih remaining' T σ₁ hlen₁ hW₁
      exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, blocky_append hbl₁ hbl₂⟩

/-- The fresh escape at the first landing: the served slice's own leave corridor is
open in the pristine-plus-one-block world and extends across the slice's open top to
the placed entry's column. -/
theorem init_escape {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {T : Finset Pos} {bT : Pos}
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hTs : T ∈ slices)
    (hTlev : ∀ q ∈ T, q.y = lvl T)
    (hconnT : SliceConn T)
    (hbT : bT ∈ T) (hbschem : bT ∈ schematic) (h0T : 0 ≤ lvl T)
    (hdX : ∃ d, HasLeaveRank Ext schematic slices (lvl T + 1) T d) :
    EscapeCert Ext schematic ⟨insert bT ∅, ∅, bT.up⟩ := by
  classical
  obtain ⟨dT', hdT'⟩ := hdX
  obtain ⟨c, c', hfl, hadj, q₀, hq₀X, hq₀c⟩ := hdT'.1
  have hbSub₁ : insert bT (∅ : Finset Pos) ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbschem, Finset.empty_subset _⟩
  have hE : ∀ p ∈ erasedUpTo Ext schematic slices (lvl T + 1) dT',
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
  have htops' : ∀ p ∈ T, p.up ∉ insert bT (∅ : Finset Pos) ∧
      p.up.up ∉ insert bT (∅ : Finset Pos) := by
    intro p hp
    have h1 := hTlev p hp
    have h2 := hTlev bT hbT
    constructor
    · intro h
      rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact absurd h (Finset.notMem_empty _)
    · intro h
      rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact absurd h (Finset.notMem_empty _)
  have hopen' : ∀ p ∈ T,
      openCol (⟨insert bT ∅, ∅, bT.up⟩ : State) (lvl T + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hTlev p hp)]
      exact (htops' p hp).1
    · rw [colPos_upup_of_lev (hTlev p hp)]
      exact (htops' p hp).2
  have hesc0 : Escape Ext (⟨insert bT ∅, ∅, bT.up⟩ : State) (lvl T + 1) c :=
    hfl.escape (by omega) hbSub₁ hE hext
  have hescq₀ : Escape Ext (⟨insert bT ∅, ∅, bT.up⟩ : State) (lvl T + 1) q₀.col :=
    .step hesc0 (by rw [hq₀c]; exact hadj) (hopen' q₀ hq₀X)
  have hescw : Escape Ext (⟨insert bT ∅, ∅, bT.up⟩ : State) (lvl T + 1) bT.col :=
    escape_along_top hopen' (hconnT q₀ hq₀X bT hbT) hescq₀
  refine ⟨bT.up, bT.up.y, Climb.refl, le_refl _, Or.inl rfl, ?_⟩
  rw [Pos.up_col, show bT.up.y = lvl T + 1 by
    simp only [Pos.up_y]
    rw [hTlev bT hbT]]
  exact hescw

/-- Delivery of every other unlocked slice at the first landing: gateless slices are
ground-served beneath it, and what the entry itself unlocked seeds on the fresh block —
or waits on its pillar's blocker. -/
theorem init_deliv {schematic : Finset Pos}
    {slices : List (Finset Pos)} {T : Finset Pos} {bT : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hTs : T ∈ slices)
    (hbT : bT ∈ T) (hbschem : bT ∈ schematic) (h0T : 0 ≤ lvl T)
    (hbTy : bT.y = lvl T)
    (T' : Finset Pos) (hT's : T' ∈ slices) (hne : T' ≠ T)
    (hg'' : Gates schematic (insert bT ∅) T') :
    Delivered schematic ⟨insert bT ∅, ∅, bT.up⟩
        ((⟨insert bT ∅, ∅, bT.up⟩ : State).feet.y)
        (T ∩ (⟨insert bT ∅, ∅, bT.up⟩ : State).built)
        (T' \ (⟨insert bT ∅, ∅, bT.up⟩ : State).built) ∨
      Waiting schematic ⟨insert bT ∅, ∅, bT.up⟩
        (T' \ (⟨insert bT ∅, ∅, bT.up⟩ : State).built) := by
  classical
  have hbSub₁ : insert bT (∅ : Finset Pos) ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbschem, Finset.empty_subset _⟩
  have hT'nb : ∀ p ∈ T', p ∉ insert bT (∅ : Finset Pos) := by
    intro p hp h
    rcases Finset.mem_insert.mp h with rfl | h
    · exact Finset.disjoint_left.mp (hdisj.forall hT's hTs hne) hp hbT
    · exact absurd h (Finset.notMem_empty _)
  by_cases hgOld : ∀ b' ∈ T', ∀ q ∈ schematic, ¬ gateBox b' q
  · -- gateless: ground-served, in reach of the landing band
    left
    left
    obtain ⟨hlvl', b', hb', sh', hfit', hclean', happ', -⟩ :=
      ground_shape (σ := ⟨insert bT ∅, ∅, bT.up⟩) habove hbSub₁ rfl (hgood T' hT's)
        hgOld
    refine ⟨b', Finset.mem_sdiff.mpr ⟨hb', hT'nb b' hb'⟩, sh', hfit', hclean', ?_⟩
    rw [happ']
    change lvl T' ≤ bT.up.y
    simp only [Pos.up_y]
    omega
  · -- freshly unlocked by the entry itself: the seed shape rests on it
    push Not at hgOld
    obtain ⟨b₂, hb₂, q, hq, hgb⟩ := hgOld
    have hqb : q = bT := by
      have h1 := hg'' b₂ hb₂ q hq hgb
      rcases Finset.mem_insert.mp h1 with h | h
      · exact h
      · exact absurd h (Finset.notMem_empty _)
    subst hqb
    have hshield : ∀ c, gateBox c q →
        ¬ (⟨insert q ∅, ∅, q.up⟩ : State).solid c := by
      intro c hgc
      have hcy := gateBox_strictly_below hgc
      rintro (h | h | h)
      · omega
      · rcases Finset.mem_insert.mp h with rfl | h
        · omega
        · exact absurd h (Finset.notMem_empty _)
      · exact absurd h (Finset.notMem_empty _)
    have hgatesolid : ∀ b' ∈ T', ∀ q' ∈ schematic, gateBox b' q' →
        (⟨insert q ∅, ∅, q.up⟩ : State).solid q' :=
      fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg'' b' hb' q' hq' hgq'))
    have hqsolid : (⟨insert q ∅, ∅, q.up⟩ : State).solid q :=
      Or.inr (Or.inl (Finset.mem_insert_self _ _))
    obtain ⟨b₃, hb₃, sh₃, hfit₃, hsupp₃⟩ :=
      shape_fresh hgatesolid (hgood T' hT's).closed hshield hb₂ hqsolid hgb
    by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q' ∈ schematic, gateBox c q' →
        q' ∈ insert q (∅ : Finset Pos)
    · refine Or.inl (Or.inr ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hT'nb b₃ hb₃⟩, sh₃,
        hfit₃, hcl, Or.inl ?_⟩)
      rw [hsupp₃]
      exact Finset.mem_inter.mpr ⟨hbT, Finset.mem_insert_self _ _⟩
    · right
      push Not at hcl
      obtain ⟨c, hc', q', hq', hgq', hq'nb⟩ := hcl
      exact ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hT'nb b₃ hb₃⟩, sh₃, hfit₃, c, hc', q', hq',
        hgq', hq'nb⟩

/-- **The first block, from the exterior start.** In the pristine state a minimal-level
unsuspended slice is gateless, ground-seeded, and served clean off the terrain
(`ground_shape`): the run walks in from the exterior along the slice's own reach
corridor, mounts, and places its entry block alone. The landing state carries the full
block-level class invariant — every other unlocked slice is ground-served beneath the
landing, fresh unlocks rest on the placed block, and the escape certificate runs down
the slice's own leave corridor — and `BlockSched.complete` takes it from there. -/
theorem BlockSched.init {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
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
    ∃ (T : Finset Pos) (remaining' : List (Finset Pos)) (es : List Event) (σ₁ : State),
      WalkRun Ext schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ₁ ∧ blocky es ∧
      BlockSched Ext schematic slices remaining' T σ₁ := by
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
  have hnfT : ¬ Frozen Ext schematic slices slices σ₀.built T :=
    bottom_thaw hgood (fun S hS => hS) hTs hminT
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
  have hbSub₁ : insert bT (∅ : Finset Pos) ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbschem, Finset.empty_subset _⟩
  have hbegun₁ : ∀ U ∈ slices, Begun (⟨insert bT ∅, ∅, bT.up⟩ : State) U → U = T := by
    intro U hU hbeg
    obtain ⟨p, hpU, hpb⟩ := hbeg
    rcases Finset.mem_insert.mp hpb with rfl | h
    · by_contra hne'
      exact Finset.disjoint_left.mp (hdisj.forall hU hTs hne') hpU hbT
    · exact absurd h (Finset.notMem_empty _)
  by_cases hfin : (T \ insert bT (∅ : Finset Pos)).Nonempty
  case neg =>
    -- the entry completed a singleton slice
    refine ⟨T, slices.filter (· ≠ T), es₂, _, hrun, hbl₂, ?_⟩
    have hTsingle : ∀ p ∈ T, p = bT := by
      intro p hp
      by_contra hpne
      refine hfin ⟨p, Finset.mem_sdiff.mpr ⟨hp, ?_⟩⟩
      intro h
      rcases Finset.mem_insert.mp h with h | h
      · exact hpne h
      · exact absurd h (Finset.notMem_empty _)
    refine ⟨hrun.last_inv, hbSub₁, rfl, ?_, ?_, fun U hU => (List.mem_filter.mp hU).1,
      hdisj.sublist List.filter_sublist, ?_, ?_, ?_, ?_, ?_, ?_, ?_,
      ⟨bT, hbT, rfl, Finset.mem_insert_self _ _, hTs⟩, ?_, ?_, ?_⟩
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
      intro W hWs hbeg y r hr U hU' hUW dd hch
      have hWT := hbegun₁ W hWs hbeg
      subst hWT
      exact heligT y r hr U (List.mem_filter.mp hU').1 hUW dd hch
    · -- reserved: the completed singleton holds no pending charge against anyone
      intro R hRr hdanger
      have hRs : R ∈ slices := (List.mem_filter.mp hRr).1
      by_cases hdir : ∃ b' ∈ R, ∃ c, inPlus b' c ∧ c.down ∈ schematic ∧ c.down ≠ bT
      · obtain ⟨b', hb', c, hplus, hcs, hcne⟩ := hdir
        refine Or.inl ⟨b', hb', c, hplus, hcs, ?_⟩
        intro h
        rcases Finset.mem_insert.mp h with h | h
        · exact hcne h
        · exact absurd h (Finset.notMem_empty _)
      · exfalso
        push Not at hdir
        by_cases hall : ∃ b' ∈ R, ∃ c, inPlus b' c ∧ c.down ∈ schematic
        · -- the only direct support is the placed block: `R` was frozen pristine
          obtain ⟨b', hb', c, hplus, hcs⟩ := hall
          have hceq := hdir b' hb' c hplus hcs
          obtain ⟨U, hU', hdr⟩ := hdanger
          obtain ⟨rr, dd, hpeelR, hUlev₂, hlrU, hrdd⟩ := hdr
          have hsy := reserved_below hb' (hgood R hRs).lvl_lev hplus
          have hRlvl : lvl R = lvl T + 1 := by
            rw [hceq] at hsy
            omega
          have hUT : U ≠ T := by
            rintro rfl
            have h1 := hUlev₂ bT hbT
            omega
          have hRT : R ≠ T := by
            rintro rfl
            omega
          refine hnfT ⟨R, hRs, hRT,
            ⟨U, (List.mem_filter.mp hU').1, hUT, rr, dd, hpeelR, hUlev₂, hlrU, hrdd⟩,
            ⟨b', hb', c, hplus, hcs, hun₀ _, by rw [hceq]; exact hbT⟩, ?_,
            hnogap R hRs⟩
          intro bR' hbR' cP' hplus' hcs' _
          rw [hdir bR' hbR' cP' hplus' hcs']
          exact hbT
        · -- no direct support anywhere: the ring is gap-seeded, excluded
          push Not at hall
          obtain ⟨U, hU', hdr⟩ := hdanger
          obtain ⟨rr, dd, hpeelR, hUlev₂, -, -⟩ := hdr
          refine hnogap R hRs (no_direct_support_seeded (hgood R hRs) (hconnS R hRs)
            hRs ?_ hpeelR hall)
          obtain ⟨u, hu⟩ := (hgood U (List.mem_filter.mp hU').1).nonempty
          have h1 := hUlev₂ u hu
          have h2 := habove u ((hgood U (List.mem_filter.mp hU').1).sub u hu)
          omega
    · -- begun gates
      intro U hU' hbeg
      have := hbegun₁ U ((List.mem_filter.mp hU').1) hbeg
      subst this
      exact absurd hU' (by
        intro h
        have := (List.mem_filter.mp h).2
        simp at this)
    · -- span
      intro U hU' hbeg
      exact hbegun₁ U ((List.mem_filter.mp hU').1) hbeg
    · -- span tops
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
    · -- openNF: the completed slice is out of the pending list
      intro hT'
      exact absurd ((List.mem_filter.mp hT').2) (by simp)
    · -- feet standability atop the fresh block
      refine ⟨?_, ?_, ?_⟩
      · rw [show (⟨insert bT ∅, ∅, bT.up⟩ : State).feet.down = bT from Pos.up_down bT]
        exact Or.inr (Or.inl (Finset.mem_insert_self _ _))
      · rintro (h | h | h)
        · simp only [Pos.up_y] at h
          have := habove bT hbschem
          omega
        · rcases Finset.mem_insert.mp h with heq | h
          · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
          · exact absurd h (Finset.notMem_empty _)
        · exact absurd h (Finset.notMem_empty _)
      · rintro (h | h | h)
        · simp only [Pos.up_y] at h
          have := habove bT hbschem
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
      rcases init_deliv habove hgood hdisj hTs hbT hbschem h0T hbTy T'
        ((List.mem_filter.mp hT'r).1) hT'ne hg'' with h | h
      · exact Or.inl h
      · exact Or.inr (Or.inl h)
  case pos =>
    refine ⟨T, slices, es₂, _, hrun, hbl₂, ?_⟩
    refine ⟨hrun.last_inv, hbSub₁, rfl, ?_, ?_, fun U hU => hU, hdisj, fun S hS =>
      Or.inl hS, ?_, ?_, ?_, ?_, ?_, ?_, ⟨bT, hbT, rfl, Finset.mem_insert_self _ _, hTs⟩,
      ?_, ?_, ?_⟩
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
      intro W hWs hbeg y r hr U hU hUW dd hch
      have hWT := hbegun₁ W hWs hbeg
      subst hWT
      exact heligT y r hr U hU hUW dd hch
    · -- reserved
      intro R hRr hdanger
      by_cases hdir : ∃ b' ∈ R, ∃ c, inPlus b' c ∧ c.down ∈ schematic ∧ c.down ≠ bT
      · obtain ⟨b', hb', c, hplus, hcs, hcne⟩ := hdir
        refine Or.inl ⟨b', hb', c, hplus, hcs, ?_⟩
        intro h
        rcases Finset.mem_insert.mp h with h | h
        · exact hcne h
        · exact absurd h (Finset.notMem_empty _)
      · exfalso
        push Not at hdir
        by_cases hall : ∃ b' ∈ R, ∃ c, inPlus b' c ∧ c.down ∈ schematic
        · obtain ⟨b', hb', c, hplus, hcs⟩ := hall
          have hceq := hdir b' hb' c hplus hcs
          obtain ⟨U, hU', hdr⟩ := hdanger
          obtain ⟨rr, dd, hpeelR, hUlev₂, hlrU, hrdd⟩ := hdr
          have hsy := reserved_below hb' (hgood R hRr).lvl_lev hplus
          have hRlvl : lvl R = lvl T + 1 := by
            rw [hceq] at hsy
            omega
          have hUT : U ≠ T := by
            rintro rfl
            have h1 := hUlev₂ bT hbT
            omega
          have hRT : R ≠ T := by
            rintro rfl
            omega
          refine hnfT ⟨R, hRr, hRT,
            ⟨U, hU', hUT, rr, dd, hpeelR, hUlev₂, hlrU, hrdd⟩,
            ⟨b', hb', c, hplus, hcs, hun₀ _, by rw [hceq]; exact hbT⟩, ?_,
            hnogap R hRr⟩
          intro bR' hbR' cP' hplus' hcs' _
          rw [hdir bR' hbR' cP' hplus' hcs']
          exact hbT
        · push Not at hall
          obtain ⟨U, hU', hdr⟩ := hdanger
          obtain ⟨rr, dd, hpeelR, hUlev₂, -, -⟩ := hdr
          refine hnogap R hRr (no_direct_support_seeded (hgood R hRr) (hconnS R hRr)
            hRr ?_ hpeelR hall)
          obtain ⟨u, hu⟩ := (hgood U hU').nonempty
          have h1 := hUlev₂ u hu
          have h2 := habove u ((hgood U hU').sub u hu)
          omega
    · -- begun gates
      intro U hU hbeg
      have := hbegun₁ U hU hbeg
      subst this
      exact Gates.mono (Finset.empty_subset _) hgT
    · -- span
      intro U hU hbeg
      exact hbegun₁ U hU hbeg
    · -- span tops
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
    · -- openNF: a fresh freeze would pull back to the pristine state
      intro hT' hFr
      obtain ⟨R, hRr, hRT, ⟨U, hU', hUT, hdr⟩, ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT⟩,
        hall, hnseed⟩ := hFr
      refine hnfT ⟨R, hRr, hRT, ⟨U, hU', hUT, hdr⟩,
        ⟨bR, hbR, cP, hplus, hcs, hun₀ _, hsT⟩, ?_, hnseed⟩
      intro bR' hbR' cP' hplus' hcs' _
      rcases eq_or_ne cP'.down bT with heq | hne'
      · rw [heq]
        exact hbT
      · refine hall bR' hbR' cP' hplus' hcs' ?_
        intro h
        rcases Finset.mem_insert.mp h with h | h
        · exact hne' h
        · exact absurd h (Finset.notMem_empty _)
    · -- feet standability atop the fresh block
      refine ⟨?_, ?_, ?_⟩
      · rw [show (⟨insert bT ∅, ∅, bT.up⟩ : State).feet.down = bT from Pos.up_down bT]
        exact Or.inr (Or.inl (Finset.mem_insert_self _ _))
      · rintro (h | h | h)
        · simp only [Pos.up_y] at h
          have := habove bT hbschem
          omega
        · rcases Finset.mem_insert.mp h with heq | h
          · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
          · exact absurd h (Finset.notMem_empty _)
        · exact absurd h (Finset.notMem_empty _)
      · rintro (h | h | h)
        · simp only [Pos.up_y] at h
          have := habove bT hbschem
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
      · rcases init_deliv habove hgood hdisj hTs hbT hbschem h0T hbTy T' hT'r hTT
          hg'' with h | h
        · exact Or.inl h
        · exact Or.inr (Or.inl h)

end Builder
