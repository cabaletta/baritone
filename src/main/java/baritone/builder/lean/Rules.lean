import Definitions

/-!
# What a valid plan is

The Lean mirror of the Java `PlanValidator`: the physics plus THE constraint, with no
strategy content — nothing in this file names an order, a rank, or a menu.

* `Step`: the legal events. A teleport goes only level or down (the descent-only return
  maneuver); a scaffold is jump-placed at the feet — solid support below, two cells of
  headroom, never in a schematic cell — or side-placed into a free cell beside a solid
  the player stands atop, both under the `addScaffold` gate; a slice is placed atomically
  from a jump or side stance with every schematic cell in every block's gate box already
  built — slice eligibility. These are `PLACE_AT`/`PLACE_SCAFFOLD_AT` with their stance,
  support, and headroom checks.
* `Run`: a step sequence whose every state satisfies a given invariant. `Inv` is the one
  the validator re-derives from physics — gate soundness (`GateSound`) plus scaffolds
  never sitting in schematic cells — and `OpenSky` is its transposed reading.
* `Walk`: the player's legal movement between placements — cardinal steps, level or
  descending, each landing column open two high, plus free travel between exterior
  columns (the validator's `canStand`/`connected` checks).
* `Escape`: a level walk between a column and the exterior — the validator's
  `assertOpenToTheOutside` flood, as a path witness rather than an assertion.
* `WalkRun`: a `Run` whose every teleport is `Justified` by a `Walk` — the honest,
  on-foot reading of a plan. The tower's final theorems conclude in a `WalkRun`.

One deliberate difference from the Java: the validator *asserts* openness to the
outside at every return and rest, whereas here openness is never assumed — the escape
walks are constructed, so a `WalkRun` carries its own witnesses. Placement granularity
is no longer a difference: `Step.placeBlock` is the validator's block-by-block form
(one cell, jump or perch stance, feet ending atop the block), and
`placed_against_solid` makes the placement physics explicit — every block lands
against an existing solid face, the cell below or a cardinal neighbour, ground
included. `Step.place` (a slice atomically from one stance) is the slice tower's
transitional event; the block-granular lift (PLAN §13) refines it cell by cell.
-/

namespace Builder

inductive Event where
  | teleport (target : Pos)
  | scaffold
  | scaffoldSide (c : Pos)
  | unscaffold (c : Pos)
  | place (S : Finset Pos) (b : Pos)
  | placeBlock (b : Pos)

/-- The physics plus THE constraint. A teleport may only go to the same height or lower
(the idealized descent-only return maneuver). A scaffold is jump-placed at the player's
own feet: solid support below, two cells of headroom for the jump, never a schematic
cell, and — the plus constraint, the Java `addScaffold` gate — every schematic cell in
its own gate box already built. A scaffold may also be side-placed into a free cell
beside a solid the player stands atop, feet unmoved — the level-entry mechanism that
turns any pending block into a jump place — under the same `addScaffold` gate. A slice
is placed atomically from a jump stance (feet at a block of the slice) or a side stance
(feet one above a cardinal neighbour of a block), with every schematic cell in every
block's gate box already built — slice eligibility. A single block is placed from the
same two stances with its *own* gate box built, the player ending atop the fresh block —
the movement replay's exact semantics, and the tower's final placement form. A scaffold
may be broken again at any time — climbing scaffolds are transient, unwanted, and
removed behind the player; only side-placed scaffold Works are meant to persist as
stances.
Dependencies are the plus shape and nothing else; no ordering between unrelated slices is
imposed anywhere. -/
inductive Step (schematic : Finset Pos) : State → Event → State → Prop
  | teleport {σ : State} {t : Pos}
      (hdesc : t.y ≤ σ.feet.y)
      (hcell : ¬ σ.solid t) (hhead : ¬ σ.solid t.up) (hstand : σ.solid t.down) :
      Step schematic σ (.teleport t) ⟨σ.built, σ.scaf, t⟩
  | scaffold {σ : State}
      (hcell : ¬ σ.solid σ.feet) (hschem : σ.feet ∉ schematic)
      (hstand : σ.solid σ.feet.down)
      (hhead1 : ¬ σ.solid σ.feet.up) (hhead2 : ¬ σ.solid σ.feet.up.up)
      (hgate : ∀ q ∈ schematic, gateBox σ.feet q → q ∈ σ.built) :
      Step schematic σ .scaffold ⟨σ.built, insert σ.feet σ.scaf, σ.feet.up⟩
  | scaffoldSide {σ : State} {c : Pos} {d : ℤ × ℤ}
      (hd : d ∈ dirs)
      (hstance : σ.feet = (c.side d).up)
      (hstand : σ.solid (c.side d))
      (hcell : ¬ σ.solid c) (hschem : c ∉ schematic)
      (hgate : ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) :
      Step schematic σ (.scaffoldSide c) ⟨σ.built, insert c σ.scaf, σ.feet⟩
  | unscaffold {σ : State} {c : Pos}
      (hc : c ∈ σ.scaf) :
      Step schematic σ (.unscaffold c) ⟨σ.built, σ.scaf.erase c, σ.feet⟩
  | place {σ : State} {S : Finset Pos} {b : Pos}
      (hS : S ⊆ schematic) (hb : b ∈ S)
      (hlevel : ∀ p ∈ S, p.y = b.y)
      (hair : ∀ p ∈ S, ¬ σ.solid p)
      (hstance : σ.feet = b ∨ ∃ d ∈ dirs, σ.feet = (b.side d).up)
      (hstand : σ.solid σ.feet.down)
      (hhead : ¬ σ.solid σ.feet.up)
      (hgate : ∀ p ∈ S, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built) :
      Step schematic σ (.place S b) ⟨σ.built ∪ S, σ.scaf, b.up⟩
  | placeBlock {σ : State} {b : Pos}
      (hb : b ∈ schematic)
      (hair : ¬ σ.solid b)
      (hstance : σ.feet = b ∨ ∃ d ∈ dirs, σ.feet = (b.side d).up)
      (hstand : σ.solid σ.feet.down)
      (hhead : ¬ σ.solid σ.feet.up)
      (hgate : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built) :
      Step schematic σ (.placeBlock b) ⟨insert b σ.built, σ.scaf, b.up⟩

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

/-- A run whose every state (including the endpoints) satisfies the invariant `I`. -/
inductive Run (schematic : Finset Pos) (I : State → Prop) : State → List Event → State → Prop
  | nil {σ : State} (h : I σ) : Run schematic I σ [] σ
  | cons {σ σ' σ'' : State} {e : Event} {es : List Event} (h : I σ)
      (hstep : Step schematic σ e σ') (hrest : Run schematic I σ' es σ'') :
      Run schematic I σ (e :: es) σ''

/-! ## The invariant, from the plus constraint alone -/

/-- The two-high plus box above every *unplaced* schematic block is air. Since slices are
placed atomically, per-block is the same as the per-slice statement. -/
def OpenSky (schematic : Finset Pos) (σ : State) : Prop :=
  ∀ q ∈ schematic, q ∉ σ.built → ∀ p, skyBox q p → ¬ σ.solid p

/-- Every placed cell respected its gate box: for every placed block or scaffold, every
schematic cell in its gate box is built. This is what any gate-respecting run maintains,
regardless of order. -/
def GateSound (schematic : Finset Pos) (σ : State) : Prop :=
  ∀ s, (s ∈ σ.built ∨ s ∈ σ.scaf) → ∀ q ∈ schematic, gateBox s q → q ∈ σ.built

/-- The run invariant: gate soundness plus scaffolds never sitting in schematic cells. -/
structure Inv (schematic : Finset Pos) (σ : State) : Prop where
  gateSound : GateSound schematic σ
  scafFree : ∀ p ∈ σ.scaf, p ∉ schematic

/-- The player with feet at height `y` can level-walk between column `c` and the
exterior: a chain of cardinally adjacent open columns starting at an exterior column.
Walking is reversible, so this single predicate is both the leave path and the return
path. -/
inductive Escape (Ext : ℤ × ℤ → Prop) (σ : State) (y : ℤ) : (ℤ × ℤ) → Prop
  | ext {c : ℤ × ℤ} (hc : Ext c) (hopen : openCol σ y c) : Escape Ext σ y c
  | step {c c' : ℤ × ℤ} (h : Escape Ext σ y c) (hadj : colAdj c c')
      (hopen : openCol σ y c') : Escape Ext σ y c'

/-- The player's legal movement between placements: cardinal steps, level or descending
(the landing column open two high — the scaffold fiat covers the footing and the
descent), plus free travel between exterior columns, descending. The reflexive-transitive
structure is the whole maneuver: leave, travel outside, return. -/
inductive Walk (Ext : ℤ × ℤ → Prop) (σ : State) : Pos → Pos → Prop
  | refl {p : Pos} : Walk Ext σ p p
  | step {p q r : Pos} (h : Walk Ext σ p q) (hadj : colAdj q.col r.col) (hy : r.y ≤ q.y)
      (hopen : openCol σ r.y r.col) : Walk Ext σ p r
  | free {p q r : Pos} (h : Walk Ext σ p q) (hq : Ext q.col) (hr : Ext r.col)
      (hy : r.y ≤ q.y) : Walk Ext σ p r

/-! ## Walk-justified runs -/

/-- An event is justified when its movement is walkable: a teleport must be a legal walk
from the current feet to its target. Scaffold jumps and placements move the feet by the
step's own physics and need nothing more. -/
def Justified (Ext : ℤ × ℤ → Prop) (σ : State) : Event → Prop
  | .teleport t => Walk Ext σ σ.feet t
  | _ => True

/-- A run in which every teleport is walk-justified in its pre-state — the honest,
maneuver-based reading of a `Run`. -/
inductive WalkRun (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (I : State → Prop) :
    State → List Event → State → Prop
  | nil {σ : State} (h : I σ) : WalkRun Ext schematic I σ [] σ
  | cons {σ σ' σ'' : State} {e : Event} {es : List Event} (h : I σ)
      (hstep : Step schematic σ e σ') (hj : Justified Ext σ e)
      (hrest : WalkRun Ext schematic I σ' es σ'') : WalkRun Ext schematic I σ (e :: es) σ''

end Builder
