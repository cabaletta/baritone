import Strategy

/-!
# The conformance checker: Java planner traces vs the conforming menu

An executable, computable mirror of `Strategy.lean`'s conforming menu, run over traces
dumped by the Java `PlanValidator` (PLAN §13, "The Lean⇄Java conformance harness",
Tier 2). A trace is a validated plan: terrain, schematic, start, and the placement
sequence. The checker maps it into the model (terrain top ↦ the ground plane at
`y < 0`) and replays it **block by block**: the state is the set of placed cells, the
finished slices are derived (a slice is finished when its last cell lands, pending
while any cell is unbuilt), and every block is judged against the menu at the true
built world of that instant. The full positional serve check runs at a slice's FIRST
block — the strategy's decision point, where the Java unlocked and picked it: a fitting
clean shape below the feet that preserves every other unlocked slice's reach (the
preemption guard) with a live entry corridor (return, continuation, or the gap wake).
The LEDGER menu — gates complete, peel-eligible (no deeper pending charge), respecting
the direct-support reservation — is rechecked at EVERY block against the current
built-set. Gates and eligibility persist (the ledger menu never shrinks), so their
per-block recheck is a formality; the reservation — the one designed
non-monotone rule, `Frozen` being exactly the hand-off of a ring's last direct supports
to a begun slice — is the substantive per-block guarantee (the span audit only rechecked
it at completions). A slice's within-slice order is unconstrained; a trace whose slices
interleave (blocks of different slices interspersed) is flagged `INTERLEAVED`.

**What a pass means is a theorem, not a reading.** `proof/Reflect.lean` writes this
file's two loops out as structural recursions (`mbody`/`movementReplay_eq` for the
movement pass, `obody`/`orderReplay_eq` for the order pass — the same computations,
equated case by case by `rfl`), and the tower through `proof/Composition.lean`
concludes, from acceptance alone (`TraceSoundness.lean`): an accepted trace renders as
a legal, walk-justified run of `Rules.lean`'s physics from the trace's own start that
builds EXACTLY the schematic and leaves no scaffold standing
(`accepted_trace_builds_the_schematic`); every schematic placement, mid-burst included,
is a `BlockItem` of the proven menu at a state the run visits
(`accepted_trace_on_the_menu`); and from every placement's state the rest of the
schematic is still completable by the proven strategy (`accepted_trace_never_stuck`).
The ingestion contract in front of the replay (`ingestOk`: one terrain plate on the
ground row, the start standing on it) is what puts every accepted trace inside those
theorems' domain — a violation is `.skip`ped as an input-contract failure, never
judged. Editing this file invalidates that reading along with the recorded corpus
sweep: re-run both, per `OUTLINE.md`'s operational notes, before recording a new pin.

**Soundness only.** Every check here answers "was this ACTION on the proven menu"; nothing
answers "did Java offer everything it could have". Completeness is a claim about Java's
chooser, and the model has no proposition for it to reflect — the menu theorems quantify
over conforming items, they do not assert that an implementation enumerates them. The
operative completeness check is Java's own and always was: `Planner.solve` throws
`plan ended with N blocks unplaced` the moment its menu dries up, which ~100k fuzz worlds
exercise on every run. So the trace no longer carries Java's imprinted registry at all,
and the checker's verdict never depends on Java's bookkeeping being faithful — only on the
world, the recorded actions, and the model's rules. Every judgment below is reconstructed
from the built set: what is legal is decided here, not read off Java's word for it.

Scaffolding arrives as an explicit two-stage record and is judged as ONE act. A `K`
line is the `scaffoldOnto` or forced-proximity commitment (target block, exact shape,
bottom-up cells) emitted at selection time; an `A` line abandons a committed column.
Java executes a committed pillar as one atomic bundle (`placePillarBundle`), and the
checker enforces exactly that shape — the burst atom: the scaffold cells rise
bottom-up through their staged gates on the burst's OWN column, the burst serves
exactly its column's target, nothing moves the player between the serve and the
closing vanishings, and every cell is broken again before the next act. The whole act
is judged at its opening state — where the held no-strand guard, the delivery window
and the braid anchor rule discharge — and the menu questions a scaffold-free serve
answers (the entry seal, the untouched reserve) are asked of a burst's served block at
that same state.

Trace mapping notes (PLAN §13):
* Terrain: the model's ground is the infinite plane below `y = 0`. A trace maps iff
  every terrain cell lies strictly below every schematic cell (shift by terrain top
  + 1); anything else is `SKIP`ped with a reason. The infinite plane can only widen
  the menu relative to Java's finite slab — safe for a membership check.
* Feet: each placement line carries the Java superposition's honest level - the max of
  the escape guarantee and the highest owed work's approach - TOGETHER WITH its escape
  certificate, the witness chain (exit stance whose plane floods to the exterior,
  landing corridor at or below it and itself open, move by walk connectivity, at-feet
  jump bonuses) that the movement pass verifies link by link against the built world
  of that instant. The checker judges its positional side-conditions at that plane,
  which is therefore a verified fact, not a declaration.
* Movement: the trace also carries the full movement script (walks, returns), and a
  separate block-granular pass re-validates every step against the exact built set,
  partial slices included - walks by the navmesh's exact move repertoire, placements
  by the stance repertoire, each return's exit and entry corridors flood-checked to
  the exterior from the player's ACTUAL stances. Nothing positional is taken on
  Java's word there; the feet hint above is the order pass's superposition plane,
  whose attainability the movement pass's verified script backs concretely.
-/

namespace Conformance

structure C3 where
  x : Int
  y : Int
  z : Int
deriving BEq, Hashable, DecidableEq, Inhabited

abbrev Col := Int × Int

def dirs : List (Int × Int) := [(1, 0), (-1, 0), (0, 1), (0, -1)]

def C3.str (p : C3) : String := s!"({p.x},{p.y},{p.z})"

def C3.down (p : C3) (k : Int := 1) : C3 := ⟨p.x, p.y - k, p.z⟩

def C3.side (p : C3) (d : Int × Int) : C3 := ⟨p.x + d.1, p.y, p.z + d.2⟩

def C3.plusCells (b : C3) : List C3 := b :: dirs.map (b.side ·)

def C3.gateCells (b : C3) : List C3 :=
  b.plusCells.flatMap fun c => [c.down 1, c.down 2]

def intRange (a b : Int) : List Int :=
  (List.range (b - a + 1).toNat).map fun k => a + (k : Int)

/-- The minimum of a projection over a NON-EMPTY array, seeded at the first element — a
true minimum, never a sentinel bound. Every caller sits behind a non-emptiness guard
(the checker skips an empty schematic, and a terrain fold runs only under its own
`isEmpty` test), so the 0 of the empty arm is never consulted. -/
def minProj (a : Array C3) (f : C3 → Int) : Int :=
  match a[0]? with
  | some c => a.foldl (fun m x => min m (f x)) (f c)
  | none => 0

/-- `minProj`'s max twin: the maximum of a projection over a non-empty array. -/
def maxProj (a : Array C3) (f : C3 → Int) : Int :=
  match a[0]? with
  | some c => a.foldl (fun m x => max m (f x)) (f c)
  | none => 0

structure Wld where
  schem : Std.HashSet C3
  x0 : Int
  x1 : Int
  z0 : Int
  z1 : Int
  slices : Array (Array C3)
  lvl : Array Int
  sliceOf : Std.HashMap C3 Nat

/-- Absorb one scanned cell's four side neighbours into the component being grown.
Exactly the body of the slicer's inner `for d in dirs`: a `foldl` over the two mutable
fields, in the same order, reading the `seen` each earlier direction left. -/
def compAbsorb (schem : Std.HashSet C3) (q : C3)
    (st : Std.HashSet C3 × Array C3) : Std.HashSet C3 × Array C3 :=
  dirs.foldl (fun acc d =>
    let n := q.side d
    if schem.contains n && !acc.1.contains n then (acc.1.insert n, acc.2.push n)
    else acc) st

/-- The component scan, structurally recursive on `fuel`. Every push adds a cell to
`seen`, which never shrinks and holds nothing but schematic cells and the outer loop's own
starts, so a component can never outgrow `schem.size + cells.size`; `components` passes
that plus one and the fuel can never bind. Structural recursion rather than a `while` with
a measure, for the same reason as `floodScan`: it hands the reflection proof an induction
principle and equation lemmas for free, and compiles to the same loop. -/
def compScan (schem : Std.HashSet C3) :
    Nat → Std.HashSet C3 → Array C3 → Nat → Std.HashSet C3 × Array C3
  | 0, seen, comp, _ => (seen, comp)
  | fuel + 1, seen, comp, i =>
    if h : i < comp.size then
      let (seen', comp') := compAbsorb schem comp[i] (seen, comp)
      compScan schem fuel seen' comp' (i + 1)
    else (seen, comp)

