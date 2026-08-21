import Rules

/-!
# The rules of a conforming strategy

What the planner may do next. The strategy — which pending slice to serve, from which
stance, by which shape — is a black box; this file defines the *menu* it must draw
from, and nothing here names an order. Ordering the pending slices by level ("3d
printer order") is never an acceptable assumption, as a strategy or as an extra rule:
it trivializes every corridor argument and is not a build order the mod could ship.

* **The five delivery shapes** (`Shape`, `ShapeFits`): `direct`/`lateral`
  (`Planner.touchesSlice`) and `gap`/`diag1`/`diag2` (`Planner.diagonalPillar`), read
  uniformly — the player enters on the support, the pillar is jump-placed feet by feet
  and broken again within the burst's own reach (`Shape.everBreakable`, the Java
  `gapEverBreakable` gate on the gap candidate).
  `Reach` is a clean shape entered at or below the feet (the preventive maxY guard);
  `Waiting` is suspension on a pillar blocker (the Java `dependSliceOnScaffold`).
* **The band flood** (`FloodReach`, the Java G-7 flood): per feet height, over columns,
  from the exterior inward; a not-yet-erased schematic cell at either body row blocks.
  Slices erase whole, round by round (`erasedUpTo`); a slice's first-contact round is
  its peel in that band (`HasPeel` — `SliceManager.stampBandPeels`), and its leave rank
  is the round the flood one band up first comes cardinally adjacent to the slice's
  footprint (`LeaveTouched`, `HasLeaveRank` — first contact of the escape plane of a
  player standing atop it).
