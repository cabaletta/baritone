import Mathlib

/-!
# The world model

The vocabulary shared by every builder proof: an integer grid whose cells below `y = 0`
are solid ground, a finite schematic at `y ≥ 0`, the plus-shaped transposed pair
`gateBox`/`skyBox` (Rule G-1 and its open-sky reading), the player/world state (`State`:
placed blocks, live scaffolds, feet), vertical columns (`colPos`, `colAdj`, `openCol` —
the 2-high corridor cell), and slices: nonempty same-level sets of schematic blocks
closed under same-level cardinal adjacency (`GoodSlice`), with their gates (`Gates`),
level (`lvl`), and 4-connectivity (`sliceAdj`, `SliceConn`).

Java counterparts: the schematic/state vocabulary shared by `Planner`, `SliceManager`,
and the tests' `PlanValidator`.
-/

namespace Builder

/-- A grid cell; `y` points up. Everything with `y < 0` is pre-existing solid ground. -/
@[ext] structure Pos where
  x : ℤ
  y : ℤ
  z : ℤ
deriving DecidableEq

namespace Pos

def up (p : Pos) : Pos := ⟨p.x, p.y + 1, p.z⟩

def down (p : Pos) : Pos := ⟨p.x, p.y - 1, p.z⟩

/-- One step in a horizontal direction. -/
def side (p : Pos) (d : ℤ × ℤ) : Pos := ⟨p.x + d.1, p.y, p.z + d.2⟩

@[simp] theorem up_y (p : Pos) : p.up.y = p.y + 1 := rfl

@[simp] theorem down_y (p : Pos) : p.down.y = p.y - 1 := rfl

@[simp] theorem side_y (p : Pos) (d : ℤ × ℤ) : (p.side d).y = p.y := rfl

@[simp] theorem down_up (p : Pos) : p.down.up = p := by cases p; simp [down, up]

@[simp] theorem up_down (p : Pos) : p.up.down = p := by cases p; simp [down, up]

theorem ne_of_y {p q : Pos} (h : p.y ≠ q.y) : p ≠ q := fun e => h (by rw [e])

end Pos

/-- The four cardinal horizontal directions. -/
def dirs : List (ℤ × ℤ) := [(1, 0), (-1, 0), (0, 1), (0, -1)]

/-- `c` is a column of the plus shape centred on `b`: `b`'s own column or a cardinal side. -/
def inPlus (b c : Pos) : Prop := c = b ∨ ∃ d ∈ dirs, c = b.side d

/-- The open-sky box of a block: the two cells above every column of its plus. This is the
airspace a stance placing the block (or leaving it) can occupy, so it must stay clear until
the block is placed. -/
def skyBox (b q : Pos) : Prop := ∃ c, inPlus b c ∧ (q = c.up ∨ q = c.up.up)

/-- The gate box of a block: the two cells below every column of its plus — the plus-shaped
proximity dependency footprint (Rule G-1). -/
def gateBox (b q : Pos) : Prop := ∃ c, inPlus b c ∧ (q = c.down ∨ q = c.down.down)

/-! ## The world state and the physics steps -/

/-- World state: placed schematic blocks, placed scaffold blocks, and the player's feet cell. -/
@[ext] structure State where
  built : Finset Pos
  scaf : Finset Pos
  feet : Pos

/-- A cell is solid if it is ground, a placed schematic block, or a placed scaffold. -/
abbrev State.solid (σ : State) (p : Pos) : Prop := p.y < 0 ∨ p ∈ σ.built ∨ p ∈ σ.scaf

/-! ## The scheduling invariant: never stand below unlocked work -/

/-- What the schedule needs from each slice: nonempty, inside the schematic, one level,
closed under same-level cardinal adjacency (any partition into connected components
satisfies this), and *seeded*: some block's gate box meets the ground or the schematic —
the "no floating islands" input condition. -/
structure GoodSlice (schematic : Finset Pos) (S : Finset Pos) : Prop where
  nonempty : S.Nonempty
  sub : ∀ p ∈ S, p ∈ schematic
  level : ∀ a ∈ S, ∀ b ∈ S, a.y = b.y
  closed : ∀ a ∈ S, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ S
  seeded : ∃ b ∈ S, ∃ q, gateBox b q ∧ (q.y < 0 ∨ q ∈ schematic)

/-- A slice's gates are complete: every schematic cell in every block's gate box is built.
This is `Planner`'s `gatesRemaining == 0` — the slice unlocks the instant this first
becomes true, i.e. when its *last* gate completes, whichever that is. -/
def Gates (schematic : Finset Pos) (built : Finset Pos) (T : Finset Pos) : Prop :=
  ∀ b ∈ T, ∀ q ∈ schematic, gateBox b q → q ∈ built