/-- The schematic's 4-connected components in the xz-plane. `compAbsorb` moves by
`C3.side` only, so a component never leaves its own level — `components_single_level`. -/
def components (cells : Array C3) (schem : Std.HashSet C3) : Array (Array C3) := Id.run do
  let fuel := schem.size + cells.size + 1
  let mut seen : Std.HashSet C3 := ∅
  let mut out : Array (Array C3) := #[]
  for c in cells do
    if seen.contains c then
      continue
    let (seen', comp) := compScan schem fuel (seen.insert c) #[c] 0
    seen := seen'
    out := out.push comp
  return out

def mkWld (cells : Array C3) : Wld := Id.run do
  let mut schem : Std.HashSet C3 := ∅
  for c in cells do
    schem := schem.insert c
  let xs := cells.map (·.x)
  let zs := cells.map (·.z)
  let x0 := (xs.foldl min xs[0]!) - 2
  let x1 := (xs.foldl max xs[0]!) + 2
  let z0 := (zs.foldl min zs[0]!) - 2
  let z1 := (zs.foldl max zs[0]!) + 2
  let slices := components cells schem
  let mut sliceOf : Std.HashMap C3 Nat := ∅
  for i in [0:slices.size] do
    for q in slices[i]! do
      sliceOf := sliceOf.insert q i
  return ⟨schem, x0, x1, z0, z1, slices, slices.map (fun S => S[0]!.y), sliceOf⟩

def Wld.inBox (w : Wld) (c : Col) : Bool :=
  w.x0 ≤ c.1 && c.1 ≤ w.x1 && w.z0 ≤ c.2 && c.2 ≤ w.z1

/-- Java's two schematic-only constructor facts, evaluated on the executable slices. -/
def Wld.oneBottom (w : Wld) : Bool :=
  (List.range w.slices.size).countP (fun i =>
    (w.slices[i]!).all fun b =>
      b.gateCells.all fun q => !w.schem.contains q) == 1

/-- The terrain-facing solve filter after shifting the terrain top to `y = -1`.
Only a slice with no schematic gate is constrained; a long connected overhang may
contain arbitrarily many individually unsupported cells. -/
def Wld.bottomSupported (w : Wld) : Bool :=
  (List.range w.slices.size).all fun i =>
    let S := w.slices[i]!
    let noGate := S.all fun b => b.gateCells.all fun q => !w.schem.contains q
    !noGate || S.all fun b => b.y == 0

/-- Absorb one scanned column's four neighbours. Exactly the body of the BFS's inner
`for d in dirs`: a `foldl` over the two mutable fields, in the same order, reading the
`reached` each earlier direction left. -/
def floodAbsorb (w : Wld) (blocked : Col → Bool) (c : Col)
    (st : Std.HashSet Col × Array Col) : Std.HashSet Col × Array Col :=
  dirs.foldl (fun acc d =>
    let n : Col := (c.1 + d.1, c.2 + d.2)
    if !acc.1.contains n && w.inBox n && !blocked n then
      (acc.1.insert n, acc.2.push n)
    else acc) st

/-- The BFS scan, structurally recursive on `fuel`. Every iteration advances `i` by one
and `i` halts at `queue.size`, so any `fuel` past the queue's final length runs the same
scan as an unbounded `while` — `floodBy` passes the box volume plus one, and the queue
never exceeds the box because every push is guarded by `inBox` and by `reached`.
Structural recursion rather than a `while` with a measure: it is the shape that hands the
reflection proof an induction principle and equation lemmas for free, and it compiles to
the same loop. -/
def floodScan (w : Wld) (blocked : Col → Bool) :
    Nat → Std.HashSet Col → Array Col → Nat → Std.HashSet Col
  | 0, reached, _, _ => reached
  | fuel + 1, reached, queue, i =>
    if h : i < queue.size then
      let (reached', queue') := floodAbsorb w blocked queue[i] (reached, queue)
      floodScan w blocked fuel reached' queue' (i + 1)
    else reached

/-- The columns of the padded box, an upper bound on the BFS queue. -/
def boxVolume (w : Wld) : Nat := (w.x1 - w.x0 + 1).toNat * (w.z1 - w.z0 + 1).toNat

/-- Generic band BFS over columns from the exterior boundary ring (`extOf`: every
column beyond the schematic's xz-bounds; the padded ring represents it); a column is
blocked iff `blocked` says so. -/
def floodBy (w : Wld) (blocked : Col → Bool) : Std.HashSet Col := Id.run do
  let mut reached : Std.HashSet Col := ∅
  let mut queue : Array Col := #[]
  for x in intRange w.x0 w.x1 do
    for z in [w.z0, w.z1] do
      if !reached.contains (x, z) then
        reached := reached.insert (x, z)
        queue := queue.push (x, z)
  for z in intRange w.z0 w.z1 do
    for x in [w.x0, w.x1] do
      if !reached.contains (x, z) then
        reached := reached.insert (x, z)
        queue := queue.push (x, z)
  return floodScan w blocked (boxVolume w + 1) reached queue 0

/-- The static band flood at feet height `y` with `erased` cells see-through
(`FloodReach`). -/
def flood (w : Wld) (y : Int) (erased : Std.HashSet C3) : Std.HashSet Col :=
  floodBy w fun c =>
    [y, y + 1].any fun yy =>
      let q : C3 := ⟨c.1, yy, c.2⟩
      w.schem.contains q && !erased.contains q

/-- The live walk at feet height `y` over the built set (`openCol` corridors). -/
def liveReach (w : Wld) (built : Std.HashSet C3) (y : Int) : Std.HashSet Col :=
  floodBy w fun c =>
    [y, y + 1].any fun yy => built.contains ⟨c.1, yy, c.2⟩

structure Band where
  peel : Std.HashMap Nat Nat
  eras : Array (Std.HashSet C3)

/-- The candidate slices of band `y`: those sitting in one of the band's two rows. -/
def bandCand (w : Wld) (y : Int) : List Nat :=
  (List.range w.slices.size).filter fun i => w.lvl[i]! == y || w.lvl[i]! == y + 1

/-- One peel round: the still-unstamped candidates the flood at erasure `E` first
touches — a reached column cardinally adjacent to one of the slice's columns in the
band's two rows. -/
def bandRound (w : Wld) (y : Int) (cand : List Nat) (peel : Std.HashMap Nat Nat)
    (E : Std.HashSet C3) : List Nat :=
  let reach := flood w y E
  cand.filter fun i =>
    !peel.contains i &&
    (w.slices[i]!).any fun q =>
      (q.y == y || q.y == y + 1) &&
      dirs.any fun d => reach.contains (q.x + d.1, q.z + d.2)

/-- The peel loop, structurally recursive on `fuel`. Every round that stamps anything
stamps at least one previously unstamped candidate, and the stamped set never leaves
`cand`, so `cand.length` rounds exhaust the candidates and the next round is empty:
`mkBand` passes `cand.length + 1` and the fuel can never bind. Structural recursion
rather than a `while` with a measure, for the same reason as `floodScan`. -/
def bandScan (w : Wld) (y : Int) (cand : List Nat) :
    Nat → Std.HashMap Nat Nat → Array (Std.HashSet C3) → Std.HashSet C3 → Nat → Band
  | 0, peel, eras, _, _ => ⟨peel, eras⟩
  | fuel + 1, peel, eras, E, p =>
    let newly := bandRound w y cand peel E
    if newly.isEmpty then ⟨peel, eras⟩
    else
      let peel' := newly.foldl (fun m i => m.insert i p) peel
      let E' := newly.foldl (fun s i => (w.slices[i]!).foldl (fun s q => s.insert q) s) E
      bandScan w y cand fuel peel' (eras.push E') E' (p + 1)

/-- Whole-slice erasure rounds: peels are first-touch rounds (`HasPeel`), `eras[k]` is
the cells erased before round `k` (`erasedUpTo`). -/
def mkBand (w : Wld) (y : Int) : Band :=
  let cand := bandCand w y
  bandScan w y cand (cand.length + 1) ∅ #[∅] ∅ 0

structure Data where
  w : Wld
  bands : Std.HashMap Int Band
  leaves : Std.HashMap (Int × Nat) Nat
def Data.hasPeel (D : Data) (y : Int) (i : Nat) : Option Nat :=
  (D.bands.get? y).bind fun b => b.peel.get? i

def Data.erasedUpTo (D : Data) (y : Int) (k : Nat) : Std.HashSet C3 :=
  match D.bands.get? y with
  | some b => b.eras[min k (b.eras.size - 1)]!
  | none => ∅

/-- First round whose flood touches slice `i`'s footprint — reaches a column cardinally
adjacent to one of its columns (`HasLeaveRank`). -/
def leaveRankOf (w : Wld) (b : Band) (y : Int) (i : Nat) : Option Nat := Id.run do
  for d in List.range (b.eras.size + 1) do
    let E := b.eras[min d (b.eras.size - 1)]!
    let reach := flood w y E
    if (w.slices[i]!).any fun q =>
        dirs.any fun dd => reach.contains (q.x + dd.1, q.z + dd.2) then
      return some d
  return none

/-- The charge of pending slice `j` in band `y` — reach form at its own level, leave
form one below (`Charges`). Returns `(rank, isLeaveForm)`. -/
def Data.chargeOf (D : Data) (y : Int) (j : Nat) : Option (Nat × Bool) :=
  if D.w.lvl[j]! == y then (D.hasPeel y j).map ((·, false))
  else if D.w.lvl[j]! == y - 1 then (D.leaves.get? (y, j)).map ((·, true))
  else none

def mkData (w : Wld) : Data := Id.run do
  let mut ys : Std.HashSet Int := ∅
  for l in w.lvl do
    ys := (ys.insert (l - 1)).insert l |>.insert (l + 1)
  let mut bands : Std.HashMap Int Band := ∅
  for y in ys do
    bands := bands.insert y (mkBand w y)
  let mut leaves : Std.HashMap (Int × Nat) Nat := ∅
  for i in [0:w.slices.size] do
    let y := w.lvl[i]! + 1
    match bands.get? y with
    | none => pure ()
    | some b =>
      match leaveRankOf w b y i with
      | some d => leaves := leaves.insert (y, i) d
      | none => pure ()
  return ⟨w, bands, leaves⟩

-- ---- the menu checks (ports of Strategy.lean's predicates) ----

def solid (built : Std.HashSet C3) (p : C3) : Bool := p.y < 0 || built.contains p

structure Shp where
  name : String
  supp : C3
  cells : List C3
  approach : Int

/-- The five delivery shapes of `Shape`/`approachY`. -/
def shapes (b : C3) : List Shp :=
  ⟨"direct", b.down 1, [], b.y⟩ :: ⟨"gap", b.down 2, [b.down 1], b.y⟩ ::
  dirs.flatMap fun d =>
    [⟨"lateral", b.side d, [], b.y + 1⟩,
     ⟨"diag1", (b.side d).down 1, [b.side d], b.y⟩,
     ⟨"diag2", (b.side d).down 2, [(b.side d).down 1, b.side d], b.y⟩]

/-- May a gap scaffold under `b` ever be broken again (`Planner.gapEverBreakable`)? The
burst buries it - the served block lands on top of it, its base is solid below - so the
only breaking stance is the sneak off the block's own top, which needs one cardinal
direction air at the block's side and at that side's down. Both cells are decidable here:
anything solid now stays solid, a same-level schematic side is a slice-mate the burst
never sees placed, and a schematic side-down sits in the block's own gate box and is BUILT
by the time the block places - so it is the SIDE-DOWN that carries the schematic conjunct.
A gap with no such direction is entombed the instant it is stood on, so Java never offers
it and the diagonal shapes carry the slice instead. -/
def gapBreakable (schem : Std.HashSet C3) (built : Std.HashSet C3) (b : C3) : Bool :=
  dirs.any fun d =>
    !solid built (b.side d) && !solid built (b.side d).down &&
      !schem.contains (b.side d).down

/-- The shape is available at `b`: its support solid, its pillar cells free of the built
world and of the schematic, and - for the buried `gap` cell alone - a breaking stance that
still exists. The other four shapes stand beside their block and vanish through its own
open sky, so they owe nothing; the gap record's block is the cell two above its support. -/
def fits (schem : Std.HashSet C3) (built : Std.HashSet C3) (sh : Shp) : Bool :=
  solid built sh.supp && (sh.cells.all fun c => !solid built c && !schem.contains c) &&
    (sh.name != "gap" || gapBreakable schem built (sh.supp.down (-2)))

def cleanSh (w : Wld) (built : Std.HashSet C3) (sh : Shp) : Bool :=
  sh.cells.all fun c => c.gateCells.all fun q => !w.schem.contains q || built.contains q

def gatesOk (w : Wld) (built : Std.HashSet C3) (i : Nat) : Bool :=
  (w.slices[i]!).all fun b => b.gateCells.all fun q => !w.schem.contains q || built.contains q

/-- Does `j`'s charge in band `y` forbid rank `r`? Any charge strictly deeper than `r`
blocks; ties never do (`PeelEligibleB` — the round-`d` flood already routes around
every tied column, and completing a held ring's support row at a tie is the
reservation's business, not the floor's). -/
def Data.chargeBlocks (D : Data) (y : Int) (j : Nat) (r : Nat) : Bool :=
  match D.chargeOf y j with
  | none => false
  | some (d, _) => r < d

def Data.eligible (D : Data) (i : Nat) (pending : List Nat) : Bool :=
  [D.w.lvl[i]!, D.w.lvl[i]! - 1].all fun y =>
    match D.hasPeel y i with
    | none => true
    | some r => pending.all fun j => j == i || !D.chargeBlocks y j r

def Data.waiting (D : Data) (built : Std.HashSet C3) (i : Nat) : Bool :=
  (D.w.slices[i]!).any fun b =>
    !built.contains b &&
    (shapes b).any fun sh => fits D.w.schem built sh && !cleanSh D.w built sh

def Data.walkReach (D : Data) (built : Std.HashSet C3) (i : Nat) (h : Int) : Bool :=
  (D.w.slices[i]!).any fun b =>
    !built.contains b &&
    (shapes b).any fun sh =>
      fits D.w.schem built sh && cleanSh D.w built sh && sh.approach ≤ h

def Data.drains (D : Data) (iR iU : Nat) : Bool :=
  D.w.lvl[iU]! == D.w.lvl[iR]! - 2 &&
  match D.hasPeel (D.w.lvl[iR]! - 1) iR, D.leaves.get? (D.w.lvl[iR]! - 1, iU) with
  | some r, some d => r < d
  | _, _ => false

/-- The unified plus-column seed (`GapSeeded`): some column of a ring block's plus,
flood-walked at erasure `r + 1`, free at stance height, schematic-or-ground-supported
two below. -/
def Data.gapSeeded (D : Data) (iR : Nat) : Bool :=
  let y := D.w.lvl[iR]! - 1
  match D.hasPeel y iR with
  | none => false
  | some r =>
    let reach := flood D.w y (D.erasedUpTo y (r + 1))
    (D.w.slices[iR]!).any fun x =>
      x.plusCells.any fun c =>
        reach.contains (c.x, c.z) && !D.w.schem.contains (c.down 1) &&
          (D.w.schem.contains (c.down 2) || (c.down 2).y < 0)

/-- The ring's unbuilt DIRECT supports (`ReserveFor`'s reserve cells): schematic
cells one below its plus-dilated footprint. Only these carry reservations — a direct
reserve sits at `lvl R - 1`, strictly above every drain, so freezes bottom out by
level (`bottom_thaw`). -/
def Data.unbuiltDirectGates (D : Data) (built : Std.HashSet C3) (iR : Nat) : List C3 :=
  ((D.w.slices[iR]!).toList.flatMap fun b => b.plusCells.map (·.down 1)).filter fun q =>
    D.w.schem.contains q && !built.contains q

/-- `SliceManager.reserveFrozen`, slice-granular: a WHOLLY-UNSTARTED candidate that is a
dangered unseeded ring's LAST UNSTARTED direct gate — it owns an unbuilt reserve cell, and
every other unbuilt reserve cell's owner has begun ("a started slice is committed, its
blocks will complete"). Begun gates' unbuilt cells do not defeat the freeze. -/
def Data.frozen (D : Data) (built : Std.HashSet C3) (i : Nat) (pending : List Nat) : Bool :=
  let T := D.w.slices[i]!
  T.all (fun q => !built.contains q) &&
  pending.any fun iR =>
    iR != i &&
    (let ug := D.unbuiltDirectGates built iR
     ug.any (fun q => T.any (· == q)) &&
     ug.all (fun q => T.any (· == q) ||
       (match D.w.sliceOf.get? q with
        | some j => (D.w.slices[j]!).any (fun r => built.contains r)
        | none => false)) &&
     !D.gapSeeded iR &&
       pending.any fun iU => iU != i && iU != iR && D.drains iR iU)

def Data.reserveOk (D : Data) (built : Std.HashSet C3) (i : Nat) (pending : List Nat) : Bool :=
  let T := D.w.slices[i]!
  pending.all fun iR =>
    iR == i ||
    !(pending.any fun iU => iU != i && iU != iR && D.drains iR iU) ||
    (D.unbuiltDirectGates built iR).any (fun q => !T.any (· == q)) ||
    D.gapSeeded iR

/-- The executable `SealedOn`: a pending slice lies one or two planes over the
columns of another pending slice that has already begun. Such a slice is deliberately
not registered as Java work until the blocker completes. -/
def Data.sealed (D : Data) (begun : Std.HashSet Nat) (i : Nat)
    (pending : List Nat) : Bool :=
  pending.any fun j =>
    j != i && begun.contains j &&
      (D.w.slices[i]!).any fun p =>
        (D.w.slices[j]!).any fun q => q == p.down 1 || q == p.down 2

/-- The wide `SealedOn`, executable — the braid's sealed suspension in the gate-box form
(`Braid.SealedOn`): some schematic gate cell of slice `i` is owned by a DIFFERENT pending
slice that has already begun. The cell itself need not be built (`Begun` is the owner's
state, not the cell's). `sealed` is its own-column arm and `javaGatesOk` its pending-owner
reading; this is the exact form, both polarities (`Reflect.sealedWide_iff`), and it keys
the delivery tests' unseal family: a slice sealed at the pre-placement state and unsealed
at the post-placement state owes a delivery arm (`BraidConforming.unseals`). -/
def Data.sealedWide (D : Data) (begun : Std.HashSet Nat) (i : Nat)
    (pending : List Nat) : Bool :=
  (D.w.slices[i]!).any fun p =>
    p.gateCells.any fun q =>
      match D.w.sliceOf.get? q with
      | some g => g != i && pending.contains g && begun.contains g
      | none => false

/-- Java's gate map is SLICE-granular: a gate cell binds its whole owning slice, so a slice
stays locked until every slice owning one of its gate cells has finished — not merely until
the individual gate cells land. `gatesOk` is the model's per-block reading and stays the
model's; this is Java's.

ADJUDICATED, and the ruling is that the pair `!sealed && javaGatesOk` at a `gatesOk`-true
slice is EXACTLY the model guard's `¬ SealedOn` premise — Java's `gatesRemaining == 0`,
read off the state (`Reflect.not_sealedOn_iff_checker`, both polarities). The conjunct is
load-bearing in that equivalence: `sealed` alone is only the own-column arm, and this is
what carries the plus-side/overhang seal the wide form quantifies over. -/
def Data.javaGatesOk (D : Data) (pending : List Nat) (i : Nat) : Bool :=
  (D.w.slices[i]!).all fun b =>
    b.gateCells.all fun q =>
      !D.w.schem.contains q ||
        match D.w.sliceOf.get? q with
        | none => true
        | some g => g == i || !pending.contains g

/-- The no-strand guard's domain, at SLICE granularity: the slices a placement must leave
serviceable. Its one consumer is `strandReason`'s `owed`/`owedPillar` pair, so this is a
quantification domain, not a claim about what Java offered — it is reconstructed from the
built set and never consulted Java's registry even when the trace still carried one. Every
unbuilt block of an admitted slice is handed over; the BLOCK-granular domain is
`strandReason`'s own `imprintable` filter (Java's registrable set), while an all-unimprintable
slice is handed to the pillar-handle row.

`bornAbove` is deliberately not a suspension.  It records *how* Java admitted a slice: the
slice could not mint ordinary work above the current feet, so Java immediately gave it a
pillar handle.  The handle is the serviceability witness, not a reason for the guard to omit
the slice.  Explicit live commitments are excluded from the ordinary row by `pillarLocked`
only while the slice is unbegun, and included by `guardPillar`; a begun slice stays on the
ordinary row even in a hypothetical stale-lock state.  Java and `checkPillarChoice` both
prohibit creating that state, but spelling the monotone-release rule here keeps the
quantification domain independent of that bookkeeping invariant.
The gate conjuncts (`gatesOk`, `javaGatesOk`, `!sealed`) are the model guard's domain in
both polarities — see `javaGatesOk`. -/
def Data.owedReady (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (begun _bornAbove : Std.HashSet Nat) (pillarLocked : Nat → Bool) (i : Nat) : Bool :=
  gatesOk D.w built i &&
    D.javaGatesOk pending i &&
    (!D.waiting built i || begun.contains i) &&
    !D.sealed begun i pending &&
    D.eligible i pending &&
    !D.frozen built i pending &&
    (!pillarLocked i || begun.contains i)

/-- The braid altitude discipline (`BraidConforming.braid`): every begun pending slice
other than the served one sits at or below the placement's own plane. This is the
ROUTER between the two proven block tiers, not a failure condition: a scaffold-free
placement satisfying it is the ordinary braid item, and one failing it is Java's
wake-below-begun serve, covered by the retained-altitude block tier (`Braid.lean`'s
`RetainedBlockConforming`, whose `heldAbove` trigger is exactly this test's negation —
`braidOk_false_heldAbove` reads it off). The retained tier's remaining obligations are
the surrounding per-block tests, judged at the retained superposition plane as ever
(`preemptOk`, the escape certificates), so the order pass carries no separate test for
it; the routing lives in the loop's own anchor/window slot (`windowAnchor`/
`windowCells`/`wokenServes`, the `PASS-RETAINED` bucket), and the burst path rides
`stepPillarRetained` the same way. -/
def Data.braidOk (D : Data) (begun : Std.HashSet Nat) (i : Nat) (pending : List Nat)
    (y : Int) : Bool :=
  pending.all fun j => j == i || !begun.contains j || D.w.lvl[j]! ≤ y

/-- The entry seal (`BraidConforming.entrySeal`, both directions): a slice may not BEGIN
while a begun pending slice owns a schematic gate cell of it (Java's slice-granular
unlock at the serve - `blockPlaced` throws on a locked slice), nor begin with a cell
directly one or two under a begun slice's cell (the own-column mirror protecting the
begun slice's vertical airspace, `opensTops`). Judged at EVERY first serve, a burst's
target included: a burst is one act judged at its opening state, and this test's whole
input - `begun`, `pending`, the served index - is fixed from the scaffold that opens the
act to the block it serves, so asking it at the mid-burst placement asks it at the
opening. `checkPillarChoice`'s own seal loop stands alongside rather than in place of
it: that loop tests the MIRROR relation (no begun slice's cell one or two BELOW a cell
of the target) and carries no gate-box clause, so neither test implies the other. -/
def Data.entrySealOk (D : Data) (begun : Std.HashSet Nat) (i : Nat)
    (pending : List Nat) : Bool :=
  pending.all fun j =>
    j == i || !begun.contains j ||
    (((D.w.slices[i]!).all fun pb => pb.gateCells.all fun q =>
        !(D.w.slices[j]!).any (· == q)) &&
      ((D.w.slices[j]!).all fun q =>
        !(D.w.slices[i]!).any (· == q.down 1) && !(D.w.slices[i]!).any (· == q.down 2)))

/-- The reservation's UNTOUCHED form (`BraidConforming.sep`, `ReserveUntouched`), judged
at the post-placement state: every dangered pending ring - some pending slice drains it,
and it does not carry its own gap-seeded wake - keeps an unbuilt direct support whose
owning slice is pending and UNBEGUN. The braid strengthening of `reserveOk`: in a
slice-atomic schedule every pending slice is untouched and the two coincide; in a braid
this bars exactly the placements that trap a ring's reserve inside part-built work.
Judged at EVERY placement, a burst's served block included: `built`, `begun` and
`pending` are fixed across a burst's interior, so the post-state this reads at a
mid-burst serve is the burst's opening state plus the one block the act serves - which
is exactly the state `BraidConforming.sep` names. -/
def Data.reserveUntouchedOk (D : Data) (built : Std.HashSet C3)
    (begun : Std.HashSet Nat) (pending : List Nat) : Bool :=
  pending.all fun iR =>
    !(pending.any fun iU => D.drains iR iU) ||
    D.gapSeeded iR ||
    (D.unbuiltDirectGates built iR).any fun q =>
      match D.w.sliceOf.get? q with
      | some e => pending.any (· == e) && !begun.contains e
      | none => false

/-- Braid delivery of pending slice `i`'s remainder at the tracked anchor plane with the
tracked window — `Braid.DeliveredB`'s three arms, executable, judged at scaffold-free
instants (where `ContB`'s `ScafPin` anchor is dead). `WalkReach`: a clean fitting shape
whose approach band is at or below the anchor (`walkReach`). `ContB`: a clean fitting
shape whose support rides the window — a window cell, cardinally beside one, or the
plane-equality anchor `support.y + 1 = anchor` — with the live corridor at the anchor
plane reaching the support's own column. `MintTouch`: the slice one above the anchor
with a clean `gap` fit — first pillar cell in the block's own column at the anchor
plane — and the live corridor cardinally beside the block's column (a `diag2` wake
lands on the `ContB` plane-equality arm instead, exactly as in `enterable`). The two
corridor arms carry `0 ≤ anchor` because the model's `Escape` stands the player above
ground (`openCol`), exactly as `enterable`'s wake arm does. -/
def Data.delivered (D : Data) (built : Std.HashSet C3) (window : List C3)
    (anchor : Int) (i : Nat) : Bool :=
  D.walkReach built i anchor ||
  (0 ≤ anchor &&
    (let reach := liveReach D.w built anchor
     (D.w.slices[i]!).any fun b =>
       !built.contains b &&
       (shapes b).any fun sh =>
         fits D.w.schem built sh && cleanSh D.w built sh &&
         (window.any (· == sh.supp) ||
          window.any (fun x => dirs.any fun d => x.side d == sh.supp) ||
          sh.supp.y + 1 == anchor) &&
         reach.contains (sh.supp.x, sh.supp.z))) ||
  (D.w.lvl[i]! == anchor + 1 && 0 ≤ anchor &&
    (let reach := liveReach D.w built anchor
     (D.w.slices[i]!).any fun b =>
       !built.contains b &&
       fits D.w.schem built ⟨"gap", b.down 2, [b.down 1], b.y⟩ &&
       cleanSh D.w built ⟨"gap", b.down 2, [b.down 1], b.y⟩ &&
       dirs.any fun d => reach.contains (b.x + d.1, b.z + d.2)))

/-- The preemption guard (`Conforming`'s guard): every other unlocked, unsuspended
pending slice must stay walk-reachable at the superposition plane - the trace's feet
hint, `max(escape guarantee, highest owed approach)`, which the Java descent invariant
maintains as attainable at every step. Judging at the landing row instead would model
a single-band player; the superposition legitimately serves below higher serviceable
work because it is entitled to move back. -/
def Data.preemptOk (D : Data) (built : Std.HashSet C3) (i : Nat) (pending : List Nat)
    (feetY : Int) : Bool :=
  pending.all fun j =>
    j == i ||
    !gatesOk D.w built j ||
    D.waiting built j ||
    !D.eligible j pending ||
    D.frozen built j pending ||
    D.walkReach built j (feetY + 1)

/-- The entry corridor (`hentry`): continuation off the just-placed slice, a live
return walk at the approach band, or the plus-column wake one below the block.

The wake covers both shapes a plus column can carry, but not with one test, and the
distinction belongs to DELIVERY rather than to eligibility. `Strategy.lean`'s
`GapSeeded` - the eligibility condition - names no shape: its `inPlus x c` ranges over
the block's own column and the four side columns alike, with the cell at `c.down` and
the support at `c.down.down`, and both shapes stand the player at `b.y - 1` with
approach `b.y`. Delivery does distinguish them, because the two shapes put their first
pillar cell in different columns. For `gap` that cell is `b.down`, whose column IS the
block's, and the model's delivery arm there (`MintTouch`, `Braid.lean:352`) asks for a
corridor cardinally ADJACENT to it - exactly the any-neighbour test below. For `diag2`
it is `(b.side d).down`, one step over, and no cardinal neighbour of the block's column
is adjacent to that one; the arm that fits is `ContB` (`Braid.lean:329`), whose altitude
disjunct `(support).y + 1 = h` holds exactly here, and it asks for the corridor AT the
support's own column. So `diag2` pins `sh.supp`'s column and `gap` keeps any neighbour.

The wake arm carries `0 ≤ b.y - 1` because the corridor it claims is a model `Escape`
at that plane, and `openCol` - the predicate every `Escape` column satisfies - has
`0 ≤ y` as its first conjunct: the player's feet are above ground. `liveReach` is a
faithful rendering of the *flood* (`Reflect.liveReach_iff`) but the flood carries no
height clause, so the ground condition has to be imposed where the model imposes it, at
the plane the arm claims. Only this arm needs it: post-shift every block sits at
`b.y ≥ 0` (the replay shifts the terrain top to `y = -1` and skips any trace whose
terrain is not strictly below the schematic), and every shape's `approach` is `b.y` or
`b.y + 1`, so the approach arm's plane is never negative while this one is exactly when
`b.y = 0`. -/
def Data.enterable (D : Data) (built : Std.HashSet C3) (b : C3) (sh : Shp)
    (last : Option Nat) (feetY : Int) : Bool :=
  (match last with
   | some l =>
     let X := D.w.slices[l]!
     X.any (· == sh.supp) || X.any fun x => dirs.any fun d => x.side d == sh.supp
   | none => false) ||
  (sh.approach ≤ feetY &&
    (let reach := liveReach D.w built sh.approach
     dirs.any fun d => reach.contains (b.x + d.1, b.z + d.2))) ||
  ((sh.name == "gap" || sh.name == "diag2") && feetY == b.y - 1 && 0 ≤ b.y - 1 &&
    (let reach := liveReach D.w built (b.y - 1)
     if sh.name == "diag2" then reach.contains (sh.supp.x, sh.supp.z)
     else dirs.any fun d => reach.contains (b.x + d.1, b.z + d.2)))

/-- Menu membership for serving slice `i` next; `none` = on the menu, `some reason`
otherwise. -/
def Data.checkStep (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) : Option String := Id.run do
  if !gatesOk D.w built i then
    return some "gates incomplete"
  if !D.eligible i pending then
    return some "not peel-eligible (deeper pending charge)"
  if !D.reserveOk built i pending then
    return some "reserve-forbidden (last direct support of a dangerous unseeded ring)"
  let mut bestRank := 0
  let mut best := "no fitting shape"
  for b in D.w.slices[i]! do
    for sh in shapes b do
      if !fits D.w.schem built sh then
        continue
      if bestRank < 1 then
        bestRank := 1
        best := s!"shape {sh.name}@{b.str} fits but dirty pillar"
      if !cleanSh D.w built sh then
        continue
      if bestRank < 2 then
        bestRank := 2
        best := s!"shape {sh.name}@{b.str} clean but support {sh.supp.y} ≥ feet {feetY}"
      if sh.supp.y ≥ feetY then
        continue
      if bestRank < 3 then
        bestRank := 3
        best := s!"shape {sh.name}@{b.str} admissible but preemption fails"
      if !D.preemptOk built i pending feetY then
        continue
      if bestRank < 4 then
        bestRank := 4
        best := s!"shape {sh.name}@{b.str} conforming but no entry corridor (feet {feetY})"
      if !D.enterable built b sh last feetY then
        continue
      return none
  return some best

/-- Identify the exact `Shape` named by a Java commitment, including its direction. -/
def traceShape (b : C3) (name : String) (cells : List C3) : Option Shp :=
  (shapes b).find? fun sh => sh.name == name && sh.cells == cells

/-- The structural part of `PillarConforming`, checked at Java's historical
`scaffoldOnto`/forced-pillar selection instant. Route execution and the post-placement
resident certificate are checked by the movement and no-strand passes when the
recorded cells are actually placed. -/
def Data.checkPillarChoice (D : Data) (built solidLive : Std.HashSet C3)
    (pending : List Nat) (begun : Std.HashSet Nat)
    (target : C3) (name : String) (cells : List C3)
    (requireClean : Bool) : Option String := Id.run do
  let some i := D.w.sliceOf.get? target
    | return some s!"target {target.str} is not schematic"
  if !pending.contains i then
    return some s!"target slice {i} is not pending"
  if built.contains target then
    return some s!"target {target.str} is already built"
  if begun.contains i then
    return some s!"target slice {i} is already begun"
  if !gatesOk D.w built i then
    return some s!"target slice {i} has incomplete schematic gates"
  if !D.eligible i pending then
    return some s!"target slice {i} is not peel-eligible"
  if D.frozen built i pending then
    return some s!"target slice {i} is reserve-frozen"
  let some sh := traceShape target name cells
    | return some s!"{name}{cells.map (·.str)} is not a shape at {target.str}"
  if !solidLive.contains sh.supp then
    return some s!"shape support {sh.supp.str} is not solid in Java's live world"
  if !(sh.cells.all fun c => !solidLive.contains c && !D.w.schem.contains c) then
    return some "a committed pillar cell is solid or schematic"
  -- the gap's buried cell owes a breaking stance (`fits`'s own arm, at the shape the
  -- commitment names); the choice is recorded before the burst raises anything, so the
  -- blocks-and-ground reading is the live one
  if sh.name == "gap" && !gapBreakable D.w.schem built (sh.supp.down (-2)) then
    return some s!"the gap under {target.str} can never be broken again"
  if requireClean then
    for c in sh.cells do
      for q in c.gateCells do
        if D.w.schem.contains q && !built.contains q then
          return some s!"FULL-SHAPE CLEAN: pillar cell {c.str} is still gated on schematic {q.str}"
  let some first := cells.head?
    | return some "a pillar commitment has no cells"
  if !(cells.all fun c => first.y ≤ c.y) then
    return some "the first committed pillar cell is not bottommost"
  for j in pending do
    if j != i && begun.contains j then
      for p in D.w.slices[i]! do
        if (D.w.slices[j]!).any fun q => q == p.down 1 || q == p.down 2 then
          return some s!"target slice overlaps begun slice {j}'s sealed columns"
  return none

def Data.statusLine (D : Data) (built : Std.HashSet C3) (pending : List Nat) (i : Nat) : String :=
  s!"    slice {i} lvl={D.w.lvl[i]!} n={(D.w.slices[i]!).size} gates={gatesOk D.w built i} " ++
  s!"waiting={D.waiting built i} elig={D.eligible i pending} " ++
  s!"frozen={D.frozen built i pending} reserve={D.reserveOk built i pending}"

-- ---- traces ----

/-- The escape certificate: the witness chain that makes a placement's feet hint a
verified fact of the built world rather than Java's declaration. Every level claim is
a (stance, bonus) pair with bonus ∈ {0, 1}: the level is the stance's plus the bonus,
and the bonus is always physically available at a standable stance - jump and place a
block at your own feet (the scaffold move, or the pending jump tip itself) and you
stand exactly one higher. `direct`: the stance `w` is walk-reachable from the player
right now, claiming `w.y + j`. `maneuver`: walk to the exit stance `b`, whose plane at
`b.y + bj` must flood flat to the exterior; descend outside; enter at the landing
`c`'s corridor (level `c.y + cf`, at or below the exit level, itself flat-open to the
exterior); move from `c` to `w` by walk connectivity; claim `w.y + j`. -/
inductive Cert where
  | direct (w : C3) (j : Bool)
  | maneuver (b : C3) (bj : Bool) (c : C3) (cf : Bool) (w : C3) (j : Bool)

