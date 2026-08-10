import TwoPlane

/-!
# The guarantee: the menu never empties, any choice from it is safe, the build finishes

The strategy proved here is a *menu*, not a chooser. At every scheduler state, the menu
names the blocks that may legally be placed next; which one actually gets placed is a
black box. The menu has two arms — the ordinary braid item (`BraidConforming`,
`Braid.lean`) and the retained-altitude item (`RetainedBlockConforming`, `Braid.lean`),
packaged as `MenuE` (`TwoPlane.lean`) — and the four theorems below are the whole
guarantee:

* `menu_nonempty` — while schematic blocks remain, the menu offers at least one item;
* `any_menu_choice_safe` / `any_retained_choice_safe` — for ANY item of either arm
  (universally quantified — nothing in the statements or proofs picks a block), one
  legal run places exactly that block, re-establishes every invariant at the landing,
  and leaves the schematic completable;
* `strategy_completes_any_schematic` — end to end, with the class machinery discharged:
  a legal, walk-justified, block-by-block run builds exactly the schematic, from a
  start the theorem constructs rather than assumes.

The vocabulary, and where each piece is defined:

* `WalkRun`, `Inv`, `blocky` (`Rules.lean`) — a legal run: every event is a `Step`
  (the placement physics and the gate constraint), every state keeps gate soundness,
  every teleport carries its own descent-only movement witness, every placement is a
  single block.
* `BraidConforming`, `RetainedBlockConforming`, `windowStep` (`Braid.lean`) — the menu.
* `BraidSchedE`, `ParkedE`, `MenuE` (`TwoPlane.lean`) — the three-plane scheduler class
  the strategy maintains: the anchor `atop`, the retained escape plane `escY`, and the
  delivery plane `certY`, with `atop ≤ escY ≤ certY` mirroring the Java planner's
  `playerSuperposition` / `escapeY` / delivery entitlement.
* `theSlices`, `BottomSupported`, `GoodSlice`, `HasPeel`, `HasLeaveRank`
  (`Strategy.lean`/`Progress.lean`) — the slicer and its band ranks, computed from the
  schematic.

The slice-structure hypotheses (`hgood`/`hconnS`/`hdisj`/`hrkP`/`hrkL`) are parameters
of the first three statements so they cover any conforming slicing; for the computed
slices they are theorems (`theSlices_good_of_bottom`, `theSlices_conn`,
`theSlices_disj`, `theSlices_rkP`, `theSlices_rkL` in `Progress.lean`), which is how
the end-to-end theorem discharges them. The one genuine input contract left standing
is `BottomSupported`: after terrain normalization, every connected slice with no
schematic gate rests on the floor — the same check Java's own solve-time registration
enforces by throwing.

Each theorem is stated here in full and proved from its original in
`TwoPlane.lean`/`Braid.lean`, so the statement printed on this page is kernel-checked
against the statement proved there. `AxiomCheck.lean` audits exactly these
declarations.
-/

namespace Builder

/-- **The menu never empties.** At any state of the three-plane scheduler class — nothing
standing (`σ.scaf = ∅`), the player parked at or below the anchor (`ParkedE`) — with
pending slices remaining, the menu offers an item: an ordinary `BraidConforming` block at
its own certified plane, or a retained-altitude block together with the re-anchored class
it steps against (`MenuE`, `TwoPlane.lean`).

The witness inside the existential is confined to it: nothing about which block Java (or
anyone) actually places can be read back out of this theorem. Invariant preservation for
whatever IS placed is the two safety theorems below. -/
theorem menu_nonempty {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ owed)
    (hparked : ParkedE atop σ)
    (hne : remaining ≠ []) :
    MenuE Ext schematic slices remaining owed W σ :=
  BraidSchedE.progress habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hparked hne

/-- **Anything on the menu's ordinary arm is safe.** The item is a universally quantified
hypothesis: an arbitrary `BraidConforming` at an arbitrary certified plane `certY`, judged
at an arbitrary state of the class. For whatever the black box picks, there is a legal,
blocky, scaffold-neutral run that places exactly that block, lands the player atop it, and
leaves the state

* back inside the class at the stepped window, the new anchor `b.y + 1`, the escape plane
  retained at Java's cap `min (b.y + 2) certY`, and the same delivery plane — with the
  player parked and nothing standing; and
* still able to finish: a further legal blocky run from the successor state ends with the
  built set equal to the whole schematic (and, appended, one such run from `σ` itself).

