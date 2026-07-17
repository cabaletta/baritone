import Mathlib

/-!
# The plus-proximity model with a teleporting return

This file machine-checks the *proximity half* of the builder's slice model, with the peel
lock deliberately removed and the return maneuver idealized as a teleport. The constraint
under study is the plus shape and nothing else — "a slice depends on all lower slices" is
NOT assumed anywhere in the invariants:

* **World**: integer grid, everything below `y = 0` is solid ground, the schematic is a
  finite set of cells at `y ≥ 0`. A *slice* is a nonempty same-level set of schematic
  blocks closed under same-level cardinal adjacency.
* **The constraint** (`Step`): every placed cell — schematic block or scaffold — requires
  every schematic cell in its own plus-shaped gate box (`gateBox`, Rule G-1) to be already
  built. For a slice this is slice eligibility; for a scaffold it is the Java `addScaffold`
  gate. The other physics: teleports go only to the same height or lower (the idealized
  descent-only return), scaffolds are jump-placed at the feet with two cells of headroom
  and never in a schematic cell, slices are placed atomically from a jump or side stance.
* **Order-free invariants**: `skyBox` and `gateBox` are transposes (`gateBox_of_skyBox`),
  so ANY gate-respecting run keeps the two-high plus box above every unplaced block clear
  (`Inv.openSky`), and any cell whose gate box still holds an unbuilt schematic block is
  air (`air_of_unbuilt_gate`) — the freshness of a just-unlocked slice's contact cells.
* **Shapes** (`Shape`, `ShapeFits`): the five contact shapes of the Java planner —
  `direct`/`lateral` (`Planner.touchesSlice`) and `gap`/`diag1`/`diag2`
  (`Planner.diagonalPillar`) — as data, with the uniform reading: the player enters a
  shape by teleporting onto its support (`Shape.support`), so the entry height is always
  `support.y + 1`, and the pillar (`Shape.cells`) is jump-placed feet-by-feet from there.