/-- One plan step. `place`/`scaffold` carry the feet hint: the Java superposition's
honest level at that placement, `max(escape guarantee, approach of the highest owed
work)` - the plane the descent invariant entitles the player to claim (see
`Planner.PlanStep.feetHint`) - together with its escape certificate. `walk` and `ret`
are the movement script the movement pass validates block-by-block. -/
inductive TStep where
  | walk (c : C3)
  | place (c : C3) (feet : Int) (es : C3) (ey : Int) (cert : Cert)
  | scaffold (c : C3) (feet : Int) (es : C3) (ey : Int) (cert : Cert)
  /-- A transient pillar cell stops existing: it leaves the solid world and stops being footing from
  this instant on. The cell stays EVER-PLACED for the pillar bookkeeping - see `advancePillar`. -/
  | unscaffold (c : C3)
  | pillarChoice (target : C3) (shape : String) (forced : Bool) (cells : List C3)
  /-- A commitment the planner dropped without running it: a burst runs ONE column and un-commits
  every other column rooted at the same base, which is later pillared to afresh. Recorded BEFORE the
  burst, so a replay can attribute the cells it then watches go up; Java un-commits AFTER the served
  block (`SliceManager.abandonPillarColumn`, run just before the top-down vanishing) and skips the
  cells the run itself placed. The target's lock outlives this record - see `abandonedLocks`. -/
  | pillarAbandon (target : C3) (cells : List C3)
  | ret (c : C3) (descend : Bool)

structure RecordedPillarChoice where
  target : C3
  shape : String
  forced : Bool
  cells : List C3

structure Trace where
  name : String
  start : C3
  terrain : Array C3
  blocks : Array C3
  steps : Array TStep

/-- The schematic placements with their feet hints, in order - the order pass's view of the plan. -/
def Trace.places (t : Trace) : Array (C3 × Int) :=
  t.steps.filterMap fun s => match s with
    | .place c f _ _ _ => some (c, f)
    | _ => none

def parseInts (ss : List String) : Option (List Int) :=
  ss.foldr (fun s acc => match s.toInt?, acc with
    | some v, some vs => some (v :: vs)
    | _, _ => none) (some [])

def parseCells : List Int → Option (List C3)
  | [] => some []
  | x :: y :: z :: rest => (parseCells rest).map (⟨x, y, z⟩ :: ·)
  | _ => none

/-- Translate a cell vertically. -/
def shiftC3 (d : Int) (c : C3) : C3 := ⟨c.x, c.y + d, c.z⟩

/-- Translate a certificate. Every coordinate moves; the two `Bool`s are level BONUSES
(0 or 1 above their stance), not levels, so they are frame-independent. -/
def shiftCert (d : Int) : Cert → Cert
  | .direct w j => .direct (shiftC3 d w) j
  | .maneuver b bj c cf w j => .maneuver (shiftC3 d b) bj (shiftC3 d c) cf (shiftC3 d w) j

/-- The maneuver window's ABSENT escape pair, as the writer records it: no real stance has
`y < 0`, so the quadruple can never shadow a present pair. Frame-INDEPENDENT — the shift
leaves it verbatim, and `checkEscape` recognizes it before any test. -/
def absentEscape (es : C3) (ey : Int) : Bool :=
  es.x == 0 && es.y == -1 && es.z == 0 && ey == -1

/-- Translate a plan step: every cell and every absolute level (the feet hint and the
escape plane) moves; shapes, names, flags — and the ABSENT escape quadruple, which names
no place in any frame — do not. -/
def shiftStep (d : Int) : TStep → TStep
  | .walk c => .walk (shiftC3 d c)
  | .place c feet es ey cert =>
    if absentEscape es ey then .place (shiftC3 d c) (feet + d) es ey (shiftCert d cert)
    else .place (shiftC3 d c) (feet + d) (shiftC3 d es) (ey + d) (shiftCert d cert)
  | .scaffold c feet es ey cert =>
    if absentEscape es ey then .scaffold (shiftC3 d c) (feet + d) es ey (shiftCert d cert)
    else .scaffold (shiftC3 d c) (feet + d) (shiftC3 d es) (ey + d) (shiftCert d cert)
  | .unscaffold c => .unscaffold (shiftC3 d c)
  | .pillarChoice target shape forced cells =>
    .pillarChoice (shiftC3 d target) shape forced (cells.map (shiftC3 d))
  | .pillarAbandon target cells => .pillarAbandon (shiftC3 d target) (cells.map (shiftC3 d))
  | .ret c descend => .ret (shiftC3 d c) descend

/-- **Ingestion normalizes the vertical frame.** The model's ground is the infinite plane
below `y = 0`, so the terrain plate belongs at `y = -1` and the schematic at `y ≥ 0`; the
Java dumper writes whatever absolute altitudes its test world used. Ingestion translates
the whole trace - world, plan, hints, certificates - so that the terrain top lands on the
ground row, which is the frame the end theorems quantify over. A uniform vertical
translation is a symmetry of the movement pass (raw coordinates, every test relative) and
commutes with the order pass's own shift, so the verdict is untouched; what it fixes is
which `Trace` value a given file denotes.

A trace with no terrain has no plate to place, and carries its own floor convention - it
is left exactly as written. -/
def parseTrace (text : String) : Except String Trace := Id.run do
  let mut name := "unnamed"
  let mut start : Option C3 := none
  let mut terrain : Array C3 := #[]
  let mut blocks : Array C3 := #[]
  let mut steps : Array TStep := #[]
  for line in text.splitOn "\n" do
    let parts := (line.splitOn " ").filter (· ≠ "")
    match parts with
    | [] => pure ()
    | ["NAME", n] => name := n
    | "A" :: x :: y :: z :: _shape :: _forced :: count :: coords =>
      match x.toInt?, y.toInt?, z.toInt?, count.toNat?, parseInts coords >>= parseCells with
      | some xx, some yy, some zz, some n, some cells =>
        if cells.length != n then
          return .error s!"bad pillar abandon cell count: {line}"
        steps := steps.push (.pillarAbandon ⟨xx, yy, zz⟩ cells)
      | _, _, _, _, _ => return .error s!"bad pillar abandon: {line}"
    | "K" :: x :: y :: z :: shape :: forced :: count :: coords =>
      match x.toInt?, y.toInt?, z.toInt?, forced.toInt?, count.toNat?,
          parseInts coords >>= parseCells with
      | some xx, some yy, some zz, some ff, some n, some cells =>
        if cells.length != n then
          return .error s!"bad pillar choice cell count: {line}"
        steps := steps.push (.pillarChoice ⟨xx, yy, zz⟩ shape (ff == 1) cells)
      | _, _, _, _, _, _ => return .error s!"bad pillar choice: {line}"
    | tag :: rest =>
      match parseInts rest with
      | none => return .error s!"bad coords: {line}"
      | some vals =>
        if tag == "P" || tag == "C" then
          let mk (c : C3) (f : Int) (es : C3) (ey : Int) (cert : Cert) : TStep :=
            if tag == "P" then .place c f es ey cert else .scaffold c f es ey cert
          match vals with
          | [x, y, z, f, ex, eyy, ez, eY, 1, wx, wy, wz, j] =>
            steps := steps.push (mk ⟨x, y, z⟩ f ⟨ex, eyy, ez⟩ eY
              (.direct ⟨wx, wy, wz⟩ (j == 1)))
          | [x, y, z, f, ex, eyy, ez, eY, 2, bx, bY, bz, bj, cx, cy, cz, cf, wx, wy, wz, j] =>
            steps := steps.push (mk ⟨x, y, z⟩ f ⟨ex, eyy, ez⟩ eY
              (.maneuver ⟨bx, bY, bz⟩ (bj == 1) ⟨cx, cy, cz⟩ (cf == 1) ⟨wx, wy, wz⟩ (j == 1)))
          | _ => return .error s!"bad placement line (certificate malformed): {line}"
        else
          match tag, vals with
          | "START", [x, y, z] => start := some ⟨x, y, z⟩
          | "T", [x, y, z] => terrain := terrain.push ⟨x, y, z⟩
          | "S", [x, y, z] => blocks := blocks.push ⟨x, y, z⟩
          | "W", [x, y, z] => steps := steps.push (.walk ⟨x, y, z⟩)
          | "U", [x, y, z] => steps := steps.push (.unscaffold ⟨x, y, z⟩)
          | "R", [x, y, z, d] => steps := steps.push (.ret ⟨x, y, z⟩ (d == 1))
          | _, _ => return .error s!"bad line: {line}"
  match start with
  | none => return .error "no START"
  | some s =>
    if terrain.isEmpty then
      return .ok ⟨name, s, terrain, blocks, steps⟩
    let top : Int := maxProj terrain (·.y)
    let d : Int := -(1 + top)
    return .ok ⟨name, shiftC3 d s, terrain.map (shiftC3 d), blocks.map (shiftC3 d),
      steps.map (shiftStep d)⟩

-- ---- the movement pass: PlanValidator's replay, re-derived ----
-- Validates the plan's movement script block-by-block against the exact built set (partial slices
-- included), in raw trace coordinates. Nothing positional is taken on Java's word here: walks are
-- checked against the navmesh's exact move repertoire (four cardinals at dy ∈ {-1,0,+1}; descending
-- needs the destination three tall, ascending needs the extra head clearance above the source),
-- placements against the stance repertoire (jump at the block's own cell, or a cardinal perch one
-- level up), each return maneuver's two flat corridors (exit from the actual launch stance, entry
-- at the arrival corridor) are flood-checked to the exterior of the schematic's x/z bounds with
-- scaffold cells see-through (temporary and ours to break) exactly as in the Java validator, and
-- every placement's escape certificate is verified link by link, grounding its feet hint in the
-- facts of this exact moment's world.

def MC3 (c : C3) (dx dy dz : Int) : C3 := ⟨c.x + dx, c.y + dy, c.z + dz⟩

def canStand (solid : Std.HashSet C3) (c : C3) : Bool :=
  solid.contains (MC3 c 0 (-1) 0) && !solid.contains c && !solid.contains (MC3 c 0 1 0)

/-! ### The movement pass's four floods

