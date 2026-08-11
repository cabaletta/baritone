import Progress

/-!
# The per-block chooser: interleaving across slices

The braid scheduler (`Braid.lean`) works at block granularity: any true mid-fill state —
several slices may be begun at once — and a menu of individual blocks, the entry of a
conforming untouched slice or any accessible next block of a begun one, arbitrarily
interleaved. Each menu step is one `placeBlock`, reached by an `AccessibleFrom` route
from the state's own feet (`access_place`), and lands atop the fresh block. This file
holds the block-granular vocabulary and corridor facts that scheduler consumes.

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

/-- **The begun-slice ledger discipline.** Every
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
cannot reconstruct, the model twin of the Java planner's `escapeStance`/`escapeY`,
narrowed (the recorded class-narrowing, 2026-07-22) to the validator's own ambient
"never stuck" assert: from the state's feet a climb reaches an exit stance whose
corridor is flood-open to the exterior at the stance's own plane — flat, at or above
the feet. No proof in the tower ever constructed the raised at-feet-jump plane, and
Java's one raised window (`escapeY = stance.y + 1`, right after a descend-onto arrival)
closes at the very next placement, so the post-placement states the menu judges always
carry the flat form; the raised arm survives only in `AccessibleFrom`'s exit, where the
guard genuinely speaks it. Every return maneuver a menu step needs departs through this
exit (`EscapeCert.exit_run`). -/
def EscapeCert (Ext : ℤ × ℤ → Prop) (σ : State) : Prop :=
  ∃ e, Climb σ σ.feet e ∧ σ.feet.y ≤ e.y ∧ Escape Ext σ e.y e.col

/-- **The certificate's exit, executed.** A certificate yields a blocky run — the climb
alone — to an exit whose feet plane carries the escape corridor. The landing state
keeps the built set and the scaffolds; only the feet move. -/
theorem EscapeCert.exit_run {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    (hI : Inv schematic σ)
    (hcert : EscapeCert Ext σ) :
    ∃ (es : List Event) (ex : Pos),
      WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, ex⟩ ∧ blocky es ∧
      σ.feet.y ≤ ex.y ∧ Escape Ext σ ex.y ex.col := by
  obtain ⟨e, hclimb, hfe, hesc⟩ := hcert
  obtain ⟨es₁, hrun₁, hbl₁⟩ := climb_run (Ext := Ext) hI hclimb
  exact ⟨es₁, e, hrun₁, hbl₁, hfe, hesc⟩

/-! ## Transport lemmas: what a single placement cannot disturb -/

/-- Begun-ness is monotone in the built set. -/
theorem Begun.mono {σ σ' : State} {T : Finset Pos}
    (hbuilt : σ.built ⊆ σ'.built) (h : Begun σ T) : Begun σ' T := by
  obtain ⟨q, hq, hqb⟩ := h
  exact ⟨q, hq, hbuilt hqb⟩

/-- A block outside `t` leaves `t`'s remainder untouched. -/
theorem sdiff_insert_of_notMem {t s : Finset Pos} {b : Pos} (hb : b ∉ t) :
    t \ insert b s = t \ s := by
  ext q
  simp only [Finset.mem_sdiff, Finset.mem_insert, not_or]
  exact ⟨fun ⟨hq, _, h2⟩ => ⟨hq, h2⟩, fun ⟨hq, h2⟩ => ⟨hq, fun h => hb (h ▸ hq), h2⟩⟩

/-- Gates are monotone in the built set. -/
theorem Gates.mono {schematic built built' T : Finset Pos}
    (h : built ⊆ built') (hg : Gates schematic built T) : Gates schematic built' T :=
  ⟨fun b hb q hq hgq => h (hg.1 b hb q hq hgq), hg.2⟩

/-- The two cells above an unbuilt schematic block are unbuilt: a built cell there would
carry the block in its own gate box. -/
theorem tops_air_of_unbuilt {schematic : Finset Pos} {σ : State} {b : Pos}
    (hI : Inv schematic σ) (hb : b ∈ schematic) (hnb : b ∉ σ.built) :
    b.up ∉ σ.built ∧ b.up.up ∉ σ.built := by
  refine ⟨fun h => ?_, fun h => ?_⟩
  · exact hnb (hI.gateSound b.up (Or.inl h) b hb (by simpa using gateBox_down b.up))
  · exact hnb (hI.gateSound b.up.up (Or.inl h) b hb (by simpa using gateBox_downDown b.up.up))

/-! ## The class step -/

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
    EscapeCert Ext ⟨insert bT ∅, ∅, bT.up⟩ := by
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
  refine ⟨bT.up, Climb.refl, le_refl _, ?_⟩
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
      have h1 := hg''.1 b₂ hb₂ q hq hgb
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
      fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg''.1 b' hb' q' hq' hgq'))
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

end Builder
