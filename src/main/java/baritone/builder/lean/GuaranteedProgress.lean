import Planes

/-!
# The guarantee: the menu never empties, any choice from it is safe, the build finishes

The strategy proved here is a *menu*, not a chooser. At every scheduler state, the menu
names the blocks that may legally be placed next; which one actually gets placed is a
black box. The menu has two arms — the ordinary braid item (`BraidConforming`) and the
retained-altitude item (`RetainedBlockConforming`), both in `proof/Braid.lean`, packaged
as the guarded `StrategyItem` / `MenuG` (`proof/Planes.lean`) — and the theorems below are the whole
guarantee:

* `menu_nonempty` — while schematic blocks remain, the menu offers at least one item;
* `any_menu_choice_safe` / `any_retained_choice_safe` — for ANY item of either arm
  (universally quantified — nothing in the statements or proofs picks a block), one
  legal run places exactly that block, re-establishes every invariant at the landing,
  and leaves the schematic completable;
* `any_strategy_choice_safe` — the preceding two statements unified over the literal
  two-arm `StrategyItem`;
* `strategy_completes_any_schematic` — end to end, with the class machinery discharged:
  a legal, walk-justified, block-by-block run builds exactly the schematic, from a
  start the theorem constructs rather than assumes.

The vocabulary, and where each piece is defined:

* `ValidatorRun`, `Inv` (`Rules.lean`) — a legal run: every event is a `Step`
  (the placement physics and the gate constraint), every state keeps gate soundness,
  every return maneuver carries its own descent-only movement witness, every placement
  is a single block.
* `BraidConforming`, `RetainedBlockConforming`, `windowStep` (`proof/Braid.lean`) — the
  menu.
* `BraidSchedE`, `ParkedE`, `StrategyItem`, `MenuG` (`proof/Planes.lean`) — the
  three-plane scheduler class the strategy maintains: the anchor `atop`, the retained
  escape plane `escY`, and the delivery plane `certY`, mirroring the Java planner's
  `playerSuperposition` / `escapeY` / delivery entitlement. The three are related by the
  class's actual fields — `feetLe`
  (`σ.feet.y ≤ escY`), `escapeE`, and `guardTop` — not by a chain of plane inequalities;
  deliberately, no `escY ≤ certY` field exists.
* `GoodSlice` (`Definitions.lean`) — what the schedule needs from a slice.
* `theSlices`, `BottomSupported`, `HasPeel`, `HasLeaveRank`
  (`proof/Strategy.lean`/`proof/Progress.lean`) — the slicer and its band ranks,
  computed from the schematic.

The slice-structure hypotheses (`hgood`/`hconnS`/`hdisj`/`hrkP`/`hrkL`) are parameters
of the first three statements so they cover any conforming slicing; for the computed
slices they are theorems (`theSlices_good_of_bottom`, `theSlices_conn`,
`theSlices_disj`, `theSlices_rkP`, `theSlices_rkL` in `proof/Progress.lean`), which is how
the end-to-end theorem discharges them. The one genuine input contract left standing
is `BottomSupported`: after terrain normalization, every connected slice with no
schematic gate rests on the floor. Java asks a related question at solve time and throws:
`Planner.solve` demands a solid face under every block of the initially unlocked slice
(`supportable`), which on the single-plate terrain the model normalizes to is exactly
`p.y = 0`. The two intakes are not the same test, and the difference costs this theorem
nothing in either direction — Java additionally refuses a schematic with more than one
gateless slice (`SliceManager`'s "expected exactly one bottommost slice"), a restriction
the statement here never needs, and away from the flat-plate scope `supportable` is the
weaker of the two.

Each theorem is stated here in full and proved by a one-line application of its
original in `proof/Planes.lean`/`proof/Braid.lean` — this file contains no proof of
its own, so the kernel checks that every statement printed on this page follows from
the one proved there. `AxiomCheck.lean` audits exactly these declarations.
-/

namespace Builder

/-- **The menu never empties.** At any state of the three-plane scheduler class — nothing
standing (`σ.scaf = ∅`), the player parked at or below the anchor (`ParkedE`) — with
pending slices remaining, the menu offers an item.

The menu here is `MenuG` (`proof/Planes.lean`), whose `StrategyItem` is either an ordinary
item with a static flat proof or landing guard, or a retained-altitude item with its
landing guard. The progress proof constructs an ordinary witness: flat at the perch
plane, or guarded by `menu_guarded_of_top` at a top serve. The retained arm remains part
of the same menu for arbitrary Java choices.

The witness inside the existential is confined to it: nothing about which block Java (or
anyone) actually places can be read back out of this theorem. Invariant preservation for
whatever IS placed is the two safety theorems below. -/
theorem menu_nonempty {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ)
    (hparked : ParkedE atop σ)
    (hne : remaining ≠ []) :
    MenuG Ext schematic slices remaining W atop σ :=
  BraidSchedE.progress_guarded habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hparked hne

/-- **Anything on the menu's ordinary arm is safe.** The item is a universally quantified
hypothesis: an arbitrary `BraidConforming` at an arbitrary certified plane `certY`, judged
at an arbitrary state of the class. For whatever the black box picks, there is a legal,
scaffold-neutral run that places exactly that block, lands the player atop it, and
leaves the state

* back inside the class at the stepped window, the new anchor `b.y + 1`, the escape plane
  chosen by Java's ratchet (kept high when the old plane's exit survives the landing, else
  re-based to the cap `min (b.y + 2) certY`; always at or above the perch), and the same
  delivery plane — with the player parked and nothing standing; and