* **The scheduling invariant** (`SchedInv.deliv`): every slice whose gates are complete
  is either *reachable* — a clean shape whose support top is at or below the player's
  feet, "the player never stands below unlocked work" stated scaffolding-wise — or
  *waiting* on a pillar blocker (`Waiting`, the Java's `dependSliceOnScaffold`),
  suspended from any altitude claim. `SchedInv.service` proves this is preserved by
  servicing ANY slice whose landing (its level + 1) keeps every other reachable slice
  reachable — the preemption inequality, i.e. the Java's preventive maxY guard — with no
  build order assumed:
  - previously-reachable slices keep a clean shape by *promotion* (`Reach.mono`): the
    only thing that can occupy a pillar cell is a scaffold, jump-placed at the very
    height it raises the entry to;
  - previously-waiting slices are promoted, woken, or still waiting (`waiting_evolve`):
    the *dirt bound* (`dirt_bound` — a blocker never lies below its shape's support,
    because everything one level under the support's plus is in the support's own gate
    box) puts a woken slice's entry at or below the very feet that cleared its blocker;
  - freshly-unlocked slices get a shape onto their just-completed last gate
    (`shape_fresh`), whose cells are provably air (`air_of_unbuilt_gate` — any occupier
    would have been gated on that very slice), entering level with the landing — or they
    are visibly waiting.
* **Completion** (`buildable`): some legal gate-respecting run builds any seeded
  schematic (witnessed by the level-monotone schedule, used only as an existence
  witness; `SchedInv.service` is what holds for every schedule in the class).

The strategy is a black box and nothing is left open: `SchedInv.service` is quantified
over every conforming choice, `SchedInv.progress` proves — unconditionally — that a
conforming choice always exists (the maximal-level reachable slice: clean by
reachability, preemption-valid because a shape's support never rises above its own
slice's level, and the reachable set is never empty since a minimal-level slice cannot
wait), and `SchedInv.complete` chains them: **any strategy drawn from the conforming set
finishes any seeded schematic**. The wait chains that suspension creates cannot cycle
(`no_wait_cycle` — the bipartite level argument), and no ascent primitive is ever
needed: the dirt bound puts every wake-up at or below the feet.
-/

namespace PlusTeleport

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

/-- Every cardinal direction has a cardinal inverse. -/
theorem dirs_neg {d : ℤ × ℤ} (hd : d ∈ dirs) :
    ∃ d' ∈ dirs, ∀ r : Pos, (r.side d).side d' = r := by
  have hmem : d = (1, 0) ∨ d = (-1, 0) ∨ d = (0, 1) ∨ d = (0, -1) := by
    simpa [dirs] using hd
  rcases hmem with rfl | rfl | rfl | rfl
  · exact ⟨(-1, 0), by simp [dirs], fun r => by ext <;> simp [Pos.side]⟩
  · exact ⟨(1, 0), by simp [dirs], fun r => by ext <;> simp [Pos.side]⟩
  · exact ⟨(0, -1), by simp [dirs], fun r => by ext <;> simp [Pos.side]⟩
  · exact ⟨(0, 1), by simp [dirs], fun r => by ext <;> simp [Pos.side]⟩

/-- `c` is a column of the plus shape centred on `b`: `b`'s own column or a cardinal side. -/
def inPlus (b c : Pos) : Prop := c = b ∨ ∃ d ∈ dirs, c = b.side d

/-- The open-sky box of a block: the two cells above every column of its plus. This is the
airspace a stance placing the block (or leaving it) can occupy, so it must stay clear until
the block is placed. -/
def skyBox (b q : Pos) : Prop := ∃ c, inPlus b c ∧ (q = c.up ∨ q = c.up.up)

/-- The gate box of a block: the two cells below every column of its plus — the plus-shaped
proximity dependency footprint (Rule G-1). -/
def gateBox (b q : Pos) : Prop := ∃ c, inPlus b c ∧ (q = c.down ∨ q = c.down.down)

theorem inPlus_y {b c : Pos} (h : inPlus b c) : c.y = b.y := by
  rcases h with rfl | ⟨d, _, rfl⟩ <;> simp

theorem skyBox_y {b q : Pos} (h : skyBox b q) : q.y = b.y + 1 ∨ q.y = b.y + 2 := by
  obtain ⟨c, hc, rfl | rfl⟩ := h <;> have hy := inPlus_y hc <;> simp <;> omega

theorem gateBox_y {b q : Pos} (h : gateBox b q) : q.y = b.y - 1 ∨ q.y = b.y - 2 := by
  obtain ⟨c, hc, rfl | rfl⟩ := h <;> have hy := inPlus_y hc <;> simp <;> omega

/-- Dependencies point strictly downward: the minimum-level unplaced slice never waits on an
unplaced slice, which is the forward-progress argument in one line. -/
theorem gateBox_strictly_below {b q : Pos} (h : gateBox b q) : q.y < b.y := by
  have := gateBox_y h; omega

theorem skyBox_up (b : Pos) : skyBox b b.up := ⟨b, Or.inl rfl, Or.inl rfl⟩

theorem skyBox_upUp (b : Pos) : skyBox b b.up.up := ⟨b, Or.inl rfl, Or.inr rfl⟩

theorem skyBox_side_up {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) : skyBox b (b.side d).up :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩

theorem skyBox_side_upUp {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) : skyBox b (b.side d).up.up :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inr rfl⟩

theorem gateBox_down (b : Pos) : gateBox b b.down := ⟨b, Or.inl rfl, Or.inl rfl⟩

theorem gateBox_downDown (b : Pos) : gateBox b b.down.down := ⟨b, Or.inl rfl, Or.inr rfl⟩

theorem gateBox_side_down {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) :
    gateBox b (b.side d).down :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩

theorem gateBox_side_downDown {d : ℤ × ℤ} (b : Pos) (hd : d ∈ dirs) :
    gateBox b (b.side d).down.down :=
  ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inr rfl⟩

/-- **The transposition.** The sky box and the gate box are the same relation read in the
two directions: `p` sits in the sky box of `q` exactly when `q` sits in the gate box of
`p`. This is the whole reason the plus constraint keeps the sky open in any build order. -/
theorem gateBox_of_skyBox {b p : Pos} (h : skyBox b p) : gateBox p b := by
  obtain ⟨c, hc, rfl | rfl⟩ := h
  · rcases hc with hcb | ⟨d, hd, rfl⟩
    · rw [hcb]
      exact ⟨b.up, Or.inl rfl, Or.inl (by simp)⟩
    · obtain ⟨d', hd', hcanc⟩ := dirs_neg hd
      refine ⟨((b.side d).up).side d', Or.inr ⟨d', hd', rfl⟩, Or.inl ?_⟩
      have h1 : ((b.side d).up).side d' = b.up := hcanc b.up
      rw [h1, Pos.up_down]
  · rcases hc with hcb | ⟨d, hd, rfl⟩
    · rw [hcb]
      exact ⟨b.up.up, Or.inl rfl, Or.inr (by simp)⟩
    · obtain ⟨d', hd', hcanc⟩ := dirs_neg hd
      refine ⟨((b.side d).up.up).side d', Or.inr ⟨d', hd', rfl⟩, Or.inr ?_⟩
      have h1 : ((b.side d).up.up).side d' = b.up.up := hcanc b.up.up
      rw [h1]
      simp

/-! ## The world state and the physics steps -/

/-- World state: placed schematic blocks, placed scaffold blocks, and the player's feet cell. -/
structure State where
  built : Finset Pos
  scaf : Finset Pos
  feet : Pos

/-- A cell is solid if it is ground, a placed schematic block, or a placed scaffold. -/
abbrev State.solid (σ : State) (p : Pos) : Prop := p.y < 0 ∨ p ∈ σ.built ∨ p ∈ σ.scaf

theorem State.solid_mono {σ σ' : State} (hb : σ.built ⊆ σ'.built) (hs : σ.scaf ⊆ σ'.scaf)
    {p : Pos} (h : σ.solid p) : σ'.solid p := by
  rcases h with h | h | h
  · exact Or.inl h
  · exact Or.inr (Or.inl (hb h))
  · exact Or.inr (Or.inr (hs h))

inductive Event where
  | teleport (target : Pos)
  | scaffold
  | scaffoldSide (c : Pos)
  | unscaffold (c : Pos)
  | place (S : Finset Pos) (b : Pos)

/-- The physics plus THE constraint. A teleport may only go to the same height or lower
(the idealized descent-only return maneuver). A scaffold is jump-placed at the player's
own feet: solid support below, two cells of headroom for the jump, never a schematic
cell, and — the plus constraint, the Java `addScaffold` gate — every schematic cell in
its own gate box already built. A scaffold may also be side-placed into a free cell
beside a solid the player stands atop, feet unmoved — the level-entry mechanism that
turns any pending block into a jump place — under the same `addScaffold` gate. A slice
is placed atomically from a jump stance (feet at a block of the slice) or a side stance
(feet one above a cardinal neighbour of a block), with every schematic cell in every
block's gate box already built — slice eligibility. A scaffold may be broken again at
any time — climbing scaffolds are transient, unwanted, and removed behind the player;
only side-placed scaffold Works are meant to persist as stances.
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

/-- A run whose every state (including the endpoints) satisfies the invariant `I`. -/
inductive Run (schematic : Finset Pos) (I : State → Prop) : State → List Event → State → Prop
  | nil {σ : State} (h : I σ) : Run schematic I σ [] σ
  | cons {σ σ' σ'' : State} {e : Event} {es : List Event} (h : I σ)
      (hstep : Step schematic σ e σ') (hrest : Run schematic I σ' es σ'') :
      Run schematic I σ (e :: es) σ''

theorem Run.append {schematic : Finset Pos} {I : State → Prop} {σ σ' σ'' : State}
    {l₁ l₂ : List Event} (h₁ : Run schematic I σ l₁ σ') :
    Run schematic I σ' l₂ σ'' → Run schematic I σ (l₁ ++ l₂) σ'' := by
  induction h₁ with
  | nil _ => exact fun h₂ => h₂
  | cons h hs _ ih => exact fun h₂ => .cons h hs (ih h₂)

theorem Run.last_inv {schematic : Finset Pos} {I : State → Prop} {σ σ' : State}
    {l : List Event} (h : Run schematic I σ l σ') : I σ' := by
  induction h with
  | nil h => exact h
  | cons _ _ _ ih => exact ih

theorem Run.weaken {schematic : Finset Pos} {I J : State → Prop} {σ σ' : State}
    {l : List Event} (h : ∀ τ, I τ → J τ) :
    Run schematic I σ l σ' → Run schematic J σ l σ' := by
  intro hr
  induction hr with
  | nil h' => exact .nil (h _ h')
  | cons h' hs _ ih => exact .cons (h _ h') hs ih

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

/-- **Any gate-respecting step preserves the invariant** — no ordering assumption. The new
cell is sound by its own step precondition; old cells only see `built` grow. -/
theorem Inv.step {schematic : Finset Pos} {σ σ' : State} {e : Event}
    (hI : Inv schematic σ) (hs : Step schematic σ e σ') : Inv schematic σ' := by
  cases hs with
  | teleport hdesc hcell hhead hstand =>
    exact ⟨fun s hs q hq hgq => hI.gateSound s hs q hq hgq, fun p hp => hI.scafFree p hp⟩
  | scaffold hcell hschem hstand hhead1 hhead2 hgate =>
    constructor
    · intro s hs q hq hgq
      rcases hs with h | h
      · exact hI.gateSound s (Or.inl h) q hq hgq
      · rcases Finset.mem_insert.mp h with rfl | h
        · exact hgate q hq hgq
        · exact hI.gateSound s (Or.inr h) q hq hgq
    · intro p hp
      rcases Finset.mem_insert.mp hp with rfl | hp
      · exact hschem
      · exact hI.scafFree p hp
  | scaffoldSide hd hstance hstand hcell hschem hgate =>
    constructor
    · intro s hs q hq hgq
      rcases hs with h | h
      · exact hI.gateSound s (Or.inl h) q hq hgq
      · rcases Finset.mem_insert.mp h with rfl | h
        · exact hgate q hq hgq
        · exact hI.gateSound s (Or.inr h) q hq hgq
    · intro p hp
      rcases Finset.mem_insert.mp hp with rfl | hp
      · exact hschem
      · exact hI.scafFree p hp
  | unscaffold hc =>
    constructor
    · intro s hs q hq hgq
      rcases hs with h | h
      · exact hI.gateSound s (Or.inl h) q hq hgq
      · exact hI.gateSound s (Or.inr (Finset.mem_of_mem_erase h)) q hq hgq
    · intro p hp
      exact hI.scafFree p (Finset.mem_of_mem_erase hp)
  | place hS hb hlevel hair hstance hstand hhead hgate =>
    constructor
    · intro s hs q hq hgq
      rcases hs with h | h
      · rcases Finset.mem_union.mp h with h | h
        · exact Finset.mem_union_left _ (hI.gateSound s (Or.inl h) q hq hgq)
        · exact Finset.mem_union_left _ (hgate s h q hq hgq)
      · exact Finset.mem_union_left _ (hI.gateSound s (Or.inr h) q hq hgq)
    · exact fun p hp => hI.scafFree p hp

/-- **The open-sky invariant is a consequence of the plus constraint, in any order.** A
solid cell in the sky box of an unplaced block would — by the transposition — have had
that block in its own gate box when it was placed, hence built. One line, no levels. -/
theorem Inv.openSky {schematic : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ) :
    OpenSky schematic σ := by
  intro q hq hqb p hp
  rintro (h | h | h)
  · have h1 := skyBox_y hp
    have h2 := habove q hq
    omega
  · exact hqb (hI.gateSound p (Or.inl h) q hq (gateBox_of_skyBox hp))
  · exact hqb (hI.gateSound p (Or.inr h) q hq (gateBox_of_skyBox hp))

/-- **Freshness.** Any cell whose gate box still holds an unbuilt schematic block is air:
an occupier would have been gated on that block. This is why the contact cells of a
freshly unlocked slice — all of which have the just-completed gate in their own gate
boxes — are guaranteed free at the moment of unlock. -/
theorem air_of_unbuilt_gate {schematic : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ) {q c : Pos}
    (hq : q ∈ schematic) (hqb : q ∉ σ.built) (hgb : gateBox c q) : ¬ σ.solid c := by
  rintro (h0 | h0 | h0)
  · have h1 := gateBox_strictly_below hgb
    have h2 := habove q hq
    omega
  · exact hqb (hI.gateSound c (Or.inl h0) q hq hgb)
  · exact hqb (hI.gateSound c (Or.inr h0) q hq hgb)

/-! ## The five delivery shapes, as data -/

/-- A cell a scaffold may legally rise through: air, and not a schematic cell (a pillar
never occupies or climbs through a pending or future block's cell). This is the proof-side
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

/-- The solid cell the shape rests on. The player enters every shape by teleporting onto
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

theorem support_y_le {sh : Shape} (b : Pos) : (sh.support b).y ≤ b.y := by
  cases sh <;> simp only [support, Pos.down_y, Pos.side_y] <;> omega

end Shape

/-- The shape is available at `b` in state `σ`: its support is solid and its pillar cells
are genuinely free. -/
structure ShapeFits (schematic : Finset Pos) (σ : State) (b : Pos) (sh : Shape) : Prop where
  hdir : sh.dirOK
  hsupp : σ.solid (sh.support b)
  hcells : ∀ c ∈ sh.cells b, freeCell schematic σ c

/-- Slice `T` is *reachable* at height `h`: some block admits a clean shape — the pillar
cells' own gate boxes all built — whose support top sits at or below `h`, so the entry
teleport is level-or-descending and the pillar then lifts the feet one jump-place at a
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

/-- **Exhaustiveness of the shape search, from the plus gate alone.** If any block of the
slice has anything solid in its gate box, some block of the slice admits a shape with
genuinely free pillar cells. The case promotions are the point: a pillar cell that turns
out solid is itself a support for a closer shape, and a pillar cell that turns out to be
schematic is either in the slice's own gate box — hence already built, contradiction — or,
by same-level closure, a block of this very slice with a better contact of its own. This
is why the Java scan (`touchesSlice` first, then `diagonalPillar` with `pillarViable`)
cannot run out of candidates. -/
theorem shape_exists (schematic : Finset Pos) (σ : State) (S : Finset Pos)
    (hgate : ∀ b ∈ S, ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
    (hclosed : ∀ a ∈ S, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ S)
    (hseed : ∃ b ∈ S, ∃ q, gateBox b q ∧ σ.solid q) :
    ∃ b ∈ S, ∃ sh, ShapeFits schematic σ b sh := by
  have own : ∀ b ∈ S, σ.solid b.down.down → ∃ sh, ShapeFits schematic σ b sh := by
    intro b hb hsupp
    by_cases h1 : σ.solid b.down
    · exact ⟨.direct, trivial, h1, by intro c hc; simp [Shape.cells] at hc⟩
    · refine ⟨.gap, trivial, hsupp, ?_⟩
      intro c hc
      simp [Shape.cells] at hc
      subst hc
      exact ⟨h1, fun hmem => h1 (Or.inr (Or.inl (hgate b hb _ hmem (gateBox_down b))))⟩
  obtain ⟨b, hb, q, ⟨c, hc, hq⟩, hqs⟩ := hseed
  rcases hc with hcb | ⟨d, hd, rfl⟩
  · -- own column
    rw [hcb] at hq
    rcases hq with rfl | rfl
    · exact ⟨b, hb, .direct, trivial, hqs, by intro c hc; simp [Shape.cells] at hc⟩
    · exact ⟨b, hb, own b hb hqs⟩
  · -- side column
    by_cases hcs : σ.solid (b.side d)
    · exact ⟨b, hb, .lateral d, hd, hcs, by intro c hc; simp [Shape.cells] at hc⟩
    by_cases hcm : b.side d ∈ schematic
    · -- the side cell is schematic: by closure it is a block of this slice, with the
      -- support in its own column — promote to that block's own shape
      have hcS : b.side d ∈ S := hclosed b hb _ hcm rfl ⟨d, hd, rfl⟩
      rcases hq with rfl | rfl
      · exact ⟨b.side d, hcS, .direct, trivial, hqs, by intro c hc; simp [Shape.cells] at hc⟩
      · exact ⟨b.side d, hcS, own _ hcS hqs⟩
    · rcases hq with rfl | rfl
      · refine ⟨b, hb, .diag1 d, hd, hqs, ?_⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hcs, hcm⟩
      · by_cases hc2 : σ.solid ((b.side d).down)
        · refine ⟨b, hb, .diag1 d, hd, hc2, ?_⟩
          intro c hc
          simp [Shape.cells] at hc
          subst hc
          exact ⟨hcs, hcm⟩
        · refine ⟨b, hb, .diag2 d, hd, hqs, ?_⟩
          intro c hc
          simp [Shape.cells] at hc
          rcases hc with rfl | rfl
          · exact ⟨hc2, fun hmem =>
              hc2 (Or.inr (Or.inl (hgate b hb _ hmem (gateBox_side_down b hd))))⟩
          · exact ⟨hcs, hcm⟩

/-- **The fresh-unlock shape, support pinned to the seed.** When nothing solid has the
seed in its gate box (true the instant the seed's slice completes, by
`air_of_unbuilt_gate` applied just before), the shape search never promotes away from the
seed: it returns a shape resting exactly on it. This is the forced connection: entry =
the top of the just-completed slice = the player's feet. -/
theorem shape_fresh {schematic : Finset Pos} {σ : State} {S : Finset Pos} {s b₀ : Pos}
    (hgate : ∀ b ∈ S, ∀ q ∈ schematic, gateBox b q → σ.solid q)
    (hclosed : ∀ a ∈ S, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ S)
    (hshield : ∀ c, gateBox c s → ¬ σ.solid c)
    (hb₀ : b₀ ∈ S) (hs : σ.solid s) (hseed : gateBox b₀ s) :
    ∃ b ∈ S, ∃ sh, ShapeFits schematic σ b sh ∧ sh.support b = s := by
  obtain ⟨c, hc, hq⟩ := hseed
  rcases hc with hcb | ⟨d, hd, rfl⟩
  · -- own column
    rw [hcb] at hq
    rcases hq with rfl | rfl
    · exact ⟨b₀, hb₀, .direct, ⟨trivial, hs, by intro c hc; simp [Shape.cells] at hc⟩, rfl⟩
    · have hns : ¬ σ.solid b₀.down := hshield _ (gateBox_down b₀.down)
      have hnm : b₀.down ∉ schematic := fun hmem => hns (hgate b₀ hb₀ _ hmem (gateBox_down b₀))
      refine ⟨b₀, hb₀, .gap, ⟨trivial, hs, ?_⟩, rfl⟩
      intro c hc
      simp [Shape.cells] at hc
      subst hc
      exact ⟨hns, hnm⟩
  · -- side column
    rcases hq with rfl | rfl
    · have hnsc : ¬ σ.solid (b₀.side d) := hshield _ (gateBox_down (b₀.side d))
      by_cases hcm : b₀.side d ∈ schematic
      · have hcS : b₀.side d ∈ S := hclosed b₀ hb₀ _ hcm rfl ⟨d, hd, rfl⟩
        exact ⟨b₀.side d, hcS, .direct,
          ⟨trivial, hs, by intro c hc; simp [Shape.cells] at hc⟩, rfl⟩
      · refine ⟨b₀, hb₀, .diag1 d, ⟨hd, hs, ?_⟩, rfl⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hnsc, hcm⟩
    · have hns1 : ¬ σ.solid ((b₀.side d).down) := hshield _ (gateBox_down ((b₀.side d).down))
      have hnm1 : (b₀.side d).down ∉ schematic := fun hmem =>
        hns1 (hgate b₀ hb₀ _ hmem (gateBox_side_down b₀ hd))
      have hns2 : ¬ σ.solid (b₀.side d) := hshield _ (gateBox_downDown (b₀.side d))
      by_cases hcm : b₀.side d ∈ schematic
      · have hcS : b₀.side d ∈ S := hclosed b₀ hb₀ _ hcm rfl ⟨d, hd, rfl⟩
        refine ⟨b₀.side d, hcS, .gap, ⟨trivial, hs, ?_⟩, rfl⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hns1, hnm1⟩
      · refine ⟨b₀, hb₀, .diag2 d, ⟨hd, hs, ?_⟩, rfl⟩
        intro c hc
        simp [Shape.cells] at hc
        rcases hc with rfl | rfl
        · exact ⟨hns1, hnm1⟩
        · exact ⟨hns2, hcm⟩

/-- The low row of a cell's gate box lies in the gate box of the cell beneath it. -/
theorem gateBox_down_of_low {c q : Pos} (h : gateBox c q) (hy : q.y = c.y - 2) :
    gateBox c.down q := by
  obtain ⟨c', hc', hq⟩ := h
  have hcy := inPlus_y hc'
  rcases hq with rfl | rfl
  · exfalso
    simp only [Pos.down_y] at hy
    omega
  · rcases hc' with hcb | ⟨d, hd, rfl⟩
    · rw [hcb]
      exact ⟨c.down, Or.inl rfl, Or.inl rfl⟩
    · exact ⟨(c.down).side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩

/-- **The dirt bound.** An unbuilt blocker in a fitting shape's pillar-cell gate box never
lies below the shape's support: everything one level under the support's plus is in the
support's own gate box, hence built by `GateSound`. This is why a waking slice's entry is
always at or below the feet that just cleared its last blocker — no step up is needed. -/
theorem dirt_bound {schematic : Finset Pos} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ) {b : Pos} {sh : Shape}
    (hfit : ShapeFits schematic σ b sh) {c q : Pos} (hc : c ∈ sh.cells b)
    (hq : q ∈ schematic) (hgq : gateBox c q) (hqnb : q ∉ σ.built) :
    (sh.support b).y ≤ q.y := by
  have hqy := gateBox_y hgq
  have hcontra : ¬ gateBox (sh.support b) q := by
    intro h2
    rcases hfit.hsupp with h0 | h0 | h0
    · have h3 := habove q hq
      have h4 := gateBox_strictly_below h2
      omega
    · exact hqnb (hI.gateSound _ (Or.inl h0) q hq h2)
    · exact hqnb (hI.gateSound _ (Or.inr h0) q hq h2)
  cases sh with
  | direct => simp [Shape.cells] at hc
  | lateral d => simp [Shape.cells] at hc
  | gap =>
    simp [Shape.cells] at hc
    subst hc
    by_cases hlow : q.y = (b.down).y - 2
    · exact absurd (gateBox_down_of_low hgq hlow) hcontra
    · show (b.down.down).y ≤ q.y
      simp only [Pos.down_y] at hqy hlow ⊢
      omega
  | diag1 d =>
    simp [Shape.cells] at hc
    subst hc
    by_cases hlow : q.y = (b.side d).y - 2
    · exact absurd (gateBox_down_of_low hgq hlow) hcontra
    · show ((b.side d).down).y ≤ q.y
      simp only [Pos.down_y, Pos.side_y] at hqy hlow ⊢
      omega
  | diag2 d =>
    simp [Shape.cells] at hc
    rcases hc with rfl | rfl
    · by_cases hlow : q.y = ((b.side d).down).y - 2
      · exact absurd (gateBox_down_of_low hgq hlow) hcontra
      · show ((b.side d).down.down).y ≤ q.y
        simp only [Pos.down_y, Pos.side_y] at hqy hlow ⊢
        omega
    · show ((b.side d).down.down).y ≤ q.y
      simp only [Pos.down_y, Pos.side_y] at hqy ⊢
      omega

/-- **Reachability is monotone.** Growing the world can only *promote* a reachable
slice's shape, never strand it below the same height bound: the only cells a shape needs
free are non-schematic, so only a fresh scaffold (below `h`) can occupy one — and the
promoted shape (gap→direct, diag1→lateral, diag2→diag1 or lateral) rests on that very
scaffold, with fewer cells, all still clean. Whoever raises your entry is standing at
the raised entry. -/
theorem Reach.mono {schematic : Finset Pos} {σ σ' : State} {T : Finset Pos} {h : ℤ}
    (hbuilt : σ.built ⊆ σ'.built) (hscaf : σ.scaf ⊆ σ'.scaf)
    (hbs : σ'.built ⊆ schematic)
    (hnewscaf : ∀ p ∈ σ'.scaf, p ∉ σ.scaf → p.y < h)
    (hd : Reach schematic σ T h) : Reach schematic σ' T h := by
  obtain ⟨b, hb, sh, hfit, hclean, hy⟩ := hd
  have hblocked : ∀ c, freeCell schematic σ c → σ'.solid c → c.y < h := by
    intro c hfree hsol
    rcases hsol with h0 | h0 | h0
    · exact absurd (Or.inl h0) hfree.1
    · exact absurd (hbs h0) hfree.2
    · by_cases hc : c ∈ σ.scaf
      · exact absurd (Or.inr (Or.inr hc)) hfree.1
      · exact hnewscaf c h0 hc
  cases sh with
  | direct =>
    exact ⟨b, hb, .direct, ⟨trivial, State.solid_mono hbuilt hscaf hfit.hsupp,
      by intro c hc; simp [Shape.cells] at hc⟩,
      by intro c hc; simp [Shape.cells] at hc, hy⟩
  | lateral d =>
    exact ⟨b, hb, .lateral d, ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp,
      by intro c hc; simp [Shape.cells] at hc⟩,
      by intro c hc; simp [Shape.cells] at hc, hy⟩
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid b.down
    · refine ⟨b, hb, .direct, ⟨trivial, hsol, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · show (b.down).y < h
        exact hblocked _ hcell hsol
    · refine ⟨b, hb, .gap, ⟨trivial, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩, ?_, hy⟩
      · intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid (b.side d)
    · refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hsol, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · show (b.side d).y < h
        exact hblocked _ hcell hsol
    · refine ⟨b, hb, .diag1 d, ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩,
        ?_, hy⟩
      · intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      · intro c hc q hq hgq
        exact hbuilt (hclean c hc q hq hgq)
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hs2 : σ'.solid (b.side d)
    · refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hs2, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · show (b.side d).y < h
        exact hblocked _ hcell2 hs2
    · by_cases hs1 : σ'.solid ((b.side d).down)
      · refine ⟨b, hb, .diag1 d, ⟨hfit.hdir, hs1, ?_⟩, ?_, ?_⟩
        · intro c hc
          simp [Shape.cells] at hc
          subst hc
          exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          simp [Shape.cells] at hc
          subst hc
          exact hbuilt (hclean _ (by simp [Shape.cells]) q hq hgq)
        · show ((b.side d).down).y < h
          exact hblocked _ hcell1 hs1
      · refine ⟨b, hb, .diag2 d, ⟨hfit.hdir, State.solid_mono hbuilt hscaf hfit.hsupp, ?_⟩,
          ?_, hy⟩
        · intro c hc
          simp [Shape.cells] at hc
          rcases hc with rfl | rfl
          · exact ⟨hs1, hcell1.2⟩
          · exact ⟨hs2, hcell2.2⟩
        · intro c hc q hq hgq
          exact hbuilt (hclean c hc q hq hgq)

/-- **Waiting slices evolve safely.** After a placement at level `L` (blocks `ST`, new
scaffolds at or below `L`), a waiting slice either becomes reachable below the landing
feet `L + 1` — promoted onto a scaffold that blocked its pillar (which sits at or below
`L`), or woken by its blocker landing (the dirt bound keeps its support at or below `L`)
— or it is still waiting. This is `dependSliceOnScaffold`'s re-unlock, as a theorem. -/
theorem waiting_evolve {schematic : Finset Pos} {σ σ' : State} {T'' ST : Finset Pos}
    {L : ℤ} (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hI : Inv schematic σ)
    (hbuiltEq : σ'.built = σ.built ∪ ST)
    (hST : ∀ p ∈ ST, p.y = L)
    (hSTsub : ∀ p ∈ ST, p ∈ schematic)
    (hscafsub : σ.scaf ⊆ σ'.scaf)
    (hscafNew : ∀ p ∈ σ'.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ L))
    (hW : Waiting schematic σ T'') :
    Reach schematic σ' T'' (L + 1) ∨ Waiting schematic σ' T'' := by
  obtain ⟨b, hb, sh, hfit, c₀, hc₀, q₀, hq₀, hgq₀, hq₀nb⟩ := hW
  have hbuilt : σ.built ⊆ σ'.built := by
    rw [hbuiltEq]
    exact Finset.subset_union_left
  have hblocked : ∀ c, freeCell schematic σ c → σ'.solid c → c.y ≤ L := by
    intro c hfree hsol
    rcases hsol with h0 | h0 | h0
    · exact absurd (Or.inl h0) hfree.1
    · rw [hbuiltEq] at h0
      rcases Finset.mem_union.mp h0 with h0 | h0
      · exact absurd (Or.inr (Or.inl h0)) hfree.1
      · exact absurd (hSTsub c h0) hfree.2
    · rcases hscafNew c h0 with h1 | h1
      · exact absurd (Or.inr (Or.inr h1)) hfree.1
      · exact h1.2
  -- if the surviving shape is clean at σ', the blocker just landed: the dirt bound
  have hwake : (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ'.built) →
      (sh.support b).y < L + 1 := by
    intro hcl
    have h5 := hcl c₀ hc₀ q₀ hq₀ hgq₀
    rw [hbuiltEq] at h5
    rcases Finset.mem_union.mp h5 with h5 | h5
    · exact absurd h5 hq₀nb
    · have h6 := hST q₀ h5
      have h7 := dirt_bound habove hI hfit hc₀ hq₀ hgq₀ hq₀nb
      omega
  cases sh with
  | direct => simp [Shape.cells] at hc₀
  | lateral d => simp [Shape.cells] at hc₀
  | gap =>
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid b.down
    · left
      refine ⟨b, hb, .direct, ⟨trivial, hsol, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · show (b.down).y < L + 1
        have := hblocked _ hcell hsol
        omega
    · have hfit' : ShapeFits schematic σ' b .gap := by
        refine ⟨trivial, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      by_cases hcl : ∀ c ∈ (Shape.gap).cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ'.built
      · exact Or.inl ⟨b, hb, .gap, hfit', hcl, hwake hcl⟩
      · right
        push Not at hcl
        obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
        exact ⟨b, hb, .gap, hfit', c, hc, q, hq, hgq, hqnb⟩
  | diag1 d =>
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hsol : σ'.solid (b.side d)
    · left
      refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hsol, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · show (b.side d).y < L + 1
        have := hblocked _ hcell hsol
        omega
    · have hfit' : ShapeFits schematic σ' b (.diag1 d) := by
        refine ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_⟩
        intro c hc
        simp [Shape.cells] at hc
        subst hc
        exact ⟨hsol, hcell.2⟩
      by_cases hcl : ∀ c ∈ (Shape.diag1 d).cells b, ∀ q ∈ schematic,
          gateBox c q → q ∈ σ'.built
      · exact Or.inl ⟨b, hb, .diag1 d, hfit', hcl, hwake hcl⟩
      · right
        push Not at hcl
        obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
        exact ⟨b, hb, .diag1 d, hfit', c, hc, q, hq, hgq, hqnb⟩
  | diag2 d =>
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    by_cases hs2 : σ'.solid (b.side d)
    · left
      refine ⟨b, hb, .lateral d, ⟨hfit.hdir, hs2, ?_⟩, ?_, ?_⟩
      · intro c hc; simp [Shape.cells] at hc
      · intro c hc; simp [Shape.cells] at hc
      · show (b.side d).y < L + 1
        have := hblocked _ hcell2 hs2
        omega
    · by_cases hs1 : σ'.solid ((b.side d).down)
      · have hfit' : ShapeFits schematic σ' b (.diag1 d) := by
          refine ⟨hfit.hdir, hs1, ?_⟩
          intro c hc
          simp [Shape.cells] at hc
          subst hc
          exact ⟨hs2, hcell2.2⟩
        by_cases hcl : ∀ c ∈ (Shape.diag1 d).cells b, ∀ q ∈ schematic,
            gateBox c q → q ∈ σ'.built
        · refine Or.inl ⟨b, hb, .diag1 d, hfit', hcl, ?_⟩
          show ((b.side d).down).y < L + 1
          have := hblocked _ hcell1 hs1
          omega
        · right
          push Not at hcl
          obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
          exact ⟨b, hb, .diag1 d, hfit', c, hc, q, hq, hgq, hqnb⟩
      · have hfit' : ShapeFits schematic σ' b (.diag2 d) := by
          refine ⟨hfit.hdir, State.solid_mono hbuilt hscafsub hfit.hsupp, ?_⟩
          intro c hc
          simp [Shape.cells] at hc
          rcases hc with rfl | rfl
          · exact ⟨hs1, hcell1.2⟩
          · exact ⟨hs2, hcell2.2⟩
        by_cases hcl : ∀ c ∈ (Shape.diag2 d).cells b, ∀ q ∈ schematic,
            gateBox c q → q ∈ σ'.built
        · exact Or.inl ⟨b, hb, .diag2 d, hfit', hcl, hwake hcl⟩
        · right
          push Not at hcl
          obtain ⟨c, hc, q, hq, hgq, hqnb⟩ := hcl
          exact ⟨b, hb, .diag2 d, hfit', c, hc, q, hq, hgq, hqnb⟩

/-! ## Executing a shape -/

/-- Stated on the raw disjunction (definitionally `State.solid` of the inserted-scaffold
state, for any feet) so that applications nest without mentioning a state. -/
theorem not_solid_insert {built scaf : Finset Pos} {c p : Pos} (hne : p ≠ c)
    (h0 : ¬ (p.y < 0 ∨ p ∈ built ∨ p ∈ scaf)) :
    ¬ (p.y < 0 ∨ p ∈ built ∨ p ∈ insert c scaf) := by
  rintro (h | h | h)
  · exact h0 (Or.inl h)
  · exact h0 (Or.inr (Or.inl h))
  · rcases Finset.mem_insert.mp h with rfl | h
    · exact absurd rfl hne
    · exact h0 (Or.inr (Or.inr h))

theorem solid_insert_self (built scaf : Finset Pos) (c : Pos) :
    c.y < 0 ∨ c ∈ built ∨ c ∈ insert c scaf :=
  Or.inr (Or.inr (Finset.mem_insert_self c scaf))

/-- **Every fitting shape is physically executable.** The entry teleport lands on the
support's top (which the `hdesc` hypothesis puts at or below the feet — the altitude side
condition), each pillar cell is jump-placed at the feet, and every cell of headroom the
jumps need is supplied by the open-sky box of the very block being reached. `hgates` is
the slice's eligibility and `hcgate` the `addScaffold` gate of the pillar cells; both are
the plus constraint at the point of use. The pillar's climbing scaffolds are broken
again once the slice lands — the post-state's scaffold set is exactly the pre-state's.
The run maintains `Inv` at every state. -/
theorem ShapeFits.execute {schematic : Finset Pos} {σ : State} {S : Finset Pos} {b : Pos}
    {sh : Shape} {L : ℤ} (hfit : ShapeFits schematic σ b sh)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hS : S ⊆ schematic) (hb : b ∈ S) (hbL : b.y = L)
    (hlevel : ∀ p ∈ S, p.y = L)
    (hair : ∀ p ∈ S, ¬ σ.solid p)
    (hgates : ∀ p ∈ S, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hI : Inv schematic σ)
    (hdesc : (sh.support b).y < σ.feet.y) :
    ∃ (es : List Event) (σ' : State),
      Run schematic (Inv schematic) σ es σ' ∧
      σ'.built = σ.built ∪ S ∧ σ'.feet = b.up ∧
      σ'.scaf = σ.scaf ∧
      ∃ es₀, es = .teleport ((sh.support b).up) :: es₀ ∧ ∀ t, Event.teleport t ∉ es₀ := by
  have hopen : OpenSky schematic σ := hI.openSky habove
  have hsky : ∀ p, skyBox b p → ¬ σ.solid p :=
    hopen b (hS hb) (fun h => hair b hb (Or.inr (Or.inl h)))
  have hlevS : ∀ p ∈ S, p.y = b.y := fun p hp => (hlevel p hp).trans hbL.symm
  cases sh with
  | direct =>
    have hsupp : σ.solid b.down := hfit.hsupp
    have hdesc' : b.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y] at hdesc
      omega
    have s₁ : Step schematic σ (.teleport b) ⟨σ.built, σ.scaf, b⟩ :=
      .teleport hdesc' (hair b hb) (hsky _ (skyBox_up b)) hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b⟩ (.place S b) ⟨σ.built ∪ S, σ.scaf, b.up⟩ :=
      .place hS hb hlevS hair (Or.inl rfl) hsupp (hsky _ (skyBox_up b)) hgates
    exact ⟨[.teleport b, .place S b], ⟨σ.built ∪ S, σ.scaf, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.nil ((hI.step s₁).step s₂))),
      rfl, rfl, rfl,
      [.place S b], by simp [Shape.support], by simp⟩
  | lateral d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid (b.side d) := hfit.hsupp
    have hdesc' : (b.side d).up.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.side_y] at hdesc
      simp only [Pos.up_y, Pos.side_y]
      omega
    have hstand : σ.solid ((b.side d).up.down) := by rw [Pos.up_down]; exact hsupp
    have s₁ : Step schematic σ (.teleport (b.side d).up) ⟨σ.built, σ.scaf, (b.side d).up⟩ :=
      .teleport hdesc' (hsky _ (skyBox_side_up b hd)) (hsky _ (skyBox_side_upUp b hd)) hstand
    have s₂ : Step schematic ⟨σ.built, σ.scaf, (b.side d).up⟩ (.place S b)
        ⟨σ.built ∪ S, σ.scaf, b.up⟩ :=
      .place hS hb hlevS hair (Or.inr ⟨d, hd, rfl⟩) hstand
        (hsky _ (skyBox_side_upUp b hd)) hgates
    exact ⟨[.teleport (b.side d).up, .place S b], ⟨σ.built ∪ S, σ.scaf, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.nil ((hI.step s₁).step s₂))),
      rfl, rfl, rfl,
      [.place S b], by simp [Shape.support], by simp⟩
  | gap =>
    have hsupp : σ.solid b.down.down := hfit.hsupp
    have hcell : freeCell schematic σ b.down := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨hcair, hcsch⟩ := hcell
    have hdesc' : b.down.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y] at hdesc
      simp only [Pos.down_y]
      omega
    have hbair : ¬ σ.solid b.down.up := by rw [Pos.down_up]; exact hair b hb
    have hbup : ¬ σ.solid b.down.up.up := by rw [Pos.down_up]; exact hsky _ (skyBox_up b)
    have hair2 : ∀ p ∈ S, ¬ (State.mk σ.built (insert b.down σ.scaf) b.down.up).solid p :=
      fun p hp => not_solid_insert (fun e => hcsch (e ▸ hS hp)) (hair p hp)
    have hstand2 : (State.mk σ.built (insert b.down σ.scaf) b.down.up).solid
        (b.down.up.down) := by
      rw [Pos.up_down]
      exact solid_insert_self σ.built σ.scaf b.down
    have hhead2 : ¬ (State.mk σ.built (insert b.down σ.scaf) b.down.up).solid
        (b.down.up.up) := by
      rw [Pos.down_up]
      exact not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y]; omega))
        (hsky _ (skyBox_up b))
    have s₁ : Step schematic σ (.teleport b.down) ⟨σ.built, σ.scaf, b.down⟩ :=
      .teleport hdesc' hcair hbair hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b.down⟩ .scaffold
        ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ :=
      .scaffold hcair hcsch hsupp hbair hbup (hcgate b.down (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert b.down σ.scaf, b.down.up⟩ (.place S b)
        ⟨σ.built ∪ S, insert b.down σ.scaf, b.up⟩ :=
      .place hS hb hlevS hair2 (Or.inl (by simp)) hstand2 hhead2 hgates
    have hnotin : b.down ∉ σ.scaf := fun h => hcair (Or.inr (Or.inr h))
    have s₄ : Step schematic ⟨σ.built ∪ S, insert b.down σ.scaf, b.up⟩
        (.unscaffold b.down)
        ⟨σ.built ∪ S, (insert b.down σ.scaf).erase b.down, b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _)
    exact ⟨[.teleport b.down, .scaffold, .place S b, .unscaffold b.down],
      ⟨σ.built ∪ S, (insert b.down σ.scaf).erase b.down, b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.nil ((((hI.step s₁).step s₂).step s₃).step s₄))))),
      rfl, rfl, Finset.erase_insert hnotin,
      [.scaffold, .place S b, .unscaffold b.down], by simp [Shape.support], by simp⟩
  | diag1 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid ((b.side d).down) := hfit.hsupp
    have hcell : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨hcair, hcsch⟩ := hcell
    have hdesc' : (b.side d).y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y, Pos.side_y] at hdesc
      simp only [Pos.side_y]
      omega
    have hup : ¬ σ.solid (b.side d).up := hsky _ (skyBox_side_up b hd)
    have hupup : ¬ σ.solid (b.side d).up.up := hsky _ (skyBox_side_upUp b hd)
    have hair2 : ∀ p ∈ S, ¬ (State.mk σ.built (insert (b.side d) σ.scaf) (b.side d).up).solid p :=
      fun p hp => not_solid_insert (fun e => hcsch (e ▸ hS hp)) (hair p hp)
    have hstand2 : (State.mk σ.built (insert (b.side d) σ.scaf) (b.side d).up).solid
        ((b.side d).up.down) := by
      rw [Pos.up_down]
      exact solid_insert_self σ.built σ.scaf (b.side d)
    have hhead2 : ¬ (State.mk σ.built (insert (b.side d) σ.scaf) (b.side d).up).solid
        ((b.side d).up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.side_y]; omega)) hupup
    have s₁ : Step schematic σ (.teleport (b.side d)) ⟨σ.built, σ.scaf, b.side d⟩ :=
      .teleport hdesc' hcair hup hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, b.side d⟩ .scaffold
        ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ :=
      .scaffold hcair hcsch hsupp hup hupup (hcgate (b.side d) (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert (b.side d) σ.scaf, (b.side d).up⟩ (.place S b)
        ⟨σ.built ∪ S, insert (b.side d) σ.scaf, b.up⟩ :=
      .place hS hb hlevS hair2 (Or.inr ⟨d, hd, rfl⟩) hstand2 hhead2 hgates
    have hnotin : b.side d ∉ σ.scaf := fun h => hcair (Or.inr (Or.inr h))
    have s₄ : Step schematic ⟨σ.built ∪ S, insert (b.side d) σ.scaf, b.up⟩
        (.unscaffold (b.side d))
        ⟨σ.built ∪ S, (insert (b.side d) σ.scaf).erase (b.side d), b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _)
    exact ⟨[.teleport (b.side d), .scaffold, .place S b, .unscaffold (b.side d)],
      ⟨σ.built ∪ S, (insert (b.side d) σ.scaf).erase (b.side d), b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.nil ((((hI.step s₁).step s₂).step s₃).step s₄))))),
      rfl, rfl, Finset.erase_insert hnotin,
      [.scaffold, .place S b, .unscaffold (b.side d)], by simp [Shape.support], by simp⟩
  | diag2 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hsupp : σ.solid ((b.side d).down.down) := hfit.hsupp
    have hcell1 : freeCell schematic σ ((b.side d).down) :=
      hfit.hcells _ (by simp [Shape.cells])
    have hcell2 : freeCell schematic σ (b.side d) := hfit.hcells _ (by simp [Shape.cells])
    obtain ⟨h1air, h1sch⟩ := hcell1
    obtain ⟨h2air, h2sch⟩ := hcell2
    have hdesc' : (b.side d).down.y ≤ σ.feet.y := by
      simp only [Shape.support, Pos.down_y, Pos.side_y] at hdesc
      simp only [Pos.down_y, Pos.side_y]
      omega
    have h2air' : ¬ σ.solid (b.side d).down.up := by rw [Pos.down_up]; exact h2air
    have h2sch' : (b.side d).down.up ∉ schematic := by rw [Pos.down_up]; exact h2sch
    have hup : ¬ σ.solid (b.side d).up := hsky _ (skyBox_side_up b hd)
    have hupup : ¬ σ.solid (b.side d).up.up := hsky _ (skyBox_side_upUp b hd)
    have hup' : ¬ σ.solid (b.side d).down.up.up := by rw [Pos.down_up]; exact hup
    have hupup3 : ¬ σ.solid (b.side d).down.up.up.up := by rw [Pos.down_up]; exact hupup
    have hcell3 : ¬ (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) h2air'
    have hstand3 : (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up.down) := by
      rw [Pos.up_down]
      exact solid_insert_self σ.built σ.scaf (b.side d).down
    have hhead3a : ¬ (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) hup'
    have hhead3b : ¬ (State.mk σ.built (insert (b.side d).down σ.scaf)
        (b.side d).down.up).solid ((b.side d).down.up.up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) hupup3
    have hgate3 : ∀ q ∈ schematic, gateBox ((b.side d).down.up) q → q ∈ σ.built := by
      intro q hq hgq
      rw [Pos.down_up] at hgq
      exact hcgate (b.side d) (by simp [Shape.cells]) q hq hgq
    have hair4 : ∀ p ∈ S, ¬ (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).solid p := by
      intro p hp
      refine not_solid_insert (fun e => h2sch' (e ▸ hS hp)) ?_
      exact not_solid_insert (fun e => h1sch (e ▸ hS hp)) (hair p hp)
    have hstance4 : (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).feet = (b.side d).up := by simp
    have hstand4 : (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).solid ((b.side d).down.up.up.down) := by
      rw [Pos.up_down]
      exact solid_insert_self σ.built (insert (b.side d).down σ.scaf) (b.side d).down.up
    have hhead4 : ¬ (State.mk σ.built
        (insert (b.side d).down.up (insert (b.side d).down σ.scaf))
        (b.side d).down.up.up).solid ((b.side d).down.up.up.up) :=
      not_solid_insert
        (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega))
        (not_solid_insert
          (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y, Pos.side_y]; omega)) hupup3)
    have s₁ : Step schematic σ (.teleport (b.side d).down)
        ⟨σ.built, σ.scaf, (b.side d).down⟩ :=
      .teleport hdesc' h1air h2air' hsupp
    have s₂ : Step schematic ⟨σ.built, σ.scaf, (b.side d).down⟩ .scaffold
        ⟨σ.built, insert (b.side d).down σ.scaf, (b.side d).down.up⟩ :=
      .scaffold h1air h1sch hsupp h2air' hup'
        (hcgate (b.side d).down (by simp [Shape.cells]))
    have s₃ : Step schematic ⟨σ.built, insert (b.side d).down σ.scaf, (b.side d).down.up⟩
        .scaffold ⟨σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
          (b.side d).down.up.up⟩ :=
      .scaffold hcell3 h2sch' hstand3 hhead3a hhead3b hgate3
    have s₄ : Step schematic
        ⟨σ.built, insert (b.side d).down.up (insert (b.side d).down σ.scaf),
          (b.side d).down.up.up⟩ (.place S b)
        ⟨σ.built ∪ S, insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩ :=
      .place hS hb hlevS hair4 (Or.inr ⟨d, hd, hstance4⟩) hstand4 hhead4 hgates
    have hnotin1 : (b.side d).down ∉ σ.scaf := fun h => h1air (Or.inr (Or.inr h))
    have hnotinA : (b.side d).down.up ∉ insert (b.side d).down σ.scaf := by
      intro h
      rcases Finset.mem_insert.mp h with h | h
      · exact absurd h (Pos.ne_of_y (by simp only [Pos.up_y, Pos.down_y]; omega))
      · exact h2air' (Or.inr (Or.inr h))
    have hscafA : (insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up
        = insert (b.side d).down σ.scaf := Finset.erase_insert hnotinA
    have s₅ : Step schematic
        ⟨σ.built ∪ S, insert (b.side d).down.up (insert (b.side d).down σ.scaf), b.up⟩
        (.unscaffold (b.side d).down.up)
        ⟨σ.built ∪ S, (insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up, b.up⟩ :=
      .unscaffold (Finset.mem_insert_self _ _)
    have s₆ : Step schematic
        ⟨σ.built ∪ S, (insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up, b.up⟩
        (.unscaffold ((b.side d).down))
        ⟨σ.built ∪ S, ((insert (b.side d).down.up
          (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
            ((b.side d).down), b.up⟩ := by
      refine .unscaffold ?_
      rw [hscafA]
      exact Finset.mem_insert_self _ _
    have hfinal : ((insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
          ((b.side d).down) = σ.scaf := by
      rw [hscafA]
      exact Finset.erase_insert hnotin1
    exact ⟨[.teleport (b.side d).down, .scaffold, .scaffold, .place S b,
      .unscaffold (b.side d).down.up, .unscaffold ((b.side d).down)],
      ⟨σ.built ∪ S, ((insert (b.side d).down.up
        (insert (b.side d).down σ.scaf)).erase (b.side d).down.up).erase
          ((b.side d).down), b.up⟩,
      .cons hI s₁ (.cons (hI.step s₁) s₂ (.cons ((hI.step s₁).step s₂) s₃
        (.cons (((hI.step s₁).step s₂).step s₃) s₄
          (.cons ((((hI.step s₁).step s₂).step s₃).step s₄) s₅
            (.cons (((((hI.step s₁).step s₂).step s₃).step s₄).step s₅) s₆
              (.nil ((((((hI.step s₁).step s₂).step s₃).step s₄).step s₅).step s₆))))))),
      rfl, rfl, hfinal,
      [.scaffold, .scaffold, .place S b, .unscaffold (b.side d).down.up,
        .unscaffold ((b.side d).down)], by simp [Shape.support], by simp⟩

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

/-- The scheduler-level invariant. `deliv` is the maxY invariant with suspension: every
unlocked slice is either *reachable* — a clean shape entered at or below the player's
feet, an entry teleport that only ever descends followed by feet-level jump-places — or
*waiting* on a pillar blocker, suspended from any altitude claim until the blocker lands
(the Java's `dependSliceOnScaffold`). -/
structure SchedInv (schematic : Finset Pos) (remaining : List (Finset Pos)) (σ : State) :
    Prop where
  good : ∀ T ∈ remaining, GoodSlice schematic T
  disj : List.Pairwise (fun A B => Disjoint A B) remaining
  cover : ∀ q ∈ schematic, q ∉ σ.built → ∃ T ∈ remaining, q ∈ T
  unbuilt : ∀ T ∈ remaining, ∀ p ∈ T, p ∉ σ.built
  builtSub : σ.built ⊆ schematic
  inv : Inv schematic σ
  deliv : ∀ T ∈ remaining, Gates schematic σ.built T →
    Reach schematic σ T σ.feet.y ∨ Waiting schematic σ T

/-- The invariant holds at the ground start: the initially unlocked slices are the ones
with no schematic gates at all, whose seeds are therefore ground, forcing their level to 0
or 1 — and the central ground column under a block always offers the direct or gap shape
with support top at the ground surface, level with the starting feet. -/
theorem SchedInv.init (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (slices : List (Finset Pos))
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hcover : ∀ p ∈ schematic, ∃ S ∈ slices, p ∈ S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (start : Pos) (hstart : start.y = 0) :
    SchedInv schematic slices ⟨∅, ∅, start⟩ := by
  refine ⟨hgood, hdisj,
    (fun q hq _ => hcover q hq),
    (fun S _ p _ => Finset.notMem_empty p),
    (fun p hp => absurd hp (Finset.notMem_empty p)),
    ⟨fun s hs => by rcases hs with h | h <;> exact absurd h (Finset.notMem_empty s),
      fun p hp => absurd hp (Finset.notMem_empty p)⟩,
    ?_⟩
  intro T hT hg
  left
  have hgT := hgood T hT
  obtain ⟨b₀, hb₀, q, hgq, hor⟩ := hgT.seeded
  have hq0 : q.y < 0 := by
    rcases hor with h | h
    · exact h
    · exact absurd (hg b₀ hb₀ q h hgq) (Finset.notMem_empty q)
  have hL0 : 0 ≤ b₀.y := habove b₀ (hgT.sub b₀ hb₀)
  have hqy := gateBox_y hgq
  -- the seed is ground, so the slice sits at level 0 or 1: use the central ground column,
  -- whose shape is the direct or gap contact with everything overhead provably clean
  by_cases hL : b₀.y = 0
  · refine ⟨b₀, hb₀, .direct, ⟨trivial, ?_, ?_⟩, ?_, ?_⟩
    · exact Or.inl (by show (b₀.down).y < 0; simp only [Pos.down_y]; omega)
    · intro c hc
      simp [Shape.cells] at hc
    · intro c hc
      simp [Shape.cells] at hc
    · show (b₀.down).y < start.y
      simp only [Pos.down_y]
      omega
  · have hL1 : b₀.y = 1 := by omega
    refine ⟨b₀, hb₀, .gap, ⟨trivial, ?_, ?_⟩, ?_, ?_⟩
    · exact Or.inl (by show (b₀.down.down).y < 0; simp only [Pos.down_y]; omega)
    · intro c hc
      simp [Shape.cells] at hc
      subst hc
      constructor
      · rintro (h | h | h)
        · simp only [Pos.down_y] at h
          omega
        · exact absurd h (Finset.notMem_empty _)
        · exact absurd h (Finset.notMem_empty _)
      · intro hmem
        exact absurd (hg b₀ hb₀ _ hmem (gateBox_down b₀)) (Finset.notMem_empty _)
    · intro c hc q' hq' hgq'
      simp [Shape.cells] at hc
      subst hc
      exfalso
      have h1 := gateBox_strictly_below hgq'
      have h2 := habove q' hq'
      simp only [Pos.down_y] at h1
      omega
    · show (b₀.down.down).y < start.y
      simp only [Pos.down_y]
      omega

/-- **Preservation: servicing any slice that satisfies the preemption inequality keeps the
invariant** — quantified over every legal choice, with no build order assumed. The chosen
slice `T` (split out of the remaining list as `pre ++ T :: post`) must be unlocked, have a
fitting shape below the feet with clean pillar gates, and satisfy the preemption
inequality: every other unlocked *reachable* slice stays reachable from the landing
height `b.y + 1` (the Java's preventive maxY guard — waiting slices are suspended and
claim nothing). Afterwards: previously reachable slices are still reachable by
monotonicity, previously waiting slices evolve by `waiting_evolve` (promoted, woken at or
below the landing by the dirt bound, or still waiting), and freshly unlocked slices —
whose last gate is `T` itself — get the seed shape by freshness, clean and level with the
landing, or visibly waiting. -/
theorem SchedInv.service {schematic : Finset Pos} {pre post : List (Finset Pos)}
    {T : Finset Pos} {σ : State}
    (hs : SchedInv schematic (pre ++ T :: post) σ)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hgT : Gates schematic σ.built T)
    {b : Pos} {sh : Shape} (hbT : b ∈ T)
    (hfit : ShapeFits schematic σ b sh)
    (hdesc : (sh.support b).y < σ.feet.y)
    (hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hpre : ∀ T' ∈ pre ++ post, Gates schematic σ.built T' →
      Reach schematic σ T' σ.feet.y → Reach schematic σ T' (b.y + 1)) :
    ∃ es σ', Run schematic (Inv schematic) σ es σ' ∧
      SchedInv schematic (pre ++ post) σ' ∧
      σ'.built = σ.built ∪ T ∧ σ'.feet.y = b.y + 1 := by
  have hTmem : T ∈ pre ++ T :: post := by simp
  have hgT' := hs.good T hTmem
  have hlevel : ∀ p ∈ T, p.y = b.y := fun p hp => hgT'.level p hp b hbT
  have hair : ∀ p ∈ T, ¬ σ.solid p := by
    intro p hp hsol
    have hps : p ∈ schematic := hgT'.sub p hp
    rcases hsol with h | h | h
    · have := habove p hps
      have := hlevel p hp
      have := habove b (hgT'.sub b hbT)
      omega
    · exact hs.unbuilt T hTmem p hp h
    · exact hs.inv.scafFree p h hps
  obtain ⟨es, σ', run₁, hbuilt₁, hfeet₁, hscafeq₁, -⟩ :=
    hfit.execute habove (fun _ hp => hgT'.sub _ hp) hbT rfl hlevel hair hgT hcgate
      hs.inv hdesc
  have hscafsub₁ : σ.scaf ⊆ σ'.scaf := fun p hp => hscafeq₁.symm ▸ hp
  have hscaf₁ : ∀ p ∈ σ'.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ b.y) :=
    fun p hp => Or.inl (hscafeq₁ ▸ hp)
  have hfeet₁y : σ'.feet.y = b.y + 1 := by rw [hfeet₁]; simp
  -- membership and disjointness bookkeeping for the split list
  have hpairs := (List.pairwise_append.mp hs.disj)
  have hdisjT : ∀ T' ∈ pre ++ post, Disjoint T' T := by
    intro T' hT'
    rcases List.mem_append.mp hT' with h | h
    · exact hpairs.2.2 T' h T (by simp)
    · exact (Finset.disjoint_right.mpr fun {a} ha hb =>
        Finset.disjoint_left.mp ((List.pairwise_cons.mp hpairs.2.1).1 T' h) hb ha).symm
  have hmem' : ∀ T' ∈ pre ++ post, T' ∈ pre ++ T :: post := by
    intro T' hT'
    rcases List.mem_append.mp hT' with h | h
    · exact List.mem_append.mpr (Or.inl h)
    · exact List.mem_append.mpr (Or.inr (List.mem_cons_of_mem T h))
  refine ⟨es, σ', run₁, ⟨?_, ?_, ?_, ?_, ?_, run₁.last_inv, ?_⟩, hbuilt₁, hfeet₁y⟩
  · exact fun T' hT' => hs.good T' (hmem' T' hT')
  · refine List.pairwise_append.mpr ⟨hpairs.1, (List.pairwise_cons.mp hpairs.2.1).2, ?_⟩
    intro a ha b' hb'
    exact hpairs.2.2 a ha b' (List.mem_cons_of_mem T hb')
  · -- cover
    intro q hq hqb
    rw [hbuilt₁] at hqb
    have h1 : q ∉ σ.built := fun h => hqb (Finset.mem_union_left _ h)
    have h2 : q ∉ T := fun h => hqb (Finset.mem_union_right _ h)
    obtain ⟨T', hT', hqT'⟩ := hs.cover q hq h1
    rcases List.mem_append.mp hT' with h | h
    · exact ⟨T', List.mem_append.mpr (Or.inl h), hqT'⟩
    · rcases List.mem_cons.mp h with rfl | h
      · exact absurd hqT' h2
      · exact ⟨T', List.mem_append.mpr (Or.inr h), hqT'⟩
  · -- still-unbuilt
    intro T' hT' p hp
    rw [hbuilt₁]
    intro hmem
    rcases Finset.mem_union.mp hmem with h | h
    · exact hs.unbuilt T' (hmem' T' hT') p hp h
    · exact Finset.disjoint_left.mp (hdisjT T' hT') hp h
  · -- built inside the schematic
    rw [hbuilt₁]
    exact Finset.union_subset hs.builtSub fun p hp => hgT'.sub p hp
  · -- the reach-or-wait invariant, re-established for every unlocked slice
    intro T'' hT'' hg''
    rw [hfeet₁y]
    by_cases hgOld : Gates schematic σ.built T''
    · rcases hs.deliv T'' (hmem' T'' hT'') hgOld with hR | hWt
      · -- previously reachable: protected by the preemption inequality, moved by monotonicity
        left
        refine (hpre T'' hT'' hgOld hR).mono ?_ ?_ ?_ ?_
        · rw [hbuilt₁]; exact Finset.subset_union_left
        · exact hscafsub₁
        · rw [hbuilt₁]
          exact Finset.union_subset hs.builtSub fun p hp => hgT'.sub p hp
        · intro p hp hpn
          rcases hscaf₁ p hp with h1 | h1
          · exact absurd h1 hpn
          · have := h1.2
            omega
      · -- previously waiting: promoted, woken by the dirt bound, or still waiting
        exact waiting_evolve habove hs.inv hbuilt₁ hlevel (fun p hp => hgT'.sub p hp)
          hscafsub₁ hscaf₁ hWt
    · -- freshly unlocked: its last gate is T itself; the seed shape rests on it
      have hex : ∃ b₂ ∈ T'', ∃ q ∈ schematic, gateBox b₂ q ∧ q ∉ σ.built := by
        simp only [Gates] at hgOld
        push Not at hgOld
        exact hgOld
      obtain ⟨b₂, hb₂, q, hq, hgb, hqnb⟩ := hex
      have hqT : q ∈ T := by
        have := hg'' b₂ hb₂ q hq hgb
        rw [hbuilt₁] at this
        rcases Finset.mem_union.mp this with h | h
        · exact absurd h hqnb
        · exact h
      have hqy : q.y = b.y := hlevel q hqT
      have hshield : ∀ c, gateBox c q → ¬ σ'.solid c := by
        intro c hgc hsol
        have hcy := gateBox_strictly_below hgc
        rcases hsol with h0 | h0 | h0
        · have := habove q hq
          omega
        · rw [hbuilt₁] at h0
          rcases Finset.mem_union.mp h0 with h0 | h0
          · exact hs.unbuilt T hTmem q hqT (hs.inv.gateSound c (Or.inl h0) q hq hgc)
          · have := hlevel c h0
            omega
        · rcases hscaf₁ c h0 with h1 | h1
          · exact hs.unbuilt T hTmem q hqT (hs.inv.gateSound c (Or.inr h1) q hq hgc)
          · have := h1.2
            omega
      have hgate'' : ∀ b' ∈ T'', ∀ q' ∈ schematic, gateBox b' q' → σ'.solid q' :=
        fun b' hb' q' hq' hgq' => Or.inr (Or.inl (hg'' b' hb' q' hq' hgq'))
      have hqb' : q ∈ σ'.built := by
        rw [hbuilt₁]
        exact Finset.mem_union_right _ hqT
      have hqsolid : σ'.solid q := Or.inr (Or.inl hqb')
      obtain ⟨b₃, hb₃, sh₃, hfit₃, hsupp₃⟩ :=
        shape_fresh hgate'' (hs.good T'' (hmem' T'' hT'')).closed hshield hb₂ hqsolid hgb
      by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q' ∈ schematic, gateBox c q' → q' ∈ σ'.built
      · left
        refine ⟨b₃, hb₃, sh₃, hfit₃, hcl, ?_⟩
        rw [hsupp₃]
        omega
      · right
        push Not at hcl
        obtain ⟨c, hc, q', hq', hgq', hq'nb⟩ := hcl
        exact ⟨b₃, hb₃, sh₃, hfit₃, c, hc, q', hq', hgq', hq'nb⟩

/-! ## Progress: any conforming strategy always has a move, up to pillar cleanliness -/

/-- The level of a slice (the `y` of its blocks; junk value for the empty set). -/
def lvl (S : Finset Pos) : ℤ :=
  if h : S.Nonempty then (S.image Pos.y).min' (h.image Pos.y) else 0

theorem lvl_eq {S : Finset Pos} {b : Pos} (hb : b ∈ S) (hlev : ∀ p ∈ S, p.y = b.y) :
    lvl S = b.y := by
  have hne : S.Nonempty := ⟨b, hb⟩
  have himg : S.image Pos.y = {b.y} := by
    ext t
    simp only [Finset.mem_image, Finset.mem_singleton]
    constructor
    · rintro ⟨p, hp, rfl⟩
      exact hlev p hp
    · rintro rfl
      exact ⟨b, hb, rfl⟩
  rw [lvl, dif_pos hne]
  simp [himg]

/-- A maximal-`lvl` element satisfying `P`, given any element satisfying `P`. -/
theorem exists_max_lvl {P : Finset Pos → Prop} :
    ∀ (l : List (Finset Pos)), (∃ x ∈ l, P x) →
      ∃ m ∈ l, P m ∧ ∀ a ∈ l, P a → lvl a ≤ lvl m := by
  intro l
  induction l with
  | nil =>
    rintro ⟨x, hx, _⟩
    cases hx
  | cons x xs ih =>
    rintro ⟨y, hy, hPy⟩
    by_cases hex : ∃ a ∈ xs, P a
    · obtain ⟨m, hm, hPm, hmax⟩ := ih hex
      by_cases hPx : P x
      · by_cases hle : lvl x ≤ lvl m
        · refine ⟨m, List.mem_cons_of_mem x hm, hPm, ?_⟩
          intro a ha hPa
          rcases List.mem_cons.mp ha with rfl | ha
          · exact hle
          · exact hmax a ha hPa
        · refine ⟨x, List.mem_cons.mpr (Or.inl rfl), hPx, ?_⟩
          intro a ha hPa
          rcases List.mem_cons.mp ha with rfl | ha
          · exact le_refl _
          · exact (hmax a ha hPa).trans (le_of_not_ge hle)
      · refine ⟨m, List.mem_cons_of_mem x hm, hPm, ?_⟩
        intro a ha hPa
        rcases List.mem_cons.mp ha with rfl | ha
        · exact absurd hPa hPx
        · exact hmax a ha hPa
    · rcases List.mem_cons.mp hy with rfl | hy'
      · refine ⟨y, List.mem_cons.mpr (Or.inl rfl), hPy, ?_⟩
        intro a ha hPa
        rcases List.mem_cons.mp ha with rfl | ha
        · exact le_refl _
        · exact absurd ⟨a, ha, hPa⟩ hex
      · exact absurd ⟨y, hy', hPy⟩ hex

/-- A minimal-`lvl` element of a nonempty list. -/
theorem exists_min_lvl :
    ∀ (l : List (Finset Pos)), l ≠ [] → ∃ m ∈ l, ∀ a ∈ l, lvl m ≤ lvl a := by
  intro l
  induction l with
  | nil => intro h; exact absurd rfl h
  | cons x xs ih =>
    intro _
    by_cases hxs : xs = []
    · subst hxs
      refine ⟨x, List.mem_cons.mpr (Or.inl rfl), ?_⟩
      intro a ha
      rcases List.mem_cons.mp ha with rfl | ha
      · exact le_refl _
      · cases ha
    · obtain ⟨m, hm, hmin⟩ := ih hxs
      by_cases hle : lvl m ≤ lvl x
      · refine ⟨m, List.mem_cons_of_mem x hm, ?_⟩
        intro a ha
        rcases List.mem_cons.mp ha with rfl | ha
        · exact hle
        · exact hmin a ha
      · refine ⟨x, List.mem_cons.mpr (Or.inl rfl), ?_⟩
        intro a ha
        rcases List.mem_cons.mp ha with rfl | ha
        · exact le_refl _
        · exact (le_of_not_ge hle).trans (hmin a ha)

/-- With no work remaining, everything is built. -/
theorem SchedInv.done {schematic : Finset Pos} {σ : State}
    (hs : SchedInv schematic [] σ) : σ.built = schematic := by
  refine Finset.Subset.antisymm hs.builtSub fun q hq => ?_
  by_contra hqb
  obtain ⟨T, hT, _⟩ := hs.cover q hq hqb
  cases hT

/-- **Progress, unconditional.** At any invariant state with work left, some conforming
move exists in full: an unlocked slice with a *clean* fitting shape below the feet,
satisfying the preemption inequality against every other reachable slice. The witness is
the maximal-level slice among the unlocked reachable ones — never an empty set, because a
minimal-level remaining slice is unlocked and cannot be waiting (its blockers would be
unbuilt strictly below the minimum) — and the preemption inequality holds outright
because a shape's support never rises above its own slice's level. -/
theorem SchedInv.progress {schematic : Finset Pos} {remaining : List (Finset Pos)}
    {σ : State} (hs : SchedInv schematic remaining σ) (hne : remaining ≠ []) :
    ∃ pre post T b sh, remaining = pre ++ T :: post ∧ Gates schematic σ.built T ∧ b ∈ T ∧
      ShapeFits schematic σ b sh ∧
      (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
      (sh.support b).y < σ.feet.y ∧
      (∀ T' ∈ pre ++ post, Gates schematic σ.built T' →
        Reach schematic σ T' σ.feet.y → Reach schematic σ T' (b.y + 1)) := by
  have hexR : ∃ m ∈ remaining, Gates schematic σ.built m ∧
      Reach schematic σ m σ.feet.y := by
    obtain ⟨m, hm, hmin⟩ := exists_min_lvl remaining hne
    have hgm' := hs.good m hm
    have hgm : Gates schematic σ.built m := by
      intro b hb q hq hgq
      by_contra hqb
      obtain ⟨T', hT', hqT'⟩ := hs.cover q hq hqb
      have hgT' := hs.good T' hT'
      obtain ⟨c₀, hc₀⟩ := hgT'.nonempty
      have h1 : lvl T' = c₀.y := lvl_eq hc₀ fun p hp => hgT'.level p hp c₀ hc₀
      have h2 : q.y = c₀.y := hgT'.level q hqT' c₀ hc₀
      have h3 : lvl m = b.y := lvl_eq hb fun p hp => hgm'.level p hp b hb
      have h4 := hmin T' hT'
      have h5 := gateBox_strictly_below hgq
      omega
    rcases hs.deliv m hm hgm with hR | hW
    · exact ⟨m, hm, hgm, hR⟩
    · exfalso
      obtain ⟨b'', hb'', sh'', hfit'', c, hc, q, hq, hgq, hqnb⟩ := hW
      obtain ⟨T', hT', hqT'⟩ := hs.cover q hq hqnb
      have hgT' := hs.good T' hT'
      obtain ⟨c₀, hc₀⟩ := hgT'.nonempty
      have h1 : lvl T' = c₀.y := lvl_eq hc₀ fun p hp => hgT'.level p hp c₀ hc₀
      have h2 : q.y = c₀.y := hgT'.level q hqT' c₀ hc₀
      have h3 : lvl m = b''.y := lvl_eq hb'' fun p hp => hgm'.level p hp b'' hb''
      have h4 := hmin T' hT'
      have h5 := gateBox_strictly_below hgq
      have h6 := Shape.cells_y_le hc
      omega
  obtain ⟨m, hm, ⟨hgm, hRm⟩, hmax⟩ := exists_max_lvl remaining hexR
  obtain ⟨b, hb, sh, hfit, hclean, hy⟩ := hRm
  obtain ⟨pre, post, hsplit⟩ := List.append_of_mem hm
  have hgood_m := hs.good m hm
  have hlm : lvl m = b.y := lvl_eq hb fun p hp => hgood_m.level p hp b hb
  refine ⟨pre, post, m, b, sh, hsplit, hgm, hb, hfit, hclean, hy, ?_⟩
  intro T' hT' hgT'' hR'
  have hT'mem : T' ∈ remaining := by
    rw [hsplit]
    rcases List.mem_append.mp hT' with h | h
    · exact List.mem_append.mpr (Or.inl h)
    · exact List.mem_append.mpr (Or.inr (List.mem_cons_of_mem m h))
  have h3 := hmax T' hT'mem ⟨hgT'', hR'⟩
  obtain ⟨b', hb', sh', hfit', hclean', hy'⟩ := hR'
  refine ⟨b', hb', sh', hfit', hclean', ?_⟩
  have h1 := Shape.support_y_le (sh := sh') b'
  have hgood' := hs.good T' hT'mem
  have h2 : lvl T' = b'.y := lvl_eq hb' fun p hp => hgood'.level p hp b' hb'
  omega

/-- **Any conforming strategy completes — no hypotheses.** The recursion never fixes
which conforming move is taken: `SchedInv.progress` supplies one, but `SchedInv.service`
accepts every one of them, so every sequence of choices drawn from the conforming set
reaches `built = schematic`. -/
theorem SchedInv.complete {schematic : Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (σ : State), remaining.length ≤ n →
      SchedInv schematic remaining σ →
      ∃ es σ', Run schematic (Inv schematic) σ es σ' ∧ σ'.built = schematic := by
  intro n
  induction n with
  | zero =>
    intro remaining σ hlen hs
    have hnil : remaining = [] := List.eq_nil_of_length_eq_zero (Nat.le_zero.mp hlen)
    subst hnil
    exact ⟨[], σ, .nil hs.inv, hs.done⟩
  | succ n ih =>
    intro remaining σ hlen hs
    by_cases hne : remaining = []
    · subst hne
      exact ⟨[], σ, .nil hs.inv, hs.done⟩
    · obtain ⟨pre, post, T, b, sh, hsplit, hgT, hbT, hfit, hclean, hdesc, hpre⟩ :=
        hs.progress hne
      subst hsplit
      obtain ⟨es₁, σ₁, run₁, hSI', hbuilt', hfeet'⟩ :=
        hs.service habove hgT hbT hfit hdesc hclean hpre
      have hlen' : (pre ++ post).length ≤ n := by
        simp only [List.length_append, List.length_cons] at hlen ⊢
        omega
      obtain ⟨es₂, σ₂, run₂, hfin⟩ := ih (pre ++ post) σ₁ hlen' hSI'
      exact ⟨es₁ ++ es₂, σ₂, run₁.append run₂, hfin⟩

/-- **Completion from the ground start, for the whole conforming class.** -/
theorem buildable_conforming (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (slices : List (Finset Pos))
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hcover : ∀ p ∈ schematic, ∃ S ∈ slices, p ∈ S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (start : Pos) (hstart : start.y = 0) :
    ∃ es σ', Run schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ' ∧ σ'.built = schematic :=
  SchedInv.complete habove slices.length slices ⟨∅, ∅, start⟩ le_rfl
    (SchedInv.init schematic habove slices hgood hcover hdisj start hstart)

/-! ## Completion: the level-monotone witness -/

/-- The induction along a level-sorted list of slices — the *witness* schedule for the
existence theorem, chosen because it discharges the side conditions that genuinely depend
on scheduling (the altitude condition and the pillar-cell gates). The invariants
themselves (`Inv`, `OpenSky`, `SchedInv.deliv`) never use the order. -/
theorem build_sorted (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) :
    ∀ (rest : List (Finset Pos)) (σ : State),
      (∀ S ∈ rest, GoodSlice schematic S) →
      List.Pairwise (fun A B => lvl A ≤ lvl B) rest →
      List.Pairwise (fun A B => Disjoint A B) rest →
      (∀ q ∈ schematic, q ∉ σ.built → ∃ S ∈ rest, q ∈ S) →
      (∀ S ∈ rest, ∀ p ∈ S, p ∉ σ.built) →
      σ.built ⊆ schematic →
      Inv schematic σ →
      0 ≤ σ.feet.y →
      (∀ p, p ∈ σ.built ∨ p ∈ σ.scaf → p.y < σ.feet.y) →
      (∀ S ∈ rest, ∀ b ∈ S, σ.feet.y ≤ b.y + 1) →
      ∃ es σ', Run schematic (Inv schematic) σ es σ' ∧ σ'.built = schematic := by
  intro rest
  induction rest with
  | nil =>
    intro σ _ _ _ hcover _ hsub hI _ _ _
    refine ⟨[], σ, .nil hI, Finset.Subset.antisymm hsub fun q hq => ?_⟩
    by_contra hqb
    obtain ⟨T, hT, _⟩ := hcover q hq hqb
    cases hT
  | cons S rest' ih =>
    intro σ hgood hsortlvl hdisj hcover hnew hsub hI hfeet0 hlow hfeetle
    obtain ⟨hgS, hgood'⟩ := List.forall_mem_cons.mp hgood
    obtain ⟨hlvlS, hsortlvl'⟩ := List.pairwise_cons.mp hsortlvl
    obtain ⟨hdisjS, hdisj'⟩ := List.pairwise_cons.mp hdisj
    have hShead : S ∈ S :: rest' := List.mem_cons.mpr (Or.inl rfl)
    obtain ⟨b₀, hb₀⟩ := hgS.nonempty
    have hlevel : ∀ p ∈ S, p.y = b₀.y := fun p hp => hgS.level p hp b₀ hb₀
    have hL0 : 0 ≤ b₀.y := habove b₀ (hgS.sub b₀ hb₀)
    -- everything below this level is already built (the witness order is level-monotone)
    have hbelow : ∀ q ∈ schematic, q.y < b₀.y → q ∈ σ.built := by
      intro q hq hqy
      by_contra hqb
      obtain ⟨T, hT, hqT⟩ := hcover q hq hqb
      rcases List.mem_cons.mp hT with rfl | hT'
      · exact absurd (hlevel q hqT) (by omega)
      · have hgT := hgood' T hT'
        obtain ⟨c₀, hc₀⟩ := hgT.nonempty
        have h1 : lvl T = c₀.y := lvl_eq hc₀ fun p hp => hgT.level p hp c₀ hc₀
        have h2 : q.y = c₀.y := hgT.level q hqT c₀ hc₀
        have h3 := hlvlS T hT'
        have h4 : lvl S = b₀.y := lvl_eq hb₀ hlevel
        omega
    have hair : ∀ p ∈ S, ¬ σ.solid p := by
      intro p hp hsol
      have hpy : p.y = b₀.y := hlevel p hp
      have hps : p ∈ schematic := hgS.sub p hp
      rcases hsol with h | h | h
      · have := habove p hps
        omega
      · exact hnew S hShead p hp h
      · exact hI.scafFree p h hps
    -- the plus gates, discharged by the witness order
    have hgates : ∀ p ∈ S, ∀ q ∈ schematic, gateBox p q → q ∈ σ.built := by
      intro p hp q hq hgq
      have h1 := gateBox_strictly_below hgq
      have h2 := hlevel p hp
      exact hbelow q hq (by omega)
    have hbelow_solid : ∀ q ∈ schematic, q.y < b₀.y → σ.solid q :=
      fun q hq hqy => Or.inr (Or.inl (hbelow q hq hqy))
    have hseed : ∃ b ∈ S, ∃ q, gateBox b q ∧ σ.solid q := by
      obtain ⟨b, hb, q, hgq, hor⟩ := hgS.seeded
      refine ⟨b, hb, q, hgq, ?_⟩
      rcases hor with h | h
      · exact Or.inl h
      · have h1 := gateBox_strictly_below hgq
        have h2 := hlevel b hb
        exact hbelow_solid q h (by omega)
    obtain ⟨b, hbS, sh, hfit⟩ := shape_exists schematic σ S hgates hgS.closed hseed
    have hdesc : (sh.support b).y < σ.feet.y := by
      rcases hfit.hsupp with h | h | h
      · omega
      · exact hlow _ (Or.inl h)
      · exact hlow _ (Or.inr h)
    have hcgate : ∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built := by
      intro c hc q hq hgq
      have h1 := gateBox_strictly_below hgq
      have h2 := Shape.cells_y_le hc
      have h3 := hlevel b hbS
      exact hbelow q hq (by omega)
    obtain ⟨es₁, σ₁, run₁, hbuilt₁, hfeet₁, hscafeq₁, -⟩ :=
      hfit.execute habove (fun _ hp => hgS.sub _ hp) hbS (hlevel b hbS) hlevel hair
        hgates hcgate hI hdesc
    have hscafsub₁ : σ.scaf ⊆ σ₁.scaf := fun p hp => hscafeq₁.symm ▸ hp
    have hscaf₁ : ∀ p ∈ σ₁.scaf, p ∈ σ.scaf ∨ (p ∉ schematic ∧ p.y ≤ b₀.y) :=
      fun p hp => Or.inl (hscafeq₁ ▸ hp)
    have hfeet₁y : σ₁.feet.y = b₀.y + 1 := by
      have := hlevel b hbS
      rw [hfeet₁]
      simp only [Pos.up_y]
      omega
    have hfeetle_S : σ.feet.y ≤ b₀.y + 1 := hfeetle S hShead b₀ hb₀
    -- re-establish the invariants for the tail and recurse
    obtain ⟨es₂, σ₂, run₂, hfinal⟩ := ih σ₁ hgood' hsortlvl' hdisj'
      (by -- cover
        intro q hq hqb
        rw [hbuilt₁] at hqb
        have h1 : q ∉ σ.built := fun h => hqb (Finset.mem_union_left _ h)
        have h2 : q ∉ S := fun h => hqb (Finset.mem_union_right _ h)
        obtain ⟨T, hT, hqT⟩ := hcover q hq h1
        rcases List.mem_cons.mp hT with rfl | hT'
        · exact absurd hqT h2
        · exact ⟨T, hT', hqT⟩)
      (by -- still-unbuilt
        intro T hT p hp
        rw [hbuilt₁]
        intro hmem
        rcases Finset.mem_union.mp hmem with h | h
        · exact hnew T (List.mem_cons.mpr (Or.inr hT)) p hp h
        · exact Finset.disjoint_left.mp (hdisjS T hT) h hp)
      (by -- built inside the schematic
        rw [hbuilt₁]
        exact Finset.union_subset hsub fun p hp => hgS.sub p hp)
      run₁.last_inv
      (by omega)
      (by -- all solids strictly below the feet
        intro p hp
        rw [hfeet₁y]
        rcases hp with h | h
        · rw [hbuilt₁] at h
          rcases Finset.mem_union.mp h with h | h
          · have := hlow p (Or.inl h)
            omega
          · have := hlevel p h
            omega
        · rcases hscaf₁ p h with h' | h'
          · have := hlow p (Or.inr h')
            omega
          · have h2 := h'.2
            have h3 := hlevel b hbS
            omega)
      (by -- feet at most one above every remaining slice
        intro T hT c hc
        have hgT := hgood' T hT
        obtain ⟨c₀, hc₀⟩ := hgT.nonempty
        have h1 : lvl T = c₀.y := lvl_eq hc₀ fun p hp => hgT.level p hp c₀ hc₀
        have h2 : c.y = c₀.y := hgT.level c hc c₀ hc₀
        have h3 := hlvlS T hT
        have h4 : lvl S = b₀.y := lvl_eq hb₀ hlevel
        omega)
    exact ⟨es₁ ++ es₂, σ₂, run₁.append run₂, hfinal⟩

/-- **Completion.** In the plus-proximity model with a teleporting (descent-only) return:
any finite schematic above the ground, partitioned into same-level adjacency-closed slices
each of whose gate box meets the ground or the schematic, is entirely buildable by a legal
gate-respecting run — slices placed whole, scaffolds only ever the one- or two-cell
pillars of the five shapes, every teleport a descent, and the invariant (gate soundness,
hence the open sky above every unplaced block) holding at every intermediate state. -/
theorem buildable (schematic : Finset Pos)
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (slices : List (Finset Pos))
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hcover : ∀ p ∈ schematic, ∃ S ∈ slices, p ∈ S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (start : Pos) (hstart : start.y = 0) :
    ∃ es σ', Run schematic
        (fun τ => Inv schematic τ ∧ OpenSky schematic τ) ⟨∅, ∅, start⟩ es σ' ∧
      σ'.built = schematic := by
  classical
  haveI : Std.Total (fun A B : Finset Pos => lvl A ≤ lvl B) := ⟨fun A B => le_total _ _⟩
  haveI : IsTrans (Finset Pos) (fun A B => lvl A ≤ lvl B) :=
    ⟨fun _ _ _ h₁ h₂ => le_trans h₁ h₂⟩
  have hperm : List.Perm (List.insertionSort (fun A B => lvl A ≤ lvl B) slices) slices :=
    List.perm_insertionSort _ slices
  have hsorted : List.Pairwise (fun A B => lvl A ≤ lvl B)
      (List.insertionSort (fun A B => lvl A ≤ lvl B) slices) :=
    List.pairwise_insertionSort _ slices
  obtain ⟨es, σ', hrun, hbuilt⟩ := build_sorted schematic habove
    (List.insertionSort (fun A B => lvl A ≤ lvl B) slices) ⟨∅, ∅, start⟩
    (fun S hS => hgood S (hperm.mem_iff.mp hS))
    hsorted
    ((hperm.pairwise_iff fun h => Disjoint.symm h).mpr hdisj)
    (fun q hq _ => by
      obtain ⟨S, hS, hqS⟩ := hcover q hq
      exact ⟨S, hperm.mem_iff.mpr hS, hqS⟩)
    (fun S _ p _ => Finset.notMem_empty p)
    (fun p hp => absurd hp (Finset.notMem_empty p))
    ⟨fun s hs => by rcases hs with h | h <;> exact absurd h (Finset.notMem_empty s),
      fun p hp => absurd hp (Finset.notMem_empty p)⟩
    (by show (0 : ℤ) ≤ start.y; omega)
    (fun p hp => by
      rcases hp with h | h <;> exact absurd h (Finset.notMem_empty p))
    (fun T hT c hc => by
      have h := habove c ((hgood T (hperm.mem_iff.mp hT)).sub c hc)
      show start.y ≤ c.y + 1
      omega)
  exact ⟨es, σ', hrun.weaken (fun τ hτ => ⟨hτ, hτ.openSky habove⟩), hbuilt⟩

/-! ## The wait order is well-founded: no dependency cycles

The four kinds of wait edges and their level behaviour — the argument that kills cycles:
a block waits on the schematic in its gate box (strictly below); a block waits on the
pillar cells of its shapes (at or below its own level — the one edge that can stay level,
and it crosses from block to scaffold only); a scaffold waits on the schematic in its own
gate box (strictly below — the `addScaffold` gate); an upper pillar cell waits on the one
beneath it (strictly below). Ranking a cell at twice its height plus one when it is a
block makes every edge strictly decreasing, so no chain of waits returns to its origin.
This is the termination measure for discharging progress with *waiting* pillars — the
model-side `dependSliceOnScaffold`. -/

/-- A node of the wait graph: a schematic block, or a scaffold cell. -/
inductive WaitNode where
  | block (p : Pos)
  | scaffold (p : Pos)

/-- The wait edges between nodes. -/
inductive Wait : WaitNode → WaitNode → Prop
  | blockGate {b q : Pos} (h : gateBox b q) : Wait (.block b) (.block q)
  | blockPillar {b c : Pos} {sh : Shape} (h : c ∈ sh.cells b) :
      Wait (.block b) (.scaffold c)
  | scaffoldGate {c q : Pos} (h : gateBox c q) : Wait (.scaffold c) (.block q)
  | scaffoldStack {c : Pos} : Wait (.scaffold c.up) (.scaffold c)

/-- Twice the height, plus one for blocks. -/
def WaitNode.rank : WaitNode → ℤ
  | .block p => 2 * p.y + 1
  | .scaffold p => 2 * p.y

/-- Every wait edge strictly lowers the rank: "slice before slice", "slice before
scaffold", and "scaffold before scaffold" all descend in height, and the only same-height
edge — a block waiting on a scaffold cell at its own level — descends across the
bipartition instead. -/
theorem Wait.rank_lt {a b : WaitNode} (h : Wait a b) : b.rank < a.rank := by
  cases h with
  | blockGate h =>
    have := gateBox_strictly_below h
    simp only [WaitNode.rank]
    omega
  | blockPillar h =>
    have := Shape.cells_y_le h
    simp only [WaitNode.rank]
    omega
  | scaffoldGate h =>
    have := gateBox_strictly_below h
    simp only [WaitNode.rank]
    omega
  | scaffoldStack =>
    simp only [WaitNode.rank, Pos.up_y]
    omega

/-- **No cycle of waits exists.** Transitively waiting on yourself is absurd, because the
rank strictly decreases along every edge. -/
theorem no_wait_cycle {a : WaitNode} (h : Relation.TransGen Wait a a) : False := by
  have hlt : ∀ {x y : WaitNode}, Relation.TransGen Wait x y → y.rank < x.rank := by
    intro x y hxy
    induction hxy with
    | single h => exact h.rank_lt
    | tail _ h ih => exact lt_trans h.rank_lt ih
  exact absurd (hlt h) (lt_irrefl _)

end PlusTeleport

#print axioms PlusTeleport.buildable
#print axioms PlusTeleport.SchedInv.service
#print axioms PlusTeleport.SchedInv.progress
#print axioms PlusTeleport.SchedInv.complete
#print axioms PlusTeleport.buildable_conforming
#print axioms PlusTeleport.no_wait_cycle
