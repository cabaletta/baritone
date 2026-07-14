import PlusTeleport

/-!
# The return maneuver: level walks, the band flood, and peel accessibility

`PlusTeleport` idealizes the return maneuver as a teleport to the same height or lower.
This file replaces the teleport's *travel* with the real thing — a level walk — and
formalizes the peel number that keeps such walks available.

* **The player model**: two blocks tall, moving in cardinal directions at a fixed feet
  height. Footing is immaterial: the walk sneak-places a scaffold underfoot wherever the
  floor is missing and breaks it behind, so a level walk needs exactly a 2-high clear
  corridor (`openCol`). Scaffolds are passable — the player treats them as air (they are
  unwanted and removed on contact) — so a corridor cell is blocked only by a *placed
  schematic block* or the ground.
* **The exterior**: columns beyond the schematic's bounding box (`Ext`, abstract here;
  only schematic-freeness is used). Travel outside is free — descending, circling the
  build — so leaving and returning both reduce to the same statement: *a level walk
  between the work and the exterior exists* (`Escape`, symmetric by construction).
* **`approachY = blockpos.y`** (`openCol_of_unbuilt`): the column of an unplaced block is
  open at the block's own level — the feet cell is the unplaced block itself, and a block
  in the head cell would have had it in its own gate box. The player returns *level with*
  pending work, not one above it. Dually (`openCol_above_completed`), the two rows above
  a just-completed slice are clear, so the leave walk always starts.