/-! ## Progress: any conforming strategy always has a move, up to pillar cleanliness -/

/-- The level of a slice (the `y` of its blocks; junk value for the empty set). -/
def lvl (S : Finset Pos) : ℤ :=
  if h : S.Nonempty then (S.image Pos.y).min' (h.image Pos.y) else 0


/-! ## Columns and level walks -/

/-- The vertical column of a cell. -/
abbrev Pos.col (p : Pos) : ℤ × ℤ := (p.x, p.z)

/-- The cell of column `c` at height `y`. -/
abbrev colPos (c : ℤ × ℤ) (y : ℤ) : Pos := ⟨c.1, y, c.2⟩

/-- Cardinal adjacency of columns. -/
def colAdj (c c' : ℤ × ℤ) : Prop := ∃ d ∈ dirs, c' = (c.1 + d.1, c.2 + d.2)

/-- Column `c` is open for the 2-tall player with feet at height `y`: above ground, and
neither the feet nor the head cell is a placed schematic block. Scaffolds are deliberately
not obstacles (passable, removed on contact), and no floor is required — the walk
sneak-places its own floor and breaks it behind. -/
def openCol (σ : State) (y : ℤ) (c : ℤ × ℤ) : Prop :=
  0 ≤ y ∧ colPos c y ∉ σ.built ∧ colPos c (y + 1) ∉ σ.built

/-! ## Walking atop a completed slice -/

/-- Same-level cardinal adjacency within a slice. -/
def sliceAdj (S : Finset Pos) (a b : Pos) : Prop :=
  b ∈ S ∧ ∃ d ∈ dirs, b = a.side d

/-- The slice is 4-connected — Java slices are connected components, recorded here as a
hypothesis where needed. -/
def SliceConn (S : Finset Pos) : Prop :=
  ∀ a ∈ S, ∀ b ∈ S, Relation.ReflTransGen (sliceAdj S) a b

/-! ## Decidability of the vocabulary

The finite parts of the vocabulary are decided as written — no second definition. The
flood- and rank-level predicates get their decision procedure in `Progress.lean`'s
final section, proven exact. -/

/-- The plus of a block, as a list. -/
def plusList (b : Pos) : List Pos := b :: dirs.map (b.side ·)

theorem inPlus_iff_mem {b c : Pos} : inPlus b c ↔ c ∈ plusList b := by
  unfold inPlus plusList
  simp only [List.mem_cons, List.mem_map]
  constructor
  · rintro (rfl | ⟨d, hd, rfl⟩)
    · exact Or.inl rfl
    · exact Or.inr ⟨d, hd, rfl⟩
  · rintro (rfl | ⟨d, hd, rfl⟩)
    · exact Or.inl rfl
    · exact Or.inr ⟨d, hd, rfl⟩

instance (b c : Pos) : Decidable (inPlus b c) :=
  decidable_of_iff _ inPlus_iff_mem.symm

theorem gateBox_iff_mem {b q : Pos} :
    gateBox b q ↔ ∃ c ∈ plusList b, q = c.down ∨ q = c.down.down := by
  constructor
  · rintro ⟨c, hc, h⟩
    exact ⟨c, inPlus_iff_mem.mp hc, h⟩
  · rintro ⟨c, hc, h⟩
    exact ⟨c, inPlus_iff_mem.mpr hc, h⟩

instance (b q : Pos) : Decidable (gateBox b q) :=
  decidable_of_iff _ gateBox_iff_mem.symm

instance (c c' : ℤ × ℤ) : Decidable (colAdj c c') := by
  unfold colAdj
  exact inferInstance

instance (schematic built T : Finset Pos) : Decidable (Gates schematic built T) := by
  unfold Gates
  exact inferInstance

instance (E : Finset Pos) (p : Pos) : Decidable (p ∈ (↑E : Set Pos)) :=
  decidable_of_iff (p ∈ E) Finset.mem_coe.symm

/-- Cardinal offsets are unit steps. -/
theorem dirs_bound {d : ℤ × ℤ} (hd : d ∈ dirs) :
    -1 ≤ d.1 ∧ d.1 ≤ 1 ∧ -1 ≤ d.2 ∧ d.2 ≤ 1 := by
  simp [dirs] at hd
  rcases hd with rfl | rfl | rfl | rfl <;> decide

end Builder
