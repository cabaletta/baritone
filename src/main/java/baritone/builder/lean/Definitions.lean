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

/-- The pillar box of a block: the cells a transient pillar serving it can occupy — the cell
directly beneath (the `gap` shape), a cardinal neighbour at the block's own level (the
lateral diagonal's cell, and the two-tall variant's top), and that neighbour one down (the
two-tall variant's base). Exactly the candidates `Planner.scaffoldOnto` inserts
(`Planner.java:672-693`) and exactly the union of the delivery shapes' cell sets
(`Shape.cells`, `cells_mem_pillarBox`). Unlike `gateBox` it reaches the block's own level,
because a lateral pillar stands beside the block, not under it — the top cell that
`dependSliceOnScaffold` re-locks a slice onto (`SliceManager.java:981`) is `beside`, not
`beside.down`. -/
def pillarBox (b c : Pos) : Prop :=
  c = b.down ∨ ∃ d ∈ dirs, c = b.side d ∨ c = (b.side d).down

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

/-- A slice's logical gate cells are complete. This is the cell-level condition needed
for open sky and placement legality. Java's `gatesRemaining == 0` is deliberately more
conservative: `SliceManager` records the entire slice containing each gate cell and waits
for that whole lower slice to complete. `BraidSched.javaSliceGateReady_of_min` proves the
stronger Java condition for every prospective work cell at or below the minimum ready
owner; nonminimum owners may be delayed behind an explicit lower pending slice.

The logical gate has **two** populations of cells under the slice, and both are stated
identically — a cell is owed until it is *placed*, and the only difference is where
placed cells live:

* **schematic** cells are owed until BUILT — the slices `gateBoxBelow` finds under each block
  (`SliceManager.java:248`). This half is universal and must stay so: `Inv.openSky` reads
  exactly this conjunction (nothing is ever solid over a pending schematic cell because a
  cell is placed only once its WHOLE gate box is), so it may never be weakened to "some
  support".
* **owed pillar** cells are owed until SCAFFOLDED. `addScaffold` mints such a cell as its own
  one-block slice, gated by `gateBoxBelow` exactly as a schematic slice is
  (`SliceManager.java:909-950`), and `dependSliceOnScaffold` enters it as a gate of the slice
  it was pillared for (`SliceManager.java:981-983`: `slice.gates.add(scaffold);
  slice.gatesRemaining++; slice.unlocked = false`). So a **re-locked slice is locked in the
  ordinary sense** — one predicate, no second notion, no plane test.

`owed` is the cells the slice's entry must rise through. The pillar *candidates* are
alternatives, not requirements — the gap cell beneath, a cell beside in any of four
directions, or the two-tall variant (`Planner.diagonalPillar`, `Planner.java:585-602`;
`scaffoldOnto`, `:657-699`) are mutually redundant standing positions and Java builds exactly
one — so `owed` names the cells actually committed to, never the whole candidate set.
`owed = ∅` (the default) is the gate reading of a slice with no pillar committed, which is
every site outside the pillar world.

The two populations differ only in their box, and each box is the one its own placement
respects: a schematic gate lies in the plus box beneath (`gateBox` — Rule G-1's proximity
footprint), a pillar gate in the cells a pillar can stand in (`pillarBox`, which reaches the
block's own level because a lateral pillar stands beside its block). -/
def Gates (schematic : Finset Pos) (built : Finset Pos) (T : Finset Pos)
    (owed : Finset Pos := ∅) (scaf : Finset Pos := ∅) : Prop :=
  (∀ b ∈ T, ∀ q ∈ schematic, gateBox b q → q ∈ built) ∧
    (∀ b ∈ T, ∀ c ∈ owed, pillarBox b c → c ∈ scaf)

/-- The schematic half, projected — what every gate-box argument reads. -/
theorem Gates.box {schematic built T owed scaf : Finset Pos}
    (h : Gates schematic built T owed scaf) :
    ∀ b ∈ T, ∀ q ∈ schematic, gateBox b q → q ∈ built := h.1

/-- The pillar half, projected — every owed cell of the slice's box stands. -/
theorem Gates.owed {schematic built T owed scaf : Finset Pos}
    (h : Gates schematic built T owed scaf) :
    ∀ b ∈ T, ∀ c ∈ owed, pillarBox b c → c ∈ scaf := h.2

/-- With no pillar committed there is nothing but the box to check. -/
theorem Gates.of_box {schematic built T : Finset Pos}
    (h : ∀ b ∈ T, ∀ q ∈ schematic, gateBox b q → q ∈ built) : Gates schematic built T :=
  ⟨h, by simp⟩

/-- Gates are monotone in the standing scaffolds: a finished pillar only ever *completes* a
scaffold gate — `blockPlaced` on a scaffold slice (`SliceManager.java:625`). -/
theorem Gates.mono_scaf {schematic built T owed : Finset Pos} {scaf scaf' : Finset Pos}
    (h : scaf ⊆ scaf') (hg : Gates schematic built T owed scaf) :
    Gates schematic built T owed scaf' :=
  ⟨hg.1, fun b hb c hc hgc => h (hg.2 b hb c hc hgc)⟩

/-- Gates are antitone in the owed cells: a fresh re-lock only ever *adds* a gate
(`dependSliceOnScaffold`'s `gatesRemaining++`), so lockedness survives it. -/
theorem Gates.mono_owed {schematic built T : Finset Pos} {owed owed' scaf : Finset Pos}
    (h : owed' ⊆ owed) (hg : Gates schematic built T owed scaf) :
    Gates schematic built T owed' scaf :=
  ⟨hg.1, fun b hb c hc hgc => hg.2 b hb c (h hc) hgc⟩

/-- The schematic half alone — what every argument that does not speak of pillars reads. The
pillar population is a *further* obligation, so dropping it always weakens. -/
theorem Gates.toPlain {schematic built T owed scaf : Finset Pos}
    (h : Gates schematic built T owed scaf) : Gates schematic built T :=
  Gates.of_box h.1

/-- **The re-lock, read off the schematic half.** A slice that fails the owed-form predicate
while its committed cells all stand fails it on the box — the split every producer needs when
it must decide whether a slice is freshly unlocked or merely pillar-locked. -/
theorem not_gates_box_of_owed {schematic built T owed scaf : Finset Pos}
    (howed : ∀ b ∈ T, ∀ c ∈ owed, pillarBox b c → c ∈ scaf)
    (h : ¬ Gates schematic built T owed scaf) :
    ∃ b ∈ T, ∃ q ∈ schematic, gateBox b q ∧ q ∉ built := by
  by_contra hc
  push Not at hc
  exact h ⟨fun b hb q hq hgq => hc b hb q hq hgq, howed⟩

/-- A slice locked with no pillar committed is locked geometrically: some block's gate box
holds an unbuilt schematic cell. -/
theorem not_gates_box {schematic built T : Finset Pos}
    (h : ¬ Gates schematic built T) :
    ∃ b ∈ T, ∃ q ∈ schematic, gateBox b q ∧ q ∉ built := by
  by_contra hc
  push Not at hc
  exact h ⟨fun b hb q hq hgq => hc b hb q hq hgq, by simp⟩

/-- **The re-lock, as ordinary lockedness.** A slice with an owed pillar cell in its box that
is not standing is locked — the whole content of `dependSliceOnScaffold`, with no plane test,
no `Pillared` conjunct and no exemption arm. -/
theorem Gates.not_of_owed {schematic built T owed scaf : Finset Pos} {b c : Pos}
    (hb : b ∈ T) (hc : c ∈ owed) (hgc : pillarBox b c) (hns : c ∉ scaf) :
    ¬ Gates schematic built T owed scaf := fun h => hns (h.2 b hb c hc hgc)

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

instance (b c : Pos) : Decidable (pillarBox b c) := by
  unfold pillarBox
  exact inferInstance

instance (c c' : ℤ × ℤ) : Decidable (colAdj c c') := by
  unfold colAdj
  exact inferInstance

instance (schematic built T owed scaf : Finset Pos) :
    Decidable (Gates schematic built T owed scaf) := by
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
