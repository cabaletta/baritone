import RulesLemmas

/-!
# The rules of a conforming strategy

What the planner may do next. The strategy — which pending slice to serve, from which
stance, by which shape — is a black box; this file defines the *menu* it must draw
from, and nothing here names an order. Ordering the pending slices by level ("3d
printer order") is never an acceptable assumption, as a strategy or as an extra rule:
it trivializes every corridor argument and is not a build order the mod could ship.

* **The five delivery shapes** (`Shape`, `ShapeFits`): `direct`/`lateral`
  (`Planner.touchesSlice`) and `gap`/`diag1`/`diag2` (`Planner.diagonalPillar`), read
  uniformly — the player enters on the support, the pillar is jump-placed feet by feet.
  `Reach` is a clean shape entered at or below the feet (the preventive maxY guard);
  `Waiting` is suspension on a pillar blocker (the Java `dependSliceOnScaffold`).
* **The band flood** (`FloodReach`, the Java G-7 flood): per feet height, over columns,
  from the exterior inward; a not-yet-erased schematic cell at either body row blocks.
  Slices erase whole, round by round (`erasedUpTo`); a slice's first-contact round is
  its peel in that band (`HasPeel` — `SliceManager.stampBandPeels`), and its leave rank
  is the round the flood one band up first comes cardinally adjacent to the slice's
  footprint (`LeaveTouched`, `HasLeaveRank` — first contact of the escape plane of a
  player standing atop it).
* **The ledger** (`Charges`, `RankedAt`, and the `PeelSound*` generations ending in
  `PeelSoundB`): while a deeper slice still charges a band, what may be built there.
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
  climb-and-return choices, and every placement leaves all owed work reachable from
  the perch it forces.

Java counterpart: `SliceManager` (bands, peels, charges, floors, reservations) and
`Planner`'s serve loop. The superseded ledger generations (`PeelSound`, `PeelSoundE`)
stay because the tower proves theorems about each — the record of why every refinement
was forced.
-/

namespace Builder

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

/-- The shape is available at `b` in state `σ`: its support is solid and its pillar cells
are genuinely free. -/
structure ShapeFits (schematic : Finset Pos) (σ : State) (b : Pos) (sh : Shape) : Prop where
  hdir : sh.dirOK
  hsupp : σ.solid (sh.support b)
  hcells : ∀ c ∈ sh.cells b, freeCell schematic σ c

/-- **The re-lock, as ordinary lockedness — the whole content of `dependSliceOnScaffold`.**
A slice with a fitting shape one of whose pillar cells is owed and not standing FAILS the
ordinary `Gates` predicate. No plane test, no `Pillared` conjunct, no exemption arm: the
cell is in the block's pillar box, it is owed, and a fitting shape's cells are free
(`ShapeFits.hcells`, `freeCell`) hence not scaffolded — so the second gate population is
violated exactly as an unbuilt schematic gate violates the first. Java:
`slice.gates.add(scaffold); slice.gatesRemaining++; slice.unlocked = false`
(`SliceManager.java:981-983`) behind the cell `scaffoldOnto` chose
(`Planner.java:667-710`). -/
theorem gates_locked_of_owed_cell {schematic : Finset Pos} {σ : State}
    {T owed : Finset Pos} {b c : Pos} {sh : Shape}
    (hb : b ∈ T) (hfit : ShapeFits schematic σ b sh) (hc : c ∈ sh.cells b)
    (hco : c ∈ owed) : ¬ Gates schematic σ.built T owed σ.scaf :=
  Gates.not_of_owed hb hco (cells_mem_pillarBox hfit.hdir hc)
    (fun h => (hfit.hcells c hc).1 (Or.inr (Or.inr h)))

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

/-! ## Kind-sensitive Work proximity

Schematic and scaffold Works share scheduling, accessibility, descent, and return
rules, but not placement stances. A schematic Work may be placed from any cardinal side
stance, so a pending schematic cell protects its full two-high plus. A scaffold Work is
jump-only, so another Work need only stay out of the two cells directly above it. This is
exactly `SliceManager.addScaffold`: it gates a new scaffold on every pending schematic
slice in its full gate box, but on another scaffold only when that scaffold is directly
beneath it. -/

/-- Every standing Work respected the kind-sensitive airspace of pending Works.
`placed` contains standing schematic and scaffold cells. -/
def GateSoundW (schematicWorks scaffoldWorks placed : Finset Pos) : Prop :=
  ∀ s ∈ placed,
    (∀ q ∈ schematicWorks, gateBox s q → q ∈ placed) ∧
    (∀ q ∈ scaffoldWorks, (s = q.up ∨ s = q.up.up) → q ∈ placed)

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

/-- The pardoned configuration: at `T`'s leave band `y`, a feet-row dependent gated on
`T`. -/
def Excused (T U : Finset Pos) (y : ℤ) : Prop :=
  (∀ q ∈ T, q.y = y - 1) ∧ (∀ q ∈ U, q.y = y) ∧ ∃ b ∈ U, ∃ t ∈ T, gateBox b t

/-- The peel invariant, excuse-carrying: every depth inversion between a built slice and
a pending charge is the pardoned configuration. -/
def PeelSoundE (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State) : Prop :=
  ∀ W ∈ slices, (∀ q ∈ W, q ∈ σ.built) →
    ∀ y r, RankedAt Ext schematic slices y W r →
      ∀ U ∈ remaining, ∀ d, Charges Ext schematic slices y U d →
        d ≤ r ∨ Excused W U y

/-- Eligibility modulo the excuse: `p ≥ releasedFloor` in every band ranking `T`, after
dropping the pardoned entries. -/
def PeelEligibleE (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (T : Finset Pos) : Prop :=
  ∀ y r, RankedAt Ext schematic slices y T r →
    ∀ U ∈ remaining, U ≠ T → ∀ d, Charges Ext schematic slices y U d →
      d ≤ r ∨ Excused T U y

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

/-- The body invariant: for every built slice and every band its body meets, no pending
charge is deeper. Ties never bind: the round-`d` flood assumes every rank-`d` column
still blocks, so a built tied cell closes no corridor a pending charge protects —
neither the drain's escape at its own rank nor a shallower ring's entry strictly
inside it. What a tie CAN do is complete a dangerously held ring's support row (the
fortress seal shells, `fortress.py`), and that is the reservation's job (`Reserved`),
caught support by support rather than by a band-wide floor. -/
def PeelSoundB (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State) : Prop :=
  ∀ W ∈ slices, (∀ q ∈ W, q ∈ σ.built) →
    ∀ y r, HasPeel Ext schematic slices y W r →
      ∀ U ∈ remaining, ∀ d, Charges Ext schematic slices y U d → d ≤ r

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
into a proximity unlock with the stance on the seed — `peel_continue`.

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
theorem (`peel_wake`): while the drain pends, its deeper leave charge floors every
placement meeting the head band (`PeelSoundB`), so the ring's own touch corridor —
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

/-- Completing a drain parks the player exactly one level below its target slice:
every drain cell is two below the target, and placement ends at that cell's `up`.
This is the precise altitude behind Java's above-feet peel-release branch. -/
theorem Drains.target_one_above_perch
    {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {R U : Finset Pos} {w : Pos}
    (h : Drains Ext schematic slices R U) (hw : w ∈ U) :
    lvl R = w.up.y + 1 := by
  obtain ⟨r, d, hr, hlev, hd, hrd⟩ := h
  have hwy := hlev w hw
  simp only [Pos.up_y]
  omega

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

/-- `T` is *frozen*: some ring is dangerously held via a drain other than `T`, keeps
its last unbuilt direct supports — at least one — inside `T`, and carries no wake. The
reservation forbids placing `T`, so `T` imposes no altitude claim; pinning the player
on work the rules forbid placing would deadlock against the drain's own chain. It
thaws when the ring's last foreign drain completes, landing at the ring's underside
plane — exactly `T`'s own level, since `T`'s reserve cells put `T` one level below
the ring. -/
def Frozen (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (built : Finset Pos) (T : Finset Pos) :
    Prop :=
  ∃ R ∈ remaining, R ≠ T ∧
    (∃ U ∈ remaining, U ≠ T ∧ Drains Ext schematic slices R U) ∧
    (∃ b ∈ R, ∃ c, inPlus b c ∧ c.down ∈ schematic ∧ c.down ∉ built ∧ c.down ∈ T) ∧
    (∀ b ∈ R, ∀ c, inPlus b c → c.down ∈ schematic → c.down ∉ built → c.down ∈ T) ∧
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
outstanding charges, never by history — and `mount`/`mount_lateral` step from the band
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

/-- The slice is *ripe*: a clean fitting shape together with a full walk-run placing
the slice from the current state — the wake form the head-band revival constructs
(`peel_wake`), consumed the moment the strategy picks the slice, and superseded by
band monotonicity the moment any other conforming choice lifts the feet back over its
approach. -/
def Ripe (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State)
    (T : Finset Pos) : Prop :=
  ∃ b ∈ T, ∃ sh, ShapeFits schematic σ b sh ∧
    (∀ c ∈ sh.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built) ∧
    (sh.support b).y < σ.feet.y ∧
    ∃ (es : List Event) (σ' : State),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = σ.built ∪ T ∧ σ'.feet = b.up ∧ σ'.scaf = σ.scaf ∧ blocky es

/-- **The anchored no-strand guard, per slice.** Every unbuilt block of `T` is
`AccessibleFrom` the state's own feet, the landing menu the unbuilt schematic — the
conformance checker's `strandReason`, in the model's movement vocabulary. Judged at a
post-placement state (feet atop the fresh block, `Conforming.preempt`'s wide arm), it
says exactly "placing that block strands nothing": the reunion invariant the Java
planner maintains (`Navmesh.descentThreat`). Judged at the current state
(`WalkSched.deliv`'s access arm and `Conforming.below`'s wide arm), it says the player
can genuinely go there now — and `access_serve_slice` executes it. -/
def AccessAll (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (σ : State)
    (T : Finset Pos) : Prop :=
  ∀ w ∈ T, w ∉ σ.built →
    AccessibleFrom Ext schematic σ {q | q ∈ schematic ∧ q ∉ σ.built} σ.feet w

/-- A conforming choice — one entry of the menu the black-box strategy picks from.
Exactly the Java's rules; nothing here may be strengthened to ease a proof. The two
positional guards each carry a reunion arm: the chosen slice is entered at or below the
feet *or* is accessible from them by climb-and-return (`below` — the Java serve loop's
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
