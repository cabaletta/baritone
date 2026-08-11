import Interleave

/-!
# The stack braid: co-open slices across levels, interleaved block by block

`Interleave.lean` proves the per-block chooser for one open span at a time. This file
widens the proven class to the **stack braid**: any number of slices may be open at
once — freely interleaved at the stack's top plane, held open below it while towers
rise over completed ground — with fresh slices entered mid-braid at or above every
begun slice's level. The single-span prefix `X ∩ built` generalizes to the **window**
`W` — the cells placed since the current level opened — whose fresh `+1`/`+2` unlocks
ride window cells with their corridors carried; a begun slice's own top stays provably
open (`opensTops`, preserved because begun footprints never overlap, `stackSep`), so
its frontier is re-entered from any height along its own leave corridor, `Walk` being
descent-friendly. Two named fields narrow the class against the checker:
`braid` (placements sit at or above every begun slice — the maxY discipline the guards
impose anyway) and `entrySeal` (a slice may not *begin* while its footprint overlaps a
begun slice's columns — the Java-implicit "serve above only what's complete below").
Both are satisfied by Java's plans *exactly*, not merely implicitly: the proximity
unlock is slice-granular, so a dependent of a begun slice is still locked, and its
cells over the begun prefix are ungated until the blocker completes — Java never
builds over a still-open slice at all.

That same slice-granularity is the born-above story. A slice with cells one or two
directly above a begun slice's columns (**`SealedOn`**) owes no delivery arm — Java has
not minted its work — and it is provably never begun and never enterable, so it rides
`deliv` as a suspension alongside `Waiting` and `Held ∨ Frozen`. Its debt comes due at
the placement that completes its blocker (Java's forced connection,
`Planner.handleProximityUnlock`, the conforming `unseals` field): a depth-one
dependent re-lands as a plain `WalkReach` with plane equality; a depth-two dependent
is Java's pillar class (`Planner.diagonalPillar`) — still `Waiting` when its pillar
cell is gated on unbuilt schematic (`dependSliceOnScaffold`), and otherwise a **parked
rider**: `ContB`'s anchor admits a direct pin `(support).y + 1 = plane` beside the two
window forms, the corridor carried along the completed blocker's open top, and the
rider's usual consumer serves it — `walk_in` lands the feet on the support and
`placeEntryBlock`'s pillar shapes jump-place the transient scaffold at the feet and
break it behind. The checker's delivery-pillar footing is the persistent rendering of
the same axis; the braid's in-run pillars never outlive a placement.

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
span-tower thaw machinery applies. A ring that carries its own wake (`GapSeeded` — no
direct support anywhere, the seed two below) rides the reserve's own wake arm while
its drains pend and re-lands at its last drain's completion as a parked rider: the
seed shape — gap at the ring's own column, the two-tall diagonal pillar at a free side
column — is pinned at the landing plane, its corridor the head-band flood of the
ring's own rank, clean because the ring was not waiting. The thaw invariant needs the
already-proved anchor-height equality, not a route for every geometric pillar fit.

Its driver is the **scaffold-free** induction (`complete_flat`). Scaffold-freeness is
self-sustaining here — a block step keeps the scaffold set verbatim, and while nothing
stands `deliv`'s pillar arm is dead, so every unsuspended slice is delivered outright and
the selection lands on a block item every time. The pillar tier is nonetheless
*dispatchable* at `σ.scaf = ∅` (`braid_mint` and `mint_guard` place the first pillar
themselves, the item's guard read at its own post-state, `Pillared.mono_scaf_insert`); it
is simply never the offer while the class delivers. That same dead arm settles the
anchor-born pillared mint. When the mint is served from the mint's PILLAR BASE, its
certified route (`BaseRoute`) reads: the base is the fit's lowest cell, standing on the
fit's own support one plane under the re-locked slice and never above the player's feet,
and it is reached by a navmesh climb to the exit stance followed by a non-ascending
travel leg — Java's `scaffoldOnto` when it reaches the base itself, and its DEFERRAL's
own `RETURN_MANEUVER_TO` when it does not. `braid_mint_based` serves the mint from that
route and one jump-place, exactly as `scaffoldOnto` raises a pillar bottom-up.
-/

namespace Builder

/-- The window after placing `b`: `b` joins, and the old window survives exactly when the
placement stays at its level — at a level change the filter empties and the fresh block
opens a new window alone. -/
def windowStep (W : Finset Pos) (b : Pos) : Finset Pos :=
  insert b (W.filter (fun q => q.y = b.y))

theorem mem_windowStep_self {W : Finset Pos} {b : Pos} : b ∈ windowStep W b :=
  Finset.mem_insert_self _ _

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

/-- **The sealed suspension** — the braid rendering of Java's slice-granular proximity
lock. Slice `T` is sealed when some pending, begun slice owns a schematic gate cell of
`T` — `SliceManager`'s `gatesRemaining > 0`, read at a `Gates`-true state: an unbuilt
owner's cell already fails `Gates`, and a built cell's owner is `Begun`, so within the
menu's domain this is exactly "some gating slice is incomplete". Its Java work has not
been minted (`Planner.handleProximityUnlock` fires only at the last gating slice's
*completion*), so it owes no delivery arm. A sealed slice is provably never begun
(`javaGatesInv`) and never entered (`entrySeal` — the same discipline seen from the
menu), and it unseals exactly at the placement that completes its last blocker, where
the feet stand atop the completed surface — Java's forced connection: the delivering
shape's support IS the witness gate cell (`direct`/`gap` when it sits under `T`'s own
column, `diag1`/`diag2` under a plus-side column — `Planner.diagonalPillar`, whose
support must be a block of the just-completed slice). -/
def SealedOn (σ : State) (remaining : List (Finset Pos)) (T : Finset Pos) : Prop :=
  ∃ C ∈ remaining, C ≠ T ∧ Begun σ C ∧ ∃ p ∈ T, ∃ q ∈ C, gateBox p q

/-- The own-column arm of `SealedOn`: the begun blocker holds a cell one or two
directly beneath a block of `T`. This is the form the checker's `Data.sealed` computes
(`sealed_iff`); the plus-side arm is what `Data.javaGatesOk` renders on top of it, and
the two conjuncts jointly read exactly `¬ SealedOn` at a `gatesOk`-true slice. -/
def SealedOnCol (σ : State) (remaining : List (Finset Pos)) (T : Finset Pos) : Prop :=
  ∃ C ∈ remaining, C ≠ T ∧ Begun σ C ∧ ∃ p ∈ T, p.down ∈ C ∨ p.down.down ∈ C

/-- An own-column seal is a seal: the pair under `T`'s own column is in the gate box. -/
theorem SealedOnCol.toSealedOn {σ : State} {remaining : List (Finset Pos)}
    {T : Finset Pos} (h : SealedOnCol σ remaining T) : SealedOn σ remaining T := by
  obtain ⟨C, hC, hne, hbeg, p, hp, hd | hd⟩ := h
  · exact ⟨C, hC, hne, hbeg, p, hp, p.down, hd, gateBox_down p⟩
  · exact ⟨C, hC, hne, hbeg, p, hp, p.down.down, hd, gateBox_downDown p⟩

/-- Gate-box disjointness at one block, projected to its own column — the adapter from
the widened ∀-form to the two cells `opensTops`-style facts read. -/
theorem gate_disjoint_cols {p : Pos} {C : Finset Pos}
    (h : ∀ q ∈ C, ¬ gateBox p q) : p.down ∉ C ∧ p.down.down ∉ C :=
  ⟨fun hq => h p.down hq (gateBox_down p), fun hq => h p.down.down hq (gateBox_downDown p)⟩

/-- A seal witnessed over a filtered list is a seal over the full list: the blocker
survives the projection. -/
theorem SealedOn.of_filter {σ : State} {remaining : List (Finset Pos)}
    {p : Finset Pos → Bool} {T : Finset Pos}
    (h : SealedOn σ (remaining.filter p) T) : SealedOn σ remaining T := by
  obtain ⟨C, hC, hCne, hbeg, q, hq, hd⟩ := h
  exact ⟨C, (List.mem_filter.mp hC).1, hCne, hbeg, q, hq, hd⟩

theorem not_sealedOn_iff {σ : State} {remaining : List (Finset Pos)} {T : Finset Pos} :
    ¬ SealedOn σ remaining T ↔
      ∀ C ∈ remaining, C ≠ T → Begun σ C → ∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q := by
  constructor
  · intro h C hC hne hbeg p hp q hq hgq
    exact h ⟨C, hC, hne, hbeg, p, hp, q, hq, hgq⟩
  · rintro h ⟨C, hC, hne, hbeg, p, hp, q, hq, hgq⟩
    exact h C hC hne hbeg p hp q hq hgq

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

/-- **The scaffold pin** — the stance sits ONE ABOVE the delivery plane, atop a
standing scaffold that rests on the built footprint: Java's already-placed pillar,
entered by walking the footprint's open top and one ascending navmesh move (the
existing `Step.climb` — no new physics). `nb` is the climb's source stance: a built
cell cardinally beside the scaffold whose top row is genuinely clear, carrying its own
corridor at the plane. Vacuous while runs are scaffold-free; the pillar port's
obstruction states (a fit converted over a stale pillar) deliver through it. -/
def ScafPin (Ext : ℤ × ℤ → Prop) (σ : State) (h : ℤ) (s : Pos) : Prop :=
  s.y = h ∧ s ∈ σ.scaf ∧ s.down ∈ σ.built ∧
  ∃ nb ∈ σ.built, nb.y + 1 = h ∧ colAdj nb.col s.col ∧
    ¬ σ.solid nb.up ∧ ¬ σ.solid nb.up.up ∧ ¬ σ.solid nb.up.up.up ∧
    Escape Ext σ h nb.col

/-- **The continuation arm of braid delivery, corridor in hand.** A clean fitting shape
riding the window (`Cont` re-anchored), bundled with the escape corridor at the delivery
plane that reaches its stance column. The span tower re-derives this corridor at
consumption from the seed slice's live leave charge; a completed seed's charge is gone,
so the braid *carries* the corridor — born with the unlock, stable across the window.
The third anchor is the **parked-pillar pin**: the stance sits directly at the delivery
plane (`(support).y + 1 = h`) with no window membership at all — the arm a freshly
unsealed depth-two dependent carries, its support a cell of the completed blocker and
its corridor the blocker's own fresh leave corridor along its open top. -/
def ContB (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State) (h : ℤ)
    (P R : Finset Pos) : Prop :=
  ∃ b ∈ R, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    (sh.support b ∈ P ∨ (∃ x ∈ P, ∃ d ∈ dirs, sh.support b = x.side d) ∨
      ((sh.support b).y + 1 = h ∨
        (ScafPin Ext σ h (sh.support b) ∧ sh.cells b = []))) ∧
    Escape Ext σ h (sh.support b).col

/-- **The mint-touch arm** — the far-deep thaw's delivery form, narrowed to the fit:
the serve Java's return schedule was observed taking. The pending remainder sits one
above the corridor plane and holds a clean mint fit whose bottom pillar cell — the
footed entry, its underside the fit's own support and the per-shape entry stance
(`(sh.support b).up = c₀` for every pillar form) — grounds AT the corridor plane with
a live corridor cardinally adjacent to its column: the walk returns in level and the
entry jump-places (`ShapeFits.placeEntryBlock`). A `diag1` fit
never carries this arm (its cell sits one above the plane); it is served raised.
Everything else the service needs — ascent and descent
clearances, stance footing — is re-derivable from `Inv`/`Gates`/pendency alone.
Like `Ripe`'s wake form, the arm has no transport life: below-plane placements carry
its corridor by `escape_mono_built_below`, any placement at or above the plane
supersedes it through its own certificate's exit arithmetic, and serving or beginning
the slice ends it — its lifetime is bounded by the very next step's certificate. -/
def MintTouch (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State) (h : ℤ)
    (R : Finset Pos) : Prop :=
  (∀ q ∈ R, q.y = h + 1) ∧
  ∃ b ∈ R, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    ∃ c₀ rest, sh.cells b = c₀ :: rest ∧ c₀.y = h ∧
      ∃ ct, Escape Ext σ h ct ∧ colAdj ct c₀.col

/-- The mint-touch arm survives a schematic placement strictly below its plane and off
its slice: the corridor by `escape_mono_built_below`, the fit because mint cells are
non-schematic and the support only accretes, the footprint by disjointness. -/
theorem MintTouch.mono_insert {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {h : ℤ} {T : Finset Pos} {w : Pos}
    (hw : w ∈ schematic) (hwy : w.y < h) (hwT : w ∉ T)
    (hm : MintTouch Ext schematic σ h (T \ σ.built)) :
    MintTouch Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ h
      (T \ insert w σ.built) := by
  obtain ⟨hlev, b, hb, sh, hfit, hclean, c₀, rest, hcells, hcy, ct, hesc, hadj⟩ := hm
  have hR : T \ insert w σ.built = T \ σ.built := by
    ext p
    simp only [Finset.mem_sdiff, Finset.mem_insert]
    constructor
    · rintro ⟨hpT, hpn⟩
      exact ⟨hpT, fun hb' => hpn (Or.inr hb')⟩
    · rintro ⟨hpT, hpn⟩
      refine ⟨hpT, ?_⟩
      rintro (rfl | hb')
      · exact hwT hpT
      · exact hpn hb'
  rw [hR]
  have hmono : ∀ p ∈ (⟨insert w σ.built, σ.scaf, w.up⟩ : State).built, p ∉ σ.built →
      p.y < h := by
    intro p hp hnp
    rcases Finset.mem_insert.mp hp with rfl | h0
    · exact hwy
    · exact absurd h0 hnp
  refine ⟨hlev, b, hb, sh, ⟨hfit.hdir, ?_, ?_⟩, ?_, c₀, rest, hcells, hcy,
    ct, escape_mono_built_below hmono hesc, hadj⟩
  · exact State.solid_mono (σ := σ) (σ' := ⟨insert w σ.built, σ.scaf, w.up⟩)
      (Finset.subset_insert _ _) Finset.Subset.rfl hfit.hsupp
  · intro c hc
    have hfree := hfit.hcells c hc
    refine ⟨?_, hfree.2⟩
    rintro (h0 | h0 | h0)
    · exact hfree.1 (Or.inl h0)
    · rcases Finset.mem_insert.mp h0 with rfl | h0
      · exact hfree.2 hw
      · exact hfree.1 (Or.inr (Or.inl h0))
    · exact hfree.1 (Or.inr (Or.inr h0))
  · exact fun c hc q' hq' hg => Finset.mem_insert_of_mem (hclean c hc q' hq' hg)

/-- Braid delivery of a remainder at plane `h`, anchored at window `P`: a clean fitting
stance at or below `h`, or a window rider with its corridor, or an anchor-near
mint-touch fit — the remainder one above the plane with a live corridor beside its
fit's bottom cell (`MintTouch`, the far-deep thaw's landing form rendered at the
window plane). -/
def DeliveredB (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State) (h : ℤ)
    (P R : Finset Pos) : Prop :=
  WalkReach schematic σ R h ∨ ContB Ext schematic σ h P R ∨
    MintTouch Ext schematic σ h R

/-- Every delivery arm carries the same clean fitting shape. -/
theorem DeliveredB.serviceable {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ : State} {h : ℤ} {P R : Finset Pos}
    (hd : DeliveredB Ext schematic σ h P R) : Serviceable schematic σ R := by
  rcases hd with hR | hC | hM
  · obtain ⟨b, hb, sh, hfit, hclean, -⟩ := hR
    exact ⟨b, hb, sh, hfit, hclean⟩
  · obtain ⟨b, hb, sh, hfit, hclean, -, -⟩ := hC
    exact ⟨b, hb, sh, hfit, hclean⟩
  · obtain ⟨-, b, hb, sh, hfit, hclean, -⟩ := hM
    exact ⟨b, hb, sh, hfit, hclean⟩

/-- Walk-reachability weakens along the plane. -/
theorem WalkReach.le {schematic : Finset Pos} {σ : State} {T : Finset Pos} {h h' : ℤ}
    (hh : h ≤ h') (hw : WalkReach schematic σ T h) : WalkReach schematic σ T h' := by
  obtain ⟨b, hb, sh, hf, hcl, hle⟩ := hw
  exact ⟨b, hb, sh, hf, hcl, le_trans hle hh⟩

/-- The approach band of any shape sits within two planes of its own support: ground
stances are entered level with the block and a side stance one above, while the support
lies at most two below the block (`Shape.support`). -/
theorem approachY_le_support {sh : Shape} {b : Pos} :
    approachY sh b ≤ (sh.support b).y + 2 := by
  cases sh <;>
    simp only [approachY, Shape.support, Pos.down_y, Pos.side_y] <;> omega

/-- The stepped window always sits one under the landing plane, with no level premise
on the old window at all: the filter keeps exactly the landing's level. -/
theorem windowStep_lev {W : Finset Pos} {b : Pos} :
    ∀ q ∈ windowStep W b, q.y + 1 = b.y + 1 := by
  intro q hq
  rcases Finset.mem_insert.mp hq with rfl | hq
  · rfl
  · have := (Finset.mem_filter.mp hq).2
    omega

/-- A shape with no pillar cells is entered exactly one over its support: `direct` from
below, `lateral` from the side, and every pillar form has cells. -/
theorem approachY_eq_support_of_cells_nil {sh : Shape} {b : Pos}
    (hcells : sh.cells b = []) : approachY sh b = (sh.support b).y + 1 := by
  cases sh with
  | direct =>
    change b.y = b.down.y + 1
    simp only [Pos.down_y]
    omega
  | lateral d =>
    change b.y + 1 = (b.side d).y + 1
    simp only [Pos.side_y]
  | gap => simp [Shape.cells] at hcells
  | diag1 d => simp [Shape.cells] at hcells
  | diag2 d => simp [Shape.cells] at hcells

/-- **The raise absorption** — every delivery arm at a window-bearing plane `h₀`
collapses to the corridor-free `WalkReach` at any strictly higher plane: the window
anchors pin a fit's support within one plane of `h₀ - 1` (`approachY_le_support`), the
plane anchor and the scaffold pin say the same directly (a pin's shape has no cells,
so its approach is exactly the pin plane plus one), and a mint-touch fit's own block
sits at `h₀ + 1`, its pillar forms entered level with it. This is the retained-arm
arithmetic generalized: obligations concluded at a certified plane at or above the
serve-derived one are never harder, and strictly above it they are corridor-free. -/
theorem DeliveredB.raise {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {h₀ h : ℤ} {P P' R : Finset Pos}
    (hP : ∀ q ∈ P, q.y + 1 = h₀) (hh : h₀ + 1 ≤ h)
    (hd : DeliveredB Ext schematic σ h₀ P R) :
    DeliveredB Ext schematic σ h P' R := by
  rcases hd with hR | hC | hM
  · exact Or.inl (WalkReach.le (by omega) hR)
  · obtain ⟨b, hb, sh, hfit, hclean, hanchor, -⟩ := hC
    refine Or.inl ⟨b, hb, sh, hfit, hclean, ?_⟩
    have happ := approachY_le_support (sh := sh) (b := b)
    rcases hanchor with h1 | ⟨x, hx, d, hd', heq⟩ | h1 | ⟨⟨hsy, -⟩, hcnil⟩
    · have := hP _ h1
      omega
    · have h2 := hP x hx
      have h3 : (sh.support b).y = x.y := by rw [heq, Pos.side_y]
      omega
    · omega
    · have := approachY_eq_support_of_cells_nil hcnil
      omega
  · obtain ⟨hlev, b, hb, sh, hfit, hclean, c₀, rest, hcells, hc₀y, -⟩ := hM
    refine Or.inl ⟨b, hb, sh, hfit, hclean, ?_⟩
    have hby : b.y = h₀ + 1 := hlev b hb
    cases sh with
    | direct => simp [Shape.cells] at hcells
    | lateral d => simp [Shape.cells] at hcells
    | gap => change b.y ≤ h; omega
    | diag1 d => change b.y ≤ h; omega
    | diag2 d => change b.y ≤ h; omega

/-- The raise absorption at a lax bound: at equality the delivery is already the one
asked for, and strictly above it `DeliveredB.raise` collapses it to `WalkReach`. -/
theorem DeliveredB.raise_le {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {h₀ h : ℤ} {P R : Finset Pos}
    (hP : ∀ q ∈ P, q.y + 1 = h₀) (hh : h₀ ≤ h)
    (hd : DeliveredB Ext schematic σ h₀ P R) :
    DeliveredB Ext schematic σ h P R := by
  rcases eq_or_lt_of_le hh with rfl | hlt
  · exact hd
  · exact hd.raise hP hlt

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
  · rcases hsupp with h1 | ⟨x, hx, d, hd, heq⟩ | hpin | hsp
    · exact Or.inl (hP h1)
    · exact Or.inr (Or.inl ⟨x, hP hx, d, hd, heq⟩)
    · exact Or.inr (Or.inr (Or.inl hpin))
    · obtain ⟨⟨hy, hsc, hsd, nb, hnb, hnby, hadj, hu1, hu2, hu3, hesc'⟩, hc0⟩ := hsp
      refine Or.inr (Or.inr (Or.inr ⟨⟨hy, by rw [hscaf]; exact hsc, hbmono hsd,
        nb, hbmono hnb, hnby, hadj, ?_, ?_, ?_, escape_mono_built_below ?_ hesc'⟩, hc0⟩))
      · rintro (h0 | h0 | h0)
        · exact hu1 (Or.inl h0)
        · rcases hbuilt _ h0 with h1 | h1
          · exact hu1 (Or.inr (Or.inl h1))
          · have h2 := h1.2
            simp only [Pos.up_y] at h2
            omega
        · rw [hscaf] at h0
          exact hu1 (Or.inr (Or.inr h0))
      · rintro (h0 | h0 | h0)
        · exact hu2 (Or.inl h0)
        · rcases hbuilt _ h0 with h1 | h1
          · exact hu2 (Or.inr (Or.inl h1))
          · have h2 := h1.2
            simp only [Pos.up_y] at h2
            omega
        · rw [hscaf] at h0
          exact hu2 (Or.inr (Or.inr h0))
      · rintro (h0 | h0 | h0)
        · exact hu3 (Or.inl h0)
        · rcases hbuilt _ h0 with h1 | h1
          · exact hu3 (Or.inr (Or.inl h1))
          · have h2 := h1.2
            simp only [Pos.up_y] at h2
            omega
        · rw [hscaf] at h0
          exact hu3 (Or.inr (Or.inr h0))
      · intro p hp hnp
        rcases hbuilt p hp with h1 | h1
        · exact absurd h1 hnp
        · exact h1.2
  · refine escape_mono_built_below ?_ hesc
    intro p hp hnp
    rcases hbuilt p hp with h1 | h1
    · exact absurd h1 hnp
    · exact h1.2

/-- **The scaffold pin, executed.** From a maneuver landing on the climb's source
stance `nb.up`, the pillar-top entry is three events: the returnManeuver, one ascending
climb onto the standing scaffold `s` (feet landing at `s.up` — the block's own cell
for a direct fit, the side perch for a lateral one), and the placement from that
stance. Nothing is scaffolded or broken — the ascent is `Step.climb` over existing
terrain, Java's navmesh `dy = +1` move. -/
theorem scafpin_entry {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {h : ℤ} {b s nb : Pos}
    (hI : Inv schematic σ)
    (hsy : s.y = h) (hsc : s ∈ σ.scaf)
    (hst : s = b.down ∨ ∃ d ∈ dirs, s = b.side d)
    (hbschem : b ∈ schematic) (hairb : ¬ σ.solid b)
    (hsky : ∀ p, skyBox b p → ¬ σ.solid p)
    (hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
    (hnb : nb ∈ σ.built) (hnby : nb.y + 1 = h) (hadj : colAdj nb.col s.col)
    (hu1 : ¬ σ.solid nb.up) (hu2 : ¬ σ.solid nb.up.up) (hu3 : ¬ σ.solid nb.up.up.up)
    (hdesc : nb.up.y ≤ σ.feet.y)
    (hman : Maneuver Ext σ σ.feet nb.up) :
    WalkRun Ext schematic (Inv schematic) σ [.returnManeuver nb.up, .climb s.up, .placeBlock b]
      ⟨insert b σ.built, σ.scaf, b.up⟩ ∧
    blocky [Event.returnManeuver nb.up, .climb s.up, .placeBlock b] := by
  have hcell : ¬ σ.solid s.up := by
    rcases hst with rfl | ⟨d, hd, rfl⟩
    · rw [Pos.down_up]
      exact hairb
    · exact hsky _ (skyBox_side_up b hd)
  have hhead : ¬ σ.solid s.up.up := by
    rcases hst with rfl | ⟨d, hd, rfl⟩
    · rw [Pos.down_up]
      exact hsky _ ⟨b, Or.inl rfl, Or.inl rfl⟩
    · exact hsky _ (skyBox_side_upUp b hd)
  have hstep1 : Step schematic σ (.returnManeuver nb.up) ⟨σ.built, σ.scaf, nb.up⟩ :=
    .returnManeuver hdesc hu1 hu2 (by rw [Pos.up_down]; exact Or.inr (Or.inl hnb))
  have hI1 : Inv schematic (⟨σ.built, σ.scaf, nb.up⟩ : State) := hI.step hstep1
  have hstep2 : Step schematic (⟨σ.built, σ.scaf, nb.up⟩ : State) (.climb s.up)
      ⟨σ.built, σ.scaf, s.up⟩ := by
    refine .climb ?_ (Or.inr (Or.inr ?_)) ?_ hcell hhead ?_ ?_
    · change colAdj nb.up.col s.up.col
      have h1 : nb.up.col = nb.col := rfl
      have h2 : s.up.col = s.col := rfl
      rw [h1, h2]
      exact hadj
    · change s.up.y = nb.up.y + 1
      simp only [Pos.up_y]
      omega
    · rw [Pos.up_down]
      exact Or.inr (Or.inr hsc)
    · intro hyy
      exfalso
      simp only [Pos.up_y] at hyy
      omega
    · intro _
      exact hu3
  have hI2 : Inv schematic (⟨σ.built, σ.scaf, s.up⟩ : State) := hI1.step hstep2
  have hstep3 : Step schematic (⟨σ.built, σ.scaf, s.up⟩ : State) (.placeBlock b)
      ⟨insert b σ.built, σ.scaf, b.up⟩ := by
    refine .placeBlock hbschem hairb ?_ ?_ ?_ hgateb
    · rcases hst with rfl | ⟨d, hd, rfl⟩
      · exact Or.inl (by rw [Pos.down_up])
      · exact Or.inr ⟨d, hd, rfl⟩
    · change (⟨σ.built, σ.scaf, s.up⟩ : State).solid s.up.down
      rw [Pos.up_down]
      exact Or.inr (Or.inr hsc)
    · exact hhead
  refine ⟨.cons hI hstep1 hman (.cons hI1 hstep2 trivial
    (.cons hI2 hstep3 trivial (.nil (hI2.step hstep3)))), ?_⟩
  exact blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp)
    (blocky_cons (fun _ _ => by simp) blocky_nil))

/-- Every standing scaffold rests on solid. Persistent in Java by monotonicity —
supports only grow and nothing is ever removed — and exactly the state memory whose
absence would admit floating scaffolds. -/
def ScafGrounded (σ : State) : Prop := ∀ c ∈ σ.scaf, σ.solid c.down

/-- Groundedness transports across placements that keep the scaffold set. -/
theorem ScafGrounded.mono {σ σ' : State} (hb : σ.built ⊆ σ'.built)
    (hs : σ'.scaf = σ.scaf) (h : ScafGrounded σ) : ScafGrounded σ' := by
  intro c hc
  rw [hs] at hc
  rcases h c hc with h0 | h0 | h0
  · exact Or.inl h0
  · exact Or.inr (Or.inl (hb h0))
  · exact Or.inr (Or.inr (by rw [hs]; exact h0))

/-- **The scaffold-work suspension** — the pillar world's delivery arm: the slice owes
no corridor because its entry runs through scaffold work — a clean fit whose cells are
an owed pillar (Java: `dependSliceOnScaffold`'s re-lock, the cells minted bottom-up as
one-cell scaffold slices), or one whose support is a STANDING pillar (the entry climbs
it — served by the pillar tier with live corridor data, `scafpin_entry`). The pillar
steps and the pillar tier are what unlock this suspension. -/
def Pillared (schematic : Finset Pos) (σ : State) (R : Finset Pos) : Prop :=
  ∃ b ∈ R, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    (sh.cells b ≠ [] ∨ sh.support b ∈ σ.scaf)

/-- The mint suspension survives a schematic placement: pillar cells are non-schematic,
so the placed block never lands in them. -/
theorem Pillared.mono_insert {schematic : Finset Pos} {σ : State} {b : Pos}
    {R : Finset Pos} (hbs : b ∈ schematic) (hp : Pillared schematic σ R) :
    Pillared schematic ⟨insert b σ.built, σ.scaf, b.up⟩ R := by
  obtain ⟨w, hw, sh, hfit, hclean, hne⟩ := hp
  refine ⟨w, hw, sh, ⟨hfit.hdir, ?_, ?_⟩,
    fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean c hc q hq hgq), hne⟩
  · rcases hfit.hsupp with h | h | h
    · exact Or.inl h
    · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
    · exact Or.inr (Or.inr h)
  · intro c hc
    have hfree := hfit.hcells c hc
    refine ⟨?_, hfree.2⟩
    rintro (h | h | h)
    · exact hfree.1 (Or.inl h)
    · rcases Finset.mem_insert.mp h with rfl | h
      · exact hfree.2 hbs
      · exact hfree.1 (Or.inr (Or.inl h))
    · exact hfree.1 (Or.inr (Or.inr h))

/-- A finished pillar run in hand: some blocky, walk-justified run inserts scaffold
cell `c` alone and parks the player atop it — `PlacedRun`'s scaffold twin. -/
def PlacedPillarRun (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State)
    (c : Pos) : Prop :=
  ∃ (es : List Event) (σ' : State),
    WalkRun Ext schematic (Inv schematic) σ es σ' ∧
    σ'.built = σ.built ∧ σ'.scaf = insert c σ.scaf ∧ σ'.feet = c.up ∧ blocky es

/-- **The base cell of a fitting pillar shape, read off the fit alone.** The lowest cell
of every cell-owing shape rests directly on the fit's own support and sits at the block's
plane or one under it, free, non-schematic, with both head cells clear — `Step.scaffold`'s
premises in full, uniformly. This is the jump-place Java performs bottom-up
(`Planner.diagonalPillar`'s `gap`/`d1`/`d2` bases). -/
theorem lowCell_data {schematic : Finset Pos} {σ : State} {b c : Pos} {sh : Shape}
    (hI : Inv schematic σ) (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbs : b ∈ schematic) (hbnb : b ∉ σ.built)
    (hfit : ShapeFits schematic σ b sh) (hcm : c ∈ sh.cells b)
    (hlow : ∀ c' ∈ sh.cells b, c.y ≤ c'.y) :
    sh.support b = c.down ∧ (c.y = b.y - 1 ∨ c.y = b.y) ∧
      freeCell schematic σ c ∧ σ.solid c.down ∧ ¬ σ.solid c.up ∧ ¬ σ.solid c.up.up := by
  have hb0 : 0 ≤ b.y := habove b hbs
  have hsky : ∀ p, skyBox b p → ¬ σ.solid p := hI.openSky habove b hbs hbnb
  have hcd : sh.support b = c.down ∧ (c.y = b.y - 1 ∨ c.y = b.y) := by
    cases sh with
    | direct => exact absurd hcm (by simp [Shape.cells])
    | lateral d => exact absurd hcm (by simp [Shape.cells])
    | gap =>
      simp only [Shape.cells, List.mem_singleton] at hcm
      subst hcm
      exact ⟨rfl, Or.inl (by simp only [Pos.down_y])⟩
    | diag1 d =>
      simp only [Shape.cells, List.mem_singleton] at hcm
      subst hcm
      exact ⟨rfl, Or.inr (by simp only [Pos.side_y])⟩
    | diag2 d =>
      simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hcm
      rcases hcm with h1 | h1
      · subst h1
        exact ⟨rfl, Or.inl (by simp only [Pos.down_y, Pos.side_y])⟩
      · exfalso
        have h2 := hlow ((b.side d).down) (by simp [Shape.cells])
        subst h1
        simp only [Pos.down_y, Pos.side_y] at h2
        omega
  have hhead : ¬ σ.solid c.up ∧ ¬ σ.solid c.up.up := by
    cases sh with
    | direct => exact absurd hcm (by simp [Shape.cells])
    | lateral d => exact absurd hcm (by simp [Shape.cells])
    | gap =>
      simp only [Shape.cells, List.mem_singleton] at hcm
      subst hcm
      rw [Pos.down_up]
      refine ⟨?_, hsky b.up ⟨b, Or.inl rfl, Or.inl rfl⟩⟩
      rintro (h | h | h)
      · omega
      · exact hbnb h
      · exact hI.scafFree b h hbs
    | diag1 d =>
      simp only [Shape.cells, List.mem_singleton] at hcm
      subst hcm
      exact ⟨hsky _ (skyBox_side_up b hfit.hdir), hsky _ (skyBox_side_upUp b hfit.hdir)⟩
    | diag2 d =>
      simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hcm
      rcases hcm with h1 | h1
      · subst h1
        rw [Pos.down_up]
        exact ⟨(hfit.hcells (b.side d) (by simp [Shape.cells])).1,
          hsky _ (skyBox_side_up b hfit.hdir)⟩
      · exfalso
        have h2 := hlow ((b.side d).down) (by simp [Shape.cells])
        subst h1
        simp only [Pos.down_y, Pos.side_y] at h2
        omega
  exact ⟨hcd.1, hcd.2, hfit.hcells c hcm, hcd.1 ▸ hfit.hsupp, hhead.1, hhead.2⟩

/-- The owed-mint form of the scaffold suspension: a clean fitting shape with pillar
cells still to place — `dependSliceOnScaffold`'s re-locked chain. Declared beside the
physical producer that consumes it. -/
def PillaredMint (schematic : Finset Pos) (σ : State) (R : Finset Pos) : Prop :=
  ∃ b ∈ R, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    sh.cells b ≠ []

/-- **The pillar base's route, walked in from the exit.** The exit run parks the player at
`e`, one maneuver descends onto the base cell, and the jump-place stands the player atop
it — `braid_mint`'s route, factored out of the shapes because the entry stance
`(sh.support b).up` IS the base cell for every pillar form (`lowCell_data`). -/
theorem placedPillarRun_of_mount {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ : State} {e c : Pos} {es₁ : List Event}
    (hrun₁ : WalkRun Ext schematic (Inv schematic) σ es₁ ⟨σ.built, σ.scaf, e⟩)
    (hbl₁ : blocky es₁)
    (hman : Maneuver Ext (⟨σ.built, σ.scaf, e⟩ : State) e c) (hcy : c.y ≤ e.y)
    (hfree : freeCell schematic σ c) (hstand : σ.solid c.down)
    (hh1 : ¬ σ.solid c.up) (hh2 : ¬ σ.solid c.up.up)
    (hgate : ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) :
    PlacedPillarRun Ext schematic σ c := by
  have hIe : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) := hrun₁.last_inv
  have hstep1 : Step schematic (⟨σ.built, σ.scaf, e⟩ : State) (.returnManeuver c)
      ⟨σ.built, σ.scaf, c⟩ := .returnManeuver hcy hfree.1 hh1 hstand
  have hI1 : Inv schematic (⟨σ.built, σ.scaf, c⟩ : State) := hIe.step hstep1
  have hstep2 : Step schematic (⟨σ.built, σ.scaf, c⟩ : State) .scaffold
      ⟨σ.built, insert c σ.scaf, c.up⟩ := .scaffold hfree.1 hfree.2 hstand hh1 hh2 hgate
  have hrun : WalkRun Ext schematic (Inv schematic) σ (es₁ ++ [.returnManeuver c, .scaffold])
      ⟨σ.built, insert c σ.scaf, c.up⟩ :=
    hrun₁.append (.cons hIe hstep1 hman
      (.cons hI1 hstep2 trivial (.nil (hI1.step hstep2))))
  exact ⟨_, _, hrun, rfl, rfl, rfl,
    blocky_append hbl₁ (blocky_cons (fun _ _ => by simp)
      (blocky_cons (fun _ _ => by simp) blocky_nil))⟩

/-- **The pillar base's certified route.** Two legs: the navmesh climb from the player's own
stance to an exit stance `e` no lower than the base (the residency certificate's own first
field, `Climb σ σ.feet e` with `σ.feet.y ≤ e.y`), then one `Maneuver` from there onto the
base — a floorless flat corridor walk, optionally ending in the single descending step of
`descendOntoWork`. This is the whole input the pillar tier takes, and the exit's own
`Escape` is not among it: no corridor at the base's plane is consulted.

This is what the corpus certifies about the base `scaffoldOnto` (`Planner.java:657-699`)
picks. Over 1,062,378 pillar decisions (500k fuzz worlds, all 55 `PlannerTest` cases,
targeted harnesses) three facts hold without exception: the base is at or below the
player's feet — the `base.y - feet.y` histogram has no `+1` bucket at all and `0` in
1,055,771 of them; Java's maintained `escY` is never below the feet, so `base.y ≤ escY`;
and a non-ascending floorless route from the escape stance to the base always exists.

Neither of the two tempting sharper forms is available. `Climb σ σ.feet c` — the base in
the player's OWN component — is 97.97%, because `scaffoldOnto` reaches the base directly
only on `pillarScore`'s best branch (`2`: `Planner.java:742`,
`navmesh.connected(base, playerSuperposition)`); for a score-`0`/`1` base Java DEFERS, and
the deferral is precisely this maneuver — the base is minted as scaffold work, becomes the
highest imprinted work, and a `RETURN_MANEUVER_TO` descends onto it (73.8% of score-`0` and
71.7% of score-`1` events; `ClimbFromBelow` is essentially absent, 7 of 293, and
never-placed is 0). And the base's own plane being flat-open to the exterior fails outright
(7 counterexamples, all inside the lucky score-`2` class), so the travel leg may not be
re-derived from an `Escape` at `c.y`; it is carried. The lucky branch is the degenerate
route — take `e := c` with an empty travel leg — so keying on the deferral costs nothing
there.

The exit stance is existentially quantified, so the certificate's own `escY` stance is a
witness and not the only candidate: any climb-reachable stance at or above the base with a
non-ascending leg to it serves. What the travel leg can spell is one flat corridor plus at
most one terminal descending step, because `Maneuver`'s drop is terminal by construction
(the `descendOntoWork` discipline: a justified returnManeuver never staircases down through the
interior, its deeper descents happening outside through `Walk.free`). So a base two or more
planes under the chosen stance, descending through the interior, wants a lower witness
stance — the measured `base.y - e.y` distribution puts at most 2,920 of the 1,062,378
decisions in that shape, and every one of them has the ROUTE, just not necessarily off
Java's own `escY`. -/
def BaseRoute (Ext : ℤ × ℤ → Prop) (σ : State) (c : Pos) : Prop :=
  ∃ e, Climb σ σ.feet e ∧ c.y ≤ e.y ∧ Maneuver Ext (⟨σ.built, σ.scaf, e⟩ : State) e c

/-- **The pillar base's route, executed.** The climb leg is a run of `.climb` events
(`climb_run`), the travel leg justifies the one returnManeuver onto the base, and the jump-place
stands the player atop it — `placedPillarRun_of_mount` fed by the route's own two legs.
Java's `scaffoldOnto` (`Planner.java:657-699`) places exactly here: the cell is reached,
`Step.scaffold` puts the block under the feet, and each further cell raises the perch until
the block is side-placed off the pillar's top. -/
theorem placedPillarRun_of_base {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ : State} {c : Pos} (hI : Inv schematic σ) (hroute : BaseRoute Ext σ c)
    (hfree : freeCell schematic σ c) (hstand : σ.solid c.down)
    (hh1 : ¬ σ.solid c.up) (hh2 : ¬ σ.solid c.up.up)
    (hgate : ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) :
    PlacedPillarRun Ext schematic σ c := by
  obtain ⟨e, hclimb, hcy, hman⟩ := hroute
  obtain ⟨es, hrun, hbl⟩ := climb_run (Ext := Ext) hI hclimb
  exact placedPillarRun_of_mount hrun hbl hman hcy hfree hstand hh1 hh2 hgate

/-- The owed-mint suspension survives a schematic placement: pillar cells are
non-schematic, so the placed block never lands in one, and the owed-cell flavour is
untouched — `Pillared.mono_insert`'s mint half, split off because the re-lock is exactly
that half (`Relocked`). -/
theorem PillaredMint.mono_insert {schematic : Finset Pos} {σ : State} {b : Pos}
    {R : Finset Pos} (hbs : b ∈ schematic) (hp : PillaredMint schematic σ R) :
    PillaredMint schematic ⟨insert b σ.built, σ.scaf, b.up⟩ R := by
  obtain ⟨w, hw, sh, hfit, hclean, hne⟩ := hp
  refine ⟨w, hw, sh, ⟨hfit.hdir, ?_, ?_⟩,
    fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean c hc q hq hgq), hne⟩
  · rcases hfit.hsupp with h | h | h
    · exact Or.inl h
    · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
    · exact Or.inr (Or.inr h)
  · intro c hc
    have hfree := hfit.hcells c hc
    refine ⟨?_, hfree.2⟩
    rintro (h | h | h)
    · exact hfree.1 (Or.inl h)
    · rcases Finset.mem_insert.mp h with rfl | h
      · exact hfree.2 hbs
      · exact hfree.1 (Or.inr (Or.inl h))
    · exact hfree.1 (Or.inr (Or.inr h))

/-- **The scaffold re-lock, keyed on the owed cells and PLANE-BLIND, as Java keys it.** A fit
with `cells = []` (`direct`/`lateral`) is the direct face contact that registers; a fit with
`cells ≠ []` (`gap`/`diag1`/`diag2`) is the one that needs a pillar and re-locks. Neither
Java site tests an altitude: `handleProximityUnlock` (`Planner.java:522-568`, 99.2% of
re-locks) takes the pillar route iff `touchesSlice(block, justCompleted)` fails for every
block of the freed slice (`:527-544`), and `diagonalPillar`'s `d1` arm (`:602-605`) carries
no feet guard unlike `scaffoldOnto`'s (`:685`); `handlePeelUnlock` (`:637-653`) re-locks iff
`!anyImprinted`, the plane test at `:639` gating only the register path. Over all 1,062,378
`dependSliceOnScaffold` calls of the corpus, `lvl − feet.y` never exceeds `+1` and is exactly
`0` for 760,315 of them.

`Relocked` is the GEOMETRIC reading of the lock — "a fit exists that would need a pillar" —
and `Gates` now expresses the lock itself: `Committed` names the scored candidate whose cells
are owed, and `gates_locked_of_committed` derives ordinary lockedness from it. The two are one
step apart, and the step is naming the cells — but only over the population Java actually
pillars. Over the whole of `remaining` the step is REFUTED, because this existential also
holds of redundant candidates beside a block that already touches. -/
def Relocked (schematic : Finset Pos) (σ : State) (T : Finset Pos) : Prop :=
  PillaredMint schematic σ (T \ σ.built)

/-- The re-lock transports across any placement off its slice: pillar cells are
non-schematic, so a placement never lands in one, and the plane-free form carries no
anchor-relative conjunct to lose when the placement raises the anchor to `b.y + 1`. -/
theorem Relocked.mono_insert {schematic : Finset Pos} {σ : State} {b : Pos}
    {T : Finset Pos} (hbs : b ∈ schematic) (hbT : b ∉ T)
    (hRL : Relocked schematic σ T) :
    Relocked schematic ⟨insert b σ.built, σ.scaf, b.up⟩ T := by
  have hset : T \ insert b σ.built = T \ σ.built := by
    ext p
    simp only [Finset.mem_sdiff, Finset.mem_insert]
    constructor
    · rintro ⟨hpT, hpn⟩
      exact ⟨hpT, fun h => hpn (Or.inr h)⟩
    · rintro ⟨hpT, hpn⟩
      refine ⟨hpT, ?_⟩
      rintro (rfl | h)
      · exact hbT hpT
      · exact hpn h
  have h : PillaredMint schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
      (T \ insert b σ.built) := by
    rw [hset]
    exact PillaredMint.mono_insert hbs hRL
  exact h

/-- **The re-lock as data the ledger already speaks: the committed pillar.** `Relocked` is a
*geometric* stand-in — "a fit exists that would need a pillar". This is the same fit with its
cells actually OWED: `scaffoldOnto` scored the candidates and chose this one
(`Planner.java:667-710`), `addScaffold` minted its cells bottom-up as one-block slices
(`SliceManager.java:909-950`), and `dependSliceOnScaffold` made them gates of this slice
(`:981-983`). Exactly one candidate is committed — never the whole candidate set, which is
alternatives, not requirements — so `owed` is EXACTLY the cells of one fit of one block,
not merely a superset containing them. That equality is the proof boundary which prevents
two alternative candidates from being smuggled into one commitment. -/
def Committed (schematic : Finset Pos) (σ : State) (owed T : Finset Pos) : Prop :=
  ∃ b ∈ T \ σ.built, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    sh.cells b ≠ [] ∧ owed = (sh.cells b).toFinset

/-- **Historical pillar selection data.** Unlike `Committed`/`Relocked`, this is data rather
than an existential proposition: it can be stored when `scaffoldOnto` chooses and preserved
while the selected pillar is built. -/
structure PillarChoice where
  block : Pos
  shape : Shape

namespace PillarChoice

/-- The selected pillar cells not yet standing. Java stores the same information as a chain:
the target slice gates on the top scaffold slice, and each upper scaffold slice gates on the
cell below it. -/
def owed (choice : PillarChoice) (σ : State) : Finset Pos :=
  (choice.shape.cells choice.block).toFinset \ σ.scaf

end PillarChoice

/-- **THE RE-LOCK NEEDS NO SPECIAL PREDICATE.** A slice with a pillar committed to it fails
the ordinary `Gates` predicate — no plane test, no `Pillared` conjunct, no exemption arm, no
`Relocked` notion. The owed cell sits in the block's own pillar box, and a fitting shape's
cells are free (`ShapeFits.hcells`), hence not standing, so the pillar gate population is
violated exactly the way an unbuilt schematic cell violates the gate-box population. This is
`slice.gatesRemaining > 0` for a scaffold gate, and it is the same `gatesRemaining` a
schematic gate increments. -/
theorem gates_locked_of_committed {schematic : Finset Pos} {σ : State} {owed T : Finset Pos}
    (h : Committed schematic σ owed T) : ¬ Gates schematic σ.built T owed σ.scaf := by
  obtain ⟨b, hb, sh, hfit, -, hcells, howed⟩ := h
  have key : ∀ c ∈ sh.cells b, ¬ Gates schematic σ.built T owed σ.scaf :=
    fun c hc => gates_locked_of_owed_cell (Finset.mem_sdiff.mp hb).1 hfit hc
      (howed ▸ List.mem_toFinset.mpr hc)
  cases sh with
  | direct => simp [Shape.cells] at hcells
  | lateral d => simp [Shape.cells] at hcells
  | gap => exact key b.down (by simp [Shape.cells])
  | diag1 d => exact key (b.side d) (by simp [Shape.cells])
  | diag2 d => exact key ((b.side d).down) (by simp [Shape.cells])

/-- **The at-or-below-the-anchor re-lock is delivered by its own fit.** A re-locked slice
owes pillar cells, so its shape is `gap`/`diag1`/`diag2`, and for all three the approach band
IS the block plane (`approachY`) — the re-lock's clean fit is a `WalkReach` witness at any
anchor at or above the slice. Java places the same pillar base at or under the feet
(`diagonalPillar`'s `d1`, `Planner.java:602-605`), and the entry run jump-places it inside
the placement (`ShapeFits.placeEntryBlock`). 764,491 of the corpus's 1,062,378 re-locks are
in this bucket, 760,315 of them exactly AT the feet. -/
theorem relocked_low_delivered {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {atop : ℤ} {P T : Finset Pos} (hlev : ∀ p ∈ T, p.y = lvl T) (hle : lvl T ≤ atop)
    (hRL : Relocked schematic σ T) :
    DeliveredB Ext schematic σ atop P (T \ σ.built) := by
  obtain ⟨b, hb, sh, hfit, hclean, hcells⟩ := hRL
  have hby : b.y = lvl T := hlev b (Finset.mem_sdiff.mp hb).1
  refine Or.inl ⟨b, hb, sh, hfit, hclean, ?_⟩
  cases sh with
  | direct => simp [Shape.cells] at hcells
  | lateral d => simp [Shape.cells] at hcells
  | gap => change b.y ≤ atop; omega
  | diag1 d => change b.y ≤ atop; omega
  | diag2 d => change b.y ≤ atop; omega

/-- Every pillar cell hugs its block from below: the shapes' cells sit at the block's
plane or one under it, so a block whose fit lost a cell sits within one of that cell. -/
theorem cells_y_ge {sh : Shape} {b c : Pos} (hc : c ∈ sh.cells b) : b.y ≤ c.y + 1 := by
  cases sh with
  | direct => simp [Shape.cells] at hc
  | gap =>
    simp only [Shape.cells, List.mem_singleton] at hc
    subst hc
    simp only [Pos.down_y]
    omega
  | lateral d => simp [Shape.cells] at hc
  | diag1 d =>
    simp only [Shape.cells, List.mem_singleton] at hc
    subst hc
    simp only [Pos.side_y]
    omega
  | diag2 d =>
    simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
    rcases hc with rfl | rfl
    · simp only [Pos.down_y, Pos.side_y]
      omega
    · simp only [Pos.side_y]
      omega

/-- The service plane of a standing dependent. Direct: the jump stance IS the
dependent's own cell, plane `b.y` — Java's `approachOf` reads `b.y + 1` with the
flat-leap exemption at exact equality, and the model pins to the plane
`walk_to_landing`'s jump arm consumes; the emitted `feetHint` is ≥ it, so replay
validates a fortiori. Lateral: the perch atop the side pillar, `b.y + 1` — Java's
perch `stance.y` verbatim. -/
def standingPlane (sh : Shape) (b : Pos) : ℤ :=
  match sh with
  | .direct => b.y
  | _ => b.y + 1

/-- The standing-dependent form: a fully-minted pillar whose pending dependent rests on
(or beside) it — cells all placed, the support standing scaffold. Only `direct` and
`lateral` exist (a fully-minted diag re-fits as lateral over its top cell), and the
cleanliness quantifier is vacuous. Java: the dependent re-unlocked DIRECT at pillar
completion; its approach is imprinted with no suspension exemptions beyond gates and
the proximity seal. -/
def StandingDep (schematic : Finset Pos) (σ : State) (R : Finset Pos) (h : ℤ) : Prop :=
  ∃ b ∈ R, ∃ sh, ShapeFits schematic σ b sh ∧ sh.cells b = [] ∧
    sh.support b ∈ σ.scaf ∧ h = standingPlane sh b

/-- A mint witness is a scaffold suspension. -/
theorem PillaredMint.toPillared {schematic : Finset Pos} {σ : State} {R : Finset Pos}
    (h : PillaredMint schematic σ R) : Pillared schematic σ R :=
  let ⟨b, hb, sh, hfit, hclean, hne⟩ := h
  ⟨b, hb, sh, hfit, hclean, Or.inl hne⟩

/-- A standing dependent is a scaffold suspension (its cleanliness is vacuous). -/
theorem StandingDep.toPillared {schematic : Finset Pos} {σ : State} {R : Finset Pos}
    {h : ℤ} (hs : StandingDep schematic σ R h) : Pillared schematic σ R :=
  let ⟨b, hb, sh, hfit, hcells, hsup, _⟩ := hs
  ⟨b, hb, sh, hfit, fun c hc => by rw [hcells] at hc; exact absurd hc (by simp),
    Or.inr hsup⟩

/-- The suspension splits by form: pillar cells still owed, or a standing pillar under
a pending dependent. -/
theorem Pillared.mint_or_standing {schematic : Finset Pos} {σ : State} {R : Finset Pos}
    (hp : Pillared schematic σ R) :
    PillaredMint schematic σ R ∨ ∃ h, StandingDep schematic σ R h := by
  obtain ⟨b, hb, sh, hfit, hclean, hd⟩ := hp
  by_cases hc : sh.cells b = []
  · rcases hd with hne | hsup
    · exact absurd hc hne
    · exact Or.inr ⟨standingPlane sh b, b, hb, sh, hfit, hc, hsup, rfl⟩
  · exact Or.inl ⟨b, hb, sh, hfit, hclean, hc⟩

/-- A standing dependent reads only the built and scaffold sets. -/
theorem StandingDep.of_state_eq {schematic : Finset Pos} {σ σ' : State}
    {R : Finset Pos} {h : ℤ} (hb : σ'.built = σ.built) (hs : σ'.scaf = σ.scaf)
    (hsd : StandingDep schematic σ' R h) : StandingDep schematic σ R h := by
  obtain ⟨b, hbR, sh, hfit, hcells, hsup, hpl⟩ := hsd
  refine ⟨b, hbR, sh, ⟨hfit.hdir, ?_, ?_⟩, hcells, hs ▸ hsup, hpl⟩
  · rcases hfit.hsupp with h0 | h0 | h0
    · exact Or.inl h0
    · exact Or.inr (Or.inl (hb ▸ h0))
    · exact Or.inr (Or.inr (hs ▸ h0))
  · intro cc hcc
    rw [hcells] at hcc
    exact absurd hcc (by simp)

/-- A standing dependent rides any growth of the world: its fit's cell list is empty, so the
only thing to preserve is the support's solidity, and both populations only accrete. This is
the transport the narrowed exemption arm needs at a block step and at a pillar step alike. -/
theorem StandingDep.mono {schematic : Finset Pos} {σ σ' : State} {R : Finset Pos} {h : ℤ}
    (hb : σ.built ⊆ σ'.built) (hs : σ.scaf ⊆ σ'.scaf)
    (hsd : StandingDep schematic σ R h) : StandingDep schematic σ' R h := by
  obtain ⟨b, hbR, sh, hfit, hcells, hsup, hpl⟩ := hsd
  refine ⟨b, hbR, sh, ⟨hfit.hdir, ?_, ?_⟩, hcells, hs hsup, hpl⟩
  · rcases hfit.hsupp with h0 | h0 | h0
    · exact Or.inl h0
    · exact Or.inr (Or.inl (hb h0))
    · exact Or.inr (Or.inr (hs h0))
  · intro cc hcc
    rw [hcells] at hcc
    exact absurd hcc (by simp)

/-- The standing half of the exemption, transported: the plane is carried along unchanged. -/
theorem StandingDep.exists_mono {schematic : Finset Pos} {σ σ' : State} {R : Finset Pos}
    (hb : σ.built ⊆ σ'.built) (hs : σ.scaf ⊆ σ'.scaf)
    (h : ∃ hh, StandingDep schematic σ R hh) : ∃ hh, StandingDep schematic σ' R hh :=
  h.imp fun _ hsd => hsd.mono hb hs

/-- The standing half of the exemption supplies a serviceable shape, as every suspension
does — the form the suspended (`Held`/`Frozen`) arm of the delivery disjunction carries. -/
theorem StandingDep.serviceable {schematic : Finset Pos} {σ : State} {R : Finset Pos}
    (h : ∃ hh, StandingDep schematic σ R hh) : Serviceable schematic σ R := by
  obtain ⟨hh, hsd⟩ := h
  obtain ⟨b, hb, sh, hfit, hclean, -⟩ := StandingDep.toPillared hsd
  exact ⟨b, hb, sh, hfit, hclean⟩

/-- A mint suspension supplies a serviceable shape (forget that its cells are owed). -/
theorem PillaredMint.serviceable {schematic : Finset Pos} {σ : State} {R : Finset Pos}
    (h : PillaredMint schematic σ R) : Serviceable schematic σ R := by
  obtain ⟨b, hb, sh, hfit, hclean, -⟩ := h
  exact ⟨b, hb, sh, hfit, hclean⟩

/-- **The narrowed exemption's payload, either half, is serviceable.** The plane key is
opaque here (`P`): both halves carry a clean fitting shape, which is all the suspended arm of
the delivery disjunction needs. -/
theorem exempt_serviceable {schematic : Finset Pos} {σ : State} {R : Finset Pos} {P : Prop}
    (h : (∃ hh, StandingDep schematic σ R hh) ∨ (P ∧ PillaredMint schematic σ R)) :
    Serviceable schematic σ R := by
  rcases h with hsd | ⟨-, hm⟩
  · exact StandingDep.serviceable hsd
  · exact hm.serviceable

/-- Either half of the narrowed exemption is a scaffold suspension — the forgetful direction
back to `Pillared`, for the consumers that only need a suspension. -/
theorem exempt_pillared {schematic : Finset Pos} {σ : State} {R : Finset Pos} {P : Prop}
    (h : (∃ hh, StandingDep schematic σ R hh) ∨ (P ∧ PillaredMint schematic σ R)) :
    Pillared schematic σ R := by
  rcases h with ⟨hh, hsd⟩ | ⟨-, hm⟩
  · exact StandingDep.toPillared hsd
  · exact hm.toPillared

/-- **The exemption's plane key weakens downward.** A born-above mint stays born-above when
the plane it is measured against drops — which is how the class's own anchor-keyed arm
discharges a menu obligation keyed at the placement's (never higher) plane. -/
theorem exempt_mono_key {schematic : Finset Pos} {σ : State} {R : Finset Pos} {k k' L : ℤ}
    (hle : k' ≤ k)
    (h : (∃ hh, StandingDep schematic σ R hh) ∨ (k < L ∧ PillaredMint schematic σ R)) :
    (∃ hh, StandingDep schematic σ R hh) ∨ (k' < L ∧ PillaredMint schematic σ R) :=
  h.imp id (fun hm => ⟨by omega, hm.2⟩)

/-- **The narrowed exemption rides a schematic placement**: the standing half by
`StandingDep.mono`, the mint half by `PillaredMint.mono_insert` (pillar cells are
non-schematic, so a placement never lands in one). The plane key is carried opaquely — every
call site keys on the placement's own plane, which the placement does not move. -/
theorem exempt_mono_insert {schematic : Finset Pos} {σ : State} {b : Pos} {R : Finset Pos}
    {P : Prop} (hbs : b ∈ schematic)
    (h : (∃ hh, StandingDep schematic σ R hh) ∨ (P ∧ PillaredMint schematic σ R)) :
    (∃ hh, StandingDep schematic ⟨insert b σ.built, σ.scaf, b.up⟩ R hh) ∨
      (P ∧ PillaredMint schematic ⟨insert b σ.built, σ.scaf, b.up⟩ R) := by
  rcases h with hsd | ⟨hp, hm⟩
  · exact Or.inl (StandingDep.exists_mono (Finset.subset_insert _ _) Finset.Subset.rfl hsd)
  · exact Or.inr ⟨hp, hm.mono_insert hbs⟩

/-- **The exemption's mint half is unnecessary at or below the anchor.** A suspension
whose slice sits at or under the anchor either rests on a standing pillar — an
irreducible arm — or owes cells, and then its own fit is a
`WalkReach` witness at the anchor (the approach band of every
cell-owing shape IS the block plane). So the plane-blind `Pillared` exemption is strictly
wider than what any obligation can need: only the born-above mint uses the mint half. -/
theorem pillared_split_low {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {atop : ℤ} {P T : Finset Pos}
    (hlev : ∀ p ∈ T, p.y = lvl T) (hle : lvl T ≤ atop)
    (hp : Pillared schematic σ (T \ σ.built)) :
    DeliveredB Ext schematic σ atop P (T \ σ.built) ∨
      ∃ h, StandingDep schematic σ (T \ σ.built) h := by
  rcases hp.mint_or_standing with hpm | hsd
  · exact Or.inl (relocked_low_delivered hlev hle hpm)
  · exact Or.inr hsd

/-- **The standing conjunct at a mint's own certificates**: a standing dependent at
the post-scaffold state is BORN on the fresh cell — its service plane is exactly the
fresh cell's head plane, for direct and lateral alike — or predates the mint and rides
the caller's selection bound. -/
theorem mint_standing_bound {schematic : Finset Pos} {σ : State} {c f : Pos}
    {R : Finset Pos} {hpl : ℤ}
    (hSD : StandingDep schematic ⟨σ.built, insert c σ.scaf, f⟩ R hpl) :
    hpl = c.y + 1 ∨ StandingDep schematic σ R hpl := by
  obtain ⟨b, hbR, sh, hfit, hcells, hsup, hpl'⟩ := hSD
  rcases Finset.mem_insert.mp hsup with hsc | hsc
  · left
    cases sh with
    | direct =>
      subst hpl'
      have hy : c.y = b.y - 1 := by
        rw [← hsc]
        exact rfl
      have hsp : standingPlane Shape.direct b = b.y := rfl
      omega
    | lateral d =>
      subst hpl'
      have hy : c.y = b.y := by
        rw [← hsc]
        exact rfl
      have hsp : standingPlane (Shape.lateral d) b = b.y + 1 := rfl
      omega
    | gap => simp [Shape.cells] at hcells
    | diag1 d => simp [Shape.cells] at hcells
    | diag2 d => simp [Shape.cells] at hcells
  · right
    refine ⟨b, hbR, sh, ⟨hfit.hdir, ?_, ?_⟩, hcells, hsc, hpl'⟩
    · rcases hfit.hsupp with h0 | h0 | h0
      · exact Or.inl h0
      · exact Or.inr (Or.inl h0)
      · exact Or.inr (Or.inr hsc)
    · intro cc hcc
      rw [hcells] at hcc
      exact absurd hcc (by simp)

variable {certY : ℤ}
-- the PLANE SPLIT's second plane (owner ruled (e1), 2026-08-07): the plane at which
-- `ResidentCert`'s population arms owe delivery, distinct from the exit-cover plane
variable {delY : ℤ}

/-- **The residency certificate** — Java's maintained `escY` rendered as the cert
obligation (the §15 narrowing "Residency in the cert obligation": the imprint gate,
uniformly). A flat escape certificate whose exit plane covers every OWED scaffold
approach — and only the owed ones: a suspended (Held/Frozen) slice is never imprinted
in Java (the unlock loop's peel and reserve checks gate the imprint), so it owes
nothing until its thaw, which lands anchor-near by the band arithmetic. The
populations: **S1** (unsuspended standing dependents, triggered by ANY witness) are
delivered, exit-served at a witness of the slice's own choosing (Java protects one
`approachOf`, never every stale plane at once), or anchor-near AND re-mintable
(`PillaredMint` — Java's re-lock world, the thaw-migrant and seal-evaporation landing
form; the `Waiting` arm is gone because Waiting bearers are exempt below: a dirty-box
re-lock is never unlocked in Java — `dependSliceOnScaffold` literally adds the
scaffold as a gate — so it imposes no altitude claim until the box completes, which
lands anchor-near by `born_support_gated`); **M1**
(owed non-gap-seeded mints) are covered at the exit or anchor-near exactly when Java's
imprint gate admits them (gates, unsealed, box-clean, peel-released, reserve-released)
— the anchor arm makes the cert FULLY UNIFORM (every conjunct = delivered ∨ exit-form
∨ anchor-form) and is sound because mints ARE the re-mint: an owed mint at the anchor
plane is servable through the window-plane pipeline, its bottom cell at or below the
anchor with the mint invariant satisfied at service, so the arm legalizes nothing
Java's retained-exit discipline vetoes; **M2**
(gap-seeded mints — no `scaf.Nonempty`: ground-supported witnesses exist at pristine
states, and the first mint anywhere must not globally arm them) are anchor-pinned,
their births (drain-completion wakes) parked-grade by the band arithmetic. Delivered
arms are exempt by the left disjuncts. This is the trace certs'
`feetHint = max(escY, highest owed approach)` — the model demands at most Java's
emitted planes, so replay validates a fortiori.

OQ3 DECOUPLING (owner ruled (c3), 2026-08-07), COMPLETED as the PLANE SPLIT (owner
ruled (e1), 2026-08-07 — the standing principle "the plane you certify FROM is not the
plane you're building AT", applied to this definition's own parameters). The single
plane was doing two jobs and the two jobs pull opposite ways:

* the EXIT conjunct needs a plane the perch can COVER (low): the certified plane must be
  attainable through this very certificate, at the exit's row or the jump row above it
  (`certY ≤ e.y + 1` — the trace guarantee's `ey = es.y ∨ ey = es.y + 1` seam,
  `checkCert`'s `bj`). Suppliers instantiate `certY` at a COVERED plane (the
  perch-covered `b.y + 2` at an item's landing, `σ.feet.y + 1` in the scheduler), never
  at the ratcheted `deliveryPlane`: the 2026-08-07 seam census measured the exit's
  coverage of the ratcheted hint FALSE at real accepted instants.
* the POPULATION arms need the plane at which delivery is OWED (high): `delY`, the
  escape-guarantee ratchet, `atop ≤ delY` (`BraidSched.certLe`). Judging them at the
  ANCHOR instead — (c3)'s first spelling — is refuted on both corpora: 213 of the 480
  measured instants carry a post-state pending slice at `lvl ≥ atop + 2` that is gated,
  unsealed, unwaiting, unfreezable and pillared-mint, for which every delivery arm at
  the anchor is structurally dead (`WalkReach`'s approach is `≥ atop + 2`, `ContB`'s
  anchor forms all pin `support.y = atop - 1`, `MintTouch` wants `lvl = atop + 1`).
  Evidence and probe: `/var/tmp/esc-pop-2026-08-07/`.

`delY` is a TRAILING OPTIONAL parameter defaulting to `atop` (the `Gates` pattern), so
every site that genuinely delivers at its own anchor — the flat driver throughout, where
`certY = atop` — reads exactly as before; the `esc`/`escape` fields that face the
ratchet pass their own certified plane explicitly. -/
def ResidentCert (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop certY : ℤ)
    (σ : State) (delY : ℤ := atop) : Prop :=
  ∃ e, Climb σ σ.feet e ∧ σ.feet.y ≤ e.y ∧ certY ≤ e.y + 1 ∧
    (∀ T ∈ remaining, Gates schematic σ.built T → ¬ SealedOn σ remaining T →
      ¬ Waiting schematic σ (T \ σ.built) →
      ¬ Held Ext schematic slices remaining T →
      ¬ Frozen Ext schematic slices remaining σ.built T →
      (∃ h, StandingDep schematic σ (T \ σ.built) h) →
      DeliveredB Ext schematic σ delY W (T \ σ.built) ∨
      (∃ h, StandingDep schematic σ (T \ σ.built) h ∧ h ≤ e.y) ∨
      (lvl T ≤ atop + 1 ∧ PillaredMint schematic σ (T \ σ.built))) ∧
    (∀ T ∈ remaining, Gates schematic σ.built T → ¬ SealedOn σ remaining T →
      ¬ Waiting schematic σ (T \ σ.built) →
      ¬ Held Ext schematic slices remaining T →
      ¬ Frozen Ext schematic slices remaining σ.built T →
      ¬ GapSeeded Ext schematic slices T →
      PillaredMint schematic σ (T \ σ.built) →
      DeliveredB Ext schematic σ delY W (T \ σ.built) ∨ lvl T ≤ e.y ∨
      lvl T ≤ atop + 1) ∧
    (∀ T ∈ remaining, Gates schematic σ.built T → ¬ SealedOn σ remaining T →
      ¬ Waiting schematic σ (T \ σ.built) →
      ¬ Held Ext schematic slices remaining T →
      ¬ Frozen Ext schematic slices remaining σ.built T →
      GapSeeded Ext schematic slices T →
      PillaredMint schematic σ (T \ σ.built) →
      DeliveredB Ext schematic σ delY W (T \ σ.built) ∨ lvl T ≤ atop + 1) ∧
    Escape Ext σ e.y e.col

/-- The residency certificate is an escape certificate — the exit runs out as ever. -/
theorem ResidentCert.toEscapeCert {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    (h : ResidentCert Ext schematic slices remaining W atop certY σ delY) : EscapeCert Ext σ :=
  let ⟨e, hc, hf, _, _, _, _, he⟩ := h
  ⟨e, hc, hf, he⟩

/-- The certificate transports along an equality of certified planes — the coercion the
supply sites use to hand an item's literal-plane certificate (`b.y + 2`) to the
scheduler's feet-anchored spelling (`σ.feet.y + 1`). -/
theorem ResidentCert.plane_congr {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY' : ℤ} {σ : State}
    (h : ResidentCert Ext schematic slices remaining W atop certY σ delY)
    (hpl : certY = certY') :
    ResidentCert Ext schematic slices remaining W atop certY' σ delY := hpl ▸ h

/-- A hold witnessed over a filtered pending list holds over the full list: the holder
survives the projection. -/
theorem Held.of_filter {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {p : Finset Pos → Bool} {T : Finset Pos}
    (h : Held Ext schematic slices (remaining.filter p) T) :
    Held Ext schematic slices remaining T := by
  obtain ⟨y, r, hpeel, U, hU, hUne, d, hch, hrd⟩ := h
  exact ⟨y, r, hpeel, U, (List.mem_filter.mp hU).1, hUne, d, hch, hrd⟩

/-- A freeze witnessed over a filtered pending list freezes over the full list: the
ring and its foreign drain survive the projection. -/
theorem Frozen.of_filter {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {built : Finset Pos}
    {p : Finset Pos → Bool} {T : Finset Pos}
    (h : Frozen Ext schematic slices (remaining.filter p) built T) :
    Frozen Ext schematic slices remaining built T := by
  obtain ⟨R, hR, hRne, ⟨U, hU, hUne, hdr⟩, hex, hall, hngs⟩ := h
  exact ⟨R, (List.mem_filter.mp hR).1, hRne,
    ⟨U, (List.mem_filter.mp hU).1, hUne, hdr⟩, hex, hall, hngs⟩

/-- A slice whose gates complete exactly at a placement sits within two planes of it:
the placed block is one of its gate cells. -/
theorem gates_insert_level {schematic built : Finset Pos} {w : Pos} {T : Finset Pos}
    (hlev : ∀ p ∈ T, p.y = lvl T)
    (hgpost : Gates schematic (insert w built) T)
    (hgpre : ¬ Gates schematic built T) : lvl T ≤ w.y + 2 := by
  obtain ⟨b', hb', q, hqs, hbox, hqnb⟩ := not_gates_box hgpre
  rcases Finset.mem_insert.mp (hgpost.1 b' hb' q hqs hbox) with rfl | hq
  · have h2 := hlev b' hb'
    rcases gateBox_y hbox with h1 | h1 <;> omega
  · exact absurd hq hqnb

/-- A reserve freeze survives a schematic placement outside the frozen slice: the
escaping-reserve witness's cell lies in the frozen slice, so the placed block never
lands in it, and built growth only eases the closure conjunct. -/
theorem Frozen.insert_of_notMem {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {built : Finset Pos} {T : Finset Pos}
    {w : Pos} (hw : w ∉ T)
    (h : Frozen Ext schematic slices remaining built T) :
    Frozen Ext schematic slices remaining (insert w built) T := by
  obtain ⟨R, hR, hRne, hdr, ⟨bR, hbR, cP, hplus, hcs, hcnb, hcT⟩, hall, hngs⟩ := h
  refine ⟨R, hR, hRne, hdr, ⟨bR, hbR, cP, hplus, hcs, ?_, hcT⟩, ?_, hngs⟩
  · intro hmem
    rcases Finset.mem_insert.mp hmem with heq | hmem
    · exact hw (heq ▸ hcT)
    · exact hcnb hmem
  · intro b hb c hpl hcs' hcnb'
    exact hall b hb c hpl hcs' (fun hmem => hcnb' (Finset.mem_insert_of_mem hmem))

/-- The dual bound: a standing dependent's plane sits at most one above its slice's
level — `direct` lands at the level, every other standing form one above. -/
theorem StandingDep.plane_le {schematic : Finset Pos} {σ : State} {T : Finset Pos}
    {h : ℤ} (hlev : ∀ p ∈ T, p.y = lvl T)
    (hSD : StandingDep schematic σ (T \ σ.built) h) : h ≤ lvl T + 1 := by
  obtain ⟨b', hb', sh', -, -, -, rfl⟩ := hSD
  have := hlev b' (Finset.mem_sdiff.mp hb').1
  cases sh' <;> simp only [standingPlane] <;> omega

/-- **The wide thaw bound** — the reserve-suspension arithmetic with the deep leave
charge admitted: a thawed slice sits at most two above its completed holder. The
anchor-pinned conjuncts consume this form, the anchor disjunct absorbing the deep case
at equality with no gap-seed refutation. -/
theorem thaw_bound_wide {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {T T'' : Finset Pos} {built : Finset Pos}
    (hlev : ∀ U ∈ remaining, ∀ p ∈ U, p.y = lvl U)
    (hT : T ∈ remaining) (hTne : T.Nonempty)
    (hgT : Gates schematic built T)
    (hT''r : T'' ∈ remaining)
    (hsusp : Held Ext schematic slices remaining T'' ∨
      Frozen Ext schematic slices remaining built T'')
    (hnh' : ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'')
    (hnf' : ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) built T'') :
    lvl T'' ≤ lvl T + 2 := by
  obtain ⟨t₀, ht₀⟩ := hTne
  have hlevT : ∀ q ∈ T, q.y = lvl T := hlev T hT
  rcases hsusp with hH | hF
  · obtain ⟨y, r, hpeel, U, hU, hUne, d, hch, hrd⟩ := hH
    have hUT : U = T := by
      by_contra hUT
      exact hnh' ⟨y, r, hpeel, U, List.mem_filter.mpr ⟨hU, by simpa using hUT⟩,
        hUne, d, hch, hrd⟩
    rw [hUT] at hch
    obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel.1
    have hq₂lev := hlev T'' hT''r q₂ hq₂
    rcases hch with ⟨hTy, -⟩ | ⟨hTy, -⟩
    · have h1 := hTy t₀ ht₀
      have h2 := hlevT t₀ ht₀
      rcases hq₂y with hq | hq <;> omega
    · have h1 := hTy t₀ ht₀
      have h2 := hlevT t₀ ht₀
      rcases hq₂y with hq | hq <;> omega
  · obtain ⟨R, hR, hRne'', ⟨U, hU, hUne'', hdr⟩,
      ⟨bR, hbR, cP, hplus, hcs, hcnb, hcT''⟩, hall, hngsR⟩ := hF
    by_cases hRT : R = T
    · exact absurd (hgT.1 bR (hRT ▸ hbR) cP.down hcs ⟨cP, hplus, Or.inl rfl⟩) hcnb
    · have hUT : U = T := by
        by_contra hUT
        exact hnf' ⟨R, List.mem_filter.mpr ⟨hR, by simpa using hRT⟩, hRne'',
          ⟨U, List.mem_filter.mpr ⟨hU, by simpa using hUT⟩, hUne'', hdr⟩,
          ⟨bR, hbR, cP, hplus, hcs, hcnb, hcT''⟩, hall, hngsR⟩
      rw [hUT] at hdr
      obtain ⟨r, d, -, hTlev2, -, -⟩ := hdr
      have h1 := hTlev2 t₀ ht₀
      have h2 := hlevT t₀ ht₀
      have hcPy : cP.y = lvl R := by
        have hbRy := hlev R hR bR hbR
        rcases hplus with rfl | ⟨dd, hdd, rfl⟩
        · exact hbRy
        · rw [Pos.side_y]; exact hbRy
      have h3 := hlev T'' hT''r cP.down hcT''
      simp only [Pos.down_y] at h3
      omega

/-- **The sharp reserve-thaw bound** — the freeze case of `thaw_bound_wide`, exact. A
reserve-frozen slice sits at most ONE above its completed holder: the completing slice
is the ring's last foreign drain, pinned two below the ring by `Drains`, and the frozen
slice's own reserve cell — one below a ring block's plus — pins it at the ring's
underside, one above the drain. The `+2` of `thaw_bound_wide` is slack the anchor
absorbs; here the exit arm consumes the tight `+1`. -/
theorem frozen_thaw_sharp {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {T T'' : Finset Pos} {built : Finset Pos}
    (hlev : ∀ U ∈ remaining, ∀ p ∈ U, p.y = lvl U)
    (hT : T ∈ remaining) (hTne : T.Nonempty)
    (hgT : Gates schematic built T)
    (hT''r : T'' ∈ remaining)
    (hF : Frozen Ext schematic slices remaining built T'')
    (hnf' : ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) built T'') :
    lvl T'' ≤ lvl T + 1 := by
  obtain ⟨t₀, ht₀⟩ := hTne
  have hlevT : ∀ q ∈ T, q.y = lvl T := hlev T hT
  obtain ⟨R, hR, hRne'', ⟨U, hU, hUne'', hdr⟩,
    ⟨bR, hbR, cP, hplus, hcs, hcnb, hcT''⟩, hall, hngsR⟩ := hF
  by_cases hRT : R = T
  · exact absurd (hgT.1 bR (hRT ▸ hbR) cP.down hcs ⟨cP, hplus, Or.inl rfl⟩) hcnb
  · have hUT : U = T := by
      by_contra hUT
      exact hnf' ⟨R, List.mem_filter.mpr ⟨hR, by simpa using hRT⟩, hRne'',
        ⟨U, List.mem_filter.mpr ⟨hU, by simpa using hUT⟩, hUne'', hdr⟩,
        ⟨bR, hbR, cP, hplus, hcs, hcnb, hcT''⟩, hall, hngsR⟩
    rw [hUT] at hdr
    obtain ⟨r, d, -, hTlev2, -, -⟩ := hdr
    have h1 := hTlev2 t₀ ht₀
    have h2 := hlevT t₀ ht₀
    have hcPy : cP.y = lvl R := by
      have hbRy := hlev R hR bR hbR
      rcases hplus with rfl | ⟨dd, hdd, rfl⟩
      · exact hbRy
      · rw [Pos.side_y]; exact hbRy
    have h3 := hlev T'' hT''r cP.down hcT''
    simp only [Pos.down_y] at h3
    omega

/-- **The held-mint thaw dispatch.** When a
held pure-mint slice `T''` thaws because its sole remaining holder — the completing
slice `T`, pinned at the anchor (`hta`) — leaves the filtered ledger, exactly one of
three things holds. The band arithmetic (`Charges` pins `T` at `y` or `y − 1`, the
peel's touch row pins `T''` at `y` or `y + 1`) leaves only: the slice is SHALLOW
(`lvl T'' ≤ atop`, every sub-case but the deep leave), or it is the band-top slice of a
leave charge (`lvl T'' = atop + 1`, `y = atop`).

This proof states the actual invariant it establishes: the thaw is
anchor-local, with no claim that it has already acquired a route. -/
theorem held_thaw_level {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {T T'' : Finset Pos} {atop : ℤ}
    (hlev : ∀ U ∈ remaining, ∀ p ∈ U, p.y = lvl U)
    (hT : T ∈ remaining) (hTn : T.Nonempty)
    (hta : lvl T + 1 = atop)
    (hT''r : T'' ∈ remaining)
    (hH : Held Ext schematic slices remaining T'')
    (hnh' : ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'') :
    lvl T'' ≤ atop ∨ lvl T'' = atop + 1 := by
  classical
  obtain ⟨y, r, hpeel, U, hU, hUne, d, hch, hrd⟩ := hH
  have hUT : U = T := by
    by_contra hUT
    exact hnh' ⟨y, r, hpeel, U, List.mem_filter.mpr ⟨hU, by simpa using hUT⟩,
      hUne, d, hch, hrd⟩
  rw [hUT] at hch hU
  obtain ⟨t₀, ht₀⟩ := hTn
  have ht₀lev : t₀.y = lvl T := hlev T hT t₀ ht₀
  obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel.1
  have hq₂lev : q₂.y = lvl T'' := hlev T'' hT''r q₂ hq₂
  have hTlvl : lvl T = y ∨ lvl T = y - 1 := by
    rcases hch with ⟨hTy, -⟩ | ⟨hTy, -⟩
    · exact Or.inl (by have := hTy t₀ ht₀; omega)
    · exact Or.inr (by have := hTy t₀ ht₀; omega)
  have hT''lvl : lvl T'' = y ∨ lvl T'' = y + 1 := by
    rcases hq₂y with hq | hq
    · exact Or.inl (by omega)
    · exact Or.inr (by omega)
  by_cases hle : lvl T'' ≤ atop
  · exact Or.inl hle
  · have hleave : lvl T = y - 1 := by
      rcases hTlvl with h | h
      · exfalso; rcases hT''lvl with h' | h' <;> omega
      · exact h
    have hyatop : y = atop := by omega
    have hT''eq : lvl T'' = atop + 1 := by rcases hT''lvl with h' | h' <;> omega
    exact Or.inr hT''eq

/-- **Residency across a completion** — the certificate restricts to the filtered
pending list. A slice unsealed exactly by this completion had the completed slice as
its only blocker, so it sits one or two over it: the anchor arms absorb both depths by
arithmetic (`hta` — the completing slice sits at the anchor), uniformly across S1, M1,
and M2 now that M1 carries its own anchor disjunct. Reserve thaws are SELF-CONTAINED:
every conjunct rides `thaw_bound_wide` into its anchor arm (the deep case absorbed at
the equality). `Waiting` reads only the state, so it never thaws by filtering;
`GapSeeded` reads only the statics, so it never thaws at all. -/
theorem ResidentCert.filter_completion {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {T W : Finset Pos} {atop : ℤ} {σ : State}
    (hlev : ∀ U ∈ remaining, ∀ p ∈ U, p.y = lvl U)
    (hT : T ∈ remaining) (hTn : T.Nonempty)
    (hgT : Gates schematic σ.built T)
    (hta : lvl T + 1 = atop) (hafeet : atop ≤ σ.feet.y)
    -- the migrants above the fresh feet: delivered (the register outcome, round 53's
    -- C1) or re-mintable — the executors discharge by
    -- dispatch, with the fully-blocked corner as their one interim cell
    (h_remint : ∀ T'' ∈ remaining, T'' ≠ T → Gates schematic σ.built T'' →
      ¬ SealedOn σ (remaining.filter (· ≠ T)) T'' →
      ¬ Waiting schematic σ (T'' \ σ.built) →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) σ.built T'' →
      (SealedOn σ remaining T'' ∨ Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining σ.built T'') →
      ∀ h, StandingDep schematic σ (T'' \ σ.built) h → σ.feet.y < h →
      DeliveredB Ext schematic σ atop W (T'' \ σ.built) ∨
      PillaredMint schematic σ (T'' \ σ.built))
    (h : ResidentCert Ext schematic slices remaining W atop certY σ) :
    ResidentCert Ext schematic slices (remaining.filter (· ≠ T)) W atop certY σ := by
  obtain ⟨e, hc, hf, hcy, hs1, hm1, hm2, he⟩ := h
  have hdepth : ∀ T'' ∈ remaining, SealedOn σ remaining T'' →
      ¬ SealedOn σ (remaining.filter (· ≠ T)) T'' → lvl T'' ≤ lvl T + 2 := by
    intro T'' hT''r hsl hnsl'
    obtain ⟨C, hC, hCne, hbegC, p, hp, q, hq, hgq⟩ := hsl
    by_cases hCT : C = T
    · have h1 : p.y = lvl T'' := hlev T'' hT''r p hp
      have h2 : q.y = lvl T := hlev T hT q (hCT ▸ hq)
      rcases gateBox_y hgq with h3 | h3 <;> omega
    · exact absurd ⟨C, List.mem_filter.mpr ⟨hC, by simpa using hCT⟩,
        hCne, hbegC, p, hp, q, hq, hgq⟩ hnsl'
  refine ⟨e, hc, hf, hcy, ?_, ?_, ?_, he⟩
  · -- S1: migrants are exit-covered at their own witness or land anchor-near and
    -- re-mintable (`h_remint`); the rest restricts
    rintro T'' hT''f hg hnsl' hnw' hnh' hnf' ⟨hh, hSD⟩
    have hT''r : T'' ∈ remaining := (List.mem_filter.mp hT''f).1
    have hT''ne : T'' ≠ T := by simpa using (List.mem_filter.mp hT''f).2
    by_cases hsl : SealedOn σ remaining T''
    · by_cases hple : hh ≤ σ.feet.y
      · exact Or.inr (Or.inl ⟨hh, hSD, le_trans hple hf⟩)
      · rcases h_remint T'' hT''r hT''ne hg hnsl' hnw' hnh' hnf' (Or.inl hsl) hh hSD
            (by omega) with hD | hPM
        · exact Or.inl hD
        · exact Or.inr (Or.inr ⟨by have := hdepth T'' hT''r hsl hnsl'; omega, hPM⟩)
    · by_cases hH : Held Ext schematic slices remaining T''
      · by_cases hple : hh ≤ σ.feet.y
        · exact Or.inr (Or.inl ⟨hh, hSD, le_trans hple hf⟩)
        · rcases h_remint T'' hT''r hT''ne hg hnsl' hnw' hnh' hnf' (Or.inr (Or.inl hH))
              hh hSD (by omega) with hD | hPM
          · exact Or.inl hD
          · exact Or.inr (Or.inr ⟨by
              have := thaw_bound_wide hlev hT hTn hgT hT''r (Or.inl hH) hnh' hnf'
              omega, hPM⟩)
      · by_cases hF : Frozen Ext schematic slices remaining σ.built T''
        · by_cases hple : hh ≤ σ.feet.y
          · exact Or.inr (Or.inl ⟨hh, hSD, le_trans hple hf⟩)
          · rcases h_remint T'' hT''r hT''ne hg hnsl' hnw' hnh' hnf'
                (Or.inr (Or.inr hF)) hh hSD (by omega) with hD | hPM
            · exact Or.inl hD
            · exact Or.inr (Or.inr ⟨by
                have := thaw_bound_wide hlev hT hTn hgT hT''r (Or.inr hF) hnh' hnf'
                omega, hPM⟩)
        · exact hs1 T'' hT''r hg hsl hnw' hH hF ⟨hh, hSD⟩
  · -- M1: seal-evaporations land on the anchor arm; the held-mint thaw dispatches
    -- anchor-local (`held_thaw_level`); the reserve thaw is exit-bounded (`frozen_thaw_sharp`)
    intro T'' hT''f hg hnsl' hnw hnh' hnf' hngs hpil
    have hT''r : T'' ∈ remaining := (List.mem_filter.mp hT''f).1
    by_cases hsl : SealedOn σ remaining T''
    · exact Or.inr (Or.inr (by have := hdepth T'' hT''r hsl hnsl'; omega))
    · by_cases hH : Held Ext schematic slices remaining T''
      · rcases held_thaw_level hlev hT hTn hta hT''r hH hnh' with hle | heq
        · exact Or.inr (Or.inl (by omega))
        · exact Or.inr (Or.inr (by omega))
      · by_cases hF : Frozen Ext schematic slices remaining σ.built T''
        · exact Or.inr (Or.inl (by
            have := frozen_thaw_sharp hlev hT hTn hgT hT''r hF hnf'
            omega))
        · exact hm1 T'' hT''r hg hsl hnw hH hF hngs hpil
  · -- M2: gap-seeded — seal and reserve thaws anchor-pin; the held-mint thaw dispatches
    -- case-B-clean (its shallow sub-cases anchor-pin, the gap seed serving them)
    intro T'' hT''f hg hnsl' hnw hnh' hnf' hgs hpil
    have hT''r : T'' ∈ remaining := (List.mem_filter.mp hT''f).1
    by_cases hsl : SealedOn σ remaining T''
    · exact Or.inr (by have := hdepth T'' hT''r hsl hnsl'; omega)
    · by_cases hH : Held Ext schematic slices remaining T''
      · rcases held_thaw_level hlev hT hTn hta hT''r hH hnh' with hle | heq
        · exact Or.inr (by omega)
        · exact Or.inr (by omega)
      · by_cases hF : Frozen Ext schematic slices remaining σ.built T''
        · exact Or.inr (by
            have := thaw_bound_wide hlev hT hTn hgT hT''r (Or.inr hF) hnh' hnf'
            omega)
        · exact hm2 T'' hT''r hg hsl hnw hH hF hgs hpil

/-- **Residency across a completion, with the exit raised** — the destructured form the
completing executors use: the filtered certificate built outright from the completing
item's dispatches. The exit `m` covers the surviving exit-bounded populations (`hstand`
for unsuspended standing witnesses — mirrored: its third arm is the cert's own
anchor∧mint disjunct — and `hmint` for the owed mints); the anchor-pinned populations
are SELF-CONTAINED — seal-evaporations and thaws by depth arithmetic and the wide
bound, uniformly across the anchor arms — given the caller's unfiltered gap-seeded
anchor conjunct (`hgsm`), which every completing item carries in its own fresh
certificate. -/
theorem ResidentCert.filter_completion_raised {Ext : ℤ × ℤ → Prop}
    {schematic : Finset Pos} {slices remaining : List (Finset Pos)} {T W : Finset Pos}
    {atop : ℤ} {σ : State}
    (hlev : ∀ U ∈ remaining, ∀ p ∈ U, p.y = lvl U)
    (hT : T ∈ remaining) (hTn : T.Nonempty)
    (hgT : Gates schematic σ.built T)
    (hta : lvl T + 1 = atop) (hafeet : atop ≤ σ.feet.y)
    {m : Pos} (hclm : Climb σ σ.feet m) (hfm : σ.feet.y ≤ m.y) (hcm : certY ≤ m.y + 1)
    (hEm : Escape Ext σ m.y m.col)
    (hstand : ∀ T'' ∈ remaining, Gates schematic σ.built T'' →
      ¬ SealedOn σ remaining T'' →
      ¬ Waiting schematic σ (T'' \ σ.built) →
      ¬ Held Ext schematic slices remaining T'' →
      ¬ Frozen Ext schematic slices remaining σ.built T'' →
      ∀ h, StandingDep schematic σ (T'' \ σ.built) h →
      DeliveredB Ext schematic σ atop W (T'' \ σ.built) ∨ h ≤ m.y ∨
      (lvl T'' ≤ atop + 1 ∧ PillaredMint schematic σ (T'' \ σ.built)))
    (hmint : ∀ T'' ∈ remaining, Gates schematic σ.built T'' →
      ¬ SealedOn σ remaining T'' →
      ¬ Waiting schematic σ (T'' \ σ.built) →
      ¬ Held Ext schematic slices remaining T'' →
      ¬ Frozen Ext schematic slices remaining σ.built T'' →
      ¬ GapSeeded Ext schematic slices T'' →
      PillaredMint schematic σ (T'' \ σ.built) →
      DeliveredB Ext schematic σ atop W (T'' \ σ.built) ∨ lvl T'' ≤ σ.feet.y)
    (hgsm : ∀ T'' ∈ remaining, Gates schematic σ.built T'' →
      ¬ SealedOn σ remaining T'' →
      ¬ Waiting schematic σ (T'' \ σ.built) →
      ¬ Held Ext schematic slices remaining T'' →
      ¬ Frozen Ext schematic slices remaining σ.built T'' →
      GapSeeded Ext schematic slices T'' →
      PillaredMint schematic σ (T'' \ σ.built) →
      DeliveredB Ext schematic σ atop W (T'' \ σ.built) ∨ lvl T'' ≤ atop + 1)
    -- the migrants above the fresh feet: delivered or re-mintable (see
    -- `filter_completion`)
    (h_remint : ∀ T'' ∈ remaining, T'' ≠ T → Gates schematic σ.built T'' →
      ¬ SealedOn σ (remaining.filter (· ≠ T)) T'' →
      ¬ Waiting schematic σ (T'' \ σ.built) →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) σ.built T'' →
      (SealedOn σ remaining T'' ∨ Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining σ.built T'') →
      ∀ h, StandingDep schematic σ (T'' \ σ.built) h → σ.feet.y < h →
      DeliveredB Ext schematic σ atop W (T'' \ σ.built) ∨
      PillaredMint schematic σ (T'' \ σ.built)) :
    ResidentCert Ext schematic slices (remaining.filter (· ≠ T)) W atop certY σ := by
  have hdepth : ∀ T'' ∈ remaining, SealedOn σ remaining T'' →
      ¬ SealedOn σ (remaining.filter (· ≠ T)) T'' → lvl T'' ≤ lvl T + 2 := by
    intro T'' hT''r hsl hnsl'
    obtain ⟨C, hC, hCne, hbegC, p, hp, q, hq, hgq⟩ := hsl
    by_cases hCT : C = T
    · have h1 : p.y = lvl T'' := hlev T'' hT''r p hp
      have h2 : q.y = lvl T := hlev T hT q (hCT ▸ hq)
      rcases gateBox_y hgq with h3 | h3 <;> omega
    · exact absurd ⟨C, List.mem_filter.mpr ⟨hC, by simpa using hCT⟩,
        hCne, hbegC, p, hp, q, hq, hgq⟩ hnsl'
  refine ⟨m, hclm, hfm, hcm, ?_, ?_, ?_, hEm⟩
  · rintro T'' hT''f hg hnsl' hnw' hnh' hnf' ⟨hh, hSD⟩
    have hT''r : T'' ∈ remaining := (List.mem_filter.mp hT''f).1
    have hT''ne : T'' ≠ T := by simpa using (List.mem_filter.mp hT''f).2
    by_cases hsl : SealedOn σ remaining T''
    · by_cases hple : hh ≤ σ.feet.y
      · exact Or.inr (Or.inl ⟨hh, hSD, le_trans hple hfm⟩)
      · rcases h_remint T'' hT''r hT''ne hg hnsl' hnw' hnh' hnf' (Or.inl hsl) hh hSD
            (by omega) with hD | hPM
        · exact Or.inl hD
        · exact Or.inr (Or.inr ⟨by have := hdepth T'' hT''r hsl hnsl'; omega, hPM⟩)
    · by_cases hH : Held Ext schematic slices remaining T''
      · by_cases hple : hh ≤ σ.feet.y
        · exact Or.inr (Or.inl ⟨hh, hSD, le_trans hple hfm⟩)
        · rcases h_remint T'' hT''r hT''ne hg hnsl' hnw' hnh' hnf' (Or.inr (Or.inl hH))
              hh hSD (by omega) with hD | hPM
          · exact Or.inl hD
          · exact Or.inr (Or.inr ⟨by
              have := thaw_bound_wide hlev hT hTn hgT hT''r (Or.inl hH) hnh' hnf'
              omega, hPM⟩)
      · by_cases hF : Frozen Ext schematic slices remaining σ.built T''
        · by_cases hple : hh ≤ σ.feet.y
          · exact Or.inr (Or.inl ⟨hh, hSD, le_trans hple hfm⟩)
          · rcases h_remint T'' hT''r hT''ne hg hnsl' hnw' hnh' hnf'
                (Or.inr (Or.inr hF)) hh hSD (by omega) with hD | hPM
            · exact Or.inl hD
            · exact Or.inr (Or.inr ⟨by
                have := thaw_bound_wide hlev hT hTn hgT hT''r (Or.inr hF) hnh' hnf'
                omega, hPM⟩)
        · rcases hstand T'' hT''r hg hsl hnw' hH hF hh hSD with hDel | hb | hanch
          · exact Or.inl hDel
          · exact Or.inr (Or.inl ⟨hh, hSD, hb⟩)
          · exact Or.inr (Or.inr hanch)
  · intro T'' hT''f hg hnsl' hnw hnh' hnf' hngs hpil
    have hT''r : T'' ∈ remaining := (List.mem_filter.mp hT''f).1
    by_cases hsl : SealedOn σ remaining T''
    · exact Or.inr (Or.inr (by have := hdepth T'' hT''r hsl hnsl'; omega))
    · by_cases hH : Held Ext schematic slices remaining T''
      · rcases held_thaw_level hlev hT hTn hta hT''r hH hnh' with hle | heq
        · exact Or.inr (Or.inl (by omega))
        · exact Or.inr (Or.inr (by omega))
      · by_cases hF : Frozen Ext schematic slices remaining σ.built T''
        · exact Or.inr (Or.inl (by
            have := frozen_thaw_sharp hlev hT hTn hgT hT''r hF hnf'
            omega))
        · rcases hmint T'' hT''r hg hsl hnw hH hF hngs hpil with hDel | hb
          · exact Or.inl hDel
          · exact Or.inr (Or.inl (by omega))
  · intro T'' hT''f hg hnsl' hnw hnh' hnf' hgs hpil
    have hT''r : T'' ∈ remaining := (List.mem_filter.mp hT''f).1
    by_cases hsl : SealedOn σ remaining T''
    · exact Or.inr (by have := hdepth T'' hT''r hsl hnsl'; omega)
    · by_cases hH : Held Ext schematic slices remaining T''
      · rcases held_thaw_level hlev hT hTn hta hT''r hH hnh' with hle | heq
        · exact Or.inr (by omega)
        · exact Or.inr (by omega)
      · by_cases hF : Frozen Ext schematic slices remaining σ.built T''
        · exact Or.inr (by
            have := thaw_bound_wide hlev hT hTn hgT hT''r (Or.inr hF) hnh' hnf'
            omega)
        · exact hgsm T'' hT''r hg hsl hnw hH hF hgs hpil

/-- With no scaffolds standing there are no standing witnesses at all, so the certificate
reduces to its two mint conjuncts — and those keep their content at a pristine state,
where a ground-supported pillar fit is an owed mint like any other. Both are the caller's
one discharge (`hpm`), the anchor arm serving each. -/
theorem EscapeCert.resident_of_noscaf {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    (hs : σ.scaf = ∅) (hay : certY ≤ σ.feet.y + 1)
    (hpm : ∀ T ∈ remaining, Gates schematic σ.built T → ¬ SealedOn σ remaining T →
      ¬ Waiting schematic σ (T \ σ.built) →
      ¬ Held Ext schematic slices remaining T →
      ¬ Frozen Ext schematic slices remaining σ.built T →
      PillaredMint schematic σ (T \ σ.built) →
      DeliveredB Ext schematic σ delY W (T \ σ.built) ∨ lvl T ≤ atop + 1)
    (h : EscapeCert Ext σ) :
    ResidentCert Ext schematic slices remaining W atop certY σ delY := by
  obtain ⟨e, hc, hf, he⟩ := h
  exact ⟨e, hc, hf, by omega,
    fun T _ _ _ _ _ _ ⟨_, _, _, _, _, _, hsup, _⟩ =>
      absurd (hs ▸ hsup) (Finset.notMem_empty _),
    fun T hT hg hnsl hnw hnh hnf _ hpil =>
      (hpm T hT hg hnsl hnw hnh hnf hpil).imp id Or.inr,
    fun T hT hg hnsl hnw hnh hnf _ hpil => hpm T hT hg hnsl hnw hnh hnf hpil,
    he⟩

/-- **The ordinary landing on a standing dependent** — the v5 consumption. From an exit
at or above the service plane (the residency certificate's coverage), the run descends
outside, walks the corridor in at the plane, and lands IN the stance — the jump cell
over a direct pillar, the perch atop a lateral one — then places the dependent. No
climb, no launch: the destination is clean from the state alone (`GateSound` covers
scaffold cells, so nothing may sit in a pending dependent's sky box). -/
theorem standing_landing {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {b : Pos} {sh : Shape}
    (hI : Inv schematic σ)
    (hbschem : b ∈ schematic) (hbnb : b ∉ σ.built) (h0 : 0 ≤ b.y)
    (hfit : ShapeFits schematic σ b sh) (hcells : sh.cells b = [])
    (hsup : sh.support b ∈ σ.scaf)
    (hsky : ∀ p, skyBox b p → ¬ σ.solid p)
    (hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
    {e : Pos} (hcl : Climb σ σ.feet e) (hey : standingPlane sh b ≤ e.y)
    (hEe : Escape Ext σ e.y e.col)
    (hEs : Escape Ext σ (standingPlane sh b) (sh.support b).col) :
    ∃ es, WalkRun Ext schematic (Inv schematic) σ es
      ⟨insert b σ.built, σ.scaf, b.up⟩ ∧ blocky es := by
  have hst : sh.support b = b.down ∨ ∃ d ∈ dirs, sh.support b = b.side d := by
    cases sh with
    | direct => exact Or.inl rfl
    | lateral d => exact Or.inr ⟨d, hfit.hdir, rfl⟩
    | gap => simp [Shape.cells] at hcells
    | diag1 d => simp [Shape.cells] at hcells
    | diag2 d => simp [Shape.cells] at hcells
  have hsp : standingPlane sh b = (sh.support b).y + 1 := by
    cases sh with
    | direct =>
      change b.y = b.down.y + 1
      simp only [Pos.down_y]
      omega
    | lateral d =>
      change b.y + 1 = (b.side d).y + 1
      simp only [Pos.side_y]
    | gap => simp [Shape.cells] at hcells
    | diag1 d => simp [Shape.cells] at hcells
    | diag2 d => simp [Shape.cells] at hcells
  have hairb : ¬ σ.solid b := by
    rintro (h | h | h)
    · omega
    · exact hbnb h
    · exact hI.scafFree b h hbschem
  have hcell : ¬ σ.solid (sh.support b).up := by
    rcases hst with hs' | ⟨d, hd, hs'⟩
    · rw [hs', Pos.down_up]
      exact hairb
    · rw [hs']
      exact hsky _ (skyBox_side_up b hd)
  have hhead : ¬ σ.solid (sh.support b).up.up := by
    rcases hst with hs' | ⟨d, hd, hs'⟩
    · rw [hs', Pos.down_up]
      exact hsky _ ⟨b, Or.inl rfl, Or.inl rfl⟩
    · rw [hs']
      exact hsky _ (skyBox_side_upUp b hd)
  obtain ⟨es₁, hrun₁, hbl₁⟩ := climb_run (Ext := Ext) (schematic := schematic) hI hcl
  have hIe : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
    ⟨hI.gateSound, hI.scafFree⟩
  have hEe' : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) e.y e.col :=
    Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hEe
  have hEs' : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) (standingPlane sh b)
      (sh.support b).col :=
    Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hEs
  obtain ⟨c₀, hc₀, hwout⟩ := hEe'.walk_out
  have he_eq : colPos e.col e.y = e := rfl
  have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₀ e.y)
      (colPos (sh.support b).col (standingPlane sh b)) :=
    hEs'.walk_in hc₀ hey
  have hsup_eq : colPos (sh.support b).col (standingPlane sh b) = (sh.support b).up := by
    rw [hsp]
    exact colPos_up_of_lev rfl
  have hwalk : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) e ((sh.support b).up) :=
    (he_eq ▸ hwout).trans (hsup_eq ▸ hwin)
  have htel : Step schematic (⟨σ.built, σ.scaf, e⟩ : State) (.returnManeuver (sh.support b).up)
      ⟨σ.built, σ.scaf, (sh.support b).up⟩ := by
    refine .returnManeuver ?_ hcell hhead ?_
    · change ((sh.support b).up).y ≤ e.y
      simp only [Pos.up_y]
      omega
    · rw [Pos.up_down]
      exact Or.inr (Or.inr hsup)
  have hI1 : Inv schematic (⟨σ.built, σ.scaf, (sh.support b).up⟩ : State) := hIe.step htel
  have hplace : Step schematic (⟨σ.built, σ.scaf, (sh.support b).up⟩ : State)
      (.placeBlock b) ⟨insert b σ.built, σ.scaf, b.up⟩ := by
    refine .placeBlock hbschem hairb ?_ ?_ hhead hgateb
    · rcases hst with hs' | ⟨d, hd, hs'⟩
      · exact Or.inl (by rw [hs', Pos.down_up])
      · exact Or.inr ⟨d, hd, by rw [hs']⟩
    · change σ.solid ((sh.support b).up).down
      rw [Pos.up_down]
      exact Or.inr (Or.inr hsup)
  have hrun : WalkRun Ext schematic (Inv schematic) σ
      (es₁ ++ [.returnManeuver (sh.support b).up, .placeBlock b])
      ⟨insert b σ.built, σ.scaf, b.up⟩ :=
    hrun₁.append (.cons hIe htel (Maneuver.walk hwalk)
      (.cons hI1 hplace trivial (.nil (hI1.step hplace))))
  exact ⟨es₁ ++ [.returnManeuver (sh.support b).up, .placeBlock b], hrun,
    blocky_append hbl₁
      (blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) blocky_nil))⟩

/-- **The parked follow-up** — what a one-low state owes: a deep pillar cell was just
placed in the feet's own column, and one action at the LITERAL feet re-tops the anchor.
Either the gap dependent (jump-placeable at the feet cell — the fresh pillar is its
support) or the diag2 upper cell (scaffold-placeable at the feet — the lower cell just
landed). Constructed by `stepPillar` from the mint's own data, consumed by the progress
tier as the immediate offer. -/
def PillarFollowUp (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop : ℤ) (σ : State) :
    Prop :=
  (∃ T' ∈ remaining, ∃ b' ∈ T', b' ∉ σ.built ∧ σ.feet = b' ∧ b'.y + 1 = atop ∧
    ¬ Begun σ T' ∧ Gates schematic σ.built T' ∧
    PeelEligibleB Ext schematic slices remaining T' ∧
    ¬ Frozen Ext schematic slices remaining σ.built T' ∧
    (∀ C ∈ remaining, C ≠ T' → Begun σ C → ∀ p ∈ T', ∀ q ∈ C, ¬ gateBox p q) ∧
    (∀ C ∈ remaining, C ≠ T' → Begun σ C → lvl C < lvl T') ∧
    σ.solid b'.down ∧ (∀ q ∈ schematic, gateBox b' q → q ∈ σ.built) ∧
    ResidentCert Ext schematic slices remaining (windowStep W b') (b'.y + 1) (b'.y + 2)
      ⟨insert b' σ.built, σ.scaf, b'.up⟩) ∨
  (∃ T' ∈ remaining, ∃ b' ∈ T', b' ∉ σ.built ∧ b'.y + 1 = atop ∧ ¬ Begun σ T' ∧
    Gates schematic σ.built T' ∧ PeelEligibleB Ext schematic slices remaining T' ∧
    ¬ Frozen Ext schematic slices remaining σ.built T' ∧
    (∀ C ∈ remaining, C ≠ T' → Begun σ C → ∀ p ∈ T', ∀ q ∈ C, ¬ gateBox p q) ∧
    (∀ C ∈ remaining, C ≠ T' → Begun σ C → lvl C < lvl T') ∧
    ∃ d ∈ dirs, σ.feet = b'.side d ∧ (b'.side d).down ∈ σ.scaf ∧
      freeCell schematic σ (b'.side d) ∧
      (∀ q ∈ schematic, gateBox (b'.side d) q → q ∈ σ.built) ∧
      ¬ σ.solid (b'.side d).up ∧ ¬ σ.solid (b'.side d).up.up ∧
      ResidentCert Ext schematic slices remaining (W.filter (fun q => q.y = b'.y)) (b'.y + 1)
        (b'.y + 2) ⟨σ.built, insert (b'.side d) σ.scaf, (b'.side d).up⟩)

/-- The old two-plane driver state. This is deliberately not a field of `BraidSched`:
all structural scheduler invariants survive a general retained scaffold placement, while
only the legacy progress proof needs this narrower dispatch. -/
def LegacyParked (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop : ℤ)
    (σ : State) : Prop :=
  σ.feet.y = atop ∨
    (σ.feet.y + 1 = atop ∧ PillarFollowUp Ext schematic slices remaining W atop σ)

open Classical in
/-- **A canonical geometric commitment.** This names one live `Relocked` witness exactly,
which is enough to construct the model invariant below. It is NOT yet Java's historical
`scaffoldOnto` choice: `acceptedCounter_commitmentAmbiguous` exhibits one state and slice
with two different exact `Committed` owed sets. A Java refinement must therefore carry the
selected fit through time or prove a deterministic selection function agrees with this one. -/
noncomputable def committedCells (schematic : Finset Pos) (σ : State) (T : Finset Pos) :
    Finset Pos :=
  if h : Relocked schematic σ T then
    (h.choose_spec.2.choose.cells h.choose).toFinset
  else ∅

/-- The named cells are a commitment: the witness they came from is the commitment's fit. -/
theorem committed_of_committedCells {schematic : Finset Pos} {σ : State} {T : Finset Pos}
    (h : Relocked schematic σ T) :
    Committed schematic σ (committedCells schematic σ T) T := by
  refine ⟨h.choose, h.choose_spec.1, h.choose_spec.2.choose,
    h.choose_spec.2.choose_spec.1, h.choose_spec.2.choose_spec.2.1,
    h.choose_spec.2.choose_spec.2.2, ?_⟩
  rw [committedCells, dif_pos h]

open Classical in
/-- **The model's state-derived commitment map.** Pointwise, not by induction: each slice
born above the anchor that carries a clean cell-owing fit (`Relocked`) gets one such fit's
cells named as gates of itself, and every other slice is named nothing. The naming is keyed
twice — on standing scaffold and on the anchor — so both negative facts the class needs come
out definitionally: nothing stands, nothing is named, and a live name always has its own
above-anchor re-lock behind it. This is a proof-side choice, not yet a refinement of Java's
persisted `dependSliceOnScaffold` gate; the ambiguity theorem cited by `committedCells`
precludes recovering that historical choice from `(σ, T)` alone.

Keying the CLEARING on the anchor as well as the naming is Java's plane test read in both
directions (`handlePeelUnlock`, `Planner.java:639-640`,
`freed.blocks.get(0).y <= playerSuperposition.y`): at or below the feet a freed slice is
REGISTERED, never pillared. The model's at-or-below population needs no pillar either —
`relocked_low_delivered` serves it from its own fit, whose cells the entry run jump-places and
breaks inside the placement (`ShapeFits.placeEntryBlock`) — so the map is *not* monotone, and
must not be: the anchor rises past a named slice, and holding the name would lock a slice the
block menu has to serve. -/
noncomputable def owedAt (schematic : Finset Pos) (σ : State) (atop : ℤ)
    (T : Finset Pos) : Finset Pos :=
  if σ.scaf.Nonempty ∧ atop < lvl T ∧ Relocked schematic σ T then
    committedCells schematic σ T else ∅

/-- A name is never stale: it comes with standing scaffold, the anchor under it, and the live
cell-owing fit it was read off. -/
theorem owedAt_live {schematic : Finset Pos} {σ : State} {atop : ℤ} {T : Finset Pos}
    (h : (owedAt schematic σ atop T).Nonempty) :
    σ.scaf.Nonempty ∧ atop < lvl T ∧ Relocked schematic σ T := by
  by_contra hc
  rw [owedAt, if_neg hc] at h
  exact absurd h (by simp)

/-- Above the anchor with something standing, a re-lock IS named — `dependSliceOnScaffold`
(`SliceManager.java:981-983`) on the one scored candidate. -/
theorem owedAt_committed {schematic : Finset Pos} {σ : State} {atop : ℤ} {T : Finset Pos}
    (hsc : σ.scaf.Nonempty) (hhigh : atop < lvl T) (hRL : Relocked schematic σ T) :
    Committed schematic σ (owedAt schematic σ atop T) T := by
  rw [owedAt, if_pos ⟨hsc, hhigh, hRL⟩]
  exact committed_of_committedCells hRL

/-- The proof-side producer, packaged: every state has a geometric commitment map, and both
of the class's negative fields come with it. Java agreement remains a separate refinement
obligation because the selected candidate is historical data, not a function of this state. -/
theorem exists_committed (schematic : Finset Pos) (σ : State) (atop : ℤ) :
    ∃ owed : Finset Pos → Finset Pos,
      (∀ U, (owed U).Nonempty →
        σ.scaf.Nonempty ∧ atop < lvl U ∧ Relocked schematic σ U) ∧
      (σ.scaf.Nonempty → ∀ T, atop < lvl T → Relocked schematic σ T →
        Committed schematic σ (owed T) T) :=
  ⟨owedAt schematic σ atop, fun _ h => owedAt_live h,
    fun hsc _ hhigh hRL => owedAt_committed hsc hhigh hRL⟩

/-- **The braid-level class invariant.** The state is the true built set with the feet
atop the last placement; `W` is the window — the cells placed since the current level
opened, the rider prefix. The ledger fields are the span class's, unchanged, plus the
untouched reserve (`sep`). The stack fields carry what the braid's corridors need:
`opensTops` (a begun slice's built cells keep two open cells above — its frontier
route and fresh certificate run along its own top), `stackSep` (begun footprints never
overlap begun columns — what preserves `opensTops` and keeps every begun frontier
placeable), and `braidLe` (every begun slice sits at or below one under the feet — the
maxY reading of the open stack). `deliv` is the span tower's delivery disjunction with
the `Cont` prefix re-anchored on the window, plus the sealed suspension: a slice over a
begun blocker's columns (`SealedOn`) owes no arm until the blocker completes. The pillar
arm is ANCHOR-KEYED: a scaffold-suspended slice is excused only as the standing pin
(`StandingDep`) or as a mint born strictly above the anchor — `handlePeelUnlock`'s plane test
(`Planner.java:640`). At or below the anchor an owed mint is *delivered* by its own fit
(`pillared_split_low`), so the arm excuses nothing there. -/
structure BraidSched (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop certY : ℤ)
    (σ : State) (owed : Finset Pos → Finset Pos) :
    Prop where
  inv : Inv schematic σ
  builtSub : σ.built ⊆ schematic
  grounded : ScafGrounded σ
  cover : ∀ q ∈ schematic, q ∉ σ.built → ∃ T ∈ remaining, q ∈ T
  pend : ∀ T ∈ remaining, ∃ q ∈ T, q ∉ σ.built
  rsub : ∀ U ∈ remaining, U ∈ slices
  rdisj : remaining.Pairwise (fun A B => Disjoint A B)
  full : ∀ S ∈ slices, S ∈ remaining ∨ ∀ q ∈ S, q ∈ σ.built
  psound : PeelSoundBlk Ext schematic slices remaining σ
  begunGates : ∀ T ∈ remaining, Begun σ T → Gates schematic σ.built T
  sep : ReserveUntouched Ext schematic slices remaining σ
  opensTops : ∀ T ∈ remaining, Begun σ T → ∀ p ∈ T, p ∈ σ.built →
    p.up ∉ σ.built ∧ p.up.up ∉ σ.built
  -- Java's unlock discipline as a state fact: a begun (or completed) slice had every
  -- gating slice complete at its first placement (`SliceManager.settle` admits a
  -- candidate only at `gatesRemaining == 0`), and completeness is monotone — so no
  -- pending slice owns a schematic gate cell of any begun slice of the family.
  -- Quantified over `slices`, not `remaining`: the unseal delivery needs it for
  -- COMPLETED blockers too (a built plus-side middle cell's owner is begun, and this
  -- field is what refutes a pending deep owner beneath it).
  javaGatesInv : ∀ S ∈ slices, Begun σ S →
    ∀ g ∈ remaining, g ≠ S → ∀ p ∈ S, ∀ q ∈ g, ¬ gateBox p q
  Wsub : W ⊆ σ.built
  Wlev : ∀ q ∈ W, q.y + 1 = atop
  braidLe : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ atop
  -- the certified plane: the anchor is its lower bound (the census fact), and the
  -- delivery vocabulary concludes at it — Java's escape-guarantee ratchet as data
  certLe : atop ≤ certY
  feetOK : σ.solid σ.feet.down ∧ ¬ σ.solid σ.feet ∧ ¬ σ.solid σ.feet.up
  -- OQ3 DECOUPLING (owner ruled (c3), 2026-08-07), COMPLETED by the PLANE SPLIT (e1):
  -- the certificate's EXIT is judged at the PERCH-COVERED plane `σ.feet.y + 1`, never
  -- at the ratcheted `certY` — the exit's coverage of the delivery plane is FALSE at
  -- real accepted instants (the 2026-08-07 seam census) — while its POPULATION arms
  -- are judged at `certY`, with the delivery families (`deliv`, and the items'
  -- `guard`/`wake`/`unseals`/`cont`) alongside them. Judging the populations at the
  -- anchor instead is refuted on both corpora (213 of 480 measured instants; see
  -- `ResidentCert`'s own docstring). In the flat driver `certY = atop`, so this field
  -- reads there exactly as the single-plane spelling did.
  escape : ResidentCert Ext schematic slices remaining W atop (σ.feet.y + 1) σ certY
  deliv : ∀ T ∈ remaining, Gates schematic σ.built T →
    DeliveredB Ext schematic σ certY W (T \ σ.built) ∨
    Waiting schematic σ (T \ σ.built) ∨
    SealedOn σ remaining T ∨
    ((Held Ext schematic slices remaining T ∨
      Frozen Ext schematic slices remaining σ.built T) ∧
      Serviceable schematic σ (T \ σ.built)) ∨
    -- ROUND-3: the pillar tier consumes this; the mint half survives only above the anchor
    (σ.scaf.Nonempty ∧ ((∃ h, StandingDep schematic σ (T \ σ.built) h) ∨
      (atop < lvl T ∧ PillaredMint schematic σ (T \ σ.built))))
  -- ROUND-114: the proof-side pillar-gate population, per slice, keyed on the anchor
  -- AND on standing scaffold. `owed T` is the cells `dependSliceOnScaffold` made gates of `T`
  -- and no other slice (`SliceManager.java:981-983`), so `Gates` reads `owed T` — never a
  -- global set, which
  -- over-locks. The `σ.scaf.Nonempty` premise is
  -- what keeps the scaffold-free driver out of the population: the exemption's mint half
  -- already carries it, so the mint arm never needs the field while nothing stands, and
  -- at `σ.scaf = ∅` the map stays empty — which it must, because a born-above `Relocked` slice
  -- exists at `init`'s own state (a cap over a hollow column) and committing it would lock the
  -- very slice `complete_flat` builds by placing that same cell transiently inside the cap's
  -- own run (`ShapeFits.placeEntryBlock`).
  committed : σ.scaf.Nonempty → ∀ T ∈ remaining, atop < lvl T →
    Relocked schematic σ T → Committed schematic σ (owed T) T
  -- ROUND-116: a MODEL NAME IS NEVER STALE — the exact converse of `committed`, and
  -- the field that makes the owed-form gate predicate decidable-by-geometry at every consumer.
  -- A named slice
  -- has standing scaffold somewhere (nothing persists, nothing is named — `owedFlat`), sits
  -- strictly above the anchor (`handlePeelUnlock`'s plane test, `Planner.java:639-640`: at or
  -- below the feet a freed slice is REGISTERED, never pillared), and carries the live
  -- cell-owing fit the name came from. `exists_committed` supplies it definitionally, being a
  -- function of the state; the price is that the map is not monotone, which it must not be —
  -- see that producer's note.
  owedLive : ∀ T, (owed T).Nonempty →
    σ.scaf.Nonempty ∧ atop < lvl T ∧ Relocked schematic σ T

variable {owed : Finset Pos → Finset Pos}

/-- **Begun footprints never stack** — the own-column, both-begun projection of
`javaGatesInv`: two begun pending slices keep each other's columns out of their
undersides. -/
theorem BraidSched.stackSep {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed) :
    ∀ T ∈ remaining, ∀ C ∈ remaining, T ≠ C → Begun σ T → Begun σ C →
      ∀ p ∈ T, p.down ∉ C ∧ p.down.down ∉ C := by
  intro T hT C hC hne hbT _ p hp
  refine ⟨fun h => ?_, fun h => ?_⟩
  · exact hW.javaGatesInv T (hW.rsub T hT) hbT C hC (fun e => hne e.symm) p hp
      p.down h (gateBox_down p)
  · exact hW.javaGatesInv T (hW.rsub T hT) hbT C hC (fun e => hne e.symm) p hp
      p.down.down h (gateBox_downDown p)

/-- **A sealed slice is never begun**: its witness blocker is a pending owner of one of
its gate cells, which `javaGatesInv` denies every begun slice — Java mints no work for
a locked slice, so nothing of it is ever placed while a gating slice pends. -/
theorem BraidSched.not_begun_of_sealedOn {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {T : Finset Pos}
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hT : T ∈ remaining) (hs : SealedOn σ remaining T) : ¬ Begun σ T := by
  intro hbeg
  obtain ⟨C, hC, hne, -, p, hp, q, hq, hgq⟩ := hs
  exact hW.javaGatesInv T (hW.rsub T hT) hbeg C hC hne p hp q hq hgq

/-- **Nothing standing, nothing named.** The pillar gate is the *persistent* pillar's gate, so
while no pillar persists there is nothing for it to name. This is what keeps the whole
population out of the scaffold-free driver: `complete_flat` runs at `σ.scaf = ∅` throughout, so
the owed-form and the plain `Gates` coincide along it. -/
theorem BraidSched.owedFlat {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (h : σ.scaf = ∅) (T : Finset Pos) : owed T = ∅ := by
  rw [← Finset.not_nonempty_iff_eq_empty]
  exact fun hne => absurd (hW.owedLive T hne).1 (by rw [h]; simp)

/-- **The owed-form gate predicate, free at or below the anchor.** A name is only ever live
strictly above the anchor (`owedLive`), so an at-or-below slice carries no pillar gate at all
and the owed-form predicate is the plain one — `handlePeelUnlock`'s plane test
(`Planner.java:639-640`) as a projection. -/
theorem BraidSched.gates_owed_of_le {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {T : Finset Pos}
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hle : lvl T ≤ atop) (hg : Gates schematic σ.built T) :
    Gates schematic σ.built T (owed T) σ.scaf :=
  ⟨hg.1, fun _ _ c hc _ => absurd (hW.owedLive T ⟨c, hc⟩).2.1 (by omega)⟩

/-- **The owed-form gate predicate, free while nothing stands.** The whole population is out
of the scaffold-free driver: at `σ.scaf = ∅` the owed-form and the plain `Gates` coincide. -/
theorem BraidSched.gates_owed_of_flat {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {T : Finset Pos}
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hflat : ¬ σ.scaf.Nonempty) (hg : Gates schematic σ.built T) :
    Gates schematic σ.built T (owed T) σ.scaf :=
  ⟨hg.1, fun _ _ c hc _ => absurd (hW.owedLive T ⟨c, hc⟩).1 hflat⟩

/-- **The owed-form gate predicate, free off the re-lock.** A name always has a live
cell-owing fit behind it, so a slice with none carries no pillar gate. -/
theorem BraidSched.gates_owed_of_not_relocked {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {T : Finset Pos}
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hRL : ¬ Relocked schematic σ T) (hg : Gates schematic σ.built T) :
    Gates schematic σ.built T (owed T) σ.scaf :=
  ⟨hg.1, fun _ _ c hc _ => absurd (hW.owedLive T ⟨c, hc⟩).2.2 hRL⟩

/-- **A begun slice is never pillar-locked.** `braidLe` puts it a plane under the anchor and a
name is only live above it — the keying, as a projection: the
state that refutes the unkeyed field is exactly a begun slice's, and here it is harmless. -/
theorem BraidSched.gates_begun {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {T : Finset Pos}
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hT : T ∈ remaining) (hbeg : Begun σ T) :
    Gates schematic σ.built T (owed T) σ.scaf :=
  hW.gates_owed_of_le (by have := hW.braidLe T hT hbeg; omega) (hW.begunGates T hT hbeg)

/-- **The pure standing exemption, on demand.** With the slice's own commitment named, the
plane-blind mint half of the delivery disjunction is *derivable* away: above the anchor a
re-locked slice fails the owed-form `Gates` outright (`gates_locked_of_committed`), so a
consumer that holds the owed-form predicate for the slice it is asking about sees only the
standing pin. This is the mint arm with the class supplying the field — the projection
every menu obligation whose `Gates` premise is owed-form consumes, and the reason `deliv`'s own
premise may stay plain: the pure reading is a theorem, not a second field.

WHAT MAKES THE SEVENTEEN PURE SITES REACHABLE is that `BraidConforming.gates` reads the
owed-form too, so the block menu never offers a block of a slice `dependSliceOnScaffold` has
locked (`SliceManager.java:981-983`) — Java's serve loop never places from a locked slice.
`PillarConforming.gates` stays PLAIN and must: the pillar item's subject is the scaffold cell
`addScaffold` minted, and the slice it serves is exactly the locked one, so an owed-form field
there would refuse the tier in the only case it exists for. The flip's whole cost is
`progress_topped`'s pillar-tier dispatch (`hlockfoot`), and `owedLive` pays it: a live name puts
the slice strictly above the anchor, the mint tier's trigger — or a bare delivery, through
`deliveredB_near_anchor` — puts it within one, and `braid_mint_based` takes it from there. That
dispatch is confined to `σ.scaf.Nonempty` states, which is exactly where `progress`'s
`hbase`/`BaseRoute` and `braid_mint_based` already live, and exactly the states `complete_flat`
never visits. So the scaffold-free driver, and with it the headline, stays outside it. -/
theorem BraidSched.deliv_pure {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {T : Finset Pos}
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hT : T ∈ remaining)
    (hg : Gates schematic σ.built T (owed T) σ.scaf) :
    DeliveredB Ext schematic σ certY W (T \ σ.built) ∨
    Waiting schematic σ (T \ σ.built) ∨
    SealedOn σ remaining T ∨
    ((Held Ext schematic slices remaining T ∨
      Frozen Ext schematic slices remaining σ.built T) ∧
      Serviceable schematic σ (T \ σ.built)) ∨
    (σ.scaf.Nonempty ∧ ∃ h, StandingDep schematic σ (T \ σ.built) h) := by
  rcases hW.deliv T hT (Gates.toPlain hg) with
    hD | hWt | hS | hHF | ⟨hne, hsd | ⟨hhigh, hm⟩⟩
  · exact Or.inl hD
  · exact Or.inr (Or.inl hWt)
  · exact Or.inr (Or.inr (Or.inl hS))
  · exact Or.inr (Or.inr (Or.inr (Or.inl hHF)))
  · exact Or.inr (Or.inr (Or.inr (Or.inr ⟨hne, hsd⟩)))
  · exact absurd hg (gates_locked_of_committed (hW.committed hne T hT hhigh hm))

/-- **The braid menu.** One entry per legal next block `b` of pending slice `T`, judged
at the true state — the span menu with its one-open-span field
replaced by the stack discipline: `braid` demands every *other* begun pending slice sit
at or below the placement's level, and `entrySeal` bars a slice from *beginning* while
its footprint overlaps a begun slice's columns, in either direction. The anchored
fields (`guard`, `cont`, `wake`, `unseals`, `esc`) are judged at the placement's own
post-state, with the delivery prefix the stepped window `windowStep W b` and the
delivery conclusions at the item's certified plane `certY` — the landing is its lower
bound (`certLe`), Java's escape-guarantee ratchet the rest — while `guard` and
`wake` obligate only unsealed slices, and `unseals` delivers what this placement's
completion unparks (Java's forced connection at the just-completed surface). `sep` is
the untouched-reserve rendering of the Java reservation (it implies `Reserved`
outright, `ReserveUntouched.reserved`) — with `braid` and `entrySeal`, the recorded
narrowings that define this class. Nothing else may be strengthened to ease a proof. The
scaffold-work exemption on `guard`/`wake`/`unseals` is keyed on the placement's own plane
`b.y + 1` (the anchor the obligation delivers at): the standing pin is excused, an owed mint
only when the served slice is born above that plane.

`gates` reads BOTH gate populations (`Gates schematic σ.built T (owed T) σ.scaf`), so a slice
`dependSliceOnScaffold` has locked on an unplaced pillar cell is not on this menu at all — Java
serves the scaffold, never a block of the locked slice. That is the third recorded narrowing,
and `progress_topped`'s pillar-tier dispatch is what pays for it. The fourth (owner ruled,
2026-08-07) narrows `wake` and `unseals` to the same owed-form `Gates` that `guard` already
carries: a live-locked slice owes no wake/unseal delivery — its delivery is its column's
continuation, dispatched through `owedLive`/`committed` to the deliv disjunction's pillar
arm — with the recorded reason quoted at the two fields. -/
structure BraidConforming (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining remaining' : List (Finset Pos))
    (owed : Finset Pos → Finset Pos) (W : Finset Pos) (certY : ℤ) (σ : State)
    (T : Finset Pos) (b : Pos) : Prop where
  mem : T ∈ remaining
  block : b ∈ T
  unbuilt : b ∉ σ.built
  gates : Gates schematic σ.built T (owed T) σ.scaf
  elig : PeelEligibleB Ext schematic slices remaining T
  post : ((T \ insert b σ.built).Nonempty ∧ remaining' = remaining) ∨
    (T \ insert b σ.built = ∅ ∧ remaining' = remaining.filter (· ≠ T))
  sep : ReserveUntouched Ext schematic slices remaining' ⟨insert b σ.built, σ.scaf, b.up⟩
  braid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C ≤ b.y
  -- A slice may not BEGIN while any begun slice owns a schematic gate cell of it —
  -- Java's slice-granular unlock at the serve: `blockPlaced` throws on a locked slice,
  -- and unlocked means every gating slice complete, so no pending owner exists at all
  -- (an unbegun owner's cell is unbuilt and already fails `gates`). The mirror
  -- direction stays own-column: it protects the begun slice's vertical airspace
  -- (`opensTops`), a fact about the two cells over a built stance, not about gates.
  entrySeal : ¬ Begun σ T → ∀ C ∈ remaining, C ≠ T → Begun σ C →
    (∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q) ∧
    (∀ q ∈ C, q.down ∉ T ∧ q.down.down ∉ T)
  nf : ¬ Frozen Ext schematic slices remaining σ.built T
  route : AccessibleFrom Ext schematic σ {q | q ∈ schematic ∧ q ∉ σ.built} σ.feet b ∨
    PlacedRun Ext schematic σ b
  -- the certified plane the delivery obligations conclude at: the landing is its
  -- lower bound (Java's raise arm), and severance may pin it exactly there
  certLe : b.y + 1 ≤ certY
  guard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' (owed T') σ.scaf →
    ¬ Waiting schematic σ (T' \ σ.built) →
    ¬ SealedOn σ remaining T' →
    ¬ Held Ext schematic slices remaining T' →
    ¬ Frozen Ext schematic slices remaining σ.built T' →
    ¬ (σ.scaf.Nonempty ∧ ∃ h, StandingDep schematic σ (T' \ σ.built) h) →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ certY
      (windowStep W b) (T' \ σ.built)
  cont : ∀ w ∈ T, w ∉ σ.built → w ≠ b →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ certY
      (windowStep W b) (T \ insert b σ.built)
  -- OWED-FORM NARROWING (owner ruled, 2026-08-07): like `guard`, the wake reads the
  -- owed-form `Gates`, so a slice a live pillar commitment still owes cells to owes NO
  -- wake delivery — its delivery is its column's continuation, dispatched to the pillar
  -- arm. Java-faithful: `settle` structurally cannot wake a live-locked slice
  -- (`SliceManager.java:861-863`), and the release assert is unreachable because
  -- burst-run selection is freeze-aware; a committed column is runnable only while every
  -- owner re-locked behind its top cell is not `reserveFrozen`, consulted by both the
  -- menu condition (`chainFrozen`) and the serving choice (`pillarColumnRunnable`) so
  -- they cannot disagree; the freeze cannot change between selection and landing because
  -- a burst's interior places only scaffold cells, which never move the ring conditions
  -- (`unstartedDirectGates` moves only at schematic first blocks, `pendingLeavesByLevel`
  -- only at leave completions); freeze onset against a live base withdraws it, and the
  -- thaw at the drain's completion re-emits it — no deadlock since a reserve is never a
  -- drain (`bottom_thaw`). The exclusion is recorded here, model-side: `deliveryDomains`
  -- judges the locked population in every family, so the checker imposes MORE than this
  -- field asks and acceptance discharges it a fortiori.
  wake : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' (owed T') σ.scaf →
    ¬ Waiting schematic σ (T' \ σ.built) →
    ¬ SealedOn σ remaining T' →
    (Held Ext schematic slices remaining T' ∨
      Frozen Ext schematic slices remaining σ.built T') →
    ¬ Held Ext schematic slices remaining' T' →
    ¬ Frozen Ext schematic slices remaining' (insert b σ.built) T' →
    ¬ (σ.scaf.Nonempty ∧ ((∃ h, StandingDep schematic σ (T' \ σ.built) h) ∨
      (b.y + 1 < lvl T' ∧ PillaredMint schematic σ (T' \ σ.built)))) →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ certY
      (windowStep W b) (T' \ σ.built)
  -- The scaffold exemption here is the `Pillared` umbrella, not bare `StandingDep`: a
  -- plus-side unseal whose diagonal fit rests on a STANDING pillar cell (`diag1` over a
  -- scaffolded middle) has no cell-free shape to pin, so it rides the pillar tier's
  -- suspension and re-lands with that tier's machinery — `pillared_split_low` splits
  -- the umbrella at consumption into the standing pin, the born-above mint, or a
  -- `WalkReach` at the anchor. The flat driver never reaches the arm (`σ.scaf = ∅`
  -- throughout `complete_flat`), and the pillar tier's marked-temporaries revisit owns
  -- its delivery.
  --
  -- OWED-FORM NARROWING (owner ruled, 2026-08-07): the unseal too reads the owed-form
  -- `Gates` (at the post built set, the state it is judged at), for the same recorded
  -- reason as `wake` — a live-locked slice owes no unseal delivery; the release IS the
  -- throw-enforced column continuation (`Planner.java:652-658, 1080-1130`), and the
  -- checker's U family judges a live lock's target exactly as the W family does.
  -- A locked slice CAN be wide-sealed (the commitment's seal loop is own-column only),
  -- which is why the exclusion must be recorded here rather than derived.
  unseals : ∀ T' ∈ remaining, T' ≠ T → SealedOn σ remaining T' →
    ¬ SealedOn ⟨insert b σ.built, σ.scaf, b.up⟩ remaining' T' →
    Gates schematic (insert b σ.built) T' (owed T') σ.scaf →
    ¬ Waiting schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (T' \ insert b σ.built) →
    ¬ ((⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf.Nonempty ∧
      Pillared schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (T' \ insert b σ.built)) →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ certY
      (windowStep W b) (T' \ σ.built)
  -- OQ3 DECOUPLING (c3) COMPLETED by the PLANE SPLIT (e1), both owner-ruled 2026-08-07:
  -- the EXIT is judged at the perch-covered plane `b.y + 2` — the landing feet are
  -- `b.up`, and the ambient assert covers one plane above them — while the certificate's
  -- POPULATION arms are judged at `certY`, alongside every delivery field above. The
  -- anchor spelling of the populations is refuted at accepted instants (see
  -- `ResidentCert`'s docstring); `certY` is the plane at which delivery is OWED.
  esc : ResidentCert Ext schematic slices remaining' (windowStep W b) (b.y + 1) (b.y + 2)
    ⟨insert b σ.built, σ.scaf, b.up⟩ certY

/-! ## The class step -/

/-- **The class step.** Whichever menu block the black-box strategy picks — from any
co-open slice — one placement run executes and the whole invariant is re-established
around the forced landing, the window stepped by the placed cell. The ledger and
delivery re-establishment are the span step's; the window fields ride the level
discipline: a begun pending slice pins the placement to its own level (`braid`), so a
level change only ever happens with nothing begun, and the fresh window starts clean. -/
theorem BraidSched.step {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop certY₀ : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY₀ σ owed)
    (hc : BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b) :
    ∃ (es : List Event) (σ' : State) (owed' : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = σ.scaf ∧ σ'.feet = b.up ∧
      BraidSched Ext schematic slices remaining' (windowStep W b) (b.y + 1) certY σ'
        owed' := by
  classical
  have hTs : T ∈ slices := hW.rsub T hc.mem
  have hbs : b ∈ schematic := (hgood T hTs).sub b hc.block
  have hby : b.y = lvl T := (hgood T hTs).lvl_lev b hc.block
  have hb0 : 0 ≤ b.y := habove b hbs
  have hbair : ¬ σ.solid b := by
    rintro (h | h | h)
    · omega
    · exact hc.unbuilt h
    · exact hW.inv.scafFree b h hbs
  have hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built :=
    fun q hq hgq => hc.gates.1 b hc.block q hq hgq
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
      · exact hW.opensTops T hc.mem ⟨p, hp, hpb⟩ p hp hpb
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
  -- pre-begun-ness of a post-begun slice other than through the fresh cell
  have hbegPre : ∀ C ∈ remaining, C ≠ T →
      Begun (⟨insert b σ.built, σ.scaf, b.up⟩ : State) C → Begun σ C := by
    intro C hC hCT hbeg
    obtain ⟨p, hpC, hpb⟩ := hbeg
    rcases Finset.mem_insert.mp hpb with rfl | h
    · exact absurd hpC (Finset.disjoint_left.mp (hdisjr C hC hCT) hc.block)
    · exact ⟨p, hpC, h⟩
  obtain ⟨owed', hliveO, hcomO⟩ := exists_committed schematic
    (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
  refine ⟨es, _, owed', hrun, hbl, rfl, rfl, rfl, ?_⟩
  refine ⟨hrun.last_inv, hbSub',
    hW.grounded.mono (Finset.subset_insert _ _) rfl, ?_, ?_,
    fun U hU => hW.rsub U (hsub' U hU), ?_, ?_, ?_, ?_, hc.sep, ?_, ?_, ?_, ?_, ?_,
    hc.certLe, ?_,
    hc.esc.plane_congr (by change b.y + 2 = b.up.y + 1; simp only [Pos.up_y]; omega),
    ?_, fun hsc U _ => hcomO hsc U, hliveO⟩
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
    · exact Gates.mono hbmono (Gates.toPlain hc.gates)
    · have hbU : b ∉ U := Finset.disjoint_left.mp (hdisjr U (hsub' U hU') hne) hc.block
      obtain ⟨p, hpU, hpb⟩ := hbeg
      have hpre : Begun σ U := by
        rcases Finset.mem_insert.mp hpb with rfl | h
        · exact absurd hpU hbU
        · exact ⟨p, hpU, h⟩
      exact Gates.mono hbmono (hW.begunGates U (hsub' U hU') hpre)
  · -- begun tops stay open: begun footprints never sit over other begun cells
    intro C hC' hbegC' p hpC hpb
    have hCmem : C ∈ remaining := hsub' C hC'
    have hup : p.up ≠ b ∧ p.up.up ≠ b := by
      by_cases hCT : C = T
      · subst hCT
        have h1 := (hgood C (hW.rsub C hCmem)).lvl_lev p hpC
        exact ⟨Pos.ne_of_y (by simp only [Pos.up_y]; omega),
          Pos.ne_of_y (by simp only [Pos.up_y]; omega)⟩
      · have hbegCpre : Begun σ C := hbegPre C hCmem hCT hbegC'
        have hb2 : b.down ∉ C ∧ b.down.down ∉ C := by
          by_cases hbT : Begun σ T
          · exact hW.stackSep T hc.mem C hCmem (fun h => hCT h.symm) hbT hbegCpre
              b hc.block
          · exact gate_disjoint_cols ((hc.entrySeal hbT C hCmem hCT hbegCpre).1 b hc.block)
        constructor
        · intro heq
          have hpd : b.down = p := by rw [← heq, Pos.up_down]
          exact hb2.1 (by rw [hpd]; exact hpC)
        · intro heq
          have hpd : b.down.down = p := by rw [← heq, Pos.up_down, Pos.up_down]
          exact hb2.2 (by rw [hpd]; exact hpC)
    have hpre : p.up ∉ σ.built ∧ p.up.up ∉ σ.built := by
      rcases Finset.mem_insert.mp hpb with heq | hpb'
      · rw [heq]
        exact htops
      · exact hW.opensTops C hCmem ⟨p, hpC, hpb'⟩ p hpC hpb'
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with h | h
      · exact hup.1 h
      · exact hpre.1 h
    · rcases Finset.mem_insert.mp h with h | h
      · exact hup.2 h
      · exact hpre.2 h
  · -- Java's unlock discipline survives: only the fresh entry adds a begun slice, and
    -- its gate owners are all complete (`entrySeal` for a begun owner, `gates` for an
    -- unbegun one, whose cells are all unbuilt)
    intro S hS hbegS' g hg' hgS p hpS q hq hgq
    have hgr : g ∈ remaining := hsub' g hg'
    by_cases hST : S = T
    · subst hST
      by_cases hbT : Begun σ S
      · exact hW.javaGatesInv S hS hbT g hgr hgS p hpS q hq hgq
      · by_cases hbg : Begun σ g
        · exact (hc.entrySeal hbT g hgr hgS hbg).1 p hpS q hq hgq
        · have hqs : q ∈ schematic := (hgood g (hW.rsub g hgr)).sub q hq
          exact hbg ⟨q, hq, hc.gates.1 p hpS q hqs hgq⟩
    · have hbegS : Begun σ S := by
        obtain ⟨x, hxS, hxb⟩ := hbegS'
        rcases Finset.mem_insert.mp hxb with rfl | hxb
        · exact absurd hxS (Finset.disjoint_left.mp (hdisj.forall hTs hS
            (fun h => hST h.symm)) hc.block)
        · exact ⟨x, hxS, hxb⟩
      exact hW.javaGatesInv S hS hbegS g hgr hgS p hpS q hq hgq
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
  · -- placements sit at or above every begun slice
    intro C hC' hbegC'
    have hCmem : C ∈ remaining := hsub' C hC'
    by_cases hCT : C = T
    · subst hCT
      change lvl C + 1 ≤ b.y + 1
      omega
    · have hpre : Begun σ C := hbegPre C hCmem hCT hbegC'
      have := hc.braid C hCmem hCT hpre
      change lvl C + 1 ≤ b.y + 1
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
      · exact hsky b.up ⟨b, Or.inl rfl, Or.inl rfl⟩ (Or.inr (Or.inr h))
    · rintro (h | h | h)
      · simp only [Pos.up_y] at h
        omega
      · rcases Finset.mem_insert.mp h with heq | h
        · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact htops.2 h
      · exact hsky b.up.up ⟨b, Or.inl rfl, Or.inr rfl⟩ (Or.inr (Or.inr h))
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
          · exact Or.inl (Or.inl (WalkReach.le hc.certLe (by simpa using h)))
          · refine Or.inl (DeliveredB.raise_le windowStep_lev hc.certLe
              (Or.inr (Or.inl ?_)))
            obtain ⟨b', hb', sh, hfit, hclean, hsupp⟩ := h
            refine ⟨b', hb', sh, hfit, hclean, ?_, ?_⟩
            · rcases hsupp with h1 | ⟨x, hx, d, hd, heq⟩
              · rw [Finset.mem_singleton] at h1
                exact Or.inl (by rw [h1]; exact mem_windowStep_self)
              · rw [Finset.mem_singleton] at hx
                exact Or.inr
                  (Or.inl ⟨b, mem_windowStep_self, d, hd, heq.trans (by rw [hx])⟩)
            · rcases hsupp with h1 | ⟨x, hx, d, hd, heq⟩
              · rw [Finset.mem_singleton] at h1
                rw [h1]
                exact hcorrb
              · rw [Finset.mem_singleton] at hx
                rw [heq, hx]
                exact hcorrside d hd
          · exact Or.inr (Or.inl h)
        · by_cases hSeal : SealedOn σ remaining T''
          · -- sealed on a begun blocker: exempt while the seal lasts, and the unseal
            -- rule delivers it the moment the blocker completes under the feet
            by_cases hSeal' : SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
                remaining' T''
            · exact Or.inr (Or.inr (Or.inl hSeal'))
            · by_cases hWt' : Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
                  (T'' \ insert b σ.built)
              · exact Or.inr (Or.inl hWt')
              · by_cases hP' : (⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf.Nonempty ∧
                    Pillared schematic ⟨insert b σ.built, σ.scaf, b.up⟩
                      (T'' \ insert b σ.built)
                · rcases hP'.2.mint_or_standing with hpm | hsd
                  · by_cases hhigh : b.y + 1 < lvl T''
                    · exact Or.inr (Or.inr (Or.inr (Or.inr ⟨hP'.1, Or.inr ⟨hhigh, hpm⟩⟩)))
                    · exact Or.inl (relocked_low_delivered
                        (fun p hp => (hgood T'' (hW.rsub T'' hT''mem)).lvl_lev p hp)
                        (by have := hc.certLe; omega) hpm)
                  · exact Or.inr (Or.inr (Or.inr (Or.inr ⟨hP'.1, Or.inl hsd⟩)))
                -- the owed form is forced here: a live name would be a `Pillared`
                -- witness at the landing, which `hP'` has already excluded
                have hgOwed'' : Gates schematic (insert b σ.built) T'' (owed T'')
                    σ.scaf := by
                  by_contra hgOwed''
                  have hne'' : (owed T'').Nonempty := by
                    by_contra hcon
                    rw [Finset.not_nonempty_iff_eq_empty] at hcon
                    exact hgOwed'' ⟨hg''.1, fun _ _ c₁ hc₁ _ => by
                      rw [hcon] at hc₁; exact absurd hc₁ (Finset.notMem_empty c₁)⟩
                  obtain ⟨hscafNE, -, hm⟩ := hW.owedLive T'' hne''
                  have hm : PillaredMint schematic σ (T'' \ σ.built) := hm
                  have hm' : PillaredMint schematic
                      (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
                      (T'' \ insert b σ.built) := by
                    rw [hR'']
                    exact hm.mono_insert hbs
                  exact hP' ⟨hscafNE, hm'.toPillared⟩
                have hD := hc.unseals T'' hT''mem hTT hSeal hSeal' hgOwed'' hWt' hP'
                by_cases hHF' : Held Ext schematic slices remaining' T'' ∨
                    Frozen Ext schematic slices remaining'
                      (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built T''
                · right; right; right; left
                  have hserv : Serviceable schematic
                      (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (T'' \ σ.built) := by
                    rcases hD with hR | hC | hM
                    · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
                      exact ⟨b', hb', sh', hfit', hclean'⟩
                    · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
                      exact ⟨b', hb', sh', hfit', hclean'⟩
                    · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
                      exact ⟨b', hb', sh', hfit', hclean'⟩
                  have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                      = T'' \ σ.built := hR''
                  rw [hset]
                  exact ⟨hHF', hserv⟩
                · left
                  have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                      = T'' \ σ.built := hR''
                  rw [hset]
                  exact hD
          · by_cases hHF : Held Ext schematic slices remaining T'' ∨
                Frozen Ext schematic slices remaining σ.built T''
            · by_cases hHF' : Held Ext schematic slices remaining' T'' ∨
                  Frozen Ext schematic slices remaining'
                    (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built T''
              · -- still suspended: the clean shape rides along
                have hserv : Serviceable schematic σ (T'' \ σ.built) := by
                  rcases hW.deliv T'' hT''mem hgOld with hD | hWt' | hS | hH | hP
                  · rcases hD with hR | hC | hM
                    · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
                      exact ⟨b', hb', sh', hfit', hclean'⟩
                    · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
                      exact ⟨b', hb', sh', hfit', hclean'⟩
                    · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
                      exact ⟨b', hb', sh', hfit', hclean'⟩
                  · exact absurd hWt' hWt
                  · exact absurd hS hSeal
                  · exact hH.2
                  · exact exempt_serviceable hP.2
                right; right; right; left
                have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                    = T'' \ σ.built := hR''
                rw [hset]
                exact ⟨hHF', hserv.mono hbmono (fun p hp => hp)⟩
              · -- the placement itself unsuspends it: the wake rule covers it
                push Not at hHF'
                by_cases hP0 : σ.scaf.Nonempty ∧
                    ((∃ h, StandingDep schematic σ (T'' \ σ.built) h) ∨
                      (b.y + 1 < lvl T'' ∧ PillaredMint schematic σ (T'' \ σ.built)))
                · right; right; right; right
                  have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                      = T'' \ σ.built := hR''
                  rw [hset]
                  exact ⟨hP0.1, exempt_mono_insert hbs hP0.2⟩
                · by_cases hgOwed : Gates schematic σ.built T'' (owed T'') σ.scaf
                  · left
                    have := hc.wake T'' hT''mem hTT hgOwed hWt hSeal hHF hHF'.1 hHF'.2 hP0
                    have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                        = T'' \ σ.built := hR''
                    rw [hset]
                    simpa using this
                  · -- PILLAR-LOCKED: a live-locked slice owes no wake; its release is the
                    -- column's own continuation — at or under the landing the live name's
                    -- fit is a `WalkReach` witness, and a born-above name is exactly the
                    -- mint exemption `hP0` has already excluded
                    have hne'' : (owed T'').Nonempty := by
                      by_contra hcon
                      rw [Finset.not_nonempty_iff_eq_empty] at hcon
                      exact hgOwed ⟨hgOld.1, fun _ _ c₁ hc₁ _ => by
                        rw [hcon] at hc₁; exact absurd hc₁ (Finset.notMem_empty c₁)⟩
                    obtain ⟨hscafNE, -, hm⟩ := hW.owedLive T'' hne''
                    have hm : PillaredMint schematic σ (T'' \ σ.built) := hm
                    have hlevT'' : ∀ p ∈ T'', p.y = lvl T'' :=
                      (hgood T'' (hW.rsub T'' hT''mem)).lvl_lev
                    by_cases hcmp : lvl T'' ≤ b.y + 1
                    · left
                      have hm' : PillaredMint schematic
                          (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
                          (T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built) := by
                        rw [hR'']
                        exact hm.mono_insert hbs
                      have hdel := relocked_low_delivered (Ext := Ext)
                        (σ := ⟨insert b σ.built, σ.scaf, b.up⟩) (atop := certY)
                        (P := windowStep W b) hlevT''
                        (by have := hc.certLe; omega) hm'
                      exact hdel
                    · exact absurd ⟨hscafNE, Or.inr ⟨by omega, hm⟩⟩ hP0
            · -- unlocked and unsuspended before the placement: the guard carries it if the
              -- slice's own commitment stands, and its own live commitment does otherwise
              push Not at hHF
              have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                  = T'' \ σ.built := hR''
              by_cases hgOwed : Gates schematic σ.built T'' (owed T'') σ.scaf
              · by_cases hP0 : σ.scaf.Nonempty ∧
                    ∃ h, StandingDep schematic σ (T'' \ σ.built) h
                · right; right; right; right
                  rw [hset]
                  exact ⟨hP0.1, Or.inl (StandingDep.exists_mono (Finset.subset_insert _ _)
                    Finset.Subset.rfl hP0.2)⟩
                · left
                  have := hc.guard T'' hT''mem hTT hgOwed hWt hSeal hHF.1 hHF.2 hP0
                  rw [hset]
                  simpa using this
              · -- PILLAR-LOCKED: the schematic half stands, so a named cell of the slice's own
                -- box is unplaced; `owedLive` hands back the live cell-owing fit the name came
                -- from, which lands at or under the placement or stays a born-above mint
                have hne'' : (owed T'').Nonempty := by
                  by_contra hcon
                  rw [Finset.not_nonempty_iff_eq_empty] at hcon
                  exact hgOwed ⟨hgOld.1, fun _ _ c₁ hc₁ _ => by
                    rw [hcon] at hc₁; exact absurd hc₁ (Finset.notMem_empty c₁)⟩
                obtain ⟨hscafNE, -, hm⟩ := hW.owedLive T'' hne''
                have hm : PillaredMint schematic σ (T'' \ σ.built) := hm
                have hlevT'' : ∀ p ∈ T'', p.y = lvl T'' :=
                  (hgood T'' (hW.rsub T'' hT''mem)).lvl_lev
                by_cases hcmp : lvl T'' ≤ b.y + 1
                · left
                  have hm' : PillaredMint schematic
                      (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
                      (T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built) := by
                    rw [hR'']
                    exact hm.mono_insert hbs
                  have hdel := relocked_low_delivered (Ext := Ext)
                    (σ := ⟨insert b σ.built, σ.scaf, b.up⟩) (atop := certY)
                    (P := windowStep W b) hlevT''
                    (by have := hc.certLe; omega) hm'
                  rw [hset] at hdel ⊢
                  exact hdel
                · right; right; right; right
                  rw [hset]
                  exact ⟨hscafNE, Or.inr ⟨by omega, hm.mono_insert hbs⟩⟩
      · -- freshly unlocked: its last gate is `b` itself — the seed shape rests on it
        have huntouched : ¬ Begun σ T'' := fun h => hgOld (hW.begunGates T'' hT''mem h)
        have hex : ∃ b₂ ∈ T'', ∃ q ∈ schematic, gateBox b₂ q ∧ q ∉ σ.built := by
          exact not_gates_box hgOld
        obtain ⟨b₂, hb₂, q, hq, hgb, hqnb⟩ := hex
        have hqb : q = b := by
          have h1 := hg''.1 b₂ hb₂ q hq hgb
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
          · exact hqnb (hW.inv.gateSound c (Or.inr h) q hbs hgc)
        have hgatesolid : ∀ b' ∈ T'', ∀ q' ∈ schematic, gateBox b' q' →
            (⟨insert q σ.built, σ.scaf, q.up⟩ : State).solid q' :=
          fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg''.1 b' hb' q' hq' hgq'))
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
        · refine Or.inl (DeliveredB.raise_le windowStep_lev hc.certLe
            (Or.inr (Or.inl ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃,
              hfit₃, hcl, Or.inl ?_, ?_⟩)))
          · rw [hsupp₃]
            exact mem_windowStep_self
          · rw [hsupp₃]
            exact hcorrb
        · right; left
          push Not at hcl
          obtain ⟨c, hc', q', hq', hgq', hq'nb⟩ := hcl
          exact ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃, hfit₃, c, hc', q', hq', hgq',
            hq'nb⟩

/-- Every pending slice, begun or not, retains its own leave corridor over every one of
its columns. For an unbegun slice, `OpenSky` clears the whole top. For a begun slice,
`opensTops` clears its built prefix and `OpenSky` clears the remainder. The leave-rank
erasure cannot contain a built cell of the slice itself: that charge lies strictly below
the slice's head plane. -/
theorem slice_leave_escape_pending {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {T : Finset Pos} {w : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hT : T ∈ remaining) (hwT : w ∈ T) :
    Escape Ext σ (lvl T + 1) w.col := by
  classical
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hTsub : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hconnT : SliceConn T := hconnS T hTs
  have h0T : 0 ≤ lvl T := by
    obtain ⟨p, hp⟩ := hgoodT.nonempty
    have h1 := habove p (hTsub p hp)
    have h2 := hTlev p hp
    omega
  have htopsT : ∀ p ∈ T, p.up ∉ σ.built ∧ p.up.up ∉ σ.built := by
    intro p hp
    by_cases hpb : p ∈ σ.built
    · exact hW.opensTops T hT ⟨p, hp, hpb⟩ p hp hpb
    · exact tops_air_of_unbuilt hW.inv (hTsub p hp) hpb
  have hopen : ∀ p ∈ T, openCol σ (lvl T + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hTlev p hp)]
      exact (htopsT p hp).1
    · rw [colPos_upup_of_lev (hTlev p hp)]
      exact (htopsT p hp).2
  obtain ⟨dL, hdL⟩ := hrkL T hTs
  have hEL : ∀ p ∈ erasedUpTo Ext schematic slices (lvl T + 1) dL, p ∉ σ.built := by
    intro p hp hpb
    obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hp
    have hSX : S' ≠ T := by
      rintro rfl
      obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
      have hq₂lev := hTlev q₂ hq₂
      omega
    have hch : Charges Ext schematic slices (lvl T + 1) T dL :=
      Or.inr ⟨fun q₂ hq₂ => by have := hTlev q₂ hq₂; omega, hdL⟩
    have := hW.psound S' hS's ⟨p, hpS', hpb⟩ (lvl T + 1) p' hpeel' T hT
      (fun h => hSX h.symm) dL hch
    omega
  obtain ⟨cL, cL', hflL, hadjL, q₀L, hq₀L, hq₀cL⟩ := hdL.1
  have hesc0L : Escape Ext σ (lvl T + 1) cL :=
    hflL.escape (by omega) hW.builtSub hEL hext
  have hescq₀L : Escape Ext σ (lvl T + 1) q₀L.col :=
    .step hesc0L (by rw [hq₀cL]; exact hadjL) (hopen q₀L hq₀L)
  exact escape_along_top hopen (hconnT q₀L hq₀L w hwT) hescq₀L

/-! ## The menu is never empty: the co-open witnesses -/

/-- A fit untouched by the inserted scaffold cell survives the insert. -/
theorem ShapeFits.mono_scaf_insert {schematic : Finset Pos} {σ σ' : State}
    {w c : Pos} {sh : Shape} (hfit : ShapeFits schematic σ w sh)
    (hb : σ'.built = σ.built) (hs : σ'.scaf = insert c σ.scaf)
    (hcc : c ∉ sh.cells w) : ShapeFits schematic σ' w sh := by
  refine ⟨hfit.hdir, ?_, ?_⟩
  · rcases hfit.hsupp with h | h | h
    · exact Or.inl h
    · exact Or.inr (Or.inl (by rw [hb]; exact h))
    · exact Or.inr (Or.inr (by rw [hs]; exact Finset.mem_insert_of_mem h))
  · intro cc hcc'
    have hfree := hfit.hcells cc hcc'
    refine ⟨?_, hfree.2⟩
    rintro (h | h | h)
    · exact hfree.1 (Or.inl h)
    · rw [hb] at h
      exact hfree.1 (Or.inr (Or.inl h))
    · rw [hs] at h
      rcases Finset.mem_insert.mp h with rfl | h
      · exact hcc hcc'
      · exact hfree.1 (Or.inr (Or.inr h))

/-- **A pillar placement converts every fit it collides with.** If the inserted cell is
one of a fit's own cells, a one-notch-shorter shape fits the same block at the
post-state — gap → direct, diag1 → lateral, diag2 → diag1 (lower hit) or lateral
(upper hit) — its support the freshly standing cell, its cells a subset of the
original's. The output is packaged for the delivery transport: clean, and
pillar-flavoured (nonempty cells or a standing-scaffold support). -/
theorem ShapeFits.convert_hit {schematic : Finset Pos} {σ σ' : State}
    {w c : Pos} {sh : Shape} (hfit : ShapeFits schematic σ w sh)
    (hclean : ∀ cc ∈ sh.cells w, ∀ q ∈ schematic, gateBox cc q → q ∈ σ.built)
    (hb : σ'.built = σ.built) (hs : σ'.scaf = insert c σ.scaf)
    (hc : c ∈ sh.cells w) :
    ∃ sh', ShapeFits schematic σ' w sh' ∧
      (∀ cc ∈ sh'.cells w, ∀ q ∈ schematic, gateBox cc q → q ∈ σ'.built) ∧
      (sh'.cells w ≠ [] ∨ sh'.support w ∈ σ'.scaf) := by
  have hself : c ∈ σ'.scaf := by rw [hs]; exact Finset.mem_insert_self _ _
  cases sh with
  | direct => simp [Shape.cells] at hc
  | lateral d => simp [Shape.cells] at hc
  | gap =>
    simp only [Shape.cells, List.mem_singleton] at hc
    subst hc
    refine ⟨.direct, ⟨trivial, Or.inr (Or.inr hself), ?_⟩,
      fun cc hcc => by simp [Shape.cells] at hcc, Or.inr hself⟩
    intro cc hcc
    simp [Shape.cells] at hcc
  | diag1 d =>
    simp only [Shape.cells, List.mem_singleton] at hc
    subst hc
    refine ⟨.lateral d, ⟨hfit.hdir, Or.inr (Or.inr hself), ?_⟩,
      fun cc hcc => by simp [Shape.cells] at hcc, Or.inr hself⟩
    intro cc hcc
    simp [Shape.cells] at hcc
  | diag2 d =>
    simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
    rcases hc with rfl | rfl
    · -- the lower cell hit: diag1 rides the fresh support
      have hup : (w.side d) ∈ (Shape.diag2 d).cells w := by simp [Shape.cells]
      have hfree := hfit.hcells _ hup
      refine ⟨.diag1 d, ⟨hfit.hdir, Or.inr (Or.inr hself), ?_⟩, ?_, Or.inl (by simp [Shape.cells])⟩
      · intro cc hcc
        simp only [Shape.cells, List.mem_singleton] at hcc
        subst hcc
        refine ⟨?_, hfree.2⟩
        rintro (h | h | h)
        · exact hfree.1 (Or.inl h)
        · rw [hb] at h
          exact hfree.1 (Or.inr (Or.inl h))
        · rw [hs] at h
          rcases Finset.mem_insert.mp h with heq | h
          · exact absurd heq (Pos.ne_of_y (by simp only [Pos.down_y, Pos.side_y]; omega))
          · exact hfree.1 (Or.inr (Or.inr h))
      · intro cc hcc q hq hgq
        simp only [Shape.cells, List.mem_singleton] at hcc
        subst hcc
        rw [hb]
        exact hclean _ hup q hq hgq
    · -- the upper cell hit: the block rides it laterally
      refine ⟨.lateral d, ⟨hfit.hdir, Or.inr (Or.inr hself), ?_⟩,
        fun cc hcc => by simp [Shape.cells] at hcc, Or.inr hself⟩
      intro cc hcc
      simp [Shape.cells] at hcc

/-- **The scaffold suspension survives a pillar placement.** The inserted cell either
misses the suspension's fit — which then rides the grown scaffold verbatim — or IS one of
its cells, and the fit converts one notch shorter onto the fresh standing cell
(`ShapeFits.convert_hit`), whose support is the new scaffold. Either way the slice is still
suspended at the post-state, and the post-state's scaffold is nonempty by construction: a
pillar item's guard therefore reads its OWN post-state, needing nothing standing before. -/
theorem Pillared.mono_scaf_insert {schematic : Finset Pos} {σ σ' : State}
    {R : Finset Pos} {c : Pos}
    (hb : σ'.built = σ.built) (hs : σ'.scaf = insert c σ.scaf)
    (hp : Pillared schematic σ R) : Pillared schematic σ' R := by
  classical
  obtain ⟨w, hw, sh, hfit, hclean, hflav⟩ := hp
  by_cases hhit : c ∈ sh.cells w
  · obtain ⟨sh', hfit', hclean', hflav'⟩ := hfit.convert_hit hclean hb hs hhit
    exact ⟨w, hw, sh', hfit', hclean', hflav'⟩
  · refine ⟨w, hw, sh, hfit.mono_scaf_insert hb hs hhit,
      fun cc hcc q hq hgq => by rw [hb]; exact hclean cc hcc q hq hgq, ?_⟩
    rcases hflav with h | h
    · exact Or.inl h
    · exact Or.inr (by rw [hs]; exact Finset.mem_insert_of_mem h)

/-- **Delivery across a pillar placement.** Every delivery arm is a clean fitting shape with
side conditions that read the built set, the scaffold set upward, or corridors (which are
scaffold-blind) — so a placement that MISSES the witness fit's own cells carries the whole arm
across verbatim. A placement that HITS one pins the served slice within a plane of the cell
(`cells_y_ge`) and leaves the slice suspended, which is exactly `pillared_split_low`'s
territory: the anchor-local half of the exemption, never the born-above half. The `c.y < h`
premise is the pillar cell's own geometry at every call — a fit's cells sit at or below its
block, and the delivery plane is one above — and it is what keeps the scaffold pin's clear
head rows clear. -/
theorem DeliveredB.mono_scaf_insert {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ σ' : State} {h : ℤ} {P R : Finset Pos} {c : Pos}
    (hb : σ'.built = σ.built) (hs : σ'.scaf = insert c σ.scaf) (hcy : c.y < h)
    (hd : DeliveredB Ext schematic σ h P R) :
    DeliveredB Ext schematic σ' h P R ∨
      ∃ b ∈ R, b.y ≤ c.y + 1 ∧ Pillared schematic σ' R := by
  classical
  have hcl : ∀ (w : Pos) (sh : Shape),
      (∀ cc ∈ sh.cells w, ∀ q ∈ schematic, gateBox cc q → q ∈ σ.built) →
      ∀ cc ∈ sh.cells w, ∀ q ∈ schematic, gateBox cc q → q ∈ σ'.built :=
    fun w sh hclean cc hcc q hq hgq => by rw [hb]; exact hclean cc hcc q hq hgq
  have hmint : ∀ (w : Pos), w ∈ R → ∀ (sh : Shape), ShapeFits schematic σ w sh →
      (∀ cc ∈ sh.cells w, ∀ q ∈ schematic, gateBox cc q → q ∈ σ.built) →
      c ∈ sh.cells w → ∃ b ∈ R, b.y ≤ c.y + 1 ∧ Pillared schematic σ' R := by
    intro w hw sh hfit hclean hhit
    exact ⟨w, hw, cells_y_ge hhit,
      Pillared.mono_scaf_insert hb hs ⟨w, hw, sh, hfit, hclean,
        Or.inl (fun hz => by rw [hz] at hhit; simp at hhit)⟩⟩
  rcases hd with hR | hC | hM
  · obtain ⟨w, hw, sh, hfit, hclean, happ⟩ := hR
    by_cases hhit : c ∈ sh.cells w
    · exact Or.inr (hmint w hw sh hfit hclean hhit)
    · exact Or.inl (Or.inl ⟨w, hw, sh, hfit.mono_scaf_insert hb hs hhit,
        hcl w sh hclean, happ⟩)
  · obtain ⟨w, hw, sh, hfit, hclean, hanchor, hesc⟩ := hC
    by_cases hhit : c ∈ sh.cells w
    · exact Or.inr (hmint w hw sh hfit hclean hhit)
    · refine Or.inl (Or.inr (Or.inl ⟨w, hw, sh, hfit.mono_scaf_insert hb hs hhit,
        hcl w sh hclean, ?_, Escape.scaf_indifferent hb hesc⟩))
      rcases hanchor with h1 | h1 | h1 | ⟨⟨hsy, hsc, hsd, nb, hnb, hnby, hadj,
        hu1, hu2, hu3, hescnb⟩, hc0⟩
      · exact Or.inl h1
      · exact Or.inr (Or.inl h1)
      · exact Or.inr (Or.inr (Or.inl h1))
      · have hne : ∀ p : Pos, h ≤ p.y → ¬ p = c :=
          fun p hp => Pos.ne_of_y (by omega)
        have hlift : ∀ p : Pos, h ≤ p.y → ¬ σ.solid p → ¬ σ'.solid p := by
          intro p hp hns
          rintro (h0 | h0 | h0)
          · exact hns (Or.inl h0)
          · exact hns (Or.inr (Or.inl (by rw [hb] at h0; exact h0)))
          · rw [hs] at h0
            rcases Finset.mem_insert.mp h0 with heq | h0
            · exact absurd heq (hne p hp)
            · exact hns (Or.inr (Or.inr h0))
        refine Or.inr (Or.inr (Or.inr ⟨⟨hsy, by rw [hs]; exact Finset.mem_insert_of_mem hsc,
          by rw [hb]; exact hsd, nb, by rw [hb]; exact hnb, hnby, hadj,
          hlift _ (by simp only [Pos.up_y]; omega) hu1,
          hlift _ (by simp only [Pos.up_y]; omega) hu2,
          hlift _ (by simp only [Pos.up_y]; omega) hu3,
          Escape.scaf_indifferent hb hescnb⟩, hc0⟩))
  · obtain ⟨hlev, w, hw, sh, hfit, hclean, c₀, rest, hcells, hc₀y, ct, hesc, hadj⟩ := hM
    by_cases hhit : c ∈ sh.cells w
    · exact Or.inr (hmint w hw sh hfit hclean hhit)
    · exact Or.inl (Or.inr (Or.inr ⟨hlev, w, hw, sh, hfit.mono_scaf_insert hb hs hhit,
        hcl w sh hclean, c₀, rest, hcells, hc₀y, ct,
        Escape.scaf_indifferent hb hesc, hadj⟩))

/-- **The pillar menu item** — Java's `addScaffold` work, braided: place scaffold cell
`c`, the lowest cell of the fitting pillar shape `sh` serving pending slice `T`'s entry
block `b` at the anchor. The post-state is the single-field delta
`⟨σ.built, insert c σ.scaf, c.up⟩`: the ledger and the stack fields transport
definitionally, corridors are scaffold-blind, and deliveries transport by fit
conversion — so the record carries only the item's own legality, the executed route,
and the maintained post-state exit. The old compatibility extension separately carries
the follow-up certificates used by `LegacyParked`. `guard`'s pillared exemption is
read at that post-state, where the item's OWN cell is standing: nothing need stand before
the item, and every suspension the pre-state carried is still one afterwards
(`Pillared.mono_scaf_insert`), so the tier fires at `σ.scaf = ∅` exactly as Java's
`scaffoldOnto` does. `guard`'s exemption is keyed on the dependent's own plane, as the
block menu's is.

`gates` is the SCHEMATIC population only, deliberately: the item is the scaffold cell, and the
dependent `T` is the slice `dependSliceOnScaffold` locked — reading `owed T` here would refuse
the tier in exactly the state that calls for it. What `T` owes the item is that its own gate
boxes are clean, which is what this field says. -/
/- The ordinary scaffold action required by the structural scheduler. The two
one-low continuation certificates used only by `LegacyParked` are deliberately not
part of this record. -/
structure PillarOperational (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (owed : Finset Pos → Finset Pos)
    (W : Finset Pos) (certY : ℤ) (σ : State)
    (T : Finset Pos) (b c : Pos) (sh : Shape) : Prop where
  mem : T ∈ remaining
  block : b ∈ T
  unbuilt : b ∉ σ.built
  unbeg : ¬ Begun σ T
  gates : Gates schematic σ.built T
  elig : PeelEligibleB Ext schematic slices remaining T
  nf : ¬ Frozen Ext schematic slices remaining σ.built T
  noseal : ∀ C ∈ remaining, C ≠ T → Begun σ C → ∀ p ∈ T, p.down ∉ C ∧ p.down.down ∉ C
  fit : ShapeFits schematic σ b sh
  clean : ∀ cc ∈ sh.cells b, ∀ q ∈ schematic, gateBox cc q → q ∈ σ.built
  cellMem : c ∈ sh.cells b
  cellLow : ∀ c' ∈ sh.cells b, c.y ≤ c'.y
  braid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C ≤ b.y
  route : PlacedPillarRun Ext schematic σ c
  certLe : b.y + 1 ≤ certY
  guard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' (owed T') σ.scaf →
    ¬ Waiting schematic σ (T' \ σ.built) →
    ¬ SealedOn σ remaining T' →
    ¬ Held Ext schematic slices remaining T' →
    ¬ Frozen Ext schematic slices remaining σ.built T' →
    ¬ ((⟨σ.built, insert c σ.scaf, c.up⟩ : State).scaf.Nonempty ∧
      ∃ h, StandingDep schematic ⟨σ.built, insert c σ.scaf, c.up⟩ (T' \ σ.built) h) →
    DeliveredB Ext schematic ⟨σ.built, insert c σ.scaf, c.up⟩ certY
      (W.filter (fun q => q.y = b.y)) (T' \ σ.built)
  -- PLANE SPLIT: the EXIT at the perch-covered plane of the literal landing feet
  -- `c.up`, the POPULATION arms at `certY` alongside `deliv` above.
  esc : ResidentCert Ext schematic slices remaining (W.filter (fun q => q.y = b.y)) (b.y + 1)
    (c.y + 2) ⟨σ.built, insert c σ.scaf, c.up⟩ certY

/-- The old two-plane compatibility item; the operational menu and structural
transition use `PillarOperational` instead. -/
structure PillarConforming (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (owed : Finset Pos → Finset Pos)
    (W : Finset Pos) (certY : ℤ) (σ : State)
    (T : Finset Pos) (b c : Pos) (sh : Shape) : Prop
    extends PillarOperational Ext schematic slices remaining owed W certY σ T b c sh where
  -- Java's slice-granular unlock of the pillared dependent, carried for the parked
  -- follow-up: `readyForScaffoldRelock` pillars only an UNLOCKED slice, so no pending
  -- slice owns ANY of its gate cells — the whole gate box, not merely its own columns.
  -- `PillarOperational.noseal` stays the checker's own-column rendering
  -- (`checkPillarChoice`'s seal loop); this legacy-path field is the wide form the
  -- follow-up's `entrySeal` re-establishes `javaGatesInv` from.
  nosealJ : ∀ C ∈ remaining, C ≠ T → Begun σ C → ∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q
  escUp : ∀ c' ∈ sh.cells b, c' ≠ c →
    ResidentCert Ext schematic slices remaining (W.filter (fun q => q.y = b.y)) (b.y + 1)
      (c'.y + 2) ⟨σ.built, insert c' (insert c σ.scaf), c'.up⟩
  escBlk : c.y + 1 = b.y → sh.cells b = [c] →
    ResidentCert Ext schematic slices remaining (windowStep (W.filter (fun q => q.y = b.y)) b)
      (b.y + 1) (b.y + 2) ⟨insert b σ.built, insert c σ.scaf, b.up⟩

/-- A continuation fit riding a one-level set is a `WalkReach` at any plane two or more
above that level: the support is a set cell or beside one, so the approach band is
pinned within two planes of it (`approachY_le_support`). This is what serves the
retained tier's continuations and wakes — corridor-free, unlike `ContB`, because
`WalkReach`'s consumers re-derive the corridor from the peel ranks at the retained
plane, which sits at or above every form the placement can produce. -/
theorem Cont.walkReach {schematic : Finset Pos} {σ : State} {X R : Finset Pos}
    {y h : ℤ} (hX : ∀ x ∈ X, x.y = y) (hyh : y + 2 ≤ h)
    (hc : Cont schematic σ X R) : WalkReach schematic σ R h := by
  obtain ⟨b, hb, sh, hfit, hclean, hsupp⟩ := hc
  refine ⟨b, hb, sh, hfit, hclean, ?_⟩
  have happ := approachY_le_support (sh := sh) (b := b)
  have hsy : (sh.support b).y = y := by
    rcases hsupp with h1 | ⟨x, hx, d, hd, heq⟩
    · exact hX _ h1
    · rw [heq, Pos.side_y]
      exact hX x hx
  omega

/-- **The retained-altitude BLOCK item**,
covering Java's wake-below-begun serves: a schematic block placed BELOW a still-begun
higher pending slice. `heldAbove` is the tier's trigger, the exact negation of
`BraidConforming.braid` (the checker's `braidOk`); it is GEOMETRY, never a wake event,
because Java's chooser also returns to an already-open lower slice's tail mid-braid with
no lock release anywhere near (`Planner.nearestWork` has no altitude ordering,
`Planner.java:293-308`). The abstract altitude and window are RETAINED: every delivery
obligation concludes at the certified plane `certY` (with `atop ≤ certY`, `certLe`)
over the retained window `W`, and the residency certificate rides `(W, atop, certY)`,
never re-based to the landing — Java keeps `escapeStance`/`escapeY` across the dive
(`Planner.java:493-513`)
and the loop-top descent invariant (`:271-276`) certifies the climb back, which is what
the checker has always judged at the superposition plane (`Data.preemptOk`). The premise
lists of `guard`/`wake`/`unseals` are `BraidConforming`'s verbatim; only the conclusion's
plane/window pair differs, plus the wake exemption's key, which tracks the plane the
obligation delivers at (`atop` here, the placement's own plane there). The served slice
may be begun (a woken slice's continuation) or unbegun (a fresh entry below); `entrySeal`
carries Java's slice-granular seal at the latter exactly as in the ordinary item. There
is no `cont` field: after the placement the slice is begun, and `frontier_reach` delivers
its remainder at the retained plane through `WalkReach.le`. -/
structure RetainedBlockConforming (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining remaining' : List (Finset Pos))
    (owed : Finset Pos → Finset Pos) (W : Finset Pos) (atop certY : ℤ) (σ : State)
    (T : Finset Pos) (b : Pos) : Prop where
  mem : T ∈ remaining
  block : b ∈ T
  unbuilt : b ∉ σ.built
  gates : Gates schematic σ.built T (owed T) σ.scaf
  elig : PeelEligibleB Ext schematic slices remaining T
  post : ((T \ insert b σ.built).Nonempty ∧ remaining' = remaining) ∨
    (T \ insert b σ.built = ∅ ∧ remaining' = remaining.filter (· ≠ T))
  sep : ReserveUntouched Ext schematic slices remaining' ⟨insert b σ.built, σ.scaf, b.up⟩
  heldAbove : ∃ C ∈ remaining, C ≠ T ∧ Begun σ C ∧ b.y < lvl C
  entrySeal : ¬ Begun σ T → ∀ C ∈ remaining, C ≠ T → Begun σ C →
    (∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q) ∧
    (∀ q ∈ C, q.down ∉ T ∧ q.down.down ∉ T)
  nf : ¬ Frozen Ext schematic slices remaining σ.built T
  route : AccessibleFrom Ext schematic σ {q | q ∈ schematic ∧ q ∉ σ.built} σ.feet b ∨
    PlacedRun Ext schematic σ b
  certLe : atop ≤ certY
  guard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' (owed T') σ.scaf →
    ¬ Waiting schematic σ (T' \ σ.built) →
    ¬ SealedOn σ remaining T' →
    ¬ Held Ext schematic slices remaining T' →
    ¬ Frozen Ext schematic slices remaining σ.built T' →
    ¬ (σ.scaf.Nonempty ∧ ∃ h, StandingDep schematic σ (T' \ σ.built) h) →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ certY W (T' \ σ.built)
  -- OWED-FORM NARROWING (owner ruled, 2026-08-07): `BraidConforming.wake`'s narrowing,
  -- verbatim at the retained pair — the owed-form `Gates` premise excuses live-locked
  -- slices, whose delivery is their column's continuation (see the ordinary item's
  -- field for the recorded reason).
  wake : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' (owed T') σ.scaf →
    ¬ Waiting schematic σ (T' \ σ.built) →
    ¬ SealedOn σ remaining T' →
    (Held Ext schematic slices remaining T' ∨
      Frozen Ext schematic slices remaining σ.built T') →
    ¬ Held Ext schematic slices remaining' T' →
    ¬ Frozen Ext schematic slices remaining' (insert b σ.built) T' →
    ¬ (σ.scaf.Nonempty ∧ ((∃ h, StandingDep schematic σ (T' \ σ.built) h) ∨
      (atop < lvl T' ∧ PillaredMint schematic σ (T' \ σ.built)))) →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ certY W (T' \ σ.built)
  -- OWED-FORM NARROWING (owner ruled, 2026-08-07): `BraidConforming.unseals`'s
  -- narrowing, verbatim at the retained pair.
  unseals : ∀ T' ∈ remaining, T' ≠ T → SealedOn σ remaining T' →
    ¬ SealedOn ⟨insert b σ.built, σ.scaf, b.up⟩ remaining' T' →
    Gates schematic (insert b σ.built) T' (owed T') σ.scaf →
    ¬ Waiting schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (T' \ insert b σ.built) →
    ¬ ((⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf.Nonempty ∧
      Pillared schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (T' \ insert b σ.built)) →
    DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ certY W (T' \ σ.built)
  -- OQ3 DECOUPLING (c3) COMPLETED by the PLANE SPLIT (e1), both owner-ruled 2026-08-07:
  -- the EXIT is judged at the perch-covered plane `b.y + 2` — `atop` rides free, the
  -- retained anchor kept — while the POPULATION arms join `guard`/`wake`/`unseals` at
  -- `certY`, the plane at which delivery is owed.
  esc : ResidentCert Ext schematic slices remaining' W atop (b.y + 2)
    ⟨insert b σ.built, σ.scaf, b.up⟩ certY

/-- **The retained-altitude block step** — the block twin of `stepPillarRetained`. The
literal placement lands the feet atop the fresh block, strictly below the retained
anchor (`heldAbove` plus `braidLe` pin it two planes under `atop`), and every scheduler
field is re-established at the SAME `(W, atop)`: `braidLe` survives verbatim (the anchor
does not move, and the newly begun slice sits under it by the trigger), the window rides
untouched (`Wsub` by monotonicity, `Wlev` verbatim), and the delivery dispatch is the
ordinary step's re-run at the retained plane — where it is STRICTLY LIGHTER: every
continuation and wake form the placement can produce lands within two planes of it,
hence at or below `atop`, so the corridor-free `WalkReach` arm absorbs what the
stepped-plane dispatch needed `ContB`/`MintTouch` for (`Cont.walkReach`, `WalkReach.le`,
`frontier_reach`), and the pillar-name split is decided outright by `owedLive`'s own
`atop < lvl` component. -/
theorem BraidSched.stepBlockRetained {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop certY₀ : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hW : BraidSched Ext schematic slices remaining W atop certY₀ σ owed)
    (hc : RetainedBlockConforming Ext schematic slices remaining remaining' owed W atop
      certY σ T b) :
    ∃ (es : List Event) (σ' : State) (owed' : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = σ.scaf ∧ σ'.feet = b.up ∧
      BraidSched Ext schematic slices remaining' W atop certY σ' owed' := by
  classical
  have hTs : T ∈ slices := hW.rsub T hc.mem
  have hbs : b ∈ schematic := (hgood T hTs).sub b hc.block
  have hby : b.y = lvl T := (hgood T hTs).lvl_lev b hc.block
  have hb0 : 0 ≤ b.y := habove b hbs
  -- the retained bound: the begun holder above and `braidLe` pin the landing two
  -- planes under the anchor
  have hbelow : b.y + 2 ≤ atop := by
    obtain ⟨C, hC, hCT, hbegC, hlt⟩ := hc.heldAbove
    have := hW.braidLe C hC hbegC
    omega
  have hbair : ¬ σ.solid b := by
    rintro (h | h | h)
    · omega
    · exact hc.unbuilt h
    · exact hW.inv.scafFree b h hbs
  have hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built :=
    fun q hq hgq => hc.gates.1 b hc.block q hq hgq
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
  have hconnT : SliceConn T := hconnS T hTs
  have hlevT : ∀ p ∈ T, p.y = lvl T := (hgood T hTs).lvl_lev
  have hsky := hW.inv.openSky habove b hbs hc.unbuilt
  -- pre-begun-ness of a post-begun slice other than through the fresh cell
  have hbegPre : ∀ C ∈ remaining, C ≠ T →
      Begun (⟨insert b σ.built, σ.scaf, b.up⟩ : State) C → Begun σ C := by
    intro C hC hCT hbeg
    obtain ⟨p, hpC, hpb⟩ := hbeg
    rcases Finset.mem_insert.mp hpb with rfl | h
    · exact absurd hpC (Finset.disjoint_left.mp (hdisjr C hC hCT) hc.block)
    · exact ⟨p, hpC, h⟩
  obtain ⟨owed', hliveO, hcomO⟩ := exists_committed schematic
    (⟨insert b σ.built, σ.scaf, b.up⟩ : State) atop
  refine ⟨es, _, owed', hrun, hbl, rfl, rfl, rfl, ?_⟩
  refine ⟨hrun.last_inv, hbSub',
    hW.grounded.mono (Finset.subset_insert _ _) rfl, ?_, ?_,
    fun U hU => hW.rsub U (hsub' U hU), ?_, ?_, ?_, ?_, hc.sep, ?_, ?_,
    hW.Wsub.trans (Finset.subset_insert _ _), hW.Wlev, ?_, hc.certLe, ?_,
    hc.esc.plane_congr (by change b.y + 2 = b.up.y + 1; simp only [Pos.up_y]; omega),
    ?_, fun hsc U _ => hcomO hsc U, hliveO⟩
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
    · exact Gates.mono hbmono (Gates.toPlain hc.gates)
    · have hbU : b ∉ U := Finset.disjoint_left.mp (hdisjr U (hsub' U hU') hne) hc.block
      obtain ⟨p, hpU, hpb⟩ := hbeg
      have hpre : Begun σ U := by
        rcases Finset.mem_insert.mp hpb with rfl | h
        · exact absurd hpU hbU
        · exact ⟨p, hpU, h⟩
      exact Gates.mono hbmono (hW.begunGates U (hsub' U hU') hpre)
  · -- begun tops stay open: begun footprints never sit over other begun cells
    intro C hC' hbegC' p hpC hpb
    have hCmem : C ∈ remaining := hsub' C hC'
    have hup : p.up ≠ b ∧ p.up.up ≠ b := by
      by_cases hCT : C = T
      · subst hCT
        have h1 := (hgood C (hW.rsub C hCmem)).lvl_lev p hpC
        exact ⟨Pos.ne_of_y (by simp only [Pos.up_y]; omega),
          Pos.ne_of_y (by simp only [Pos.up_y]; omega)⟩
      · have hbegCpre : Begun σ C := hbegPre C hCmem hCT hbegC'
        have hb2 : b.down ∉ C ∧ b.down.down ∉ C := by
          by_cases hbT : Begun σ T
          · exact hW.stackSep T hc.mem C hCmem (fun h => hCT h.symm) hbT hbegCpre
              b hc.block
          · exact gate_disjoint_cols ((hc.entrySeal hbT C hCmem hCT hbegCpre).1 b hc.block)
        constructor
        · intro heq
          have hpd : b.down = p := by rw [← heq, Pos.up_down]
          exact hb2.1 (by rw [hpd]; exact hpC)
        · intro heq
          have hpd : b.down.down = p := by rw [← heq, Pos.up_down, Pos.up_down]
          exact hb2.2 (by rw [hpd]; exact hpC)
    have hpre : p.up ∉ σ.built ∧ p.up.up ∉ σ.built := by
      rcases Finset.mem_insert.mp hpb with heq | hpb'
      · rw [heq]
        exact htops
      · exact hW.opensTops C hCmem ⟨p, hpC, hpb'⟩ p hpC hpb'
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with h | h
      · exact hup.1 h
      · exact hpre.1 h
    · rcases Finset.mem_insert.mp h with h | h
      · exact hup.2 h
      · exact hpre.2 h
  · -- Java's unlock discipline survives: only the fresh entry adds a begun slice, and
    -- its gate owners are all complete (`entrySeal` for a begun owner, `gates` for an
    -- unbegun one, whose cells are all unbuilt)
    intro S hS hbegS' g hg' hgS p hpS q hq hgq
    have hgr : g ∈ remaining := hsub' g hg'
    by_cases hST : S = T
    · subst hST
      by_cases hbT : Begun σ S
      · exact hW.javaGatesInv S hS hbT g hgr hgS p hpS q hq hgq
      · by_cases hbg : Begun σ g
        · exact (hc.entrySeal hbT g hgr hgS hbg).1 p hpS q hq hgq
        · have hqs : q ∈ schematic := (hgood g (hW.rsub g hgr)).sub q hq
          exact hbg ⟨q, hq, hc.gates.1 p hpS q hqs hgq⟩
    · have hbegS : Begun σ S := by
        obtain ⟨x, hxS, hxb⟩ := hbegS'
        rcases Finset.mem_insert.mp hxb with rfl | hxb
        · exact absurd hxS (Finset.disjoint_left.mp (hdisj.forall hTs hS
            (fun h => hST h.symm)) hc.block)
        · exact ⟨x, hxS, hxb⟩
      exact hW.javaGatesInv S hS hbegS g hgr hgS p hpS q hq hgq
  · -- braidLe: the anchor is retained, and the fresh begun slice sits under it by the
    -- trigger's own arithmetic
    intro C hC' hbegC'
    have hCmem : C ∈ remaining := hsub' C hC'
    by_cases hCT : C = T
    · subst hCT
      omega
    · exact hW.braidLe C hCmem (hbegPre C hCmem hCT hbegC')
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
      · exact hsky b.up ⟨b, Or.inl rfl, Or.inl rfl⟩ (Or.inr (Or.inr h))
    · rintro (h | h | h)
      · simp only [Pos.up_y] at h
        omega
      · rcases Finset.mem_insert.mp h with heq | h
        · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact htops.2 h
      · exact hsky b.up.up ⟨b, Or.inl rfl, Or.inr rfl⟩ (Or.inr (Or.inr h))
  · -- delivery, re-established at the RETAINED plane: everything the placement can
    -- produce lands within two planes of it, hence at or below the anchor
    intro T'' hT''r hg''
    have hT''mem : T'' ∈ remaining := hsub' T'' hT''r
    by_cases hTT : T'' = T
    · -- the served slice itself: begun now, so its own frontier re-lands it
      subst hTT
      obtain ⟨w, hw⟩ := hTpend' hT''r
      obtain ⟨hw1, hw2⟩ := Finset.mem_sdiff.mp hw
      refine Or.inl (Or.inl ((frontier_reach hconnT hlevT
        ⟨b, hc.block, Finset.mem_insert_self _ _⟩ hw1 hw2).le ?_))
      have := hc.certLe
      omega
    · have hbT'' : b ∉ T'' := Finset.disjoint_left.mp (hdisjr T'' hT''mem hTT) hc.block
      have hR'' : T'' \ insert b σ.built = T'' \ σ.built := sdiff_insert_of_notMem hbT''
      have hlevT'' : ∀ p ∈ T'', p.y = lvl T'' :=
        (hgood T'' (hW.rsub T'' hT''mem)).lvl_lev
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
          · exact Or.inl (Or.inl (h.le (by have := hc.certLe; omega)))
          · exact Or.inl (Or.inl (h.walkReach
              (fun x hx => by rw [Finset.mem_singleton] at hx; rw [hx])
              (by have := hc.certLe; omega)))
          · exact Or.inr (Or.inl h)
        · by_cases hSeal : SealedOn σ remaining T''
          · -- sealed on a begun blocker: exempt while the seal lasts, and the unseal
            -- rule delivers it the moment the blocker completes under the feet
            by_cases hSeal' : SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
                remaining' T''
            · exact Or.inr (Or.inr (Or.inl hSeal'))
            · by_cases hWt' : Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
                  (T'' \ insert b σ.built)
              · exact Or.inr (Or.inl hWt')
              · by_cases hP' : (⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf.Nonempty ∧
                    Pillared schematic ⟨insert b σ.built, σ.scaf, b.up⟩
                      (T'' \ insert b σ.built)
                · rcases hP'.2.mint_or_standing with hpm | hsd
                  · by_cases hhigh : atop < lvl T''
                    · exact Or.inr (Or.inr (Or.inr (Or.inr ⟨hP'.1, Or.inr ⟨hhigh, hpm⟩⟩)))
                    · exact Or.inl (relocked_low_delivered hlevT''
                        (by have := hc.certLe; omega) hpm)
                  · exact Or.inr (Or.inr (Or.inr (Or.inr ⟨hP'.1, Or.inl hsd⟩)))
                · -- the owed form is forced here: a live name would be a `Pillared`
                  -- witness at the landing, which `hP'` has already excluded
                  have hgOwed'' : Gates schematic (insert b σ.built) T'' (owed T'')
                      σ.scaf := by
                    by_contra hgOwed''
                    have hne'' : (owed T'').Nonempty := by
                      by_contra hcon
                      rw [Finset.not_nonempty_iff_eq_empty] at hcon
                      exact hgOwed'' ⟨hg''.1, fun _ _ c₁ hc₁ _ => by
                        rw [hcon] at hc₁; exact absurd hc₁ (Finset.notMem_empty c₁)⟩
                    obtain ⟨hscafNE, -, hm⟩ := hW.owedLive T'' hne''
                    have hm : PillaredMint schematic σ (T'' \ σ.built) := hm
                    have hm' : PillaredMint schematic
                        (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
                        (T'' \ insert b σ.built) := by
                      rw [hR'']
                      exact hm.mono_insert hbs
                    exact hP' ⟨hscafNE, hm'.toPillared⟩
                  have hD := hc.unseals T'' hT''mem hTT hSeal hSeal' hgOwed'' hWt' hP'
                  by_cases hHF' : Held Ext schematic slices remaining' T'' ∨
                      Frozen Ext schematic slices remaining'
                        (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built T''
                  · right; right; right; left
                    have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                        = T'' \ σ.built := hR''
                    rw [hset]
                    exact ⟨hHF', hD.serviceable⟩
                  · left
                    have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                        = T'' \ σ.built := hR''
                    rw [hset]
                    exact hD
          · by_cases hHF : Held Ext schematic slices remaining T'' ∨
                Frozen Ext schematic slices remaining σ.built T''
            · by_cases hHF' : Held Ext schematic slices remaining' T'' ∨
                  Frozen Ext schematic slices remaining'
                    (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built T''
              · -- still suspended: the clean shape rides along
                have hserv : Serviceable schematic σ (T'' \ σ.built) := by
                  rcases hW.deliv T'' hT''mem hgOld with hD | hWt' | hS | hH | hP
                  · exact hD.serviceable
                  · exact absurd hWt' hWt
                  · exact absurd hS hSeal
                  · exact hH.2
                  · exact exempt_serviceable hP.2
                right; right; right; left
                have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                    = T'' \ σ.built := hR''
                rw [hset]
                exact ⟨hHF', hserv.mono hbmono (fun p hp => hp)⟩
              · -- the placement itself unsuspends it: the wake rule covers it
                push Not at hHF'
                by_cases hP0 : σ.scaf.Nonempty ∧
                    ((∃ h, StandingDep schematic σ (T'' \ σ.built) h) ∨
                      (atop < lvl T'' ∧ PillaredMint schematic σ (T'' \ σ.built)))
                · right; right; right; right
                  have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                      = T'' \ σ.built := hR''
                  rw [hset]
                  exact ⟨hP0.1, exempt_mono_insert hbs hP0.2⟩
                · by_cases hgOwed : Gates schematic σ.built T'' (owed T'') σ.scaf
                  · left
                    have := hc.wake T'' hT''mem hTT hgOwed hWt hSeal hHF hHF'.1 hHF'.2 hP0
                    have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                        = T'' \ σ.built := hR''
                    rw [hset]
                    simpa using this
                  · -- PILLAR-LOCKED: a live name puts the slice strictly above the
                    -- retained anchor, which is exactly the mint exemption `hP0` has
                    -- already excluded — no wake is owed
                    have hne'' : (owed T'').Nonempty := by
                      by_contra hcon
                      rw [Finset.not_nonempty_iff_eq_empty] at hcon
                      exact hgOwed ⟨hgOld.1, fun _ _ c₁ hc₁ _ => by
                        rw [hcon] at hc₁; exact absurd hc₁ (Finset.notMem_empty c₁)⟩
                    obtain ⟨hscafNE, hlt'', hm⟩ := hW.owedLive T'' hne''
                    have hm : PillaredMint schematic σ (T'' \ σ.built) := hm
                    exact absurd ⟨hscafNE, Or.inr ⟨hlt'', hm⟩⟩ hP0
            · -- unlocked and unsuspended before the placement: the guard carries it if
              -- the slice's own commitment stands; a live name decides the rest by its
              -- own above-anchor component
              push Not at hHF
              have hset : T'' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built
                  = T'' \ σ.built := hR''
              by_cases hgOwed : Gates schematic σ.built T'' (owed T'') σ.scaf
              · by_cases hP0 : σ.scaf.Nonempty ∧
                    ∃ h, StandingDep schematic σ (T'' \ σ.built) h
                · right; right; right; right
                  rw [hset]
                  exact ⟨hP0.1, Or.inl (StandingDep.exists_mono (Finset.subset_insert _ _)
                    Finset.Subset.rfl hP0.2)⟩
                · left
                  have := hc.guard T'' hT''mem hTT hgOwed hWt hSeal hHF.1 hHF.2 hP0
                  rw [hset]
                  simpa using this
              · -- PILLAR-LOCKED: the live name puts the slice strictly above the
                -- retained anchor, so the exemption's mint half carries it outright
                have hne'' : (owed T'').Nonempty := by
                  by_contra hcon
                  rw [Finset.not_nonempty_iff_eq_empty] at hcon
                  exact hgOwed ⟨hgOld.1, fun _ _ c₁ hc₁ _ => by
                    rw [hcon] at hc₁; exact absurd hc₁ (Finset.notMem_empty c₁)⟩
                obtain ⟨hscafNE, hlt'', hm⟩ := hW.owedLive T'' hne''
                have hm' : PillaredMint schematic σ (T'' \ σ.built) := hm
                right; right; right; right
                rw [hset]
                exact ⟨hscafNE, Or.inr ⟨hlt'', hm'.mono_insert hbs⟩⟩
      · -- freshly unlocked: its last gate is `b` itself — the seed fit rests on it,
        -- within two planes, so the retained plane reads it as a plain `WalkReach`
        have huntouched : ¬ Begun σ T'' := fun h => hgOld (hW.begunGates T'' hT''mem h)
        have hex : ∃ b₂ ∈ T'', ∃ q ∈ schematic, gateBox b₂ q ∧ q ∉ σ.built := by
          exact not_gates_box hgOld
        obtain ⟨b₂, hb₂, q, hq, hgb, hqnb⟩ := hex
        have hqb : q = b := by
          have h1 := hg''.1 b₂ hb₂ q hq hgb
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
          · exact hqnb (hW.inv.gateSound c (Or.inr h) q hbs hgc)
        have hgatesolid : ∀ b' ∈ T'', ∀ q' ∈ schematic, gateBox b' q' →
            (⟨insert q σ.built, σ.scaf, q.up⟩ : State).solid q' :=
          fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg''.1 b' hb' q' hq' hgq'))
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
        · refine Or.inl (Or.inl ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃,
            hfit₃, hcl, ?_⟩)
          have happ := approachY_le_support (sh := sh₃) (b := b₃)
          rw [hsupp₃] at happ
          have := hc.certLe
          omega
        · right; left
          push Not at hcl
          obtain ⟨c, hc', q', hq', hgq', hq'nb⟩ := hcl
          exact ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃, hfit₃, c, hc', q', hq', hgq',
            hq'nb⟩

/-- The gate box looks one deeper from one cell down: a cell whose box holds `w` at
depth two puts `w` at depth one in its own under-cell's box. -/
theorem gateBox_down_of_downdown {c w : Pos} (cc : Pos) (hcc : inPlus c cc)
    (hw : w = cc.down.down) : gateBox c.down w := by
  refine ⟨cc.down, ?_, Or.inl hw⟩
  rcases hcc with rfl | ⟨d, hd, rfl⟩
  · exact Or.inl rfl
  · exact Or.inr ⟨d, hd, rfl⟩

/-- **Births are foot-level: the vertical bound.** A placement never completes the
cleanliness of a fitting shape whose block sits three or more planes above it: at that
height the dirty cell is a bottom pillar cell exactly two above the placement, which
puts the placement inside the fit's own support's gate box — and a solid support
carrying an unbuilt schematic cell in its box is unplaceable, for built and scaffold
supports alike (`GateSound` covers both). The plus-shape proximity guarantee,
verticalized: every mint a placement births has its dependent within two planes. -/
theorem born_support_gated {schematic : Finset Pos} {σ : State} {w b' : Pos}
    {sh : Shape}
    (hgs : GateSound schematic σ)
    (hws : w ∈ schematic) (hwnb : w ∉ σ.built) (h0 : 0 ≤ w.y)
    (hsupp : (⟨insert w σ.built, σ.scaf, w.up⟩ : State).solid (sh.support b'))
    {c : Pos} (hc : c ∈ sh.cells b') (hbox : gateBox c w)
    (hy : w.y + 3 ≤ b'.y) : False := by
  obtain ⟨cc, hcc, harm⟩ := hbox
  have hccy : cc.y = c.y := by
    rcases hcc with rfl | ⟨d, hd, rfl⟩ <;> simp
  have hkey : sh.support b' = c.down ∧ w = cc.down.down := by
    cases sh with
    | direct => simp [Shape.cells] at hc
    | lateral _ => simp [Shape.cells] at hc
    | gap =>
      simp only [Shape.cells, List.mem_singleton] at hc
      have h2 := congrArg Pos.y hc
      simp only [Pos.down_y] at h2
      rcases harm with h | h
      · have h1 := congrArg Pos.y h
        simp only [Pos.down_y] at h1
        omega
      · refine ⟨?_, h⟩
        rw [hc]
        rfl
    | diag1 d =>
      simp only [Shape.cells, List.mem_singleton] at hc
      have h2 := congrArg Pos.y hc
      simp only [Pos.side_y] at h2
      rcases harm with h | h
      · have h1 := congrArg Pos.y h
        simp only [Pos.down_y] at h1
        omega
      · have h1 := congrArg Pos.y h
        simp only [Pos.down_y] at h1
        omega
    | diag2 d =>
      simp only [Shape.cells, List.mem_cons,
        List.not_mem_nil, or_false] at hc
      rcases hc with hc | hc
      · have h2 := congrArg Pos.y hc
        simp only [Pos.down_y, Pos.side_y] at h2
        rcases harm with h | h
        · have h1 := congrArg Pos.y h
          simp only [Pos.down_y] at h1
          omega
        · refine ⟨?_, h⟩
          rw [hc]
          rfl
      · have h2 := congrArg Pos.y hc
        simp only [Pos.side_y] at h2
        rcases harm with h | h
        · have h1 := congrArg Pos.y h
          simp only [Pos.down_y] at h1
          omega
        · have h1 := congrArg Pos.y h
          simp only [Pos.down_y] at h1
          omega
  obtain ⟨hsupeq, hw2⟩ := hkey
  have hcy : c.y = w.y + 2 := by
    have h1 := congrArg Pos.y hw2
    simp only [Pos.down_y] at h1
    omega
  have hgb : gateBox (sh.support b') w := by
    rw [hsupeq]
    exact gateBox_down_of_downdown cc hcc hw2
  have hsy : (sh.support b').y = w.y + 1 := by
    rw [hsupeq]
    simp only [Pos.down_y]
    omega
  rcases hsupp with hg | hb | hs
  · omega
  · rcases Finset.mem_insert.mp hb with heq | hb
    · have := congrArg Pos.y heq
      omega
    · exact hwnb (hgs _ (Or.inl hb) w hws hgb)
  · exact hwnb (hgs _ (Or.inr hs) w hws hgb)

/-- A column's own cell, reconstructed at its level. -/
theorem colPos_self_of_lev {p : Pos} {ℓ : ℤ} (h : p.y = ℓ) : colPos p.col ℓ = p := by
  subst h; rfl

/-- A seal survives built growth: the blocker only becomes more begun. -/
theorem SealedOn.mono_insert {σ : State} {remaining : List (Finset Pos)}
    {T : Finset Pos} {w f : Pos} (h : SealedOn σ remaining T) :
    SealedOn ⟨insert w σ.built, σ.scaf, f⟩ remaining T := by
  obtain ⟨C, hC, hne, ⟨q, hq, hqb⟩, p, hp, hd⟩ := h
  exact ⟨C, hC, hne, ⟨q, hq, Finset.mem_insert_of_mem hqb⟩, p, hp, hd⟩

/-- Cardinal adjacency from a column back to its side-step's origin: `dirs` is closed
under negation. -/
theorem colAdj_of_side_col {w p : Pos} {d : ℤ × ℤ} (hd : d ∈ dirs)
    (hw : w.col = (p.side d).col) : colAdj w.col p.col := by
  have hmem : (-d.1, -d.2) ∈ dirs := by
    simp only [dirs, List.mem_cons, List.not_mem_nil, or_false] at hd ⊢
    rcases hd with rfl | rfl | rfl | rfl <;> simp
  refine ⟨(-d.1, -d.2), hmem, ?_⟩
  rw [hw]
  simp only [Pos.side, Pos.col, Prod.mk.injEq]
  omega

/-- **The δ=2 pin, delivered.** A clean post-placement fit whose pillar cell carries
the placement in its own gate box sits at most two planes up (`born_support_gated`),
and at exactly two its support stands level with the placement — the parked-pillar
pin, its corridor the placement's own fresh corridor extended at most one cardinal
step through the fit's free column. A support one plane over the placement is itself
gated on it (`GateSound`, one plane down), and a level-with-the-cell placement bounds
the block to one plane up — closed by the caller's height bound. -/
theorem born_pin_delivered {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {w b'' cw : Pos} {sh'' : Shape} {P' R : Finset Pos}
    (hgs : GateSound schematic σ)
    (hws : w ∈ schematic) (hwnb : w ∉ σ.built) (hwscaf : w ∉ σ.scaf) (h0 : 0 ≤ w.y)
    (hb'' : b'' ∈ R) (hb''nb : b'' ∉ insert w σ.built)
    (hfit' : ShapeFits schematic ⟨insert w σ.built, σ.scaf, w.up⟩ b'' sh'')
    (hclean' : ∀ c ∈ sh''.cells b'', ∀ q ∈ schematic, gateBox c q →
      q ∈ insert w σ.built)
    (hsolidpre : σ.solid (sh''.support b''))
    (hcw : cw ∈ sh''.cells b'') (hgbw : gateBox cw w)
    (hhigh : w.y + 2 ≤ b''.y)
    (hcorr : Escape Ext ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1) w.col) :
    ContB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1) P' R := by
  classical
  obtain ⟨cp, hcp, harm⟩ := hgbw
  have hnotpre : ¬ σ.solid w := by
    rintro (hg | hb | hs)
    · omega
    · exact hwnb hb
    · exact hwscaf hs
  have hfreecell : ∀ c ∈ sh''.cells b'', c ∉ insert w σ.built := fun c hc h =>
    (hfit'.hcells c hc).1 (Or.inr (Or.inl h))
  have hsolid' : (⟨insert w σ.built, σ.scaf, w.up⟩ : State).solid (sh''.support b'') := by
    rcases hsolidpre with hg | hb | hs
    · exact Or.inl hg
    · exact Or.inr (Or.inl (Finset.mem_insert_of_mem hb))
    · exact Or.inr (Or.inr hs)
  -- the shared pin assembly: a low cell of the fit at the placement's head plane,
  -- the support one below it, the corridor stepped over from the placement's column
  have hpin : ∀ lo ∈ sh''.cells b'', lo.y = w.y + 1 →
      lo.up ∉ insert w σ.built →
      (sh''.support b'').y + 1 = w.y + 1 →
      (sh''.support b'').col = lo.col →
      (lo.col = w.col ∨ colAdj w.col lo.col) →
      ContB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1) P' R := by
    intro lo hlo hloy hloup hy hcol hadj
    refine ⟨b'', hb'', sh'', hfit', hclean', Or.inr (Or.inr (Or.inl hy)), ?_⟩
    rw [hcol]
    rcases hadj with heq | hadj
    · rw [heq]
      exact hcorr
    · refine .step hcorr hadj ⟨by omega, ?_, ?_⟩
      · rw [colPos_self_of_lev hloy]
        exact hfreecell lo hlo
      · rw [colPos_up_of_lev hloy]
        exact hloup
  cases sh'' with
  | direct => simp [Shape.cells] at hcw
  | lateral d => simp [Shape.cells] at hcw
  | gap =>
    simp only [Shape.cells, List.mem_singleton] at hcw
    subst hcw
    rcases harm with hw1 | hw2
    · -- one below the cell: the support IS level with the placement
      rcases hcp with heq | ⟨d, hd, heq⟩
      · -- the placement would be the support itself — never solid before
        exfalso
        apply hnotpre
        have : (Shape.gap.support b'') = w := by rw [hw1, heq]; rfl
        exact this ▸ hsolidpre
      · have hcpy : w.y = b''.y - 2 := by
          have h1 : w.y = cp.y - 1 := by rw [hw1]; simp only [Pos.down_y]
          have h2 : cp.y = b''.y - 1 := by rw [heq]; simp
          omega
        refine hpin b''.down (by simp [Shape.cells]) (by simp only [Pos.down_y]; omega)
          (by rw [Pos.down_up]; exact hb''nb)
          (by change b''.down.down.y + 1 = w.y + 1; simp only [Pos.down_y]; omega) rfl ?_
        right
        exact colAdj_of_side_col hd (by rw [hw1, heq, Pos.down_col])
    · -- two below the cell: the support itself was gated on the placement
      exfalso
      exact born_support_gated hgs hws hwnb h0 hsolid' (by simp [Shape.cells])
        ⟨cp, hcp, Or.inr hw2⟩ (by
          have h1 : w.y = cp.y - 2 := by rw [hw2]; simp only [Pos.down_y]; omega
          have h2 : cp.y = b''.down.y := by
            rcases hcp with rfl | ⟨d, hd, rfl⟩ <;> simp
          simp only [Pos.down_y] at h2
          omega)
  | diag1 d =>
    simp only [Shape.cells, List.mem_singleton] at hcw
    subst hcw
    rcases harm with hw1 | hw2
    · -- one below a level cell: the block is one up — the caller's bound closed this
      exfalso
      have h1 : w.y = cp.y - 1 := by rw [hw1]; simp only [Pos.down_y]
      have h2 : cp.y = b''.y := by
        rcases hcp with rfl | ⟨d', hd', rfl⟩ <;> simp
      omega
    · -- two below a level cell: the support carries the placement in its own box
      exfalso
      have hsy : (Shape.diag1 d |>.support b'').y = w.y + 1 := by
        change (b''.side d).down.y = w.y + 1
        have h1 : w.y = cp.y - 2 := by rw [hw2]; simp only [Pos.down_y]; omega
        have h2 : cp.y = (b''.side d).y := by
          rcases hcp with rfl | ⟨d', hd', rfl⟩ <;> simp
        simp only [Pos.side_y] at h2 ⊢
        simp only [Pos.down_y, Pos.side_y]
        omega
      have hgb : gateBox ((Shape.diag1 d).support b'') w := by
        refine ⟨cp.down, ?_, Or.inl (by rw [hw2])⟩
        change inPlus (b''.side d).down cp.down
        rcases hcp with rfl | ⟨d', hd', rfl⟩
        · exact Or.inl rfl
        · exact Or.inr ⟨d', hd', rfl⟩
      rcases hsolidpre with hg | hb | hs
      · omega
      · exact hwnb (hgs _ (Or.inl hb) w hws hgb)
      · exact hwnb (hgs _ (Or.inr hs) w hws hgb)
  | diag2 d =>
    simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hcw
    rcases hcw with hcw | hcw
    · -- the lower cell is dirty
      subst hcw
      rcases harm with hw1 | hw2
      · -- one below the lower cell: the pin at the support plane
        rcases hcp with heq | ⟨d', hd', heq⟩
        · exfalso
          apply hnotpre
          have : (Shape.diag2 d).support b'' = w := by rw [hw1, heq]; rfl
          exact this ▸ hsolidpre
        · have hcpy : w.y = b''.y - 2 := by
            have h1 : w.y = cp.y - 1 := by rw [hw1]; simp only [Pos.down_y]
            have h2 : cp.y = b''.y - 1 := by rw [heq]; simp
            omega
          refine hpin ((b''.side d).down) (by simp [Shape.cells])
            (by simp only [Pos.down_y, Pos.side_y]; omega)
            (by rw [Pos.down_up]
                exact hfreecell (b''.side d) (by simp [Shape.cells]))
            (by change (b''.side d).down.down.y + 1 = w.y + 1
                simp only [Pos.down_y, Pos.side_y]; omega) rfl ?_
          right
          exact colAdj_of_side_col hd' (by rw [hw1, heq, Pos.down_col])
      · -- two below the lower cell: the support was gated on the placement
        exfalso
        exact born_support_gated hgs hws hwnb h0 hsolid' (by simp [Shape.cells])
          ⟨cp, hcp, Or.inr hw2⟩ (by
            have h1 : w.y = cp.y - 2 := by rw [hw2]; simp only [Pos.down_y]; omega
            have h2 : cp.y = (b''.side d).down.y := by
              rcases hcp with rfl | ⟨d', hd', rfl⟩ <;> simp
            simp only [Pos.down_y, Pos.side_y] at h2
            omega)
    · -- the upper cell is dirty
      subst hcw
      rcases harm with hw1 | hw2
      · -- one below a level cell: closed by the height bound
        exfalso
        have h1 : w.y = cp.y - 1 := by rw [hw1]; simp only [Pos.down_y]
        have h2 : cp.y = b''.y := by
          rcases hcp with rfl | ⟨d', hd', rfl⟩ <;> simp
        omega
      · -- two below the upper cell: the pin through the lower cell's column
        rcases hcp with heq | ⟨d', hd', heq⟩
        · exfalso
          apply hnotpre
          have : (Shape.diag2 d).support b'' = w := by
            rw [hw2, heq]
            rfl
          exact this ▸ hsolidpre
        · have hcpy : w.y = b''.y - 2 := by
            have h1 : w.y = cp.y - 2 := by rw [hw2]; simp only [Pos.down_y]; omega
            have h2 : cp.y = b''.y := by rw [heq]; simp
            omega
          refine hpin ((b''.side d).down) (by simp [Shape.cells])
            (by simp only [Pos.down_y, Pos.side_y]; omega)
            (by rw [Pos.down_up]
                exact hfreecell (b''.side d) (by simp [Shape.cells]))
            (by change (b''.side d).down.down.y + 1 = w.y + 1
                simp only [Pos.down_y, Pos.side_y]; omega) rfl ?_
          right
          rw [Pos.down_col]
          exact colAdj_of_side_col hd' (by rw [hw2, heq, Pos.down_col, Pos.down_col])

/-- **The gap-seed's own pillar fit** — the geometry left at the
DRAIN-COMPLETION step, stated once and consumed twice. A gap-seeded ring `T'`
un-Helds/un-Frozens the moment its last drain's block `w` lands two below it
(`lvl T' = w.y + 2`); the seed then reduces to a clean pillar fit whose support sits at
`w.y` — two below the ring — in the seed column, in the schematic or on the ground
(`hcddn`), so its lowest owed cell is exactly the cell at `w.y + 1`, the landing plane.
Two geometries, one condition: the gap when the seed column is a ring block's own (or a
same-level slice-mate's, by `GoodSlice.closed`), the two-tall diagonal pillar when it is a
free side column — the laterally-displaced ring. The standing/scaffold-work arms
are excluded by the wake's own `¬ Pillared` (`hnp'`) and the pillar's cleanliness by
`¬ Waiting` (`hnw'`). The fit is exhibited at BOTH the pre- and post-placement states —
pillar cells are non-schematic, so `w` never lands in one — which is what lets the same
witness serve as the delivery rider (`gap_seed_endgame_serve`) and as the re-lock
certificate. -/
theorem gap_seed_mint {schematic : Finset Pos}
    {σ : State} {T' : Finset Pos} {w x c : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuiltSub : σ.built ⊆ schematic)
    (hw0 : 0 ≤ w.y)
    (hwschem : w ∈ schematic)
    (hgoodT' : GoodSlice schematic T')
    (hxT' : x ∈ T') (hplusc : inPlus x c)
    (hcdn : c.down ∉ schematic)
    (hcddn : c.down.down ∈ schematic ∨ c.down.down.y < 0)
    (hlvl2 : lvl T' = w.y + 2)
    (hg' : Gates schematic σ.built T')
    (hnw' : ¬ Waiting schematic σ (T' \ σ.built))
    (hnp' : ¬ (σ.scaf.Nonempty ∧ ((∃ h, StandingDep schematic σ (T' \ σ.built) h) ∨
      (w.y + 1 < lvl T' ∧ PillaredMint schematic σ (T' \ σ.built)))))
    (hT'un : ∀ p ∈ T', p ∉ σ.built) :
    ∃ bR ∈ T', ∃ sh : Shape, ShapeFits schematic σ bR sh ∧
      ShapeFits schematic (⟨insert w σ.built, σ.scaf, w.up⟩ : State) bR sh ∧
      (∀ cc ∈ sh.cells bR, ∀ q' ∈ schematic, gateBox cc q' → q' ∈ σ.built) ∧
      sh.cells bR ≠ [] ∧ (sh.support bR).col = c.col ∧ (sh.support bR).y = w.y := by
  classical
  have hbSub' : insert w σ.built ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hwschem, hbuiltSub⟩
  -- the seed's support is the ring's own depth-two gate: built, or ground
  have hsolidσ : σ.solid c.down.down := by
    rcases hcddn with hsch | hgr
    · exact Or.inr (Or.inl (hg'.1 x hxT' c.down.down hsch ⟨c, hplusc, Or.inr rfl⟩))
    · exact Or.inl hgr
  have hsolidσ' : (⟨insert w σ.built, σ.scaf, w.up⟩ : State).solid c.down.down := by
    rcases hsolidσ with h | h | h
    · exact Or.inl h
    · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
    · exact Or.inr (Or.inr h)
  have hxy : x.y = lvl T' := hgoodT'.lvl_lev x hxT'
  -- the seed shape: gap at the ring's own column, the two-tall diagonal pillar at a
  -- free side column
  obtain ⟨bR, hbRT', sh, hfitσ, hfitσ', hsupcol, hsupy⟩ :
      ∃ bR ∈ T', ∃ sh : Shape, ShapeFits schematic σ bR sh ∧
        ShapeFits schematic (⟨insert w σ.built, σ.scaf, w.up⟩ : State) bR sh ∧
        (sh.support bR).col = c.col ∧ (sh.support bR).y = w.y := by
    by_cases hcsch : c ∈ schematic
    · have hcT' : c ∈ T' := by
        rcases hplusc with rfl | ⟨d, hd, rfl⟩
        · exact hxT'
        · exact hgoodT'.closed x hxT' _ hcsch (by simp only [Pos.side_y])
            ⟨d, hd, rfl⟩
      have hcy : c.y = lvl T' := hgoodT'.lvl_lev c hcT'
      by_cases hsol : c.down ∈ σ.scaf
      · -- the seed rides a standing pillar: the suspension arm, excluded by the wake's
        -- scaffold-work premise
        exact absurd ⟨⟨c.down, hsol⟩, Or.inl ⟨_, c,
          Finset.mem_sdiff.mpr ⟨hcT', hT'un c hcT'⟩, .direct,
          ⟨trivial, Or.inr (Or.inr hsol),
            fun cc hcc => by simp [Shape.cells] at hcc⟩,
          rfl, hsol, rfl⟩⟩ hnp'
      have hfree : ∀ (τ : State), τ.built ⊆ schematic → c.down ∉ τ.scaf →
          freeCell schematic τ c.down := by
        intro τ hb hs
        refine ⟨?_, hcdn⟩
        rintro (h | h | h)
        · simp only [Pos.down_y] at h
          omega
        · exact hcdn (hb h)
        · exact hs h
      refine ⟨c, hcT', .gap, ⟨trivial, hsolidσ, ?_⟩, ⟨trivial, hsolidσ', ?_⟩,
        rfl, ?_⟩
      · intro cc hcc
        simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hcc
        subst hcc
        exact hfree σ hbuiltSub hsol
      · intro cc hcc
        simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hcc
        subst hcc
        exact hfree ⟨insert w σ.built, σ.scaf, w.up⟩ hbSub' hsol
      · rw [show Shape.gap.support c = c.down.down from rfl]
        simp only [Pos.down_y]
        omega
    · rcases hplusc with hcx | ⟨d, hd, hcx⟩
      · rw [hcx] at hcsch
        exact absurd (hgoodT'.sub x hxT') hcsch
      · subst hcx
        by_cases hsol2 : (x.side d).down ∈ σ.scaf ∨ x.side d ∈ σ.scaf
        · -- the seed rides standing scaffold work: the suspension arm (a lateral atop
          -- the upper cell, a mintable diag1 over the lower, or Waiting when the mint is
          -- unclean) — excluded by the premises
          by_cases hsolU : x.side d ∈ σ.scaf
          · exact absurd ⟨⟨x.side d, hsolU⟩, Or.inl ⟨_, x,
              Finset.mem_sdiff.mpr ⟨hxT', hT'un x hxT'⟩, .lateral d,
              ⟨hd, Or.inr (Or.inr hsolU),
                fun cc hcc => by simp [Shape.cells] at hcc⟩,
              rfl, hsolU, rfl⟩⟩ hnp'
          · have hsolL : (x.side d).down ∈ σ.scaf := by
              rcases hsol2 with h | h
              · exact h
              · exact absurd h hsolU
            have hfreeU : freeCell schematic σ (x.side d) := by
              refine ⟨?_, hcsch⟩
              rintro (h | h | h)
              · have h1 := habove x (hgoodT'.sub x hxT')
                simp only [Pos.side_y] at h
                omega
              · exact hcsch (hbuiltSub h)
              · exact hsolU h
            have hfitD : ShapeFits schematic σ x (.diag1 d) :=
              ⟨hd, Or.inr (Or.inr hsolL), fun cc hcc => by
                simp only [Shape.cells, List.mem_cons, List.not_mem_nil,
                  or_false] at hcc
                subst hcc
                exact hfreeU⟩
            by_cases hclq : ∀ q' ∈ schematic, gateBox (x.side d) q' →
                q' ∈ σ.built
            · exact absurd ⟨⟨(x.side d).down, hsolL⟩, Or.inr ⟨by omega, x,
                Finset.mem_sdiff.mpr ⟨hxT', hT'un x hxT'⟩, .diag1 d, hfitD,
                fun cc hcc => by
                  simp only [Shape.cells, List.mem_cons, List.not_mem_nil,
                    or_false] at hcc
                  subst hcc
                  exact hclq, by simp [Shape.cells]⟩⟩ hnp'
            · push Not at hclq
              obtain ⟨q', hq', hgq', hq'nb⟩ := hclq
              exact absurd ⟨x, Finset.mem_sdiff.mpr ⟨hxT', hT'un x hxT'⟩,
                .diag1 d, hfitD, x.side d, by simp [Shape.cells],
                q', hq', hgq', hq'nb⟩ hnw'
        push Not at hsol2
        have hfree : ∀ (τ : State), τ.built ⊆ schematic →
            (x.side d).down ∉ τ.scaf → x.side d ∉ τ.scaf →
            freeCell schematic τ ((x.side d).down) ∧
            freeCell schematic τ (x.side d) := by
          intro τ hb hs1 hs2
          refine ⟨⟨?_, hcdn⟩, ?_, hcsch⟩
          · rintro (h | h | h)
            · simp only [Pos.down_y, Pos.side_y] at h
              omega
            · exact hcdn (hb h)
            · exact hs1 h
          · rintro (h | h | h)
            · simp only [Pos.side_y] at h
              omega
            · exact hcsch (hb h)
            · exact hs2 h
        refine ⟨x, hxT', .diag2 d, ⟨hd, hsolidσ, ?_⟩, ⟨hd, hsolidσ', ?_⟩,
          rfl, ?_⟩
        · intro cc hcc
          simp only [Shape.cells, List.mem_cons, List.not_mem_nil,
            or_false] at hcc
          obtain ⟨h1, h2⟩ := hfree σ hbuiltSub hsol2.1 hsol2.2
          rcases hcc with rfl | rfl
          · exact h1
          · exact h2
        · intro cc hcc
          simp only [Shape.cells, List.mem_cons, List.not_mem_nil,
            or_false] at hcc
          obtain ⟨h1, h2⟩ := hfree ⟨insert w σ.built, σ.scaf, w.up⟩ hbSub' hsol2.1 hsol2.2
          rcases hcc with rfl | rfl
          · exact h1
          · exact h2
        · rw [show (Shape.diag2 d).support x = (x.side d).down.down from rfl]
          simp only [Pos.down_y, Pos.side_y]
          omega
  -- the pillar is clean because the ring was not waiting before the landing
  have hcleanσ : ∀ cc ∈ sh.cells bR, ∀ q' ∈ schematic, gateBox cc q' →
      q' ∈ σ.built := by
    intro cc hcc q' hq' hgq'
    by_contra hq'nb
    exact hnw' ⟨bR, Finset.mem_sdiff.mpr ⟨hbRT', hT'un bR hbRT'⟩, sh, hfitσ,
      cc, hcc, q', hq', hgq', hq'nb⟩
  -- only the two-below supports reach a plane-`w.y` support from the ring's plane, and
  -- both of those shapes owe cells
  have hbRy : bR.y = lvl T' := hgoodT'.lvl_lev bR hbRT'
  have hcellsne : sh.cells bR ≠ [] := by
    cases sh with
    | direct =>
      exact absurd hsupy (by simp only [Shape.support, Pos.down_y]; omega)
    | lateral d =>
      exact absurd hsupy (by simp only [Shape.support, Pos.side_y]; omega)
    | gap => simp [Shape.cells]
    | diag1 d =>
      exact absurd hsupy (by simp only [Shape.support, Pos.down_y, Pos.side_y]; omega)
    | diag2 d => simp [Shape.cells]
  exact ⟨bR, hbRT', sh, hfitσ, hfitσ', hcleanσ, hcellsne, hsupcol, hsupy⟩

/-- **The gap-seed endgame serve** — the model's delivery rendering of the wake: the ring
re-lands as the parked-pillar pin at the landing plane `w.y + 1` (its fit's support one
below it, `gap_seed_mint`), its corridor the seed's own head-band flood (`hescw`, the
escape the caller derives from the drain's leave-rank erasure), and the owed pillar cell is
jump-placed and broken inside the placement's own run (`ShapeFits.placeEntryBlock`). No new
physics: this is a `ContB` rider, transported to consumption by `ContB.mono_level`. Java
reaches the same blocks the other way round — `handlePeelUnlock` refuses to register a
release above the feet (`Planner.java:639`) and re-locks the ring behind the pillar
(`dependSliceOnScaffold`) — the population here IS
that re-lock's subject, which is the reason the model may not follow Java's
bookkeeping at this site. -/
theorem gap_seed_endgame_serve {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ : State} {T' : Finset Pos} {w x c : Pos} {P : Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbuiltSub : σ.built ⊆ schematic)
    (hw0 : 0 ≤ w.y)
    (hwschem : w ∈ schematic)
    (hgoodT' : GoodSlice schematic T')
    (hxT' : x ∈ T') (hplusc : inPlus x c)
    (hcdn : c.down ∉ schematic)
    (hcddn : c.down.down ∈ schematic ∨ c.down.down.y < 0)
    (hlvl2 : lvl T' = w.y + 2)
    (hg' : Gates schematic σ.built T')
    (hnw' : ¬ Waiting schematic σ (T' \ σ.built))
    (hnp' : ¬ (σ.scaf.Nonempty ∧ ((∃ h, StandingDep schematic σ (T' \ σ.built) h) ∨
      (w.y + 1 < lvl T' ∧ PillaredMint schematic σ (T' \ σ.built)))))
    (hT'un : ∀ p ∈ T', p ∉ σ.built)
    (hescw : Escape Ext ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1) c.col) :
    ContB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1) P (T' \ σ.built) := by
  obtain ⟨bR, hbRT', sh, -, hfitσ', hcleanσ, -, hsupcol, hsupy⟩ :=
    gap_seed_mint habove hbuiltSub hw0 hwschem hgoodT' hxT' hplusc hcdn hcddn hlvl2
      hg' hnw' hnp' hT'un
  refine ⟨bR, Finset.mem_sdiff.mpr ⟨hbRT', hT'un bR hbRT'⟩, sh, hfitσ',
    fun cc hcc q' hq' hgq' => Finset.mem_insert_of_mem (hcleanσ cc hcc q' hq' hgq'),
    Or.inr (Or.inr (Or.inl (by omega))), ?_⟩
  rw [hsupcol]
  exact hescw

/-- **The post-placement residency dispatch** — the `hres` legs, closed from the state.
Every slice pillared after a placement `w` either sits at the fresh head plane or below
(the certificate's own exit covers it), or resolves by the placement's geometry: gates
completing at `w` seed a fresh shape on `w` itself (delivered on the window, or
`Waiting` — refuted by the trigger's own premise); a waiting fit whose last dirty box
cell was `w` pins level with it (`born_pin_delivered`); an unsuspended witness that
predates the placement transfers back (`SealedOn` monotone) into the caller's
selection bound, and a reserve-suspended one refutes the conclusion's own exemptions
(`Held` is σ-free, `Frozen` transfers across the insert by the height guard); and a
witness born at `w` is the fresh support (the window rider) or a freshly cleaned box
(the pin again). Deeper is impossible (`born_support_gated`). -/
theorem block_resident_dispatch {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {P' : Finset Pos} {σ : State} {w : Pos}
    {Q : Finset Pos → Prop} {B : ℤ}
    (hgs : GateSound schematic σ)
    (hws : w ∈ schematic) (hwnb : w ∉ σ.built) (hwscaf : w ∉ σ.scaf) (h0 : 0 ≤ w.y)
    (hB : w.y + 1 ≤ B)
    (hlev : ∀ T' ∈ remaining, ∀ p ∈ T', p.y = lvl T')
    (hclosed : ∀ T' ∈ remaining, ∀ a ∈ T', ∀ q ∈ schematic, q.y = a.y →
      (∃ d ∈ dirs, q = a.side d) → q ∈ T')
    (hbegGates : ∀ T' ∈ remaining, Begun σ T' → Gates schematic σ.built T')
    (hwin : w ∈ P')
    (hcorr : Escape Ext ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1) w.col)
    (hcov : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      Q T' →
      PillaredMint schematic σ (T' \ σ.built) →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1) P'
        (T' \ σ.built) ∨ lvl T' ≤ B) :
    ∀ T' ∈ remaining, Gates schematic (insert w σ.built) T' →
      ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T' →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T' \ insert w σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining (insert w σ.built) T' →
      Q T' →
      PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T' \ insert w σ.built) →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1) P'
        (T' \ insert w σ.built) ∨ lvl T' ≤ B := by
  classical
  intro T' hT' hg' hnsl' hnw' hnh' hnf' hq hpil
  by_cases hlow : lvl T' ≤ B
  · exact Or.inr hlow
  push Not at hlow
  have hlevT' := hlev T' hT'
  have hwT' : w ∉ T' := fun h => by have := hlevT' w h; omega
  rw [sdiff_insert_of_notMem hwT'] at hpil hnw' ⊢
  by_cases hgOld : Gates schematic σ.built T'
  · -- gates predate the placement: suspensions transfer, the bound or the pin closes
    have hnslPre : ¬ SealedOn σ remaining T' := fun h => hnsl' h.mono_insert
    by_cases hWt : Waiting schematic σ (T' \ σ.built)
    · -- the waiting flip: the placement completed the dirty box — the witness pins
      obtain ⟨bw, hbw, shw, hfitw, cww, hcww, qw, hqw, hgbww, hqwnb⟩ := hWt
      have hfitw' : ShapeFits schematic ⟨insert w σ.built, σ.scaf, w.up⟩ bw shw := by
        refine ⟨hfitw.hdir, ?_, ?_⟩
        · rcases hfitw.hsupp with h | h | h
          · exact Or.inl h
          · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
          · exact Or.inr (Or.inr h)
        · intro c hc
          have hfree := hfitw.hcells c hc
          refine ⟨?_, hfree.2⟩
          rintro (h | h | h)
          · exact hfree.1 (Or.inl h)
          · rcases Finset.mem_insert.mp h with rfl | h
            · exact hfree.2 hws
            · exact hfree.1 (Or.inr (Or.inl h))
          · exact hfree.1 (Or.inr (Or.inr h))
      have hcleanw' : ∀ c ∈ shw.cells bw, ∀ q ∈ schematic, gateBox c q →
          q ∈ insert w σ.built := by
        intro c hc q hq hgq
        by_contra hqnb'
        exact hnw' ⟨bw, hbw, shw, hfitw', c, hc, q, hq, hgq, hqnb'⟩
      have hqww : qw = w := by
        rcases Finset.mem_insert.mp (hcleanw' cww hcww qw hqw hgbww) with h | h
        · exact h
        · exact absurd h hqwnb
      have hgbw2 : gateBox cww w := hqww ▸ hgbww
      have hbwT : bw ∈ T' := (Finset.mem_sdiff.mp hbw).1
      have hby : w.y + 2 ≤ bw.y := by
        have := hlevT' bw hbwT
        omega
      have hbnb : bw ∉ insert w σ.built := by
        intro h
        rcases Finset.mem_insert.mp h with rfl | h
        · omega
        · exact (Finset.mem_sdiff.mp hbw).2 h
      exact Or.inl (Or.inr (Or.inl (born_pin_delivered hgs hws hwnb hwscaf h0 hbw hbnb
        hfitw' hcleanw' hfitw.hsupp hcww hgbw2 hby hcorr)))
    · -- not waiting before: the selection bound refutes the height (the conclusion's
      -- own exemptions transfer back), or the witness was born at the placement
      by_cases hpp : PillaredMint schematic σ (T' \ σ.built)
      · have hnfPre : ¬ Frozen Ext schematic slices remaining σ.built T' := by
          intro hF
          apply hnf'
          obtain ⟨R, hR, hRne, hU, ⟨bR, hbR, cP, hplus, hcs, hcnb, hcT'⟩, hall, hngsR⟩ :=
            hF
          refine ⟨R, hR, hRne, hU, ⟨bR, hbR, cP, hplus, hcs, ?_, hcT'⟩, ?_, hngsR⟩
          · intro hmem
            rcases Finset.mem_insert.mp hmem with heq | hmem'
            · exact hwT' (heq ▸ hcT')
            · exact hcnb hmem'
          · intro b' hb' c' hplus' hcs' hcnb'
            exact hall b' hb' c' hplus' hcs'
              (fun hmem => hcnb' (Finset.mem_insert_of_mem hmem))
        rcases hcov T' hT' hgOld hWt hnslPre hnh' hnfPre hq hpp with hD | hb
        · exact Or.inl hD
        · omega
      · obtain ⟨b'', hb'', sh'', hfit'', hclean'', hd''⟩ := hpil
        have hb''T : b'' ∈ T' := (Finset.mem_sdiff.mp hb'').1
        have hby : w.y + 2 ≤ b''.y := by
          have := hlevT' b'' hb''T
          omega
        have hb''nb : b'' ∉ insert w σ.built := by
          intro h
          rcases Finset.mem_insert.mp h with rfl | h
          · omega
          · exact (Finset.mem_sdiff.mp hb'').2 h
        by_cases hsw : sh''.support b'' = w
        · -- the fresh support: the rider arm on the placement itself
          refine Or.inl (Or.inr (Or.inl ⟨b'', hb'', sh'', hfit'', hclean'',
            Or.inl (hsw ▸ hwin), ?_⟩))
          rw [hsw]
          exact hcorr
        · have hsolidpre : σ.solid (sh''.support b'') := by
            rcases hfit''.hsupp with h | h | h
            · exact Or.inl h
            · rcases Finset.mem_insert.mp h with h | h
              · exact absurd h hsw
              · exact Or.inr (Or.inl h)
            · exact Or.inr (Or.inr h)
          have hex : ∃ c ∈ sh''.cells b'', gateBox c w := by
            by_contra hnc
            push Not at hnc
            apply hpp
            refine ⟨b'', hb'', sh'', ⟨hfit''.hdir, hsolidpre, ?_⟩, ?_, hd''⟩
            · intro c hc
              have hfree := hfit''.hcells c hc
              refine ⟨?_, hfree.2⟩
              rintro (h | h | h)
              · exact hfree.1 (Or.inl h)
              · exact hfree.1 (Or.inr (Or.inl (Finset.mem_insert_of_mem h)))
              · exact hfree.1 (Or.inr (Or.inr h))
            · intro c hc q hq hgq
              rcases Finset.mem_insert.mp (hclean'' c hc q hq hgq) with rfl | h
              · exact absurd hgq (hnc c hc)
              · exact h
          obtain ⟨cw, hcw, hgbw⟩ := hex
          exact Or.inl (Or.inr (Or.inl (born_pin_delivered hgs hws hwnb hwscaf h0 hb''
            hb''nb hfit'' hclean'' hsolidpre hcw hgbw hby hcorr)))
  · -- gates completed at the placement: the fresh seed serves, or waits — refuted
    have huntouched : ¬ Begun σ T' := fun h => hgOld (hbegGates T' hT' h)
    have hex : ∃ b₂ ∈ T', ∃ q ∈ schematic, gateBox b₂ q ∧ q ∉ σ.built := by
      exact not_gates_box hgOld
    obtain ⟨b₂, hb₂, q, hq, hgb₀, hqnb⟩ := hex
    have hqb : q = w := by
      rcases Finset.mem_insert.mp (hg'.1 b₂ hb₂ q hq hgb₀) with h | h
      · exact h
      · exact absurd h hqnb
    have hgb : gateBox b₂ w := hqb ▸ hgb₀
    have hshield : ∀ c, gateBox c w →
        ¬ (⟨insert w σ.built, σ.scaf, w.up⟩ : State).solid c := by
      intro c hgc
      have hcy := gateBox_strictly_below hgc
      rintro (h | h | h)
      · omega
      · rcases Finset.mem_insert.mp h with rfl | h
        · omega
        · exact hwnb (hgs c (Or.inl h) w hws hgc)
      · exact hwnb (hgs c (Or.inr h) w hws hgc)
    have hgatesolid : ∀ b' ∈ T', ∀ q' ∈ schematic, gateBox b' q' →
        (⟨insert w σ.built, σ.scaf, w.up⟩ : State).solid q' :=
      fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg'.1 b' hb' q' hq' hgq'))
    have hwsolid : (⟨insert w σ.built, σ.scaf, w.up⟩ : State).solid w :=
      Or.inr (Or.inl (Finset.mem_insert_self _ _))
    obtain ⟨b₃, hb₃, sh₃, hfit₃, hsupp₃⟩ :=
      shape_fresh hgatesolid (hclosed T' hT') hshield hb₂ hwsolid hgb
    have hb₃nb : b₃ ∉ σ.built := fun h => huntouched ⟨b₃, hb₃, h⟩
    by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q' ∈ schematic, gateBox c q' →
        q' ∈ insert w σ.built
    · refine Or.inl (Or.inr (Or.inl ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃, hfit₃,
        hcl, Or.inl (hsupp₃ ▸ hwin), ?_⟩))
      rw [hsupp₃]
      exact hcorr
    · push Not at hcl
      obtain ⟨c, hc', q', hq', hgq', hq'nb⟩ := hcl
      exact absurd ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃, hfit₃, c, hc', q', hq',
        hgq', hq'nb⟩ hnw'

/-- The carried-corner obligation at one scheduler state. `progress` only consumes this
specialization; quantifying over unrelated states is needed only by the scaffold-bearing
completion theorem, which must re-establish progress after persistent-pillar steps. -/
def CornerServedAt (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (σ : State) : Prop :=
  ∀ T ∈ remaining, ∀ w ∈ T, ∀ T'' ∈ remaining, T'' ≠ T →
    Gates schematic (insert w σ.built) T'' →
    ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T'' →
    ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
    ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert w σ.built) T'' →
    (SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T'' ∨
      Held Ext schematic slices remaining T'' ∨
      Frozen Ext schematic slices remaining (insert w σ.built) T'' ∨
      ¬ Gates schematic σ.built T'') →
    (∃ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
      (T'' \ insert w σ.built) h ∧ w.up.y < h) →
    ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T'' \ insert w σ.built) →
    ¬ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
      (T'' \ insert w σ.built) →
    ¬ WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
      (T'' \ insert w σ.built) (w.y + 1) →
    DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
      (windowStep W w) (T'' \ insert w σ.built)

/-- A scaffold-free state has no carried corner: the corner's standing-dependent
witness must name a support in the unchanged persistent scaffold set. -/
theorem cornerServedAt_of_scaf_empty {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {σ : State}
    (hscaf : σ.scaf = ∅) :
    CornerServedAt Ext schematic slices remaining W σ := by
  intro T hT w hw T'' hT'' hne hg hnsl hnh hnf hsusp hSD
  obtain ⟨h, ⟨b, hb, sh, hfit, hcells, hsup, hplane⟩, hhigh⟩ := hSD
  rw [hscaf] at hsup
  exact absurd hsup (Finset.notMem_empty _)

/-- **The tier supply for the de-raised standing package** — every leg of the round-65
enumeration, discharged from the tier's own level-max selection with no raise, no
corridor, and no route data: a witness at the fresh head plane rides the middle arm;
the served slice's own witnesses sit there by planes; an unsuspended bearer is bounded
by the selection (contradicting the height); a `Waiting` flip re-mints anchor-locally
(the deep variant refuted by `born_support_gated`); a suspended or born-gated migrant
lands on the anchor∧mint arm by the seal depth, the thaw band, or the gate row — and
the residue with every arm dead is the carried corner. -/
theorem cov_supply {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {σ : State} {w : Pos}
    (hgs : GateSound schematic σ)
    (hws : w ∈ schematic) (hwnb : w ∉ σ.built) (h0 : 0 ≤ w.y)
    (hlev : ∀ U ∈ remaining, ∀ p ∈ U, p.y = lvl U)
    (hT : T ∈ remaining) (hTn : T.Nonempty) (hwT : w ∈ T)
    (hgTpre : Gates schematic σ.built T)
    (hbound : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T)
    (hcorner : ∀ T'' ∈ remaining, T'' ≠ T →
      Gates schematic (insert w σ.built) T'' →
      ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T'' →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert w σ.built) T'' →
      (SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T'' ∨
        Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining (insert w σ.built) T'' ∨
        ¬ Gates schematic σ.built T'') →
      (∃ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) h ∧ w.up.y < h) →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T'' \ insert w σ.built) →
      ¬ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) →
      ¬ WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) (w.y + 1) →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
        (windowStep W w) (T'' \ insert w σ.built)) :
    ∀ T' ∈ remaining, Gates schematic (insert w σ.built) T' →
      ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T' →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T' \ insert w σ.built) →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert w σ.built) T' →
      ∀ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T' \ insert w σ.built) h →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
        (windowStep W w) (T' \ insert w σ.built) ∨ h ≤ w.y + 1 ∨
      (lvl T' ≤ w.y + 2 ∧ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T' \ insert w σ.built)) := by
  classical
  intro T' hT' hg' hnsl' hnw' hnh' hnf' h hSD
  have hlevT' := hlev T' hT'
  have hwy : w.y = lvl T := hlev T hT w hwT
  obtain ⟨b'', hb''m, sh'', hfit'', hcells'', hsup'', hpl''⟩ := hSD
  have hb''T : b'' ∈ T' := (Finset.mem_sdiff.mp hb''m).1
  have hb''y : b''.y = lvl T' := hlevT' b'' hb''T
  have hple : h ≤ lvl T' + 1 := by
    rw [hpl'']
    cases sh'' <;> simp only [standingPlane] <;> omega
  by_cases hble : h ≤ w.y + 1
  · exact Or.inr (Or.inl hble)
  push Not at hble
  have hTT : T' ≠ T := by
    rintro rfl
    omega
  have hwT' : w ∉ T' := by
    intro hmem
    have := hlevT' w hmem
    omega
  have hcornerT' : (SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T' ∨
      Held Ext schematic slices remaining T' ∨
      Frozen Ext schematic slices remaining (insert w σ.built) T' ∨
      ¬ Gates schematic σ.built T') →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T' \ insert w σ.built) →
      ¬ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T' \ insert w σ.built) →
      ¬ WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T' \ insert w σ.built) (w.y + 1) →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
        (windowStep W w) (T' \ insert w σ.built) := by
    intro hsusp hnwp hpm hwr
    exact hcorner T' hT' hTT hg' hnsl' hnh' hnf' hsusp
      ⟨h, ⟨b'', hb''m, sh'', hfit'', hcells'', hsup'', hpl''⟩,
        by simp only [Pos.up_y]; omega⟩ hnwp hpm hwr
  by_cases hgOld : Gates schematic σ.built T'
  · by_cases hsl : SealedOn σ remaining T'
    · have hdep : lvl T' ≤ lvl T + 2 := by
        obtain ⟨C, hC, hCne, hbegC, p, hp, q, hq, hgq⟩ := hsl
        by_cases hCT : C = T
        · have h1 : p.y = lvl T' := hlevT' p hp
          have h2 := hlev T hT q (hCT ▸ hq)
          rcases gateBox_y hgq with h3 | h3 <;> omega
        · exact absurd ⟨C, List.mem_filter.mpr ⟨hC, by simpa using hCT⟩, hCne,
            hbegC.mono (Finset.subset_insert _ _), p, hp, q, hq, hgq⟩ hnsl'
      by_cases hpm : PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built)
      · exact Or.inr (Or.inr ⟨by omega, hpm⟩)
      by_cases hwr : WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built) (w.y + 1)
      · exact Or.inl (Or.inl hwr)
      exact Or.inl (hcornerT' (Or.inl hsl.mono_insert) hnw' hpm hwr)
    · by_cases hH : Held Ext schematic slices remaining T'
      · have hdep : lvl T' ≤ lvl T + 2 :=
          thaw_bound_wide hlev hT hTn
            (Gates.of_box fun b' hb' q hq hgq =>
              Finset.mem_insert_of_mem (hgTpre.1 b' hb' q hq hgq))
            hT' (Or.inl hH) hnh' hnf'
        by_cases hpm : PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
            (T' \ insert w σ.built)
        · exact Or.inr (Or.inr ⟨by omega, hpm⟩)
        by_cases hwr : WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
            (T' \ insert w σ.built) (w.y + 1)
        · exact Or.inl (Or.inl hwr)
        exact Or.inl (hcornerT' (Or.inr (Or.inl hH)) hnw' hpm hwr)
      · by_cases hF : Frozen Ext schematic slices remaining σ.built T'
        · have hF' : Frozen Ext schematic slices remaining (insert w σ.built) T' :=
            hF.insert_of_notMem hwT'
          have hdep : lvl T' ≤ lvl T + 2 :=
            thaw_bound_wide hlev hT hTn
              (Gates.of_box fun b' hb' q hq hgq =>
                Finset.mem_insert_of_mem (hgTpre.1 b' hb' q hq hgq))
              hT' (Or.inr hF') hnh' hnf'
          by_cases hpm : PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
              (T' \ insert w σ.built)
          · exact Or.inr (Or.inr ⟨by omega, hpm⟩)
          by_cases hwr : WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
              (T' \ insert w σ.built) (w.y + 1)
          · exact Or.inl (Or.inl hwr)
          exact Or.inl (hcornerT' (Or.inr (Or.inr (Or.inl hF'))) hnw' hpm hwr)
        · by_cases hWt : Waiting schematic σ (T' \ σ.built)
          · -- the flip: the placement completed every dirty box — the flip fit is
            -- the mint arm, anchor-near, the deep variant refuted by the support gate
            obtain ⟨bw, hbw, shw, hfitw, cww, hcww, qw, hqw, hgbww, hqwnb⟩ := hWt
            have hfitw' : ShapeFits schematic ⟨insert w σ.built, σ.scaf, w.up⟩
                bw shw := by
              refine ⟨hfitw.hdir, ?_, ?_⟩
              · rcases hfitw.hsupp with h1 | h1 | h1
                · exact Or.inl h1
                · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h1))
                · exact Or.inr (Or.inr h1)
              · intro c hc
                have hfree := hfitw.hcells c hc
                refine ⟨?_, hfree.2⟩
                rintro (h1 | h1 | h1)
                · exact hfree.1 (Or.inl h1)
                · rcases Finset.mem_insert.mp h1 with rfl | h1
                  · exact hfree.2 hws
                  · exact hfree.1 (Or.inr (Or.inl h1))
                · exact hfree.1 (Or.inr (Or.inr h1))
            have hbwT : bw ∈ T' := (Finset.mem_sdiff.mp hbw).1
            have hbwy : bw.y = lvl T' := hlevT' bw hbwT
            have hbwnb : bw ∉ insert w σ.built := by
              intro hmem
              rcases Finset.mem_insert.mp hmem with heq | hmem
              · have := congrArg Pos.y heq
                omega
              · exact (Finset.mem_sdiff.mp hbw).2 hmem
            have hbwm' : bw ∈ T' \ insert w σ.built :=
              Finset.mem_sdiff.mpr ⟨hbwT, hbwnb⟩
            have hcleanw' : ∀ c ∈ shw.cells bw, ∀ q ∈ schematic, gateBox c q →
                q ∈ insert w σ.built := by
              intro c hc q hq hgq
              by_contra hqnb'
              exact hnw' ⟨bw, hbwm', shw, hfitw', c, hc, q, hq, hgq, hqnb'⟩
            by_cases hdeep : lvl T' ≤ w.y + 2
            · exact Or.inr (Or.inr ⟨hdeep, ⟨bw, hbwm', shw, hfitw', hcleanw',
                List.ne_nil_of_mem hcww⟩⟩)
            · exfalso
              have hqww : qw = w := by
                rcases Finset.mem_insert.mp (hcleanw' cww hcww qw hqw hgbww) with
                  h1 | h1
                · exact h1
                · exact absurd h1 hqwnb
              exact born_support_gated hgs hws hwnb h0 hfitw'.hsupp hcww
                (hqww ▸ hgbww) (by omega)
          · -- unsuspended before the placement: the selection bound contradicts
            -- the witness height
            exfalso
            have := hbound T' hT' hgOld hWt hsl hH hF
            omega
  · -- gates completed at the placement: the born migrant sits in the gate row
    have hdep : lvl T' ≤ w.y + 2 := gates_insert_level hlevT' hg' hgOld
    by_cases hpm : PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T' \ insert w σ.built)
    · exact Or.inr (Or.inr ⟨hdep, hpm⟩)
    by_cases hwr : WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T' \ insert w σ.built) (w.y + 1)
    · exact Or.inl (Or.inl hwr)
    exact Or.inl (hcornerT' (Or.inr (Or.inr (Or.inr hgOld))) hnw' hpm hwr)

/-- **Any begun slice continues.** The route runs out through the escape certificate,
in along the slice's own leave corridor at its frontier plane (open mid-fill by the
begun-slice discipline, reached by descent from any height), across the slice's open
top to a frontier support, and places the frontier cell from the lateral stance — no
porch and no mount, because the landing *is* the stance. The dispatch names the two
guard modes: at the stack's top plane every begun slice conforms at once by transport
(the multi-slice menu), and below it the maximal witness conforms by rebuild — begun
frontiers re-land by `frontier_reach`, untouched unsealed slices by their ground
stances. A completing frontier also discharges `unseals`: what was parked over this
slice re-lands at the landing plane — depth one directly, depth two as Java's pillar
class (`Waiting` on an unclean pillar, the pinned parked rider on a clean one). -/
theorem braid_frontier {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hft : σ.feet.y = atop)
    (hcov : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ GapSeeded Ext schematic slices T' →
      PillaredMint schematic σ (T' \ σ.built) → lvl T' ≤ lvl T + 1)
    (hcovS : ∀ w ∈ T, w ∉ σ.built →
      ∀ T' ∈ remaining, Gates schematic (insert w σ.built) T' →
        ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T' →
        ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built) →
        ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T' →
        ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T))
          (insert w σ.built) T' →
        ∀ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built) h →
        DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
          (windowStep W w) (T' \ insert w σ.built) ∨ h ≤ w.y + 1 ∨
        (lvl T' ≤ w.y + 2 ∧ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built)))
    -- THE CORNER; the population also admits the
    -- born-gated migrant (gates-incomplete-pre, the deepest exemption).
    (hcorner : ∀ w ∈ T, ∀ T'' ∈ remaining, T'' ≠ T →
      Gates schematic (insert w σ.built) T'' →
      ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T'' →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert w σ.built) T'' →
      (SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T'' ∨
        Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining (insert w σ.built) T'' ∨
        ¬ Gates schematic σ.built T'') →
      (∃ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) h ∧ w.up.y < h) →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T'' \ insert w σ.built) →
      ¬ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) →
      ¬ WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) (w.y + 1) →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
        (windowStep W w) (T'' \ insert w σ.built))
    (hT : T ∈ remaining) (hbegT : Begun σ T)
    (hdisp : lvl T + 1 = σ.feet.y ∨
      ((∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C ≤ lvl T) ∧
        (∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
          ¬ Waiting schematic σ (T' \ σ.built) →
          ¬ SealedOn σ remaining T' →
          ¬ Held Ext schematic slices remaining T' →
          ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T + 1))) :
    ∃ b remaining', BraidConforming Ext schematic slices remaining remaining' owed W
      (b.y + 1) σ T b := by
  classical
  -- the migrant dispatch: mint arms and window walk-reaches by cases, the residue
  -- through the corner — `DeliveredB`'s WalkReach half absorbs the window case
  have h_remint : ∀ w ∈ T, ∀ T'' ∈ remaining, T'' ≠ T →
      Gates schematic (insert w σ.built) T'' →
      ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T'' →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T'' \ insert w σ.built) →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert w σ.built) T'' →
      (SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T'' ∨
        Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining (insert w σ.built) T'') →
      ∀ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) h →
      w.up.y < h →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
        (windowStep W w) (T'' \ insert w σ.built) ∨
      PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) := by
    intro w hwX T'' hT''r hne hg hnsl hnw hnh hnf hsusp h hSD hlt
    by_cases hpm : PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built)
    · exact Or.inr hpm
    by_cases hwr : WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) (w.y + 1)
    · exact Or.inl (Or.inl hwr)
    exact Or.inl (hcorner w hwX T'' hT''r hne hg hnsl hnh hnf
      (hsusp.imp id (fun x => x.imp id Or.inl)) ⟨h, hSD, hlt⟩ hnw hpm hwr)
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hsubT : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hconnT : SliceConn T := hconnS T hTs
  have hgatesT : Gates schematic σ.built T (owed T) σ.scaf :=
    hW.gates_begun hT hbegT
  have hfle : lvl T + 1 ≤ σ.feet.y := by
    rw [hft]; exact hW.braidLe T hT hbegT
  have h0 : 0 ≤ lvl T := by
    obtain ⟨p, hp⟩ := hgoodT.nonempty
    have h1 := habove p (hsubT p hp)
    have h2 := hlev p hp
    omega
  -- the whole top of the slice is open: built cells by the begun-tops invariant
  have htopsT : ∀ p ∈ T, p.up ∉ σ.built ∧ p.up.up ∉ σ.built := by
    intro p hp
    by_cases hpb : p ∈ σ.built
    · exact hW.opensTops T hT hbegT p hp hpb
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
    hW.escape.toEscapeCert.exit_run hW.inv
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
  have htel : Step schematic (⟨σ.built, σ.scaf, e⟩ : State) (.returnManeuver q.up)
      ⟨σ.built, σ.scaf, q.up⟩ := by
    refine Step.returnManeuver ?_ ?_ ?_ ?_
    · have hq' := hlev q hqX
      change q.up.y ≤ e.y
      simp only [Pos.up_y]
      omega
    · rintro (h | h | h)
      · have := hlev q hqX
        simp only [Pos.up_y] at h
        omega
      · exact (htopsT q hqX).1 h
      · exact hwnb (hW.inv.gateSound q.up (Or.inr h) w hwschem
          ⟨w.up, Or.inr ⟨d, hd,
            by rw [hwdef]; ext <;> simp [Pos.up, Pos.side]⟩, Or.inl (Pos.up_down w).symm⟩)
    · rintro (h | h | h)
      · have := hlev q hqX
        simp only [Pos.up_y] at h
        omega
      · exact (htopsT q hqX).2 h
      · exact hwnb (hW.inv.gateSound q.up.up (Or.inr h) w hwschem
          ⟨w.up.up, Or.inr ⟨d, hd,
            by rw [hwdef]; ext <;> simp [Pos.up, Pos.side]⟩,
            Or.inr (by rw [Pos.up_down, Pos.up_down])⟩)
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
      · exact hW.inv.scafFree w h hwschem
    · rw [show (⟨σ.built, σ.scaf, q.up⟩ : State).feet.down = q from Pos.up_down q]
      exact Or.inr (Or.inl hqb)
    · rintro (h | h | h)
      · have := hlev q hqX
        simp only [Pos.up_y] at h
        omega
      · exact (htopsT q hqX).2 h
      · exact hwnb (hW.inv.gateSound q.up.up (Or.inr h) w hwschem
          ⟨w.up.up, Or.inr ⟨d, hd,
            by rw [hwdef]; ext <;> simp [Pos.up, Pos.side]⟩,
            Or.inr (by rw [Pos.up_down, Pos.up_down])⟩)
    · exact fun r hr hgr => hgatesT.1 w hwX r hr hgr
  set σ' : State := ⟨insert w σ.built, σ.scaf, w.up⟩ with hσ'def
  have hrun : WalkRun Ext schematic (Inv schematic) σ
      (es₁ ++ [.returnManeuver q.up, .placeBlock w]) σ' :=
    hrun₁.append (.cons hIe htel (.walk hwalk) (.cons hI1 hplace trivial (.nil (hI1.step hplace))))
  have hbl : blocky (es₁ ++ [.returnManeuver q.up, .placeBlock w]) :=
    blocky_append hbl₁
      (blocky_cons (fun _ _ => by simp) (blocky_cons (fun _ _ => by simp) blocky_nil))
  have hroute : PlacedRun Ext schematic σ w :=
    ⟨es₁ ++ [.returnManeuver q.up, .placeBlock w], σ', hrun, rfl, rfl, rfl, hbl⟩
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
  -- the pre-certificate's gap-seeded conjunct, the delivered transport at the anchor
  -- case, and the anchor-pinned dispatches the fresh certificates consume
  obtain ⟨-, -, -, -, -, -, hm2₀, -⟩ := hW.escape
  have hlevAll : ∀ U ∈ remaining, ∀ p ∈ U, p.y = lvl U :=
    fun U hU => (hgood U (hW.rsub U hU)).lvl_lev
  have hDtrans : lvl T + 1 = σ.feet.y → ∀ T' ∈ remaining,
      DeliveredB Ext schematic σ atop W (T' \ σ.built) →
      DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w) (T' \ σ.built) := by
    intro hfeq T' hT'r hD
    have hwy : w.y = lvl T := hlev w hwX
    have hfq := hft
    rw [← hft] at hD
    rcases hD with hR | hC | hM
    · left
      refine WalkReach.mono (σ := σ) (σ' := σ') (L := w.y)
        (Finset.subset_insert _ _)
        (fun p hp => hp) hbSub' (fun p hp hnp => absurd hp hnp) ?_ ?_ hR
      · omega
      · omega
    · right; left
      rw [show w.y + 1 = σ.feet.y by omega]
      refine ContB.mono_level (σ := σ) (σ' := σ') ?_ (Finset.subset_insert _ _)
        rfl ?_ hC
      · intro p hp
        rcases Finset.mem_insert.mp hp with rfl | hp
        · exact Or.inr ⟨hwschem, by omega⟩
        · exact Or.inl hp
      · intro q' hq'
        have := hW.Wlev q' hq'
        exact Finset.mem_insert_of_mem (Finset.mem_filter.mpr ⟨hq', by omega⟩)
    · right; right
      rw [show w.y + 1 = σ.feet.y by omega]
      have hwT' : w ∉ T' := by
        intro hmem
        have := hM.1 w (Finset.mem_sdiff.mpr ⟨hmem, hwnb⟩)
        omega
      have hmt : MintTouch Ext schematic σ' σ.feet.y (T' \ insert w σ.built) :=
        hM.mono_insert hwschem (by omega) hwT'
      rwa [sdiff_insert_of_notMem hwT'] at hmt
  have hgsCov : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      GapSeeded Ext schematic slices T' →
      PillaredMint schematic σ (T' \ σ.built) →
      DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w) (T' \ σ.built) ∨
        lvl T' ≤ w.y + 2 := by
    intro T' hT'r hg hnw hnsl hnh hnf hgs' hpp
    have hwy : w.y = lvl T := hlev w hwX
    by_cases hTT : T' = T
    · exact Or.inr (by subst hTT; omega)
    · rcases hdisp with hfeq | ⟨-, hmaxU⟩
      · rcases hm2₀ T' hT'r hg hnsl hnw hnh hnf hgs' hpp with hDel | hb
        · exact Or.inl (hDtrans hfeq T' hT'r hDel)
        · exact Or.inr (by have hfq := hft; omega)
      · exact Or.inr (by have := hmaxU T' hT'r hTT hg hnw hnsl hnh hnf; omega)
  have hesc' : ResidentCert Ext schematic slices remaining (windowStep W w) (w.y + 1)
      (w.y + 2) σ' := by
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
    have hmintC : ∀ T' ∈ remaining, Gates schematic (insert w σ.built) T' →
        ¬ SealedOn σ' remaining T' →
        ¬ Waiting schematic σ' (T' \ insert w σ.built) →
        ¬ Held Ext schematic slices remaining T' →
        ¬ Frozen Ext schematic slices remaining (insert w σ.built) T' →
        ¬ GapSeeded Ext schematic slices T' →
        PillaredMint schematic σ' (T' \ insert w σ.built) →
        DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w)
          (T' \ insert w σ.built) ∨ lvl T' ≤ w.y + 1 :=
      block_resident_dispatch (Q := fun U => ¬ GapSeeded Ext schematic slices U)
        (B := w.y + 1) hW.inv.gateSound hwschem hwnb
        (fun h => hW.inv.scafFree w h hwschem) (habove w hwschem) (le_refl _)
        (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
        (fun U hU => (hgood U (hW.rsub U hU)).closed)
        hW.begunGates mem_windowStep_self
        (by rw [show w.y + 1 = lvl T + 1 by omega]; exact hescw)
        (fun U hU hg hnw hnsl hnh hnf hngs' hpp => Or.inr (by
          rw [show w.y + 1 = lvl T + 1 by omega]
          exact hcov U hU hg hnw hnsl hnh hnf hngs' hpp))
    have hgsC : ∀ T' ∈ remaining, Gates schematic (insert w σ.built) T' →
        ¬ SealedOn σ' remaining T' →
        ¬ Waiting schematic σ' (T' \ insert w σ.built) →
        ¬ Held Ext schematic slices remaining T' →
        ¬ Frozen Ext schematic slices remaining (insert w σ.built) T' →
        GapSeeded Ext schematic slices T' →
        PillaredMint schematic σ' (T' \ insert w σ.built) →
        DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w)
          (T' \ insert w σ.built) ∨ lvl T' ≤ w.y + 2 :=
      block_resident_dispatch (Q := fun U => GapSeeded Ext schematic slices U)
        (B := w.y + 2) hW.inv.gateSound hwschem hwnb
        (fun h => hW.inv.scafFree w h hwschem) (habove w hwschem) (by omega)
        (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
        (fun U hU => (hgood U (hW.rsub U hU)).closed)
        hW.begunGates mem_windowStep_self
        (by rw [show w.y + 1 = lvl T + 1 by omega]; exact hescw)
        hgsCov
    have hEwup : Escape Ext σ' (w.up : Pos).y (w.up : Pos).col := by
      rw [Pos.up_col, show (w.up : Pos).y = lvl T + 1 by simp only [Pos.up_y]; omega]
      exact hescw
    refine ⟨w.up, Climb.refl, le_refl _, by simp only [Pos.up_y]; omega,
      ?_, ?_, ?_, hEwup⟩
    · rintro T' hT'r hg' hnsl' hnw' hnh' hnf' ⟨hpl, hSD⟩
      rcases hcovS w hwX hwnb T' hT'r hg' (fun hsl => hnsl' hsl.of_filter) hnw'
          (fun hH => hnh' hH.of_filter) (fun hF => hnf' hF.of_filter) hpl hSD with
        hDel | hb | ⟨hbnd, hPM⟩
      · exact Or.inl hDel
      · exact Or.inr (Or.inl ⟨hpl, hSD, by simp only [Pos.up_y]; omega⟩)
      · exact Or.inr (Or.inr ⟨by omega, hPM⟩)
    · intro T' hT'r hg' hnsl' hnwR hnh' hnf' hngs hpil
      exact (hmintC T' hT'r hg' hnsl' hnwR hnh' hnf' hngs hpil).imp id
        (fun hb => Or.inl (by simp only [Pos.up_y]; omega))
    · intro T' hT'r hg' hnsl' hnwR hnh' hnf' hngs hpil
      exact (hgsC T' hT'r hg' hnsl' hnwR hnh' hnf' hngs hpil).imp id
        (fun hb => by omega)
  -- the ledger and the window bookkeeping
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
  have hbraid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C ≤ w.y := by
    intro C hC hne hbeg
    rcases hdisp with hfeq | ⟨hmaxB, -⟩
    · have h1 := hW.braidLe C hC hbeg
      have hfq := hft
      omega
    · have := hmaxB C hC hne hbeg
      omega
  -- the guard: transport at the stack's top plane, the ground rebuild below it
  have hguard : ∀ T' ∈ remaining, T' ≠ T →
      Gates schematic σ.built T' (owed T') σ.scaf →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ (σ.scaf.Nonempty ∧ ∃ h, StandingDep schematic σ (T' \ σ.built) h) →
      DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w) (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hnsl' hnh' hnf' hnp'
    rcases hdisp with hfeq | ⟨hmaxB, hmaxU⟩
    · have hdel := hW.deliv_pure hT' hg'
      rw [← hft] at hdel
      rcases hdel with hD | hWt' | hS | hH | hP
      · rcases hD with hR | hC | hM
        · left
          refine WalkReach.mono (σ := σ) (σ' := σ') (L := w.y)
            (Finset.subset_insert _ _)
            (fun p hp => hp) hbSub' (fun p hp hnp => absurd hp hnp) ?_ ?_ hR
          · omega
          · omega
        · right; left
          rw [show w.y + 1 = σ.feet.y by omega]
          refine ContB.mono_level (σ := σ) (σ' := σ') ?_ (Finset.subset_insert _ _)
            rfl ?_ hC
          · intro p hp
            rcases Finset.mem_insert.mp hp with rfl | hp
            · exact Or.inr ⟨hwschem, by omega⟩
            · exact Or.inl hp
          · intro q' hq'
            have := hW.Wlev q' hq'
            have hfq := hft
            exact Finset.mem_insert_of_mem (Finset.mem_filter.mpr ⟨hq', by omega⟩)
        · right; right
          have hfq := hft
          have hwyT : w.y = lvl T := hlev w hwX
          rw [show w.y + 1 = σ.feet.y by omega]
          have hwT' : w ∉ T' := by
            intro hmem
            have := hM.1 w (Finset.mem_sdiff.mpr ⟨hmem, hwnb⟩)
            omega
          have hmt : MintTouch Ext schematic σ' σ.feet.y (T' \ insert w σ.built) :=
            hM.mono_insert hwschem (by omega) hwT'
          rwa [sdiff_insert_of_notMem hwT'] at hmt
      · exact absurd hWt' hnw'
      · exact absurd hS hnsl'
      · rcases hH.1 with h | h
        · exact absurd h hnh'
        · exact absurd h hnf'
      · exact absurd hP hnp'
    · left
      by_cases hbegT' : Begun σ T'
      · -- another begun slice: its frontier re-lands at the maximal frontier plane
        obtain ⟨q₀, hq₀T', hq₀nb⟩ := hW.pend T' hT'
        have hq₀nb' : q₀ ∉ insert w σ.built := by
          intro h
          rcases Finset.mem_insert.mp h with rfl | h
          · exact (Finset.disjoint_left.mp
              (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hwX) hq₀T'
          · exact hq₀nb h
        have hfr := frontier_reach (schematic := schematic) (σ := σ')
          (hconnS T' (hW.rsub T' hT'))
          ((hgood T' (hW.rsub T' hT')).lvl_lev)
          (hbegT'.mono (Finset.subset_insert _ _)) hq₀T' hq₀nb'
        rw [show T' \ (σ' : State).built = T' \ σ.built from sdiff_insert_of_notMem
          (Finset.disjoint_left.mp
            (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hwX)] at hfr
        refine hfr.le ?_
        have := hmaxB T' hT' hne' hbegT'
        omega
      · -- untouched: the ground stance under the landing, by maximality
        have hservT' : Serviceable schematic σ (T' \ σ.built) := by
          rcases hW.deliv_pure hT' hg' with hD | hWt' | hS | hH | hP
          · rcases hD with hR | hC | hM
            · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
              exact ⟨b', hb', sh', hfit', hclean'⟩
            · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
              exact ⟨b', hb', sh', hfit', hclean'⟩
            · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
              exact ⟨b', hb', sh', hfit', hclean'⟩
          · exact absurd hWt' hnw'
          · exact absurd hS hnsl'
          · rcases hH.1 with h | h
            · exact absurd h hnh'
            · exact absurd h hnf'
          · exact StandingDep.serviceable hP.2
        obtain ⟨b₀, hb₀, sh₀, hfit₀, hclean₀⟩ := hservT'
        obtain ⟨hb₀T', hb₀nb⟩ := Finset.mem_sdiff.mp hb₀
        have hT'un : ∀ p ∈ T', p ∉ σ.built := fun p hp h => hbegT' ⟨p, hp, h⟩
        have hg₀ : (sh₀.support b₀).y < b₀.y := by
          rcases hfit₀.ground_or_scaf_lateral habove hW.builtSub hb₀T'
              (hgood T' (hW.rsub T' hT')).sub hT'un
              (hgood T' (hW.rsub T' hT')).closed with hg | hsc
          · exact hg
          · exact absurd ⟨⟨_, hsc.1⟩, _, b₀, hb₀, sh₀, hfit₀, hsc.2, hsc.1, rfl⟩ hnp'
        have hfit' : ShapeFits schematic σ' b₀ sh₀ := by
          refine ⟨hfit₀.hdir, ?_, ?_⟩
          · rcases hfit₀.hsupp with h | h | h
            · exact Or.inl h
            · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
            · exact Or.inr (Or.inr h)
          · intro c hc
            have hfree := hfit₀.hcells c hc
            refine ⟨?_, hfree.2⟩
            rintro (h | h | h)
            · exact hfree.1 (Or.inl h)
            · exact hfree.2 (hbSub' h)
            · exact hfree.1 (Or.inr (Or.inr h))
        refine ⟨b₀, hb₀, sh₀, hfit',
          fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean₀ c hc q hq hgq), ?_⟩
        rw [approachY_eq_of_ground hg₀]
        have h1 := (hgood T' (hW.rsub T' hT')).lvl_lev b₀ hb₀T'
        have h2 := hmaxU T' hT' hne' (Gates.toPlain hg') hnw' hnsl' hnh' hnf'
        omega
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
  · -- the slice stays open: nothing unsuspends, the wake and the unseal are vacuous
    refine ⟨w, remaining, hT, hwX, hwnb, hgatesT, heligT, Or.inl ⟨hfin, rfl⟩,
      hsep' remaining (fun U hU => hU) (fun U hU _ => hU), hbraid,
      fun hnb => absurd hbegT hnb, hnfT, Or.inr hroute, le_refl _,
      hguard, hcont, ?_, ?_, hesc'⟩
    · intro T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' _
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
    · -- a seal outlives an open continuation: every begun blocker stays begun
      intro T' hT' hne' hSeal hSeal' hg' hnw'
      exfalso
      obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
      exact hSeal' ⟨C, hC, hCne, hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩
  · -- the slice completes: what the completion wakes is re-delivered on the ground
    have hTfull : ∀ q ∈ T, q ∈ insert w σ.built := by
      intro q hq
      by_contra hqb
      exact hfin ⟨q, Finset.mem_sdiff.mpr ⟨hq, hqb⟩⟩
    -- the erased set of the completing slice's leave rank stays unbuilt post-landing
    have hEw : ∀ pe ∈ erasedUpTo Ext schematic slices (lvl T + 1) dX,
        pe ∉ σ'.built := by
      intro pe hpe hpeb
      rcases Finset.mem_insert.mp hpeb with rfl | hpeb
      · obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hpe
        have hSX : S' ≠ T := by
          rintro rfl
          obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
          have := hlev q₂ hq₂
          omega
        exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hwX
      · exact hEpre pe hpe hpeb
    -- the completing slice's fresh corridor, at branch scope for every dispatch below
    have hesc0w : Escape Ext σ' (lvl T + 1) c := hfl.escape (by omega) hbSub' hEw hext
    have hescq₀w : Escape Ext σ' (lvl T + 1) q₀.col :=
      .step hesc0w (by rw [hq₀c]; exact hadj) (hopen' q₀ hq₀X)
    have hescwp : Escape Ext σ' (lvl T + 1) w.col :=
      escape_along_top hopen' (hconnT q₀ hq₀X w hwX) hescq₀w
    -- the feet-bounded mint dispatch (the residency legs, closed from the state)
    have hmintA : ∀ T'' ∈ remaining, Gates schematic (insert w σ.built) T'' →
        ¬ SealedOn σ' remaining T'' →
        ¬ Waiting schematic σ' (T'' \ insert w σ.built) →
        ¬ Held Ext schematic slices remaining T'' →
        ¬ Frozen Ext schematic slices remaining (insert w σ.built) T'' →
        ¬ GapSeeded Ext schematic slices T'' →
        PillaredMint schematic σ' (T'' \ insert w σ.built) →
        DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w)
          (T'' \ insert w σ.built) ∨ lvl T'' ≤ w.y + 1 :=
      fun T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil =>
        block_resident_dispatch (Q := fun U => ¬ GapSeeded Ext schematic slices U)
          (B := w.y + 1) hW.inv.gateSound hwschem hwnb
          (fun h => hW.inv.scafFree w h hwschem) (habove w hwschem) (le_refl _)
          (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
          (fun U hU => (hgood U (hW.rsub U hU)).closed)
          hW.begunGates mem_windowStep_self
          (by rw [show w.y + 1 = lvl T + 1 by omega]; exact hescwp)
          (fun U hU hg2 hnw2 hnsl2 hnh2 hnf2 hngs2 hpp2 => Or.inr (by
            rw [show w.y + 1 = lvl T + 1 by omega]
            exact hcov U hU hg2 hnw2 hnsl2 hnh2 hnf2 hngs2 hpp2))
          T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil
    have hgsCP : ∀ T'' ∈ remaining, Gates schematic (insert w σ.built) T'' →
        ¬ SealedOn σ' remaining T'' →
        ¬ Waiting schematic σ' (T'' \ insert w σ.built) →
        ¬ Held Ext schematic slices remaining T'' →
        ¬ Frozen Ext schematic slices remaining (insert w σ.built) T'' →
        GapSeeded Ext schematic slices T'' →
        PillaredMint schematic σ' (T'' \ insert w σ.built) →
        DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w)
          (T'' \ insert w σ.built) ∨ lvl T'' ≤ w.y + 2 :=
      block_resident_dispatch (Q := fun U => GapSeeded Ext schematic slices U)
        (B := w.y + 2) hW.inv.gateSound hwschem hwnb
        (fun h => hW.inv.scafFree w h hwschem) (habove w hwschem) (by omega)
        (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
        (fun U hU => (hgood U (hW.rsub U hU)).closed)
        hW.begunGates mem_windowStep_self
        (by rw [show w.y + 1 = lvl T + 1 by omega]; exact hescwp)
        hgsCov
    -- the thaw dispatch's statics: the completing slice's gates ride the insert
    have hTn : T.Nonempty := ⟨bA, hbAT⟩
    have hgTpost : Gates schematic (insert w σ.built) T :=
      Gates.of_box fun b' hb' q hq hgq => Finset.mem_insert_of_mem (hgatesT.1 b' hb' q hq hgq)
    -- the filtered certificate: the exit is the fresh perch, or the mount the caller
    -- raises over what this completion unseals
    have hescF : ResidentCert Ext schematic slices (remaining.filter (· ≠ T))
        (windowStep W w) (w.y + 1) (w.y + 2) σ' := by
      have hEm₀ : Escape Ext σ' (w.up : Pos).y (w.up : Pos).col := by
        rw [Pos.up_col, show (w.up : Pos).y = lvl T + 1 by simp only [Pos.up_y]; omega]
        exact hescwp
      have hstandA : ∀ T'' ∈ remaining, Gates schematic (insert w σ.built) T'' →
          ¬ SealedOn σ' remaining T'' →
          ¬ Waiting schematic σ' (T'' \ insert w σ.built) →
          ¬ Held Ext schematic slices remaining T'' →
          ¬ Frozen Ext schematic slices remaining (insert w σ.built) T'' →
          ∀ h, StandingDep schematic σ' (T'' \ insert w σ.built) h →
          DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w)
            (T'' \ insert w σ.built) ∨ h ≤ (w.up : Pos).y ∨
          (lvl T'' ≤ w.y + 1 + 1 ∧ PillaredMint schematic σ'
            (T'' \ insert w σ.built)) := by
        intro T'' hm hg hnsl hnw hnh hnf hpl hSD
        rcases hcovS w hwX hwnb T'' hm hg (fun hsl => hnsl hsl.of_filter) hnw
            (fun hH => hnh hH.of_filter) (fun hF => hnf hF.of_filter) hpl hSD with
          hDel | hb | ⟨hbnd, hPM⟩
        · exact Or.inl hDel
        · exact Or.inr (Or.inl (by simp only [Pos.up_y]; omega))
        · exact Or.inr (Or.inr ⟨by omega, hPM⟩)
      exact ResidentCert.filter_completion_raised
        (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev) hT hTn hgTpost
        (by have := hlev w hwX; omega) (by rw [hσ'def]; simp [Pos.up_y])
        Climb.refl (le_refl _)
        (by rw [hσ'def]; simp only [Pos.up_y]; omega) hEm₀ hstandA
        (fun T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil =>
          (hmintA T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil).imp id
            (fun hb => by
              change lvl T'' ≤ (w.up : Pos).y
              simp only [Pos.up_y]
              omega))
        (fun T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil =>
          (hgsCP T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil).imp id
            (fun hb => by omega))
        (h_remint w hwX)
    -- the unseal: a slice parked over this completion re-lands at the landing plane.
    -- The witness gate cell IS the delivering shape's support (`Planner.diagonalPillar`,
    -- whose support must be a block of the just-completed slice): an own-column witness
    -- lands directly (depth one, plane equality) or as the gap pillar class (depth two);
    -- a plus-side witness whose top cell is schematic is a slice-mate by closure and
    -- reduces to the own column; a genuinely free side column is Java's one- or two-tall
    -- diagonal pillar — `diag1` a `WalkReach` at the plane, `diag2` the pinned parked
    -- rider — with `Waiting` on a dirty box and the `Pillared` suspension over a
    -- standing scaffold cell
    have hunseal : ∀ T' ∈ remaining, T' ≠ T → SealedOn σ remaining T' →
        ¬ SealedOn σ' (remaining.filter (· ≠ T)) T' →
        Gates schematic (insert w σ.built) T' (owed T') σ.scaf →
        ¬ Waiting schematic σ' (T' \ insert w σ.built) →
        ¬ ((σ' : State).scaf.Nonempty ∧
          Pillared schematic σ' (T' \ insert w σ.built)) →
        DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w) (T' \ σ.built) := by
      intro T' hT' hne' hSeal hSeal' hg' hnw' hnp'
      obtain ⟨C, hC, hCne, hbegC, p, hp, q, hq, hgq⟩ := hSeal
      have hCT : C = T := by
        by_contra hCT
        exact hSeal' ⟨C, List.mem_filter.mpr ⟨hC, by simpa using hCT⟩, hCne,
          hbegC.mono (Finset.subset_insert _ _), p, hp, q, hq, hgq⟩
      rw [hCT] at hq
      -- a sealed slice is untouched: begun would violate the gate discipline
      have hT'nb : ¬ Begun σ T' := fun hbegT' =>
        hW.javaGatesInv T' (hW.rsub T' hT') hbegT' T hT (fun h => hne' h.symm)
          p hp q hq hgq
      have hT'un : ∀ x ∈ T', x ∉ σ.built := fun x hx hxb => hT'nb ⟨x, hx, hxb⟩
      have hwT' : w ∉ T' :=
        Finset.disjoint_left.mp (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hwX
      have hT'un' : ∀ x ∈ T', x ∉ insert w σ.built := by
        intro x hx h
        rcases Finset.mem_insert.mp h with rfl | h
        · exact hwT' hx
        · exact hT'un x hx h
      have hgoodT' := hgood T' (hW.rsub T' hT')
      have hwy := hlev w hwX
      -- the own-column serve, factored: reused verbatim by a schematic side column,
      -- whose top cell is a slice-mate by closure
      have hown : ∀ b' ∈ T', q = b'.down ∨ q = b'.down.down →
          DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w) (T' \ σ.built) := by
        intro b' hb' hqd
        rcases hqd with hqd | hqd
        · -- depth one: the direct stance on the completed blocker, plane equality
          left
          have hqT : b'.down ∈ T := hqd ▸ hq
          refine ⟨b', Finset.mem_sdiff.mpr ⟨hb', hT'un b' hb'⟩, .direct,
            ⟨trivial, Or.inr (Or.inl (hTfull b'.down hqT)),
              fun c hc => by simp [Shape.cells] at hc⟩,
            fun c hc => by simp [Shape.cells] at hc, ?_⟩
          rw [show approachY .direct b' = b'.y from rfl]
          have h1 := hlev b'.down hqT
          simp only [Pos.down_y] at h1
          omega
        · -- depth two: Java's pillar class
          have hqT : b'.down.down ∈ T := hqd ▸ hq
          by_cases hpd : b'.down ∈ schematic
          · -- a schematic middle cell is provably unbuilt — the blocker's open top —
            -- so the gated premise is contradictory
            exfalso
            have hpdb : b'.down ∈ insert w σ.built :=
              hg'.1 b' hb' b'.down hpd (gateBox_down b')
            have hpdb' : b'.down ∈ σ.built := by
              rcases Finset.mem_insert.mp hpdb with heq | h
              · exfalso
                have h1 := hlev b'.down.down hqT
                refine absurd heq (Pos.ne_of_y ?_)
                simp only [Pos.down_y] at h1 ⊢
                omega
              · exact h
            have hpddb : b'.down.down ∈ σ.built :=
              hW.inv.gateSound b'.down (Or.inl hpdb') b'.down.down
                (hsubT b'.down.down hqT) (gateBox_down b'.down)
            have h2 := hW.opensTops T hT hbegT b'.down.down hqT hpddb
            exact h2.1 (by rw [Pos.down_up]; exact hpdb')
          · -- a free middle cell: the gap pillar onto the completed blocker
            by_cases hsol : b'.down ∈ σ.scaf
            · -- a standing pillar: the pillar tier's suspension, excluded here by the
              -- unseal's scaffold-work premise
              exact absurd ⟨⟨b'.down, hsol⟩, b',
                Finset.mem_sdiff.mpr ⟨hb', hT'un' b' hb'⟩,
                .direct, ⟨trivial, Or.inr (Or.inr hsol),
                  fun cc hcc => by simp [Shape.cells] at hcc⟩,
                fun cc hcc => by simp [Shape.cells] at hcc, Or.inr hsol⟩ hnp'
            have hfree : freeCell schematic σ' b'.down := by
              refine ⟨?_, hpd⟩
              rintro (h | h | h)
              · have h1 := hlev b'.down.down hqT
                simp only [Pos.down_y] at h1 h
                omega
              · exact hpd (hbSub' h)
              · exact hsol h
            have hfits : ShapeFits schematic σ' b' .gap := by
              refine ⟨trivial, Or.inr (Or.inl (hTfull b'.down.down hqT)), ?_⟩
              intro c hc
              simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
              subst hc
              exact hfree
            by_cases hcl : ∀ q' ∈ schematic, gateBox b'.down q' → q' ∈ insert w σ.built
            · -- clean pillar: the parked rider, pinned at the landing plane, its
              -- corridor the completed blocker's fresh leave corridor
              right; left
              have hescsup : Escape Ext σ' (lvl T + 1) (b'.down.down).col :=
                escape_along_top hopen' (hconnT q₀ hq₀X b'.down.down hqT) hescq₀w
              refine ⟨b', Finset.mem_sdiff.mpr ⟨hb', hT'un b' hb'⟩, .gap, hfits, ?_,
                Or.inr (Or.inr (Or.inl ?_)), ?_⟩
              · intro c hc
                simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
                subst hc
                exact hcl
              · rw [show Shape.gap.support b' = b'.down.down from rfl]
                have h1 := hlev b'.down.down hqT
                omega
              · rw [show Shape.gap.support b' = b'.down.down from rfl,
                  show w.y + 1 = lvl T + 1 by omega]
                exact hescsup
            · -- unclean pillar: the parked slice is Waiting at the landing
              exfalso
              push Not at hcl
              obtain ⟨q', hq', hgq', hq'nb⟩ := hcl
              exact hnw' ⟨b', Finset.mem_sdiff.mpr ⟨hb', hT'un' b' hb'⟩, .gap, hfits,
                b'.down, by simp [Shape.cells], q', hq', hgq', hq'nb⟩
      obtain ⟨c₁, hcp, hqd⟩ := hgq
      rcases hcp with heq | ⟨d, hd, heq⟩
      · exact hown p hp (heq ▸ hqd)
      · rw [heq] at hqd
        by_cases hm₂s : p.side d ∈ schematic
        · exact hown (p.side d)
            (hgoodT'.closed p hp (p.side d) hm₂s (Pos.side_y p d) ⟨d, hd, rfl⟩) hqd
        · -- a non-schematic side column: Java's diagonal pillar, footed on the witness
          rcases hqd with hqd | hqd
          · -- one tall: `diag1`, approach exactly the landing plane
            subst hqd
            by_cases hm₂sol : p.side d ∈ σ.scaf
            · -- a standing cell beside the block: the lateral standing pin
              exact absurd ⟨⟨p.side d, hm₂sol⟩, p,
                Finset.mem_sdiff.mpr ⟨hp, hT'un' p hp⟩,
                .lateral d, ⟨hd, Or.inr (Or.inr hm₂sol),
                  fun cc hcc => by simp [Shape.cells] at hcc⟩,
                fun cc hcc => by simp [Shape.cells] at hcc, Or.inr hm₂sol⟩ hnp'
            have hfree₂ : freeCell schematic σ' (p.side d) := by
              refine ⟨?_, hm₂s⟩
              rintro (h | h | h)
              · have h0 := habove p (hgoodT'.sub p hp)
                simp only [Pos.side_y] at h
                omega
              · exact hm₂s (hbSub' h)
              · exact hm₂sol h
            have hfits : ShapeFits schematic σ' p (.diag1 d) := by
              refine ⟨hd, Or.inr (Or.inl (hTfull _ hq)), ?_⟩
              intro c hc
              simp only [Shape.cells, List.mem_singleton] at hc
              subst hc
              exact hfree₂
            by_cases hcl : ∀ q' ∈ schematic, gateBox (p.side d) q' →
                q' ∈ insert w σ.built
            · left
              refine ⟨p, Finset.mem_sdiff.mpr ⟨hp, hT'un p hp⟩, .diag1 d, hfits, ?_, ?_⟩
              · intro c hc
                simp only [Shape.cells, List.mem_singleton] at hc
                subst hc
                exact hcl
              · rw [show approachY (.diag1 d) p = p.y from rfl]
                have h1 := hlev _ hq
                simp only [Pos.down_y, Pos.side_y] at h1
                omega
            · exfalso
              push Not at hcl
              obtain ⟨q', hq', hgq', hq'nb⟩ := hcl
              exact hnw' ⟨p, Finset.mem_sdiff.mpr ⟨hp, hT'un' p hp⟩, .diag1 d, hfits,
                p.side d, by simp [Shape.cells], q', hq', hgq', hq'nb⟩
          · -- two tall: `diag2`, the pinned parked rider on the witness support
            subst hqd
            by_cases hm₂sol : p.side d ∈ σ.scaf
            · exact absurd ⟨⟨p.side d, hm₂sol⟩, p,
                Finset.mem_sdiff.mpr ⟨hp, hT'un' p hp⟩,
                .lateral d, ⟨hd, Or.inr (Or.inr hm₂sol),
                  fun cc hcc => by simp [Shape.cells] at hcc⟩,
                fun cc hcc => by simp [Shape.cells] at hcc, Or.inr hm₂sol⟩ hnp'
            have hfree₂ : freeCell schematic σ' (p.side d) := by
              refine ⟨?_, hm₂s⟩
              rintro (h | h | h)
              · have h0 := habove p (hgoodT'.sub p hp)
                simp only [Pos.side_y] at h
                omega
              · exact hm₂s (hbSub' h)
              · exact hm₂sol h
            by_cases hm₁s : (p.side d).down ∈ schematic
            · -- a schematic middle cell: built by the post-gates, yet the blocker's
              -- open top forbids a built cell directly over its witness
              exfalso
              have hm₁b : (p.side d).down ∈ insert w σ.built :=
                hg'.1 p hp (p.side d).down hm₁s ⟨p.side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩
              have hm₁b' : (p.side d).down ∈ σ.built := by
                rcases Finset.mem_insert.mp hm₁b with heq | h
                · exfalso
                  have h1 := hlev _ hq
                  refine absurd heq (Pos.ne_of_y ?_)
                  simp only [Pos.down_y, Pos.side_y] at h1 ⊢
                  omega
                · exact h
              have hqb : (p.side d).down.down ∈ σ.built :=
                hW.inv.gateSound (p.side d).down (Or.inl hm₁b') (p.side d).down.down
                  (hsubT _ hq) (gateBox_down (p.side d).down)
              have h2 := hW.opensTops T hT hbegT (p.side d).down.down hq hqb
              exact h2.1 (by rw [Pos.down_up]; exact hm₁b')
            · by_cases hm₁sol : (p.side d).down ∈ σ.scaf
              · -- a standing scaffold at the middle cell: no cell-free shape pins it,
                -- so it rides the pillar tier's `Pillared` suspension — the widened
                -- exemption's whole purpose (see the field note); a dirty top cell is
                -- `Waiting` instead
                have hfits : ShapeFits schematic σ' p (.diag1 d) := by
                  refine ⟨hd, Or.inr (Or.inr hm₁sol), ?_⟩
                  intro c hc
                  simp only [Shape.cells, List.mem_singleton] at hc
                  subst hc
                  exact hfree₂
                by_cases hcl : ∀ q' ∈ schematic, gateBox (p.side d) q' →
                    q' ∈ insert w σ.built
                · exact absurd ⟨⟨(p.side d).down, hm₁sol⟩, p,
                    Finset.mem_sdiff.mpr ⟨hp, hT'un' p hp⟩,
                    .diag1 d, hfits,
                    (fun c hc => by
                      simp only [Shape.cells, List.mem_singleton] at hc
                      subst hc
                      exact hcl),
                    Or.inl (by simp [Shape.cells])⟩ hnp'
                · exfalso
                  push Not at hcl
                  obtain ⟨q', hq', hgq', hq'nb⟩ := hcl
                  exact hnw' ⟨p, Finset.mem_sdiff.mpr ⟨hp, hT'un' p hp⟩,
                    .diag1 d, hfits,
                    p.side d, by simp [Shape.cells], q', hq', hgq', hq'nb⟩
              · -- both pillar cells free: the two-tall diagonal pillar
                have hfree₁ : freeCell schematic σ' (p.side d).down := by
                  refine ⟨?_, hm₁s⟩
                  rintro (h | h | h)
                  · have h1 := hlev _ hq
                    simp only [Pos.down_y, Pos.side_y] at h1 h
                    omega
                  · exact hm₁s (hbSub' h)
                  · exact hm₁sol h
                have hfits : ShapeFits schematic σ' p (.diag2 d) := by
                  refine ⟨hd, Or.inr (Or.inl (hTfull _ hq)), ?_⟩
                  intro c hc
                  simp only [Shape.cells, List.mem_cons, List.not_mem_nil,
                    or_false] at hc
                  rcases hc with rfl | rfl
                  · exact hfree₁
                  · exact hfree₂
                by_cases hcl : ∀ c ∈ (Shape.diag2 d).cells p, ∀ q' ∈ schematic,
                    gateBox c q' → q' ∈ insert w σ.built
                · -- clean pillar: the parked rider, pinned at the landing plane, its
                  -- corridor the completed blocker's fresh leave corridor at the
                  -- witness support's own column
                  right; left
                  have hescsup : Escape Ext σ' (lvl T + 1) ((p.side d).down.down).col :=
                    escape_along_top hopen' (hconnT q₀ hq₀X (p.side d).down.down hq)
                      hescq₀w
                  refine ⟨p, Finset.mem_sdiff.mpr ⟨hp, hT'un p hp⟩, .diag2 d, hfits,
                    hcl, Or.inr (Or.inr (Or.inl ?_)), ?_⟩
                  · rw [show (Shape.diag2 d).support p = (p.side d).down.down from rfl]
                    have h1 := hlev _ hq
                    omega
                  · rw [show (Shape.diag2 d).support p = (p.side d).down.down from rfl,
                      show w.y + 1 = lvl T + 1 by omega]
                    exact hescsup
                · -- unclean pillar: the parked slice is Waiting at the landing
                  exfalso
                  push Not at hcl
                  obtain ⟨c₀, hc₀, q', hq', hgq', hq'nb⟩ := hcl
                  exact hnw' ⟨p, Finset.mem_sdiff.mpr ⟨hp, hT'un' p hp⟩,
                    .diag2 d, hfits, c₀, hc₀, q', hq', hgq', hq'nb⟩
    refine ⟨w, remaining.filter (· ≠ T), hT, hwX, hwnb, hgatesT, heligT,
      Or.inr ⟨Finset.not_nonempty_iff_eq_empty.mp hfin, rfl⟩,
      hsep' _ (fun U hU => (List.mem_filter.mp hU).1)
        (fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩),
      hbraid, fun hnb => absurd hbegT hnb, hnfT, Or.inr hroute, le_refl _, hguard, hcont, ?_,
      hunseal, hescF⟩
    intro T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' hnp'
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
      rcases hW.deliv T' hT' (Gates.toPlain hg') with hD | hWt' | hS | hH | hP
      · rcases hD with hR | hC | hM
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact absurd hS hnsl'
      · exact hH.2
      · exact absurd ⟨hP.1, exempt_mono_key (by omega) hP.2⟩ hnp'
    have harm1 : lvl T' ≤ w.y + 1 →
        DeliveredB Ext schematic σ' (w.y + 1) (windowStep W w) (T' \ σ.built) := by
      intro hle
      obtain ⟨b₀, hb₀, sh₀, hfit₀, hclean₀⟩ := hservT'
      obtain ⟨hb₀T', hb₀nb⟩ := Finset.mem_sdiff.mp hb₀
      have hg₀ : (sh₀.support b₀).y < b₀.y := by
        rcases hfit₀.ground_or_scaf_lateral habove hW.builtSub hb₀T'
            hgoodT'.sub hT'un hgoodT'.closed with hg | hsc
        · exact hg
        · exact absurd ⟨⟨_, hsc.1⟩, Or.inl ⟨_, b₀, hb₀, sh₀, hfit₀, hsc.2, hsc.1, rfl⟩⟩ hnp'
      left
      refine ⟨b₀, hb₀, sh₀, ?fit, ?clean, ?app⟩
      case fit =>
        refine ⟨hfit₀.hdir, ?_, ?_⟩
        · rcases hfit₀.hsupp with h | h | h
          · exact Or.inl h
          · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
          · exact Or.inr (Or.inr h)
        · intro c hc
          have hfree := hfit₀.hcells c hc
          refine ⟨?_, hfree.2⟩
          rintro (h | h | h)
          · exact hfree.1 (Or.inl h)
          · exact hfree.2 (hbSub' h)
          · exact hfree.1 (Or.inr (Or.inr h))
      case clean =>
        exact fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean₀ c hc q hq hgq)
      case app =>
        rw [approachY_eq_of_ground hg₀]
        have := hgoodT'.lvl_lev b₀ hb₀T'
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
        · -- the gap-seeded wake: the ring sits two above its completing drain and
          -- re-lands as the parked rider — the seed shape pinned at the landing
          -- plane, its corridor the head-band flood of the ring's own rank
          have hdangerT' : DangerHold Ext schematic slices remaining T' := by
            refine ⟨U, hT, r, dch, ?_, ?_, ?_, hrd⟩
            · rw [show lvl T' - 1 = y by omega]
              exact hr
            · intro q₂ hq₂
              have := hUlev q₂ hq₂
              omega
            · rw [show lvl T' - 1 = y by omega]
              exact hlr
          have hseed : GapSeeded Ext schematic slices T' := by
            rcases ReserveUntouched.reserved hW.sep T' hT' hdangerT' with
              ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed
            · exact absurd (hg'.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩) hsnb
            · exact hseed
          obtain ⟨r₀, hp₀, x, hxT', c, hplusc, hflood₀, hcdn, hcddn⟩ := hseed
          -- the ranks align by uniqueness: the ring's head band is the drain's
          -- leave band, so the head-band flood clears the drain's own erasure
          rw [show lvl T' - 1 = y by omega] at hp₀ hflood₀
          have hr₀ := HasPeel.unique hp₀ hr
          rw [show y = lvl U + 1 by omega] at hlr
          have hdch := HasLeaveRank.unique hlr hdX
          have hescw : Escape Ext σ' (lvl U + 1) c.col := by
            have hfl' := hflood₀.mono (erasedUpTo_mono (show r₀ + 1 ≤ dX by omega))
            rw [show y = lvl U + 1 by omega] at hfl'
            exact hfl'.escape (by omega) hbSub' hEw hext
          have hwy : w.y = lvl U := hlev w hwX
          right; left
          exact gap_seed_endgame_serve habove hW.builtSub
            (habove w (hsubT w hwX)) (hsubT w hwX) hgoodT' hxT' hplusc hcdn hcddn
            (by omega) (Gates.toPlain hg') hnw' hnp' hT'un
            (by rw [show w.y + 1 = lvl U + 1 by omega]; exact hescw)
    · -- thawed: the completing slice was the ring's last foreign drain
      obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hFr
      have hU₀X : U₀ = T := by
        by_contra hU₀X
        refine hnf' ⟨R, ?_, hRT', ⟨U₀, List.mem_filter.mpr ⟨hU₀r, by simpa using hU₀X⟩,
          hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
        · have hRX : R ≠ T := by
            rintro rfl
            obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
            exact hsnb (hgatesT.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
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
stance. The dispatch hypothesis names the two proven modes: an entry at the stack's
top plane (the guard moves by plane- and window-transport), or an entry above every
begun slice (the guard is rebuilt — begun frontiers by `frontier_reach`, untouched
slices on the ground). `hnoseal` is the entry seal's other half, discharged by the
witness selection: a blocked entrant's begun blocker serves first. -/
theorem braid_entry {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hft : σ.feet.y = atop)
    (hcov : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ GapSeeded Ext schematic slices T' →
      PillaredMint schematic σ (T' \ σ.built) → lvl T' ≤ lvl T + 1)
    (hcovS : ∀ w ∈ T, w ∉ σ.built →
      ∀ T' ∈ remaining, Gates schematic (insert w σ.built) T' →
        ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T' →
        ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built) →
        ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T' →
        ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T))
          (insert w σ.built) T' →
        ∀ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built) h →
        DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
          (windowStep W w) (T' \ insert w σ.built) ∨ h ≤ w.y + 1 ∨
        (lvl T' ≤ w.y + 2 ∧ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built)))
    -- THE CORNER; the population also admits the
    -- born-gated migrant (gates-incomplete-pre, the deepest exemption).
    (hcorner : ∀ w ∈ T, ∀ T'' ∈ remaining, T'' ≠ T →
      Gates schematic (insert w σ.built) T'' →
      ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T'' →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert w σ.built) T'' →
      (SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T'' ∨
        Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining (insert w σ.built) T'' ∨
        ¬ Gates schematic σ.built T'') →
      (∃ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) h ∧ w.up.y < h) →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T'' \ insert w σ.built) →
      ¬ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) →
      ¬ WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) (w.y + 1) →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
        (windowStep W w) (T'' \ insert w σ.built))
    (hT : T ∈ remaining)
    (hTun : ∀ p ∈ T, p ∉ σ.built)
    (hgT : Gates schematic σ.built T (owed T) σ.scaf)
    (hnwT : ¬ Waiting schematic σ (T \ σ.built))
    (hnhT : ¬ Held Ext schematic slices remaining T)
    (hnfT : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hmlow : σ.scaf.Nonempty → PillaredMint schematic σ (T \ σ.built) →
      lvl T ≤ atop ∨ DeliveredB Ext schematic σ atop W (T \ σ.built))
    (hnoseal : ∀ C ∈ remaining, C ≠ T → Begun σ C →
      ∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q)
    (hdisp : (lvl T + 1 = σ.feet.y ∧
        ∀ R ∈ remaining, DangerHold Ext schematic slices remaining R →
          (∃ bR ∈ R, ∃ cP, inPlus bR cP ∧ cP.down ∈ schematic ∧ cP.down ∉ σ.built ∧
            ∃ E ∈ remaining, cP.down ∈ E ∧ ¬ Begun σ E ∧ E ≠ T) ∨
          GapSeeded Ext schematic slices R) ∨
      ((∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T) ∧
        ∀ T' ∈ remaining, Gates schematic σ.built T' →
          ¬ Waiting schematic σ (T' \ σ.built) →
          ¬ SealedOn σ remaining T' →
          ¬ Held Ext schematic slices remaining T' →
          ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T)) :
    ∃ b remaining', BraidConforming Ext schematic slices remaining remaining' owed W
      (b.y + 1) σ T b := by
  classical
  -- the migrant dispatch: mint arms and window walk-reaches by cases, the residue
  -- through the corner — `DeliveredB`'s WalkReach half absorbs the window case
  have h_remint : ∀ w ∈ T, ∀ T'' ∈ remaining, T'' ≠ T →
      Gates schematic (insert w σ.built) T'' →
      ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T'' →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T'' \ insert w σ.built) →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert w σ.built) T'' →
      (SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T'' ∨
        Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining (insert w σ.built) T'') →
      ∀ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) h →
      w.up.y < h →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
        (windowStep W w) (T'' \ insert w σ.built) ∨
      PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) := by
    intro w hwX T'' hT''r hne hg hnsl hnw hnh hnf hsusp h hSD hlt
    by_cases hpm : PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built)
    · exact Or.inr hpm
    by_cases hwr : WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) (w.y + 1)
    · exact Or.inl (Or.inl hwr)
    exact Or.inl (hcorner w hwX T'' hT''r hne hg hnsl hnh hnf
      (hsusp.imp id (fun x => x.imp id Or.inl)) ⟨h, hSD, hlt⟩ hnw hpm hwr)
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
    rcases hdisp with ⟨-, h⟩ | ⟨hbelow, -⟩
    · exact h
    · intro R hRr hd
      rcases hW.sep R hRr hd with
        ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun⟩ | hs
      · by_cases hET : E = T
        · have hsT : cP.down ∈ T := hET ▸ hsE
          have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
          have h2 := hTlev cP.down hsT
          by_cases hout : ∃ bR' ∈ R, ∃ cP', inPlus bR' cP' ∧ cP'.down ∈ schematic ∧
              cP'.down ∉ σ.built ∧ cP'.down ∉ T
          · obtain ⟨bR', hbR', cP', hplus', hcs', hsnb', hnT⟩ := hout
            obtain ⟨E', hE', hsE'⟩ := hW.cover cP'.down hcs' hsnb'
            have hE'T : E' ≠ T := fun h => hnT (h ▸ hsE')
            have hE'un : ¬ Begun σ E' := by
              intro hbeg
              have h1 := hbelow E' hE' hE'T hbeg
              have hsy' := reserved_below hbR' (hgood R (hW.rsub R hRr)).lvl_lev hplus'
              have h3 := (hgood E' (hW.rsub E' hE')).lvl_lev cP'.down hsE'
              omega
            exact Or.inl ⟨bR', hbR', cP', hplus', hcs', hsnb', E', hE', hsE',
              hE'un, hE'T⟩
          · by_cases hseed : GapSeeded Ext schematic slices R
            · exact Or.inr hseed
            · exfalso
              push Not at hout
              obtain ⟨U₀, hU₀r, hdrU₀⟩ := hd
              obtain ⟨rr, dd, hp1, hU₀lev, hp3, hp4⟩ := hdrU₀
              have hU₀T : U₀ ≠ T := by
                rintro rfl
                have := hU₀lev cP.down hsT
                omega
              have hRT : R ≠ T := by
                rintro rfl
                omega
              exact hnfT ⟨R, hRr, hRT, ⟨U₀, hU₀r, hU₀T, rr, dd, hp1, hU₀lev, hp3, hp4⟩,
                ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT⟩, hout, hseed⟩
        · exact Or.inl ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun, hET⟩
      · exact Or.inr hs
  -- the entry block and the run placing it, from the slice's own delivery arm
  obtain ⟨b, hbT, hbnb, hroute⟩ :
      ∃ b, b ∈ T ∧ b ∉ σ.built ∧ PlacedRun Ext schematic σ b := by
    obtain ⟨e, hclimbE, hfe, -, hresjS, -, -, hescE⟩ := hW.escape
    -- the standing service: a fully-minted pillar's dependent lands from the
    -- certificate's own exit, in along the slice's own rank corridor at the plane
    have hserveStand : ∀ w ∈ T, w ∉ σ.built → ∀ sh, ShapeFits schematic σ w sh →
        sh.cells w = [] → sh.support w ∈ σ.scaf → standingPlane sh w ≤ e.y →
        PlacedRun Ext schematic σ w := by
      intro w hwT hwnb sh hfit hcells0 hsup hey
      have hwy : w.y = lvl T := hTlev w hwT
      have hsky : ∀ p, skyBox w p → ¬ σ.solid p :=
        hW.inv.openSky habove w (hTsub w hwT) hwnb
      have htopsT : ∀ p ∈ T, p.up ∉ σ.built ∧ p.up.up ∉ σ.built :=
        fun p hp => tops_air_of_unbuilt hW.inv (hTsub p hp) (hTun p hp)
      have hopenT1 : ∀ p ∈ T, openCol σ (lvl T + 1) p.col := by
        intro p hp
        refine ⟨by omega, ?_, ?_⟩
        · rw [colPos_up_of_lev (hTlev p hp)]
          exact (htopsT p hp).1
        · rw [colPos_upup_of_lev (hTlev p hp)]
          exact (htopsT p hp).2
      have hEs : Escape Ext σ (standingPlane sh w) (sh.support w).col := by
        cases sh with
        | direct =>
          -- the peel corridor at the slice's own plane, along the open slice
          have hle : lvl T - 1 + 1 = lvl T := by omega
          have hopenT0 : ∀ p ∈ T, openCol σ (lvl T) p.col := by
            intro p hp
            refine ⟨by omega, ?_, ?_⟩
            · rw [colPos_self_of_lev (hTlev p hp)]
              exact hTun p hp
            · rw [colPos_up_of_lev (hTlev p hp)]
              exact (htopsT p hp).1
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
          have h1 : Escape Ext σ (lvl T) w.col := by
            rw [← hle] at hescT hopenT0 ⊢
            exact escape_along_top hopenT0 (hconnT qT hqT w hwT) hescT
          change Escape Ext σ w.y w.down.col
          rw [Pos.down_col, hwy]
          exact h1
        | lateral d =>
          -- the leave corridor one plane up, stepped onto the side column
          obtain ⟨dL, hdL⟩ := hrkL T hTs
          obtain ⟨cL, cL', hflL, hadjL, q₀L, hq₀L, hq₀cL⟩ := hdL.1
          have hEL : ∀ p ∈ erasedUpTo Ext schematic slices (lvl T + 1) dL,
              p ∉ σ.built := by
            intro p hp hpb
            obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hp
            have hSX : S' ≠ T := by
              rintro rfl
              exact hTun p hpS' hpb
            have hch : Charges Ext schematic slices (lvl T + 1) T dL :=
              Or.inr ⟨fun q₂ hq₂ => by have := hTlev q₂ hq₂; omega, hdL⟩
            have := hW.psound S' hS's ⟨p, hpS', hpb⟩ (lvl T + 1) p' hpeel' T hT
              (fun h => hSX h.symm) dL hch
            omega
          have hesc0L : Escape Ext σ (lvl T + 1) cL :=
            hflL.escape (by omega) hW.builtSub hEL hext
          have hescq₀L : Escape Ext σ (lvl T + 1) q₀L.col :=
            .step hesc0L (by rw [hq₀cL]; exact hadjL) (hopenT1 q₀L hq₀L)
          have h1 : Escape Ext σ (lvl T + 1) w.col :=
            escape_along_top hopenT1 (hconnT q₀L hq₀L w hwT) hescq₀L
          have hsdy : (w.side d).y = lvl T := by
            simp only [Pos.side_y]
            omega
          have h2 : Escape Ext σ (lvl T + 1) (w.side d).col := by
            refine .step h1 (colAdj_side w hfit.hdir) ⟨by omega, ?_, ?_⟩
            · rw [colPos_up_of_lev hsdy]
              exact fun h => hsky _ (skyBox_side_up w hfit.hdir) (Or.inr (Or.inl h))
            · rw [colPos_upup_of_lev hsdy]
              exact fun h => hsky _ (skyBox_side_upUp w hfit.hdir) (Or.inr (Or.inl h))
          change Escape Ext σ (w.y + 1) (w.side d).col
          rw [hwy]
          exact h2
        | gap => simp [Shape.cells] at hcells0
        | diag1 d => simp [Shape.cells] at hcells0
        | diag2 d => simp [Shape.cells] at hcells0
      obtain ⟨es, hrun, hbl⟩ := standing_landing hW.inv (hTsub w hwT) hwnb
        (habove w (hTsub w hwT)) hfit hcells0 hsup hsky
        (fun q hq hgq => hgT.1 w hwT q hq hgq) hclimbE hey hescE hEs
      exact ⟨es, ⟨insert w σ.built, σ.scaf, w.up⟩, hrun, rfl, rfl, rfl, hbl⟩
    -- the delivered arms: ground shapes and riders as before; the lateral-over-
    -- scaffold witness is a standing dependent, landed on its pillar
    have hserveDel : DeliveredB Ext schematic σ atop W (T \ σ.built) →
        ∃ b, b ∈ T ∧ b ∉ σ.built ∧ PlacedRun Ext schematic σ b := by
      intro hdel
      rw [← hft] at hdel
      rcases hdel with hR | hC | hM
      · -- reachable: the full return maneuver, then the per-shape entry
        obtain ⟨b, hb, sh, hfit, hclean, happ⟩ := hR
        obtain ⟨hbT, hbnb⟩ := Finset.mem_sdiff.mp hb
        by_cases hlat : ∃ d, sh = Shape.lateral d
        · obtain ⟨d, rfl⟩ := hlat
          have hsup : (Shape.lateral d).support b ∈ σ.scaf := by
            rcases hfit.ground_or_scaf_lateral habove hW.builtSub hbT
              hTsub hTun hgoodT.closed with hg | hsc
            · exact absurd hg (by simp only [Shape.support, Pos.side_y]; omega)
            · exact hsc.1
          refine ⟨b, hbT, hbnb, hserveStand b hbT hbnb _ hfit (by simp [Shape.cells])
            hsup ?_⟩
          have happ' : b.y + 1 ≤ σ.feet.y := by
            simpa only [approachY] using happ
          change b.y + 1 ≤ e.y
          omega
        have hground : (sh.support b).y < b.y := by
          cases sh with
          | lateral d => exact absurd ⟨d, rfl⟩ hlat
          | direct => simp only [Shape.support, Pos.down_y]; omega
          | gap => simp only [Shape.support, Pos.down_y]; omega
          | diag1 d => simp only [Shape.support, Pos.down_y, Pos.side_y]; omega
          | diag2 d => simp only [Shape.support, Pos.down_y, Pos.side_y]; omega
        have happ' : b.y ≤ σ.feet.y := by
          rw [approachY_eq_of_ground hground] at happ
          exact happ
        have hby : b.y = lvl T := hTlev b hbT
        obtain ⟨es₁, e, hrun₁, hbl₁, hfe, hesc⟩ :=
          hW.escape.toEscapeCert.exit_run hW.inv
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
        have hmountw : Maneuver Ext (⟨σ.built, σ.scaf, e⟩ : State) e ((sh.support b).up) :=
          mount hIe habove hfit_e hbT hTsub hTlev hTun hground hadjn
            ((he_eq ▸ hwout).trans hwin)
        have hairb : ¬ (⟨σ.built, σ.scaf, e⟩ : State).solid b := by
          rintro (h | h | h)
          · have := habove b (hTsub b hbT)
            omega
          · exact hbnb h
          · exact hW.inv.scafFree b h (hTsub b hbT)
        obtain ⟨es₂, σ₂, hrun₂, hb₂, hf₂, hs₂, hbl₂, es₀, hes, hnone⟩ :=
          hfit_e.placeEntryBlock habove (hTsub b hbT) hairb
            (fun r hr hgr => hgT.1 b hbT r hr hgr) hclean hIe
            (by change (sh.support b).y < e.y
                omega)
        have hW₂ : WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, e⟩ es₂ σ₂ :=
          hes ▸ WalkRun.of_head_walk (hes ▸ hrun₂) hmountw hnone
        exact ⟨b, hbT, hbnb, es₁ ++ es₂, σ₂, hrun₁.append hW₂,
          hb₂, hf₂, hs₂, blocky_append hbl₁ hbl₂⟩
      · -- a window rider: its carried corridor lands on the entry stance itself
        obtain ⟨b, hb, sh, hfit, hclean, hsuppW, hescS⟩ := hC
        obtain ⟨hbT, hbnb⟩ := Finset.mem_sdiff.mp hb
        have hdisp2 : (sh.support b).y + 1 = σ.feet.y ∨
            (ScafPin Ext σ σ.feet.y (sh.support b) ∧ sh.cells b = []) := by
          rcases hsuppW with h1 | ⟨x, hx, dS, hdS, heq⟩ | hpin | hsp
          · exact Or.inl ((hW.Wlev _ h1).trans hft.symm)
          · refine Or.inl ?_
            rw [heq, Pos.side_y]
            exact (hW.Wlev x hx).trans hft.symm
          · exact Or.inl hpin
          · exact Or.inr hsp
        rcases hdisp2 with hsy | ⟨hsp, hcells0⟩
        case inr =>
          -- the standing pillar: exit, walk the pin's own corridor, one ascending
          -- climb onto the scaffold, and place from that stance
          obtain ⟨hsy0, hsc, hsd, nb, hnb, hnby, hadjnb, hu1, hu2, hu3, hescnb⟩ := hsp
          have hst : sh.support b = b.down ∨ ∃ d ∈ dirs, sh.support b = b.side d := by
            cases sh with
            | direct => exact Or.inl rfl
            | lateral d => exact Or.inr ⟨d, hfit.hdir, rfl⟩
            | gap => simp [Shape.cells] at hcells0
            | diag1 d => simp [Shape.cells] at hcells0
            | diag2 d => simp [Shape.cells] at hcells0
          obtain ⟨es₁, e, hrun₁, hbl₁, hfe, hesc⟩ := hW.escape.toEscapeCert.exit_run hW.inv
          have hIe : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
            ⟨hW.inv.gateSound, hW.inv.scafFree⟩
          have hescnb_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) σ.feet.y nb.col :=
            Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescnb
          have hesc_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) e.y e.col :=
            Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc
          obtain ⟨c₀, hc₀, hwout⟩ := hesc_e.walk_out
          have he_eq : colPos e.col e.y = e := rfl
          have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₀ e.y)
              (colPos nb.col σ.feet.y) :=
            hescnb_e.walk_in hc₀ hfe
          have hnb_eq : colPos nb.col σ.feet.y = nb.up := by
            rw [← hnby]
            exact colPos_up_of_lev rfl
          have hwalk : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) e nb.up :=
            (he_eq ▸ hwout).trans (hnb_eq ▸ hwin)
          have hairb : ¬ (⟨σ.built, σ.scaf, e⟩ : State).solid b := by
            rintro (h | h | h)
            · have := habove b (hTsub b hbT)
              omega
            · exact hbnb h
            · exact hW.inv.scafFree b h (hTsub b hbT)
          obtain ⟨hrun₂, hbl₂⟩ := scafpin_entry (σ := ⟨σ.built, σ.scaf, e⟩) hIe hsy0 hsc
            hst (hTsub b hbT) hairb
            (fun p hp => hIe.openSky habove b (hTsub b hbT) hbnb p hp)
            (fun r hr hgr => hgT.1 b hbT r hr hgr) hnb hnby hadjnb hu1 hu2 hu3
            (by change nb.up.y ≤ e.y; simp only [Pos.up_y]; omega)
            (.walk hwalk)
          exact ⟨b, hbT, hbnb,
            es₁ ++ [.returnManeuver nb.up, .climb (sh.support b).up, .placeBlock b],
            ⟨insert b σ.built, σ.scaf, b.up⟩, hrun₁.append hrun₂, rfl, rfl, rfl,
            blocky_append hbl₁ hbl₂⟩
        obtain ⟨es₁, e, hrun₁, hbl₁, hfe, hesc⟩ :=
          hW.escape.toEscapeCert.exit_run hW.inv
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
          · exact hW.inv.scafFree b h (hTsub b hbT)
        have hfit_e : ShapeFits schematic (⟨σ.built, σ.scaf, e⟩ : State) b sh :=
          ⟨hfit.hdir, hfit.hsupp, hfit.hcells⟩
        obtain ⟨es₂, σ₂, hrun₂, hb₂, hf₂, hs₂, hbl₂, es₀, hes, hnone⟩ :=
          hfit_e.placeEntryBlock habove (hTsub b hbT) hairb
            (fun r hr hgr => hgT.1 b hbT r hr hgr) hclean hIe
            (by change (sh.support b).y < e.y
                omega)
        have hW₂ : WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, e⟩ es₂ σ₂ :=
          hes ▸ WalkRun.of_head_walk (hes ▸ hrun₂) (.walk hwalk) hnone
        exact ⟨b, hbT, hbnb, es₁ ++ es₂, σ₂, hrun₁.append hW₂,
          hb₂, hf₂, hs₂, blocky_append hbl₁ hbl₂⟩
      · -- the mint-touch arm: the carried corridor walks in at the fit plane, one
        -- step onto the fit's bottom cell — the per-shape entry stance — and the
        -- transient-pillar entry places the block over it
        obtain ⟨hMlev, b, hb, sh, hfit, hclean, c₀, rest, hcells, hc₀y, ct, hEc,
          hadjc⟩ := hM
        obtain ⟨hbT, hbnb⟩ := Finset.mem_sdiff.mp hb
        have hc₀mem : c₀ ∈ sh.cells b := by rw [hcells]; exact List.mem_cons_self
        have hkey : (sh.support b).up = c₀ ∧ c₀.up ∉ σ.built := by
          cases sh with
          | direct => simp [Shape.cells] at hcells
          | lateral d => simp [Shape.cells] at hcells
          | gap =>
            simp only [Shape.cells, List.cons.injEq] at hcells
            obtain ⟨rfl, -⟩ := hcells
            exact ⟨Pos.down_up b.down, by rw [Pos.down_up]; exact hbnb⟩
          | diag1 d =>
            simp only [Shape.cells, List.cons.injEq] at hcells
            obtain ⟨rfl, -⟩ := hcells
            have hby' : b.y = σ.feet.y + 1 :=
              hMlev b (Finset.mem_sdiff.mpr ⟨hbT, hbnb⟩)
            simp only [Pos.side_y] at hc₀y
            omega
          | diag2 d =>
            simp only [Shape.cells, List.cons.injEq] at hcells
            obtain ⟨rfl, -⟩ := hcells
            refine ⟨Pos.down_up ((b.side d).down), ?_⟩
            rw [Pos.down_up]
            exact fun hm => (hfit.hcells (b.side d) (by simp [Shape.cells])).1
              (Or.inr (Or.inl hm))
        obtain ⟨hsup_eq, hc₀up⟩ := hkey
        have h0f : 0 ≤ σ.feet.y := hEc.openCol.1
        obtain ⟨es₁, e, hrun₁, hbl₁, hfe, hesc⟩ :=
          hW.escape.toEscapeCert.exit_run hW.inv
        have hIe : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
          ⟨hW.inv.gateSound, hW.inv.scafFree⟩
        have hesc_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) e.y e.col :=
          Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hesc
        have hEc_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) σ.feet.y ct :=
          Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hEc
        obtain ⟨c₁, hc₁, hwout⟩ := hesc_e.walk_out
        have he_eq : colPos e.col e.y = e := rfl
        have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₁ e.y)
            (colPos ct σ.feet.y) :=
          hEc_e.walk_in hc₁ hfe
        have hc₀eq : colPos c₀.col σ.feet.y = c₀ := by rw [← hc₀y]
        have hopen₀ : openCol (⟨σ.built, σ.scaf, e⟩ : State) σ.feet.y c₀.col := by
          refine ⟨h0f, ?_, ?_⟩
          · rw [hc₀eq]
            exact fun hm => (hfit.hcells c₀ hc₀mem).1 (Or.inr (Or.inl hm))
          · rw [colPos_up_of_lev hc₀y]
            exact hc₀up
        have hadjc' : colAdj (colPos ct σ.feet.y).col c₀.col := hadjc
        have hwalk : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) e ((sh.support b).up) := by
          rw [hsup_eq]
          refine Walk.step ((he_eq ▸ hwout).trans hwin) hadjc' hc₀y ?_
          rw [hc₀y]
          exact hopen₀
        have hairb : ¬ (⟨σ.built, σ.scaf, e⟩ : State).solid b := by
          rintro (h | h | h)
          · have := habove b (hTsub b hbT)
            omega
          · exact hbnb h
          · exact hW.inv.scafFree b h (hTsub b hbT)
        have hfit_e : ShapeFits schematic (⟨σ.built, σ.scaf, e⟩ : State) b sh :=
          ⟨hfit.hdir, hfit.hsupp, hfit.hcells⟩
        obtain ⟨es₂, σ₂, hrun₂, hb₂, hf₂, hs₂, hbl₂, es₀, hes, hnone⟩ :=
          hfit_e.placeEntryBlock habove (hTsub b hbT) hairb
            (fun r hr hgr => hgT.1 b hbT r hr hgr) hclean hIe
            (by change (sh.support b).y < e.y
                have h1 : (sh.support b).up.y = c₀.y := by rw [hsup_eq]
                simp only [Pos.up_y] at h1
                omega)
        have hW₂ : WalkRun Ext schematic (Inv schematic) ⟨σ.built, σ.scaf, e⟩ es₂ σ₂ :=
          hes ▸ WalkRun.of_head_walk (hes ▸ hrun₂) (.walk hwalk) hnone
        exact ⟨b, hbT, hbnb, es₁ ++ es₂, σ₂, hrun₁.append hW₂,
          hb₂, hf₂, hs₂, blocky_append hbl₁ hbl₂⟩
    rcases hW.deliv T hT (Gates.toPlain hgT) with hD | hWt | hS | hH | hP
    · exact hserveDel hD
    · exact absurd hWt hnwT
    · exact absurd hS (not_sealedOn_iff.mpr hnoseal)
    · rcases hH.1 with h | h
      · exact absurd h hnhT
      · exact absurd h hnfT
    · -- the scaffold suspension: a mint witness IS a walk-reach witness — the walk-in
      -- runs the slice's own peel-band corridor (live from its own outstanding reach
      -- charge, no wake needed) and the per-shape entry jump-places the transient
      -- seed; standing dependents land on their pillar from the certificate's coverage
      obtain ⟨w, hw, sh, hfit, hclean, hdisj2⟩ := exempt_pillared hP.2
      have hne' : σ.scaf.Nonempty := hP.1
      by_cases hcells0 : sh.cells w = []
      · have hsup : sh.support w ∈ σ.scaf := by
          rcases hdisj2 with hcne | hsup
          · exact absurd hcells0 hcne
          · exact hsup
        obtain ⟨hwT, hwnb⟩ := Finset.mem_sdiff.mp hw
        rcases hresjS T hT (Gates.toPlain hgT) (not_sealedOn_iff.mpr hnoseal)
            hnwT hnhT hnfT
            ⟨standingPlane sh w, w, hw, sh, hfit, hcells0, hsup, rfl⟩ with
          hdel2 | ⟨h', hSD', hle'⟩ | ⟨hanch, hguard⟩
        · exact hserveDel hdel2
        · -- the exit disjunct names its own served witness
          obtain ⟨w', hw', sh', hfit', hcells0', hsup', rfl⟩ := hSD'
          obtain ⟨hw'T, hw'nb⟩ := Finset.mem_sdiff.mp hw'
          exact ⟨w', hw'T, hw'nb,
            hserveStand w' hw'T hw'nb sh' hfit' hcells0' hsup' hle'⟩
        · -- the re-mintability guard: the slice re-enters the mint world and the
          -- WalkReach pipeline serves the mint witness
          · obtain ⟨w', hw', sh', hfit', hclean', hcne'⟩ := hguard
            rcases hmlow hne' ⟨w', hw', sh', hfit', hclean', hcne'⟩ with hb | hdelm
            · exact hserveDel (relocked_low_delivered hTlev hb
                ⟨w', hw', sh', hfit', hclean', hcne'⟩)
            · exact hserveDel hdelm
      · rcases hmlow hne' ⟨w, hw, sh, hfit, hclean, hcells0⟩ with hb | hdelm
        · exact hserveDel (relocked_low_delivered hTlev hb
            ⟨w, hw, sh, hfit, hclean, hcells0⟩)
        · exact hserveDel hdelm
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
  have hmintA : ∀ T'' ∈ remaining, Gates schematic (insert b σ.built) T'' →
      ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State) remaining T'' →
      ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T'' \ insert b σ.built) →
      ¬ Held Ext schematic slices remaining T'' →
      ¬ Frozen Ext schematic slices remaining (insert b σ.built) T'' →
      ¬ GapSeeded Ext schematic slices T'' →
      PillaredMint schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T'' \ insert b σ.built) →
      DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
        (windowStep W b) (T'' \ insert b σ.built) ∨ lvl T'' ≤ b.y + 1 :=
    block_resident_dispatch (Q := fun U => ¬ GapSeeded Ext schematic slices U)
      (B := b.y + 1) hW.inv.gateSound (hTsub b hbT) (hTun b hbT)
      (fun h => hW.inv.scafFree b h (hTsub b hbT)) (habove b (hTsub b hbT)) (le_refl _)
      (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
      (fun U hU => (hgood U (hW.rsub U hU)).closed)
      hW.begunGates mem_windowStep_self
      (by rw [show b.y + 1 = lvl T + 1 by rw [hTlev b hbT]]; exact hescw)
      (fun U hU hg hnw hnsl hnh hnf hngs' hpp => Or.inr (by
        rw [show b.y + 1 = lvl T + 1 by rw [hTlev b hbT]]
        exact hcov U hU hg hnw hnsl hnh hnf hngs' hpp))
  -- the pre-certificate's gap-seeded conjunct, the delivered transport at the open
  -- level, and the anchor-pinned dispatches the fresh certificates consume
  obtain ⟨-, -, -, -, -, -, hm2₀, -⟩ := hW.escape
  have hlevAll : ∀ U ∈ remaining, ∀ p ∈ U, p.y = lvl U :=
    fun U hU => (hgood U (hW.rsub U hU)).lvl_lev
  have hDtrans : lvl T + 1 = σ.feet.y → ∀ T' ∈ remaining,
      DeliveredB Ext schematic σ atop W (T' \ σ.built) →
      DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
        (windowStep W b) (T' \ σ.built) := by
    intro hfeq T' hT'r hD
    have hwy : b.y = lvl T := hTlev b hbT
    have hfq := hft
    rw [← hft] at hD
    rcases hD with hR | hC | hM
    · left
      refine WalkReach.mono (σ := σ) (σ' := (⟨insert b σ.built, σ.scaf, b.up⟩ : State)) (L := b.y)
        (Finset.subset_insert _ _)
        (fun p hp => hp) hbSub' (fun p hp hnp => absurd hp hnp) ?_ ?_ hR
      · omega
      · omega
    · right; left
      rw [show b.y + 1 = σ.feet.y by omega]
      refine ContB.mono_level (σ := σ) (σ' := (⟨insert b σ.built, σ.scaf, b.up⟩ : State)) ?_
        (Finset.subset_insert _ _) rfl ?_ hC
      · intro p hp
        rcases Finset.mem_insert.mp hp with heq | hp
        · exact Or.inr ⟨by rw [heq]; exact hTsub b hbT, by rw [heq]; omega⟩
        · exact Or.inl hp
      · intro q' hq'
        have := hW.Wlev q' hq'
        exact Finset.mem_insert_of_mem (Finset.mem_filter.mpr ⟨hq', by omega⟩)
    · right; right
      rw [show b.y + 1 = σ.feet.y by omega]
      have hbT' : b ∉ T' := by
        intro hmem
        have := hM.1 b (Finset.mem_sdiff.mpr ⟨hmem, hbnb⟩)
        omega
      have hmt : MintTouch Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          σ.feet.y (T' \ insert b σ.built) :=
        hM.mono_insert (hTsub b hbT) (by omega) hbT'
      rwa [sdiff_insert_of_notMem hbT'] at hmt
  have hgsCov : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      GapSeeded Ext schematic slices T' →
      PillaredMint schematic σ (T' \ σ.built) →
      DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
        (windowStep W b) (T' \ σ.built) ∨ lvl T' ≤ b.y + 2 := by
    intro T' hT'r hg hnw hnsl hnh hnf hgs' hpp
    have hwy : b.y = lvl T := hTlev b hbT
    by_cases hTT : T' = T
    · exact Or.inr (by subst hTT; omega)
    · rcases hdisp with ⟨hsame, -⟩ | ⟨-, hmaxU⟩
      · rcases hm2₀ T' hT'r hg hnsl hnw hnh hnf hgs' hpp with hDel | hb'
        · exact Or.inl (hDtrans hsame T' hT'r hDel)
        · exact Or.inr (by have hfq := hft; omega)
      · exact Or.inr (by have := hmaxU T' hT'r hg hnw hnsl hnh hnf; omega)
  have hgsC : ∀ T'' ∈ remaining, Gates schematic (insert b σ.built) T'' →
      ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State) remaining T'' →
      ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T'' \ insert b σ.built) →
      ¬ Held Ext schematic slices remaining T'' →
      ¬ Frozen Ext schematic slices remaining (insert b σ.built) T'' →
      GapSeeded Ext schematic slices T'' →
      PillaredMint schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T'' \ insert b σ.built) →
      DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
        (windowStep W b) (T'' \ insert b σ.built) ∨ lvl T'' ≤ b.y + 2 :=
    block_resident_dispatch (Q := fun U => GapSeeded Ext schematic slices U)
      (B := b.y + 2) hW.inv.gateSound (hTsub b hbT) (hTun b hbT)
      (fun h => hW.inv.scafFree b h (hTsub b hbT)) (habove b (hTsub b hbT)) (by omega)
      (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
      (fun U hU => (hgood U (hW.rsub U hU)).closed)
      hW.begunGates mem_windowStep_self
      (by rw [show b.y + 1 = lvl T + 1 by rw [hTlev b hbT]]; exact hescw)
      hgsCov
  have hesc' : ResidentCert Ext schematic slices remaining (windowStep W b) (b.y + 1)
      (b.y + 2) ⟨insert b σ.built, σ.scaf, b.up⟩ := by
    have hEwup : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        b.up.y b.up.col := by
      rw [Pos.up_col, show b.up.y = lvl T + 1 by simp only [Pos.up_y]; omega]
      exact hescw
    refine ⟨b.up, Climb.refl, le_refl _, by simp only [Pos.up_y]; omega,
      ?_, ?_, ?_, hEwup⟩
    · rintro T' hT'r hg' hnsl' hnw' hnh' hnf' ⟨hpl, hSD⟩
      rcases hcovS b hbT hbnb T' hT'r hg' (fun hsl => hnsl' hsl.of_filter) hnw'
          (fun hH => hnh' hH.of_filter) (fun hF => hnf' hF.of_filter) hpl hSD with
        hDel | hb' | ⟨hbnd, hPM⟩
      · exact Or.inl hDel
      · exact Or.inr (Or.inl ⟨hpl, hSD, by simp only [Pos.up_y]; omega⟩)
      · exact Or.inr (Or.inr ⟨by omega, hPM⟩)
    · intro T' hT'r hg' hnsl' hnwR hnh' hnf' hngs' hpil
      exact (hmintA T' hT'r hg' hnsl' hnwR hnh' hnf' hngs' hpil).imp id
        (fun hb' => Or.inl (by simp only [Pos.up_y]; omega))
    · intro T' hT'r hg' hnsl' hnwR hnh' hnf' hngs' hpil
      exact (hgsC T' hT'r hg' hnsl' hnwR hnh' hnf' hngs' hpil).imp id
        (fun hb' => by omega)
  have heligT : PeelEligibleB Ext schematic slices remaining T :=
    not_held_iff_elig.mp hnhT
  have hbraid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C ≤ b.y := by
    intro C hC hne hbeg
    rcases hdisp with ⟨hsame, -⟩ | ⟨hbelow, -⟩
    · have h1 := hW.braidLe C hC hbeg
      have hfq := hft
      omega
    · have := hbelow C hC hne hbeg
      omega
  -- the entry seal: nothing begun under the entrant's footprint, nothing begun over it
  have hseal : ¬ Begun σ T → ∀ C ∈ remaining, C ≠ T → Begun σ C →
      (∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q) ∧
      (∀ q ∈ C, q.down ∉ T ∧ q.down.down ∉ T) := by
    intro _ C hC hne hbeg
    refine ⟨hnoseal C hC hne hbeg, ?_⟩
    have hCle : lvl C ≤ lvl T := by
      rcases hdisp with ⟨hsame, -⟩ | ⟨hbelow, -⟩
      · have := hW.braidLe C hC hbeg
        have hfq := hft
        omega
      · have := hbelow C hC hne hbeg
        omega
    intro q hq
    have h1 := (hgood C (hW.rsub C hC)).lvl_lev q hq
    constructor
    · intro h
      have := hTlev q.down h
      simp only [Pos.down_y] at this
      omega
    · intro h
      have := hTlev q.down.down h
      simp only [Pos.down_y] at this
      omega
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
  have hguard : ∀ T' ∈ remaining, T' ≠ T →
      Gates schematic σ.built T' (owed T') σ.scaf →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ (σ.scaf.Nonempty ∧ ∃ h, StandingDep schematic σ (T' \ σ.built) h) →
      DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (windowStep W b) (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hnsl' hnh' hnf' hnp'
    rcases hdisp with ⟨hsame, -⟩ | ⟨hbelow, hmax⟩
    · have hdel := hW.deliv_pure hT' hg'
      rw [← hft] at hdel
      rcases hdel with hD | hWt' | hS | hH | hP
      · rcases hD with hR | hC | hM
        · left
          refine WalkReach.mono (σ := σ)
            (σ' := ⟨insert b σ.built, σ.scaf, b.up⟩) (L := b.y)
            (Finset.subset_insert _ _) (fun p hp => hp) hbSub'
            (fun p hp hnp => absurd hp hnp) ?_ ?_ hR
          · omega
          · omega
        · right; left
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
            have hfq := hft
            exact Finset.mem_insert_of_mem (Finset.mem_filter.mpr ⟨hq', by omega⟩)
        · right; right
          have hfq := hft
          have hwyT : b.y = lvl T := hTlev b hbT
          rw [show b.y + 1 = σ.feet.y by omega]
          have hbT' : b ∉ T' := by
            intro hmem
            have := hM.1 b (Finset.mem_sdiff.mpr ⟨hmem, hbnb⟩)
            omega
          have hmt : MintTouch Ext schematic
              (⟨insert b σ.built, σ.scaf, b.up⟩ : State) σ.feet.y
              (T' \ insert b σ.built) :=
            hM.mono_insert hbschem (by omega) hbT'
          rwa [sdiff_insert_of_notMem hbT'] at hmt
      · exact absurd hWt' hnw'
      · exact absurd hS hnsl'
      · rcases hH.1 with h | h
        · exact absurd h hnh'
        · exact absurd h hnf'
      · exact absurd hP hnp'
    · -- below the entrant: begun frontiers and untouched ground stances re-land
      by_cases hbegT' : Begun σ T'
      · left
        obtain ⟨q₀, hq₀T', hq₀nb⟩ := hW.pend T' hT'
        have hq₀nb' : q₀ ∉ insert b σ.built := by
          intro h
          rcases Finset.mem_insert.mp h with rfl | h
          · exact (Finset.disjoint_left.mp
              (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hbT) hq₀T'
          · exact hq₀nb h
        have hfr := frontier_reach (schematic := schematic)
          (σ := ⟨insert b σ.built, σ.scaf, b.up⟩)
          (hconnS T' (hW.rsub T' hT')) ((hgood T' (hW.rsub T' hT')).lvl_lev)
          (hbegT'.mono (Finset.subset_insert _ _)) hq₀T' hq₀nb'
        rw [show T' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built = T' \ σ.built
          from sdiff_insert_of_notMem (Finset.disjoint_left.mp
            (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hbT)] at hfr
        refine hfr.le ?_
        have := hbelow T' hT' hne' hbegT'
        omega
      · have hservT' : Serviceable schematic σ (T' \ σ.built) := by
          rcases hW.deliv_pure hT' hg' with hD | hWt' | hS | hH | hP
          · rcases hD with hR | hC | hM
            · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
              exact ⟨b', hb', sh', hfit', hclean'⟩
            · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
              exact ⟨b', hb', sh', hfit', hclean'⟩
            · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
              exact ⟨b', hb', sh', hfit', hclean'⟩
          · exact absurd hWt' hnw'
          · exact absurd hS hnsl'
          · rcases hH.1 with h | h
            · exact absurd h hnh'
            · exact absurd h hnf'
          · exact StandingDep.serviceable hP.2
        obtain ⟨b₀, hb₀, sh₀, hfit₀, hclean₀⟩ := hservT'
        obtain ⟨hb₀T', hb₀nb⟩ := Finset.mem_sdiff.mp hb₀
        have hT'un : ∀ p ∈ T', p ∉ σ.built := fun p hp h => hbegT' ⟨p, hp, h⟩
        have hg₀ : (sh₀.support b₀).y < b₀.y := by
          rcases hfit₀.ground_or_scaf_lateral habove hW.builtSub hb₀T'
              (hgood T' (hW.rsub T' hT')).sub hT'un
              (hgood T' (hW.rsub T' hT')).closed with hg | hsc
          · exact hg
          · exact absurd ⟨⟨_, hsc.1⟩, _, b₀, hb₀, sh₀, hfit₀, hsc.2, hsc.1, rfl⟩ hnp'
        have hfit' : ShapeFits schematic ⟨insert b σ.built, σ.scaf, b.up⟩ b₀ sh₀ := by
          refine ⟨hfit₀.hdir, ?_, ?_⟩
          · rcases hfit₀.hsupp with h | h | h
            · exact Or.inl h
            · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
            · exact Or.inr (Or.inr h)
          · intro c hc
            have hfree := hfit₀.hcells c hc
            refine ⟨?_, hfree.2⟩
            rintro (h | h | h)
            · exact hfree.1 (Or.inl h)
            · exact hfree.2 (hbSub' h)
            · exact hfree.1 (Or.inr (Or.inr h))
        left
        refine ⟨b₀, hb₀, sh₀, hfit',
          fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean₀ c hc q hq hgq), ?_⟩
        rw [approachY_eq_of_ground hg₀]
        have h1 := (hgood T' (hW.rsub T' hT')).lvl_lev b₀ hb₀T'
        have h2 := hmax T' hT' (Gates.toPlain hg') hnw' hnsl' hnh' hnf'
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
      hsep' remaining (fun U hU => hU) (fun U hU _ => hU), hbraid, hseal, hnfT,
      Or.inr hroute, le_refl _, hguard, hcont, ?_, ?_, hesc'⟩
    · intro T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' _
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
    · -- a seal outlives an open entry: every begun blocker stays begun
      intro T' hT' hne' hSeal hSeal' hg' hnw'
      exfalso
      obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
      exact hSeal' ⟨C, hC, hCne, hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩
  · -- the entered singleton completes: nothing was sealed on an untouched slice,
    -- so every seal's blocker survives the filter
    have hunseal : ∀ T' ∈ remaining, T' ≠ T → SealedOn σ remaining T' →
        ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (remaining.filter (· ≠ T)) T' →
        Gates schematic (insert b σ.built) T' (owed T') σ.scaf →
        ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (T' \ insert b σ.built) →
        ¬ ((⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf.Nonempty ∧
          Pillared schematic ⟨insert b σ.built, σ.scaf, b.up⟩
            (T' \ insert b σ.built)) →
        DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
          (windowStep W b) (T' \ σ.built) := by
      intro T' hT' hne' hSeal hSeal' hg' hnw' _
      exfalso
      obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
      have hCT : C ≠ T := by
        rintro rfl
        obtain ⟨q, hq, hqb⟩ := hbegC
        exact hTun q hq hqb
      exact hSeal' ⟨C, List.mem_filter.mpr ⟨hC, by simpa using hCT⟩, hCne,
        hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩
    have hTfull : ∀ q ∈ T, q ∈ insert b σ.built := by
      intro q hq
      by_contra hqb
      exact hfin ⟨q, Finset.mem_sdiff.mpr ⟨hq, hqb⟩⟩
    -- the thaw dispatch's statics: the completing slice's gates ride the insert
    have hTn : T.Nonempty := ⟨b, hbT⟩
    have hgTpost : Gates schematic (insert b σ.built) T :=
      Gates.of_box fun b' hb' q hq hgq => Finset.mem_insert_of_mem (hgT.1 b' hb' q hq hgq)
    -- the filtered certificate: the fresh perch, or the mount raised over the unseal
    have hescF : ResidentCert Ext schematic slices (remaining.filter (· ≠ T))
        (windowStep W b) (b.y + 1) (b.y + 2) ⟨insert b σ.built, σ.scaf, b.up⟩ := by
      have hEm₀ : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (b.up : Pos).y (b.up : Pos).col := by
        rw [Pos.up_col, show (b.up : Pos).y = lvl T + 1 by simp only [Pos.up_y]; omega]
        exact hescw
      have hstandA : ∀ T'' ∈ remaining, Gates schematic (insert b σ.built) T'' →
          ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State) remaining T'' →
          ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            (T'' \ insert b σ.built) →
          ¬ Held Ext schematic slices remaining T'' →
          ¬ Frozen Ext schematic slices remaining (insert b σ.built) T'' →
          ∀ h, StandingDep schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            (T'' \ insert b σ.built) h →
          DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            (b.y + 1) (windowStep W b) (T'' \ insert b σ.built) ∨
          h ≤ (b.up : Pos).y ∨
          (lvl T'' ≤ b.y + 1 + 1 ∧ PillaredMint schematic
            (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            (T'' \ insert b σ.built)) := by
        intro T'' hm hg hnsl hnw hnh hnf hpl hSD
        rcases hcovS b hbT hbnb T'' hm hg (fun hsl => hnsl hsl.of_filter) hnw
            (fun hH => hnh hH.of_filter) (fun hF => hnf hF.of_filter) hpl hSD with
          hDel | hb' | ⟨hbnd, hPM⟩
        · exact Or.inl hDel
        · exact Or.inr (Or.inl (by simp only [Pos.up_y]; omega))
        · exact Or.inr (Or.inr ⟨by omega, hPM⟩)
      exact ResidentCert.filter_completion_raised
        (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev) hT hTn hgTpost
        (by have := hTlev b hbT; omega) (by simp [Pos.up_y])
        Climb.refl (le_refl _) (by first | omega | (simp only [Pos.up_y]; omega))
        hEm₀ hstandA
        (fun T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil =>
          (hmintA T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil).imp id
            (fun hb' => by
              change lvl T'' ≤ (b.up : Pos).y
              simp only [Pos.up_y]
              omega))
        (fun T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil =>
          (hgsC T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil).imp id
            (fun hb' => by omega))
        (h_remint b hbT)
    refine ⟨b, remaining.filter (· ≠ T), hT, hbT, hbnb, hgT, heligT,
      Or.inr ⟨Finset.not_nonempty_iff_eq_empty.mp hfin, rfl⟩,
      hsep' _ (fun U hU => (List.mem_filter.mp hU).1)
        (fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩),
      hbraid, hseal, hnfT, Or.inr hroute, le_refl _, hguard, hcont, ?_, hunseal, hescF⟩
    intro T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' hnp'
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
      rcases hW.deliv T' hT' (Gates.toPlain hg') with hD | hWt' | hS | hH | hP
      · rcases hD with hR | hC | hM
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact absurd hS hnsl'
      · exact hH.2
      · exact exempt_serviceable hP.2
    have harm1 : lvl T' ≤ b.y + 1 →
        DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
          (windowStep W b) (T' \ σ.built) := by
      intro hle
      obtain ⟨b₀, hb₀, sh₀, hfit₀, hclean₀⟩ := hservT'
      obtain ⟨hb₀T', hb₀nb⟩ := Finset.mem_sdiff.mp hb₀
      have hg₀ : (sh₀.support b₀).y < b₀.y := by
        rcases hfit₀.ground_or_scaf_lateral habove hW.builtSub hb₀T'
            hgoodT'.sub hT'un hgoodT'.closed with hg | hsc
        · exact hg
        · exact absurd ⟨⟨_, hsc.1⟩, Or.inl ⟨_, b₀, hb₀, sh₀, hfit₀, hsc.2, hsc.1, rfl⟩⟩ hnp'
      left
      refine ⟨b₀, hb₀, sh₀, ?fit, ?clean, ?app⟩
      case fit =>
        refine ⟨hfit₀.hdir, ?_, ?_⟩
        · rcases hfit₀.hsupp with h | h | h
          · exact Or.inl h
          · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
          · exact Or.inr (Or.inr h)
        · intro c hc
          have hfree := hfit₀.hcells c hc
          refine ⟨?_, hfree.2⟩
          rintro (h | h | h)
          · exact hfree.1 (Or.inl h)
          · exact hfree.2 (hbSub' h)
          · exact hfree.1 (Or.inr (Or.inr h))
      case clean =>
        exact fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean₀ c hc q hq hgq)
      case app =>
        rw [approachY_eq_of_ground hg₀]
        have := hgoodT'.lvl_lev b₀ hb₀T'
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
        · -- the gap-seeded wake off the entered singleton: identical to the
          -- frontier's — the parked rider pinned at the landing plane
          have hdangerT' : DangerHold Ext schematic slices remaining T' := by
            refine ⟨U, hT, r, dch, ?_, ?_, ?_, hrd⟩
            · rw [show lvl T' - 1 = y by omega]
              exact hr
            · intro q₂ hq₂
              have := hUlev q₂ hq₂
              omega
            · rw [show lvl T' - 1 = y by omega]
              exact hlr
          have hseed : GapSeeded Ext schematic slices T' := by
            rcases ReserveUntouched.reserved hW.sep T' hT' hdangerT' with
              ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed
            · exact absurd (hg'.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩) hsnb
            · exact hseed
          obtain ⟨r₀, hp₀, x, hxT', c, hplusc, hflood₀, hcdn, hcddn⟩ := hseed
          rw [show lvl T' - 1 = y by omega] at hp₀ hflood₀
          have hr₀ := HasPeel.unique hp₀ hr
          rw [show y = lvl U + 1 by omega] at hlr
          have hdch := HasLeaveRank.unique hlr hdX'
          have hEw : ∀ pe ∈ erasedUpTo Ext schematic slices (lvl U + 1) dX',
              pe ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built := by
            intro pe hpe
            obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hpe
            have hSX : S' ≠ U := by
              rintro rfl
              obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
              have := hTlev q₂ hq₂
              omega
            intro hpb
            rcases Finset.mem_insert.mp hpb with rfl | hpb
            · exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hbT
            · have hch : Charges Ext schematic slices (lvl U + 1) U dX' :=
                Or.inr ⟨fun q₂ hq₂ => by have := hTlev q₂ hq₂; omega, hdX'⟩
              have := hW.psound S' hS's ⟨pe, hpS', hpb⟩ (lvl U + 1) p' hpeel' U hT
                (fun h => hSX h.symm) dX' hch
              omega
          have hescw : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
              (lvl U + 1) c.col := by
            have hfl' := hflood₀.mono (erasedUpTo_mono (show r₀ + 1 ≤ dX' by omega))
            rw [show y = lvl U + 1 by omega] at hfl'
            exact hfl'.escape (by omega) hbSub' hEw hext
          have hby : b.y = lvl U := hTlev b hbT
          right; left
          exact gap_seed_endgame_serve habove hW.builtSub
            (habove b (hTsub b hbT)) (hTsub b hbT) hgoodT' hxT' hplusc hcdn hcddn
            (by omega) (Gates.toPlain hg') hnw' hnp' hT'un
            (by rw [show b.y + 1 = lvl U + 1 by omega]; exact hescw)
    · -- thawed: the entered singleton was the ring's last foreign drain
      obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hFr
      have hU₀X : U₀ = T := by
        by_contra hU₀X
        refine hnf' ⟨R, ?_, hRT', ⟨U₀, List.mem_filter.mpr ⟨hU₀r, by simpa using hU₀X⟩,
          hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
        · have hRX : R ≠ T := by
            rintro rfl
            obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
            exact hsnb (hgT.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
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

/-- **The parked diag2 follow-up, offered.** The one-low state a diag2 lower cell
leaves owes the upper cell at the literal feet, and the carried payload is exactly a
diag1 pillar item over the standing lower cell: the fit rides the fresh scaffold, the
route is one scaffold event at the feet, and the guard transports every unsuspended
arm across the insert — a clean shape that still owes pillar cells is already the
scaffold-work suspension (excluded by the guard's own premise), and a cell-free shape
never collides with the inserted cell. -/
theorem braid_followup_pillar {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    {b : Pos} {d : ℤ × ℤ}
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hT : T ∈ remaining) (hbT : b ∈ T) (hbnb : b ∉ σ.built) (hby : b.y + 1 = atop)
    (hnbeg : ¬ Begun σ T)
    (hgT : Gates schematic σ.built T)
    (heligT : PeelEligibleB Ext schematic slices remaining T)
    (hnfT : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hnoseal : ∀ C ∈ remaining, C ≠ T → Begun σ C →
      ∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q)
    (hd : d ∈ dirs) (hfeet : σ.feet = b.side d)
    (hscafd : (b.side d).down ∈ σ.scaf)
    (hfreeC : freeCell schematic σ (b.side d))
    (hgatec : ∀ q ∈ schematic, gateBox (b.side d) q → q ∈ σ.built)
    (hup1 : ¬ σ.solid (b.side d).up) (hup2 : ¬ σ.solid (b.side d).up.up)
    (hcert : ResidentCert Ext schematic slices remaining (W.filter (fun q => q.y = b.y))
      (b.y + 1) (b.y + 2) ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩) :
    PillarConforming Ext schematic slices remaining owed W (b.y + 1) σ T b (b.side d)
      (.diag1 d) := by
  classical
  have hsolidd : σ.solid ((b.side d).down) := Or.inr (Or.inr hscafd)
  have hpost : ∀ (T' : Finset Pos), (∃ hh, StandingDep schematic σ (T' \ σ.built) hh) →
      ((⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ : State).scaf.Nonempty ∧
        ∃ h, StandingDep schematic
          ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ (T' \ σ.built) h) :=
    fun T' hR => ⟨⟨b.side d, Finset.mem_insert_self _ _⟩, hR.imp fun _ hsd =>
      hsd.mono (σ := σ)
        (σ' := ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩)
        Finset.Subset.rfl (Finset.subset_insert _ _)⟩
  have hWfil : W.filter (fun q => q.y = b.y) = W := by
    refine Finset.filter_true_of_mem ?_
    intro q hq
    have := hW.Wlev q hq
    omega
  have hfit : ShapeFits schematic σ b (.diag1 d) := by
    refine ⟨hd, Or.inr (Or.inr hscafd), ?_⟩
    intro c hc
    simp only [Shape.cells, List.mem_singleton] at hc
    subst hc
    exact hfreeC
  have hroute : PlacedPillarRun Ext schematic σ (b.side d) := by
    have hstep : Step schematic σ .scaffold
        ⟨σ.built, insert σ.feet σ.scaf, σ.feet.up⟩ := by
      refine .scaffold ?_ ?_ ?_ ?_ ?_ ?_
      · rw [hfeet]; exact hfreeC.1
      · rw [hfeet]; exact hfreeC.2
      · rw [hfeet]; exact hsolidd
      · rw [hfeet]; exact hup1
      · rw [hfeet]; exact hup2
      · rw [hfeet]; exact hgatec
    rw [hfeet] at hstep
    exact ⟨[.scaffold], ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩,
      .cons hW.inv hstep trivial (.nil (hW.inv.step hstep)), rfl, rfl, rfl,
      blocky_cons (fun _ _ => by simp) blocky_nil⟩
  refine {
    toPillarOperational := {
      mem := hT
      block := hbT
      unbuilt := hbnb
      unbeg := hnbeg
      gates := hgT
      elig := heligT
      nf := hnfT
      noseal := fun C hC hne hbeg p hp => gate_disjoint_cols (hnoseal C hC hne hbeg p hp)
      fit := hfit
      clean := ?_
      cellMem := ?_
      cellLow := ?_
      braid := ?_
      route := hroute
      certLe := le_refl _
      guard := ?_
      esc := hcert
    }
    nosealJ := hnoseal
    escUp := ?_
    escBlk := ?_
  }
  · intro cc hcc
    simp only [Shape.cells, List.mem_singleton] at hcc
    subst hcc
    exact hgatec
  · simp [Shape.cells]
  · intro c' hc'
    simp only [Shape.cells, List.mem_singleton] at hc'
    subst hc'
    exact le_refl _
  · intro C hC hne' hbeg
    have := hW.braidLe C hC hbeg
    omega
  · intro T' hT' hne' hg' hnw' hnsl' hnh' hnf' hnp'
    rw [hWfil]
    have hdel := hW.deliv_pure hT' hg'
    rw [← hby] at hdel
    rcases hdel with hD | hWt' | hS | hH | hP
    · -- the delivery rides the insert unless the placed cell IS one of the witness's own
      -- pillar cells, and then the slice sits within a plane of it (`cells_y_ge`)
      have hcy : (b.side d).y < b.y + 1 := by
        have h0 : (b.side d).y = b.y := Pos.side_y b d
        omega
      rcases DeliveredB.mono_scaf_insert (σ := σ)
          (σ' := ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩) rfl rfl hcy hD with
        hD' | ⟨b₀, hb₀, hb₀y, hpil⟩
      · exact hD'
      · have hlvlT' : ∀ p ∈ T', p.y = lvl T' := (hgood T' (hW.rsub T' hT')).lvl_lev
        rcases pillared_split_low (Ext := Ext) (atop := b.y + 1)
            (σ := ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩) (P := W) hlvlT'
            (by have h1 := hlvlT' b₀ (Finset.mem_sdiff.mp hb₀).1
                simp only [Pos.side_y] at hb₀y
                omega) hpil with hdel2 | hsd
        · exact hdel2
        · exact absurd ⟨⟨b.side d, Finset.mem_insert_self _ _⟩, hsd⟩ hnp'
    · exact absurd hWt' hnw'
    · exact absurd hS hnsl'
    · rcases hH.1 with h | h
      · exact absurd h hnh'
      · exact absurd h hnf'
    · exact absurd (hpost _ hP.2) hnp'
  · intro c' hc' hne'
    simp only [Shape.cells, List.mem_singleton] at hc'
    exact absurd hc' hne'
  · intro h _
    exact absurd h (by simp only [Pos.side_y]; omega)

/-- **The parked gap follow-up, offered.** The one-low state a gap cell leaves owes the
dependent at the literal feet — the feet cell IS the block, its support the fresh
pillar — so the route is a single placement with no maneuver at all, the certificate is
the one the mint carried for exactly this state, and the anchored fields are the block
step's own same-plane transports: the post plane equals the anchor, so every
unsuspended arm rides its mono lemma and every suspension is refuted by the field's own
premises. The reserve dispatch is the caller's, as at an entry. -/
theorem braid_followup_block {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hT : T ∈ remaining) (hbT : b ∈ T) (hbnb : b ∉ σ.built)
    (hfeet : σ.feet = b) (hby : b.y + 1 = atop)
    (hnbeg : ¬ Begun σ T)
    (hgT : Gates schematic σ.built T)
    (heligT : PeelEligibleB Ext schematic slices remaining T)
    (hnfT : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hnoseal : ∀ C ∈ remaining, C ≠ T → Begun σ C →
      ∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q)
    (hgateb : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
    (hcert : ResidentCert Ext schematic slices remaining (windowStep W b) (b.y + 1)
      (b.y + 2) ⟨insert b σ.built, σ.scaf, b.up⟩)
    (hsepT : ∀ R ∈ remaining, DangerHold Ext schematic slices remaining R →
      (∃ bR ∈ R, ∃ cP, inPlus bR cP ∧ cP.down ∈ schematic ∧ cP.down ∉ σ.built ∧
        ∃ E ∈ remaining, cP.down ∈ E ∧ ¬ Begun σ E ∧ E ≠ T) ∨
      GapSeeded Ext schematic slices R)
    -- THE CORNER (the one interim dispatch; round 56's dossier — see `braid_frontier`)
    (hcorner : ∀ T'' ∈ remaining, T'' ≠ T →
      Gates schematic (insert b σ.built) T'' →
      ¬ SealedOn ⟨insert b σ.built, σ.scaf, b.up⟩ (remaining.filter (· ≠ T)) T'' →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert b σ.built) T'' →
      (SealedOn ⟨insert b σ.built, σ.scaf, b.up⟩ remaining T'' ∨
        Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining (insert b σ.built) T'' ∨
        ¬ Gates schematic σ.built T'') →
      (∃ h, StandingDep schematic ⟨insert b σ.built, σ.scaf, b.up⟩
        (T'' \ insert b σ.built) h ∧ b.up.y < h) →
      ¬ Waiting schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (T'' \ insert b σ.built) →
      ¬ PillaredMint schematic ⟨insert b σ.built, σ.scaf, b.up⟩
        (T'' \ insert b σ.built) →
      ¬ WalkReach schematic ⟨insert b σ.built, σ.scaf, b.up⟩
        (T'' \ insert b σ.built) (b.y + 1) →
      DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (windowStep W b) (T'' \ insert b σ.built)) :
    ∃ remaining', BraidConforming Ext schematic slices remaining remaining' owed W
      (b.y + 1) σ T b := by
  classical
  -- the follow-up dependent sits one under the anchor, so it carries no pillar gate
  have hgTo : Gates schematic σ.built T (owed T) σ.scaf :=
    hW.gates_owed_of_le
      (by have := (hgood T (hW.rsub T hT)).lvl_lev b hbT; omega) hgT
  -- the migrant dispatch (see `braid_frontier`)
  have h_remint : ∀ T'' ∈ remaining, T'' ≠ T →
      Gates schematic (insert b σ.built) T'' →
      ¬ SealedOn ⟨insert b σ.built, σ.scaf, b.up⟩ (remaining.filter (· ≠ T)) T'' →
      ¬ Waiting schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (T'' \ insert b σ.built) →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert b σ.built) T'' →
      (SealedOn ⟨insert b σ.built, σ.scaf, b.up⟩ remaining T'' ∨
        Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining (insert b σ.built) T'') →
      ∀ h, StandingDep schematic ⟨insert b σ.built, σ.scaf, b.up⟩
        (T'' \ insert b σ.built) h →
      b.up.y < h →
      DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (windowStep W b) (T'' \ insert b σ.built) ∨
      PillaredMint schematic ⟨insert b σ.built, σ.scaf, b.up⟩
        (T'' \ insert b σ.built) := by
    intro T'' hT''r hne hg hnsl hnw hnh hnf hsusp h hSD hlt
    by_cases hpm : PillaredMint schematic ⟨insert b σ.built, σ.scaf, b.up⟩
        (T'' \ insert b σ.built)
    · exact Or.inr hpm
    by_cases hwr : WalkReach schematic ⟨insert b σ.built, σ.scaf, b.up⟩
        (T'' \ insert b σ.built) (b.y + 1)
    · exact Or.inl (Or.inl hwr)
    exact Or.inl (hcorner T'' hT''r hne hg hnsl hnh hnf
      (hsusp.imp id (fun x => x.imp id Or.inl)) ⟨h, hSD, hlt⟩ hnw hpm hwr)
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTsub : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hTlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hconnT : SliceConn T := hconnS T hTs
  have hTun : ∀ p ∈ T, p ∉ σ.built := fun p hp h => hnbeg ⟨p, hp, h⟩
  have hbylv : b.y = lvl T := hTlev b hbT
  have h0T : 0 ≤ lvl T := by
    have h1 := habove b (hTsub b hbT)
    omega
  have hbschem : b ∈ schematic := hTsub b hbT
  have hbSub' : insert b σ.built ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbschem, hW.builtSub⟩
  obtain ⟨dX', hdX'⟩ := hrkL T hTs
  -- the route: one placement at the literal feet
  have hroute : PlacedRun Ext schematic σ b := by
    have hairb : ¬ σ.solid b := hfeet ▸ hW.feetOK.2.1
    have hstep : Step schematic σ (.placeBlock b)
        ⟨insert b σ.built, σ.scaf, b.up⟩ :=
      .placeBlock hbschem hairb (Or.inl hfeet) hW.feetOK.1 hW.feetOK.2.2 hgateb
    exact ⟨[.placeBlock b], ⟨insert b σ.built, σ.scaf, b.up⟩,
      .cons hW.inv hstep trivial (.nil (hW.inv.step hstep)), rfl, rfl, rfl,
      blocky_cons (fun _ _ => by simp) blocky_nil⟩
  have hbraid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C ≤ b.y := by
    intro C hC hne hbeg
    have := hW.braidLe C hC hbeg
    omega
  have hseal : ¬ Begun σ T → ∀ C ∈ remaining, C ≠ T → Begun σ C →
      (∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q) ∧
      (∀ q ∈ C, q.down ∉ T ∧ q.down.down ∉ T) := by
    intro _ C hC hne hbeg
    refine ⟨hnoseal C hC hne hbeg, ?_⟩
    have hCle : lvl C ≤ b.y := hbraid C hC hne hbeg
    have hbylev : b.y = lvl T := hTlev b hbT
    intro q hq
    have h1 := (hgood C (hW.rsub C hC)).lvl_lev q hq
    constructor
    · intro h
      have := hTlev q.down h
      simp only [Pos.down_y] at this
      omega
    · intro h
      have := hTlev q.down.down h
      simp only [Pos.down_y] at this
      omega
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
  have hguard : ∀ T' ∈ remaining, T' ≠ T →
      Gates schematic σ.built T' (owed T') σ.scaf →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ (σ.scaf.Nonempty ∧ ∃ h, StandingDep schematic σ (T' \ σ.built) h) →
      DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (windowStep W b) (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hnsl' hnh' hnf' hnp'
    have hdel := hW.deliv_pure hT' hg'
    rw [← hby] at hdel
    rcases hdel with hD | hWt' | hS | hH | hP
    · rcases hD with hR | hC | hM
      · left
        refine WalkReach.mono (σ := σ)
          (σ' := ⟨insert b σ.built, σ.scaf, b.up⟩) (L := b.y)
          (Finset.subset_insert _ _) (fun p hp => hp) hbSub'
          (fun p hp hnp => absurd hp hnp) ?_ ?_ hR
        · omega
        · omega
      · right; left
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
      · right; right
        have hbT' : b ∉ T' := by
          intro hmem
          have := hM.1 b (Finset.mem_sdiff.mpr ⟨hmem, hbnb⟩)
          omega
        have hmt : MintTouch Ext schematic
            (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
            (T' \ insert b σ.built) :=
          hM.mono_insert hbschem (by omega) hbT'
        rwa [sdiff_insert_of_notMem hbT'] at hmt
    · exact absurd hWt' hnw'
    · exact absurd hS hnsl'
    · rcases hH.1 with h | h
      · exact absurd h hnh'
      · exact absurd h hnf'
    · exact absurd hP hnp'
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
  · refine ⟨remaining, hT, hbT, hbnb, hgTo, heligT, Or.inl ⟨hfin, rfl⟩,
      hsep' remaining (fun U hU => hU) (fun U hU _ => hU), hbraid, hseal, hnfT,
      Or.inr hroute, le_refl _, hguard, hcont, ?_, ?_, hcert⟩
    · intro T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' _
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
    · intro T' hT' hne' hSeal hSeal' hg' hnw'
      exfalso
      obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
      exact hSeal' ⟨C, hC, hCne, hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩
  · have hunseal : ∀ T' ∈ remaining, T' ≠ T → SealedOn σ remaining T' →
        ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (remaining.filter (· ≠ T)) T' →
        Gates schematic (insert b σ.built) T' (owed T') σ.scaf →
        ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (T' \ insert b σ.built) →
        ¬ ((⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf.Nonempty ∧
          Pillared schematic ⟨insert b σ.built, σ.scaf, b.up⟩
            (T' \ insert b σ.built)) →
        DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
          (windowStep W b) (T' \ σ.built) := by
      intro T' hT' hne' hSeal hSeal' hg' hnw' _
      exfalso
      obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
      have hCT : C ≠ T := by
        rintro rfl
        obtain ⟨q, hq, hqb⟩ := hbegC
        exact hTun q hq hqb
      exact hSeal' ⟨C, List.mem_filter.mpr ⟨hC, by simpa using hCT⟩, hCne,
        hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩
    refine ⟨remaining.filter (· ≠ T), hT, hbT, hbnb, hgTo, heligT,
      Or.inr ⟨Finset.not_nonempty_iff_eq_empty.mp hfin, rfl⟩,
      hsep' _ (fun U hU => (List.mem_filter.mp hU).1)
        (fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩),
      hbraid, hseal, hnfT, Or.inr hroute, le_refl _, hguard, hcont, ?_, hunseal,
      hcert.filter_completion
        (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev) hT ⟨b, hbT⟩
        (Gates.of_box fun b' hb' q hq hgq => Finset.mem_insert_of_mem (hgT.1 b' hb' q hq hgq))
        (by have := hTlev b hbT; omega) (by simp [Pos.up_y])
        h_remint⟩
    intro T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' hnp'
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
      rcases hW.deliv T' hT' (Gates.toPlain hg') with hD | hWt' | hS | hH | hP
      · rcases hD with hR | hC | hM
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact absurd hS hnsl'
      · exact hH.2
      · exact exempt_serviceable hP.2
    have harm1 : lvl T' ≤ b.y + 1 →
        DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
          (windowStep W b) (T' \ σ.built) := by
      intro hle
      obtain ⟨b₀, hb₀, sh₀, hfit₀, hclean₀⟩ := hservT'
      obtain ⟨hb₀T', hb₀nb⟩ := Finset.mem_sdiff.mp hb₀
      have hg₀ : (sh₀.support b₀).y < b₀.y := by
        rcases hfit₀.ground_or_scaf_lateral habove hW.builtSub hb₀T'
            hgoodT'.sub hT'un hgoodT'.closed with hg | hsc
        · exact hg
        · exact absurd ⟨⟨_, hsc.1⟩, Or.inl ⟨_, b₀, hb₀, sh₀, hfit₀, hsc.2, hsc.1, rfl⟩⟩ hnp'
      left
      refine ⟨b₀, hb₀, sh₀, ?fit, ?clean, ?app⟩
      case fit =>
        refine ⟨hfit₀.hdir, ?_, ?_⟩
        · rcases hfit₀.hsupp with h | h | h
          · exact Or.inl h
          · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
          · exact Or.inr (Or.inr h)
        · intro c hc
          have hfree := hfit₀.hcells c hc
          refine ⟨?_, hfree.2⟩
          rintro (h | h | h)
          · exact hfree.1 (Or.inl h)
          · exact hfree.2 (hbSub' h)
          · exact hfree.1 (Or.inr (Or.inr h))
      case clean =>
        exact fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean₀ c hc q hq hgq)
      case app =>
        rw [approachY_eq_of_ground hg₀]
        have := hgoodT'.lvl_lev b₀ hb₀T'
        omega
    rcases hHF with hHeld | hFr
    · obtain ⟨y, r, hr, U, hU, hUT', dch, hch, hrd⟩ := hHeld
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
        · have hdangerT' : DangerHold Ext schematic slices remaining T' := by
            refine ⟨U, hT, r, dch, ?_, ?_, ?_, hrd⟩
            · rw [show lvl T' - 1 = y by omega]
              exact hr
            · intro q₂ hq₂
              have := hUlev q₂ hq₂
              omega
            · rw [show lvl T' - 1 = y by omega]
              exact hlr
          have hseed : GapSeeded Ext schematic slices T' := by
            rcases ReserveUntouched.reserved hW.sep T' hT' hdangerT' with
              ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed
            · exact absurd (hg'.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩) hsnb
            · exact hseed
          obtain ⟨r₀, hp₀, x, hxT', c, hplusc, hflood₀, hcdn, hcddn⟩ := hseed
          rw [show lvl T' - 1 = y by omega] at hp₀ hflood₀
          have hr₀ := HasPeel.unique hp₀ hr
          rw [show y = lvl U + 1 by omega] at hlr
          have hdch := HasLeaveRank.unique hlr hdX'
          have hEw : ∀ pe ∈ erasedUpTo Ext schematic slices (lvl U + 1) dX',
              pe ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built := by
            intro pe hpe
            obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hpe
            have hSX : S' ≠ U := by
              rintro rfl
              obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
              have := hTlev q₂ hq₂
              omega
            intro hpb
            rcases Finset.mem_insert.mp hpb with rfl | hpb
            · exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hbT
            · have hch : Charges Ext schematic slices (lvl U + 1) U dX' :=
                Or.inr ⟨fun q₂ hq₂ => by have := hTlev q₂ hq₂; omega, hdX'⟩
              have := hW.psound S' hS's ⟨pe, hpS', hpb⟩ (lvl U + 1) p' hpeel' U hT
                (fun h => hSX h.symm) dX' hch
              omega
          have hescw : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
              (lvl U + 1) c.col := by
            have hfl' := hflood₀.mono (erasedUpTo_mono (show r₀ + 1 ≤ dX' by omega))
            rw [show y = lvl U + 1 by omega] at hfl'
            exact hfl'.escape (by omega) hbSub' hEw hext
          have hby : b.y = lvl U := hTlev b hbT
          right; left
          exact gap_seed_endgame_serve habove hW.builtSub
            (habove b (hTsub b hbT)) (hTsub b hbT) hgoodT' hxT' hplusc hcdn hcddn
            (by omega) (Gates.toPlain hg') hnw' hnp' hT'un
            (by rw [show b.y + 1 = lvl U + 1 by omega]; exact hescw)
    · obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hFr
      have hU₀X : U₀ = T := by
        by_contra hU₀X
        refine hnf' ⟨R, ?_, hRT', ⟨U₀, List.mem_filter.mpr ⟨hU₀r, by simpa using hU₀X⟩,
          hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
        · have hRX : R ≠ T := by
            rintro rfl
            obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
            exact hsnb (hgT.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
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

/-- A shape whose support is pinned bounds its approach: every shape's block sits at
most two above its support, and only the lateral approaches one higher than its block. -/
theorem approach_le_of_support {sh : Shape} {b c : Pos} (h : sh.support b = c) :
    approachY sh b ≤ c.y + 2 := by
  have hy := congrArg Pos.y h
  cases sh <;>
    simp only [Shape.support, Pos.down_y, Pos.side_y] at hy <;>
    simp only [approachY] <;> omega

/-- **The mint guard** — delivery re-established across a scaffold insertion at the
mint plane: begun slices re-land at their own frontiers, and unsuspended untouched
stances transport (a stance colliding with the fresh cell is scaffold-work suspended AT
THE POST-STATE, refuted by the guard's own premise — the round-3 dispatch, read at the
state the cell stands in, so nothing need stand before it: `Pillared.mono_scaf_insert`
carries every pre-existing suspension across). The premises are `braid_entry`'s
below-arm: the mint tops the stack. -/
theorem mint_guard {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    {b c : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hby : b.y = lvl T)
    (hbelow : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T)
    (hmax : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T) :
    ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' (owed T') σ.scaf →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ ((⟨σ.built, insert c σ.scaf, c.up⟩ : State).scaf.Nonempty ∧
        ∃ h, StandingDep schematic ⟨σ.built, insert c σ.scaf, c.up⟩ (T' \ σ.built) h) →
      DeliveredB Ext schematic ⟨σ.built, insert c σ.scaf, c.up⟩ (b.y + 1)
        (W.filter (fun q => q.y = b.y)) (T' \ σ.built) := by
  intro T' hT' hne' hg' hnw' hnsl' hnh' hnf' hnp'
  have hpost : ∀ (R : Finset Pos), (∃ hh, StandingDep schematic σ R hh) →
      ((⟨σ.built, insert c σ.scaf, c.up⟩ : State).scaf.Nonempty ∧
        ∃ h, StandingDep schematic ⟨σ.built, insert c σ.scaf, c.up⟩ R h) :=
    fun R hR => ⟨⟨c, Finset.mem_insert_self _ _⟩, hR.imp fun _ hsd =>
      hsd.mono (σ := σ) (σ' := ⟨σ.built, insert c σ.scaf, c.up⟩)
        Finset.Subset.rfl (Finset.subset_insert _ _)⟩
  by_cases hbegT' : Begun σ T'
  · left
    obtain ⟨q₀, hq₀T', hq₀nb⟩ := hW.pend T' hT'
    have hfr := frontier_reach (schematic := schematic)
      (σ := ⟨σ.built, insert c σ.scaf, c.up⟩)
      (hconnS T' (hW.rsub T' hT')) ((hgood T' (hW.rsub T' hT')).lvl_lev)
      hbegT' hq₀T' hq₀nb
    refine hfr.le ?_
    have := hbelow T' hT' hne' hbegT'
    omega
  · have hservT' : Serviceable schematic σ (T' \ σ.built) := by
      rcases hW.deliv_pure hT' hg' with hD | hWt' | hS | hH | hP
      · rcases hD with hR | hC | hM
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact absurd hS hnsl'
      · rcases hH.1 with h | h
        · exact absurd h hnh'
        · exact absurd h hnf'
      · exact StandingDep.serviceable hP.2
    obtain ⟨b₀, hb₀, sh₀, hfit₀, hclean₀⟩ := hservT'
    obtain ⟨hb₀T', hb₀nb⟩ := Finset.mem_sdiff.mp hb₀
    have hT'un : ∀ p ∈ T', p ∉ σ.built := fun p hp h => hbegT' ⟨p, hp, h⟩
    have hlow : lvl T' ≤ lvl T :=
      hmax T' hT' hne' (Gates.toPlain hg') hnw' hnsl' hnh' hnf'
    have hb₀lev : b₀.y = lvl T' := (hgood T' (hW.rsub T' hT')).lvl_lev b₀ hb₀T'
    by_cases hhit : c ∈ sh₀.cells b₀
    · -- the placed cell IS one of the witness's own: the fit converts a notch shorter
      -- onto it, and the slice's own plane keeps the approach under the landing
      obtain ⟨sh₁, hfit₁, hclean₁, -⟩ := hfit₀.convert_hit
        (σ' := ⟨σ.built, insert c σ.scaf, c.up⟩) hclean₀ rfl rfl hhit
      left
      refine ⟨b₀, hb₀, sh₁, hfit₁, hclean₁, ?_⟩
      cases sh₁ <;> simp only [approachY] <;> omega
    have hg₀ : (sh₀.support b₀).y < b₀.y := by
      rcases hfit₀.ground_or_scaf_lateral habove hW.builtSub hb₀T'
          (hgood T' (hW.rsub T' hT')).sub hT'un
          (hgood T' (hW.rsub T' hT')).closed with hg | hsc
      · exact hg
      · exact absurd (hpost _ ⟨_, b₀, hb₀, sh₀, hfit₀, hsc.2, hsc.1, rfl⟩) hnp'
    have hfit' : ShapeFits schematic ⟨σ.built, insert c σ.scaf, c.up⟩ b₀ sh₀ := by
      refine ⟨hfit₀.hdir, ?_, ?_⟩
      · rcases hfit₀.hsupp with h | h | h
        · exact Or.inl h
        · exact Or.inr (Or.inl h)
        · exact Or.inr (Or.inr (Finset.mem_insert_of_mem h))
      · intro cc hcc
        have hfree := hfit₀.hcells cc hcc
        by_cases hccc : cc = c
        · subst hccc
          exact absurd hcc hhit
        · refine ⟨?_, hfree.2⟩
          rintro (h | h | h)
          · exact hfree.1 (Or.inl h)
          · exact hfree.1 (Or.inr (Or.inl h))
          · rcases Finset.mem_insert.mp h with h0 | h0
            · exact hccc h0
            · exact hfree.1 (Or.inr (Or.inr h0))
    left
    refine ⟨b₀, hb₀, sh₀, hfit', hclean₀, ?_⟩
    rw [approachY_eq_of_ground hg₀]
    have h1 := (hgood T' (hW.rsub T' hT')).lvl_lev b₀ hb₀T'
    have h2 := hmax T' hT' hne' (Gates.toPlain hg') hnw' hnsl' hnh' hnf'
    omega

/-- **The post-mint residency dispatch** — every slice pillared at the freshly minted
cell resolves: a pre-existing unsuspended mint is the caller's bound (`hcov2`, the
topmost selection); a `Waiting` suspension the mint itself lifted is SELF-BOUNDING —
the dirty fit died on the minted cell, and every shape's cells hug their block
(`cells_y_ge`), so the flipped dependent sits within one of the mint, no selection
fact needed; and one born by the mint has the fresh cell as its support — served
level with the pillar top (every shape's approach sits within two of its support,
`approach_le_of_support`) or pinned on it at the window plane with the mint's own
corridor (`hpin`). -/
theorem mint_born_delivered {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {W' : Finset Pos} {σ : State} {b c f : Pos}
    {T'' : Finset Pos}
    (hlev : ∀ p ∈ T'', p.y = lvl T'')
    (hcov2 : ¬ Waiting schematic σ (T'' \ σ.built) →
      PillaredMint schematic σ (T'' \ σ.built) → lvl T'' ≤ c.y + 1)
    (hpin : c.y + 1 = b.y ∨
      (c.y = b.y ∧ Escape Ext ⟨σ.built, insert c σ.scaf, f⟩ (b.y + 1) c.col))
    (hnw : ¬ Waiting schematic ⟨σ.built, insert c σ.scaf, f⟩ (T'' \ σ.built))
    (hpil'' : PillaredMint schematic ⟨σ.built, insert c σ.scaf, f⟩ (T'' \ σ.built)) :
    DeliveredB Ext schematic ⟨σ.built, insert c σ.scaf, f⟩ (b.y + 1) W'
      (T'' \ σ.built) ∨ lvl T'' ≤ c.y + 1 := by
  obtain ⟨b'', hb''m, sh'', hfit'', hclean'', hd''⟩ := hpil''
  by_cases hw : Waiting schematic σ (T'' \ σ.built)
  · -- the mint's own cell killed the dirty fit: the flip is self-bounding
    right
    obtain ⟨b₃, hb₃, sh₃, hfit₃, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩ := hw
    by_cases hcin : c ∈ sh₃.cells b₃
    · have h₃ := hlev b₃ (Finset.mem_sdiff.mp hb₃).1
      have h₄ := cells_y_ge hcin
      omega
    · exfalso
      apply hnw
      refine ⟨b₃, hb₃, sh₃, ⟨hfit₃.hdir, ?_, ?_⟩, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩
      · rcases hfit₃.hsupp with h | h | h
        · exact Or.inl h
        · exact Or.inr (Or.inl h)
        · exact Or.inr (Or.inr (Finset.mem_insert_of_mem h))
      · intro cc hcc
        have hfree := hfit₃.hcells cc hcc
        refine ⟨?_, hfree.2⟩
        rintro (h | h | h)
        · exact hfree.1 (Or.inl h)
        · exact hfree.1 (Or.inr (Or.inl h))
        · rcases Finset.mem_insert.mp h with rfl | h1
          · exact hcin hcc
          · exact hfree.1 (Or.inr (Or.inr h1))
  · by_cases hpp : PillaredMint schematic σ (T'' \ σ.built)
    · exact Or.inr (hcov2 hw hpp)
    · have hsupc : sh''.support b'' = c := by
        by_contra hnec
        apply hpp
        have hfitσ : ShapeFits schematic σ b'' sh'' := by
          refine ⟨hfit''.hdir, ?_, ?_⟩
          · rcases hfit''.hsupp with h | h | h
            · exact Or.inl h
            · exact Or.inr (Or.inl h)
            · rcases Finset.mem_insert.mp h with h0 | h0
              · exact absurd h0 hnec
              · exact Or.inr (Or.inr h0)
          · intro cc hcc
            have hfree := hfit''.hcells cc hcc
            refine ⟨?_, hfree.2⟩
            rintro (h | h | h)
            · exact hfree.1 (Or.inl h)
            · exact hfree.1 (Or.inr (Or.inl h))
            · exact hfree.1 (Or.inr (Or.inr (Finset.mem_insert_of_mem h)))
        exact ⟨b'', hb''m, sh'', hfitσ, hclean'', hd''⟩
      left
      rcases hpin with hV1 | ⟨hV2, hcorr⟩
      · left
        refine ⟨b'', hb''m, sh'', hfit'', hclean'', ?_⟩
        have := approach_le_of_support hsupc
        omega
      · right; left
        refine ⟨b'', hb''m, sh'', hfit'', hclean'', Or.inr (Or.inr (Or.inl ?_)), ?_⟩
        · rw [hsupc]
          omega
        · rw [hsupc]
          exact hcorr

/-- A shape whose support is pinned bounds its block: every shape's block sits at most
two above its support. -/
theorem block_le_of_support {sh : Shape} {b c : Pos} (h : sh.support b = c) :
    b.y ≤ c.y + 2 := by
  have hy := congrArg Pos.y h
  cases sh <;>
    simp only [Shape.support, Pos.down_y, Pos.side_y] at hy <;> omega

/-- **Killed-block re-fit**, at the post-scaffold state. When a
`Waiting` fit at `σ` is killed by a placement that only grows the scaffold (`hbuilt`
fixes the block set, `hscafsub` grows the scaffold), one of its pillar cells `c` must
have become scaffold. That cell is now solid support, and the block re-fits LOW on it:
as a `StandingDep σ'` resting directly on a fresh cell `c` at plane `c.y + 1` (the gap
and lateral supports, and the diag2 upper cell), or — when only the diag2 lower cell is
fresh and the upper cell stays free — as the `diag1` conversion over it, `PillaredMint
σ'` when clean, the `Waiting σ'` reading excluded outright by `hnw'`. -/
theorem killed_refit {schematic : Finset Pos} {σ σ' : State} {T'' : Finset Pos}
    {b₃ c₃ q₃ : Pos} {sh₃ : Shape}
    (hb₃ : b₃ ∈ T'' \ σ.built)
    (hfit₃ : ShapeFits schematic σ b₃ sh₃)
    (hc₃ : c₃ ∈ sh₃.cells b₃) (hq₃ : q₃ ∈ schematic)
    (hgq₃ : gateBox c₃ q₃) (hq₃nb : q₃ ∉ σ.built)
    (hbuilt : σ'.built = σ.built)
    (hscafsub : σ.scaf ⊆ σ'.scaf)
    (hnw' : ¬ Waiting schematic σ' (T'' \ σ'.built)) :
    ∃ c ∈ sh₃.cells b₃, c ∈ σ'.scaf ∧ c ∉ σ.scaf ∧
      ((∃ h, StandingDep schematic σ' (T'' \ σ'.built) h ∧ h = c.y + 1) ∨
        PillaredMint schematic σ' (T'' \ σ'.built)) := by
  classical
  have hb₃' : b₃ ∈ T'' \ σ'.built := by rw [hbuilt]; exact hb₃
  have hfreshFact : ∀ c ∈ sh₃.cells b₃, c ∈ σ'.scaf → c ∉ σ.scaf := by
    intro c hc _ hcs0
    exact (hfit₃.hcells c hc).1 (Or.inr (Or.inr hcs0))
  -- the kill forces one of the fit's cells to have become scaffold; else it survives
  have hfresh : ∃ c ∈ sh₃.cells b₃, c ∈ σ'.scaf := by
    by_contra hcon
    push Not at hcon
    refine hnw' ⟨b₃, hb₃', sh₃, ⟨hfit₃.hdir, ?_, ?_⟩, c₃, hc₃, q₃, hq₃, hgq₃, ?_⟩
    · rcases hfit₃.hsupp with h | h | h
      · exact Or.inl h
      · exact Or.inr (Or.inl (by rw [hbuilt]; exact h))
      · exact Or.inr (Or.inr (hscafsub h))
    · intro cc hcc
      have hfree := hfit₃.hcells cc hcc
      refine ⟨?_, hfree.2⟩
      rintro (h | h | h)
      · exact hfree.1 (Or.inl h)
      · exact hfree.1 (Or.inr (Or.inl (by rw [hbuilt] at h; exact h)))
      · exact hcon cc hcc h
    · rw [hbuilt]; exact hq₃nb
  cases sh₃ with
  | direct => obtain ⟨c, hc, -⟩ := hfresh; simp [Shape.cells] at hc
  | lateral d => obtain ⟨c, hc, -⟩ := hfresh; simp [Shape.cells] at hc
  | gap =>
    obtain ⟨c, hc, hcs⟩ := hfresh
    simp only [Shape.cells, List.mem_singleton] at hc
    subst hc
    refine ⟨b₃.down, by simp [Shape.cells], hcs,
      hfreshFact b₃.down (by simp [Shape.cells]) hcs, Or.inl ⟨b₃.y, ?_, ?_⟩⟩
    · exact ⟨b₃, hb₃', Shape.direct, ⟨trivial, Or.inr (Or.inr hcs),
        fun cc hcc => absurd hcc (by simp [Shape.cells])⟩, rfl, hcs, rfl⟩
    · simp only [Pos.down_y]; omega
  | diag1 d =>
    have hd : d ∈ dirs := hfit₃.hdir
    obtain ⟨c, hc, hcs⟩ := hfresh
    simp only [Shape.cells, List.mem_singleton] at hc
    subst hc
    refine ⟨b₃.side d, by simp [Shape.cells], hcs,
      hfreshFact (b₃.side d) (by simp [Shape.cells]) hcs, Or.inl ⟨b₃.y + 1, ?_, ?_⟩⟩
    · exact ⟨b₃, hb₃', Shape.lateral d, ⟨hd, Or.inr (Or.inr hcs),
        fun cc hcc => absurd hcc (by simp [Shape.cells])⟩, rfl, hcs, rfl⟩
    · simp only [Pos.side_y]
  | diag2 d =>
    have hd : d ∈ dirs := hfit₃.hdir
    obtain ⟨c, hc, hcs⟩ := hfresh
    simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
    rcases hc with rfl | rfl
    · -- the lower cell `(b₃.side d).down` is fresh
      by_cases hup : σ'.solid (b₃.side d)
      · -- the upper cell is solid too — a fresh scaffold cell — so `b₃` laterals onto it
        have hupfree := hfit₃.hcells (b₃.side d) (by simp [Shape.cells])
        have hupscaf : b₃.side d ∈ σ'.scaf := by
          rcases hup with h | h | h
          · exact absurd (Or.inl h) hupfree.1
          · rw [hbuilt] at h; exact absurd (Or.inr (Or.inl h)) hupfree.1
          · exact h
        refine ⟨b₃.side d, by simp [Shape.cells], hupscaf,
          hfreshFact (b₃.side d) (by simp [Shape.cells]) hupscaf,
          Or.inl ⟨b₃.y + 1, ?_, ?_⟩⟩
        · exact ⟨b₃, hb₃', Shape.lateral d, ⟨hd, Or.inr (Or.inr hupscaf),
            fun cc hcc => absurd hcc (by simp [Shape.cells])⟩, rfl, hupscaf, rfl⟩
        · simp only [Pos.side_y]
      · -- the upper cell stays free — `b₃` re-fits `diag1` over the fresh lower cell
        have hupns : (b₃.side d) ∉ schematic :=
          (hfit₃.hcells (b₃.side d) (by simp [Shape.cells])).2
        have hfitσ' : ShapeFits schematic σ' b₃ (Shape.diag1 d) :=
          ⟨hd, Or.inr (Or.inr hcs), fun cc hcc => by
            simp only [Shape.cells, List.mem_singleton] at hcc
            subst hcc
            exact ⟨hup, hupns⟩⟩
        refine ⟨(b₃.side d).down, by simp [Shape.cells], hcs,
          hfreshFact (b₃.side d).down (by simp [Shape.cells]) hcs, ?_⟩
        by_cases hcl : ∀ cc ∈ (Shape.diag1 d).cells b₃, ∀ q ∈ schematic,
            gateBox cc q → q ∈ σ'.built
        · exact Or.inr ⟨b₃, hb₃', Shape.diag1 d, hfitσ', hcl, by simp [Shape.cells]⟩
        · push Not at hcl
          obtain ⟨cc, hcc, q, hq, hgq, hqnb⟩ := hcl
          exact absurd ⟨b₃, hb₃', Shape.diag1 d, hfitσ', cc, hcc, q, hq, hgq, hqnb⟩ hnw'
    · -- the upper cell `b₃.side d` is fresh — `b₃` laterals directly onto it
      refine ⟨b₃.side d, by simp [Shape.cells], hcs,
        hfreshFact (b₃.side d) (by simp [Shape.cells]) hcs, Or.inl ⟨b₃.y + 1, ?_, ?_⟩⟩
      · exact ⟨b₃, hb₃', Shape.lateral d, ⟨hd, Or.inr (Or.inr hcs),
          fun cc hcc => absurd hcc (by simp [Shape.cells])⟩, rfl, hcs, rfl⟩
      · simp only [Pos.side_y]

/-- **The double-transition kill.** The gap serve places both the block `b` and the gap
scaffold `b.down` in one step. A slice's dirty fit that the pre-state carried resolves at
the composite state one of two ways: the fresh scaffold killed it (a pillar cell became
`b.down`, so the block re-fits a plane lower — `killed_refit` at the block state), or the
fresh block cleaned it (`b` filled the dirty gate box, so `born_support_gated` pins the
block within two of `b` and `¬ Waiting` at the composite state forces the surviving fit
clean). Either way the slice re-resolves as a standing dependent at `b.y` or a pillared
mint within one of the anchor. `b₃ ≠ b` (`hb₃ne`) since the block re-fit witness must
survive `b`'s placement. -/
theorem killed_refit_blk {schematic : Finset Pos} {σ : State} {T'' : Finset Pos}
    {b b₃ c₃ q₃ f : Pos} {sh₃ : Shape}
    (hgs : GateSound schematic σ)
    (hbs : b ∈ schematic) (hbnb : b ∉ σ.built) (hb0 : 0 ≤ b.y)
    (hbdnb : b.down ∉ σ.scaf)
    (hlev : ∀ p ∈ T'', p.y = lvl T'')
    (hb₃ : b₃ ∈ T'' \ σ.built) (hb₃ne : b₃ ∉ insert b σ.built)
    (hfit₃ : ShapeFits schematic σ b₃ sh₃)
    (hc₃ : c₃ ∈ sh₃.cells b₃) (hq₃ : q₃ ∈ schematic)
    (hgq₃ : gateBox c₃ q₃) (hq₃nb : q₃ ∉ σ.built)
    (hnw' : ¬ Waiting schematic (⟨insert b σ.built, insert b.down σ.scaf, f⟩ : State)
      (T'' \ insert b σ.built)) :
    (∃ h, StandingDep schematic (⟨insert b σ.built, insert b.down σ.scaf, f⟩ : State)
        (T'' \ insert b σ.built) h ∧ h ≤ b.y + 1) ∨
      (lvl T'' ≤ b.y + 2 ∧ PillaredMint schematic
        (⟨insert b σ.built, insert b.down σ.scaf, f⟩ : State) (T'' \ insert b σ.built)) := by
  classical
  have hb₃T'' : b₃ ∈ T'' := (Finset.mem_sdiff.mp hb₃).1
  have hlevb₃ : b₃.y = lvl T'' := hlev b₃ hb₃T''
  have hb₃base : b₃ ∈ T'' \ insert b σ.built := Finset.mem_sdiff.mpr ⟨hb₃T'', hb₃ne⟩
  by_cases hqb : q₃ ∈ insert b σ.built
  · -- cleaned by the fresh block `b`
    right
    have hqbb : q₃ = b := (Finset.mem_insert.mp hqb).resolve_right hq₃nb
    subst q₃
    have hc₃y : b.y + 1 ≤ c₃.y := by
      obtain ⟨cc, hcc, harm⟩ := hgq₃
      have hccy : cc.y = c₃.y := by rcases hcc with rfl | ⟨d, hd, rfl⟩ <;> simp [Pos.side_y]
      rcases harm with h | h <;>
        · have h2 := congrArg Pos.y h
          simp only [Pos.down_y] at h2
          omega
    have hcle : c₃.y ≤ b₃.y := Shape.cells_y_le hc₃
    have hb₃yge : b.y + 1 ≤ b₃.y := by omega
    have hnobd : b.down ∉ sh₃.cells b₃ := by
      intro hbd
      have := cells_y_ge hbd
      simp only [Pos.down_y] at this
      omega
    have hsuppbase : (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid (sh₃.support b₃) := by
      rcases hfit₃.hsupp with h | h | h
      · exact Or.inl h
      · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
      · exact Or.inr (Or.inr h)
    have hbnd : b₃.y ≤ b.y + 2 := by
      by_contra hcon
      exact born_support_gated hgs hbs hbnb hb0 hsuppbase hc₃ hgq₃ (by omega)
    have hfitσ₂ : ShapeFits schematic
        (⟨insert b σ.built, insert b.down σ.scaf, f⟩ : State) b₃ sh₃ := by
      refine ⟨hfit₃.hdir, ?_, ?_⟩
      · rcases hfit₃.hsupp with h | h | h
        · exact Or.inl h
        · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
        · exact Or.inr (Or.inr (Finset.mem_insert_of_mem h))
      · intro c hc
        have hfree := hfit₃.hcells c hc
        refine ⟨?_, hfree.2⟩
        rintro (h | h | h)
        · exact hfree.1 (Or.inl h)
        · rcases Finset.mem_insert.mp h with rfl | h
          · exact hfree.2 hbs
          · exact hfree.1 (Or.inr (Or.inl h))
        · rcases Finset.mem_insert.mp h with rfl | h
          · exact hnobd hc
          · exact hfree.1 (Or.inr (Or.inr h))
    have hcln : ∀ c ∈ sh₃.cells b₃, ∀ q ∈ schematic, gateBox c q → q ∈ insert b σ.built := by
      intro c hc q hq hgq
      by_contra hqnb
      exact hnw' ⟨b₃, hb₃base, sh₃, hfitσ₂, c, hc, q, hq, hgq, hqnb⟩
    exact ⟨by omega, b₃, hb₃base, sh₃, hfitσ₂, hcln,
      fun hnil => absurd (hnil ▸ hc₃) (by simp)⟩
  · -- dirty still at the block state; the fresh scaffold kills it
    have hfitb : ShapeFits schematic (⟨insert b σ.built, σ.scaf, f⟩ : State) b₃ sh₃ := by
      refine ⟨hfit₃.hdir, ?_, ?_⟩
      · rcases hfit₃.hsupp with h | h | h
        · exact Or.inl h
        · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
        · exact Or.inr (Or.inr h)
      · intro c hc
        have hfree := hfit₃.hcells c hc
        refine ⟨?_, hfree.2⟩
        rintro (h | h | h)
        · exact hfree.1 (Or.inl h)
        · rcases Finset.mem_insert.mp h with rfl | h
          · exact hfree.2 hbs
          · exact hfree.1 (Or.inr (Or.inl h))
        · exact hfree.1 (Or.inr (Or.inr h))
    obtain ⟨c, hc, hcscaf, hcns, harm⟩ :=
      killed_refit (σ := (⟨insert b σ.built, σ.scaf, f⟩ : State))
        (σ' := (⟨insert b σ.built, insert b.down σ.scaf, f⟩ : State))
        hb₃base hfitb hc₃ hq₃ hgq₃ hqb rfl (Finset.subset_insert _ _) hnw'
    have hcbd : c = b.down := (Finset.mem_insert.mp hcscaf).resolve_right hcns
    rcases harm with ⟨h, hSD', hh⟩ | hpm
    · left
      refine ⟨h, hSD', ?_⟩
      rw [hh, hcbd]
      simp only [Pos.down_y]
      omega
    · right
      refine ⟨?_, hpm⟩
      have := cells_y_ge (hcbd ▸ hc)
      simp only [Pos.down_y] at this
      omega

/-- **The gap dependent's follow-up residency certificate** (`braid_mint`'s `hblk`). The
gap serve is the DOUBLE transition — the block `b` is placed AND the gap scaffold `b.down`
laid, the player footed at `b.up` — so residency is re-established at the composite state
`⟨insert b σ.built, insert b.down σ.scaf, b.up⟩`, exit at the pillar top. The exit head is
the block's own leave corridor lifted across the two fresh cells (both below the exit
plane: the block one under it, the scaffold two under). The mint arms compose the block
placement (`block_resident_dispatch` at the scaffold state) over the scaffold birth (the
mint bound derived from the topmost selection — any fit the fresh scaffold enables sits
within one of the anchor). The standing arm bounds low witnesses by the level discipline,
splits the scaffold-born standing dependent off (`mint_standing_bound`), and re-fits the
`Waiting` flip through the double-transition kill (`killed_refit_blk`); a standing
dependent above the mint level is a freshly-gated slice (`b` its last gate), served by the
seed shape resting on the just-placed block (`shape_fresh`, the window arm). -/
theorem ResidentCert.filter_completion_blk {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hT : T ∈ remaining) (hbT : b ∈ T) (hbnb : b ∉ σ.built)
    (hfit : ShapeFits schematic σ b Shape.gap)
    (hclean : ∀ cc ∈ Shape.gap.cells b, ∀ q ∈ schematic, gateBox cc q → q ∈ σ.built)
    (htop : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ SealedOn σ remaining T' → ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ GapSeeded Ext schematic slices T' →
      Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T)
    (htopGS : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ SealedOn σ remaining T' → ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      GapSeeded Ext schematic slices T' →
      Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T)
    (hescbcol : Escape Ext σ (b.y + 1) b.col) :
    ResidentCert Ext schematic slices remaining
      (windowStep (W.filter (fun q => q.y = b.y)) b) (b.y + 1) (b.y + 2)
      ⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ := by
  classical
  have hTs : T ∈ slices := hW.rsub T hT
  have hbs : b ∈ schematic := (hgood T hTs).sub b hbT
  have hby : b.y = lvl T := (hgood T hTs).lvl_lev b hbT
  have hb0 : 0 ≤ b.y := habove b hbs
  have hbscaf : b ∉ σ.scaf := fun h => hW.inv.scafFree b h hbs
  have hbscaf_s : b ∉ insert b.down σ.scaf := by
    intro h
    rcases Finset.mem_insert.mp h with h | h
    · exact absurd (congrArg Pos.y h) (by simp only [Pos.down_y]; omega)
    · exact hbscaf h
  have hcfree : freeCell schematic σ b.down := hfit.hcells b.down (by simp [Shape.cells])
  have hbdnb : b.down ∉ σ.scaf := fun h => hcfree.1 (Or.inr (Or.inr h))
  have hlev' : ∀ T' ∈ remaining, ∀ p ∈ T', p.y = lvl T' :=
    fun U hU => (hgood U (hW.rsub U hU)).lvl_lev
  have hclosed' : ∀ T' ∈ remaining, ∀ a ∈ T', ∀ q ∈ schematic, q.y = a.y →
      (∃ d ∈ dirs, q = a.side d) → q ∈ T' :=
    fun U hU => (hgood U (hW.rsub U hU)).closed
  -- the exit corridor, lifted across the two fresh cells (both below the exit plane)
  have hE2 : Escape Ext (⟨insert b σ.built, insert b.down σ.scaf, b.up⟩ : State)
      (b.y + 1) b.col := by
    refine escape_mono_built_below ?_ hescbcol
    intro p hp hpn
    rcases Finset.mem_insert.mp hp with rfl | h
    · omega
    · exact absurd h hpn
  -- gate soundness at the scaffold state (the fresh scaffold cell is clean)
  have hGSs : GateSound schematic (⟨σ.built, insert b.down σ.scaf, b.down.up⟩ : State) := by
    intro s hs q hq hgq
    rcases hs with hs | hs
    · exact hW.inv.gateSound s (Or.inl hs) q hq hgq
    · rcases Finset.mem_insert.mp hs with rfl | hs
      · exact hclean b.down (by simp [Shape.cells]) q hq hgq
      · exact hW.inv.gateSound s (Or.inr hs) q hq hgq
  -- the scaffold-birth bound: any fit the fresh scaffold enables sits within the anchor
  have hbound : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic (⟨σ.built, insert b.down σ.scaf, b.down.up⟩ : State) (T' \ σ.built) →
      (¬ Waiting schematic σ (T' \ σ.built) → Pillared schematic σ (T' \ σ.built) →
        lvl T' ≤ lvl T) →
      PillaredMint schematic (⟨σ.built, insert b.down σ.scaf, b.down.up⟩ : State)
        (T' \ σ.built) →
      lvl T' ≤ b.y + 1 := by
    intro T' hT'r hg hnw_s hsel hpm_s
    obtain ⟨b'', hb''m, sh'', hfit_s, hclean'', hcells''⟩ := hpm_s
    have hb''T' : b'' ∈ T' := (Finset.mem_sdiff.mp hb''m).1
    have hlevb'' : b''.y = lvl T' := (hgood T' (hW.rsub T' hT'r)).lvl_lev b'' hb''T'
    have hsuppub : b''.y ≤ (sh''.support b'').y + 2 := by
      cases sh'' <;> simp only [Shape.support, Pos.down_y, Pos.side_y] <;> omega
    by_cases hsupd : sh''.support b'' = b.down
    · rw [hsupd] at hsuppub
      simp only [Pos.down_y] at hsuppub
      omega
    · by_cases hcelld : b.down ∈ sh''.cells b''
      · have := cells_y_ge hcelld
        simp only [Pos.down_y] at this
        omega
      · have hfitσ : ShapeFits schematic σ b'' sh'' := by
          refine ⟨hfit_s.hdir, ?_, ?_⟩
          · rcases hfit_s.hsupp with h | h | h
            · exact Or.inl h
            · exact Or.inr (Or.inl h)
            · rcases Finset.mem_insert.mp h with heq | h
              · exact absurd heq hsupd
              · exact Or.inr (Or.inr h)
          · intro c hc
            have hfree := hfit_s.hcells c hc
            refine ⟨?_, hfree.2⟩
            rintro (h | h | h)
            · exact hfree.1 (Or.inl h)
            · exact hfree.1 (Or.inr (Or.inl h))
            · exact hfree.1 (Or.inr (Or.inr (Finset.mem_insert_of_mem h)))
        have hpmσ : PillaredMint schematic σ (T' \ σ.built) :=
          ⟨b'', hb''m, sh'', hfitσ, hclean'', hcells''⟩
        by_cases hwσ : Waiting schematic σ (T' \ σ.built)
        · obtain ⟨b₃, hb₃, sh₃, hfit₃, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩ := hwσ
          by_cases hbd3 : b.down ∈ sh₃.cells b₃
          · have hb₃y : b₃.y = lvl T' :=
              (hgood T' (hW.rsub T' hT'r)).lvl_lev b₃ (Finset.mem_sdiff.mp hb₃).1
            have := cells_y_ge hbd3
            simp only [Pos.down_y] at this
            omega
          · exfalso
            apply hnw_s
            refine ⟨b₃, hb₃, sh₃, ⟨hfit₃.hdir, ?_, ?_⟩, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩
            · rcases hfit₃.hsupp with h | h | h
              · exact Or.inl h
              · exact Or.inr (Or.inl h)
              · exact Or.inr (Or.inr (Finset.mem_insert_of_mem h))
            · intro cc hcc
              have hfree := hfit₃.hcells cc hcc
              refine ⟨?_, hfree.2⟩
              rintro (h | h | h)
              · exact hfree.1 (Or.inl h)
              · exact hfree.1 (Or.inr (Or.inl h))
              · rcases Finset.mem_insert.mp h with rfl | h
                · exact hbd3 hcc
                · exact hfree.1 (Or.inr (Or.inr h))
        · have := hsel hwσ hpmσ.toPillared
          omega
  refine ⟨b.up, Climb.refl, le_refl _, by simp only [Pos.up_y]; omega,
    ?_, ?_, ?_, by rw [Pos.up_col, Pos.up_y]; exact hE2⟩
  · -- S1: the standing conjunct
    rintro T'' hT''r hg'' hns'' hnw'' hnh'' hnf'' ⟨hpl, hSD⟩
    have hlevT'' : ∀ p ∈ T'', p.y = lvl T'' := (hgood T'' (hW.rsub T'' hT''r)).lvl_lev
    have hpl_ub : hpl ≤ lvl T'' + 1 := by
      obtain ⟨bw, hbwR, shw, -, -, -, hplw⟩ := hSD
      have hbwy : bw.y = lvl T'' := hlevT'' bw (Finset.mem_sdiff.mp hbwR).1
      subst hplw
      cases shw <;> simp only [standingPlane] <;> omega
    by_cases hlvl : lvl T'' ≤ b.y
    · exact Or.inr (Or.inl ⟨hpl, hSD, by simp only [Pos.up_y]; omega⟩)
    · push Not at hlvl
      rcases mint_standing_bound (σ := (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
          (c := b.down) (f := b.up) hSD with hbeq | hSDb
      · refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
        simp only [Pos.down_y] at hbeq
        simp only [Pos.up_y]
        omega
      · obtain ⟨bw, hbwR, shw, hfitw, hcellsw, hsupw, hplw⟩ := hSDb
        have hbwR' : bw ∈ T'' \ σ.built := Finset.mem_sdiff.mpr
          ⟨(Finset.mem_sdiff.mp hbwR).1,
            fun h => (Finset.mem_sdiff.mp hbwR).2 (Finset.mem_insert_of_mem h)⟩
        have hpre : StandingDep schematic σ (T'' \ σ.built) hpl :=
          ⟨bw, hbwR', shw, ⟨hfitw.hdir, Or.inr (Or.inr hsupw),
            fun cc hcc => absurd (hcellsw ▸ hcc) (by simp)⟩,
            hcellsw, hsupw, hplw⟩
        have hbnotT'' : b ∉ T'' := by
          have hTne : T ≠ T'' := fun heq => by rw [heq] at hby; omega
          exact Finset.disjoint_left.mp (hW.rdisj.forall hT hT''r hTne) hbT
        have hnsσ : ¬ SealedOn σ remaining T'' := by
          rintro ⟨C, hC, hcne, ⟨q, hq, hqb⟩, p, hp, hd⟩
          exact hns'' ⟨C, hC, hcne, ⟨q, hq, Finset.mem_insert_of_mem hqb⟩, p, hp, hd⟩
        have hnfσ : ¬ Frozen Ext schematic slices remaining σ.built T'' :=
          fun hF => hnf'' (Frozen.insert_of_notMem hbnotT'' hF)
        by_cases hwσ : Waiting schematic σ (T'' \ σ.built)
        · obtain ⟨b₃, hb₃, sh₃, hfit₃, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩ := hwσ
          have hb₃ne : b₃ ∉ insert b σ.built := by
            intro h
            rcases Finset.mem_insert.mp h with rfl | h
            · have := hlevT'' b₃ (Finset.mem_sdiff.mp hb₃).1
              omega
            · exact (Finset.mem_sdiff.mp hb₃).2 h
          rcases killed_refit_blk hW.inv.gateSound hbs hbnb hb0 hbdnb hlevT'' hb₃ hb₃ne
              hfit₃ hc₃ hq₃ hgq₃ hq₃nb hnw'' with ⟨h, hSD', hh⟩ | ⟨hbnd, hpm⟩
          · exact Or.inr (Or.inl ⟨h, hSD', by simp only [Pos.up_y]; omega⟩)
          · exact Or.inr (Or.inr ⟨by omega, hpm⟩)
        · -- ¬Waiting σ: `T''` cannot be gated over `σ.built` (htop/htopGS would force
          -- `lvl T'' ≤ lvl T`), so `b` is its last gate. The seed shape rests on the
          -- just-placed `b` and delivers through the window arm — the freshly-unlocked
          -- form (`shape_fresh`); a dirty seed would be `Waiting` at the block state,
          -- against `hnw''`.
          have hgσ : ¬ Gates schematic σ.built T'' := by
            intro hg
            have : lvl T'' ≤ lvl T := by
              by_cases hgs : GapSeeded Ext schematic slices T''
              · exact htopGS T'' hT''r hg hnsσ hwσ hnh'' hnfσ hgs hpre.toPillared
              · exact htop T'' hT''r hg hnsσ hwσ hnh'' hnfσ hgs hpre.toPillared
            omega
          have huntouched : ¬ Begun σ T'' := fun h => hgσ (hW.begunGates T'' hT''r h)
          obtain ⟨b₂, hb₂, q, hq, hgb, hqnb⟩ :
              ∃ b₂ ∈ T'', ∃ q ∈ schematic, gateBox b₂ q ∧ q ∉ σ.built := by
            exact not_gates_box hgσ
          have hqb : q = b := by
            rcases Finset.mem_insert.mp (hg''.1 b₂ hb₂ q hq hgb) with h | h
            · exact h
            · exact absurd h hqnb
          subst hqb
          have hshield : ∀ c, gateBox c q →
              ¬ (⟨insert q σ.built, insert q.down σ.scaf, q.up⟩ : State).solid c := by
            intro c hgc
            have hcy := gateBox_strictly_below hgc
            rintro (h | h | h)
            · have := hb0; omega
            · rcases Finset.mem_insert.mp h with rfl | h
              · omega
              · exact hqnb (hW.inv.gateSound c (Or.inl h) q hbs hgc)
            · rcases Finset.mem_insert.mp h with rfl | h
              · simp only [Pos.down_y] at hcy; omega
              · exact hqnb (hW.inv.gateSound c (Or.inr h) q hbs hgc)
          have hgatesolid : ∀ b' ∈ T'', ∀ q' ∈ schematic, gateBox b' q' →
              (⟨insert q σ.built, insert q.down σ.scaf, q.up⟩ : State).solid q' :=
            fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg''.1 b' hb' q' hq' hgq'))
          have hqsolid : (⟨insert q σ.built, insert q.down σ.scaf, q.up⟩ : State).solid q :=
            Or.inr (Or.inl (Finset.mem_insert_self _ _))
          obtain ⟨b₃, hb₃, sh₃, hfit₃, hsupp₃⟩ :=
            shape_fresh hgatesolid (hgood T'' (hW.rsub T'' hT''r)).closed hshield hb₂
              hqsolid hgb
          have hb₃nb : b₃ ∉ insert q σ.built := by
            intro h
            rcases Finset.mem_insert.mp h with rfl | h
            · exact hbnotT'' hb₃
            · exact huntouched ⟨b₃, hb₃, h⟩
          by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q' ∈ schematic, gateBox c q' →
              q' ∈ insert q σ.built
          · refine Or.inl (Or.inr (Or.inl ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃,
              hfit₃, hcl, Or.inl ?_, ?_⟩))
            · rw [hsupp₃]; exact mem_windowStep_self
            · rw [hsupp₃]; exact hE2
          · exfalso
            apply hnw''
            push Not at hcl
            obtain ⟨c, hc', q', hq', hgq', hq'nb⟩ := hcl
            exact ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃, hfit₃, c, hc', q', hq', hgq',
              hq'nb⟩
  · -- M1: the non-gap-seeded mint arm
    intro T'' hT''r hg'' hns'' hnw'' hnh'' hnf'' hngs'' hpil''
    rcases block_resident_dispatch (σ := (⟨σ.built, insert b.down σ.scaf, b.down.up⟩ : State))
        (w := b) (Q := fun U => ¬ GapSeeded Ext schematic slices U)
        (P' := windowStep (W.filter (fun q => q.y = b.y)) b) (B := b.y + 1)
        hGSs hbs hbnb hbscaf_s hb0 (le_refl _) hlev' hclosed' hW.begunGates
        mem_windowStep_self hE2
        (fun T' hT'r hg hnw_s hnsl_s hnh hnf hq hpm_s => Or.inr
          (hbound T' hT'r hg hnw_s
            (fun hnwσ hpil => htop T' hT'r hg hnsl_s hnwσ hnh hnf hq hpil) hpm_s))
        T'' hT''r hg'' hns'' hnw'' hnh'' hnf'' hngs'' hpil'' with hD | hb'
    · exact Or.inl hD
    · exact Or.inr (Or.inl (by simp only [Pos.up_y]; omega))
  · -- M2: the gap-seeded mint arm
    intro T'' hT''r hg'' hns'' hnw'' hnh'' hnf'' hgs'' hpil''
    rcases block_resident_dispatch (σ := (⟨σ.built, insert b.down σ.scaf, b.down.up⟩ : State))
        (w := b) (Q := fun U => GapSeeded Ext schematic slices U)
        (P' := windowStep (W.filter (fun q => q.y = b.y)) b) (B := b.y + 2)
        hGSs hbs hbnb hbscaf_s hb0 (by omega) hlev' hclosed' hW.begunGates
        mem_windowStep_self hE2
        (fun T' hT'r hg hnw_s hnsl_s hnh hnf hq hpm_s => Or.inr
          (by have := hbound T' hT'r hg hnw_s
                (fun hnwσ hpil => htopGS T' hT'r hg hnsl_s hnwσ hnh hnf hq hpil) hpm_s
              omega))
        T'' hT''r hg'' hns'' hnw'' hnh'' hnf'' hgs'' hpil'' with hD | hb'
    · exact Or.inl hD
    · exact Or.inr (by omega)

/-- **The leave corridor of an unentered slice, at a chosen cell.** For any cell `w` of a
still-unentered pending slice `T`, the exterior floods to `T`'s own leave-rank column
(`hrkL` supplies the rank; `psound` keeps every earlier-ranked slice unbuilt, so the
static flood is live) and walks the slice's open top to `w`'s column at plane `lvl T + 1`.
This is the corridor `braid_mint`'s exit run and the gap dependent's follow-up certificate
(`filter_completion_blk`'s `hescbcol`) both consume — one derivation, both sites. -/
theorem slice_leave_escape {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {T : Finset Pos} {w : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hT : T ∈ remaining) (hwT : w ∈ T) (_hnbeg : ¬ Begun σ T) :
    Escape Ext σ (lvl T + 1) w.col :=
  slice_leave_escape_pending habove hext hgood hconnS hrkL hW hT hwT

/-- **The co-level lateral standing dependent delivers as a parked-pillar-pin rider.** A
standing dependent whose plane sits one above its slice's level (a lateral standing form,
`h = lvl T + 1`) is served by `ContB`'s pin arm: the bearer slice is still pending, so its
own leave rank floods the exterior to the bearer block's column (`slice_leave_escape`), one
cardinal step reaches the lateral support's column (open above by the bearer's sky box), and
the standing shape pins at `(support).y + 1 = lvl T + 1`. The corridor is scaffold-blind and
the support only accretes, so it rides any state that grows the scaffold below (`σ'.built =
σ.built`, `σ.scaf ⊆ σ'.scaf`) — the mint arm's single fresh scaffold cell. -/
theorem contB_colevel_standing {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ σ' : State}
    {T : Finset Pos} {h : ℤ} {P : Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hT : T ∈ remaining) (hnbeg : ¬ Begun σ T)
    (hpre : StandingDep schematic σ (T \ σ.built) h) (hlat : h = lvl T + 1)
    (hbuilt : σ'.built = σ.built) (hscaf : σ.scaf ⊆ σ'.scaf) :
    ContB Ext schematic σ' h P (T \ σ'.built) := by
  classical
  obtain ⟨b', hb', sh', hfit', hcells', hsup', hpl'⟩ := hpre
  have hTs : T ∈ slices := hW.rsub T hT
  have hb'T : b' ∈ T := (Finset.mem_sdiff.mp hb').1
  have hb'nb : b' ∉ σ.built := (Finset.mem_sdiff.mp hb').2
  have hb'schem : b' ∈ schematic := (hgood T hTs).sub b' hb'T
  have hb'y : b'.y = lvl T := (hgood T hTs).lvl_lev b' hb'T
  cases sh' with
  | direct => simp only [hpl', standingPlane] at hlat; omega
  | gap => simp [Shape.cells] at hcells'
  | diag1 d => simp [Shape.cells] at hcells'
  | diag2 d => simp [Shape.cells] at hcells'
  | lateral d' =>
    have hd' : d' ∈ dirs := hfit'.hdir
    have hbT' : b' ∈ T \ σ'.built := by rw [hbuilt]; exact hb'
    have hescb' : Escape Ext σ (lvl T + 1) b'.col :=
      slice_leave_escape habove hext hgood hconnS hrkL hW hT hb'T hnbeg
    have hsky' : ∀ p, skyBox b' p → ¬ σ.solid p :=
      hW.inv.openSky habove b' hb'schem hb'nb
    have hup : ¬ σ.solid (b'.side d').up := hsky' _ (skyBox_side_up b' hd')
    have hupup : ¬ σ.solid (b'.side d').up.up := hsky' _ (skyBox_side_upUp b' hd')
    have hsy : (b'.side d').y = lvl T := by simp only [Pos.side_y]; exact hb'y
    have h0T : 0 ≤ lvl T := by have := habove b' hb'schem; omega
    have hopen : openCol σ (lvl T + 1) (b'.side d').col := by
      refine ⟨by omega, ?_, ?_⟩
      · rw [colPos_up_of_lev hsy]
        exact fun hb => hup (Or.inr (Or.inl hb))
      · rw [colPos_upup_of_lev hsy]
        exact fun hb => hupup (Or.inr (Or.inl hb))
    have hesc_supp : Escape Ext σ (lvl T + 1) (b'.side d').col :=
      .step hescb' (colAdj_side b' hd') hopen
    refine ⟨b', hbT', Shape.lateral d',
      ⟨hd', State.solid_mono hbuilt.symm.subset hscaf hfit'.hsupp,
        fun c hc => by simp [Shape.cells] at hc⟩,
      fun c hc => by simp [Shape.cells] at hc,
      Or.inr (Or.inr (Or.inl ?_)), ?_⟩
    · show ((Shape.lateral d').support b').y + 1 = h
      simp only [Shape.support, hlat, Pos.side_y]
      omega
    · show Escape Ext σ' h ((Shape.lateral d').support b').col
      simp only [Shape.support, hlat]
      exact Escape.scaf_indifferent hbuilt hesc_supp

/-- **The mint's porch corridor.** The slice's own peel-rank access flood, walked to a
column cardinally beside the entry block: the walk-in leg of the exit route and the
corridor the pillar item's post-state certificate carries at the block's plane. Both are
downstream of the peel invariant alone — no exit plane is consulted. -/
theorem mint_porch {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    {b : Pos}
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed)
    (hT : T ∈ remaining) (hbT : b ∈ T) (hnbeg : ¬ Begun σ T) (h0T : 0 ≤ lvl T) :
    ∃ n, colAdj n b.col ∧ Escape Ext σ (lvl T) n := by
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hTsub : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hTun : ∀ p ∈ T, p ∉ σ.built := fun p hp hpb => hnbeg ⟨p, hp, hpb⟩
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
  exact porch_exists hW.inv.gateSound hext h0T hTsub hTlev
    hTun hqT (hconnS T hTs qT hqT b hbT) hescT

/-- **The pillar item, assembled** — the record `stepPillar` consumes, built from the
mint's own data once a route to the fit's base cell is in hand. Every certificate the
record carries is route-blind: the post-state exit stands atop the fresh cell, the
corridor beside it is the slice's peel porch (`mint_porch`) at the block's plane, and the
diagonal arms' upper corridor is its leave rank (`slice_leave_escape`) — so the two ways
in (the exit walk-in and the base route) share this whole assembly. `htop` is the
topmost-owed selection over the IMPRINT-GATED population only (suspended mints are exempt
in the trigger, and the `Waiting` flips the mint itself causes are self-bounding —
`mint_born_delivered`); `hblk` is the gap dependent's follow-up certificate. -/
theorem braid_mint_item {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    {b : Pos} {sh : Shape}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hT : T ∈ remaining) (hbT : b ∈ T) (hbnb : b ∉ σ.built)
    (hnbeg : ¬ Begun σ T)
    (hgT : Gates schematic σ.built T)
    (heligT : PeelEligibleB Ext schematic slices remaining T)
    (hnfT : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hnoseal : ∀ C ∈ remaining, C ≠ T → Begun σ C →
      ∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q)
    (hfit : ShapeFits schematic σ b sh)
    (hclean : ∀ cc ∈ sh.cells b, ∀ q ∈ schematic, gateBox cc q → q ∈ σ.built)
    (hcells : sh.cells b ≠ [])
    (hbelow : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T)
    (hmax : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T)
    (htop : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ SealedOn σ remaining T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ GapSeeded Ext schematic slices T' →
      Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T)
    (htopGS : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ SealedOn σ remaining T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      GapSeeded Ext schematic slices T' →
      Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T)
    (hblk : sh = .gap → ResidentCert Ext schematic slices remaining
      (windowStep (W.filter (fun q => q.y = b.y)) b) (b.y + 1) (b.y + 2)
      ⟨insert b σ.built, insert b.down σ.scaf, b.up⟩)
    (hroute : ∀ c₀ ∈ sh.cells b, (∀ c' ∈ sh.cells b, c₀.y ≤ c'.y) →
      PlacedPillarRun Ext schematic σ c₀) :
    ∃ c, PillarConforming Ext schematic slices remaining owed W (b.y + 1) σ T b c sh := by
  classical
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hTsub : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hbs : b ∈ schematic := hTsub b hbT
  have hby : b.y = lvl T := hTlev b hbT
  have hb0 : 0 ≤ b.y := habove b hbs
  have h0T : 0 ≤ lvl T := by omega
  have hbair : ¬ σ.solid b := by
    rintro (h | h | h)
    · omega
    · exact hbnb h
    · exact hW.inv.scafFree b h hbs
  have hsky : ∀ p, skyBox b p → ¬ σ.solid p := hW.inv.openSky habove b hbs hbnb
  have htopsb : b.up ∉ σ.built ∧ b.up.up ∉ σ.built :=
    tops_air_of_unbuilt hW.inv hbs hbnb
  -- the item's own corridors: the peel porch at the block's plane, the leave rank above
  obtain ⟨n, hadjn, hescn⟩ := mint_porch hext hgood hconnS hrkP hW hT hbT hnbeg h0T
  have hescbL : Escape Ext σ (lvl T + 1) b.col :=
    slice_leave_escape habove hext hgood hconnS hrkL hW hT hbT hnbeg
  cases sh with
  | direct => exact absurd hcells (by simp [Shape.cells])
  | lateral d => exact absurd hcells (by simp [Shape.cells])
  | gap =>
    have hcm : b.down ∈ Shape.gap.cells b := by simp [Shape.cells]
    have hclow : ∀ c' ∈ Shape.gap.cells b, b.down.y ≤ c'.y := by
      intro c' hc'
      simp only [Shape.cells, List.mem_singleton] at hc'
      subst hc'
      exact le_refl _
    have hcorr : Escape Ext (⟨σ.built, insert b.down σ.scaf, b.down.up⟩ : State)
        b.y b.col := by
      refine Escape.scaf_indifferent (σ := σ)
        (σ' := ⟨σ.built, insert b.down σ.scaf, b.down.up⟩) rfl ?_
      have hescnb : Escape Ext σ b.y n := hby ▸ hescn
      exact .step hescnb hadjn ⟨by omega, hbnb, htopsb.1⟩
    refine ⟨b.down, {
      toPillarOperational := {
        mem := hT
        block := hbT
        unbuilt := hbnb
        unbeg := hnbeg
        gates := hgT
        elig := heligT
        nf := hnfT
        noseal := fun C hC hne hbeg p hp =>
          gate_disjoint_cols (hnoseal C hC hne hbeg p hp)
        fit := hfit
        clean := hclean
        cellMem := hcm
        cellLow := hclow
        braid := ?_
        route := hroute b.down hcm hclow
        certLe := le_refl _
        guard := mint_guard habove hgood hconnS hW hby hbelow hmax
        esc := ?_
      }
      nosealJ := hnoseal
      escUp := ?_
      escBlk := fun _ _ => hblk rfl
    }⟩
    · intro C hC hne' hbeg
      have := hbelow C hC hne' hbeg
      omega
    · -- the fresh certificate: exit at the pillar top, the peel corridor at its plane
      refine ⟨b.down.up, Climb.refl, le_refl _,
        by simp only [Pos.up_y, Pos.down_y]; omega, ?_, ?_, ?_, ?_⟩
      · -- the standing conjunct: born at the fresh cell's head, or the caller's bound
        rintro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' ⟨hpl, hSD⟩
        rcases mint_standing_bound hSD with hb | hpre
        · refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
          simp only [Pos.up_y, Pos.down_y] at hb ⊢
          omega
        · by_cases hwσ : Waiting schematic σ (T'' \ σ.built)
          · -- the flip: the caller's bound is unavailable; re-fit the killed block low
            obtain ⟨b₃, hb₃, sh₃, hfit₃, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩ := hwσ
            obtain ⟨c, hcmem, hcscaf, hcnscaf, harm⟩ :=
              killed_refit (σ' := ⟨σ.built, insert b.down σ.scaf, b.down.up⟩)
                hb₃ hfit₃ hc₃ hq₃ hgq₃ hq₃nb rfl (Finset.subset_insert _ _) hnw''
            rcases Finset.mem_insert.mp hcscaf with rfl | hc0
            · rcases harm with ⟨h, hSD', hh⟩ | hpm
              · refine Or.inr (Or.inl ⟨h, hSD', ?_⟩)
                simp only [Pos.up_y, Pos.down_y] at hh ⊢
                omega
              · refine Or.inr (Or.inr ⟨?_, hpm⟩)
                have h₃ := (hgood T'' (hW.rsub T'' hT'')).lvl_lev b₃
                  (Finset.mem_sdiff.mp hb₃).1
                have h₄ := cells_y_ge hcmem
                simp only [Pos.down_y] at h₄
                omega
            · exact absurd hc0 hcnscaf
          · -- ¬Waiting: the co-level lateral bearer delivers as a raised ContB pin;
            -- everything at or below `b.y` pins at the exit plane
            have hlvlT'' : lvl T'' ≤ b.y := by
              by_cases hgs : GapSeeded Ext schematic slices T''
              · have := htopGS T'' hT'' hg'' hns'' hwσ hnh'' hnf'' hgs hpre.toPillared
                omega
              · have := htop T'' hT'' hg'' hns'' hwσ hnh'' hnf'' hgs hpre.toPillared
                omega
            have hplle : hpl ≤ lvl T'' + 1 :=
              StandingDep.plane_le (hgood T'' (hW.rsub T'' hT'')).lvl_lev hpre
            by_cases hple : hpl ≤ b.y
            · refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
              simp only [Pos.up_y, Pos.down_y]
              omega
            · refine Or.inl (Or.inr (Or.inl ?_))
              have hpleq : hpl = b.y + 1 := by omega
              have hnbeg'' : ¬ Begun σ T'' := by
                intro hbeg''
                by_cases hTT : T'' = T
                · exact hnbeg (hTT ▸ hbeg'')
                · have := hbelow T'' hT'' hTT hbeg''; omega
              exact contB_colevel_standing habove hext hgood hconnS hrkL hW hT'' hnbeg''
                (hpleq ▸ hpre) (by omega) rfl (Finset.subset_insert _ _)
      · intro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' hngs'' hpil''
        rcases mint_born_delivered (σ := σ) (b := b) (c := b.down) (f := b.down.up)
            (W' := W.filter (fun q => q.y = b.y))
            (fun p hp => (hgood T'' (hW.rsub T'' hT'')).lvl_lev p hp)
            (fun hnwp hpp => by
              have := htop T'' hT'' hg'' (hns'' : ¬ SealedOn σ remaining T'') hnwp
                hnh'' hnf'' hngs'' hpp.toPillared
              simp only [Pos.down_y]
              omega)
            (Or.inl (by simp only [Pos.down_y]; omega))
            hnw'' hpil'' with h | h
        · exact Or.inl h
        · right
          simp only [Pos.up_y, Pos.down_y] at h ⊢
          omega
      · intro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' hgs'' hpil''
        rcases mint_born_delivered (σ := σ) (b := b) (c := b.down) (f := b.down.up)
            (W' := W.filter (fun q => q.y = b.y))
            (fun p hp => (hgood T'' (hW.rsub T'' hT'')).lvl_lev p hp)
            (fun hnwp hpp => by
              have := htopGS T'' hT'' hg'' (hns'' : ¬ SealedOn σ remaining T'') hnwp
                hnh'' hnf'' hgs'' hpp.toPillared
              simp only [Pos.down_y]
              omega)
            (Or.inl (by simp only [Pos.down_y]; omega))
            hnw'' hpil'' with h | h
        · exact Or.inl h
        · right
          simp only [Pos.down_y] at h
          omega
      · rw [Pos.up_col, Pos.down_col,
          show b.down.up.y = b.y from by simp only [Pos.up_y, Pos.down_y]; omega]
        exact hcorr
    · -- the second-cell certificate: vacuous for the singleton pillar
      intro c' hc' hne'
      simp only [Shape.cells, List.mem_singleton] at hc'
      exact absurd hc' hne'
  | diag1 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hcm : b.side d ∈ (Shape.diag1 d).cells b := by simp [Shape.cells]
    have hcfree : freeCell schematic σ (b.side d) := hfit.hcells (b.side d) hcm
    have hstand : σ.solid (b.side d).down := hfit.hsupp
    have hhead1 : ¬ σ.solid (b.side d).up := hsky _ (skyBox_side_up b hd)
    have hhead2 : ¬ σ.solid (b.side d).up.up := hsky _ (skyBox_side_upUp b hd)
    have hclow : ∀ c' ∈ (Shape.diag1 d).cells b, (b.side d).y ≤ c'.y := by
      intro c' hc'
      simp only [Shape.cells, List.mem_singleton] at hc'
      subst hc'
      exact le_refl _
    have hcorr : Escape Ext (⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ : State)
        (b.y + 1) (b.side d).col := by
      refine Escape.scaf_indifferent (σ := σ)
        (σ' := ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩) rfl ?_
      have hescbL' : Escape Ext σ (b.y + 1) b.col := by
        rw [show b.y + 1 = lvl T + 1 by omega]
        exact hescbL
      exact .step hescbL' (colAdj_side b hd)
        ⟨by omega, fun h => hhead1 (Or.inr (Or.inl h)),
          fun h => hhead2 (Or.inr (Or.inl h))⟩
    refine ⟨b.side d, {
      toPillarOperational := {
        mem := hT
        block := hbT
        unbuilt := hbnb
        unbeg := hnbeg
        gates := hgT
        elig := heligT
        nf := hnfT
        noseal := fun C hC hne hbeg p hp =>
          gate_disjoint_cols (hnoseal C hC hne hbeg p hp)
        fit := hfit
        clean := hclean
        cellMem := hcm
        cellLow := hclow
        braid := ?_
        route := hroute (b.side d) hcm hclow
        certLe := le_refl _
        guard := mint_guard habove hgood hconnS hW hby hbelow hmax
        esc := ?_
      }
      nosealJ := hnoseal
      escUp := ?_
      escBlk := ?_
    }⟩
    · intro C hC hne' hbeg
      have := hbelow C hC hne' hbeg
      omega
    · -- the fresh certificate: exit atop the side pillar, the leave corridor beside it
      refine ⟨(b.side d).up, Climb.refl, le_refl _,
        by simp only [Pos.up_y, Pos.side_y]; omega, ?_, ?_, ?_, ?_⟩
      · -- the standing conjunct: born at the fresh cell's head, or the caller's bound
        rintro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' ⟨hpl, hSD⟩
        rcases mint_standing_bound hSD with hb | hpre
        · refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
          simp only [Pos.up_y, Pos.side_y] at hb ⊢
          omega
        · by_cases hwσ : Waiting schematic σ (T'' \ σ.built)
          · -- the flip: the caller's bound is unavailable; re-fit the killed block low
            obtain ⟨b₃, hb₃, sh₃, hfit₃, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩ := hwσ
            obtain ⟨c, hcmem, hcscaf, hcnscaf, harm⟩ :=
              killed_refit (σ' := ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩)
                hb₃ hfit₃ hc₃ hq₃ hgq₃ hq₃nb rfl (Finset.subset_insert _ _) hnw''
            rcases Finset.mem_insert.mp hcscaf with rfl | hc0
            · rcases harm with ⟨h, hSD', hh⟩ | hpm
              · refine Or.inr (Or.inl ⟨h, hSD', ?_⟩)
                simp only [Pos.up_y, Pos.side_y] at hh ⊢
                omega
              · refine Or.inr (Or.inr ⟨?_, hpm⟩)
                have h₃ := (hgood T'' (hW.rsub T'' hT'')).lvl_lev b₃
                  (Finset.mem_sdiff.mp hb₃).1
                have h₄ := cells_y_ge hcmem
                simp only [Pos.side_y] at h₄
                omega
            · exact absurd hc0 hcnscaf
          · -- ¬Waiting: the exit plane `b.y + 1` covers every standing dependent, the
            -- co-level lateral (`hpl = b.y + 1`) included, by the level discipline
            refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
            have hlvlT'' : lvl T'' ≤ b.y := by
              by_cases hgs : GapSeeded Ext schematic slices T''
              · have := htopGS T'' hT'' hg'' hns'' hwσ hnh'' hnf'' hgs hpre.toPillared
                omega
              · have := htop T'' hT'' hg'' hns'' hwσ hnh'' hnf'' hgs hpre.toPillared
                omega
            have hplle : hpl ≤ lvl T'' + 1 :=
              StandingDep.plane_le (hgood T'' (hW.rsub T'' hT'')).lvl_lev hpre
            simp only [Pos.up_y, Pos.side_y]
            omega
      · intro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' hngs'' hpil''
        rcases mint_born_delivered (σ := σ) (b := b) (c := b.side d) (f := (b.side d).up)
            (W' := W.filter (fun q => q.y = b.y))
            (fun p hp => (hgood T'' (hW.rsub T'' hT'')).lvl_lev p hp)
            (fun hnwp hpp => by
              have := htop T'' hT'' hg'' (hns'' : ¬ SealedOn σ remaining T'') hnwp
                hnh'' hnf'' hngs'' hpp.toPillared
              simp only [Pos.side_y]
              omega)
            (Or.inr ⟨by simp only [Pos.side_y], hcorr⟩)
            hnw'' hpil'' with h | h
        · exact Or.inl h
        · right
          simp only [Pos.up_y, Pos.side_y] at h ⊢
          omega
      · intro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' hgs'' hpil''
        rcases mint_born_delivered (σ := σ) (b := b) (c := b.side d) (f := (b.side d).up)
            (W' := W.filter (fun q => q.y = b.y))
            (fun p hp => (hgood T'' (hW.rsub T'' hT'')).lvl_lev p hp)
            (fun hnwp hpp => by
              have := htopGS T'' hT'' hg'' (hns'' : ¬ SealedOn σ remaining T'') hnwp
                hnh'' hnf'' hgs'' hpp.toPillared
              simp only [Pos.side_y]
              omega)
            (Or.inr ⟨by simp only [Pos.side_y], hcorr⟩)
            hnw'' hpil'' with h | h
        · exact Or.inl h
        · right
          simp only [Pos.side_y] at h
          omega
      · rw [Pos.up_col,
          show (b.side d).up.y = b.y + 1 from by simp only [Pos.up_y, Pos.side_y]]
        exact hcorr
    · intro c' hc' hne'
      simp only [Shape.cells, List.mem_singleton] at hc'
      exact absurd hc' hne'
    · intro h _
      exfalso
      simp only [Pos.side_y] at h
      omega
  | diag2 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hcm : (b.side d).down ∈ (Shape.diag2 d).cells b := by simp [Shape.cells]
    have hcm' : b.side d ∈ (Shape.diag2 d).cells b := by simp [Shape.cells]
    have hcfree : freeCell schematic σ ((b.side d).down) := hfit.hcells _ hcm
    have hcfree' : freeCell schematic σ (b.side d) := hfit.hcells _ hcm'
    have hstand : σ.solid (b.side d).down.down := hfit.hsupp
    have hheadU : ¬ σ.solid (b.side d).up := hsky _ (skyBox_side_up b hd)
    have hheadUU : ¬ σ.solid (b.side d).up.up := hsky _ (skyBox_side_upUp b hd)
    have hclow : ∀ c' ∈ (Shape.diag2 d).cells b, (b.side d).down.y ≤ c'.y := by
      intro c' hc'
      simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc'
      rcases hc' with rfl | rfl
      · exact le_refl _
      · simp only [Pos.down_y, Pos.side_y]
        omega
    have hsidenb : b.side d ∉ σ.built := fun h => hcfree'.1 (Or.inr (Or.inl h))
    have hsideupnb : (b.side d).up ∉ σ.built := fun h => hheadU (Or.inr (Or.inl h))
    have hcorr : Escape Ext
        (⟨σ.built, insert ((b.side d).down) σ.scaf, (b.side d).down.up⟩ : State)
        b.y (b.side d).col := by
      refine Escape.scaf_indifferent (σ := σ)
        (σ' := ⟨σ.built, insert ((b.side d).down) σ.scaf, (b.side d).down.up⟩) rfl ?_
      have hescnb : Escape Ext σ b.y n := hby ▸ hescn
      exact .step (.step hescnb hadjn ⟨by omega, hbnb, htopsb.1⟩)
        (colAdj_side b hd) ⟨by omega, hsidenb, hsideupnb⟩
    have hcorrUp : Escape Ext
        (⟨σ.built, insert (b.side d) (insert ((b.side d).down) σ.scaf),
          (b.side d).up⟩ : State) (b.y + 1) (b.side d).col := by
      refine Escape.scaf_indifferent (σ := σ)
        (σ' := ⟨σ.built, insert (b.side d) (insert ((b.side d).down) σ.scaf),
          (b.side d).up⟩) rfl ?_
      have hescbL' : Escape Ext σ (b.y + 1) b.col := by
        rw [show b.y + 1 = lvl T + 1 by omega]
        exact hescbL
      exact .step hescbL' (colAdj_side b hd)
        ⟨by omega, hsideupnb, fun h => hheadUU (Or.inr (Or.inl h))⟩
    refine ⟨(b.side d).down, {
      toPillarOperational := {
        mem := hT
        block := hbT
        unbuilt := hbnb
        unbeg := hnbeg
        gates := hgT
        elig := heligT
        nf := hnfT
        noseal := fun C hC hne hbeg p hp =>
          gate_disjoint_cols (hnoseal C hC hne hbeg p hp)
        fit := hfit
        clean := hclean
        cellMem := hcm
        cellLow := hclow
        braid := ?_
        route := hroute ((b.side d).down) hcm hclow
        certLe := le_refl _
        guard := mint_guard habove hgood hconnS hW hby hbelow hmax
        esc := ?_
      }
      nosealJ := hnoseal
      escUp := ?_
      escBlk := ?_
    }⟩
    · intro C hC hne' hbeg
      have := hbelow C hC hne' hbeg
      omega
    · -- the fresh certificate at the lower cell: the peel corridor beside the block
      refine ⟨(b.side d).down.up, Climb.refl, le_refl _,
        by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega, ?_, ?_, ?_, ?_⟩
      · -- the standing conjunct: born at the fresh cell's head, or the caller's bound
        rintro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' ⟨hpl, hSD⟩
        rcases mint_standing_bound hSD with hb | hpre
        · refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
          simp only [Pos.up_y, Pos.down_y, Pos.side_y] at hb ⊢
          omega
        · by_cases hwσ : Waiting schematic σ (T'' \ σ.built)
          · -- the flip: the caller's bound is unavailable; re-fit the killed block low
            obtain ⟨b₃, hb₃, sh₃, hfit₃, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩ := hwσ
            obtain ⟨c, hcmem, hcscaf, hcnscaf, harm⟩ :=
              killed_refit
                (σ' := ⟨σ.built, insert (b.side d).down σ.scaf, (b.side d).down.up⟩)
                hb₃ hfit₃ hc₃ hq₃ hgq₃ hq₃nb rfl (Finset.subset_insert _ _) hnw''
            rcases Finset.mem_insert.mp hcscaf with rfl | hc0
            · rcases harm with ⟨h, hSD', hh⟩ | hpm
              · refine Or.inr (Or.inl ⟨h, hSD', ?_⟩)
                simp only [Pos.up_y, Pos.down_y, Pos.side_y] at hh ⊢
                omega
              · refine Or.inr (Or.inr ⟨?_, hpm⟩)
                have h₃ := (hgood T'' (hW.rsub T'' hT'')).lvl_lev b₃
                  (Finset.mem_sdiff.mp hb₃).1
                have h₄ := cells_y_ge hcmem
                simp only [Pos.down_y, Pos.side_y] at h₄
                omega
            · exact absurd hc0 hcnscaf
          · -- ¬Waiting: the co-level lateral bearer delivers as a raised ContB pin at the
            -- lower cell's plane `b.y`; everything at or below pins at the exit plane
            have hlvlT'' : lvl T'' ≤ b.y := by
              by_cases hgs : GapSeeded Ext schematic slices T''
              · have := htopGS T'' hT'' hg'' hns'' hwσ hnh'' hnf'' hgs hpre.toPillared
                omega
              · have := htop T'' hT'' hg'' hns'' hwσ hnh'' hnf'' hgs hpre.toPillared
                omega
            have hplle : hpl ≤ lvl T'' + 1 :=
              StandingDep.plane_le (hgood T'' (hW.rsub T'' hT'')).lvl_lev hpre
            by_cases hple : hpl ≤ b.y
            · refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
              simp only [Pos.up_y, Pos.down_y, Pos.side_y]
              omega
            · refine Or.inl (Or.inr (Or.inl ?_))
              have hpleq : hpl = b.y + 1 := by omega
              have hnbeg'' : ¬ Begun σ T'' := by
                intro hbeg''
                by_cases hTT : T'' = T
                · exact hnbeg (hTT ▸ hbeg'')
                · have := hbelow T'' hT'' hTT hbeg''; omega
              exact contB_colevel_standing habove hext hgood hconnS hrkL hW hT'' hnbeg''
                (hpleq ▸ hpre) (by omega) rfl (Finset.subset_insert _ _)
      · intro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' hngs'' hpil''
        rcases mint_born_delivered (σ := σ) (b := b) (c := (b.side d).down)
            (f := (b.side d).down.up) (W' := W.filter (fun q => q.y = b.y))
            (fun p hp => (hgood T'' (hW.rsub T'' hT'')).lvl_lev p hp)
            (fun hnwp hpp => by
              have := htop T'' hT'' hg'' (hns'' : ¬ SealedOn σ remaining T'') hnwp
                hnh'' hnf'' hngs'' hpp.toPillared
              simp only [Pos.down_y, Pos.side_y]
              omega)
            (Or.inl (by simp only [Pos.down_y, Pos.side_y]; omega))
            hnw'' hpil'' with h | h
        · exact Or.inl h
        · right
          simp only [Pos.up_y, Pos.down_y, Pos.side_y] at h ⊢
          omega
      · intro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' hgs'' hpil''
        rcases mint_born_delivered (σ := σ) (b := b) (c := (b.side d).down)
            (f := (b.side d).down.up) (W' := W.filter (fun q => q.y = b.y))
            (fun p hp => (hgood T'' (hW.rsub T'' hT'')).lvl_lev p hp)
            (fun hnwp hpp => by
              have := htopGS T'' hT'' hg'' (hns'' : ¬ SealedOn σ remaining T'') hnwp
                hnh'' hnf'' hgs'' hpp.toPillared
              simp only [Pos.down_y, Pos.side_y]
              omega)
            (Or.inl (by simp only [Pos.down_y, Pos.side_y]; omega))
            hnw'' hpil'' with h | h
        · exact Or.inl h
        · right
          simp only [Pos.down_y, Pos.side_y] at h
          omega
      · rw [Pos.up_col, Pos.down_col,
          show (b.side d).down.up.y = b.y from by
            simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega]
        exact hcorr
    · -- the second-cell certificate: the upper cell tops the pillar at the leave plane
      intro c' hc' hne'
      simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc'
      rcases hc' with rfl | rfl
      · exact absurd rfl hne'
      · refine ⟨(b.side d).up, Climb.refl, le_refl _,
          by simp only [Pos.up_y, Pos.side_y]; omega, ?_, ?_, ?_, ?_⟩
        · -- the standing conjunct at the double insertion: born on either fresh cell
          -- at its own head plane, or the caller's bound
          rintro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' ⟨hpl, hSD⟩
          rcases mint_standing_bound
              (σ := ⟨σ.built, insert ((b.side d).down) σ.scaf, (b.side d).up⟩)
              hSD with hb | hpre
          · refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
            simp only [Pos.up_y, Pos.side_y] at hb ⊢
            omega
          · rcases mint_standing_bound (σ := ⟨σ.built, σ.scaf, (b.side d).up⟩)
                hpre with hb2 | hpre2
            · refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
              simp only [Pos.up_y, Pos.down_y, Pos.side_y] at hb2 ⊢
              omega
            · by_cases hwσ : Waiting schematic σ (T'' \ σ.built)
              · -- the flip: re-fit the killed block low on a fresh scaffold cell
                obtain ⟨b₃, hb₃, sh₃, hfit₃, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩ := hwσ
                obtain ⟨c, hcmem, hcscaf, hcnscaf, harm⟩ :=
                  killed_refit (σ' := ⟨σ.built,
                      insert (b.side d) (insert ((b.side d).down) σ.scaf),
                      (b.side d).up⟩)
                    hb₃ hfit₃ hc₃ hq₃ hgq₃ hq₃nb rfl
                    (fun x hx => Finset.mem_insert_of_mem (Finset.mem_insert_of_mem hx))
                    hnw''
                have hcy : c.y ≤ b.y := by
                  have hcc : c = b.side d ∨ c = (b.side d).down := by
                    rcases Finset.mem_insert.mp hcscaf with h | h
                    · exact Or.inl h
                    · rcases Finset.mem_insert.mp h with h | h
                      · exact Or.inr h
                      · exact absurd h hcnscaf
                  rcases hcc with rfl | rfl <;>
                    simp only [Pos.side_y, Pos.down_y] <;> omega
                rcases harm with ⟨h, hSD', hh⟩ | hpm
                · refine Or.inr (Or.inl ⟨h, hSD', ?_⟩)
                  simp only [Pos.up_y, Pos.side_y]
                  omega
                · refine Or.inr (Or.inr ⟨?_, hpm⟩)
                  have h₃ := (hgood T'' (hW.rsub T'' hT'')).lvl_lev b₃
                    (Finset.mem_sdiff.mp hb₃).1
                  have h₄ := cells_y_ge hcmem
                  omega
              · -- ¬Waiting: the exit plane `b.y + 1` covers every standing dependent by
                -- the level discipline, the co-level lateral (`hpl = b.y + 1`) included
                refine Or.inr (Or.inl ⟨hpl, hSD, ?_⟩)
                have hpreσ : StandingDep schematic σ (T'' \ σ.built) hpl :=
                  StandingDep.of_state_eq
                    (σ' := ⟨σ.built, σ.scaf, (b.side d).up⟩) rfl rfl hpre2
                have hlvlT'' : lvl T'' ≤ b.y := by
                  by_cases hgs : GapSeeded Ext schematic slices T''
                  · have := htopGS T'' hT'' hg'' hns'' hwσ hnh'' hnf'' hgs hpreσ.toPillared
                    omega
                  · have := htop T'' hT'' hg'' hns'' hwσ hnh'' hnf'' hgs hpreσ.toPillared
                    omega
                have hplle : hpl ≤ lvl T'' + 1 :=
                  StandingDep.plane_le (hgood T'' (hW.rsub T'' hT'')).lvl_lev hpreσ
                simp only [Pos.up_y, Pos.side_y]
                omega
        · intro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' hngs'' hpil''
          -- dispatch at the double insertion: pre-suspensions by the selection (the
          -- Waiting flips the two fresh cells cause are self-bounding), the lower
          -- cell's dependents by their approach, the upper cell's by its pin
          by_cases hw : Waiting schematic σ (T'' \ σ.built)
          · -- a fresh cell killed the dirty fit: the flipped dependent hugs it
            right
            obtain ⟨b₃, hb₃, sh₃, hfit₃, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩ := hw
            by_cases hcin : b.side d ∈ sh₃.cells b₃ ∨ (b.side d).down ∈ sh₃.cells b₃
            · have h₃ := (hgood T'' (hW.rsub T'' hT'')).lvl_lev b₃
                (Finset.mem_sdiff.mp hb₃).1
              rcases hcin with h | h
              · have h₄ := cells_y_ge h
                simp only [Pos.up_y, Pos.side_y] at h₄ ⊢
                omega
              · have h₄ := cells_y_ge h
                simp only [Pos.up_y, Pos.down_y, Pos.side_y] at h₄ ⊢
                omega
            · push Not at hcin
              exfalso
              apply hnw''
              refine ⟨b₃, hb₃, sh₃, ⟨hfit₃.hdir, ?_, ?_⟩, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩
              · rcases hfit₃.hsupp with h | h | h
                · exact Or.inl h
                · exact Or.inr (Or.inl h)
                · exact Or.inr (Or.inr
                    (Finset.mem_insert_of_mem (Finset.mem_insert_of_mem h)))
              · intro cc hcc
                have hfree := hfit₃.hcells cc hcc
                refine ⟨?_, hfree.2⟩
                rintro (h | h | h)
                · exact hfree.1 (Or.inl h)
                · exact hfree.1 (Or.inr (Or.inl h))
                · rcases Finset.mem_insert.mp h with rfl | h1
                  · exact absurd hcc hcin.1
                  · rcases Finset.mem_insert.mp h1 with rfl | h2
                    · exact absurd hcc hcin.2
                    · exact hfree.1 (Or.inr (Or.inr h2))
          · by_cases hppσ : PillaredMint schematic σ (T'' \ σ.built)
            · right
              have := htop T'' hT'' hg'' (hns'' : ¬ SealedOn σ remaining T'') hw
                hnh'' hnf'' hngs'' hppσ.toPillared
              simp only [Pos.up_y, Pos.side_y]
              omega
            · obtain ⟨b'', hb''m, sh'', hfit'', hclean'', hd''⟩ := hpil''
              have hsupcc : sh''.support b'' = b.side d ∨
                  sh''.support b'' = (b.side d).down := by
                by_contra hnec
                push Not at hnec
                apply hppσ
                have hfitσ : ShapeFits schematic σ b'' sh'' := by
                  refine ⟨hfit''.hdir, ?_, ?_⟩
                  · rcases hfit''.hsupp with h | h | h
                    · exact Or.inl h
                    · exact Or.inr (Or.inl h)
                    · rcases Finset.mem_insert.mp h with h0 | h0
                      · exact absurd h0 hnec.1
                      · rcases Finset.mem_insert.mp h0 with h1 | h1
                        · exact absurd h1 hnec.2
                        · exact Or.inr (Or.inr h1)
                  · intro cc hcc
                    have hfree := hfit''.hcells cc hcc
                    refine ⟨?_, hfree.2⟩
                    rintro (h | h | h)
                    · exact hfree.1 (Or.inl h)
                    · exact hfree.1 (Or.inr (Or.inl h))
                    · exact hfree.1 (Or.inr (Or.inr
                        (Finset.mem_insert_of_mem (Finset.mem_insert_of_mem h))))
                exact ⟨b'', hb''m, sh'', hfitσ, hclean'', hd''⟩
              left
              rcases hsupcc with hsup | hsup
              · -- pinned on the fresh upper cell, the leave corridor at hand
                right; left
                refine ⟨b'', hb''m, sh'', hfit'', hclean'',
                  Or.inr (Or.inr (Or.inl ?_)), ?_⟩
                · rw [hsup]
                  simp only [Pos.side_y]
                · rw [hsup]
                  exact hcorrUp
              · -- supported on the lower cell: served level with the pillar
                left
                refine ⟨b'', hb''m, sh'', hfit'', hclean'', ?_⟩
                have := approach_le_of_support hsup
                simp only [Pos.down_y, Pos.side_y] at this
                omega
        · intro T'' hT'' hg'' hns'' hnw'' hnh'' hnf'' hgs'' hpil''
          -- dispatch at the double insertion: pre-suspensions by the selection (the
          -- Waiting flips the two fresh cells cause are self-bounding), the lower
          -- cell's dependents by their approach, the upper cell's by its pin
          by_cases hw : Waiting schematic σ (T'' \ σ.built)
          · -- a fresh cell killed the dirty fit: the flipped dependent hugs it
            right
            obtain ⟨b₃, hb₃, sh₃, hfit₃, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩ := hw
            by_cases hcin : b.side d ∈ sh₃.cells b₃ ∨ (b.side d).down ∈ sh₃.cells b₃
            · have h₃ := (hgood T'' (hW.rsub T'' hT'')).lvl_lev b₃
                (Finset.mem_sdiff.mp hb₃).1
              rcases hcin with h | h
              · have h₄ := cells_y_ge h
                simp only [Pos.side_y] at h₄
                omega
              · have h₄ := cells_y_ge h
                simp only [Pos.down_y, Pos.side_y] at h₄
                omega
            · push Not at hcin
              exfalso
              apply hnw''
              refine ⟨b₃, hb₃, sh₃, ⟨hfit₃.hdir, ?_, ?_⟩, c₃, hc₃, q₃, hq₃, hgq₃, hq₃nb⟩
              · rcases hfit₃.hsupp with h | h | h
                · exact Or.inl h
                · exact Or.inr (Or.inl h)
                · exact Or.inr (Or.inr
                    (Finset.mem_insert_of_mem (Finset.mem_insert_of_mem h)))
              · intro cc hcc
                have hfree := hfit₃.hcells cc hcc
                refine ⟨?_, hfree.2⟩
                rintro (h | h | h)
                · exact hfree.1 (Or.inl h)
                · exact hfree.1 (Or.inr (Or.inl h))
                · rcases Finset.mem_insert.mp h with rfl | h1
                  · exact absurd hcc hcin.1
                  · rcases Finset.mem_insert.mp h1 with rfl | h2
                    · exact absurd hcc hcin.2
                    · exact hfree.1 (Or.inr (Or.inr h2))
          · by_cases hppσ : PillaredMint schematic σ (T'' \ σ.built)
            · right
              have := htopGS T'' hT'' hg'' (hns'' : ¬ SealedOn σ remaining T'') hw
                hnh'' hnf'' hgs'' hppσ.toPillared
              omega
            · obtain ⟨b'', hb''m, sh'', hfit'', hclean'', hd''⟩ := hpil''
              have hsupcc : sh''.support b'' = b.side d ∨
                  sh''.support b'' = (b.side d).down := by
                by_contra hnec
                push Not at hnec
                apply hppσ
                have hfitσ : ShapeFits schematic σ b'' sh'' := by
                  refine ⟨hfit''.hdir, ?_, ?_⟩
                  · rcases hfit''.hsupp with h | h | h
                    · exact Or.inl h
                    · exact Or.inr (Or.inl h)
                    · rcases Finset.mem_insert.mp h with h0 | h0
                      · exact absurd h0 hnec.1
                      · rcases Finset.mem_insert.mp h0 with h1 | h1
                        · exact absurd h1 hnec.2
                        · exact Or.inr (Or.inr h1)
                  · intro cc hcc
                    have hfree := hfit''.hcells cc hcc
                    refine ⟨?_, hfree.2⟩
                    rintro (h | h | h)
                    · exact hfree.1 (Or.inl h)
                    · exact hfree.1 (Or.inr (Or.inl h))
                    · exact hfree.1 (Or.inr (Or.inr
                        (Finset.mem_insert_of_mem (Finset.mem_insert_of_mem h))))
                exact ⟨b'', hb''m, sh'', hfitσ, hclean'', hd''⟩
              left
              rcases hsupcc with hsup | hsup
              · -- pinned on the fresh upper cell, the leave corridor at hand
                right; left
                refine ⟨b'', hb''m, sh'', hfit'', hclean'',
                  Or.inr (Or.inr (Or.inl ?_)), ?_⟩
                · rw [hsup]
                  simp only [Pos.side_y]
                · rw [hsup]
                  exact hcorrUp
              · -- supported on the lower cell: served level with the pillar
                left
                refine ⟨b'', hb''m, sh'', hfit'', hclean'', ?_⟩
                have := approach_le_of_support hsup
                simp only [Pos.down_y, Pos.side_y] at this
                omega
        · rw [Pos.up_col,
            show (b.side d).up.y = b.y + 1 from by simp only [Pos.up_y, Pos.side_y]]
          exact hcorrUp
    · intro _ h
      simp [Shape.cells] at h

/-- **The mint executor** — the pillar tier's offer for an owed scaffold suspension,
the wall-5 kill. A fifth-armed slice is either delivered (the residency conjunct's
left arm — served by the walk machinery) or covered: the exit stands at or above the
mint approach, the walk-in runs the slice's own peel-rank corridor, `mount` descends
onto the fit's bottom cell, and one jump-placed scaffold cell lands with the player
atop it (`placedPillarRun_of_mount`) — `stepPillar`'s premises assembled in full. The
dispatch premises are `braid_entry`'s below-arm (the mint tops the stack); `hngsT` feeds
the trigger's gap-seeded exemption (a gap-seeded ring is wake-served at its drain's
completion, never mint-served — the selection routes it there). The third conclusion arm
is M1's anchor disjunct reported back: an anchor-armed mint (within one of the anchor) is
served either through the entry tier's below-arm or, born above the anchor, by the base
route `braid_mint_based` runs — not by this exit route, whose walk-in needs an exit at
the block's own plane. -/
theorem braid_mint {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    {b : Pos} {sh : Shape}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hT : T ∈ remaining) (hbT : b ∈ T) (hbnb : b ∉ σ.built)
    (hnbeg : ¬ Begun σ T)
    (hgT : Gates schematic σ.built T)
    (heligT : PeelEligibleB Ext schematic slices remaining T)
    (hnfT : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hnwT : ¬ Waiting schematic σ (T \ σ.built))
    (hngsT : ¬ GapSeeded Ext schematic slices T)
    (hnoseal : ∀ C ∈ remaining, C ≠ T → Begun σ C →
      ∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q)
    (hnsl : ¬ SealedOn σ remaining T)
    (hfit : ShapeFits schematic σ b sh)
    (hclean : ∀ cc ∈ sh.cells b, ∀ q ∈ schematic, gateBox cc q → q ∈ σ.built)
    (hcells : sh.cells b ≠ [])
    (hbelow : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T)
    (hmax : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T)
    (htop : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ SealedOn σ remaining T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ GapSeeded Ext schematic slices T' →
      Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T)
    (htopGS : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ SealedOn σ remaining T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      GapSeeded Ext schematic slices T' →
      Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T)
    (hblk : sh = .gap → ResidentCert Ext schematic slices remaining
      (windowStep (W.filter (fun q => q.y = b.y)) b) (b.y + 1) (b.y + 2)
      ⟨insert b σ.built, insert b.down σ.scaf, b.up⟩) :
    DeliveredB Ext schematic σ atop W (T \ σ.built) ∨
    (∃ c, PillarConforming Ext schematic slices remaining owed W (b.y + 1) σ T b c sh) ∨
    lvl T ≤ atop + 1 := by
  classical
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hTsub : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hTun : ∀ p ∈ T, p ∉ σ.built := fun p hp hpb => hnbeg ⟨p, hp, hpb⟩
  have hbs : b ∈ schematic := hTsub b hbT
  have hby : b.y = lvl T := hTlev b hbT
  have hb0 : 0 ≤ b.y := habove b hbs
  have h0T : 0 ≤ lvl T := by omega
  -- the residency dispatch: delivered, or the exit covers the mint approach
  obtain ⟨e, hclimbE, hfe, -, -, hresj, -, hescE⟩ := hW.escape
  rcases hresj T hT hgT hnsl hnwT (not_held_iff_elig.mpr heligT) hnfT hngsT
      ⟨b, Finset.mem_sdiff.mpr ⟨hbT, hbnb⟩, sh, hfit, hclean, hcells⟩ with
    hdel | hcov | hanch
  · exact Or.inl hdel
  rotate_left
  · exact Or.inr (Or.inr hanch)
  refine Or.inr (Or.inl ?_)
  have hground : (sh.support b).y < b.y := by
    cases sh with
    | direct => exact absurd hcells (by simp [Shape.cells])
    | lateral d => exact absurd hcells (by simp [Shape.cells])
    | gap => simp only [Shape.support, Pos.down_y]; omega
    | diag1 d => simp only [Shape.support, Pos.down_y, Pos.side_y]; omega
    | diag2 d => simp only [Shape.support, Pos.down_y, Pos.side_y]; omega
  -- the exit run, and the peel-rank walk-in corridor
  obtain ⟨es₁, hrun₁, hbl₁⟩ := climb_run (Ext := Ext) hW.inv hclimbE
  have hIe : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) :=
    ⟨hW.inv.gateSound, hW.inv.scafFree⟩
  obtain ⟨n, hadjn, hescn⟩ := mint_porch hext hgood hconnS hrkP hW hT hbT hnbeg h0T
  -- out through the exit, down outside, in along the peel corridor, mount the stance
  have hesc_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) e.y e.col :=
    Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescE
  have hescn_e : Escape Ext (⟨σ.built, σ.scaf, e⟩ : State) (lvl T) n :=
    Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, e⟩) rfl hescn
  obtain ⟨c₀, hc₀, hwout⟩ := hesc_e.walk_out
  have he_eq : colPos e.col e.y = e := rfl
  have hwin : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos c₀ e.y)
      (colPos n (lvl T)) :=
    hescn_e.walk_in hc₀ (by change lvl T ≤ e.y; omega)
  have hfit_e : ShapeFits schematic (⟨σ.built, σ.scaf, e⟩ : State) b sh :=
    ⟨hfit.hdir, hfit.hsupp, hfit.hcells⟩
  have hmount : Maneuver Ext (⟨σ.built, σ.scaf, e⟩ : State) e ((sh.support b).up) :=
    mount hIe habove hfit_e hbT hTsub hTlev hTun hground hadjn
      ((he_eq ▸ hwout).trans hwin)
  refine braid_mint_item habove hext hgood hconnS hrkP hrkL hW hT hbT hbnb hnbeg hgT
    heligT hnfT hnoseal hfit hclean hcells hbelow hmax htop htopGS hblk ?_
  intro c hcm hclow
  obtain ⟨hsupp, hcy, hfree, hstand, hh1, hh2⟩ :=
    lowCell_data hW.inv habove hbs hbnb hfit hcm hclow
  refine placedPillarRun_of_mount hrun₁ hbl₁ ?_ (by omega) hfree hstand hh1 hh2
    (hclean c hcm)
  rw [show c = (sh.support b).up by rw [hsupp, Pos.down_up]]
  exact hmount

/-- **The mint executor, based** — the same item, entered by the pillar base's own route.
When the mint is born one plane over the anchor its block-plane walk-in is unavailable
(the exit sits at the feet), and Java does not go in at that
plane either: `scaffoldOnto` travels to the pillar's BASE — one below the re-locked slice,
i.e. at or under the feet plane, never above them — and jump-places it, each cell raising
the perch until the block is side-placed off the pillar's top (`Planner.java:657-699`).
This is that route: the base cell is reached by the certified two-leg route and placed by
one `Step.scaffold` (`BaseRoute`, `placedPillarRun_of_base`), and every certificate the
item carries is the shared assembly's, route-blind. No residency dispatch and no
gap-seeded exemption appear — the base's own route is the whole input. -/
theorem braid_mint_based {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop : ℤ} {σ : State}
    {b : Pos} {sh : Shape}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hT : T ∈ remaining) (hbT : b ∈ T) (hbnb : b ∉ σ.built)
    (hnbeg : ¬ Begun σ T)
    (hgT : Gates schematic σ.built T)
    (heligT : PeelEligibleB Ext schematic slices remaining T)
    (hnfT : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hnoseal : ∀ C ∈ remaining, C ≠ T → Begun σ C →
      ∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q)
    (hfit : ShapeFits schematic σ b sh)
    (hclean : ∀ cc ∈ sh.cells b, ∀ q ∈ schematic, gateBox cc q → q ∈ σ.built)
    (hcells : sh.cells b ≠ [])
    (hbelow : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T)
    (hmax : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T)
    (htop : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ SealedOn σ remaining T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ GapSeeded Ext schematic slices T' →
      Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T)
    (htopGS : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ SealedOn σ remaining T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      GapSeeded Ext schematic slices T' →
      Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T)
    (hblk : sh = .gap → ResidentCert Ext schematic slices remaining
      (windowStep (W.filter (fun q => q.y = b.y)) b) (b.y + 1) (b.y + 2)
      ⟨insert b σ.built, insert b.down σ.scaf, b.up⟩)
    (hbase : ∀ c ∈ sh.cells b, (∀ c' ∈ sh.cells b, c.y ≤ c'.y) → BaseRoute Ext σ c) :
    ∃ c, PillarConforming Ext schematic slices remaining owed W (b.y + 1) σ T b c sh := by
  classical
  have hbs : b ∈ schematic := (hgood T (hW.rsub T hT)).sub b hbT
  refine braid_mint_item habove hext hgood hconnS hrkP hrkL hW hT hbT hbnb hnbeg hgT
    heligT hnfT hnoseal hfit hclean hcells hbelow hmax htop htopGS hblk ?_
  intro c hcm hclow
  obtain ⟨-, -, hfree, hstand, hh1, hh2⟩ :=
    lowCell_data hW.inv habove hbs hbnb hfit hcm hclow
  exact placedPillarRun_of_base hW.inv (hbase c hcm hclow) hfree hstand hh1 hh2
    (hclean c hcm)

/-- **A delivery at the anchor bounds the served slice's altitude.** Every arm is
anchor-local: `WalkReach` approaches at or below the anchor plane, `ContB`'s anchors (the
window, its sides, the parked pin, the scaffold pin) all put the support within two of it, and
`MintTouch` pins the remainder outright. This is the whole arithmetic,
split off because the pillar dispatch needs it from a bare delivery, with no gate premise: a
pillar-locked slice has no owed-form `Gates` to feed the class invariant, but if some arm
delivers it, that arm still says where it is. -/
theorem deliveredB_near_anchor {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    {T : Finset Pos} (hT : T ∈ remaining)
    (hdel : DeliveredB Ext schematic σ atop W (T \ σ.built)) :
    lvl T ≤ atop + 1 := by
  have hlev := (hgood T (hW.rsub T hT)).lvl_lev
  rcases hdel with ⟨b, hb, sh, -, -, happ⟩ | ⟨b, hb, sh, -, -, hanchor, -⟩ | hM
  case inr.inr =>
    obtain ⟨q, hqT, hqnb⟩ := hW.pend T hT
    have h1 := hM.1 q (Finset.mem_sdiff.mpr ⟨hqT, hqnb⟩)
    have h2 := hlev q hqT
    omega
  · have hby : b.y = lvl T := hlev b (Finset.mem_sdiff.mp hb).1
    cases sh <;> simp only [approachY] at happ <;> omega
  · have hby : b.y = lvl T := hlev b (Finset.mem_sdiff.mp hb).1
    rcases hanchor with hw' | ⟨x, hx, d, -, hxd⟩ | hpin | ⟨hsp, hcells⟩
    · have h1 := hW.Wlev _ hw'
      have h2 := block_le_of_support (rfl : sh.support b = sh.support b)
      omega
    · have h1 := hW.Wlev x hx
      have h2 := block_le_of_support hxd
      simp only [Pos.side_y] at h2
      omega
    · have h2 := block_le_of_support (rfl : sh.support b = sh.support b)
      omega
    · have h1 : (sh.support b).y = atop := hsp.1
      cases sh with
      | direct =>
        simp only [Shape.support, Pos.down_y] at h1
        omega
      | lateral d =>
        simp only [Shape.support, Pos.side_y] at h1
        omega
      | gap => simp [Shape.cells] at hcells
      | diag1 d => simp [Shape.cells] at hcells
      | diag2 d => simp [Shape.cells] at hcells

/-! ## The altitude invariant: the anchor bounds every minted slice -/

/-- **Java's imprint gate as one predicate.** `Planner.register` (`Planner.java:631-639`,
the MINT INVARIANT: "work is never minted above the player's feet") is reached exactly for
a pending slice that is gates-complete, unsealed, box-clean, peel-released and
reserve-released. Every obligation in the class — `BraidSched.deliv`, the menu's `guard`
and `wake` — already quantifies over exactly these five conjuncts, so this names the
population the altitude invariant speaks about. -/
def Minted (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State) (T : Finset Pos) : Prop :=
  Gates schematic σ.built T ∧ ¬ SealedOn σ remaining T ∧
  ¬ Waiting schematic σ (T \ σ.built) ∧
  ¬ Held Ext schematic slices remaining T ∧
  ¬ Frozen Ext schematic slices remaining σ.built T

/-- **The ledger always has a structurally ready owner.** If schematic slices remain,
the minimum-level witness has complete original gates and released peel/reserve locks.
It cannot be sealed on another remaining slice: either seal cell would put that slice
one or two levels below the minimum. With every suspension arm eliminated, `deliv`
then supplies a clean fitting shape for the owner's residual schematic.

This is the proof-side producer. The remaining Java refinement is concrete: a cell-free
shape must already have an imprinted schematic frontier, while a shape with pillar cells
must have its first literally unlocked scaffold cell imprinted. -/
theorem BraidSched.exists_ledger_ready {Ext : ℤ × ℤ → Prop}
    {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {W : Finset Pos} {atop : ℤ} {σ : State} {owed : Finset Pos → Finset Pos}
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hne : remaining ≠ []) :
    ∃ M ∈ remaining, Gates schematic σ.built M ∧
      PeelEligibleB Ext schematic slices remaining M ∧
      ¬ Waiting schematic σ M ∧
      ¬ SealedOn σ remaining M ∧
      ¬ Frozen Ext schematic slices remaining σ.built M ∧
      Serviceable schematic σ (M \ σ.built) ∧
      ∀ S ∈ remaining, lvl M ≤ lvl S := by
  obtain ⟨M, hM, hgM, heligM, hnwM, hminM⟩ := min_level_unsuspended hne
    (fun S hS => (hgood S (hW.rsub S hS)).nonempty)
    (fun S hS => (hgood S (hW.rsub S hS)).lvl_lev)
    hW.cover (fun S hS => hrkP S (hW.rsub S hS))
  have hnslM : ¬ SealedOn σ remaining M := by
    rintro ⟨C, hC, -, -, p, hpM, q, hqC, hgq⟩
    have hpY := (hgood M (hW.rsub M hM)).lvl_lev p hpM
    have hcY := (hgood C (hW.rsub C hC)).lvl_lev q hqC
    have hmin := hminM C hC
    rcases gateBox_y hgq with h3 | h3 <;> omega
  have hnwRem : ¬ Waiting schematic σ (M \ σ.built) := by
    rintro ⟨b, hb, hrest⟩
    exact hnwM ⟨b, (Finset.mem_sdiff.mp hb).1, hrest⟩
  have hnfM : ¬ Frozen Ext schematic slices remaining σ.built M :=
    bottom_thaw (Ext := Ext) (σ := σ) hgood hW.rsub hM hminM
  have hservM : Serviceable schematic σ (M \ σ.built) := by
    rcases hW.deliv M hM hgM with hD | hWt | hS | ⟨hHF, hserv⟩ | hP
    · exact hD.serviceable
    · exact absurd hWt hnwRem
    · exact absurd hS hnslM
    · rcases hHF with hH | hF
      · exact absurd hH (not_held_iff_elig.mpr heligM)
      · exact absurd hF hnfM
    · exact exempt_serviceable hP.2
  exact ⟨M, hM, hgM, heligM, hnwM, hnslM, hnfM, hservM, hminM⟩

/-- **The topped tiers: the braid menu is never empty at the anchor.** The witness
selection has three tiers:
an unsealed unsuspended fresh slice above the stack enters (the tower rises — its
fellow reserve-holders are level-mates, hence untouched, so the untouched reserve is
free); otherwise the stack's top begun slice continues (every unsuspended *unsealed*
slice re-lands at its frontier plane: begun ones are at or below it, and an unsealed
fresh slice above the stack would have been the first tier's witness — sealed slices
owe nothing, their delivery debt coming due only at their blocker's completion); and
with nothing begun, the span tower's boundary witness serves. -/
theorem BraidSched.progress_topped {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hft : σ.feet.y = atop)
    (hCS : CornerServedAt Ext schematic slices remaining W σ)
    -- THE PILLAR-WORLD RESIDUE (`hbase`): at a scaffold-BEARING state, a born-above mint
    -- (feet at `atop`, `lvl Td = atop + 1`) has the CERTIFIED ROUTE to its pillar's BASE
    -- CELL — the fit's lowest cell, which `lowCell_data` puts at `atop` or `atop + 1`:
    -- a navmesh climb to an exit stance no lower than the base, then one non-ascending
    -- travel leg onto it (`BaseRoute`). That composite is what Java guarantees over the
    -- whole corpus (1,062,378 pillar decisions, no exception): the chosen base never sits
    -- above the feet, `escY` never below them, and the escape stance always has a
    -- non-ascending floorless route to the base — `scaffoldOnto`'s own reach when
    -- `pillarScore` is `2`, and its DEFERRAL's `RETURN_MANEUVER_TO` descent when it is
    -- `0`/`1` (`Planner.java:657-699`, `742`). What the delivery route asked for instead —
    -- an EXTERIOR corridor at plane `atop`, at the fit's stance column or beside its base —
    -- is not a consequence of the physical premises and is FALSE at scaffold-bearing
    -- states; the base's route needs no
    -- `Escape` at the base's own plane, which is just as well, since that form is refuted
    -- too. At `σ.scaf = ∅` the class invariant settles the class outright (`deliv`'s pillar
    -- arm dies), which is why the scaffold-free driver (`complete_flat`) — the headline's
    -- own driver — carries nothing of the sort.
    (hbase : σ.feet.y = atop → σ.scaf.Nonempty →
      ∀ Td ∈ remaining, ¬ Begun σ Td → Minted Ext schematic slices remaining σ Td →
        lvl Td = atop + 1 → ∀ bd ∈ Td, bd ∉ σ.built → ∀ shd,
          ShapeFits schematic σ bd shd →
          ∀ c ∈ shd.cells bd, (∀ c' ∈ shd.cells bd, c.y ≤ c'.y) → BaseRoute Ext σ c)
    (hne : remaining ≠ []) :
    (∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ T b) ∨
    (∃ T b c sh, PillarConforming Ext schematic slices remaining owed W (b.y + 1) σ T b c sh ∧
      σ.scaf.Nonempty ∧ ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T) := by
  classical
  by_cases hbeg : ∃ T ∈ remaining, Begun σ T
  · obtain ⟨T₀, hT₀, hbegT₀⟩ := hbeg
    obtain ⟨Tb, hTb, hbegTb, hTbm⟩ := exists_max_measure (P := fun S => Begun σ S)
      (fun S => (lvl S).toNat) remaining ⟨T₀, hT₀, hbegT₀⟩
    have h0lvl : ∀ C ∈ remaining, 0 ≤ lvl C := by
      intro C hC
      obtain ⟨p, hp⟩ := (hgood C (hW.rsub C hC)).nonempty
      have h1 := habove p ((hgood C (hW.rsub C hC)).sub p hp)
      have h2 := (hgood C (hW.rsub C hC)).lvl_lev p hp
      omega
    have hTbmax : ∀ C ∈ remaining, Begun σ C → lvl C ≤ lvl Tb := by
      intro C hC hbC
      have h1 := hTbm C hC hbC
      have h2 := h0lvl C hC
      have h3 := h0lvl Tb hTb
      omega
    by_cases hhigh : ∃ E ∈ remaining, ¬ Begun σ E ∧ Gates schematic σ.built E ∧
        ¬ Waiting schematic σ (E \ σ.built) ∧
        ¬ Held Ext schematic slices remaining E ∧
        ¬ Frozen Ext schematic slices remaining σ.built E ∧ lvl Tb < lvl E ∧
        ∀ C ∈ remaining, C ≠ E → Begun σ C → ∀ p ∈ E, ∀ q ∈ C, ¬ gateBox p q
    · -- a fresh unsealed slice above the stack: enter the highest such
      obtain ⟨E₀, hE₀, hE₀A⟩ := hhigh
      obtain ⟨E, hE, ⟨hEun, hgE, hnwE, hnhE, hnfE, hEgt, hEseal⟩, hEm⟩ :=
        exists_max_measure (P := fun S => ¬ Begun σ S ∧ Gates schematic σ.built S ∧
          ¬ Waiting schematic σ (S \ σ.built) ∧
          ¬ Held Ext schematic slices remaining S ∧
          ¬ Frozen Ext schematic slices remaining σ.built S ∧ lvl Tb < lvl S ∧
          ∀ C ∈ remaining, C ≠ S → Begun σ C → ∀ p ∈ S, ∀ q ∈ C, ¬ gateBox p q)
          (fun S => (lvl S - lvl Tb).toNat) remaining ⟨E₀, hE₀, hE₀A⟩
      -- the reusable selection bounds, assembled from the fresh-above max measure
      have hbelowE : ∀ C ∈ remaining, C ≠ E → Begun σ C → lvl C < lvl E :=
        fun C hC _ hbC => by have := hTbmax C hC hbC; omega
      have hmaxE : ∀ T' ∈ remaining, Gates schematic σ.built T' →
          ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
          ¬ Held Ext schematic slices remaining T' →
          ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl E := by
        intro T' hT' hg' hnw' hnsl' hnh' hnf'
        by_cases hbT' : Begun σ T'
        · have := hTbmax T' hT' hbT'
          omega
        · by_cases hgt : lvl Tb < lvl T'
          · have := hEm T' hT'
              ⟨hbT', hg', hnw', hnh', hnf', hgt, not_sealedOn_iff.mp hnsl'⟩
            omega
          · omega
      -- the braid_entry call, parameterized by the residual-mint discharge (`hmlow`)
      have hentry : Gates schematic σ.built E (owed E) σ.scaf →
          (σ.scaf.Nonempty → PillaredMint schematic σ (E \ σ.built) →
          lvl E ≤ atop ∨ DeliveredB Ext schematic σ atop W (E \ σ.built)) →
          ∃ b remaining',
            BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ E b :=
        fun hgEo hmlow => braid_entry habove hext hgood hconnS hdisj
          hrkP hrkL hW hft
          (fun T' hT' hg hnw hnsl hnh hnf _ _ => by
            by_cases hbT' : Begun σ T'
            · have h1 := hTbmax T' hT' hbT'
              omega
            · by_cases hgt : lvl Tb < lvl T'
              · have h1 := hEm T' hT'
                  ⟨hbT', hg, hnw, hnh, hnf, hgt, not_sealedOn_iff.mp hnsl⟩
                have h2 := h0lvl T' hT'
                have h3 := h0lvl Tb hTb
                omega
              · have h1 := hEm E hE ⟨hEun, hgE, hnwE, hnhE, hnfE, hEgt, hEseal⟩
                omega)
          (fun w hwT hwnb => cov_supply hW.inv.gateSound
            ((hgood E (hW.rsub E hE)).sub w hwT) hwnb
            (habove w ((hgood E (hW.rsub E hE)).sub w hwT))
            (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
            hE (hgood E (hW.rsub E hE)).nonempty hwT hgE
            (fun T' hT' hg hnw hnsl hnh hnf => by
              by_cases hbT' : Begun σ T'
              · have h1 := hTbmax T' hT' hbT'
                omega
              · by_cases hgt : lvl Tb < lvl T'
                · have h1 := hEm T' hT'
                    ⟨hbT', hg, hnw, hnh, hnf, hgt, not_sealedOn_iff.mp hnsl⟩
                  have h2 := h0lvl T' hT'
                  have h3 := h0lvl Tb hTb
                  omega
                · omega)
            (hCS E hE w hwT))
          (fun w hwT => hCS E hE w hwT)
          hE (fun p hp hpb => hEun ⟨p, hp, hpb⟩) hgEo hnwE hnhE hnfE
          hmlow
          hEseal
          (Or.inr ⟨hbelowE, hmaxE⟩)
      by_cases hscafNE : σ.scaf.Nonempty
      · by_cases hpmE : PillaredMint schematic σ (E \ σ.built)
        · -- the mint tier: the exit route where it reaches, the base route above the anchor
          obtain ⟨bb, hbbE, sh, hfit, hclean, hcells⟩ := hpmE
          have hbT : bb ∈ E := (Finset.mem_sdiff.mp hbbE).1
          have hbnb : bb ∉ σ.built := (Finset.mem_sdiff.mp hbbE).2
          have hbyE : bb.y = lvl E := (hgood E (hW.rsub E hE)).lvl_lev bb hbT
          have htopE : ∀ T' ∈ remaining, Gates schematic σ.built T' →
              ¬ SealedOn σ remaining T' → ¬ Waiting schematic σ (T' \ σ.built) →
              ¬ Held Ext schematic slices remaining T' →
              ¬ Frozen Ext schematic slices remaining σ.built T' →
              ¬ GapSeeded Ext schematic slices T' →
              Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl E :=
            fun T' hT' hg hnsl hnw hnh hnf _ _ => hmaxE T' hT' hg hnw hnsl hnh hnf
          have htopGSE : ∀ T' ∈ remaining, Gates schematic σ.built T' →
              ¬ SealedOn σ remaining T' → ¬ Waiting schematic σ (T' \ σ.built) →
              ¬ Held Ext schematic slices remaining T' →
              ¬ Frozen Ext schematic slices remaining σ.built T' →
              GapSeeded Ext schematic slices T' →
              Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl E :=
            fun T' hT' hg hnsl hnw hnh hnf _ _ => hmaxE T' hT' hg hnw hnsl hnh hnf
          have hblkE : sh = Shape.gap → ResidentCert Ext schematic slices remaining
              (windowStep (W.filter (fun q => q.y = bb.y)) bb) (bb.y + 1) (bb.y + 2)
              ⟨insert bb σ.built, insert bb.down σ.scaf, bb.up⟩ := by
            intro hgap
            refine ResidentCert.filter_completion_blk habove hgood hW hE hbT hbnb
              (hgap ▸ hfit) (hgap ▸ hclean) htopE htopGSE ?_
            rw [show bb.y + 1 = lvl E + 1 by rw [hbyE]]
            exact slice_leave_escape habove hext hgood hconnS hrkL hW hE hbT hEun
          -- born above the anchor: the pillar's base is the item, reached at the feet plane
          have hfoot : lvl E = atop + 1 →
              ∃ c, PillarConforming Ext schematic slices remaining owed W (bb.y + 1) σ E bb c sh :=
            fun hEeq => braid_mint_based habove hext hgood hconnS hrkP hrkL hW hE hbT
              hbnb hEun hgE (not_held_iff_elig.mp hnhE) hnfE hEseal hfit hclean hcells
              hbelowE
              (fun T' hT' _ hg hnw hnsl hnh hnf => hmaxE T' hT' hg hnw hnsl hnh hnf)
              htopE htopGSE hblkE
              (hbase hft hscafNE E hE hEun
                ⟨hgE, not_sealedOn_iff.mpr hEseal, hnwE, hnhE, hnfE⟩ hEeq bb hbT hbnb
                sh hfit)
          -- THE PILLAR-LOCKED DISPATCH. `dependSliceOnScaffold` has made a pillar cell a
          -- gate of this slice (`SliceManager.java:981-983`) and it is not standing, so the
          -- BLOCK menu may not offer it: Java's serve loop never places from a locked slice.
          -- What Java places instead is the pillar's own base, and this is that item —
          -- `owedLive` puts the live name strictly above the anchor, the caller's bound puts
          -- it within one, so the born-above tier applies verbatim.
          have hlockfoot : ¬ Gates schematic σ.built E (owed E) σ.scaf →
              lvl E ≤ atop + 1 →
              ∃ c, PillarConforming Ext schematic slices remaining owed W (bb.y + 1) σ
                E bb c sh := by
            intro hlk hnear
            refine hfoot ?_
            have hne' : (owed E).Nonempty := by
              by_contra hcon
              rw [Finset.not_nonempty_iff_eq_empty] at hcon
              exact hlk ⟨hgE.1, fun _ _ c₁ hc₁ _ => by
                rw [hcon] at hc₁; exact absurd hc₁ (Finset.notMem_empty c₁)⟩
            have := (hW.owedLive E hne').2.1
            omega
          by_cases hgsE : GapSeeded Ext schematic slices E
          · -- gap-seeded entered mint: the cert's own gap-seeded mint arm (M2) delivers
            -- at the anchor; born above it, the base route serves
            obtain ⟨e, -, -, -, -, -, hM2, -⟩ := hW.escape
            rcases hM2 E hE hgE (not_sealedOn_iff.mpr hEseal) hnwE hnhE hnfE hgsE
                ⟨bb, hbbE, sh, hfit, hclean, hcells⟩ with hdel | hle
            · by_cases hlk : Gates schematic σ.built E (owed E) σ.scaf
              · obtain ⟨b, remaining', hc⟩ := hentry hlk (fun _ _ => Or.inr hdel)
                exact Or.inl ⟨E, b, remaining', hc⟩
              · obtain ⟨c, hpc⟩ :=
                  hlockfoot hlk (deliveredB_near_anchor hgood hW hE hdel)
                exact Or.inr ⟨E, bb, c, sh, hpc, hscafNE, hbelowE⟩
            · by_cases hac : lvl E ≤ atop
              · obtain ⟨b, remaining', hc⟩ :=
                  hentry (hW.gates_owed_of_le hac hgE) (fun _ _ => Or.inl hac)
                exact Or.inl ⟨E, b, remaining', hc⟩
              · obtain ⟨c, hpc⟩ := hfoot (by omega)
                exact Or.inr ⟨E, bb, c, sh, hpc, hscafNE, hbelowE⟩
          · rcases braid_mint habove hext hgood hconnS hrkP hrkL hW hE hbT hbnb hEun
                hgE (not_held_iff_elig.mp hnhE) hnfE hnwE hgsE hEseal
                (not_sealedOn_iff.mpr hEseal) hfit hclean hcells hbelowE
                (fun T' hT' _ hg hnw hnsl hnh hnf => hmaxE T' hT' hg hnw hnsl hnh hnf)
                htopE htopGSE hblkE with
              hdel | ⟨c, hpc⟩ | hle
            · by_cases hlk : Gates schematic σ.built E (owed E) σ.scaf
              · obtain ⟨b, remaining', hc⟩ := hentry hlk (fun _ _ => Or.inr hdel)
                exact Or.inl ⟨E, b, remaining', hc⟩
              · obtain ⟨c, hpc⟩ :=
                  hlockfoot hlk (deliveredB_near_anchor hgood hW hE hdel)
                exact Or.inr ⟨E, bb, c, sh, hpc, hscafNE, hbelowE⟩
            · exact Or.inr ⟨E, bb, c, sh, hpc, hscafNE, hbelowE⟩
            · by_cases hac : lvl E ≤ atop
              · obtain ⟨b, remaining', hc⟩ :=
                  hentry (hW.gates_owed_of_le hac hgE) (fun _ _ => Or.inl hac)
                exact Or.inl ⟨E, b, remaining', hc⟩
              · obtain ⟨c, hpc⟩ := hfoot (by omega)
                exact Or.inr ⟨E, bb, c, sh, hpc, hscafNE, hbelowE⟩
        · obtain ⟨b, remaining', hc⟩ :=
            hentry (hW.gates_owed_of_not_relocked hpmE hgE)
              (fun _ hpm => absurd hpm hpmE)
          exact Or.inl ⟨E, b, remaining', hc⟩
      · obtain ⟨b, remaining', hc⟩ :=
          hentry (hW.gates_owed_of_flat hscafNE hgE)
            (fun hne' _ => absurd hne' hscafNE)
        exact Or.inl ⟨E, b, remaining', hc⟩
    · -- the stack's top: continue the maximal begun slice
      push Not at hhigh
      have hmaxU : ∀ T' ∈ remaining, T' ≠ Tb → Gates schematic σ.built T' →
          ¬ Waiting schematic σ (T' \ σ.built) →
          ¬ SealedOn σ remaining T' →
          ¬ Held Ext schematic slices remaining T' →
          ¬ Frozen Ext schematic slices remaining σ.built T' →
          lvl T' ≤ lvl Tb + 1 := by
        intro T' hT' hne' hg' hnw' hnsl' hnh' hnf'
        by_cases hbT' : Begun σ T'
        · have := hTbmax T' hT' hbT'
          omega
        · by_cases hgt : lvl Tb < lvl T'
          · obtain ⟨C, hC, hne'', hbC, p, hp, q, hq, hgq⟩ :=
              hhigh T' hT' hbT' hg' hnw' hnh' hnf' hgt
            exact absurd ⟨C, hC, hne'', hbC, p, hp, q, hq, hgq⟩ hnsl'
          · omega
      by_cases htop : lvl Tb + 1 = σ.feet.y
      · obtain ⟨b, remaining', hc⟩ := braid_frontier habove hext hgood hconnS hdisj
          hrkL hW hft
          (fun T' hT' hg hnw hnsl hnh hnf _ _ => by
            by_cases hTT : T' = Tb
            · subst hTT; omega
            · exact hmaxU T' hT' hTT hg hnw hnsl hnh hnf)
          (fun w hwT hwnb => cov_supply hW.inv.gateSound
            ((hgood Tb (hW.rsub Tb hTb)).sub w hwT) hwnb
            (habove w ((hgood Tb (hW.rsub Tb hTb)).sub w hwT))
            (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
            hTb (hgood Tb (hW.rsub Tb hTb)).nonempty hwT
            (hW.begunGates Tb hTb hbegTb)
            (fun T' hT' hg' hnw' hnsl' hnh' hnf' => by
              by_cases hbT' : Begun σ T'
              · exact hTbmax T' hT' hbT'
              · by_cases hgt : lvl Tb < lvl T'
                · obtain ⟨C, hC, hne'', hbC, p, hp, q, hq, hgq⟩ :=
                    hhigh T' hT' hbT' hg' hnw' hnh' hnf' hgt
                  exact absurd ⟨C, hC, hne'', hbC, p, hp, q, hq, hgq⟩ hnsl'
                · omega)
            (hCS Tb hTb w hwT))
          (fun w hwT => hCS Tb hTb w hwT)
          hTb hbegTb (Or.inl htop)
        exact Or.inl ⟨Tb, b, remaining', hc⟩
      · obtain ⟨b, remaining', hc⟩ := braid_frontier habove hext hgood hconnS hdisj
          hrkL hW hft
          (fun T' hT' hg hnw hnsl hnh hnf _ _ => by
            by_cases hTT : T' = Tb
            · subst hTT; omega
            · exact hmaxU T' hT' hTT hg hnw hnsl hnh hnf)
          (fun w hwT hwnb => cov_supply hW.inv.gateSound
            ((hgood Tb (hW.rsub Tb hTb)).sub w hwT) hwnb
            (habove w ((hgood Tb (hW.rsub Tb hTb)).sub w hwT))
            (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
            hTb (hgood Tb (hW.rsub Tb hTb)).nonempty hwT
            (hW.begunGates Tb hTb hbegTb)
            (fun T' hT' hg' hnw' hnsl' hnh' hnf' => by
              by_cases hbT' : Begun σ T'
              · exact hTbmax T' hT' hbT'
              · by_cases hgt : lvl Tb < lvl T'
                · obtain ⟨C, hC, hne'', hbC, p, hp, q, hq, hgq⟩ :=
                    hhigh T' hT' hbT' hg' hnw' hnh' hnf' hgt
                  exact absurd ⟨C, hC, hne'', hbC, p, hp, q, hq, hgq⟩ hnsl'
                · omega)
            (hCS Tb hTb w hwT))
          (fun w hwT => hCS Tb hTb w hwT)
          hTb hbegTb
          (Or.inr ⟨fun C hC _ hbC => hTbmax C hC hbC, hmaxU⟩)
        exact Or.inl ⟨Tb, b, remaining', hc⟩
  · push Not at hbeg
    obtain ⟨M, hM, hgM, heligM, hnwM, -, hnfM, -, hminM⟩ :=
      hW.exists_ledger_ready hgood hrkP hne
    obtain ⟨T, hTr, hTA, hTmax⟩ := exists_max_measure
      (P := fun S => Gates schematic σ.built S ∧ ¬ Waiting schematic σ (S \ σ.built) ∧
        ¬ Held Ext schematic slices remaining S ∧
        ¬ Frozen Ext schematic slices remaining σ.built S)
      (fun S => (lvl S - lvl M).toNat) remaining
      ⟨M, hM, hgM,
        (fun hw => by
          obtain ⟨b0, hb0, hrest⟩ := hw
          exact hnwM ⟨b0, (Finset.mem_sdiff.mp hb0).1, hrest⟩),
        not_held_iff_elig.mpr heligM, hnfM⟩
    obtain ⟨hgT, hnwT, hnhT, hnfT⟩ := hTA
    -- the reusable selection bounds (nothing begun; the min-level max measure)
    have hbelowT : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T :=
      fun C hC _ hb => absurd hb (hbeg C hC)
    have hmaxT : ∀ T' ∈ remaining, Gates schematic σ.built T' →
        ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
        ¬ Held Ext schematic slices remaining T' →
        ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T := by
      intro T' hT' hg' hnw' hnsl' hnh' hnf'
      have h1 := hTmax T' hT' ⟨hg', hnw', hnh', hnf'⟩
      have h2 := hminM T' hT'
      have h3 := hminM T hTr
      omega
    have hentry : Gates schematic σ.built T (owed T) σ.scaf →
        (σ.scaf.Nonempty → PillaredMint schematic σ (T \ σ.built) →
        lvl T ≤ atop ∨ DeliveredB Ext schematic σ atop W (T \ σ.built)) →
        ∃ b remaining',
          BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ T b :=
      fun hgTo hmlow => braid_entry habove hext hgood hconnS hdisj hrkP hrkL hW hft
        (fun T' hT' hg hnw _ hnh hnf _ _ => by
          have h1 := hTmax T' hT' ⟨hg, hnw, hnh, hnf⟩
          have h2 := hminM T' hT'
          have h3 := hminM T hTr
          omega)
        (fun w hwT hwnb => cov_supply hW.inv.gateSound
          ((hgood T (hW.rsub T hTr)).sub w hwT) hwnb
          (habove w ((hgood T (hW.rsub T hTr)).sub w hwT))
          (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
          hTr (hgood T (hW.rsub T hTr)).nonempty hwT hgT
          (fun T' hT' hg hnw _ hnh hnf => by
            have h1 := hTmax T' hT' ⟨hg, hnw, hnh, hnf⟩
            have h2 := hminM T' hT'
            have h3 := hminM T hTr
            omega)
          (hCS T hTr w hwT))
        (fun w hwT => hCS T hTr w hwT)
        hTr (fun p hp hpb => hbeg T hTr ⟨p, hp, hpb⟩) hgTo hnwT hnhT hnfT
        hmlow
        (fun C hC _ hb => absurd hb (hbeg C hC))
        (Or.inr ⟨hbelowT, hmaxT⟩)
    by_cases hscafNE : σ.scaf.Nonempty
    · by_cases hpmT : PillaredMint schematic σ (T \ σ.built)
      · -- the mint tier: the exit route where it reaches, the base route above the anchor
        obtain ⟨bb, hbbT, sh, hfit, hclean, hcells⟩ := hpmT
        have hbT : bb ∈ T := (Finset.mem_sdiff.mp hbbT).1
        have hbnb : bb ∉ σ.built := (Finset.mem_sdiff.mp hbbT).2
        have hbyT : bb.y = lvl T := (hgood T (hW.rsub T hTr)).lvl_lev bb hbT
        have htopT : ∀ T' ∈ remaining, Gates schematic σ.built T' →
            ¬ SealedOn σ remaining T' → ¬ Waiting schematic σ (T' \ σ.built) →
            ¬ Held Ext schematic slices remaining T' →
            ¬ Frozen Ext schematic slices remaining σ.built T' →
            ¬ GapSeeded Ext schematic slices T' →
            Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T :=
          fun T' hT' hg hnsl hnw hnh hnf _ _ => hmaxT T' hT' hg hnw hnsl hnh hnf
        have htopGST : ∀ T' ∈ remaining, Gates schematic σ.built T' →
            ¬ SealedOn σ remaining T' → ¬ Waiting schematic σ (T' \ σ.built) →
            ¬ Held Ext schematic slices remaining T' →
            ¬ Frozen Ext schematic slices remaining σ.built T' →
            GapSeeded Ext schematic slices T' →
            Pillared schematic σ (T' \ σ.built) → lvl T' ≤ lvl T :=
          fun T' hT' hg hnsl hnw hnh hnf _ _ => hmaxT T' hT' hg hnw hnsl hnh hnf
        have hblkT : sh = Shape.gap → ResidentCert Ext schematic slices remaining
            (windowStep (W.filter (fun q => q.y = bb.y)) bb) (bb.y + 1) (bb.y + 2)
            ⟨insert bb σ.built, insert bb.down σ.scaf, bb.up⟩ := by
          intro hgap
          refine ResidentCert.filter_completion_blk habove hgood hW hTr hbT hbnb
            (hgap ▸ hfit) (hgap ▸ hclean) htopT htopGST ?_
          rw [show bb.y + 1 = lvl T + 1 by rw [hbyT]]
          exact slice_leave_escape habove hext hgood hconnS hrkL hW hTr hbT (hbeg T hTr)
        -- born above the anchor: the pillar's base is the item, reached at the feet plane
        have hfoot : lvl T = atop + 1 →
            ∃ c, PillarConforming Ext schematic slices remaining owed W (bb.y + 1) σ T bb c sh :=
          fun hTeq => braid_mint_based habove hext hgood hconnS hrkP hrkL hW hTr hbT
            hbnb (hbeg T hTr) hgT (not_held_iff_elig.mp hnhT) hnfT
            (fun C hC _ hb => absurd hb (hbeg C hC)) hfit hclean hcells hbelowT
            (fun T' hT' _ hg hnw hnsl hnh hnf => hmaxT T' hT' hg hnw hnsl hnh hnf)
            htopT htopGST hblkT
            (hbase hft hscafNE T hTr (hbeg T hTr)
              ⟨hgT, not_sealedOn_iff.mpr (fun C hC _ hb => absurd hb (hbeg C hC)),
                hnwT, hnhT, hnfT⟩ hTeq bb hbT hbnb sh hfit)
        -- THE PILLAR-LOCKED DISPATCH. `dependSliceOnScaffold` has made a pillar cell a
        -- gate of this slice (`SliceManager.java:981-983`) and it is not standing, so the
        -- BLOCK menu may not offer it: Java's serve loop never places from a locked slice.
        -- What Java places instead is the pillar's own base, and this is that item —
        -- `owedLive` puts the live name strictly above the anchor, the caller's bound puts
        -- it within one, so the born-above tier applies verbatim.
        have hlockfoot : ¬ Gates schematic σ.built T (owed T) σ.scaf →
            lvl T ≤ atop + 1 →
            ∃ c, PillarConforming Ext schematic slices remaining owed W (bb.y + 1) σ T bb c sh := by
          intro hlk hnear
          refine hfoot ?_
          have hne' : (owed T).Nonempty := by
            by_contra hcon
            rw [Finset.not_nonempty_iff_eq_empty] at hcon
            exact hlk ⟨hgT.1, fun _ _ c₁ hc₁ _ => by
              rw [hcon] at hc₁; exact absurd hc₁ (Finset.notMem_empty c₁)⟩
          have := (hW.owedLive T hne').2.1
          omega
        by_cases hgsT : GapSeeded Ext schematic slices T
        · -- gap-seeded entered mint: the cert's own gap-seeded mint arm (M2) delivers
          -- at the anchor; born above it, the base route serves
          obtain ⟨e, -, -, -, -, -, hM2, -⟩ := hW.escape
          rcases hM2 T hTr hgT
              (not_sealedOn_iff.mpr (fun C hC _ hb => absurd hb (hbeg C hC)))
              hnwT hnhT hnfT hgsT ⟨bb, hbbT, sh, hfit, hclean, hcells⟩ with hdel | hle
          · by_cases hlk : Gates schematic σ.built T (owed T) σ.scaf
            · obtain ⟨b, remaining', hc⟩ := hentry hlk (fun _ _ => Or.inr hdel)
              exact Or.inl ⟨T, b, remaining', hc⟩
            · obtain ⟨c, hpc⟩ :=
                hlockfoot hlk (deliveredB_near_anchor hgood hW hTr hdel)
              exact Or.inr ⟨T, bb, c, sh, hpc, hscafNE, hbelowT⟩
          · by_cases hac : lvl T ≤ atop
            · obtain ⟨b, remaining', hc⟩ :=
                hentry (hW.gates_owed_of_le hac hgT) (fun _ _ => Or.inl hac)
              exact Or.inl ⟨T, b, remaining', hc⟩
            · obtain ⟨c, hpc⟩ := hfoot (by omega)
              exact Or.inr ⟨T, bb, c, sh, hpc, hscafNE, hbelowT⟩
        · rcases braid_mint habove hext hgood hconnS hrkP hrkL hW hTr hbT hbnb
              (hbeg T hTr) hgT (not_held_iff_elig.mp hnhT) hnfT hnwT hgsT
              (fun C hC _ hb => absurd hb (hbeg C hC))
              (not_sealedOn_iff.mpr (fun C hC _ hb => absurd hb (hbeg C hC)))
              hfit hclean hcells hbelowT
              (fun T' hT' _ hg hnw hnsl hnh hnf => hmaxT T' hT' hg hnw hnsl hnh hnf)
              htopT htopGST hblkT with
            hdel | ⟨c, hpc⟩ | hle
          · by_cases hlk : Gates schematic σ.built T (owed T) σ.scaf
            · obtain ⟨b, remaining', hc⟩ := hentry hlk (fun _ _ => Or.inr hdel)
              exact Or.inl ⟨T, b, remaining', hc⟩
            · obtain ⟨c, hpc⟩ :=
                hlockfoot hlk (deliveredB_near_anchor hgood hW hTr hdel)
              exact Or.inr ⟨T, bb, c, sh, hpc, hscafNE, hbelowT⟩
          · exact Or.inr ⟨T, bb, c, sh, hpc, hscafNE, hbelowT⟩
          · by_cases hac : lvl T ≤ atop
            · obtain ⟨b, remaining', hc⟩ :=
                hentry (hW.gates_owed_of_le hac hgT) (fun _ _ => Or.inl hac)
              exact Or.inl ⟨T, b, remaining', hc⟩
            · obtain ⟨c, hpc⟩ := hfoot (by omega)
              exact Or.inr ⟨T, bb, c, sh, hpc, hscafNE, hbelowT⟩
      · obtain ⟨b, remaining', hc⟩ :=
          hentry (hW.gates_owed_of_not_relocked hpmT hgT)
            (fun _ hpm => absurd hpm hpmT)
        exact Or.inl ⟨T, b, remaining', hc⟩
    · obtain ⟨b, remaining', hc⟩ :=
        hentry (hW.gates_owed_of_flat hscafNE hgT)
          (fun hne' _ => absurd hne' hscafNE)
      exact Or.inl ⟨T, b, remaining', hc⟩

/-- **Legacy progress: the braid menu is never empty under the parked discipline.**
At the anchor (feet at the stack top) the three topped tiers serve; one low (the
post-mint parked state) the carried follow-up is the offer — the gap dependent is a
block item from the literal feet (`braid_followup_block`), and the diag2 continuation
is the pillar tier's own item (`braid_followup_pillar`). Those are the only two parked
shapes this driver admits. `LegacyParked` is an explicit premise rather than a scheduler
field so retained cross-level work does not lose the structural invariant. -/
theorem BraidSched.progress {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hparked : LegacyParked Ext schematic slices remaining W atop σ)
    (hCS : CornerServedAt Ext schematic slices remaining W σ)
    -- THE PILLAR-WORLD RESIDUE (`hbase`): threaded to `progress_topped`, the
    -- scaffold-bearing anchor-born-mint base route (see `progress_topped`'s note).
    (hbase : σ.feet.y = atop → σ.scaf.Nonempty →
      ∀ Td ∈ remaining, ¬ Begun σ Td → Minted Ext schematic slices remaining σ Td →
        lvl Td = atop + 1 → ∀ bd ∈ Td, bd ∉ σ.built → ∀ shd,
          ShapeFits schematic σ bd shd →
          ∀ c ∈ shd.cells bd, (∀ c' ∈ shd.cells bd, c.y ≤ c'.y) → BaseRoute Ext σ c)
    (hne : remaining ≠ []) :
    (∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ T b) ∨
    (∃ T b c sh, PillarConforming Ext schematic slices remaining owed W (b.y + 1) σ T b c sh ∧
      σ.scaf.Nonempty ∧ ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T) := by
  classical
  rcases hparked with hft | ⟨hlow, hfu⟩
  · exact BraidSched.progress_topped habove hext hgood hconnS hdisj hrkP hrkL hW hft
      hCS hbase hne
  · rcases hfu with
      ⟨T', hT', b', hb'T', hb'nb, hfeet, hby, hnbeg, hgT, heligT, hnfT, hnoseal,
        hbelowS, hsolid, hgateb, hcert⟩ |
      ⟨T', hT', b', hb'T', hb'nb, hby, hnbeg, hgT, heligT, hnfT, hnoseal, hbelowS,
        d, hd, hfeet, hscafd, hfreeC, hgatec, hup1, hup2, hcert⟩
    · -- the gap follow-up: the dependent is a block item from the literal feet
      have hT'lev : ∀ p ∈ T', p.y = lvl T' := (hgood T' (hW.rsub T' hT')).lvl_lev
      have hsepT : ∀ R ∈ remaining, DangerHold Ext schematic slices remaining R →
          (∃ bR ∈ R, ∃ cP, inPlus bR cP ∧ cP.down ∈ schematic ∧ cP.down ∉ σ.built ∧
            ∃ E ∈ remaining, cP.down ∈ E ∧ ¬ Begun σ E ∧ E ≠ T') ∨
          GapSeeded Ext schematic slices R := by
        intro R hRr hd
        rcases hW.sep R hRr hd with
          ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun⟩ | hs
        · by_cases hET : E = T'
          · have hsT : cP.down ∈ T' := hET ▸ hsE
            have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
            have h2 := hT'lev cP.down hsT
            by_cases hout : ∃ bR' ∈ R, ∃ cP', inPlus bR' cP' ∧ cP'.down ∈ schematic ∧
                cP'.down ∉ σ.built ∧ cP'.down ∉ T'
            · obtain ⟨bR', hbR', cP', hplus', hcs', hsnb', hnT⟩ := hout
              obtain ⟨E', hE', hsE'⟩ := hW.cover cP'.down hcs' hsnb'
              have hE'T : E' ≠ T' := fun h => hnT (h ▸ hsE')
              have hE'un : ¬ Begun σ E' := by
                intro hbeg
                have h1 := hbelowS E' hE' hE'T hbeg
                have hsy' :=
                  reserved_below hbR' (hgood R (hW.rsub R hRr)).lvl_lev hplus'
                have h3 := (hgood E' (hW.rsub E' hE')).lvl_lev cP'.down hsE'
                omega
              exact Or.inl ⟨bR', hbR', cP', hplus', hcs', hsnb', E', hE', hsE',
                hE'un, hE'T⟩
            · by_cases hseed : GapSeeded Ext schematic slices R
              · exact Or.inr hseed
              · exfalso
                push Not at hout
                obtain ⟨U₀, hU₀r, hdrU₀⟩ := hd
                obtain ⟨rr, dd, hp1, hU₀lev, hp3, hp4⟩ := hdrU₀
                have hU₀T : U₀ ≠ T' := by
                  rintro rfl
                  have := hU₀lev cP.down hsT
                  omega
                have hRT : R ≠ T' := by
                  rintro rfl
                  omega
                exact hnfT ⟨R, hRr, hRT,
                  ⟨U₀, hU₀r, hU₀T, rr, dd, hp1, hU₀lev, hp3, hp4⟩,
                  ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT⟩, hout, hseed⟩
          · exact Or.inl ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun, hET⟩
        · exact Or.inr hs
      obtain ⟨remaining', hc⟩ := braid_followup_block habove hext hgood hconnS hdisj
        hrkL hW hT' hb'T' hb'nb hfeet hby hnbeg hgT heligT hnfT hnoseal hgateb hcert
        hsepT (hCS T' hT' b' hb'T')
      exact Or.inl ⟨T', b', remaining', hc⟩
    · -- the diag2 follow-up: dispatch to the pillar tier (`braid_followup_pillar`)
      exact Or.inr ⟨T', b', b'.side d, .diag1 d,
        braid_followup_pillar hgood hW hT' hb'T' hb'nb hby hnbeg hgT heligT hnfT hnoseal
          hd hfeet hscafd hfreeC hgatec hup1 hup2 hcert,
        ⟨(b'.side d).down, hscafd⟩, hbelowS⟩

/-- **Completion for the scaffold-free driver** — the headline's own driver, carrying no
delivery hypothesis at all. Scaffold-freeness is self-sustaining in this class: a block
step keeps the scaffold set verbatim (`step`), and the pillar tier is only ever *offered*
at a scaffold-bearing state (`progress`'s second disjunct carries `σ.scaf.Nonempty` — not
because the tier needs a standing pillar, which it does not, but because the selection
reaches it only inside that case: while nothing stands, `deliv`'s pillar arm is dead, so
every unsuspended slice is delivered and the entry tier serves), so from a scaffold-free
state the menu is always a block item and the next state is scaffold-free again. Two
consequences: the
measure is the unbuilt count alone, and the anchor-born pillared mint settles itself — with
no scaffold standing, `deliv`'s pillar arm is dead and the class invariant's own delivery
disjunction covers the mint at the anchor plane, so `progress`'s pillar-world residue is
discharged on the spot.

Scaffold-freeness is a statement about the *persistent* scaffold set, never about placing no
pillars. A served fit's pillar cells are jump-placed and broken inside the placement's own
run — `ShapeFits.placeEntryBlock` emits `.returnManeuver … .scaffold … .placeBlock b …
.unscaffold …` for `gap`/`diag1`/`diag2` and concludes `σ'.scaf = σ.scaf`, which is exactly
what `PlacedRun` (and `step`) demand — so a schematic whose blocks admit only pillar shapes
(a cap over a hollow column, reachable solely from a neighbouring wall top: its unique fit
is `diag1`, approach `b.y`, hence a `WalkReach` at any anchor at or above its level) is
built here with real scaffold placements and an empty scaffold set between steps. What
`σ.scaf ≠ ∅` models is a pillar left STANDING across placements — Java's persistent
scaffold works, the `ScafPin`/`stepPillar` world — and that is the tier this driver never
enters. -/
theorem BraidSched.complete_flat {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (W : Finset Pos) (atop : ℤ) (σ : State)
      (owed : Finset Pos → Finset Pos),
      (schematic \ σ.built).card ≤ n → σ.scaf = ∅ →
      BraidSched Ext schematic slices remaining W atop atop σ owed →
      LegacyParked Ext schematic slices remaining W atop σ →
      ∃ es σ', WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = schematic ∧ σ'.scaf = ∅ ∧ blocky es := by
  intro n
  induction n with
  | zero =>
    intro remaining W atop σ owed hlen hscaf hW hparked
    have hall : schematic ⊆ σ.built := by
      intro q hq
      by_contra hqb
      have h1 := Finset.card_pos.mpr ⟨q, Finset.mem_sdiff.mpr ⟨hq, hqb⟩⟩
      omega
    exact ⟨[], σ, .nil hW.inv, Finset.Subset.antisymm hW.builtSub hall, hscaf, blocky_nil⟩
  | succ n ih =>
    intro remaining W atop σ owed hlen hscaf hW hparked
    have hflat : ¬ σ.scaf.Nonempty := by
      rw [hscaf]
      exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
    by_cases hne : remaining = []
    · subst hne
      have hall : schematic ⊆ σ.built := by
        intro q hq
        by_contra hqb
        obtain ⟨U, hU, -⟩ := hW.cover q hq hqb
        cases hU
      exact ⟨[], σ, .nil hW.inv, Finset.Subset.antisymm hW.builtSub hall, hscaf, blocky_nil⟩
    · rcases BraidSched.progress habove hext hgood hconnS
        hdisj hrkP hrkL hW hparked (cornerServedAt_of_scaf_empty hscaf)
        (fun _ hscafNE => absurd hscafNE hflat) hne with
        ⟨T, b, remaining', hc⟩ | ⟨T, b, c, sh, hpc, hscafNE, hbelowSt⟩
      case inr => exact absurd hscafNE hflat
      obtain ⟨es₁, σ₁, owed₁, hrun₁, hbl₁, hbuilt₁, hscaf₁, hfeet₁, hW₁⟩ :=
        BraidSched.step habove hext hgood hconnS hdisj hrkL hW hc
      have hparked₁ : LegacyParked Ext schematic slices remaining'
          (windowStep W b) (b.y + 1) σ₁ := by
        unfold LegacyParked
        left
        rw [hfeet₁]
        simp only [Pos.up_y]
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
      obtain ⟨es₂, σ₂, hrun₂, hfin, hscaf₂, hbl₂⟩ :=
        ih remaining' (windowStep W b) (b.y + 1) σ₁ owed₁ hlen₁
          (by rw [hscaf₁, hscaf]) hW₁ hparked₁
      exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, hscaf₂,
        blocky_append hbl₁ hbl₂⟩

/-- **The first block, from the exterior start.** The pristine minimal-level witness of
the span tower, landing in the braid class: the window opens as the single placed entry,
every other unlocked slice is ground-served beneath the landing or seeds on the fresh
block with the fresh leave corridor carried, and the escape certificate runs down the
served slice's own leave corridor.

The start need only stand on the terrain (`0 ≤ start.y`), not above the build. The
witness has no schematic gate at all, so `hbottom` — the solve-time terrain check — pins
it to `lvl T = 0`: the walk in is level all the way (no ascent, which the travel
primitives do not offer), and `ground_shape`'s support is the terrain strictly beneath
it. Nothing after this landing mentions `start`; the invariant is established at
`bT.up`. -/
theorem BraidSched.init {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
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
    (hbottom : BottomSupported schematic slices)
    (hstartY : 0 ≤ start.y) :
    ∃ (remaining' : List (Finset Pos)) (W : Finset Pos) (atop : ℤ)
      (es : List Event) (σ₁ : State) (owed : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ₁ ∧ blocky es ∧
      σ₁.scaf = ∅ ∧ σ₁.feet.y = atop ∧
      BraidSched Ext schematic slices remaining' W atop atop σ₁ owed := by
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
    absurd (hgT.1 b hb q hq hgb) (Finset.notMem_empty _)
  -- the pristine witness has no schematic gate at all, so the terrain check pins it to
  -- the floor: the whole walk in is level, and the entry support is terrain below it
  have hlvl0T : lvl T = 0 := by
    obtain ⟨w, hw⟩ := hgoodT.nonempty
    have h1 := hTlev w hw
    have h2 := hbottom T hTs hnogateT w hw
    omega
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
    hescn.walk_in hstart (by omega)
  have hmountw : Maneuver Ext σ₀ σ₀.feet ((sh.support bT).up) :=
    mount hI₀ habove hfit hbT hTsub hTlev (fun q _ => hun₀ q) (by omega) hadjn hwalkin
  have hairT : ¬ σ₀.solid bT := by
    rintro (h | h | h)
    · have := habove bT (hTsub bT hbT)
      omega
    · exact hun₀ bT h
    · exact absurd h (Finset.notMem_empty _)
  obtain ⟨es₂, σ₁, hrun₂, hb₁, hf₁, hs₁, hbl₂, es₀, hes, hnone⟩ :=
    hfit.placeEntryBlock habove (hTsub bT hbT) hairT
      (fun r hr hgr => hgT.1 bT hbT r hr hgr) hclean hI₀
      (by change (sh.support bT).y < start.y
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
    · push Not at hout
      obtain ⟨U₀, hU₀r, hdrU₀⟩ := hd
      have hU₀s : U₀ ∈ slices := hsub' U₀ hU₀r
      obtain ⟨rr, dd, hp1, hU₀lev, hp3, hp4⟩ := hdrU₀
      by_cases hseed : GapSeeded Ext schematic slices R
      · exact Or.inr hseed
      · by_cases hall : ∃ b' ∈ R, ∃ c, inPlus b' c ∧ c.down ∈ schematic
        · exfalso
          obtain ⟨b', hb', c, hplus, hcs⟩ := hall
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
            ⟨b', hb', c, hplus, hcs, hun₀ _, hcT⟩, ?_, hseed⟩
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
          exfalso
          refine hseed (no_direct_support_seeded (hgood R hRs) (hconnS R hRs)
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
  have hcorrAllT : ∀ w ∈ T,
      Escape Ext (⟨insert bT ∅, ∅, bT.up⟩ : State) (w.y + 1) w.col := by
    intro w hw
    have hesc : Escape Ext (⟨insert bT ∅, ∅, bT.up⟩ : State) (lvl T + 1) w.col :=
      escape_along_top hopenI (hconnT bT hbT w hw) hcorrTI
    simpa only [hTlev w hw] using hesc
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
        refine Or.inl (Or.inr (Or.inl ⟨b₃, hb₃, sh₃, hfit₃, hclean₃, ?_, ?_⟩))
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
            exact Or.inr (Or.inl ⟨bT, Finset.mem_insert_self _ _, d, hd,
              heq.trans (by rw [hx1])⟩)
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
    have hTsingle : ∀ p ∈ T, p = bT := by
      intro p hp
      by_contra hpne
      refine hfin ⟨p, Finset.mem_sdiff.mpr ⟨hp, ?_⟩⟩
      intro h
      rcases Finset.mem_insert.mp h with h | h
      · exact hpne h
      · exact absurd h (Finset.notMem_empty _)
    have hB : BraidSched Ext schematic slices (slices.filter (· ≠ T))
        (insert bT ∅) (bT.y + 1) (bT.y + 1) ⟨insert bT ∅, ∅, bT.up⟩ (fun _ => ∅) := by
      refine ⟨hrun.last_inv, hbSub₁,
        fun c hc => absurd hc (Finset.notMem_empty c), ?_, ?_,
        fun U hU => (List.mem_filter.mp hU).1,
        hdisj.sublist List.filter_sublist, ?_, ?_, ?_,
        hsepI _ (fun U hU => (List.mem_filter.mp hU).1)
          (fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩),
        ?_, ?_, fun q hq => hq, ?_, ?_, le_refl _, ?_, ?_, ?_,
        fun hsc => absurd hsc (by simp), fun _ hne' => absurd hne' (by simp)⟩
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
      · -- begun tops: the completed singleton is out of the pending list
        intro C hC' hbegC' p hpC hpb
        have := hbegun₁ C ((List.mem_filter.mp hC').1) hbegC'
        subst this
        exact absurd hC' (by
          intro h
          have := (List.mem_filter.mp h).2
          simp at this)
      · -- Java's unlock discipline at the singleton landing: the only begun slice is
        -- the entry, and it has no schematic gate at all
        intro S hSs hbegS g hg' hgS p hpS q hq hgq
        have hST := hbegun₁ S hSs hbegS
        subst hST
        exact hnogateT p hpS q ((hgood g ((List.mem_filter.mp hg').1)).sub q hq) hgq
      · -- window level
        intro q hq
        rcases Finset.mem_insert.mp hq with rfl | hq
        · rfl
        · exact absurd hq (Finset.notMem_empty _)
      · -- placements at or above the begun: out of the pending list here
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
        exact EscapeCert.resident_of_noscaf rfl (le_refl _)
          (by
            intro T' hT'r hg' hnsl' hnw' hnh' hnf' hpil'
            right
            obtain ⟨b', hb', sh', hfit', -, -⟩ := hpil'
            have hb'T' := (Finset.mem_sdiff.mp hb').1
            have hlev' := (hgood T' ((List.mem_filter.mp hT'r).1)).lvl_lev b' hb'T'
            have hble : b'.y ≤ (sh'.support b').y + 2 := block_le_of_support rfl
            have h0b : 0 ≤ bT.y := habove bT hbschem
            rcases hfit'.hsupp with hgr | hbu | hsc
            · omega
            · rcases Finset.mem_insert.mp hbu with heq | h0
              · have hsy : (sh'.support b').y = bT.y := by rw [heq]
                omega
              · exact absurd h0 (Finset.notMem_empty _)
            · exact absurd hsc (Finset.notMem_empty _))
          (init_escape hext hdisj hTs hTlev hconnT hbT hbschem h0T (hrkL T hTs))
      · -- delivery at the landing
        intro T' hT'r hg''
        have hT'ne : T' ≠ T := by
          have := (List.mem_filter.mp hT'r).2
          simpa using this
        rcases hdelivOther T' ((List.mem_filter.mp hT'r).1) hT'ne hg'' with h | h
        · exact Or.inl h
        · exact Or.inr (Or.inl h)
    exact ⟨slices.filter (· ≠ T), insert bT ∅, bT.y + 1, es₂,
      ⟨insert bT ∅, ∅, bT.up⟩, fun _ => ∅, hrun, hbl₂, rfl, rfl, hB⟩
  case pos =>
    have hB : BraidSched Ext schematic slices slices (insert bT ∅) (bT.y + 1)
        (bT.y + 1)
        ⟨insert bT ∅, ∅, bT.up⟩ (fun _ => ∅) := by
      refine ⟨hrun.last_inv, hbSub₁,
        fun c hc => absurd hc (Finset.notMem_empty c), ?_, ?_,
        fun U hU => hU, hdisj, fun S hS =>
        Or.inl hS, ?_, ?_, hsepI slices (fun U hU => hU) (fun U hU _ => hU),
        ?_, ?_, fun q hq => hq, ?_, ?_, le_refl _, ?_, ?_, ?_,
        fun hsc => absurd hsc (by simp), fun _ hne' => absurd hne' (by simp)⟩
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
      · -- begun tops: only the placed entry is built, and its own tops are clear
        intro C hC hbegC p hpC hpb
        have := hbegun₁ C hC hbegC
        subst this
        rcases Finset.mem_insert.mp hpb with heq | h
        · rw [heq]
          exact htopsI _ hbT
        · exact absurd h (Finset.notMem_empty _)
      · -- Java's unlock discipline: the served slice is the only begun one, and it
        -- has no schematic gate at all
        intro S hSs hbegS g hg hgS p hpS q hq hgq
        have hST := hbegun₁ S hSs hbegS
        subst hST
        exact hnogateT p hpS q ((hgood g hg).sub q hq) hgq
      · -- window level
        intro q hq
        rcases Finset.mem_insert.mp hq with rfl | hq
        · rfl
        · exact absurd hq (Finset.notMem_empty _)
      · -- placements at or above the begun
        intro U hU hbeg
        have := hbegun₁ U hU hbeg
        subst this
        change lvl U + 1 ≤ bT.y + 1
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
        exact EscapeCert.resident_of_noscaf rfl (le_refl _)
          (by
            intro T' hT'r hg' hnsl' hnw' hnh' hnf' hpil'
            right
            obtain ⟨b', hb', sh', hfit', -, -⟩ := hpil'
            have hb'T' := (Finset.mem_sdiff.mp hb').1
            have hlev' := (hgood T' hT'r).lvl_lev b' hb'T'
            have hble : b'.y ≤ (sh'.support b').y + 2 := block_le_of_support rfl
            have h0b : 0 ≤ bT.y := habove bT hbschem
            rcases hfit'.hsupp with hgr | hbu | hsc
            · omega
            · rcases Finset.mem_insert.mp hbu with heq | h0
              · have hsy : (sh'.support b').y = bT.y := by rw [heq]
                omega
              · exact absurd h0 (Finset.notMem_empty _)
            · exact absurd hsc (Finset.notMem_empty _))
          (init_escape hext hdisj hTs hTlev hconnT hbT hbschem h0T (hrkL T hTs))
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
            omega
        · rcases hdelivOther T' hT'r hTT hg'' with h | h
          · exact Or.inl h
          · exact Or.inr (Or.inl h)
    exact ⟨slices, insert bT ∅, bT.y + 1, es₂, ⟨insert bT ∅, ∅, bT.up⟩,
      fun _ => ∅, hrun, hbl₂, rfl, rfl, hB⟩

/-- **Conditional buildability for the stack-braid class.** The slices are computed
(`theSlices`), their structure and every band rank are theorems, and the exterior is
the canonical plain. From an exterior start standing on that plain, however the
black-box strategy chooses among the braid menu's blocks — all co-open slices'
frontiers, fresh entries at or above the stack, parked and gap-seeded slices
re-landed at their blockers' completions — the physically executed walk run finishes
the build, block by block. `hbottom` records the solve-time terrain check on every
schematic-gateless slice after terrain normalization; it is also what puts the first
slice on the floor, so `hstartY` asks only that the player not begin underground —
the same row as the build is fine, as in Java's `PlannerTest` worlds.
`braid_buildable_from_the_plain` discharges even that. Only one seed per connected
slice is used, so long overhangs are in scope; the constructor's unique-bottom
restriction is stronger than this theorem needs. The driver is `complete_flat`: the
start is scaffold-free and the class keeps it so — `CornerServedAt` requires a
standing-dependent witness backed by persistent scaffold, impossible when
`σ.scaf = ∅`. -/
theorem braid_buildable_on_foot (schematic : Finset Pos) (start : Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbottom : BottomSupported schematic (theSlices schematic))
    (hstart : extOf schematic start.col)
    (hstartY : 0 ≤ start.y) :
    ∃ es σ', WalkRun (extOf schematic) schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ' ∧
      σ'.built = schematic ∧ σ'.scaf = ∅ ∧ blocky es := by
  have hgood := theSlices_good_of_bottom hbottom
  have hext : ∀ c, extOf schematic c → ∀ yy : ℤ, colPos c yy ∉ schematic :=
    fun c hc yy hmem => by rcases hc with h | h | h | h <;> · have h1 := h _ hmem; simp at h1
  by_cases hne : theSlices schematic = []
  · refine ⟨[], _, .nil ⟨by rintro s (h | h) <;> exact absurd h (Finset.notMem_empty s),
      fun p hp => absurd hp (Finset.notMem_empty p)⟩, ?_, rfl, blocky_nil⟩
    change (∅ : Finset Pos) = schematic
    refine (Finset.eq_empty_iff_forall_notMem.mpr fun q hq => ?_).symm
    obtain ⟨S, hS, -⟩ := theSlices_cover q hq
    rw [hne] at hS
    cases hS
  · obtain ⟨remaining', W, atop₁, es₁, σ₁, owed₁, hrun₁, hbl₁, hscaf₁, hft₁, hW₁⟩ :=
      BraidSched.init habove hext
      hgood theSlices_conn theSlices_disj
      theSlices_cover theSlices_rkP theSlices_rkL hne hstart hbottom hstartY
    obtain ⟨es₂, σ₂, hrun₂, hfin, hscaf₂, hbl₂⟩ := BraidSched.complete_flat habove hext
      hgood theSlices_conn theSlices_disj
      theSlices_rkP theSlices_rkL
      (schematic \ σ₁.built).card
      remaining' W atop₁ σ₁ owed₁ le_rfl hscaf₁ hW₁ (Or.inl hft₁)
    exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, hscaf₂,
      blocky_append hbl₁ hbl₂⟩

/-- **Unconditional buildability for the stack-braid class.** `braid_buildable_on_foot`
with the start supplied rather than assumed: the player begins with their feet on the
terrain surface (`start.y = 0`) one column west of the schematic's western face, which is
exterior by construction. Nothing about the world is assumed beyond the two geometric
facts about the schematic itself — it sits at or above the floor, and Java's terrain check
passes. -/
theorem braid_buildable_from_the_plain (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbottom : BottomSupported schematic (theSlices schematic)) :
    ∃ start : Pos, start.y = 0 ∧ extOf schematic start.col ∧
      (∀ q ∈ schematic, start.x < q.x) ∧
      ∃ es σ', WalkRun (extOf schematic) schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ' ∧
        σ'.built = schematic ∧ σ'.scaf = ∅ ∧ blocky es := by
  classical
  obtain ⟨x₀, hx₀⟩ : ∃ x₀ : ℤ, ∀ q ∈ schematic, x₀ < q.x := by
    by_cases hne : schematic.Nonempty
    · refine ⟨(schematic.image Pos.x).min' (hne.image _) - 1, fun q hq => ?_⟩
      have := Finset.min'_le (schematic.image Pos.x) q.x (Finset.mem_image_of_mem _ hq)
      omega
    · exact ⟨0, fun q hq => absurd ⟨q, hq⟩ hne⟩
  exact ⟨⟨x₀, 0, 0⟩, rfl, Or.inl hx₀, hx₀,
    braid_buildable_on_foot schematic ⟨x₀, 0, 0⟩ habove hbottom (Or.inl hx₀) le_rfl⟩

end Builder