All four are BFSes over a queue with a not-yet-seen push guard, and all four are written
here as `absorb`-step plus `scan`, the scan structurally recursive on an explicit fuel —
the same shape as `floodScan`, `bandScan` and `compScan`, and for the same reason: it
hands the reflection proof an induction principle and equation lemmas for free, and it
compiles to the same loop. Their FUEL BOUNDS come in two kinds. `flatEscapes` and
`openRegion` are 2-D and bounded geometrically, by the plane region their pushes can
reach. `walkConnected` and `moveSet` roam 3-D with no box at all, and are bounded
SEMANTICALLY: `canStand` guards every push and demands a solid cell one below, and
`c ↦ c.down` is injective, so the queue injects into `solid` and can never be longer than
`solid.size`. -/

/-- The twelve moves of the stance repertoire: four cardinal directions, each at
Δy ∈ {-1, 0, 1}, in the order the BFS's nested `for`s visited them. -/
def walkMoves : List (Int × Int × Int) :=
  dirs.flatMap fun d => [(-1 : Int), 0, 1].map fun dy => (d.1, dy, d.2)

/-- Absorb one scanned stance's twelve moves. Exactly the body of the walk BFS's nested
`for`s: a `foldl` over the move list, in the same order, each move reading the `seen` its
predecessors left. `none` is the BFS's early exit — this move landed on `to_`. -/
def walkAbsorb (solid : Std.HashSet C3) (to_ : C3) (a : C3)
    (st : Std.HashSet C3 × Array C3) : Option (Std.HashSet C3 × Array C3) :=
  walkMoves.foldl (fun acc m =>
    match acc with
    | none => none
    | some s =>
      let b := MC3 a m.1 m.2.1 m.2.2
      if s.1.contains b then some s
      else if !canStand solid b then some s
      else if m.2.1 == (-1 : Int) && solid.contains (MC3 b 0 2 0) then some s
        -- descending drops the head through an extra block: 3-tall destination
      else if m.2.1 == (1 : Int) && solid.contains (MC3 a 0 2 0) then some s
        -- ascending needs the same extra clearance above the starting stance
      else if b == to_ then none
      else some (s.1.insert b, s.2.push b)) (some st)

/-- Absorb one scanned stance's twelve moves, with no target to stop at. -/
def moveAbsorb (solid : Std.HashSet C3) (a : C3)
    (st : Std.HashSet C3 × Array C3) : Std.HashSet C3 × Array C3 :=
  walkMoves.foldl (fun s m =>
    let b := MC3 a m.1 m.2.1 m.2.2
    if s.1.contains b then s
    else if !canStand solid b then s
    else if m.2.1 == (-1 : Int) && solid.contains (MC3 b 0 2 0) then s
    else if m.2.1 == (1 : Int) && solid.contains (MC3 a 0 2 0) then s
    else (s.1.insert b, s.2.push b)) st

/-- The walk scan. Every push is guarded by `canStand`, which demands a solid cell one
below, and by `!seen.contains`, so the queue is duplicate-free and injects into `solid`
under `c ↦ c.down`: it can never exceed `solid.size`, and `walkConnected`'s
`solid.size + 1` can never bind. -/
def walkScan (solid : Std.HashSet C3) (to_ : C3) :
    Nat → Std.HashSet C3 → Array C3 → Nat → Bool
  | 0, _, _, _ => false
  | fuel + 1, seen, queue, i =>
    if h : i < queue.size then
      match walkAbsorb solid to_ queue[i] (seen, queue) with
      | none => true
      | some (seen', queue') => walkScan solid to_ fuel seen' queue' (i + 1)
    else false

/-- A walk BFS over stances: bounded because every stance rests on a solid cell. Early-exits on
reaching `to_`. -/
def walkConnected (solid : Std.HashSet C3) (from_ to_ : C3) : Bool :=
  if !canStand solid from_ then false
  else if from_ == to_ then true
  else walkScan solid to_ (solid.size + 1) ((∅ : Std.HashSet C3).insert from_) #[from_] 0

/-- The same scan, accumulating the reachable set instead of hunting a target. -/
def moveScan (solid : Std.HashSet C3) :
    Nat → Std.HashSet C3 → Array C3 → Nat → Std.HashSet C3
  | 0, seen, _, _ => seen
  | fuel + 1, seen, queue, i =>
    if h : i < queue.size then
      let (seen', queue') := moveAbsorb solid queue[i] (seen, queue)
      moveScan solid fuel seen' queue' (i + 1)
    else seen

/-- The move-reachable stance set: `walkConnected`'s BFS as a set - the navmesh component
of a stance, by the exact 12-move repertoire over the literal post-placement solids.
Unlike the withdrawn virtual-footing experiment, every path this computes is directly
executable by Lean's `Move`; no owed block or hypothetical pillar is assumed built. -/
def moveSet (solid : Std.HashSet C3) (from_ : C3) : Std.HashSet C3 :=
  if !canStand solid from_ then ∅
  else moveScan solid (solid.size + 1) ((∅ : Std.HashSet C3).insert from_) #[from_] 0

/-- Absorb one scanned column's four neighbours into the flat flood: unguarded by the
bounds, because a column outside them ends the flood on the next scan. -/
def flatAbsorb (st : Std.HashSet Col × Array Col) (c : Col) : Std.HashSet Col × Array Col :=
  dirs.foldl (fun s d =>
    let n : Col := (c.1 + d.1, c.2 + d.2)
    if !s.1.contains n then (s.1.insert n, s.2.push n) else s) st

/-- Only an in-bounds column expands — a blocked one is skipped and an out-of-bounds one
ends the flood — so every queued column is either the seed or a cardinal neighbour of an
in-bounds one. The queue therefore lives in the bounds grown by one, and cannot exceed
that region's area plus the seed. When either axis is empty nothing is ever in bounds, so
the queue is the seed alone and the two of slack covers it. -/
def flatFuel (minX maxX minZ maxZ : Int) : Nat :=
  (maxX - minX + 3).toNat * (maxZ - minZ + 3).toNat + 2

/-- The flat flood's scan: a blocked column is skipped, an out-of-bounds column ends the
flood, and anything else expands. -/
def flatScan (sealing : Std.HashSet C3) (fy : Int) (minX maxX minZ maxZ : Int) :
    Nat → Std.HashSet Col → Array Col → Nat → Bool
  | 0, _, _, _ => false
  | fuel + 1, seen, queue, i =>
    if h : i < queue.size then
      let c := queue[i]
      if sealing.contains ⟨c.1, fy, c.2⟩ || sealing.contains ⟨c.1, fy + 1, c.2⟩ then
        flatScan sealing fy minX maxX minZ maxZ fuel seen queue (i + 1)
        -- body blocked: not walkable through
      else if c.1 < minX || c.1 > maxX || c.2 < minZ || c.2 > maxZ then true
        -- escaped the schematic's bounds
      else
        let (seen', queue') := flatAbsorb (seen, queue) c
        flatScan sealing fy minX maxX minZ maxZ fuel seen' queue' (i + 1)
    else false

/-- The flat two-row escape flood (`PlanValidator.openToTheOutside`): from `feet`,
walking columns whose body rows (`feet.y`, `feet.y + 1`) are clear of SEALING blocks
(terrain + schematic placements; scaffolds read as air), must leave the schematic's
x/z bounds. -/
def flatEscapes (sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (feet : C3) : Bool :=
  flatScan sealing feet.y minX maxX minZ maxZ (flatFuel minX maxX minZ maxZ)
    ((∅ : Std.HashSet Col).insert (feet.x, feet.z)) #[(feet.x, feet.z)] 0

/-- Absorb one scanned column's four neighbours into the region flood, which — unlike the
flat flood — clips every push to the padded ring's own box. -/
def openAbsorb (lox hix loz hiz : Int) (st : Std.HashSet Col × Array Col) (c : Col) :
    Std.HashSet Col × Array Col :=
  dirs.foldl (fun s d =>
    let n : Col := (c.1 + d.1, c.2 + d.2)
    if n.1 ≥ lox && n.1 ≤ hix && n.2 ≥ loz && n.2 ≤ hiz && !s.1.contains n then
      (s.1.insert n, s.2.push n)
    else s) st

/-- Every push is clipped to the box and guarded by `seen`, so the queue is a
duplicate-free subset of the box's area plus the seeded ring. The ring is counted
separately rather than folded into the area, because a degenerate box — one axis empty,
the other not — still seeds that axis's two edges; no caller can produce one (the bounds
come from a single fold over the same block list, so the axes degenerate together), but a
fuel bound that needed the caller to promise it would be a bound with a side condition. -/
def openFuel (lox hix loz hiz : Int) : Nat :=
  (hix - lox + 1).toNat * (hiz - loz + 1).toNat
    + 2 * (hix - lox + 1).toNat + 2 * (hiz - loz + 1).toNat + 1