* **The ledger** (`Charges`): while a deeper slice still charges a band, what may be
  built there.
  All charges compare weakly — ties never hold, because the round-`d` flood already
  routes around every tied column; what a tie could smuggle in (completing a held
  ring's whole support row, the fortress seal shells of fortress.py) is the
  reservation's business, caught support by support.
* **The suspensions and the menu guards**: `Drains`, `DangerHold`, `GapSeeded`,
  `Reserved` (the direct-support reservation — the reserve a drained ring keeps is a
  support directly beneath it, `SliceManager.reserveFrozen`), `Frozen`, `Held`,
  `Serviceable`, `Ripe`, with `WalkReach`/`Cont` the walk-level delivery forms.
* **`Conforming`**: the menu bundle itself — what a legal "this slice, from this
  stance, by this shape" choice must satisfy. Its positional guards each carry a
  reunion arm (`AccessAll` — the anchored no-strand guard, `Rules.lean`'s
  `AccessibleFrom` over every unbuilt block): the menu contains the planner's
  move-and-return choices, and every placement leaves all owed work reachable from
  the perch it forces.

Java counterpart: `SliceManager` (bands, peels, charges, floors, reservations) and
`Planner`'s serve loop.

The file opens with the derived facts about `Rules.lean`'s relations themselves —
`placed_against_solid`, move composition and transport, the break-reach geometry
(`BreakSight.stance_clear`) and its payoff `Step.standing` (a legal step never breaks
the player's own stance) — and the
arithmetic model of the Java planner's descent guard (`ImprintedWork`, `WorkCell`):
everything is derived, nothing adds a rule.
-/

namespace Builder

/-- The target's entire same-level schematic component is untouched in `σ`.  This is
the strategy-level freshness condition Java checks whenever a schematic block is served
inside a scaffold burst: once any member of a slice has landed, the rest of that slice
must be continued from its ordinary frontier rather than by erecting a stale pillar.

This is deliberately not placement physics.  `Shape.everBreakable` and `BreakSight`
state the exact local geometry needed to recover a pillar; `SliceFresh` is the stronger
planner policy which keeps a committed gap's opening from being consumed and rules out
pointless diagonal pillars beside an already-begun slice. -/
def SliceFresh (schematic : Finset Pos) (σ : State) (b : Pos) : Prop :=
  ∀ q ∈ schematic, Relation.ReflTransGen (sliceAdj schematic) b q → q ∉ σ.built

/-- **Every placed block lands against an existing solid face** — the placement physics
made explicit. A `placeBlock` step stands the player either at the block's own cell
(jump stance: the solid footing is the cell directly below) or one above a cardinal
neighbour (perch stance: the solid footing is that same-level neighbour). Either way
`b` has a solid cell below it or cardinally beside it in the pre-state. This is
Minecraft's "a block cannot float"; the model derives it from the stance, not the other
way round. -/
theorem placed_against_solid {schematic : Finset Pos} {σ σ' : State} {b : Pos}
    (h : Step schematic σ (.placeBlock b) σ') :
    σ.solid b.down ∨ ∃ d ∈ dirs, σ.solid (b.side d) := by
  cases h with
  | placeBlock hb hair hstance hstand hhead hgate =>
    rcases hstance with hf | ⟨d, hd, hf⟩
    · exact Or.inl (by rw [hf] at hstand; exact hstand)
    · exact Or.inr ⟨d, hd, by rw [hf, Pos.up_down] at hstand; exact hstand⟩

theorem Move.trans {σ : State} {p q r : Pos}
    (h1 : Move σ p q) (h2 : Move σ q r) : Move σ p r := by
  induction h2 with
  | refl => exact h1
  | step _ hadj hy hstand hcell hhead hdesc hasc ih =>
    exact .step ih hadj hy hstand hcell hhead hdesc hasc

/-- A move ends standably — or never left the start. -/
theorem Move.endpoint {σ : State} {p t : Pos} (h : Move σ p t) :
    t = p ∨ stanceOK σ t := by
  cases h with
  | refl => exact Or.inl rfl
  | step _ _ _ hstand hcell hhead _ _ => exact Or.inr ⟨hstand, hcell, hhead⟩

/-- A move reads only the state's solids: it survives any state change that leaves the
built set and the scaffolds unchanged — in particular, a feet move. -/
theorem Move.of_fields {σ σ' : State} (hb : σ'.built = σ.built)
    (hs : σ'.scaf = σ.scaf) {p q : Pos} (h : Move σ p q) : Move σ' p q := by
  have hsol : ∀ x, σ'.solid x ↔ σ.solid x := by
    intro x
    change x.y < 0 ∨ x ∈ σ'.built ∨ x ∈ σ'.scaf ↔ x.y < 0 ∨ x ∈ σ.built ∨ x ∈ σ.scaf
    rw [hb, hs]
  induction h with
  | refl => exact .refl
  | step _ hadj hy hstand hcell hhead hdesc hasc ih =>
    exact .step ih hadj hy ((hsol _).mpr hstand) (fun hc => hcell ((hsol _).mp hc))
      (fun hc => hhead ((hsol _).mp hc)) (fun hyy hc => hdesc hyy ((hsol _).mp hc))
      (fun hyy hc => hasc hyy ((hsol _).mp hc))

/-! ## The break reach: what `BreakSight` pins down -/

/-- A cardinal side step never returns to its own column. -/
theorem side_ne_self {p : Pos} {d : ℤ × ℤ} (hd : d ∈ dirs) : p.side d ≠ p := by
  have hmem : d = (1, 0) ∨ d = (-1, 0) ∨ d = (0, 1) ∨ d = (0, -1) := by
    simpa [dirs] using hd
  rcases hmem with rfl | rfl | rfl | rfl <;>
    · intro h
      simp [Pos.side, Pos.ext_iff] at h

/-- Arm one, introduced: the cell beside and one below the feet, broken by looking down
over the edge — the side and its head cell open. -/
theorem BreakSight.beside {σ : State} {d : ℤ × ℤ} (hd : d ∈ dirs)
    (hcell : ¬ σ.solid (σ.feet.side d)) (hhead : ¬ σ.solid (σ.feet.side d).up) :
    BreakSight σ ((σ.feet.side d).down) :=
  Or.inl ⟨d, hd, rfl, hcell, hhead⟩

/-- Arm two, introduced: the cell beside and two below, the same look one deeper — the
cell above the target open as well, which is why a two-tall column vanishes top first. -/
theorem BreakSight.besideTwo {σ : State} {d : ℤ × ℤ} (hd : d ∈ dirs)
    (hcell : ¬ σ.solid (σ.feet.side d)) (hhead : ¬ σ.solid (σ.feet.side d).up)
    (hmid : ¬ σ.solid (σ.feet.side d).down) :
    BreakSight σ ((σ.feet.side d).down.down) :=
  Or.inr (Or.inl ⟨d, hd, rfl, hcell, hhead, hmid⟩)

/-- Arm three, introduced: the cell two directly below, broken by sneaking off an edge
and looking under the very block being stood on — one cardinal direction open at all
four sight cells. -/
theorem BreakSight.under {σ : State} {d : ℤ × ℤ} (hd : d ∈ dirs)
    (hcell : ¬ σ.solid (σ.feet.side d)) (hhead : ¬ σ.solid (σ.feet.side d).up)
    (hmid : ¬ σ.solid (σ.feet.side d).down)
    (hlow : ¬ σ.solid (σ.feet.side d).down.down) :
    BreakSight σ (σ.feet.down.down) :=
  Or.inr (Or.inr ⟨rfl, d, hd, hcell, hhead, hmid, hlow⟩)

/-- **The break target is never a stance cell.** Every whitelisted cell sits below the
feet plane, and the one that shares the footing's plane sits in a side column — so the
footing, the feet cell, and the head cell all survive the break. -/
theorem BreakSight.stance_clear {σ : State} {c : Pos} (h : BreakSight σ c) :
    c ≠ σ.feet.down ∧ c ≠ σ.feet ∧ c ≠ σ.feet.up := by
  rcases h with ⟨d, hd, rfl, -, -⟩ | ⟨d, hd, rfl, -, -, -⟩ | ⟨rfl, -⟩
  · refine ⟨?_, Pos.ne_of_y (by simp only [Pos.down_y, Pos.side_y]; omega),
      Pos.ne_of_y (by simp only [Pos.down_y, Pos.side_y, Pos.up_y]; omega)⟩
    intro hc
    have h2 := congrArg Pos.up hc
    rw [Pos.down_up, Pos.down_up] at h2
    exact side_ne_self hd h2
  · exact ⟨Pos.ne_of_y (by simp only [Pos.down_y, Pos.side_y]; omega),
      Pos.ne_of_y (by simp only [Pos.down_y, Pos.side_y]; omega),
      Pos.ne_of_y (by simp only [Pos.down_y, Pos.side_y, Pos.up_y]; omega)⟩
  · exact ⟨Pos.ne_of_y (by simp only [Pos.down_y]; omega),
      Pos.ne_of_y (by simp only [Pos.down_y]; omega),
      Pos.ne_of_y (by simp only [Pos.down_y, Pos.up_y]; omega)⟩

/-- **A legal step never breaks the player's own standing.** Return maneuvers and moves
carry their target's stance; a scaffold jump-place stands the player on the fresh cell;
a placement stands it atop the fresh block, whose two-cell headroom is the block's own
open sky; and a scaffold break's target is out of the stance by `BreakSight.stance_clear`
— the reach whitelist is exactly what makes standing a step invariant. -/
theorem Step.standing {schematic : Finset Pos} {σ σ' : State} {e : Event}
    (hstep : Step schematic σ e σ') (hsky : OpenSky schematic σ)
    (h : stanceOK σ σ.feet) : stanceOK σ' σ'.feet := by
  cases hstep with
  | returnManeuver hdesc hcell hhead hstand hscaf => exact ⟨hstand, hcell, hhead⟩
  | move hadj hy hstand hcell hhead hdesc hasc => exact ⟨hstand, hcell, hhead⟩
  | scaffold hcell hschem hstand hhead1 hhead2 hgate =>
    refine ⟨?_, ?_, ?_⟩
    · change (⟨σ.built, insert σ.feet σ.scaf, σ.feet.up⟩ : State).solid σ.feet.up.down
      rw [Pos.up_down]
      exact Or.inr (Or.inr (Finset.mem_insert_self _ _))
    · rintro (h1 | h1 | h1)
      · exact hhead1 (Or.inl h1)
      · exact hhead1 (Or.inr (Or.inl h1))
      · rcases Finset.mem_insert.mp h1 with h1 | h1
        · exact absurd h1 (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact hhead1 (Or.inr (Or.inr h1))
    · rintro (h1 | h1 | h1)
      · exact hhead2 (Or.inl h1)
      · exact hhead2 (Or.inr (Or.inl h1))
      · rcases Finset.mem_insert.mp h1 with h1 | h1
        · exact absurd h1 (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact hhead2 (Or.inr (Or.inr h1))
  | @unscaffold c hc hsight =>
    obtain ⟨hnd, hnf, hnu⟩ := hsight.stance_clear
    refine ⟨?_, ?_, ?_⟩
    · rcases h.1 with h1 | h1 | h1
      · exact Or.inl h1
      · exact Or.inr (Or.inl h1)
      · exact Or.inr (Or.inr (Finset.mem_erase.mpr ⟨fun he => hnd he.symm, h1⟩))
    · rintro (h1 | h1 | h1)
      · exact h.2.1 (Or.inl h1)
      · exact h.2.1 (Or.inr (Or.inl h1))
      · exact h.2.1 (Or.inr (Or.inr (Finset.mem_of_mem_erase h1)))
    · rintro (h1 | h1 | h1)
      · exact h.2.2 (Or.inl h1)
      · exact h.2.2 (Or.inr (Or.inl h1))
      · exact h.2.2 (Or.inr (Or.inr (Finset.mem_of_mem_erase h1)))
  | @placeBlock b hb hair hstance hstand hhead hgate =>
    have hunb : b ∉ σ.built := fun h1 => hair (Or.inr (Or.inl h1))
    have hup : ¬ σ.solid b.up := hsky b hb hunb b.up ⟨b, Or.inl rfl, Or.inl rfl⟩
    have hupup : ¬ σ.solid b.up.up := hsky b hb hunb b.up.up ⟨b, Or.inl rfl, Or.inr rfl⟩
    refine ⟨?_, ?_, ?_⟩
    · change (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid b.up.down
      rw [Pos.up_down]
      exact Or.inr (Or.inl (Finset.mem_insert_self _ _))
    · rintro (h1 | h1 | h1)
      · exact hup (Or.inl h1)
      · rcases Finset.mem_insert.mp h1 with h1 | h1
        · exact absurd h1 (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact hup (Or.inr (Or.inl h1))
      · exact hup (Or.inr (Or.inr h1))
    · rintro (h1 | h1 | h1)
      · exact hupup (Or.inl h1)
      · rcases Finset.mem_insert.mp h1 with h1 | h1
        · exact absurd h1 (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
        · exact hupup (Or.inr (Or.inl h1))
      · exact hupup (Or.inr (Or.inr h1))

/-! ## The descent guard's arithmetic -/

/-- The part of Java's mutable `Work` record relevant to the descent guard. There is
deliberately no schematic/scaffold tag: `imagineDescentThreatIfPlacedAt` receives only
the work cell. A scaffold uses the jump subset of this stance repertoire, but the guard
and forced perch do not branch on that fact. -/
@[ext] structure ImprintedWork where
  block : Pos
  stance : Pos
deriving DecidableEq

namespace ImprintedWork

/-- The record names one geometrically possible stance. Actual Java imprinting also
requires that stance to be standable in the current navmesh; arithmetic guard lemmas
below do not need that state-dependent fact. -/
def Valid (w : ImprintedWork) : Prop := workStance w.block w.stance

/-- The complete state-local validity of one Java work record. The work kind changes
only ownership and the allowed stance subset: scaffold work is non-schematic and
jump-only; schematic work belongs to the target. Both kinds share standability,
freshness, landing headroom, and the ten-cell schematic gate. -/
def PhysicallyValid (schematic : Finset Pos) (σ : State) (scaffold : Prop)
    (w : ImprintedWork) : Prop :=
  w.Valid ∧ stanceOK σ w.stance ∧ ¬ σ.solid w.block ∧
    ¬ σ.solid w.block.up ∧ ¬ σ.solid w.block.up.up ∧
    (∀ q ∈ schematic, gateBox w.block q → q ∈ σ.built) ∧
    (scaffold → w.block ∉ schematic ∧ w.stance = w.block) ∧
    (¬ scaffold → w.block ∈ schematic)

/-- Read the same physical world with the player delivered to the imprinted stance. -/
def atStance (σ : State) (w : ImprintedWork) : State :=
  ⟨σ.built, σ.scaf, w.stance⟩

/-- **A physically valid registry entry is a real next placement once its stance is
delivered.** This is the exact local boundary between Java's work producer and the
return scheduler: no route or policy is hidden here. Scaffold and schematic records
use different state deltas but the same stance, support, headroom, and gate facts. -/
theorem PhysicallyValid.step {schematic : Finset Pos} {σ : State}
    {scaffold : Prop} {w : ImprintedWork}
    (h : w.PhysicallyValid schematic σ scaffold) :
    (scaffold ∧ Step schematic (atStance σ w) .scaffold
      ⟨σ.built, insert w.block σ.scaf, w.block.up⟩) ∨
    (¬ scaffold ∧ Step schematic (atStance σ w) (.placeBlock w.block)
      ⟨insert w.block σ.built, σ.scaf, w.block.up⟩) := by
  rcases h with ⟨hstance, hstand, hair, hup, huup, hgate, hscaf, hschem⟩
  by_cases hs : scaffold
  · left
    refine ⟨hs, ?_⟩
    have hkind := hscaf hs
    rw [hkind.2] at hstand
    unfold atStance
    rw [hkind.2]
    exact .scaffold hair hkind.1 hstand.1 hup huup hgate
  · right
    refine ⟨hs, ?_⟩
    unfold atStance
    exact .placeBlock (hschem hs) hair hstance hstand.1 hstand.2.2 hgate

/-- Java's `approachOf`: both a jump stance and a side stance are entered on the
uniform plane one above the work's block. -/
def approachY (w : ImprintedWork) : ℤ := w.block.y + 1

end ImprintedWork

/-! ## The stance-free existential guard

The abstract progress proof does not need to reproduce the stance chosen by Java.
Its population consists only of work cells that already have some executable menu
entry.  The one candidate needed for progress can therefore be selected by block
height alone. -/

/-! ## The five delivery shapes, as data -/

/-- A cell a scaffold may legally rise through: air, and not a schematic cell (a pillar
never occupies or moves through a pending or future block's cell). This is the proof-side
counterpart of `Planner.pillarViable`. -/
def freeCell (schematic : Finset Pos) (σ : State) (p : Pos) : Prop :=
  ¬ σ.solid p ∧ p ∉ schematic

/-- The five ways the player reaches a block `b` of the next slice, exactly the Java
planner's contact shapes: `direct`/`lateral` are `Planner.touchesSlice`'s resting and
side contacts (no scaffold at all), and `gap`/`diag1`/`diag2` are
`Planner.diagonalPillar`'s one- and two-tall pillars. -/
inductive Shape where
  | direct
  | gap
  | lateral (d : ℤ × ℤ)
  | diag1 (d : ℤ × ℤ)
  | diag2 (d : ℤ × ℤ)

namespace Shape

/-- The solid cell the shape rests on. The player enters every shape by the return maneuver onto
this support, so the entry height is uniformly `(support b).y + 1`. -/
def support (sh : Shape) (b : Pos) : Pos :=
  match sh with
  | .direct => b.down
  | .gap => b.down.down
  | .lateral d => b.side d
  | .diag1 d => (b.side d).down
  | .diag2 d => (b.side d).down.down

/-- The scaffold cells, bottom-up: a vertical pillar on the support. -/
def cells (sh : Shape) (b : Pos) : List Pos :=
  match sh with
  | .direct => []
  | .gap => [b.down]
  | .lateral _ => []
  | .diag1 d => [b.side d]
  | .diag2 d => [(b.side d).down, b.side d]

def dirOK (sh : Shape) : Prop :=
  match sh with
  | .direct => True
  | .gap => True
  | .lateral d => d ∈ dirs
  | .diag1 d => d ∈ dirs
  | .diag2 d => d ∈ dirs

/-- The shape's cells can be broken again from the stances its burst really occupies —
the Java `gapEverBreakable`, per shape. A `diag1`/`diag2` column stands beside its block
and vanishes from atop the fresh block through its own sky box, so those shapes owe
nothing here. A `gap` cell is buried — served block above, support below — and its only
breaking stance is the sneak off the block's top, which needs one cardinal direction
fully open at the block's side and that side's down; the side's down must moreover be
non-schematic, or it is in the block's own gate box and hence built (solid) by the time
the block places. A gap with no such direction would be entombed the instant it is stood
on, so Java never offers it, and the menu here is narrowed the same way. The window is
decided on blocks, ground, and the schematic alone — scaffold-blind, like `openCol` —
because it is only ever consulted at scaffold-free scheduler states: Java evaluates
`gapEverBreakable` at commit, where every burst has already vanished its cells, and the
burst that finally spends the window re-checks the scaffold part against its own state
(`ShapeFits.placeEntryBlock`'s gap arm). -/
def everBreakable (sh : Shape) (schematic : Finset Pos) (σ : State) (b : Pos) : Prop :=
  match sh with
  | .gap => ∃ d ∈ dirs, 0 ≤ (b.side d).down.y ∧ (b.side d) ∉ σ.built ∧
      (b.side d).down ∉ σ.built ∧ (b.side d).down ∉ schematic
  | _ => True

/-- A shape with no pillar cells owes no breaking stance at all. -/
theorem everBreakable_of_cells_nil {sh : Shape} {schematic : Finset Pos} {σ : State}
    {b : Pos} (h : sh.cells b = []) : sh.everBreakable schematic σ b := by
  cases sh with
  | gap => simp [Shape.cells] at h
  | direct => trivial
  | lateral d => trivial
  | diag1 d => trivial
  | diag2 d => trivial

/-- Breakability survives any state whose built set only shrinks — a feet move, any
scaffold change, a projection back onto the pre-placement fields. -/
theorem everBreakable.anti_built {sh : Shape} {schematic : Finset Pos} {σ σ' : State}
    {b : Pos} (hb : σ'.built ⊆ σ.built)
    (hbr : sh.everBreakable schematic σ b) : sh.everBreakable schematic σ' b := by
  cases sh with
  | gap =>
    obtain ⟨d, hd, hy, h1, h2, h3⟩ := hbr
    exact ⟨d, hd, hy, fun h => h1 (hb h), fun h => h2 (hb h), h3⟩
  | direct => trivial
  | lateral d => trivial
  | diag1 d => trivial
  | diag2 d => trivial

/-- The window is scaffold-blind: any state sharing the built set carries it verbatim —
every mid-burst scaffold insertion or break, every feet move. -/
theorem everBreakable.of_built_eq {sh : Shape} {schematic : Finset Pos} {σ σ' : State}
    {b : Pos} (hb : σ'.built = σ.built)
    (hbr : sh.everBreakable schematic σ b) : sh.everBreakable schematic σ' b :=
  hbr.anti_built (fun _ hp => hb ▸ hp)

/-- Breakability survives any growth whose fresh blocks land off the block's own
sides: the lower sight cell is non-schematic by the condition itself, and the side
cell is excluded per fresh block. -/
theorem everBreakable.mono_new {sh : Shape} {schematic : Finset Pos} {σ σ' : State}
    {w : Pos}
    (hnew : ∀ p ∈ σ'.built, p ∈ σ.built ∨ (p ∈ schematic ∧ ∀ d ∈ dirs, p ≠ w.side d))
    (hbr : sh.everBreakable schematic σ w) : sh.everBreakable schematic σ' w := by
  cases sh with
  | gap =>
    obtain ⟨d, hd, hy, h1, h2, h3⟩ := hbr
    refine ⟨d, hd, hy, ?_, ?_, h3⟩
    · intro h0
      rcases hnew _ h0 with h0 | ⟨-, hne⟩
      · exact h1 h0
      · exact hne d hd rfl
    · intro h0
      rcases hnew _ h0 with h0 | ⟨hsch, -⟩
      · exact h2 h0
      · exact h3 hsch
  | direct => trivial
  | lateral d => trivial
  | diag1 d => trivial
  | diag2 d => trivial

/-- Breakability survives a schematic placement that lands in none of the block's side
cells: the lower sight cell is non-schematic by the condition itself, and the side cell
is excluded by hypothesis — at every use, because a same-level cardinal schematic
neighbour would be a slice-mate of a pending slice the placement is not in. -/
theorem everBreakable.insert_built {sh : Shape} {schematic : Finset Pos} {σ : State}
    {w b f : Pos} {S : Finset Pos} (hbs : b ∈ schematic)
    (hne : ∀ d ∈ dirs, w.side d ≠ b)
    (hbr : sh.everBreakable schematic σ w) :
    sh.everBreakable schematic (⟨insert b σ.built, S, f⟩ : State) w := by
  refine hbr.mono_new (fun p hp => ?_)
  rcases Finset.mem_insert.mp hp with rfl | hp
  · exact Or.inr ⟨hbs, fun d hd he => hne d hd he.symm⟩
  · exact Or.inl hp

theorem cells_y_le {sh : Shape} {b c : Pos} (hc : c ∈ sh.cells b) : c.y ≤ b.y := by
  cases sh with
  | direct => simp [cells] at hc
  | gap =>
    simp [cells] at hc
    subst hc
    simp only [Pos.down_y]
    omega
  | lateral d => simp [cells] at hc
  | diag1 d =>
    simp [cells] at hc
    subst hc
    simp
  | diag2 d =>
    simp [cells] at hc
    rcases hc with rfl | rfl
    · simp only [Pos.down_y, Pos.side_y]
      omega
    · simp

end Shape

/-- **Every pillar cell of every shape lies in the block's pillar box.** The five shapes'
cell sets exhaust `pillarBox` and nothing else: `gap` takes the cell beneath, `diag1` the
cardinal neighbour at the block's own level, `diag2` that neighbour and the cell under it.
This is what makes `Gates`'s pillar population a *gate* rather than a side condition — an
owed cell of any fit is a cell of the box the predicate quantifies over. -/
theorem cells_mem_pillarBox {b c : Pos} {sh : Shape} (hdir : sh.dirOK)
    (hc : c ∈ sh.cells b) : pillarBox b c := by
  cases sh with
  | direct => simp [Shape.cells] at hc
  | lateral d => simp [Shape.cells] at hc
  | gap =>
    simp only [Shape.cells, List.mem_singleton] at hc
    exact Or.inl hc
  | diag1 d =>
    simp only [Shape.cells, List.mem_singleton] at hc
    exact Or.inr ⟨d, hdir, Or.inl hc⟩
  | diag2 d =>
    simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc
    rcases hc with rfl | rfl
    · exact Or.inr ⟨d, hdir, Or.inr rfl⟩
    · exact Or.inr ⟨d, hdir, Or.inl rfl⟩

/-- The shape is available at `b` in state `σ`: its support is solid, its pillar cells
are genuinely free, and its cells can be broken again from the burst's own stances
(`Shape.everBreakable` — the Java `gapEverBreakable` gate on the gap candidate). -/
structure ShapeFits (schematic : Finset Pos) (σ : State) (b : Pos) (sh : Shape) : Prop where
  hdir : sh.dirOK
  hsupp : σ.solid (sh.support b)
  hcells : ∀ c ∈ sh.cells b, freeCell schematic σ c
  hbreak : sh.everBreakable schematic σ b

/-- Slice `T` is *reachable* at height `h`: some block admits a clean shape — the pillar
cells' own gate boxes all built — whose support top sits at or below `h`, so the entry
returnManeuver is level-or-descending and the pillar then lifts the feet one jump-place at a
time. This is the formal reading of "the player never acts above its own feet". -/
def Reach (schematic : Finset Pos) (σ : State) (T : Finset Pos) (h : ℤ) : Prop :=
  ∃ b ∈ T, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    (sh.support b).y < h

/-- Slice `T` is *waiting*: some block admits a fitting shape one of whose pillar cells
is gated on unbuilt schematic. The pillar must wait for the blocker — the Java's
`dependSliceOnScaffold` — and the slice is suspended: it imposes no altitude claim. -/
def Waiting (schematic : Finset Pos) (σ : State) (T : Finset Pos) : Prop :=
  ∃ b ∈ T, ∃ sh, ShapeFits schematic σ b sh ∧
    ∃ c ∈ sh.cells b, ∃ q ∈ schematic, gateBox c q ∧ q ∉ σ.built

/-! ## The static band flood (the Java G-7 flood) -/

/-- Column `c` blocks the band flood at feet height `y` under erasure `E`: a
not-yet-erased schematic cell sits in the column at the feet or head row. This is the
Java's "a body cell at either level blocks the walk". -/
def bandBlocked (schematic : Finset Pos) (y : ℤ) (E : Set Pos) (c : ℤ × ℤ) : Prop :=
  (colPos c y ∈ schematic ∧ colPos c y ∉ E) ∨
    (colPos c (y + 1) ∈ schematic ∧ colPos c (y + 1) ∉ E)

/-- The static flood at feet height `y` with the cells of `E` erased: the columns the
2-tall player could reach from the exterior if exactly the not-yet-erased schematic cells
of the band's two rows were solid. Computed on the schematic alone — no state. -/
inductive FloodReach (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (y : ℤ) (E : Set Pos) :
    (ℤ × ℤ) → Prop
  | ext {c : ℤ × ℤ} (hc : Ext c) : FloodReach Ext schematic y E c
  | step {c c' : ℤ × ℤ} (h : FloodReach Ext schematic y E c) (hadj : colAdj c c')
      (hfree : ¬ bandBlocked schematic y E c') : FloodReach Ext schematic y E c'

/-! ## Peel numbers: rounds of the flood -/

/-- Slice `S` is touched by the flood at erasure `E`: the flood reaches a column
cardinally adjacent to a column holding one of `S`'s cells in the band's two rows — the
Java's "stamped with the current peel at first contact". -/
def Touched (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (y : ℤ) (E : Set Pos)
    (S : Finset Pos) : Prop :=
  ∃ c c', FloodReach Ext schematic y E c ∧ colAdj c c' ∧
    ∃ q ∈ S, q.col = c' ∧ (q.y = y ∨ q.y = y + 1)

/-- The cells erased before round `k`: every cell of every slice touched in an earlier
round — "erased whole". `erasedUpTo … y p` is exactly the cells of the band's slices of
peel `< p` (`mem_erasedUpTo_iff`). -/
def erasedUpTo (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (slices : List (Finset Pos))
    (y : ℤ) : ℕ → Set Pos
  | 0 => ∅
  | k + 1 => erasedUpTo Ext schematic slices y k ∪
      {q | ∃ S ∈ slices, Touched Ext schematic y (erasedUpTo Ext schematic slices y k) S ∧
        q ∈ S}

/-- Slice `S` carries peel `p` in the band at feet height `y`: first touched in round
`p`. Larger peels are deeper — further from the exterior — and are built first. -/
def HasPeel (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (slices : List (Finset Pos))
    (y : ℤ) (S : Finset Pos) (p : ℕ) : Prop :=
  Touched Ext schematic y (erasedUpTo Ext schematic slices y p) S ∧
    ∀ k < p, ¬ Touched Ext schematic y (erasedUpTo Ext schematic slices y k) S

/-- The escape-plane contact — the Java's `atBaseline` stamping. The band flood at feet
height `y` (the leave band of the slices at level `y - 1`) comes *cardinally adjacent* to
one of the slice's columns — the same first-contact reading as `Touched`, without the row
constraint: the slice's cells sit one below the band's rows and never block the walk.
While the slice pends, everything directly above it is sky-gated on it, so its whole top
is one open region and lapping its side is reaching it: the escape steps once from the
adjacent flood column onto the open top. Demanding the flood *walk* the slice's own
column instead would let the slice's own gated dependents — pending blocks one and two
above, charging nothing — inflate the rank, and neighboring towers would each hold the
other at every course: the 3d-printer order. -/
def LeaveTouched (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (y : ℤ) (E : Set Pos)
    (X : Finset Pos) : Prop :=
  ∃ c c', FloodReach Ext schematic y E c ∧ colAdj c c' ∧ ∃ q ∈ X, q.col = c'

/-- Slice `X` (at level `y - 1`) carries escape-plane rank `d` in band `y`: round `d` is
the first whose flood touches `X`'s footprint — the Java's `atBaseline` stamping, the
flood running extra rounds past band exhaustion if needed. -/
def HasLeaveRank (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices : List (Finset Pos)) (y : ℤ) (X : Finset Pos) (d : ℕ) : Prop :=
  LeaveTouched Ext schematic y (erasedUpTo Ext schematic slices y d) X ∧
    ∀ k < d, ¬ LeaveTouched Ext schematic y (erasedUpTo Ext schematic slices y k) X

/-! ## The peel ledger as a state invariant -/

/-- Slice `U` *charges* band `y` at depth `d` — the Java ledger's outstanding entries:
its reach band (its own level) and its leave band (one above). Its membership one band
further down is rank-only and never charges: no work on `U` ever puts the player's body
in that plane. -/
def Charges (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (slices : List (Finset Pos))
    (y : ℤ) (U : Finset Pos) (d : ℕ) : Prop :=
  ((∀ q ∈ U, q.y = y) ∧ HasPeel Ext schematic slices y U d) ∨
    ((∀ q ∈ U, q.y = y - 1) ∧ HasLeaveRank Ext schematic slices y U d)

/-! ## Kind-sensitive Work proximity

Schematic and scaffold Works share scheduling, accessibility, descent, and return
rules, but not placement stances. A schematic Work may be placed from any cardinal side
stance, so a pending schematic cell protects its full two-high plus. A scaffold Work is
jump-only, so another Work need only stay out of the two cells directly above it. This is
exactly `SliceManager.addScaffold`: it gates a new scaffold on every pending schematic
slice in its full gate box, but on another scaffold only when that scaffold is directly
beneath it. -/

/-! ## The excuse: the proximity/peel cycle, pardoned

A dependent one level above a slice, gated on it, may read deeper than the slice's
escape rank in the slice's leave band — the proximity/peel cycle. Physics wins: the gate
edge is real, so the peel edge is pardoned. The pardon costs nothing, with no
lone-deeper-charge side condition: reach sufficiency only ever consults slices with body
cells in the band, and an excused slice is only leave-ranked there — its body sits at
the band's baseline and never blocks the band's flood; and leave charges are never
pardoned — the excuse covers only the dependent's reach charge one level up. The
dependent, unlocked by the slice's completion, enters on its own reach band from the
gate's immediate vicinity. -/

/-! ## The body discipline: no cycle, no excuse

Building a slice adds cells at its own level — the rows of exactly two bands, its feet
band and the band below, where it is the head row. Corridor soundness only ever consults
*body* ranks of built slices: both sufficiency directions instantiate the invariant at
contact ranks alone. So eligibility need not compare a slice's own *leave* rank against
outstanding charges — the one check that pointed upward and created the proximity/peel
cycle. Under the body discipline every wait points level-or-down and a same-level wait
strictly increases the reach rank within one shared band, so the min-level max-rank
pending slice is always serviceable: progress needs no excuse at all. Charges are
unchanged — a pending slice still holds its leave band's walls; dropped is only the
walls' converse claim against the slice's own escape rank. -/

/-- Body eligibility: in the two bands the slice's body meets, no other pending charge
is deeper. The slice's own leave rank is never compared. -/
def PeelEligibleB (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (T : Finset Pos) : Prop :=
  ∀ y r, HasPeel Ext schematic slices y T r →
    ∀ U ∈ remaining, U ≠ T → ∀ d, Charges Ext schematic slices y U d → d ≤ r

/-! ## The reservation: the horrible ascend counterexample, dissolved

A pending ring's serviceability must never arrive above the player's feet. Every hold
on a ring completes at or above the ring's entry — except one: a deeper *leave* charge
in the ring's head band, work two levels down that still owes its escape across the
ring's underside plane (`Drains`). That drain lands at `lvl R - 1`, eye level to the
ring. The ledger cannot see the difference when the escaping slice and a last support
read equal depth — `horriblePeelAscendCounterexample` — so the rule is a reservation,
not a floor: while a dangerous hold *other than the choice itself* lives, the ring
keeps one **direct support** unbuilt — a schematic cell directly beneath its
plus-dilated footprint, whichever the strategy happens to leave last. The reserve's
own freshness is free (everything over an unbuilt cell gates on it), its plane is the
drain's landing plane (`reserved_below`), and placing it converts the ring's unlock
into a proximity unlock with the stance on the seed.

Only a direct support may carry the reserve, and this is what keeps the freezes
well-founded: a drain lives exactly two below its ring, a reserve exactly one below,
so a reserve is never anyone's drain and a freeze can never wait on another freeze at
the bottom — a minimum-level pending slice holds no reserve at all, because its ring's
drain would have to pend a level beneath it (`bottom_thaw`, now a level comparison).
Let a depth-two gate carry the reserve instead and the mutual fortresses of
`fortress.py` freeze each other's snakes forever: each buried snake is the last
unbuilt gate of a ring the *other* snake drains, and the whole conforming class
deadlocks in two placements (mutual_dynamic.py, 30/30). The ring's other direct
supports complete freely — of a roof on forty-six pillars, one cap is deferred, not
forty-six.

The reservation has an escape hatch, and it needs one: rings can mutually reserve
(each holding the other's drain), and a hard rule would empty the menu. A ring is
exempt when it carries its own wake — `GapSeeded`: at the ring's head-band rank the
flood reaches a block with nothing (non-schematic) directly below and its support two
below. Completing such a ring's gates is always permitted, because the wake is a
theorem: while the drain pends, its deeper leave charge floors every
placement meeting the head band (`PeelSoundBlk`), so the ring's own touch corridor —
strictly shallower than the drain's charge — survives to the drain's completion; the
player departs the drain, walks that corridor in at eye level, steps into the seed
column, and executes the ring's gap shape one below its approach band. No reserve, no
stance above the feet, no comparison of gate-slices' ranks: the permit is a static,
per-ring fact the Java can read off the band flood. A drained ring with *no* direct
supports at all is always gap-seeded (`no_direct_support_seeded`): nothing schematic
meets the feet row under its footprint, so the head-band flood sweeps its columns
unopposed to the depth-two support its good-slice seeding guarantees.

The reservation in turn suspends what it forbids. A slice holding a wakeless ring's
last unbuilt direct supports is `Frozen`: the guard must exempt it, or the rules
contradict each other — the guard would pin the player at the frozen slice's approach
while the reservation forbids ever placing it there, deadlocking against the drain's
own chain. The exemption is sound for the same reason every suspension here is: the
freeze ends exactly when the ring's last foreign drain completes, and that landing —
the ring's underside plane — is exactly the frozen slice's own level. -/

/-- `U` dangerously *drains* pending `R`: `U`'s cells sit two below `R`, and `U`'s
leave charge in `R`'s head band is strictly deeper than `R`'s rank there — the wake of
`U`'s completion lands one below `R`'s approach band. -/
def Drains (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices : List (Finset Pos)) (R U : Finset Pos) : Prop :=
  ∃ r d, HasPeel Ext schematic slices (lvl R - 1) R r ∧
    (∀ q ∈ U, q.y = lvl R - 2) ∧
    HasLeaveRank Ext schematic slices (lvl R - 1) U d ∧ r < d

/-- A dangerous hold on pending `R`: some pending slice drains it. -/
def DangerHold (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (R : Finset Pos) : Prop :=
  ∃ U ∈ remaining, Drains Ext schematic slices R U

/-- The ring carries its own wake: one round past `R`'s head-band rank — the ring
erases whole at its first touch, so the flood then passes through the ring's own
columns into its interior — the flood walks a column of some ring block's plus with
nothing (non-schematic) at the stance height directly below it and support two below
in the schematic or the ground. The wake enters along that corridor at the drain's
landing plane and jump-places up the stance: the gap shape when the column is the
block's own (or a ring-mate's, by same-level closure), the two-tall diagonal pillar
when it is a free side column. One plus-column condition covers both shapes; it is
static except through the support, which is the block's own gate. -/
def GapSeeded (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices : List (Finset Pos)) (R : Finset Pos) : Prop :=
  ∃ r, HasPeel Ext schematic slices (lvl R - 1) R r ∧
    ∃ x ∈ R, ∃ c, inPlus x c ∧
      FloodReach Ext schematic (lvl R - 1)
        (erasedUpTo Ext schematic slices (lvl R - 1) (r + 1)) c.col ∧
      c.down ∉ schematic ∧ (c.down.down ∈ schematic ∨ c.down.down.y < 0)

/-- The reservation invariant: every dangerously held pending slice keeps at least one
direct support unbuilt — a schematic cell directly beneath its plus-dilated footprint,
the deferred last support, whichever it happens to be — unless the ring carries its
own wake: a gap-seeded ring re-enters at its head-band rank when its last drain
completes and needs no reserve. -/
def Reserved (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (built : Finset Pos) : Prop :=
  ∀ R ∈ remaining, DangerHold Ext schematic slices remaining R →
    (∃ b ∈ R, ∃ c, inPlus b c ∧ c.down ∈ schematic ∧ c.down ∉ built) ∨
    GapSeeded Ext schematic slices R

/-- `T` is *frozen* — `SliceManager.reserveFrozen`, slice-granular: `T` is WHOLLY
UNSTARTED, and some ring dangerously held via a drain other than `T` carries no wake and
keeps `T` as its LAST UNSTARTED direct gate — `T` owns an unbuilt direct support, and
every other unbuilt direct support's owner slice has begun ("a started slice is
committed, its blocks will complete", so begun owners' unbuilt cells do not defeat the
freeze). The reservation forbids placing `T`, so `T` imposes no altitude claim; pinning
the player on work the rules forbid placing would deadlock against the drain's own
chain. It thaws when the ring's last foreign drain completes, landing at the ring's
underside plane — exactly `T`'s own level, since `T`'s reserve cells put `T` one level
below the ring. -/
def Frozen (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (built : Finset Pos) (T : Finset Pos) :
    Prop :=
  (∀ p ∈ T, p ∉ built) ∧
  ∃ R ∈ remaining, R ≠ T ∧
    (∃ U ∈ remaining, U ≠ T ∧ Drains Ext schematic slices R U) ∧
    (∃ b ∈ R, ∃ c, inPlus b c ∧ c.down ∈ schematic ∧ c.down ∉ built ∧ c.down ∈ T) ∧
    (∀ b ∈ R, ∀ c, inPlus b c → c.down ∈ schematic → c.down ∉ built →
      c.down ∈ T ∨ ∃ S ∈ slices, c.down ∈ S ∧ ∃ r ∈ S, r ∈ built) ∧
    ¬ GapSeeded Ext schematic slices R

/-- The approach band of a shape at its block: the feet height of the return that
enters its stance. Ground stances are entered level with the work — `approachY =
blockpos.y` — and a side stance one above. -/
def approachY (sh : Shape) (b : Pos) : ℤ :=
  match sh with
  | .lateral _ => b.y + 1
  | _ => b.y

/-- Walk-reachability at feet height `h`: a clean fitting shape whose approach band is
at or below `h`. The walk in runs on the approach band — held open by the slice's own
outstanding charges, never by history — and `mount` steps from the band
porch down into the stance. -/
def WalkReach (schematic : Finset Pos) (σ : State) (T : Finset Pos) (h : ℤ) : Prop :=
  ∃ b ∈ T, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    approachY sh b ≤ h

/-- The continuation arm of delivery: a clean fitting shape whose support is a cell of
the just-placed slice `X`, or beside one at `X`'s own level. Its stance is the support
top — at the landing feet, reached by walking atop the fresh slice and stepping at most
once — so it needs no return corridor at all. This is the fresh `+2` unlock (the seed
shape) and the woken waiting slice whose blocker just landed. -/
def Cont (schematic : Finset Pos) (σ : State) (X T : Finset Pos) : Prop :=
  ∃ b ∈ T, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    (sh.support b ∈ X ∨ ∃ x ∈ X, ∃ d ∈ dirs, sh.support b = x.side d)

/-! ## Held work: the ledger suspends what it will not yet release -/

/-- Slice `T` is *held*: some pending charge in a band `T`'s body meets is strictly
deeper — the ledger forbids placing `T` now (`Held` is the negation of body
eligibility, `not_held_iff_elig`). A held slice claims no altitude: the guard exempts
it, and its revival on the last holder's completion is a theorem, not a rule. -/
def Held (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (T : Finset Pos) : Prop :=
  ∃ y r, HasPeel Ext schematic slices y T r ∧
    ∃ U ∈ remaining, U ≠ T ∧ ∃ d, Charges Ext schematic slices y U d ∧ r < d

/-- A clean fitting shape exists — the raw serviceability a held slice retains while it
waits for its holders to drain. -/
def Serviceable (schematic : Finset Pos) (σ : State) (T : Finset Pos) : Prop :=
  ∃ b ∈ T, ∃ sh, ShapeFits schematic σ b sh ∧
    ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built

/-- **The anchored no-strand guard, per slice.** Every unbuilt block of `T` is
`AccessibleFrom` the state's own feet, the landing menu the unbuilt schematic — the
conformance checker's `strandReason`, in the model's movement vocabulary. Judged at a
post-placement state (feet atop the fresh block, `Conforming.preempt`'s wide arm), it
says exactly "placing that block strands nothing": the reunion invariant the Java
planner maintains (`Navmesh.descentThreat`). Judged at the current state
(`Conforming.below`'s wide arm), it says the player
can genuinely go there now — and `access_place` executes it. -/
def AccessAll (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State)
    (T : Finset Pos) : Prop :=
  ∀ w ∈ T, w ∉ σ.built →
    AccessibleFrom Ext σ {q | q ∈ schematic ∧ q ∉ σ.built} σ.feet w

/-- A conforming choice — one entry of the menu the black-box strategy picks from.
Exactly the Java's rules; nothing here may be strengthened to ease a proof. The two
positional guards each carry a reunion arm: the chosen slice is entered at or below the
feet *or* is accessible from them by move-and-return (`below` — the Java serve loop's
reunion-form choices, which the landing-row reading alone provably does not contain),
and every other unlocked, unsuspended slice keeps a ground approach at or below the
landing band *or* stays accessible from the forced perch atop the placed entry
(`preempt` — the anchored no-strand guard, judged at the post-placement state). -/
structure Conforming (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State)
    (T : Finset Pos) (bT : Pos) (sh : Shape) : Prop where
  mem : T ∈ remaining
  gates : Gates schematic σ.built T
  elig : PeelEligibleB Ext schematic slices remaining T
  block : bT ∈ T
  fit : ShapeFits schematic σ bT sh
  clean : ∀ c ∈ sh.cells bT, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built
  below : (sh.support bT).y < σ.feet.y ∨ AccessAll Ext schematic σ T
  preempt : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
    ¬ Waiting schematic σ T' → ¬ Held Ext schematic slices remaining T' →
    ¬ Frozen Ext schematic slices remaining σ.built T' →
    WalkReach schematic σ T' (bT.y + 1) ∨
    AccessAll Ext schematic ⟨σ.built ∪ T, σ.scaf, bT.up⟩ T'
  reserve : ∀ R ∈ remaining, R ≠ T →
    (∃ U ∈ remaining, U ≠ T ∧ Drains Ext schematic slices R U) →
    (∃ b' ∈ R, ∃ c, inPlus b' c ∧ c.down ∈ schematic ∧ c.down ∉ σ.built ∧ c.down ∉ T) ∨
    GapSeeded Ext schematic slices R

/-- The reservation, as a fact of a built-set and a choice: every pending ring
dangerously held via a foreign drain keeps an unbuilt direct support outside the
choice, or carries its own wake — `Conforming.reserve` with the state projected to its
built set. -/
def ReserveFor (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (built : Finset Pos) (T : Finset Pos) : Prop :=
  ∀ R ∈ remaining, R ≠ T →
    (∃ U ∈ remaining, U ≠ T ∧ Drains Ext schematic slices R U) →
    (∃ b' ∈ R, ∃ c, inPlus b' c ∧ c.down ∈ schematic ∧ c.down ∉ built ∧ c.down ∉ T) ∨
    GapSeeded Ext schematic slices R

/-- The ledger menu — the half of `Conforming` that is a fact of the slice-atomic state
alone: membership, gates, body eligibility, and the reservation. The positional fields
(the fitting shape below the feet, the guard, the entry corridor) are facts of the
player's true position at the decision instant; a span audit checks them at a slice's
first placement and does not transport them. -/
structure LedgerStep (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (built : Finset Pos) (T : Finset Pos) :
    Prop where
  mem : T ∈ remaining
  gates : Gates schematic built T
  elig : PeelEligibleB Ext schematic slices remaining T
  reserve : ReserveFor Ext schematic slices remaining built T

instance (schematic E : Finset Pos) (y : ℤ) (c : ℤ × ℤ) :
    Decidable (bandBlocked schematic y ↑E c) := by
  unfold bandBlocked
  exact inferInstance

end Builder