Together with `any_retained_choice_safe` below this is the sentence "you can do anything
from the menu and maintain all invariants": preservation and completability, universally
over menu items. -/
theorem any_menu_choice_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ owed)
    (hc : BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b) :
    ∃ (es : List Event) (σ' : State) (owed' : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        (min (b.y + 2) certY) certY σ' owed' ∧
      ParkedE (b.y + 1) σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic ∧ blocky es') ∧
      (∃ (esAll : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic ∧ blocky esAll) :=
  BraidSchedE.any_menu_safe habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hc

/-- **Anything on the menu's retained-altitude arm is safe.** The other arm of `MenuE`:
an arbitrary `RetainedBlockConforming` item together with the diagonal class at its
retained anchor — exactly the package `menu_nonempty`'s second arm produces. The
placement lands the player strictly below the retained anchor (parked), the class is
re-established at that same anchor with the escape plane at Java's cap, and the
schematic remains completable from the landing (and, appended, from `σ` itself). -/
theorem any_retained_choice_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {T : Finset Pos}
    {A' certY : ℤ} {σ : State} {b : Pos} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hWd : BraidSched Ext schematic slices remaining ∅ A' A' σ owed)
    (hc : RetainedBlockConforming Ext schematic slices remaining remaining' owed ∅ A'
      certY σ T b) :
    ∃ (es : List Event) (σ' : State) (owed' : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      BraidSchedE Ext schematic slices remaining' ∅ A' (min (b.y + 2) certY) certY
        σ' owed' ∧
      ParkedE A' σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic ∧ blocky es') ∧
      (∃ (esAll : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic ∧ blocky esAll) := by
  obtain ⟨es₁, σ₁, owed₁, hrun₁, hbl₁, hbuilt₁, hscaf₁, hfeet₁, hW₁⟩ :=
    BraidSched.stepBlockRetained habove hext hgood hconnS hdisj hWd hc
  have hAb : b.y + 2 ≤ A' := by
    obtain ⟨C, hC, hCT, hbegC, hlt⟩ := hc.heldAbove
    have := hWd.braidLe C hC hbegC
    omega
  have hcY : b.y + 2 ≤ certY := le_trans hAb hc.certLe
  have hσ₁ : σ₁ = (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
    State.ext hbuilt₁ hscaf₁ hfeet₁
  have hWE₁ : BraidSchedE Ext schematic slices remaining' ∅ A'
      (min (b.y + 2) certY) certY σ₁ owed₁ :=
    { base := hW₁
      feetLe := by
        rw [hfeet₁]
        simp only [Pos.up_y]
        exact le_min (by omega) (by omega)
      escLe := min_le_right _ _
      escapeE := by
        rw [hσ₁]
        exact hc.esc.lower_cover (min_le_left _ _) }
  have hparked₁ : ParkedE A' σ₁ := by
    change σ₁.feet.y ≤ A'
    rw [hfeet₁]
    simp only [Pos.up_y]
    omega
  have hscafE : σ₁.scaf = ∅ := by rw [hscaf₁, hscaf]
  obtain ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩ :=
    BraidSchedE.complete habove hext hgood hconnS hdisj hrkP hrkL
      (schematic \ σ₁.built).card remaining' ∅ A' (min (b.y + 2) certY) certY σ₁ owed₁
      (le_refl _) hscafE hWE₁ hparked₁
  exact ⟨es₁, σ₁, owed₁, hrun₁, hbl₁, hbuilt₁, hscafE, hfeet₁, hWE₁, hparked₁,
    ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩,
    ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, blocky_append hbl₁ hbl₂⟩⟩

/-- **The strategy completes any schematic.** For a schematic that sits at or above the
floor and passes Java's own solve-time terrain check (`BottomSupported` — every connected
slice with no schematic gate rests on the floor), there is a legal, walk-justified,
block-by-block run that builds exactly the schematic. The start is constructed, not
assumed: feet on the terrain surface one column west of the schematic's western face.
Nothing about the player or the world beyond the two schematic facts is a hypothesis.

The slices, their structure, every band rank, and the exterior are computed and proven
from the schematic itself; the run is driven by the same menu the theorems above
govern. -/
theorem strategy_completes_any_schematic (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbottom : BottomSupported schematic (theSlices schematic)) :
    ∃ start : Pos, start.y = 0 ∧ extOf schematic start.col ∧
      (∀ q ∈ schematic, start.x < q.x) ∧
      ∃ es σ', WalkRun (extOf schematic) schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ' ∧
        σ'.built = schematic ∧ blocky es :=
  braid_buildable_from_the_plain schematic habove hbottom

end Builder