/-- The region flood's seeding pass: the padded box's whole boundary ring, walked as two
folds — the two `z` edges for every `x`, then the two `x` edges for every `z` — in the
order the two `while`s produced them. -/
def openSeed (lox hix loz hiz : Int) : Std.HashSet Col × Array Col :=
  let ins (s : Std.HashSet Col × Array Col) (c : Col) : Std.HashSet Col × Array Col :=
    if !s.1.contains c then (s.1.insert c, s.2.push c) else s
  let st := (intRange lox hix).foldl
    (fun s x => ins (ins s (x, loz)) (x, hiz)) ((∅ : Std.HashSet Col), (#[] : Array Col))
  (intRange loz hiz).foldl (fun s z => ins (ins s (lox, z)) (hix, z)) st

/-- The region flood's scan: a blocked column is skipped, anything else joins the region
and expands. -/
def openScan (sealing : Std.HashSet C3) (p : Int) (lox hix loz hiz : Int) :
    Nat → Std.HashSet Col → Array Col → Std.HashSet Col → Nat → Std.HashSet Col
  | 0, _, _, region, _ => region
  | fuel + 1, seen, queue, region, i =>
    if h : i < queue.size then
      let c := queue[i]
      if sealing.contains ⟨c.1, p, c.2⟩ || sealing.contains ⟨c.1, p + 1, c.2⟩ then
        openScan sealing p lox hix loz hiz fuel seen queue region (i + 1)
      else
        let (seen', queue') := openAbsorb lox hix loz hiz (seen, queue) c
        openScan sealing p lox hix loz hiz fuel seen' queue' (region.insert c) (i + 1)
    else region

/-- The candidate stances for placing pending block `w`: its own cell (the jump stance)
and the four cardinal perches one level up - exactly `Work.potentialStances`. -/
def stancesOf (w : C3) : List C3 := w :: dirs.map fun d => MC3 w d.1 1 d.2

/-- The columns open to the exterior at feet plane `p`: the two-row flood seeded from the
ring outside the schematic bounds (padded, so terrain slabs a little wider than the
schematic do not fake a seal).

**One direction only.** Every column collected here does `flatEscapes` at plane `p`: the
flood's root sits on the padded ring, already outside the unpadded extents, so its open
chain is an escape by `flatEscapes`' own reckoning. The converse is false in general —
`flatEscapes` leaves at the *unpadded* extents while this flood is clipped to the *padded*
box, so a fence of sealing in the annulus between them (say every column at `x = minX - 2`
and its three mirrors, at rows `p` and `p + 1`, entirely legal since terrain is
unconstrained in `x`/`z`) stops this flood at the fence while an interior column still
escapes past it. The two coincide exactly when no sealing at the plane's two rows sits
outside the raw extents, which the corpus satisfies because terrain sits below the
schematic and which nothing here checks. Only the sound direction is ever spent:
`strandReason` reads `openAt` as a POSITIVE witness, so the gap can only make the guard
stricter than the model, never looser. -/
def openRegion (sealing : Std.HashSet C3) (minX maxX minZ maxZ p : Int) :
    Std.HashSet Col :=
  let lox := minX - 3
  let hix := maxX + 3
  let loz := minZ - 3
  let hiz := maxZ + 3
  let st := openSeed lox hix loz hiz
  openScan sealing p lox hix loz hiz (openFuel lox hix loz hiz) st.1 st.2 ∅ 0

/-- Java's imprintable domain: a block with a face-adjacent solid neighbor - all six
faces, terrain included (`Planner.supportable`). Work is REGISTERED by face contact (the
initial sweep, the proximity unlock's touch test, the post-placement neighbor sweep, the
peel unlock's `supportable` filter) and IMPRINTED on a standable stance, and a standable
stance's floor is itself a face neighbor (the jump stance's is the cell below, a side
stance's the same-level cardinal), so every work `Navmesh.descentThreat` ranges over is
imprintable. The over-inclusion - registered-but-parked work, and face-supported blocks
Java has not yet registered - runs in the strict direction only: the guard judged over
this set demands more than Java's own audit, never less. -/
def imprintable (solid : Std.HashSet C3) (w : C3) : Bool :=
  [MC3 w 1 0 0, MC3 w (-1) 0 0, MC3 w 0 0 1, MC3 w 0 0 (-1),
   MC3 w 0 1 0, MC3 w 0 (-1) 0].any solid.contains

/-- **The anchored no-strand guard** - the menu's accessibility condition, judged on the
post-placement world from the perch the placement forces (the player ends atop the fresh
block). The domain is Java's: of the owed cells handed in, only the IMPRINTABLE ones
(`imprintable` - a face-adjacent solid neighbor) are judged, because those are exactly
the blocks the imprinted-work registry can hold and therefore the blocks
`Navmesh.descentThreat`'s maintenance invariant covers; a floating cell of an admitted
slice becomes a domain block when the placement that supports it lands, stanced by that
very placement (the neighbor-sweep induction the DEFEF pin exhibits). Each domain block
must remain reachable by a certificate-shaped chain: a navmesh CLIMB from the perch (the
12-move BFS); or the RETURN maneuver - exit at a move-reachable stance whose FLAT
corridor (its own plane; the maintained escape guarantee's plane is RETAINED while its
stance stays move-reachable from this perch,
`imagineDescentThreatIfPlacedAt`'s escapeAfter) reaches the exterior, descend outside,
and enter at the target's own approach corridor (`approachOf` = the work's plane + 1,
its stance repertoire's uniform entry band), at or below the exit plane, open to the
exterior, and backed by a standable stance; or the FLAT LEAP
(`Navmesh.descentThreat`'s `stance == blockPos && escapeY == blockPos.y` arm,
`claimNow`'s certificate shape `c = w, cf = 0`) - land ON the block's own standable
jump stance through the flat corridor at the block's own plane and column, one below
the entry band; or land either way at ANY domain block and move from that landing to
the target by connectivity (the reunion: the low door of the target's component). This
is `Navmesh.descentThreat` / `imagineDescentThreatIfPlacedAt` in per-work form over the
imprintable domain: the Java plans under exactly this invariant, so real placements
pass; a placement that would strand the player below owed work (the low block of a
reunion pair, say) is off the menu, the stranded work the reason. Every move, stance,
and reunion landing uses the literal post-placement solid set. The caller filters out
work born above the verified feet hint; that work becomes owed when its deliverer
lands. Work whose every unbuilt cell is UNIMPRINTABLE - the pillar-committed class,
re-locked behind a recorded residual or simply all-buried - arrives in `owedPillar` as
one slice-group per slice and is judged by the pillar row at the end: Java serves such
a slice through a committed column whose minted handle carries the jump-place at the
column's BASE as its one stance (`Work.blockPos` the base, `netBlock` the served block,
`potentialStances() = [blockPos]`, `approachOf` = base.y + 1), and
`Navmesh.descentThreat` protects that base stance exactly like any work's, so the group
stays serviceable when some unbuilt block has a fitting pillar shape whose base clears
the same four-arm disjunction, judged at the base's own column. -/
def strandReasonAgainstCore (solid sealing schem : Std.HashSet C3)
    (minX maxX minZ maxZ : Int)
    (perch : C3) (es : C3) (ey : Int) (owedAll handles owedCheck : List C3)
    (owedPillar : List (List C3)) : Option C3 := Id.run do
  let owed := owedAll.filter (imprintable solid)
  let checked := owedCheck.filter (imprintable solid)
  if checked.isEmpty && owedPillar.isEmpty then
    return none
  let R := moveSet solid perch
  -- the open regions at every plane in play, computed once each
  let mut planes : List Int := [ey]
  for s in R.toList do
    if !planes.contains s.y then
      planes := s.y :: planes
  for w in owed do
    for p in [w.y, w.y + 1] do
      if !planes.contains p then
        planes := p :: planes
  for a in handles do
    for p in [a.y, a.y + 1] do
      if !planes.contains p then
        planes := p :: planes
  for S in owedPillar do
    for b in S do
      for sh in shapes b do
        if !sh.cells.isEmpty then
          let a := sh.cells.head!
          for p in [a.y, a.y + 1] do
            if !planes.contains p then
              planes := p :: planes
  let mut regions : Std.HashMap Int (Std.HashSet Col) := ∅
  for p in planes do
    regions := regions.insert p (openRegion sealing minX maxX minZ maxZ p)
  let openAt (p : Int) (c : Col) : Bool := ((regions.get? p).map (·.contains c)).getD false
  -- the best exit plane: a move-reachable stance whose FLAT corridor reaches the
  -- exterior - and the maintained escape guarantee, RETAINED only while its stance stays
  -- move-reachable from this perch (`imagineDescentThreatIfPlacedAt`'s escapeAfter:
  -- severance re-bases to the perch)
  let mut exitPlane : Option Int := none -- none = no flood-open exit stance found at all
  for s in R.toList do
    if exitPlane.all (· < s.y) && openAt s.y (s.x, s.z) then
      exitPlane := some s.y
  if exitPlane.all (· < ey) && R.contains es && openAt ey (es.x, es.z) then
    exitPlane := some ey
  -- a work's approach corridor is open AND stance-backed: its plane + 1, at its own or
  -- a cardinal column, with a standable stance to land for
  let corridorOpen (w : C3) : Bool :=
    exitPlane.any (w.y + 1 ≤ ·) &&
      ((w.x, w.z) :: dirs.map fun d => (w.x + d.1, w.z + d.2)).any
        (openAt (w.y + 1)) &&
      (stancesOf w).any (canStand solid)
  -- the flat leap (`Navmesh.descentThreat`'s flat-leap arm): the block's own jump stance
  -- is standable and the corridor at the STANCE plane, in the block's own column, reaches
  -- the exterior at or below the exit
  let leapOk (w : C3) : Bool :=
    canStand solid w && exitPlane.any (w.y ≤ ·) && openAt w.y (w.x, w.z)
  -- the reunion landings: a domain block with a stance-backed corridor contributes every
  -- standable stance; a flat-leap landing contributes its jump stance alone
  let mut L : Std.HashSet C3 := ∅
  for l in owed do
    if corridorOpen l then
      for sl in stancesOf l do
        if canStand solid sl && !L.contains sl then
          for r in (moveSet solid sl).toList do
            L := L.insert r
    else if leapOk l then
      if !L.contains l then
        for r in (moveSet solid l).toList do
          L := L.insert r
  -- A live pillar handle is itself imprinted work.  Java may choose it as the LOWEST
  -- work of a disconnected component, return to its base stance, and walk inside that
  -- component to the higher schematic work it actually selected.  Handles are landing
  -- doors only: they are not ordinary schematic targets.
  for a in handles do
    let corridor := exitPlane.any (a.y + 1 ≤ ·) &&
      openAt (a.y + 1) (a.x, a.z) && canStand solid a
    if corridor || leapOk a then
      if !L.contains a then
        for r in (moveSet solid a).toList do
          L := L.insert r
  for w in checked do
    if !((stancesOf w).any fun s => R.contains s || L.contains s) && !corridorOpen w
        && !leapOk w then
      return some w
  -- the pillar row (Java's minted bundle handle): a slice ALL of whose unbuilt cells are
  -- unimprintable is served by a committed column, whose handle Java imprints at mint
  -- with the jump-place at the column's base as its ONE stance (approachOf = base.y + 1,
  -- kept forever). The slice stays serviceable when SOME unbuilt block has a fitting
  -- pillar shape whose base stance is covered by an arm of the same disjunction the
  -- imprintable sweep runs, judged AT THE BASE: a direct move (R), a reunion landing's
  -- component (L), the return corridor at the base's own approach plane in its OWN
  -- column - the handle has no side stances, so no cardinal columns - or the flat leap,
  -- which at a handle degenerates to the corridor at base level. No height filter on the
  -- shapes: mint-time invariants are the commitment's business, and Java's own committed
  -- base must stay among the witnesses after the perch has moved.
  for S in owedPillar do
    let pass := S.any fun b =>
      (shapes b).any fun sh =>
        !sh.cells.isEmpty && fits schem solid sh &&
          (let a := sh.cells.head!
           R.contains a || L.contains a ||
           (exitPlane.any (a.y + 1 ≤ ·) && openAt (a.y + 1) (a.x, a.z) &&
             canStand solid a) ||
           leapOk a)
    if !pass then
      return some S.head!
  return none

/-- Judge the maximal live slices, while retaining every live ordinary cell and active
pillar handle as a possible lower reunion door.  The ordinary target sweep is universal,
matching Java's `descentThreat` invariant over all currently imprinted work; the pillar
row is existential within each slice because one runnable committed column services it. -/
def strandReasonAny (solid sealing schem : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (perch : C3) (es : C3) (ey : Int) (owedAll handles owedCheck : List C3)
    (owedPillar : List (List C3)) : Option C3 :=
  strandReasonAgainstCore solid sealing schem minX maxX minZ maxZ perch es ey
    owedAll handles owedCheck owedPillar

/-- Verify one escape certificate against the pre-placement world: every link a checkable fact -
reachability by the exact move rules, corridor openness by the exterior flood, the descent by level
arithmetic, and the claimed feet exactly `w.y + j` with the jump bonus admissible only at a cell the
plan still has to fill. That last one is what stops a trace inflating its own delivery plane: `j`
(and the maneuver arm's `cf`) is READ from the trace, and without the `fillable` test a plan could
claim to stand one plane higher than it earned at any standable cell it liked. Java earns it exactly
at `w.equals(owedTop.blockPos)` - the jump-place stance of owed work, which is a schematic block or
a committed pillar handle's base cell, hence `fillableOf`. The DELIVERY plane carries its own corridor: the claimed stance's column, flooded
at the feet the certificate delivers rather than at the stance's own level, is open to the exterior
(Java maintains it in `Planner`'s `escapeStance`/`escapeY` refresh and repairs it in
`scaffoldOnto`'s deferral arm). The flood is taken at
the delivery plane ALONE - the stance's own level is a strictly different fact, and a mid-burst
walled room is a witness that it can be false while this one holds. -/
def checkCert (solid sealing fillable : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (player : C3) (feet : Int) : Cert → Option String
  | .direct w j => Id.run do
    if !canStand solid w then
      return some s!"cert: claimed stance {w.str} not standable"
    if !walkConnected solid player w then
      return some s!"cert: claimed stance {w.str} not reachable from {player.str}"
    if feet != w.y + (if j then 1 else 0) then
      return some s!"cert: feet {feet} is not the claimed stance's level at {w.str}"
    if j && !(fillable.contains w && !solid.contains w) then
      return some s!"cert: jump bonus at {w.str}, which is not a pending fillable cell"
    if !flatEscapes sealing minX maxX minZ maxZ ⟨w.x, feet, w.z⟩ then
      return some s!"cert: delivery plane {feet} over {w.str} not flat-open to the exterior"
    return none
  | .maneuver b bj c cf w j => Id.run do
    if bj then
      -- the anticipatory exit plane died with the maneuver window: a present escape pair is always flat,
      -- so a maneuver cert citing the exit one above its stance renders a claim the planner no longer holds
      return some s!"cert: anticipatory exit plane over {b.str} - escape pairs are flat"
    if !canStand solid b then
      return some s!"cert: exit stance {b.str} not standable"
    if !walkConnected solid player b then
      return some s!"cert: exit stance {b.str} not reachable from {player.str}"
    let exit := if bj then MC3 b 0 1 0 else b
    if !flatEscapes sealing minX maxX minZ maxZ exit then
      return some s!"cert: exit plane {exit.str} not flat-open to the exterior"
    if !canStand solid c then
      return some s!"cert: landing stance {c.str} not standable"
    if cf && !(fillable.contains c && !solid.contains c) then
      return some s!"cert: landing bonus at {c.str}, which is not a pending fillable cell"
    let corridor := if cf then MC3 c 0 1 0 else c
    if corridor.y > exit.y then
      return some s!"cert: landing corridor {corridor.str} above the exit {exit.str}"
    if !flatEscapes sealing minX maxX minZ maxZ corridor then
      return some s!"cert: landing corridor {corridor.str} not flat-open to the exterior"
    if !walkConnected solid c w then
      return some s!"cert: claimed stance {w.str} not reachable from the landing {c.str}"
    if feet != w.y + (if j then 1 else 0) then
      return some s!"cert: feet {feet} is not the claimed stance's level at {w.str}"
    if j && !(fillable.contains w && !solid.contains w) then
      return some s!"cert: jump bonus at {w.str}, which is not a pending fillable cell"
    return none

/-- **The emitted escape guarantee, as five checkable facts about the world that chose the
placement.** The stance is standable and the player of that instant can actually move to it;
the plane is the stance's own level or one above it, and never above the feet the placement
claims; and the corridor at that plane, over the stance's column, reaches the exterior. The
whole guarantee is Java's (`Planner.PlanStep`, maintained by `Planner`'s
`escapeStance`/`escapeY` refresh and repaired in `scaffoldOnto`'s deferral arm) and nothing
of it is taken on Java's word here.

A NAMED checker rather than five inline tests in each arm, for the same reason `checkCert`
is one: both placement arms run exactly this, so writing it once is what makes "the two arms
check the same guarantee" a fact about the code instead of a claim about two transcriptions —
and the reflection mirror (`Reflect.mbody`) then transcribes one opaque call per arm. -/
def checkEscape (solid sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (player : C3) (feet : Int) (es : C3) (ey : Int) : Option String := Id.run do
  if absentEscape es ey then
    -- the maneuver window's canonical absent quadruple: a descend-onto arrival proves its corridor only as a
    -- post-placement fact, so the window carries NO escape guarantee and there is no claim here to verify (the
    -- planner's own guard and veto run on connectivity alone there).
    return none
  if !canStand solid es then
    return some s!"escape stance {es.str} not standable"
  if !walkConnected solid player es then
    return some s!"escape stance {es.str} not reachable from {player.str}"
  if ey != es.y then
    return some s!"escape plane {ey} is not the stance's level at {es.str}"
  if ey > feet then
    return some s!"escape plane {ey} is above the feet hint {feet} at {es.str}"
  if !flatEscapes sealing minX maxX minZ maxZ ⟨es.x, ey, es.z⟩ then
    return some s!"escape corridor at plane {ey} over {es.str} does not reach the exterior"
  return none

/-- The next cell a recorded pillar column still owes, or `none` when the column is fully placed. -/
def pillarNext (cp : RecordedPillarChoice × Nat) : Option C3 := (cp.1.cells.drop cp.2).head?

/-- The base stances of the pillar handles Java currently keeps on the work menu.  At a
scaffold-free guard discharge a live column has not started its burst, so its next
residual cell is exactly the handle's `Work.blockPos`; abandoned columns have had their
handles retracted and deliberately do not occur here. -/
def guardHandles (pillarChoices : List (RecordedPillarChoice × Nat)) : List C3 :=
  pillarChoices.filterMap pillarNext

/-- Whether slice `j` is still owned by a live or abandoned pillar commitment.  The
order replay and its proof-side rendering share this definition so the no-strand row
cannot drift between the executable checker and the reflected state machine. -/
def guardPillarHeld (w : Wld)
    (pillarChoices abandonedLocks : List (RecordedPillarChoice × Nat))
    (j : Nat) : Bool :=
  (pillarChoices ++ abandonedLocks).any fun active =>
    match w.sliceOf.get? active.1.target with
    | none => false
    | some k => k == j && (pillarNext active).isSome

/-- A begun slice's literally minted same-level frontier: an unbuilt cell beside a built
slice-mate. Java's post-placement neighbour sweep registers exactly this boundary. -/
def begunFrontier (built : Std.HashSet C3) (q : C3) : Bool :=
  dirs.any fun d => built.contains (MC3 q d.1 0 d.2)

/-- A selectable slice is no lower than any begun pending slice.  This is the only
dominance the completion argument spends: the retained-altitude obstruction is itself
a begun slice.  Unbegun pillar targets are intentionally not ordered by their eventual
slice level; Java orders their concrete handles by the (possibly much lower) base stance. -/
def Data.guardTopSlice (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (begun bornAbove : Std.HashSet Nat) (j : Nat) : Bool :=
  pending.all fun k =>
    !D.owedReady built pending begun bornAbove (fun _ => false) k ||
      D.w.lvl[k]! ≤ D.w.lvl[j]!

/-- The full ordinary reunion population.  Unlike the target list below, every unbuilt
schematic block stays here: Java can deliberately return through work retained from an
earlier frontier even after that block is no longer adjacent to the slice's current built
edge.  Each alleged door is still admitted only when `strandReasonAgainstCore` proves its
standable exterior corridor and the real movement from its landing stance. -/
def guardOwedAll (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (_begun _bornAbove : Std.HashSet Nat)
    (_pillarChoices _abandonedLocks : List (RecordedPillarChoice × Nat)) : List C3 := Id.run do
  let mut owed : List C3 := []
  for j in pending do
    for q in D.w.slices[j]! do
      if !built.contains q then
        owed := q :: owed
  return owed

/-- The ordinary-cell domain of the no-strand guard. Unbegun live slices contribute
their whole remainder. A begun slice contributes only its same-level minted frontier,
not every future face-supported cell. -/
def guardOwed (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (begun bornAbove : Std.HashSet Nat)
    (pillarChoices abandonedLocks : List (RecordedPillarChoice × Nat)) : List C3 := Id.run do
  let pillarHeld := guardPillarHeld D.w pillarChoices abandonedLocks
  let mut owed : List C3 := []
  for j in pending do
    if D.owedReady built pending begun bornAbove pillarHeld j &&
        D.guardTopSlice built pending begun bornAbove j then
      for q in D.w.slices[j]! do
        if !built.contains q && (!begun.contains j || begunFrontier built q) then
          owed := q :: owed
  return owed

/-- The handle domain of the no-strand guard.  Explicitly committed slices are
included even when a cell is geometrically imprintable: the commitment says that the
current world reaches the slice through the recorded handle. -/
def guardPillar (D : Data) (built solidLive : Std.HashSet C3) (pending : List Nat)
    (begun bornAbove : Std.HashSet Nat)
    (pillarChoices abandonedLocks : List (RecordedPillarChoice × Nat)) : List (List C3) :=
  pending.foldl (fun acc j =>
    if D.owedReady built pending begun bornAbove (fun _ => false) j &&
        D.guardTopSlice built pending begun bornAbove j then
      let group := (D.w.slices[j]!).toList.filter fun q => !built.contains q
      if !group.isEmpty &&
          (guardPillarHeld D.w pillarChoices abandonedLocks j ||
            group.all (fun q => !imprintable solidLive q)) then
        group :: acc
      else acc
    else acc) []

/-- The delivery discharge plane: the tracked anchor raised to the discharging
placement's own movement-verified feet hint — `max(anchor, heldFeetY)`. The anchor is
the serve-derived plane the model's rows conclude at; the hint is Java's maintained
escape guarantee, verified link-by-link by the movement pass at this very placement,
and Java's delivery entitlement is the RATCHETED guarantee, not the serve landing (the
2026-08-06 finding: all 960 corpus failures at the bare anchor were pure plane residue,
delivered by `walkReach` at the hint). The model's `BraidSched` judges `DeliveredB` at
the certified plane `certY` with `atop ≤ certY` (`certLe`) and `certY ≤ e.y + 1`; the
max form renders both bounds — `anchor ≤ plane` by `le_max_left`, and the hint side is
the movement pass's own `ey = es.y ∨ es.y + 1` arithmetic. A NAMED function rather
than an inlined `max`, per the recorded mirror lesson (`orderReplay_eq`'s rfl bridge
tolerates named plumbing, not inlined computation). -/
def deliveryPlane (anchor feetY : Int) : Int := max anchor feetY

/-- The G/W/U delivery-window domains, keyed at the PRE-placement state of a serve of
slice `i`. `begunPre` recovers the pre-serve begun set (the serve stamp is the
placement's own; at a first serve no cell of the slice is built yet, so the stamp —
and only the stamp — is erased). G: the guard's domain — gates complete (schematic
and Java slice-granular), not waiting, not sealed, eligible, not frozen — marked
true (`BraidConforming.guard`). W: the same gates/waiting/seal facts with the
eligible/frozen pair left to the discharge instant, marked false — the wake fires
only if the pair is released there (`BraidConforming.wake`). U (the second list):
the wide-sealed slices, the unseal family's trigger (`BraidConforming.unseals`).

ALL THREE families judge a slice still owed cells by a live pillar commitment exactly
like any other: Java maintains its delivery too, and the model needs it judged.
`ResidentCert`'s population arms — `BraidConforming.esc` and its retained twin — read
the PLAIN `Gates`, so a live-locked slice satisfies them and owes a `DeliveredB` at the
certified plane. Judging the locked population here is what supplies that obligation,
and it costs nothing on either corpus. G/W: over every scaffold-free serve, 484,700 OLD
/ 484,856 REGEN locked slices pass that filter and every one of them is `delivered` at
`deliveryPlane` (481,483 / 481,699 by `walkReach`, the rest by `ContB`) — the
escape-guarantee ratchet is `max(escY, highest owed approach)`, and a live lock's target
IS an owed approach, so the certified plane covers it by construction. U: the locked
population never reaches the wide-seal trigger at all. `checkPillarChoice` demands
`gatesOk` of its target, so under `gatesOk j` every still-pending owner of a gate cell
of `j` is already begun, collapsing `sealedWide j` to `!javaGatesOk j` for a locked
slice — and `javaGatesOk` holds at all 463,931 pillar commitments across both corpora.
Measured directly: the wide-seal list is bit-identical under the lock filter and without
it at all 7,747,235 calls, so the model owes nothing extra for dropping it.

There is deliberately NO serviceability filter here: a slice admitted by these gates
always has a clean fitting shape at the discharge state, and at every later state the
same facts re-admit it — dead code by theorem (`Reflect.serviceable_of_domain`:
gates⇒fit over the shape menu — a begun slice serves a boundary `lateral`, clean for
free; a fresh one runs `shape_exists` off its good-slice seed, and the domain's own
`!waiting` upgrades the fit to clean — with `Gates` monotone under placements). The
old census's "no fit at any plane" B/A modes were a classifier artifact; the corrected
re-census (2026-08-06) found the residue pure plane. -/
def Data.deliveryDomains (D : Data) (built : Std.HashSet C3) (begun : Std.HashSet Nat)
    (pending : List Nat) (i : Nat) :
    List (Nat × Bool) × List Nat :=
  let begunPre := if (D.w.slices[i]!).all (fun q => !built.contains q) then
    begun.erase i else begun
  (pending.filterMap fun j =>
    if j != i && gatesOk D.w built j && D.javaGatesOk pending j &&
        !D.sealed begunPre j pending && !D.waiting built j then
      some (j, D.eligible j pending && !D.frozen built j pending)
    else none,
   pending.filter fun j =>
     j != i && D.sealedWide begunPre j pending)

/-- The delivery-window discharge: the first family member with no executable delivery
arm at the tracked window and the RESOLVED plane (`deliveryPlane` — the tracked anchor
raised to the held placement's verified feet hint), with its family tag. G members
(marked true) are tested outright; a W member only if its eligible/frozen pair is
released at THIS state (the wake's post-facts); a U member only if it is genuinely
unsealed, gated and unwaiting here (the unseal's post-facts). `none` = every
obligation delivered. -/
def Data.deliveryViolation (D : Data) (built : Std.HashSet C3) (begun : Std.HashSet Nat)
    (pending : List Nat) (window : List C3) (plane : Int)
    (dd : List (Nat × Bool) × List Nat) : Option (Nat × String) :=
  match dd.1.find? (fun jg =>
      (jg.2 || (D.eligible jg.1 pending && !D.frozen built jg.1 pending)) &&
      !D.delivered built window plane jg.1) with
  | some jg => some (jg.1, if jg.2 then "GUARD" else "WAKE")
  | none =>
    (dd.2.find? (fun j =>
      gatesOk D.w built j && !D.waiting built j && !D.sealedWide begun j pending &&
      !D.delivered built window plane j)).map (fun j => (j, "UNSEAL"))

/-- A slice carrying a PILLARED mint: some unbuilt block of it has a clean fitting shape
whose pillar-cell list is NON-empty. That rules out exactly `direct` and `lateral`
(`Shape.cells`), the only two shapes whose approach can sit above the block's own row, so
a pillared mint is a `WalkReach` witness at every plane its remainder sits at or below
(`Reflect.deliveredB_of_pillaredMint`). It is the fit premise `ResidentCert`'s population
arms carry, rendered. -/
def Data.pillaredMint (D : Data) (built : Std.HashSet C3) (i : Nat) : Bool :=
  (D.w.slices[i]!).any fun b =>
    !built.contains b &&
    (shapes b).any fun sh => fits D.w.schem built sh && cleanSh D.w built sh && !sh.cells.isEmpty

/-- **The residency populations, judged at the DISCHARGE state.** `deliveryDomains` keys
the G/W/U families at the PRE-placement state, which is where `BraidConforming`'s `guard`
and `wake` read their premises; `ResidentCert`'s three population arms — the `esc` field of
both block tiers and of every pillar tier — read theirs at the placement's POST state
instead, and the two states are not interchangeable (a placement both cleans pillar gates
and creates fits, so `Waiting` transports in neither direction, and at a re-based pair the
placed block can be a slice's sole dirty gate at exactly `lvl T = b.y + 3`). So the
residency obligation gets its own pass, at the state the model reads it: every pending
slice whose level the `lvl T ≤ atop + 1` disjunct cannot excuse, gated (schematic and Java
slice-granular), unsealed, unwaiting, peel-eligible, unfrozen, and carrying a pillared
mint, must have a delivery arm at the tracked window and the resolved discharge plane —
the same `delivered` test the family pass runs, at the same arguments.

The premise list is `ResidentCert`'s verbatim (`Braid.lean`'s `resident_of_exit`: `Gates`,
`¬ SealedOn`, `¬ Waiting`, `¬ Held`, `¬ Frozen`, `PillaredMint`), so the checker demands
exactly what a conforming item guarantees and nothing more. The served slice is NOT
excluded: if it is still pending its remainder is `cont`'s obligation at the very same
window and plane, so the model covers it too.

Measured before it shipped (probe and per-shard outputs at
`/var/tmp/owed-lock-2026-08-08/`): over every discharge instant of both corpora — 91,004
OLD and 91,010 REGEN traces — the pass imposes 6,485 obligations per corpus (5,810 of them
on pillar-locked slices, all 6,485 pillared mints), ZERO undelivered, and ZERO of them
outside the PRE-keyed G family. The last number is the point: the transport this pass
replaces is empirically the identity, and a fact that is true pointwise but uncertified is
exactly what a checker test is for. -/
def Data.escViolation (D : Data) (built : Std.HashSet C3) (begun : Std.HashSet Nat)
    (pending : List Nat) (window : List C3) (atop plane : Int) : Option Nat :=
  pending.find? fun j =>
    atop + 2 ≤ D.w.lvl[j]! &&
    gatesOk D.w built j && D.javaGatesOk pending j &&
    !D.sealed begun j pending && !D.waiting built j &&
    D.eligible j pending && !D.frozen built j pending &&
    D.pillaredMint built j &&
    !D.delivered built window plane j

/-- Advance the first column whose next owed cell is `c`. Progress is counted PER CHOICE rather than
as one global set of ever-placed cells, because a transient column is broken as soon as the block it
serves is in and the very same cells are pillared again for the next block - a global set would read
that rebuild as "already done" and find no column wanting the cell. -/
def advancePillar : List (RecordedPillarChoice × Nat) → C3 → List (RecordedPillarChoice × Nat)
  | [], _ => []
  | cp :: rest, c =>
    if pillarNext cp == some c then (cp.1, cp.2 + 1) :: rest
    else cp :: advancePillar rest c

/-- Advance EVERY column that owes `c`. Java's pillar gate is an edge out of the scaffold CELL's own
slice, so one placement completes it for every column that named the cell, not only the one the
burst is running. Used for the abandoned columns a burst declines while running a sibling that
shares their cells. -/
def advanceAllPillars (l : List (RecordedPillarChoice × Nat)) (c : C3) :
    List (RecordedPillarChoice × Nat) :=
  l.map fun cp => if pillarNext cp == some c then (cp.1, cp.2 + 1) else cp

/-- Drop the first commitment with exactly this target and cell list - the column the burst declined
to run. Matching on both is unambiguous: two columns rooted at one base differ in what they
serve. -/
def dropPillar : List (RecordedPillarChoice × Nat) → C3 → List C3 →
    List (RecordedPillarChoice × Nat)
  | [], _, _ => []
  | cp :: rest, target, cells =>
    if cp.1.target == target && cp.1.cells == cells then rest
    else cp :: dropPillar rest target cells

/-- The live commitment `dropPillar` removes, so the replay can keep holding its target's lock. -/
def findPillar : List (RecordedPillarChoice × Nat) → C3 → List C3 →
    Option (RecordedPillarChoice × Nat)
  | [], _, _ => none
  | cp :: rest, target, cells =>
    if cp.1.target == target && cp.1.cells == cells then some cp
    else findPillar rest target cells

/-- ONE COLUMN PER BURST, as an option: the burst's own target when the record a scaffold cell
selected belongs to some OTHER column, and `none` when the cell is on the burst's own column or
when no burst is running. The record is selected by the CELL alone (`pillarNext choice == some
c`), which is the whole gap this closes: without the test a burst could raise a cell of an
unrelated committed column in the middle of the act and still be read, item by item, as one
scheduler step, while its interior was no single column's run. -/
def burstOffColumn (burst : Option (C3 × Bool)) (target : C3) : Option C3 :=
  match burst with
  | some (bt, _) => if target == bt then none else some bt
  | none => none

/-- The burst's target once it has been SERVED - the window in which the act has nothing left to
do but break its own column. `none` outside a burst and before its placement. -/
def burstServed (burst : Option (C3 × Bool)) : Option C3 :=
  match burst with
  | some (bt, true) => some bt
  | _ => none

/-- **The cells this plan may still fill.** A jump-place bonus (`Cert`'s `j`/`cf` flags) claims the
player ends up standing ON the cited stance, which is only possible if that stance is a cell the
plan itself fills - Java earns the bonus exactly at `w.equals(owedTop.blockPos)` (`Planner`'s claim
emission), and its `owedTop` is either a schematic block or a committed pillar handle whose
`blockPos` is the column's base cell. Named so `Reflect.mbody` can cite the very same term. -/
def fillableOf (t : Trace) : Std.HashSet C3 :=
  t.steps.foldl (fun s step =>
      match step with
      | .pillarChoice _ _ _ cells => cells.foldl (fun s c => s.insert c) s
      | _ => s)
    (t.blocks.foldl (fun s c => s.insert c) ∅)

/-- Replay the movement script; `none` = every step valid, `some reason` at the first violation. -/
def movementReplay (t : Trace) : Option String := Id.run do
  let mut solid : Std.HashSet C3 := ∅ -- terrain + every placement: the walkable world
  let mut sealing : Std.HashSet C3 := ∅ -- terrain + schematic only: what seals corridors
  for c in t.terrain do
    solid := solid.insert c
    sealing := sealing.insert c
  let fillable := fillableOf t
  let minX := minProj t.blocks (·.x)
  let maxX := maxProj t.blocks (·.x)
  let minZ := minProj t.blocks (·.z)
  let maxZ := maxProj t.blocks (·.z)
  let mut player := t.start
  if !canStand solid player then
    return some s!"start {player.str} is not standable"
  let mut scafStanding : Std.HashSet C3 := ∅ -- pillar cells solid RIGHT NOW, not ever-placed
  -- The world and the player as the burst's chosen state left them. Every placement of a burst
  -- publishes the claim taken THERE - the plane the player was entitled to when the burst was
  -- chosen - so that is where the claim is checked. Against a mid-burst world it would be a
  -- question about a state nothing chooses at, and would reject witnesses whose stance is
  -- simply the cell the burst goes on to fill.
  let mut burstSolid : Std.HashSet C3 := ∅
  let mut burstSealing : Std.HashSet C3 := ∅
  let mut burstPlayer : C3 := t.start
  for step in t.steps do
    match step with
    | .walk c =>
      if !canStand solid c then
        return some s!"walk target {c.str} not standable"
      if !walkConnected solid player c then
        return some s!"walk target {c.str} not reachable from {player.str}"
      player := c
    | .place b f es ey cert =>
      let vSolid := if scafStanding.isEmpty then solid else burstSolid
      let vSealing := if scafStanding.isEmpty then sealing else burstSealing
      let vPlayer := if scafStanding.isEmpty then player else burstPlayer
      if let some e := checkCert vSolid vSealing fillable minX maxX minZ maxZ vPlayer f cert then
        return some e
      if let some e := checkEscape vSolid vSealing minX maxX minZ maxZ vPlayer f es ey then
        return some e
      if solid.contains b then
        return some s!"placing into solid {b.str}"
      let sideStance := player.y == b.y + 1 &&
        dirs.any fun d => player == MC3 b d.1 1 d.2
      if !(player == b || sideStance) then
        return some s!"player at {player.str} is not a stance of {b.str}"
      let faces := (dirs.map fun d => MC3 b d.1 0 d.2) ++ [MC3 b 0 1 0, MC3 b 0 (-1) 0]
      if !(faces.any solid.contains) then
        return some s!"no support face at {b.str}"
      solid := solid.insert b
      sealing := sealing.insert b
      player := MC3 b 0 1 0
      if !canStand solid player then
        return some s!"player stranded unstandable atop {b.str}"
      if !flatEscapes sealing minX maxX minZ maxZ player then
        return some s!"ambiently stuck: {player.str} cannot walk flat out of the schematic bounds"
    | .scaffold b f es ey cert =>
      if scafStanding.isEmpty then
        -- the burst starts here: this is the state that chose it
        burstSolid := solid
        burstSealing := sealing
        burstPlayer := player
      if let some e := checkCert burstSolid burstSealing fillable minX maxX minZ maxZ
          burstPlayer f cert then
        return some e
      if let some e := checkEscape burstSolid burstSealing minX maxX minZ maxZ
          burstPlayer f es ey then
        return some e
      if solid.contains b then
        return some s!"scaffold into solid {b.str}"
      if player != b then
        return some s!"scaffold not at the player's own feet: {player.str} vs {b.str}"
      solid := solid.insert b
      scafStanding := scafStanding.insert b
      player := MC3 b 0 1 0
      if !canStand solid player then
        return some s!"player stranded unstandable atop scaffold {b.str}"
      if !flatEscapes sealing minX maxX minZ maxZ player then
        return some s!"ambiently stuck: {player.str} cannot walk flat out of the schematic bounds"
    | .unscaffold c =>
      if !scafStanding.contains c then
        return some s!"unscaffolding {c.str} which is no standing scaffold of ours"
      -- The in-game reach model for breaking a scaffold cell, judged at the live feet
      -- against the occupancy of this exact instant, the target cell still solid. Exactly
      -- three cells are breakable, each with a concrete line of sight of open cells:
      -- beside-below over an edge (the side cell and its head cell open), the same one
      -- deeper (the side cell's floor too, so a two-tall column vanishes top cell first),
      -- and straight under the feet by sneaking over SOME edge whose whole four-cell sight
      -- column is open. Nothing on the whitelist is the player's own floor, feet or head
      -- cell, so the erase never disturbs the live stance the placement arms rely on.
      if c == player.down 2 then
        let peek (d : Int × Int) : Bool :=
          let s := player.side d
          !solid.contains s && !solid.contains (MC3 s 0 1 0) &&
            !solid.contains s.down && !solid.contains (s.down 2)
        if !dirs.any peek then
          return some s!"unscaffolding {c.str} without a sightline from {player.str}"
      else if dirs.any (fun d => c == (player.side d).down) then
        if solid.contains (MC3 c 0 1 0) || solid.contains (MC3 c 0 2 0) then
          return some s!"unscaffolding {c.str} without a sightline from {player.str}"
      else if dirs.any (fun d => c == (player.side d).down 2) then
        if solid.contains (MC3 c 0 1 0) || solid.contains (MC3 c 0 2 0) ||
            solid.contains (MC3 c 0 3 0) then
          return some s!"unscaffolding {c.str} without a sightline from {player.str}"
      else
        return some s!"unscaffolding {c.str} out of reach from {player.str}"
      solid := solid.erase c
      scafStanding := scafStanding.erase c
    | .pillarChoice _ _ _ _ => pure ()
    | .pillarAbandon _ _ => pure ()
    | .ret c descend =>
      -- The scaffold-free scheduler state, in executable form. A maneuver is the one action that
      -- abandons where the player stands, so a pillar left up across one is a pillar nothing
      -- comes back to break - and `BraidSched.step`'s `σ'.scaf = σ.scaf`, from an empty start,
      -- is exactly the claim that no scaffold stands where the schedule chooses again.
      if !scafStanding.isEmpty then
        return some s!"return to {c.str} launches with scaffolding still standing"
      if !canStand solid c then
        return some s!"reunion cell {c.str} not standable"
      if walkConnected solid player c then
        return some s!"return to {c.str} is not a real return: still connected to {player.str}"
      let corridor := if descend then MC3 c 0 1 0 else c
      if corridor.y > player.y then
        return some s!"return to {c.str} would be an ascent from {player.str}"
      if !flatEscapes sealing minX maxX minZ maxZ player then
        return some s!"launch {player.str} cannot walk flat out of the schematic bounds"
      if !flatEscapes sealing minX maxX minZ maxZ corridor then
        return some s!"reunion corridor {corridor.str} cannot walk flat out of the schematic bounds"
      player := c
  if !scafStanding.isEmpty then
    return some "the finished plan leaves scaffolding standing"
  return none

inductive Verdict where
  | pass (interleaved : Bool) (retained : Nat) (nslices : Nat)
  | skip (reason : String)
  | fail (detail : List String)

/-- The replay proper, at a trace whose vertical frame the ingestion contract has already
fixed: the movement pass first (block-granular, raw coordinates, nothing positional
trusted), then the order pass against the menu (slice spans, the feet hint as the
superposition plane). -/
def replayInFrame (t : Trace) : Verdict := Id.run do
  if t.blocks.isEmpty then
    return .skip "empty schematic"
  if let some reason := movementReplay t then
    return .fail [s!"MOVEMENT: {reason}"]
  let tmax : Int := maxProj t.terrain (·.y)
  let smin : Int := minProj t.blocks (·.y)
  if !t.terrain.isEmpty && tmax ≥ smin then
    return .skip s!"terrain (top {tmax}) not strictly below schematic (bottom {smin})"
  let shift : Int := if t.terrain.isEmpty then min smin 0 else tmax + 1
  let sh (c : C3) : C3 := ⟨c.x, c.y - shift, c.z⟩
  let w := mkWld (t.blocks.map sh)
  if !w.oneBottom then
    return .fail ["INPUT: executable slicer does not find exactly one schematic-gateless slice"]
  if !w.bottomSupported then
    return .fail ["INPUT: the schematic-gateless slice is not on the modeled floor"]
  let D := mkData w
  -- Block-granular replay. The state is the set of placed cells; the finished slices are
  -- derived (a slice is finished when its last cell lands, pending while any cell is
  -- unbuilt), and the slice-unlock rules are unchanged. Each block is checked against the
  -- menu at the true built world of that instant: the LEDGER (gates, peel-eligibility,
  -- reservation) at EVERY block - the reservation recheck per block is the strengthened
  -- guarantee the span audit only rechecked at completions - and the full positional serve
  -- check (a fitting shape below the feet, the guard, the entry corridor, at the feet hint)
  -- at each slice's first block, the moment it is served.
  let minX := minProj t.blocks (·.x)
  let maxX := maxProj t.blocks (·.x)
  let minZ := minProj t.blocks (·.z)
  let maxZ := maxProj t.blocks (·.z)
  let mut built : Std.HashSet C3 := ∅
  let mut solidLive : Std.HashSet C3 := ∅ -- shifted terrain + schematic AND scaffold cells
  let mut sealingLive : Std.HashSet C3 := ∅ -- shifted terrain + schematic cells only
  for tc in t.terrain do
    solidLive := solidLive.insert (sh tc)
    sealingLive := sealingLive.insert (sh tc)
  if t.terrain.isEmpty then
    -- the trace world stands on implicit ground: give the strand BFS a floor one below
    -- the schematic's bottom, spanning the padded bounds (as the Java navmesh does)
    let mut x := minX - 2
    while x ≤ maxX + 2 do
      let mut z := minZ - 2
      while z ≤ maxZ + 2 do
        solidLive := solidLive.insert ⟨x, -1, z⟩
        sealingLive := sealingLive.insert ⟨x, -1, z⟩
        z := z + 1
      x := x + 1
  let mut remCount : Array Nat := (Array.range w.slices.size).map fun i => (w.slices[i]!).size
  let mut pending : List Nat := List.range w.slices.size
  let mut begun : Std.HashSet Nat := ∅
  let mut last : Option Nat := none
  let mut switches : Nat := 0
  let mut prevSlice : Option Nat := none
  -- The tracked anchor/window pair - the trace-side rendering of the model's `(W, atop)`
  -- (`Braid.lean`'s `BraidSched`), braidOk-keyed: an ordinary serve re-bases the pair to
  -- its own landing (`BraidSched.step`'s `windowStep`), a retained serve leaves both
  -- untouched (`stepBlockRetained`), and a burst's served target applies the same rule
  -- at the burst's closing vanish (`stepPillar` re-bases, `stepPillarRetained` retains).
  -- Seeded at the walk-in: Java's escape guarantee starts at the player start
  -- (`Planner`'s constructor seeds `escapeStance` there). The anchor-vs-feetHint census
  -- (2026-08-03, both corpora)
  -- measures this serve-derived pair against Java's published plane: exact at 97.1% of
  -- scaffold-free placements; hint ABOVE at 2.6% (the escape guarantee ratchets where
  -- an at-or-above serve re-bases down - Java's plane is then strictly higher than the
  -- tracked one, so tests judged here are judged at or below Java's entitlement); hint
  -- one BELOW at 0.15% (the pre-placement claim vs post-placement anchor skew at
  -- level-ups).
  let mut windowAnchor : Int := t.start.y - shift
  let mut windowCells : List C3 := []
  -- retained serves (the PASS-RETAINED bucket): scaffold-free placements below a
  -- still-begun pending slice, `Data.braidOk`'s negation - `RetainedBlockConforming`'s
  -- `heldAbove` trigger, counted in the loop's own state
  let mut wokenServes : Nat := 0
  -- born-above tracking: a slice whose gates complete while its approach (lvl + 1) sits
  -- ABOVE the instant's verified feet plane is the peel-born-above class - the mint
  -- invariant re-locks it behind a scaffold pillar and delivers it by continuation, so
  -- the descent obligation exempts it (the audited global form "guarantee covers ALL
  -- unlocked work" is FALSE exactly for this class)
  let mut unlockSeen : Std.HashSet Nat := ∅
  let mut bornAbove : Std.HashSet Nat := ∅
  -- EVER-PLACED, per column, is what the pillar bookkeeping wants; CURRENTLY-SOLID is `solidLive`,
  -- which a vanishing takes the cell back out of. Conflating the two would read every column as
  -- unplaced the instant it is broken, and every rebuild as already done.
  let mut pillarChoices : List (RecordedPillarChoice × Nat) := []
  -- The columns this burst declined, still holding their targets locked. Java's re-lock is the
  -- slice's pillar suspension (`Slice.pillared`, set at `SliceManager.pillarCommitted`), and the
  -- `pillarAbandoned` that lifts it runs only once the served block is in - so between the
  -- abandonment record and the burst's first vanishing, an abandoned column's target is exactly
  -- as locked as a live one's. When the running column shares the cells (two targets, one base,
  -- one shape), placing them lands the pillar and releases the target right there; otherwise
  -- the release is `pillarAbandoned`, which Java runs immediately before the top-down vanishing.
  -- If the served placement made that sibling reserve-frozen, abandonment only removes the
  -- pillar ownership: after the first vanishing clears this bookkeeping lock, `frozen` itself
  -- keeps the target off-menu until the foreign drain's ordinary settle re-emits it.
  let mut abandonedLocks : List (RecordedPillarChoice × Nat) := []
  let mut scafLive : Std.HashSet C3 := ∅ -- cells a burst is standing on right now
  -- THE BURST'S SHAPE, verified rather than assumed. A burst is not a stretch of plan the checker
  -- merely tolerates while it waits for the scaffold set to empty again: it is ONE act with a form.
  -- `placePillarBundle` raises the cells of one committed column, serves EXACTLY ONE schematic
  -- block - the block that column was committed for - and vanishes the cells again. Java asserts
  -- the middle clause outright and throws when a bundle grows the build by anything other than one
  -- block, because one block is the unit a scheduler step grows by; `BraidSched.step` says the same
  -- thing from the model side, returning the scaffold set unchanged around a single unit of growth.
  --
  -- The interior of a burst is the one span whose states nothing else judges - `heldGuard` defers
  -- the descent question across it precisely because mid-act states are nobody's scheduler state -
  -- so without this field a trace could smuggle a second placement in there and be read, item by
  -- item, as a legal schedule it is not. The menu theorem treats a burst as one menu item; that
  -- reading is only about the plan in hand if the burst really placed one block.
  --
  -- The field is the target the burst's own column named (read off the choice whose residual the
  -- first cell fills - the same record `advancePillar` then walks) and whether it is in yet.
  let mut burst : Option (C3 × Bool) := none
  -- A placement's anchored no-strand guard, held until the state it is a claim about arrives.
  -- Two things defer it, and both are "ask the question where the answer is meaningful".
  --
  -- The placement's own unlock sweep must be heard first: Java records the pillar commitments
  -- that sweep produces synchronously inside `placeWork`, and the trace writes them on the lines
  -- AFTER the placement, so judging at the placement line would count as owed a slice this very
  -- placement re-locked behind a fresh column.
  --
  -- And a burst is one act. `placePillarBundle` raises a column, serves one block, and brings the
  -- scaffold set back to where it started, with no scheduler decision anywhere inside: Java never
  -- evaluates the descent invariant there (there is no loop top until the burst returns), and the
  -- model never presents those states as scheduler states (`complete_flat` visits only
  -- `σ.scaf = ∅`; the interior lives inside `placeEntryBlock`'s run, where `Inv` physics holds
  -- but menu judgments do not). Mid-act the player stands on a one-cell island the act is about to
  -- dismantle, so a scheduler-level question asked there answers about nobody's state. The guard
  -- is therefore held across the burst and discharged at the instant the scaffold set empties -
  -- the burst's closing state, judged against THAT world, from the perch atop the block it served.
  -- The trace only offers the interior instants because `dumpTrace` snapshots every placement.
  -- Interior PHYSICS is not deferred: the movement pass walks every cell of every burst.
  --
  -- The fields are the perch, the escape stance and plane, the slice for a schematic block
  -- (`none` for a scaffold cell), and the cell as the trace spells it.
  let mut heldGuard : Option (C3 × C3 × Int × Option Nat × String) := none
  -- The held delivery-window obligations: at every schematic placement the PRE-placement
  -- domains of the three delivery families are recorded — G (the guard: gated, unwaiting,
  -- unsealed, eligible, unfrozen slices, `BraidConforming.guard`), W (the wake: the same
  -- gates/waiting/seal facts, the eligible/frozen pair released only at the post state,
  -- `BraidConforming.wake`), U (the unseal: the wide-sealed slices, `BraidConforming.
  -- unseals`) — together with the placement's own movement-verified feet hint, and each
  -- family member is tested for an executable delivery arm (`delivered`) at the tracked
  -- window and the RESOLVED discharge plane (`deliveryPlane` — the tracked anchor raised
  -- to the held hint, the checker's rendering of the model's certified plane `certY`;
  -- the anchor is `windowStep W b`'s for the ordinary row, the retained `atop` for the
  -- retained one — the loop's braidOk-keyed pair is exactly that dispatch). Held across
  -- bursts exactly as `heldGuard` is: a burst's obligations conclude at its closing
  -- scaffold-free state (`stepPillar`'s post-state), after the closing vanish has
  -- applied the anchor rule, at the burst claim's own feet (the burst's `.place` line
  -- carries them, exactly as `heldGuard` carries its plane). A held obligation is never
  -- silently dropped: only `.place` writes this slot, and it always writes `heldGuard`
  -- in the same breath, so the tail's undischarged-guard check covers both.
  let mut windowDeliv : Option ((List (Nat × Bool) × List Nat) × Int × String) := none
  -- the trailing walk is a sentinel: the order pass ignores walks, so it does nothing except
  -- resolve a guard held by a trace's final placement
  for step in t.steps.push (.walk t.start) do
    let recordsPillar := match step with
      | .pillarChoice .. => true
      | .pillarAbandon .. => true
      | _ => false
    if !recordsPillar && scafLive.isEmpty then
      if let some (gperch, gpes, gpey, gslice, gname) := heldGuard then
        heldGuard := none
        let owedAll :=
          guardOwedAll D built pending begun bornAbove pillarChoices abandonedLocks
        let owed := guardOwed D built pending begun bornAbove pillarChoices abandonedLocks
        let owedPillar :=
          guardPillar D built solidLive pending begun bornAbove pillarChoices abandonedLocks
        match strandReasonAny solidLive sealingLive w.schem minX maxX minZ maxZ
            gperch gpes gpey owedAll (guardHandles pillarChoices) owed owedPillar with
        | some ws =>
          match gslice with
          | some i =>
            let mut lines := [s!"block {gname} of slice {i} STRANDS the player: owed block " ++
              s!"{ws.str} is unreachable from the forced perch (no move, no descending " ++
              "return whose landing covers it)"]
            for j in pending do
              lines := lines ++ [D.statusLine built pending j]
            return .fail lines
          | none =>
            return .fail [s!"scaffold {gname} STRANDS the player: owed block {ws.str} " ++
              "is unreachable from the forced perch and verified descending reunion"]
        | none => pure ()
      -- the delivery-window discharge: the test window is the tracked one of the
      -- discharge state — post-placement for a scaffold-free serve, the closing
      -- state's for a burst — and the test plane is `deliveryPlane`, the tracked
      -- anchor raised to the held placement's verified feet hint
      if let some (dd, dfeet, dname) := windowDeliv then
        windowDeliv := none
        match D.deliveryViolation built begun pending windowCells
            (deliveryPlane windowAnchor dfeet) dd with
        | some (jv, fam) =>
          let mut lines := [s!"block {dname} DELIVERY-{fam}: pending slice {jv} " ++
            s!"(lvl {w.lvl[jv]!}) has no delivery arm at the discharge plane " ++
            s!"{deliveryPlane windowAnchor dfeet} (tracked anchor {windowAnchor}, " ++
            s!"held feet {dfeet})"]
          for j in pending do
            lines := lines ++ [D.statusLine built pending j]
          return .fail lines
        | none => pure ()
        -- the residency discharge: the same window and plane, but the population read at
        -- THIS state - `ResidentCert`'s arms are keyed at the placement's post-state, and
        -- the family domains above are keyed at its pre-state
        match D.escViolation built begun pending windowCells windowAnchor
            (deliveryPlane windowAnchor dfeet) with
        | some jv =>
          let mut lines := [s!"block {dname} RESIDENCY: pending slice {jv} " ++
            s!"(lvl {w.lvl[jv]!}) carries a pillared mint above the tracked anchor " ++
            s!"{windowAnchor} with no delivery arm at the discharge plane " ++
            s!"{deliveryPlane windowAnchor dfeet} (held feet {dfeet})"]
          for j in pending do
            lines := lines ++ [D.statusLine built pending j]
          return .fail lines
        | none => pure ()
    match step with
    -- NO MOVEMENT AFTER THE SERVE. Between the block a burst serves and the vanishing that closes
    -- the act there is nothing left for the act to do but break its own column, and Java does it
    -- from where the placement left the player: `placePillarBundle` places, then unwinds top-down
    -- from the perch atop the block it just served. A step that walked away in there would move
    -- the act's CLOSING state - the one state the whole burst is judged at, where the held guard,
    -- the delivery window and the anchor rule are all discharged - to somewhere the act never
    -- chose. The model says the same thing from its side: a block-tier step ends with the player
    -- atop the block it placed (`placeEntryBlock`'s `feet = b.up`), so a burst that moved after
    -- its serve would not be one of those steps at all.
    | .walk _ =>
      match burstServed burst with
      | some btarget =>
        return .fail [s!"the burst on the column serving {btarget.str} WALKS after serving that " ++
          "block: a bundle vanishes its column from the perch the placement left the player on"]
      | none => pure ()
    | .ret _ _ =>
      match burstServed burst with
      | some btarget =>
        return .fail [s!"the burst on the column serving {btarget.str} launches a MANEUVER " ++
          "after serving that block: a bundle vanishes its column from the perch the placement " ++
          "left the player on"]
      | none => pure ()
    | .unscaffold c =>
      solidLive := solidLive.erase (sh c)
      scafLive := scafLive.erase (sh c)
      abandonedLocks := []
      -- the burst closes when the last of its cells goes: the act is over, so its shape is due
      if scafLive.isEmpty then
        match burst with
        | some (btarget, false) =>
          return .fail [s!"the burst on the column serving {btarget.str} broke its cells " ++
            "without ever placing that block: a bundle raises a column, serves the ONE block " ++
            "the column was committed for, and only then vanishes"]
        | some (btarget, true) =>
          -- the burst's served target applies the braidOk-keyed anchor rule at the
          -- act's closing state: an at-or-above target re-bases (`stepPillar`), a
          -- below-begun one retains (`stepPillarRetained`); the PASS-RETAINED bucket
          -- counts only scaffold-free serves, so no `wokenServes` here
          match w.sliceOf.get? btarget with
          | some ib =>
            if D.braidOk begun ib pending btarget.y then
              windowCells := btarget :: windowCells.filter (fun q => q.y == btarget.y)
              windowAnchor := btarget.y + 1
          | none => pure ()
          burst := none
        | none => burst := none
    | .pillarAbandon target cells =>
      match findPillar pillarChoices (sh target) (cells.map sh) with
      | some cp => abandonedLocks := cp :: abandonedLocks
      | none => pure ()
      pillarChoices := dropPillar pillarChoices (sh target) (cells.map sh)
    | .pillarChoice target name forced cells =>
      let target' := sh target
      let cells' := cells.map sh
      match D.checkPillarChoice built solidLive pending begun target' name cells' false with
      | some reason =>
        let mode := if forced then "forced" else "scored"
        return .fail [s!"PILLAR CHOICE {mode} {name}@{target.str} OFF-MENU: {reason}"]
      | none =>
        pillarChoices := (⟨target', name, forced, cells'⟩, 0) :: pillarChoices
    | .scaffold b f pes pey _ =>
      -- the scaffold gate (Java's `cellGateBoxClear`): never in a schematic cell, and every
      -- schematic cell in the scaffold's own gate box already built (the model's
      -- `Step.scaffold` preconditions)
      let c := sh b
      if w.schem.contains c then
        return .fail [s!"scaffold {b.str} placed in a schematic cell"]
      if !(c.gateCells.all fun q => !w.schem.contains q || built.contains q) then
        return .fail [s!"scaffold {b.str} violates the cellGateBoxClear gate (a schematic " ++
          "cell in its gate box is unbuilt)"]
      let some pair := pillarChoices.find? fun choice => pillarNext choice == some c
        | return .fail [
            s!"scaffold {b.str} is not the next residual cell of any recorded pillar choice"]
      let choice := pair.1
      -- ONE COLUMN PER BURST. `placePillarBundle` raises the cells of ONE committed column, and a
      -- burst that interleaved a second column's residuals would decompose into no single
      -- `placeEntryBlock` run - there would be no state in the model to judge the foreign cell
      -- against, exactly as there is none for a second placement. Like the `.place` arm's own
      -- shape test this is a question about the FORM of the act, prior to every menu question
      -- below, so it is asked first.
      match burstOffColumn burst choice.target with
      | some btarget =>
        return .fail [s!"scaffold {b.str} advances the column serving {choice.target.str} " ++
          s!"inside the burst on the column serving {btarget.str}: a bundle raises ONE column"]
      | none => pure ()
      let (shapeNow, cellsNow) :=
        if pair.2 > 0 then ("diag1", [c]) else (choice.shape, choice.cells)
      let stagedDirty :=
        choice.shape == "diag2" && pair.2 == 0 &&
          match choice.cells with
          | lower :: upper :: [] =>
            lower == c &&
              upper.gateCells.any fun q => w.schem.contains q && !built.contains q
          | _ => false
      match D.checkPillarChoice built solidLive pending begun
          choice.target shapeNow cellsNow (!stagedDirty) with
      | some reason =>
        return .fail [
          s!"SCAFFOLD {b.str} PASSES THE STAGED JAVA CHOICE PROTOCOL BUT IS OFF THE " ++
            s!"PROVED HISTORICAL PILLAR MENU for {choice.shape}@{choice.target.str}: {reason}"]
      | none => pure ()
      -- the burst opens on the column this first cell belongs to, and that column's target is the
      -- one block the act is entitled to serve
      if scafLive.isEmpty then
        burst := some (choice.target, false)
      solidLive := solidLive.insert c
      scafLive := scafLive.insert c
      pillarChoices := advancePillar pillarChoices c
      abandonedLocks := advanceAllPillars abandonedLocks c
      -- the unlock instant asks what Java still holds back, so it counts the abandoned columns too
      let pillarHeld (j : Nat) : Bool :=
        (pillarChoices ++ abandonedLocks).any fun active =>
          match w.sliceOf.get? active.1.target with
          | none => false
          | some i => i == j && (pillarNext active).isSome
      -- A final scaffold can hard-unlock its target. Record that unlock at this
      -- placement's verified superposition plane, just as for a schematic gate.
      for j in pending do
        if !unlockSeen.contains j && gatesOk D.w built j && !pillarHeld j then
          unlockSeen := unlockSeen.insert j
          if w.lvl[j]! + 1 > f - shift then
            bornAbove := bornAbove.insert j
      -- The staged operational guard/residency check: after the literal scaffold
      -- placement, every IMPRINTABLE future block of every unlocked, unsuspended,
      -- non-pillar-locked target must retain direct/reunion access, its stance-backed
      -- approach corridor, or the flat leap (`strandReason`'s domain and arms - Java's
      -- imprinted-work descent guard in per-work form). Held, and discharged where
      -- `heldGuard` says.
      heldGuard := some (MC3 c 0 1 0, sh pes, pey - shift, none, b.str)
    | .place p f pes pey _ =>
      let c := sh p
      -- Mid-burst the only admissible placement is the burst's own target, and only once. This is
      -- a question about the SHAPE of the act, prior to every menu question below, so it is asked
      -- first: a burst that lays two blocks decomposes into neither one scheduler step nor two, and
      -- there is no state in the model to judge its second block against.
      match burst with
      | some (btarget, bserved) =>
        if bserved then
          return .fail [s!"block {p.str} is a SECOND schematic placement inside the burst on " ++
            s!"the column serving {btarget.str}: a bundle grows the build by exactly one block"]
        if c != btarget then
          return .fail [s!"block {p.str} is placed mid-burst but is not {btarget.str}, the " ++
            "target the burst's own pillar column was committed for"]
        burst := some (btarget, true)
      | none => pure ()
      match w.sliceOf.get? c with
      | none => return .fail [s!"placement {p.str} not in schematic"]
      | some i =>
        let feetY := f - shift
        if prevSlice != some i then
          switches := switches + 1
        prevSlice := some i
        -- the load-bearing pillar prohibition, judged against the LIVE commitments and unscoped:
        -- no block of a slice a committed column still owes cells to may be placed
        let pillarLocked := pillarChoices.any fun active =>
          match w.sliceOf.get? active.1.target with
          | none => false
          | some k => k == i && (pillarNext active).isSome
        if pillarLocked then
          return .fail [s!"block {p.str} of slice {i} is still locked behind a " ++
            "recorded pillar residual"]
        -- the positional serve check, once, when the slice is first served
        if !begun.contains i then
          match D.checkStep built pending last feetY i with
          | some reason =>
            let head := s!"serve {i} (lvl {w.lvl[i]!}, {(w.slices[i]!).size} blocks) at {p.str}"
            let mut lines := [s!"{head} OFF-MENU at first block: {reason}"]
            for j in pending do
              lines := lines ++ [D.statusLine built pending j]
            return .fail lines
          | none => pure ()
          -- the entry seal, at EVERY first serve. A burst is ONE act judged at its opening
          -- state, so the questions a scaffold-free serve answers its served block must
          -- answer too; and this test reads only `begun`, `pending` and the served index,
          -- none of which move between the scaffold that opens a burst and the block it
          -- serves, so asking it here asks it at the opening state.
          if !D.entrySealOk begun i pending then
            let mut lines := [s!"serve {i} (lvl {w.lvl[i]!}) at {p.str} ENTRY-SEALED: a begun " ++
              "pending slice owns a schematic gate cell of it, or it begins directly under " ++
              "a begun slice's cells (own-column mirror)"]
            for j in pending do
              lines := lines ++ [D.statusLine built pending j]
            return .fail lines
          begun := begun.insert i
        -- the ledger menu, rechecked against the built world at EVERY block
        if !gatesOk D.w built i then
          return .fail [s!"block {p.str} of slice {i}: gates incomplete at the built world"]
        if !D.eligible i pending then
          return .fail [s!"block {p.str} of slice {i}: not peel-eligible (deeper pending charge)"]
        if !D.reserveOk built i pending then
          let mut lines := [s!"block {p.str} of slice {i} (lvl {w.lvl[i]!}): reserve broken " ++
            "mid-slice (a prior placement took the last direct support of a dangerous " ++
            "unseeded ring)"]
          for j in pending do
            lines := lines ++ [D.statusLine built pending j]
          return .fail lines
        -- Java refuses to serve a reserve-frozen slice outright (`reserveFrozen`
        -- re-locks it), so the ledger menu carries the refusal as its own row
        if D.frozen built i pending then
          return .fail [s!"block {p.str} of slice {i} is reserve-frozen"]
        -- the G/W/U delivery-window domains, keyed at the PRE-placement state (built is
        -- still pre-write here; `deliveryDomains` recovers the pre-serve begun set)
        let dd := D.deliveryDomains built begun pending i
        -- the braidOk-keyed routing slot: an ordinary serve re-bases the tracked
        -- anchor/window to its own landing (`windowStep`), a retained serve - below a
        -- begun pending slice, the retained-altitude block tier - leaves both untouched
        -- and counts for the PASS-RETAINED bucket, its obligations being the
        -- surrounding per-block checks at the retained superposition plane
        if scafLive.isEmpty then
          if D.braidOk begun i pending c.y then
            windowCells := c :: windowCells.filter (fun q => q.y == c.y)
            windowAnchor := c.y + 1
          else
            wokenServes := wokenServes + 1
        -- place the block; a slice finishes when its last cell lands
        built := built.insert c
        solidLive := solidLive.insert c
        sealingLive := sealingLive.insert c
        remCount := remCount.set! i (remCount[i]! - 1)
        if remCount[i]! == 0 then
          pending := pending.filter (· != i)
          last := some i
        -- the reservation's UNTOUCHED form, judged at the post-placement state and at
        -- EVERY placement: every dangered pending ring keeps an unbuilt direct support
        -- whose owning slice is pending and UNBEGUN, or carries its own wake - the
        -- braid's strengthening of reserveOk, barring the placements that trap a ring's
        -- reserve inside part-built work. A burst's served block answers it too: its
        -- inputs are frozen across the act's interior, so this post-state is the burst's
        -- opening world plus the one block the act serves
        if !D.reserveUntouchedOk built begun pending then
          let mut lines := [s!"block {p.str} of slice {i} (lvl {w.lvl[i]!}) traps a " ++
            "dangered ring: no unbuilt direct support left in an untouched pending " ++
            "slice (reserve must survive in unbegun work)"]
          for j in pending do
            lines := lines ++ [D.statusLine built pending j]
          return .fail lines
        -- record fresh unlocks at this instant's verified plane
        for j in pending do
          if !unlockSeen.contains j && gatesOk D.w built j then
            unlockSeen := unlockSeen.insert j
            if w.lvl[j]! + 1 > feetY then
              bornAbove := bornAbove.insert j
        -- the anchored no-strand guard: the placement leaves the player atop the fresh
        -- block, and every IMPRINTABLE future block of a ready slice must retain
        -- direct/reunion access, its stance-backed approach corridor, or the flat leap
        -- (`strandReason`'s domain and arms - Java's imprinted-work descent guard in
        -- per-work form; floating cells enter the domain when their support lands).
        -- Held, and discharged where `heldGuard` says.
        heldGuard := some (MC3 c 0 1 0, sh pes, pey - shift, some i, p.str)
        windowDeliv := some (dd, feetY, p.str)
  -- A guard is discharged at the closing scaffold-free state, so one still outstanding here means
  -- the trace never produced that state: a burst whose vanishings are missing or truncated away.
  -- The deferral must not turn a torn trace into a silent pass.
  if let some (_, _, _, _, gname) := heldGuard then
    return .fail [s!"the no-strand guard for {gname} was never discharged: the burst it belongs " ++
      "to never returned to a scaffold-free state"]
  if !scafLive.isEmpty then
    return .fail [s!"the finished plan leaves scaffolding standing at " ++
      s!"{scafLive.toList.map (·.str)}"]
  for choice in pillarChoices do
    if (pillarNext choice).isSome then
      return .fail [s!"pillar choice for {choice.1.target.str} was not fully placed: " ++
        s!"{(choice.1.cells.drop choice.2).map (·.str)}"]
  if !pending.isEmpty then
    return .fail [s!"{pending.length} slices left unplaced"]
  if begun.size != w.slices.size then
    return .fail [s!"placed {begun.size} slices but schematic has {w.slices.size}"]
  return .pass (switches > w.slices.size) wokenServes w.slices.size

/-- **The ingestion contract, as a test the verdict runs.** The model's ground is the whole
half-space below `y = 0`, so the correspondence every reflected row is read through admits
exactly one terrain shape: ONE plate, every cell of it on the ground row `y = -1`, with the
player standing on it. `parseTrace` normalizes the plate's TOP row to `y = -1`; this asks for
the rest of the shape, and asking it here is what turns those facts from an argument about
the corpus into a consequence of the verdict. The stance test is `canStand` at the
terrain-only world written out: on a single ground row the two clearance conjuncts are free
(`y = 0` and `y = 1` are not `y = -1`), so standing is exactly "feet on the ground plane over
an occupied column". Everything else about the frame the replay then derives - with the plate
at `y = -1` the terrain-below-schematic filter puts every schematic cell at `y ≥ 0`, and the
order pass's own shift computes to `0`. -/
def ingestOk (t : Trace) : Bool :=
  !t.terrain.isEmpty && t.terrain.all (fun c => c.y == -1) && t.start.y == 0 &&
    t.terrain.contains ⟨t.start.x, -1, t.start.z⟩

/-- The four *physical* symbols relevant to the test validator's independent burst-phase
pass. `pillarChoice` and `pillarAbandon` are trace metadata attached to a physical step,
not actions iterated by Java's `burstPhase`, so `burstKind` erases them. -/
inductive BurstKind where
  | scaffold | place | unscaffold | other
  deriving DecidableEq

def burstKind : TStep → Option BurstKind
  | .walk _ => some .other
  | .scaffold _ _ _ _ _ => some .scaffold
  | .place _ _ _ _ _ => some .place
  | .unscaffold _ => some .unscaffold
  | .pillarChoice _ _ _ _ => none
  | .pillarAbandon _ _ => none
  | .ret _ _ => some .other

/-- The proof object produced by the test validator's `burstPhase` recognizer. -/
inductive BurstKindShape : List BurstKind → Type
  | nil : BurstKindShape []
  | skip {k : BurstKind} {ks : List BurstKind} (hne : k ≠ .scaffold)
      (h : BurstKindShape ks) : BurstKindShape (k :: ks)
  | burst1 {ks : List BurstKind} (h : BurstKindShape ks) :
      BurstKindShape (.scaffold :: .place :: .unscaffold :: ks)
  | burst2 {ks : List BurstKind} (h : BurstKindShape ks) :
      BurstKindShape (.scaffold :: .scaffold :: .place :: .unscaffold :: .unscaffold :: ks)

def parseBurstKinds : (ks : List BurstKind) → Option (BurstKindShape ks)
  | [] => some .nil
  | .scaffold :: .scaffold :: .place :: .unscaffold :: .unscaffold :: rest =>
      (parseBurstKinds rest).map BurstKindShape.burst2
  | .scaffold :: .place :: .unscaffold :: rest =>
      (parseBurstKinds rest).map BurstKindShape.burst1
  | .scaffold :: _ => none
  | .place :: rest => (parseBurstKinds rest).map (BurstKindShape.skip (by simp))
  | .unscaffold :: rest => (parseBurstKinds rest).map (BurstKindShape.skip (by simp))
  | .other :: rest => (parseBurstKinds rest).map (BurstKindShape.skip (by simp))

def burstKindsOk (ks : List BurstKind) : Bool := (parseBurstKinds ks).isSome

/-- After erasing only the two bookkeeping records, a scaffold may occur only in one
complete `S [S] P U [U]` atom; every other *physical* step is admitted only between atoms.
Thus a walk or return still interrupts a burst, while synchronous `K`/`A` records do not.
The movement replay separately checks that the vanished cells are the ones standing. -/
def burstShapeOk (steps : List TStep) : Bool := burstKindsOk (steps.filterMap burstKind)

/-- Regression: synchronous pillar bookkeeping is invisible to the physical grammar. -/
theorem burstShapeOk_erases_bookkeeping (b p pes c target : C3) (f pey : Int)
    (cert : Cert) :
    burstShapeOk [.scaffold b f pes pey cert, .pillarChoice target "diag2" false [],
      .place p f pes pey cert, .pillarAbandon target [], .unscaffold c] = true := by
  rfl

/-- Regression: actual movement remains visible and cannot interrupt a draining burst. -/
theorem burstShapeOk_rejects_walk_in_burst (b p pes c w : C3) (f pey : Int)
    (cert : Cert) :
    burstShapeOk [.scaffold b f pes pey cert, .place p f pes pey cert, .walk w,
      .unscaffold c] = false := by
  rfl

/-- Regression: a return maneuver is likewise a physical interruption, not metadata. -/
theorem burstShapeOk_rejects_return_in_burst (b p pes c r : C3) (f pey : Int)
    (cert : Cert) (descend : Bool) :
    burstShapeOk [.scaffold b f pes pey cert, .place p f pes pey cert, .ret r descend,
      .unscaffold c] = false := by
  rfl

/-- Replay a trace: the ingestion contract first, then the replay proper. A trace whose
world is not in the model's frame is an input-contract violation, not a plan defect, so it
is skipped rather than failed - the same treatment the terrain-below-schematic filter gets. -/
def replay (t : Trace) : Verdict :=
  if ingestOk t then
    if burstShapeOk t.steps.toList then replayInFrame t
    else .fail ["burst discipline: expected S [S] P U [U] with nothing interleaved"]
  else .skip "ingestion: terrain is not one ground-row plate with the start standing on it"

/-- The menu, evaluated at an instant: replay the first `k` schematic placements (with
every intervening scaffold), then judge EVERY pending slice - the ledger and positional
serve checks at the instant's feet plane (the `k+1`-th placement's hint, the plane Java
chose under), and the anchored no-strand guard per candidate block. This is the
counterfactual reading the replay gate cannot see: the replay checks the block Java
chose; this enumerates what the menu offered and why the rest was off it. -/
partial def menuAt (t : Trace) (k : Nat) : List String := Id.run do
  let tmax : Int := maxProj t.terrain (·.y)
  let smin : Int := minProj t.blocks (·.y)
  let shift : Int := if t.terrain.isEmpty then min smin 0 else tmax + 1
  let sh (c : C3) : C3 := ⟨c.x, c.y - shift, c.z⟩
  let w := mkWld (t.blocks.map sh)
  let D := mkData w
  let minX := minProj t.blocks (·.x)
  let maxX := maxProj t.blocks (·.x)
  let minZ := minProj t.blocks (·.z)
  let maxZ := maxProj t.blocks (·.z)
  let mut built : Std.HashSet C3 := ∅
  let mut solidLive : Std.HashSet C3 := ∅
  let mut sealingLive : Std.HashSet C3 := ∅
  for tc in t.terrain do
    solidLive := solidLive.insert (sh tc)
    sealingLive := sealingLive.insert (sh tc)
  let mut remCount : Array Nat := (Array.range w.slices.size).map fun i => (w.slices[i]!).size
  let mut pending : List Nat := List.range w.slices.size
  let mut begun : Std.HashSet Nat := ∅
  let mut last : Option Nat := none
  -- the instant's (feet plane, escape stance, escape plane), found when the k-th
  -- placement is reached; `none` while still replaying toward it
  let mut instant : Option (Int × C3 × Int) := none
  let mut nP := 0
  let mut unlockSeen : Std.HashSet Nat := ∅
  let mut bornAbove : Std.HashSet Nat := ∅
  for step in t.steps do
    if instant.isNone then
      match step with
      | .scaffold b _ _ _ _ =>
        solidLive := solidLive.insert (sh b)
      | .unscaffold c =>
        solidLive := solidLive.erase (sh c)
      | .pillarChoice _ _ _ _ => pure ()
      | .place p f pes pey _ =>
        if nP == k then
          instant := some (f - shift, sh pes, pey - shift)
        else
          nP := nP + 1
          let c := sh p
          match w.sliceOf.get? c with
          | none => pure ()
          | some i =>
            built := built.insert c
            solidLive := solidLive.insert c
            sealingLive := sealingLive.insert c
            remCount := remCount.set! i (remCount[i]! - 1)
            if remCount[i]! == 0 then
              pending := pending.filter (· != i)
              last := some i
            begun := begun.insert i
            for j in pending do
              if !unlockSeen.contains j && gatesOk D.w built j then
                unlockSeen := unlockSeen.insert j
                if w.lvl[j]! + 1 > f - shift then
                  bornAbove := bornAbove.insert j
      | _ => pure ()
  let some (feetY, esNow, eyNow) := instant
    | return [s!"MENU {t.name}: instant {k} is beyond the trace ({nP} placements)"]
  let mut lines := [s!"MENU {t.name} @ instant {nP} (feet plane {feetY}, shifted):"]
  for j in pending do
    let serve := if begun.contains j then "mid-span (begun)"
      else match D.checkStep built pending last feetY j with
      | none => "serve OK"
      | some r => s!"serve FAILS: {r}"
    lines := lines ++ [s!"slice {j} lvl={w.lvl[j]!} ({(w.slices[j]!).size} blocks): {serve}"]
    for bb in w.slices[j]! do
      if !built.contains bb then
        let built' := built.insert bb
        let solid' := solidLive.insert bb
        let sealing' := sealingLive.insert bb
        let pending' := if remCount[j]! == 1 then pending.filter (· != j) else pending
        let begun' := begun.insert j
        let mut owed : List C3 := []
        let mut owedPillar : List (List C3) := []
        for j' in pending' do
          if gatesOk D.w built' j' && !D.waiting built' j' &&
              !D.sealed begun' j' pending' &&
              D.eligible j' pending' && !D.frozen built' j' pending' &&
              !(bornAbove.contains j' ||
                (!unlockSeen.contains j' && w.lvl[j']! + 1 > feetY)) then
            for q in w.slices[j']! do
              if q != bb && !built'.contains q then
                owed := q :: owed
            let group := (w.slices[j']!).toList.filter fun q => q != bb && !built'.contains q
            if !group.isEmpty && group.all (fun q => !imprintable solid' q) then
              owedPillar := group :: owedPillar
        let verdict := match strandReasonAny solid' sealing' w.schem minX maxX minZ maxZ
            (MC3 bb 0 1 0) esNow eyNow owed [] owed owedPillar with
          | none => "no strand"
          | some ws => s!"STRANDS the player below owed {ws.str}"
        lines := lines ++ [s!"    place {bb.str} -> {verdict}"]
  return lines

end Conformance

open Conformance in
partial def main (args : List String) : IO UInt32 := do
  if let "--menu" :: file :: kStr :: [] := args then
    let text ← IO.FS.readFile file
    match parseTrace text with
    | .error e =>
      IO.println s!"parse: {e}"
      return 1
    | .ok t =>
      for l in menuAt t kStr.toNat! do
        IO.println l
      return 0
  let mut files : Array System.FilePath := #[]
  for a in args do
    let p : System.FilePath := a
    if ← p.isDir then
      for e in ← p.readDir do
        if e.path.extension == some "txt" then
          files := files.push e.path
    else
      files := files.push p
  -- Replay on every core. The traces are independent and `replay` is pure, so each
  -- chunk of files is read on the main thread and its parse+replay spawned as pool
  -- tasks (the Lean task pool sizes itself to the machine; chunking bounds how many
  -- trace texts are in memory at once). Verdicts drain in file order, so the output
  -- is byte-identical to the sequential driver's.
  let mut nPass := 0
  let mut nInter := 0
  let mut nRetained := 0
  let mut nSkip := 0
  let mut nFail := 0
  let chunk := 512
  let mut i := 0
  while i < files.size do
    let mut spawned : Array (System.FilePath × Task (Except String (String × Verdict))) := #[]
    for f in files.extract i (min files.size (i + chunk)) do
      let text ← IO.FS.readFile f
      spawned := spawned.push (f, Task.spawn fun _ =>
        match parseTrace text with
        | .error e => .error e
        | .ok t => .ok (t.name, replay t))
    for (f, tk) in spawned do
      match tk.get with
      | .error e =>
        nFail := nFail + 1
        IO.println s!"FAIL {f} parse: {e}"
      | .ok (name, v) =>
        match v with
        -- The verdict collapse (owner-ruled, 2026-08-07): one pass category. The
        -- interleaved/retained distinctions are dispatch bookkeeping of PROVEN tiers,
        -- not verdict grades, so they live on the summary line only; every passing
        -- trace prints one file-keyed PASS line, which is what makes the collapse
        -- auditable (the pass-line set must be the union of the old three buckets).
        | .pass interleaved retained n =>
          nPass := nPass + 1
          if retained > 0 then
            nRetained := nRetained + 1
          else if interleaved then
            nInter := nInter + 1
          IO.println s!"PASS {name} [{f}] ({n} slices)"
        | .skip r =>
          nSkip := nSkip + 1
          IO.println s!"SKIP {name}: {r}"
        | .fail lines =>
          nFail := nFail + 1
          IO.println s!"FAIL {name} [{f}]"
          for l in lines do
            IO.println s!"  {l}"
    i := i + chunk
  IO.println (s!"== conformance: {nPass} pass ({nInter} interleaved, {nRetained} retained), " ++
    s!"{nSkip} skip, {nFail} fail ({files.size} traces)")
  return if nFail == 0 then 0 else 1