* still able to finish: a further legal run from the successor state ends with the
  built set equal to the whole schematic (and, appended, one such run from `σ` itself).

Together with `any_retained_choice_safe` below, and unified by
`any_strategy_choice_safe`, this is the sentence "you can do anything from the menu and
maintain all invariants." -/
theorem any_menu_choice_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ)
    (hc : BraidConforming Ext schematic slices remaining remaining' W certY σ T b)
    (hcd : certY = b.y + 1 ∨ LandingGuard Ext schematic slices remaining' σ b) :
    ∃ (es : List Event) (σ' : State) (escY' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        escY' certY σ' ∧
      ParkedE (b.y + 1) σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic) ∧
      (∃ (esAll : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic) :=
  BraidSchedE.any_menu_safe habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hc hcd

/-- **Anything on the menu's retained-altitude arm is safe — at any window and anchor.**
The other arm of the menu: an arbitrary `RetainedBlockConforming` item at an arbitrary
window/anchor pair `(W, A')`, judged against a scheduler class at that same pair. The
placement lands the player strictly below the retained anchor (parked), the class is
re-established at the same window and anchor with the escape plane at Java's cap (no old
plane exists to retain — the hypothesis is the two-plane base), and
the schematic remains completable from the landing (and, appended, from `σ` itself).

The pair is fully general, and the retained arm of `StrategyItem` is consumed by this
statement as-is. -/
theorem any_retained_choice_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {A' certY₀ certY : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hWd : BraidSched Ext schematic slices remaining W A' certY₀ σ)
    (hc : RetainedBlockConforming Ext schematic slices remaining remaining' W A'
      certY σ T b)
    (hguard : LandingGuard Ext schematic slices remaining' σ b) :
    ∃ (es : List Event) (σ' : State) (escY' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' W A' escY' certY
        σ' ∧
      ParkedE A' σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic) ∧
      (∃ (esAll : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic) :=
  BraidSchedE.any_retained_safe habove hext hgood hconnS hdisj hrkP hrkL hscaf hWd hc hguard

/-- **Anything on the actual two-tier strategy menu is safe.** This is the unified
ordinary-or-retained statement: the router arm determines the successor window and
anchor, while either arm places the selected block legally, preserves the scheduler,
and leaves the schematic completable. -/
theorem any_strategy_choice_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ)
    (hitem : StrategyItem Ext schematic slices remaining remaining' W atop certY σ T b) :
    ∃ (es : List Event) (σ' : State) (escY' : ℤ) (W' : Finset Pos) (atop' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' W' atop' escY' certY σ' ∧
      ParkedE atop' σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic) ∧
      (∃ (esAll : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic) :=
  BraidSchedE.any_strategy_item_safe habove hext hgood hconnS hdisj hrkP hrkL hscaf hW
    hitem

/-- **The strategy completes any schematic.** For a schematic that sits at or above the
floor with every gateless connected slice resting on it (`BottomSupported`, the model-side
reading of Java's solve-time intake — this file's header says how the two differ), there is
a legal, walk-justified, block-by-block run that builds exactly the schematic. The start is
constructed, not assumed: feet on the terrain surface one column west of the schematic's
western face.
Nothing about the player or the world beyond the two schematic facts is a hypothesis.

The slices, their structure, every band rank, and the exterior are computed and proven
from the schematic itself; the run is driven by the same menu the theorems above
govern. -/
theorem strategy_completes_any_schematic (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbottom : BottomSupported schematic (theSlices schematic)) :
    ∃ start : Pos, start.y = 0 ∧ extOf schematic start.col ∧
      (∀ q ∈ schematic, start.x < q.x) ∧
      ∃ es σ', ValidatorRun (extOf schematic) schematic (Inv schematic)
          ⟨∅, ∅, start⟩ es σ' ∧
        σ'.built = schematic ∧ σ'.scaf = ∅ ∧ BurstShape es :=
  braid_buildable_from_the_plain schematic habove hbottom

end Builder