* **The band flood** (`FloodReach`, the Java G-7 flood): per feet height `y`, over
  columns, from the exterior inward; a schematic cell at either of the two rows blocks
  the walk unless erased. Slices are erased whole, round by round (`erasedUpTo`), and a
  slice's first-contact round is its peel (`HasPeel`) — one peel per band that sees it,
  mirroring the Java's `stampBandPeels`: a slice at level `ℓ` is a feet-row member of its
  *reach* band `ℓ` (governing walks *to* it), is ranked in its *leave* band `ℓ + 1` at
  the round where the flood first walks one of its own columns (`LeaveTouched` — the
  escape plane of a player standing atop it; a wall that would enclose that column must
  come strictly after the whole slice), and is a head-row member of band `ℓ - 1` (it can
  seal the corridor of the level below — rank-only in the Java's ledger). This is why a
  ring one *or two* levels above a tower's tip waits for the tip it would seal over.
* **Static-to-dynamic transfer** (`FloodReach.escape`): in any state whose built cells
  lie in the schematic and whose erased cells are all unbuilt, every column of the static
  flood is dynamically open and walk-connected to the exterior — a non-erased schematic
  cell on the path would have blocked the flood, an erased one is unbuilt by hypothesis,
  and a non-schematic cell is never built.
* **Peel accessibility** (`peel_access` entering, `peel_leave` leaving): while every
  strictly shallower slice of the band is unbuilt, the flood path of `S`'s own round is
  open in the live state, and the player can walk from the exterior to `S` at
  `(y, y + 1)` — and off a just-completed slice at `(y + 1, y + 2)`.

Deliberately not here yet: wiring the peel lock into the scheduler's conforming set (the
peel/proximity interaction — `SliceManager`'s charges and inheritance), peel totality
(every slice of a finite band is eventually touched — true, by connectivity of the plane
complement of a finite set, and never needed by the invariant), and partial slices (the
within-slice placement order will reuse `openCol_of_unbuilt` cell by cell).
-/

namespace PlusTeleport

/-! ## Columns and level walks -/

/-- The vertical column of a cell. -/
abbrev Pos.col (p : Pos) : ℤ × ℤ := (p.x, p.z)

/-- The cell of column `c` at height `y`. -/
abbrev colPos (c : ℤ × ℤ) (y : ℤ) : Pos := ⟨c.1, y, c.2⟩

@[simp] theorem colPos_y (c : ℤ × ℤ) (y : ℤ) : (colPos c y).y = y := rfl

@[simp] theorem col_colPos (c : ℤ × ℤ) (y : ℤ) : (colPos c y).col = c := rfl

/-- Cardinal adjacency of columns. -/
def colAdj (c c' : ℤ × ℤ) : Prop := ∃ d ∈ dirs, c' = (c.1 + d.1, c.2 + d.2)

/-- Column `c` is open for the 2-tall player with feet at height `y`: above ground, and
neither the feet nor the head cell is a placed schematic block. Scaffolds are deliberately
not obstacles (passable, removed on contact), and no floor is required — the walk
sneak-places its own floor and breaks it behind. -/
def openCol (σ : State) (y : ℤ) (c : ℤ × ℤ) : Prop :=
  0 ≤ y ∧ colPos c y ∉ σ.built ∧ colPos c (y + 1) ∉ σ.built

/-- The player with feet at height `y` can level-walk between column `c` and the
exterior: a chain of cardinally adjacent open columns starting at an exterior column.
Walking is reversible, so this single predicate is both the leave path and the return
path. -/
inductive Escape (Ext : ℤ × ℤ → Prop) (σ : State) (y : ℤ) : (ℤ × ℤ) → Prop
  | ext {c : ℤ × ℤ} (hc : Ext c) (hopen : openCol σ y c) : Escape Ext σ y c
  | step {c c' : ℤ × ℤ} (h : Escape Ext σ y c) (hadj : colAdj c c')
      (hopen : openCol σ y c') : Escape Ext σ y c'

/-- The endpoint of a walk is itself open. -/
theorem Escape.openCol {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ} {c : ℤ × ℤ}
    (h : Escape Ext σ y c) : PlusTeleport.openCol σ y c := by
  cases h with
  | ext _ hopen => exact hopen
  | step _ _ hopen => exact hopen

/-- **`approachY = blockpos.y`.** The column of an unplaced schematic block is open at
the block's own level: the feet cell is the unplaced block itself, and a placed block in
the head cell would have had the unplaced block in its own gate box (`GateSound`). The
player may stand level with pending work — the level return maneuver is sound. -/
theorem openCol_of_unbuilt {schematic : Finset Pos} {σ : State}
    (hGS : GateSound schematic σ) {q : Pos}
    (hq : q ∈ schematic) (h0 : 0 ≤ q.y) (hqb : q ∉ σ.built) :
    openCol σ q.y q.col := by
  refine ⟨h0, ?_, ?_⟩
  · change q ∉ σ.built
    exact hqb
  · intro hb
    rw [show colPos q.col (q.y + 1) = q.up from rfl] at hb
    exact hqb (hGS q.up (Or.inl hb) q hq (by simpa using gateBox_down q.up))

/-- **The leave corridor.** At the moment a slice completes, the two rows above each of
its blocks are clear: both cells have the block in their own gate boxes, so anything
placed there earlier would have forced the block built first. The player atop the fresh
slice can always start the leave walk at `(y + 1, y + 2)`. -/
theorem openCol_above_completed {schematic : Finset Pos} {σ σ' : State}
    (hGS : GateSound schematic σ) {S : Finset Pos}
    (hσ' : σ'.built = σ.built ∪ S) {q : Pos}
    (hq : q ∈ schematic) (h0 : 0 ≤ q.y) (hqb : q ∉ σ.built)
    (hlevS : ∀ p ∈ S, p.y = q.y) :
    openCol σ' (q.y + 1) q.col := by
  refine ⟨by omega, ?_, ?_⟩
  · intro hb
    rw [show colPos q.col (q.y + 1) = q.up from rfl, hσ', Finset.mem_union] at hb
    rcases hb with hb | hb
    · exact hqb (hGS q.up (Or.inl hb) q hq (by simpa using gateBox_down q.up))
    · have h1 := hlevS _ hb
      rw [Pos.up_y] at h1
      omega
  · intro hb
    rw [show colPos q.col (q.y + 1 + 1) = q.up.up from rfl, hσ', Finset.mem_union] at hb
    rcases hb with hb | hb
    · exact hqb (hGS q.up.up (Or.inl hb) q hq (by simpa using gateBox_downDown q.up.up))
    · have h1 := hlevS _ hb
      rw [Pos.up_y, Pos.up_y] at h1
      omega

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

/-- Erasing more cells only extends the flood. -/
theorem FloodReach.mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    {E E' : Set Pos} (hE : E ⊆ E') {c : ℤ × ℤ}
    (h : FloodReach Ext schematic y E c) : FloodReach Ext schematic y E' c := by
  induction h with
  | ext hc => exact .ext hc
  | step _ hadj hfree ih =>
    refine .step ih hadj ?_
    rintro (⟨h1, h2⟩ | ⟨h1, h2⟩)
    · exact hfree (Or.inl ⟨h1, fun hm => h2 (hE hm)⟩)
    · exact hfree (Or.inr ⟨h1, fun hm => h2 (hE hm)⟩)

/-- **Static-to-dynamic transfer.** In any state whose built cells lie in the schematic,
with every erased cell unbuilt and exterior columns schematic-free, every column of the
static flood is dynamically open and level-walk connected to the exterior — the walk is
the flood's own path. Per column: a non-erased schematic cell would have blocked the
flood, an erased one is unbuilt by hypothesis, and a non-schematic cell is never built. -/
theorem FloodReach.escape {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {y : ℤ} {E : Set Pos}
    (h0 : 0 ≤ y)
    (hbuilt : σ.built ⊆ schematic)
    (hE : ∀ q ∈ E, q ∉ σ.built)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    {c : ℤ × ℤ} (h : FloodReach Ext schematic y E c) :
    Escape Ext σ y c := by
  have hopen : ∀ c', ¬ bandBlocked schematic y E c' → openCol σ y c' := by
    intro c' hfree
    refine ⟨h0, fun hb => ?_, fun hb => ?_⟩
    · by_cases hEq : colPos c' y ∈ E
      · exact hE _ hEq hb
      · exact hfree (Or.inl ⟨hbuilt hb, hEq⟩)
    · by_cases hEq : colPos c' (y + 1) ∈ E
      · exact hE _ hEq hb
      · exact hfree (Or.inr ⟨hbuilt hb, hEq⟩)
  induction h with
  | ext hc =>
    exact .ext hc ⟨h0, fun hb => hext _ hc _ (hbuilt hb), fun hb => hext _ hc _ (hbuilt hb)⟩
  | step _ hadj hfree ih => exact .step ih hadj (hopen _ hfree)

/-! ## Peel numbers: rounds of the flood -/

/-- Slice `S` is touched by the flood at erasure `E`: the flood reaches a column
cardinally adjacent to a column holding one of `S`'s cells in the band's two rows — the
Java's "stamped with the current peel at first contact". -/
def Touched (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (y : ℤ) (E : Set Pos)
    (S : Finset Pos) : Prop :=
  ∃ c c', FloodReach Ext schematic y E c ∧ colAdj c c' ∧
    ∃ q ∈ S, q.col = c' ∧ (q.y = y ∨ q.y = y + 1)

/-- Touching survives further erasure. -/
theorem Touched.mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    {E E' : Set Pos} (hE : E ⊆ E') {S : Finset Pos}
    (h : Touched Ext schematic y E S) : Touched Ext schematic y E' S := by
  obtain ⟨c, c', hr, hadj, hq⟩ := h
  exact ⟨c, c', hr.mono hE, hadj, hq⟩

/-- The cells erased before round `k`: every cell of every slice touched in an earlier
round — "erased whole". `erasedUpTo … y p` is exactly the cells of the band's slices of
peel `< p` (`mem_erasedUpTo_iff`). -/
def erasedUpTo (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (slices : List (Finset Pos))
    (y : ℤ) : ℕ → Set Pos
  | 0 => ∅
  | k + 1 => erasedUpTo Ext schematic slices y k ∪
      {q | ∃ S ∈ slices, Touched Ext schematic y (erasedUpTo Ext schematic slices y k) S ∧
        q ∈ S}

theorem erasedUpTo_le_succ {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {k : ℕ} :
    erasedUpTo Ext schematic slices y k ⊆ erasedUpTo Ext schematic slices y (k + 1) := by
  intro q hq
  simp only [erasedUpTo]
  exact Set.mem_union_left _ hq

theorem erasedUpTo_mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {k k' : ℕ} (h : k ≤ k') :
    erasedUpTo Ext schematic slices y k ⊆ erasedUpTo Ext schematic slices y k' := by
  induction h with
  | refl => exact fun _ hq => hq
  | step _ ih => exact fun _ hq => erasedUpTo_le_succ (ih hq)

/-- Slice `S` carries peel `p` in the band at feet height `y`: first touched in round
`p`. Larger peels are deeper — further from the exterior — and are built first. -/
def HasPeel (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (slices : List (Finset Pos))
    (y : ℤ) (S : Finset Pos) (p : ℕ) : Prop :=
  Touched Ext schematic y (erasedUpTo Ext schematic slices y p) S ∧
    ∀ k < p, ¬ Touched Ext schematic y (erasedUpTo Ext schematic slices y k) S

/-- A slice touched in some round has a peel: its first-contact round. -/
theorem exists_hasPeel {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {S : Finset Pos} {k : ℕ}
    (h : Touched Ext schematic y (erasedUpTo Ext schematic slices y k) S) :
    ∃ p ≤ k, HasPeel Ext schematic slices y S p := by
  classical
  have hex : ∃ n, Touched Ext schematic y (erasedUpTo Ext schematic slices y n) S := ⟨k, h⟩
  exact ⟨Nat.find hex, Nat.find_le h, Nat.find_spec hex, fun j hj => Nat.find_min hex hj⟩

/-- The erased set of round `p` is exactly the union of the slices of peel `< p`. -/
theorem mem_erasedUpTo_iff {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {p : ℕ} {q : Pos} :
    q ∈ erasedUpTo Ext schematic slices y p ↔
      ∃ S ∈ slices, q ∈ S ∧ ∃ p' < p, HasPeel Ext schematic slices y S p' := by
  induction p with
  | zero => simp [erasedUpTo]
  | succ k ih =>
    simp only [erasedUpTo, Set.mem_union, Set.mem_setOf_eq]
    constructor
    · rintro (hq | ⟨S, hS, hT, hqS⟩)
      · obtain ⟨S, hS, hqS, p', hp', hpeel⟩ := ih.mp hq
        exact ⟨S, hS, hqS, p', by omega, hpeel⟩
      · obtain ⟨p', hp'le, hpeel⟩ := exists_hasPeel hT
        exact ⟨S, hS, hqS, p', by omega, hpeel⟩
    · rintro ⟨S, hS, hqS, p', hp', hpeel⟩
      exact Or.inr ⟨S, hS, hpeel.1.mono (erasedUpTo_mono (by omega : p' ≤ k)), hqS⟩

/-! ## Peel accessibility -/

/-- **Peel accessibility, entering form, erased-set flavour.** If every cell erased
before `S`'s round is unbuilt, the flood path of `S`'s round is open in the live state:
the player can level-walk from the exterior to a contact cell of `S`, feet at the slice's
own level — the `(y, y + 1)` return. -/
theorem peel_enter {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {σ : State} {y : ℤ} {S : Finset Pos} {p : ℕ}
    (hGS : GateSound schematic σ)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ y)
    (hSsub : ∀ q ∈ S, q ∈ schematic)
    (hSlev : ∀ q ∈ S, q.y = y)
    (hSun : ∀ q ∈ S, q ∉ σ.built)
    (hp : HasPeel Ext schematic slices y S p)
    (hlow : ∀ q ∈ erasedUpTo Ext schematic slices y p, q ∉ σ.built) :
    ∃ q ∈ S, Escape Ext σ y q.col := by
  obtain ⟨⟨c, c', hr, hadj, q, hqS, hqcol, -⟩, -⟩ := hp
  refine ⟨q, hqS, ?_⟩
  have hesc : Escape Ext σ y c := hr.escape h0 hbuilt hlow hext
  have hopen : openCol σ y q.col := by
    have h := openCol_of_unbuilt hGS (hSsub q hqS)
      (by rw [hSlev q hqS]; exact h0) (hSun q hqS)
    rwa [hSlev q hqS] at h
  exact .step hesc (by rw [hqcol]; exact hadj) hopen

/-- **The peel invariant, as stated.** As long as every slice of strictly lower peel in
this band is not yet built, a slice of higher peel is accessible to the return maneuver:
the player can level-walk from the exterior to a contact cell of `S` with feet at the
slice's own level. -/
theorem peel_access {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {σ : State} {y : ℤ} {S : Finset Pos} {p : ℕ}
    (hGS : GateSound schematic σ)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ y)
    (hSsub : ∀ q ∈ S, q ∈ schematic)
    (hSlev : ∀ q ∈ S, q.y = y)
    (hSun : ∀ q ∈ S, q ∉ σ.built)
    (hp : HasPeel Ext schematic slices y S p)
    (hlow : ∀ S' ∈ slices, ∀ p' < p, HasPeel Ext schematic slices y S' p' →
      ∀ q ∈ S', q ∉ σ.built) :
    ∃ q ∈ S, Escape Ext σ y q.col := by
  refine peel_enter hGS hbuilt hext h0 hSsub hSlev hSun hp ?_
  intro q hq
  obtain ⟨S', hS', hqS', p', hp', hpeel⟩ := mem_erasedUpTo_iff.mp hq
  exact hlow S' hS' p' hp' hpeel q hqS'

/-- The escape-plane contact — the Java's `atBaseline` stamping. The band flood at feet
height `y` (the leave band of the slices at level `y - 1`) *walks one of the slice's own
columns*: the slice's cells sit one below the band's rows, so they never block the walk,
and a covered column stays blocked until its cover's round erases it. The round at which
this first happens is the slice's rank in its leave band. -/
def LeaveTouched (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (y : ℤ) (E : Set Pos)
    (X : Finset Pos) : Prop :=
  ∃ c, FloodReach Ext schematic y E c ∧ ∃ q ∈ X, q.col = c

/-- **Peel accessibility, leaving form.** At the moment slice `X` (level `ℓ`) completes,
the player stands atop it, body filling the `(ℓ + 1, ℓ + 2)` rows. If the leave-band
flood — under any erasure whose cells are unbuilt in the post-completion state — walks a
column of `X`'s own footprint, that column is level-walk connected to the exterior in the
live state: the escape launches from atop the fresh slice. A wall that would enclose
`X`'s columns in this band reads shallower than `X`'s rank and must come strictly after
`X` — the discipline that supplies `hE`. -/
theorem peel_leave {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ σ' : State}
    {ℓ : ℤ} {X : Finset Pos} {E : Set Pos}
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ ℓ)
    (hXsub : ∀ q ∈ X, q ∈ schematic)
    (hσ' : σ'.built = σ.built ∪ X)
    (hE : ∀ q ∈ E, q ∉ σ'.built)
    (htouch : LeaveTouched Ext schematic (ℓ + 1) E X) :
    ∃ q ∈ X, Escape Ext σ' (ℓ + 1) q.col := by
  obtain ⟨c, hr, q, hqX, hqcol⟩ := htouch
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    intro r hr'
    rcases Finset.mem_union.mp hr' with h | h
    · exact hbuilt h
    · exact hXsub r h
  refine ⟨q, hqX, ?_⟩
  rw [hqcol]
  exact hr.escape (by omega) hbuilt' hE hext

/-! ## The return maneuver as a walk

The maneuver that replaces the teleport. The player moves column to column in cardinal
steps, level or descending; a descending side-step of any height is justified by the
scaffold fiat (sneak-place a floor, break it behind, descend through passable
scaffolds), so a step needs exactly the 2-high corridor at the *landing*. Exterior
columns are all air at every height (schematic-free), and travel out there is free —
`Walk.free` moves between exterior columns, descending. -/

@[simp] theorem Pos.up_col (p : Pos) : p.up.col = p.col := rfl

/-- One cardinal step moves the column by a direction. -/
theorem colAdj_side (p : Pos) {d : ℤ × ℤ} (hd : d ∈ dirs) : colAdj p.col (p.side d).col :=
  ⟨d, hd, rfl⟩

theorem colAdj.symm {c c' : ℤ × ℤ} (h : colAdj c c') : colAdj c' c := by
  obtain ⟨d, hd, rfl⟩ := h
  have hmem : d = (1, 0) ∨ d = (-1, 0) ∨ d = (0, 1) ∨ d = (0, -1) := by
    simpa [dirs] using hd
  rcases hmem with rfl | rfl | rfl | rfl
  · exact ⟨(-1, 0), by simp [dirs], by apply Prod.ext <;> simp⟩
  · exact ⟨(1, 0), by simp [dirs], by apply Prod.ext <;> simp⟩
  · exact ⟨(0, -1), by simp [dirs], by apply Prod.ext <;> simp⟩
  · exact ⟨(0, 1), by simp [dirs], by apply Prod.ext <;> simp⟩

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

/-- Walks never ascend. -/
theorem Walk.y_le {Ext : ℤ × ℤ → Prop} {σ : State} {p q : Pos}
    (h : Walk Ext σ p q) : q.y ≤ p.y := by
  induction h with
  | refl => exact le_refl _
  | step _ _ hy _ ih => omega
  | free _ _ _ hy ih => omega

theorem Walk.trans {Ext : ℤ × ℤ → Prop} {σ : State} {p q r : Pos}
    (h1 : Walk Ext σ p q) (h2 : Walk Ext σ q r) : Walk Ext σ p r := by
  induction h2 with
  | refl => exact h1
  | step _ hadj hy hopen ih => exact .step ih hadj hy hopen
  | free _ hq hr hy ih => exact .free ih hq hr hy

/-- An escape path, walked outward: from the path's endpoint the player reaches some
exterior column at the same height. -/
theorem Escape.walk_out {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ} {c : ℤ × ℤ}
    (h : Escape Ext σ y c) :
    ∃ c₀, Ext c₀ ∧ Walk Ext σ (colPos c y) (colPos c₀ y) := by
  induction h with
  | ext hc _ => exact ⟨_, hc, .refl⟩
  | step h hadj _ ih =>
    obtain ⟨c₀, hc₀, hw⟩ := ih
    exact ⟨c₀, hc₀,
      Walk.trans (Walk.step (r := colPos _ y) .refl hadj.symm (le_refl _) h.openCol) hw⟩

/-- An escape path, walked inward: from any exterior column at or above the path's
height, the player descends outside and walks the path in to its endpoint. -/
theorem Escape.walk_in {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ} {c : ℤ × ℤ}
    (h : Escape Ext σ y c) {p : Pos} (hp : Ext p.col) (hy : y ≤ p.y) :
    Walk Ext σ p (colPos c y) := by
  induction h with
  | ext hc _ => exact .free .refl hp hc hy
  | step _ hadj hopen ih => exact .step ih hadj (le_refl _) hopen

/-! ## Walking atop a completed slice -/

/-- Same-level cardinal adjacency within a slice. -/
def sliceAdj (S : Finset Pos) (a b : Pos) : Prop :=
  b ∈ S ∧ ∃ d ∈ dirs, b = a.side d

/-- The slice is 4-connected — Java slices are connected components, recorded here as a
hypothesis where needed. -/
def SliceConn (S : Finset Pos) : Prop :=
  ∀ a ∈ S, ∀ b ∈ S, Relation.ReflTransGen (sliceAdj S) a b

theorem sliceAdj_mem {S : Finset Pos} {a b : Pos}
    (h : Relation.ReflTransGen (sliceAdj S) a b) (ha : a ∈ S) : b ∈ S := by
  induction h with
  | refl => exact ha
  | tail _ hstep _ => exact hstep.1

/-- A connected path within a level-`ℓ` slice lifts to a walk one above it, through the
open rows the completed slice guarantees. -/
theorem walk_atop {Ext : ℤ × ℤ → Prop} {σ : State} {S : Finset Pos} {ℓ : ℤ}
    (hopen : ∀ q ∈ S, openCol σ (ℓ + 1) q.col) (hlev : ∀ q ∈ S, q.y = ℓ)
    {a b : Pos} (ha : a ∈ S) (hab : Relation.ReflTransGen (sliceAdj S) a b) :
    Walk Ext σ a.up b.up := by
  induction hab with
  | refl => exact .refl
  | @tail m mc h hstep ih =>
    obtain ⟨hc, d, hd, rfl⟩ := hstep
    have hm : m ∈ S := sliceAdj_mem h ha
    refine .step ih ?_ ?_ ?_
    · rw [Pos.up_col, Pos.up_col]
      exact colAdj_side m hd
    · simp only [Pos.up_y, Pos.side_y]
      omega
    · rw [Pos.up_col]
      rw [show (m.side d).up.y = ℓ + 1 by rw [Pos.up_y, Pos.side_y, hlev m hm]]
      exact hopen _ hc

/-! ## The return maneuver exists -/

/-- Erased cells stay unbuilt when the slice of the round itself is placed: an erased
cell belongs to a strictly shallower slice, which is a *different* slice (a slice's peel
is unique) and hence disjoint from the placed one. -/
theorem erased_unbuilt_after {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {X : Finset Pos} {p : ℕ} {σ σ' : State}
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices) (hXs : X ∈ slices)
    (hp : HasPeel Ext schematic slices y X p)
    (hσ' : σ'.built = σ.built ∪ X)
    (hlow : ∀ q ∈ erasedUpTo Ext schematic slices y p, q ∉ σ.built) :
    ∀ q ∈ erasedUpTo Ext schematic slices y p, q ∉ σ'.built := by
  intro q hq
  rw [hσ', Finset.mem_union]
  rintro (hb | hb)
  · exact hlow q hq hb
  · obtain ⟨S', hS', hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
    by_cases hSS : S' = X
    · subst hSS
      exact hp.2 p' hp' hpeel'.1
    · have hd : Disjoint S' X :=
        hdisj.forall hS' hXs hSS
      exact Finset.disjoint_left.mp hd hqS' hb

/-- **The return maneuver is always executable.** The player lands atop the
just-completed slice `X`, walks its open top (`openCol_above_completed` + connectivity)
to a column of `X` that the leave-band flood walks (`LeaveTouched` — `X`'s escape-plane
rank, whose shallower walls are all unbuilt by the peel discipline supplying `hE`),
walks that path out to the exterior at `ℓ + 1`, descends freely outside, and walks the
target's escape path in at any height at or below the landing feet. Every corridor is
proven open in the post-completion state — same-height re-entry needs no adjacency. -/
theorem return_maneuver {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ σ' : State} {ℓ : ℤ} {X : Finset Pos} {E : Set Pos}
    {b : Pos} {e : ℤ} {cT : ℤ × ℤ}
    (hGS : GateSound schematic σ)
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ ℓ)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ)
    (hXun : ∀ q ∈ X, q ∉ σ.built)
    (hconn : SliceConn X)
    (hσ' : σ'.built = σ.built ∪ X)
    (hb : b ∈ X)
    (hE : ∀ q ∈ E, q ∉ σ'.built)
    (htouch : LeaveTouched Ext schematic (ℓ + 1) E X)
    (hT : Escape Ext σ' e cT) (he : e ≤ ℓ + 1) :
    Walk Ext σ' b.up (colPos cT e) := by
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    intro r hr'
    rcases Finset.mem_union.mp hr' with h | h
    · exact hbuilt h
    · exact hXsub r h
  obtain ⟨c, hr, q, hqX, hqcol⟩ := htouch
  have hesc : Escape Ext σ' (ℓ + 1) c := hr.escape (by omega) hbuilt' hE hext
  have htop : ∀ r ∈ X, openCol σ' (ℓ + 1) r.col := by
    intro r hrX
    have h := openCol_above_completed hGS hσ' (hXsub r hrX)
      (by rw [hXlev r hrX]; exact h0) (hXun r hrX)
      (fun s hsX => by rw [hXlev s hsX, hXlev r hrX])
    rwa [hXlev r hrX] at h
  have hwalkTop : Walk Ext σ' b.up q.up :=
    walk_atop htop hXlev hb (hconn b hb q hqX)
  have hqup : q.up = colPos c (ℓ + 1) := by
    rw [← hqcol]
    ext <;> simp [Pos.up, hXlev q hqX]
  obtain ⟨c₀, hc₀, hout⟩ := hesc.walk_out
  have hin : Walk Ext σ' (colPos c₀ (ℓ + 1)) (colPos cT e) :=
    hT.walk_in (by rw [col_colPos]; exact hc₀) (by rw [colPos_y]; exact he)
  exact ((hqup ▸ hwalkTop).trans hout).trans hin

/-! ## The escape-plane rank, and band ordering in slice form -/

theorem LeaveTouched.mono {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    {E E' : Set Pos} (hE : E ⊆ E') {X : Finset Pos}
    (h : LeaveTouched Ext schematic y E X) : LeaveTouched Ext schematic y E' X := by
  obtain ⟨c, hr, hq⟩ := h
  exact ⟨c, hr.mono hE, hq⟩

/-- Slice `X` (at level `y - 1`) carries escape-plane rank `d` in band `y`: round `d` is
the first whose flood walks one of `X`'s own columns — the Java's `atBaseline` stamping,
the flood running extra rounds past band exhaustion if needed. -/
def HasLeaveRank (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices : List (Finset Pos)) (y : ℤ) (X : Finset Pos) (d : ℕ) : Prop :=
  LeaveTouched Ext schematic y (erasedUpTo Ext schematic slices y d) X ∧
    ∀ k < d, ¬ LeaveTouched Ext schematic y (erasedUpTo Ext schematic slices y k) X

/-- A slice whose columns the flood walks in some round has an escape-plane rank: its
first such round. -/
theorem exists_hasLeaveRank {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {X : Finset Pos} {k : ℕ}
    (h : LeaveTouched Ext schematic y (erasedUpTo Ext schematic slices y k) X) :
    ∃ d ≤ k, HasLeaveRank Ext schematic slices y X d := by
  classical
  have hex : ∃ n, LeaveTouched Ext schematic y (erasedUpTo Ext schematic slices y n) X :=
    ⟨k, h⟩
  exact ⟨Nat.find hex, Nat.find_le h, Nat.find_spec hex, fun j hj => Nat.find_min hex hj⟩

/-- **Band ordering, leaving form.** If every band slice of strictly lower peel is still
unbuilt after `X` completes, the flood path of `X`'s own escape rank is open in the live
state: the player atop the fresh slice reaches the exterior at `(ℓ + 1, ℓ + 2)`. The
flood is guaranteed to find the path because the rank *is* the flood — the derivation of
round `d` is the walk. -/
theorem leave_access {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {σ σ' : State} {ℓ : ℤ} {X : Finset Pos} {d : ℕ}
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (h0 : 0 ≤ ℓ)
    (hXsub : ∀ q ∈ X, q ∈ schematic)
    (hσ' : σ'.built = σ.built ∪ X)
    (hd : HasLeaveRank Ext schematic slices (ℓ + 1) X d)
    (hlow : ∀ S' ∈ slices, ∀ p' < d, HasPeel Ext schematic slices (ℓ + 1) S' p' →
      ∀ q ∈ S', q ∉ σ'.built) :
    ∃ q ∈ X, Escape Ext σ' (ℓ + 1) q.col := by
  refine peel_leave hbuilt hext h0 hXsub hσ' ?_ hd.1
  intro q hq
  obtain ⟨S', hS', hqS', p', hp', hpeel⟩ := mem_erasedUpTo_iff.mp hq
  exact hlow S' hS' p' hp' hpeel q hqS'

/-! ## The peel ledger as a state invariant -/

/-- Band `y` ranks slice `W` at depth `r`: by first contact (`W`'s cells in the band's
two rows — its reach membership at its own level, or the rank-only membership of a slice
one above the band's feet row) or as the band's escape plane (`W` one below). A slice's
ranks are assigned by the static flood and never change. -/
def RankedAt (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (slices : List (Finset Pos))
    (y : ℤ) (W : Finset Pos) (r : ℕ) : Prop :=
  HasPeel Ext schematic slices y W r ∨ HasLeaveRank Ext schematic slices y W r

/-- Slice `U` *charges* band `y` at depth `d` — the Java ledger's outstanding entries:
its reach band (its own level) and its leave band (one above). Its membership one band
further down is rank-only and never charges: no work on `U` ever puts the player's body
in that plane. -/
def Charges (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (slices : List (Finset Pos))
    (y : ℤ) (U : Finset Pos) (d : ℕ) : Prop :=
  ((∀ q ∈ U, q.y = y) ∧ HasPeel Ext schematic slices y U d) ∨
    ((∀ q ∈ U, q.y = y - 1) ∧ HasLeaveRank Ext schematic slices y U d)

/-- The peel half of serviceability: in every band that ranks `T`, no *other* pending
slice charges deeper — `p ≥ releasedFloor` in every ledger `T` belongs to. -/
def PeelEligible (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (T : Finset Pos) : Prop :=
  ∀ y r, RankedAt Ext schematic slices y T r →
    ∀ U ∈ remaining, U ≠ T → ∀ d, Charges Ext schematic slices y U d → d ≤ r

/-- Slices are placed whole: every slice is fully pending or fully built. -/
def Atomic (slices remaining : List (Finset Pos)) (σ : State) : Prop :=
  (∀ S ∈ remaining, ∀ q ∈ S, q ∉ σ.built) ∧
    (∀ S ∈ slices, S ∈ remaining ∨ ∀ q ∈ S, q ∈ σ.built)

/-- **The peel invariant** — order-free and state-level: nothing was ever built over a
deeper outstanding charge. For every built slice `W`, every band ranking `W`, and every
pending charge in that band, the charge sits at or above `W`'s rank. -/
def PeelSound (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State) : Prop :=
  ∀ W ∈ slices, (∀ q ∈ W, q ∈ σ.built) →
    ∀ y r, RankedAt Ext schematic slices y W r →
      ∀ U ∈ remaining, ∀ d, Charges Ext schematic slices y U d → d ≤ r

/-- **The invariant is maintained**: servicing any peel-eligible slice preserves it. The
newly built slice satisfies the bound by its own eligibility; the rest were already
sound, and the pending set only shrinks. -/
theorem PeelSound.service {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State} {T : Finset Pos}
    (hPS : PeelSound Ext schematic slices remaining σ)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hTs : T ∈ slices)
    (helig : PeelEligible Ext schematic slices remaining T)
    (hσ' : σ'.built = σ.built ∪ T)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hTnot : T ∉ remaining') :
    PeelSound Ext schematic slices remaining' σ' := by
  intro W hWs hWb y r hrank U hU d hcharge
  by_cases hWT : W = T
  · subst hWT
    exact helig y r hrank U (hsub U hU) (fun h => hTnot (h ▸ hU)) d hcharge
  · have hWbσ : ∀ q ∈ W, q ∈ σ.built := by
      intro q hq
      have hb := hWb q hq
      rw [hσ', Finset.mem_union] at hb
      rcases hb with h | h
      · exact h
      · exact absurd h (Finset.disjoint_left.mp (hdisj.forall hWs hTs hWT) hq)
    exact hPS W hWs hWbσ y r hrank U (hsub U hU) d hcharge

/-- **The invariant delivers every entry**: for a pending slice `T` with reach rank `d`,
everything the flood erased before round `d` is still unbuilt — `peel_enter`'s
discipline hypothesis. A built cell in the erased set would sit in a fully built slice
of strictly lower peel, ranked in `T`'s reach band against `T`'s own pending charge. -/
theorem PeelSound.reach {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {y : ℤ} {d : ℕ}
    (hPS : PeelSound Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = y)
    (hpT : HasPeel Ext schematic slices y T d) :
    ∀ q ∈ erasedUpTo Ext schematic slices y d, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rcases hatomic.2 S' hS's with hrem | hfull
  · exact hatomic.1 S' hrem q hqS' hb
  · exact absurd
      (hPS S' hS's hfull y p' (Or.inl hpeel') T hTr d (Or.inl ⟨hTlev, hpT⟩)) (by omega)

/-- **The invariant delivers every leave**: at the instant the pending slice `X`
completes, everything the flood erased before `X`'s escape rank is still unbuilt —
`peel_leave`'s discipline hypothesis. A built wall of strictly lower peel in `X`'s leave
band would have been built against `X`'s own pending leave charge; and no erased cell is
`X`'s (the band's slices live two rows above `X`'s level). -/
theorem PeelSound.leave {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ σ' : State} {X : Finset Pos} {ℓ : ℤ}
    {dX : ℕ}
    (hPS : PeelSound Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (hXlev : ∀ q ∈ X, q.y = ℓ)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hσ' : σ'.built = σ.built ∪ X) :
    ∀ q ∈ erasedUpTo Ext schematic slices (ℓ + 1) dX, q ∉ σ'.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  rw [hσ', Finset.mem_union] at hb
  rcases hb with hb | hb
  · rcases hatomic.2 S' hS's with hrem | hfull
    · exact hatomic.1 S' hrem q hqS' hb
    · refine absurd (hPS S' hS's hfull (ℓ + 1) p' (Or.inl hpeel') X hXr dX
        (Or.inr ⟨?_, hdX⟩)) (by omega)
      intro r hr
      have := hXlev r hr
      omega
  · have hSX : S' ≠ X := by
      rintro rfl
      obtain ⟨⟨c, c', -, -, s, hsX, -, hsy⟩, -⟩ := hpeel'
      have := hXlev s hsX
      omega
    exact Finset.disjoint_left.mp (hdisj.forall hS's hXs hSX) hqS' hb

/-- **The scheduler's step, end to end.** In a peel-sound atomic state, service any
peel-eligible slice `X`: at the instant it completes, for every still-pending slice `T`
whose level is at or below the landing feet, the player walks from atop `X` to a contact
cell of `T` — out along `X`'s escape rank (its shallower walls unbuilt by pre-service
soundness), down and around the exterior, in along `T`'s reach rank (its shallower
band-mates unbuilt by the preserved invariant). Every discipline hypothesis of the
maneuver is discharged by `PeelSound` itself. -/
theorem peel_return {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {σ σ' : State}
    {X T : Finset Pos} {ℓ yT : ℤ} {dX dT : ℕ} {b : Pos}
    (hGS : GateSound schematic σ) (hGS' : GateSound schematic σ')
    (hbuilt : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hdisj : List.Pairwise (fun A B => Disjoint A B) slices)
    (hrs : ∀ S ∈ remaining, S ∈ slices)
    (hPS : PeelSound Ext schematic slices remaining σ)
    (hatomic : Atomic slices remaining σ)
    (hXs : X ∈ slices) (hXr : X ∈ remaining)
    (helig : PeelEligible Ext schematic slices remaining X)
    (hXsub : ∀ q ∈ X, q ∈ schematic) (hXlev : ∀ q ∈ X, q.y = ℓ) (h0 : 0 ≤ ℓ)
    (hconn : SliceConn X) (hb : b ∈ X)
    (hσ' : σ'.built = σ.built ∪ X)
    (hdX : HasLeaveRank Ext schematic slices (ℓ + 1) X dX)
    (hsub : ∀ U ∈ remaining', U ∈ remaining) (hXnot : X ∉ remaining')
    (hcov : ∀ S ∈ remaining, S = X ∨ S ∈ remaining')
    (hTr : T ∈ remaining')
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = yT) (h0T : 0 ≤ yT)
    (hpT : HasPeel Ext schematic slices yT T dT)
    (he : yT ≤ ℓ + 1) :
    ∃ q ∈ T, Walk Ext σ' b.up (colPos q.col yT) := by
  have hXun : ∀ q ∈ X, q ∉ σ.built := hatomic.1 X hXr
  have hPS' : PeelSound Ext schematic slices remaining' σ' :=
    hPS.service hdisj hXs helig hσ' hsub hXnot
  have hatomic' : Atomic slices remaining' σ' := by
    constructor
    · intro U hU q hq
      have hUX : U ≠ X := fun h => hXnot (h ▸ hU)
      rw [hσ', Finset.mem_union]
      rintro (hbq | hbq)
      · exact hatomic.1 U (hsub U hU) q hq hbq
      · exact Finset.disjoint_left.mp (hdisj.forall (hrs U (hsub U hU)) hXs hUX) hq hbq
    · intro S hSs
      rcases hatomic.2 S hSs with hrem | hfull
      · rcases hcov S hrem with rfl | h
        · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_right _ hq
        · exact Or.inl h
      · exact Or.inr fun q hq => by rw [hσ']; exact Finset.mem_union_left _ (hfull q hq)
  have hTun' : ∀ q ∈ T, q ∉ σ'.built := hatomic'.1 T hTr
  have hbuilt' : σ'.built ⊆ schematic := by
    rw [hσ']
    intro r hr
    rcases Finset.mem_union.mp hr with h | h
    · exact hbuilt h
    · exact hXsub r h
  have hlowT := hPS'.reach hatomic' hTr hTlev hpT
  obtain ⟨qT, hqT, hescT⟩ := peel_enter hGS' hbuilt' hext h0T hTsub hTlev hTun' hpT hlowT
  have hE := hPS.leave hatomic hdisj hXs hXr hXlev hdX hσ'
  exact ⟨qT, hqT, return_maneuver hGS hbuilt hext h0 hXsub hXlev hXun hconn hσ' hb
    hE hdX.1 hescT he⟩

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

/-- Forget the justifications. -/
theorem WalkRun.toRun {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ σ' : State} {es : List Event} (h : WalkRun Ext schematic I σ es σ') :
    Run schematic I σ es σ' := by
  induction h with
  | nil h => exact .nil h
  | cons h hstep _ _ ih => exact .cons h hstep ih

theorem WalkRun.append {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ σ' σ'' : State} {l₁ l₂ : List Event} (h₁ : WalkRun Ext schematic I σ l₁ σ') :
    WalkRun Ext schematic I σ' l₂ σ'' → WalkRun Ext schematic I σ (l₁ ++ l₂) σ'' := by
  induction h₁ with
  | nil _ => exact fun h₂ => h₂
  | cons h hs hj _ ih => exact fun h₂ => .cons h hs hj (ih h₂)

theorem WalkRun.last_inv {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ σ' : State} {l : List Event} (h : WalkRun Ext schematic I σ l σ') : I σ' := by
  induction h with
  | nil h => exact h
  | cons _ _ _ _ ih => exact ih

/-- A teleport-free run is trivially walk-justified. -/
theorem WalkRun.of_run_no_teleport {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {I : State → Prop} {σ σ' : State} {es : List Event}
    (hr : Run schematic I σ es σ') :
    (∀ t, Event.teleport t ∉ es) → WalkRun Ext schematic I σ es σ' := by
  induction hr with
  | nil h => exact fun _ => .nil h
  | @cons σ₀ σ₁ σ₂ e es' h hstep _ ih =>
    intro hnone
    refine .cons h hstep ?_ (ih fun t ht => hnone t (List.mem_cons_of_mem _ ht))
    cases e with
    | teleport t => exact absurd List.mem_cons_self (hnone t)
    | scaffold => trivial
    | place S b => trivial

/-- Lift a run whose head is its only teleport, given a walk justifying it. -/
theorem WalkRun.of_head_walk {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {I : State → Prop} {σ σ'' : State} {t : Pos} {es : List Event}
    (hr : Run schematic I σ (.teleport t :: es) σ'')
    (hw : Walk Ext σ σ.feet t)
    (hnone : ∀ t', Event.teleport t' ∉ es) :
    WalkRun Ext schematic I σ (.teleport t :: es) σ'' := by
  cases hr with
  | cons h hstep hrest => exact .cons h hstep hw (WalkRun.of_run_no_teleport hrest hnone)

/-- **Every fitting shape is executable behind a walk**: `ShapeFits.execute` with its
entry teleport justified by a walk to the support top. The scaffold jumps and the
placement move the feet by their own physics; the only travel is the walk. -/
theorem ShapeFits.executeWalk {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {S : Finset Pos} {b : Pos} {sh : Shape} {L : ℤ} (hfit : ShapeFits schematic σ b sh)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hS : S ⊆ schematic) (hb : b ∈ S) (hbL : b.y = L)
    (hlevel : ∀ p ∈ S, p.y = L)
    (hair : ∀ p ∈ S, ¬ σ.solid p)
    (hgates : ∀ p ∈ S, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hI : Inv schematic σ)
    (hdesc : (sh.support b).y < σ.feet.y)
    (hwalk : Walk Ext σ σ.feet ((sh.support b).up)) :
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = σ.built ∪ S ∧ σ'.feet = b.up ∧
      σ.scaf ⊆ σ'.scaf ∧
      (∀ p ∈ σ'.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ L)) := by
  obtain ⟨es, σ', hrun, h1, h2, h3, h4, es₀, hes, hnone⟩ :=
    hfit.execute habove hS hb hbL hlevel hair hgates hcgate hI hdesc
  subst hes
  exact ⟨_, σ', WalkRun.of_head_walk hrun hwalk hnone, h1, h2, h3, h4⟩

end PlusTeleport
