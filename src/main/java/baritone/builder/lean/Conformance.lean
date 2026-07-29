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
built-set. Gates and eligibility persist by `menu_mono` (the ledger menu never shrinks —
proven), so their per-block recheck is a formality; the reservation — the one designed
non-monotone rule, `Frozen` being exactly the hand-off of a ring's last direct supports
to a begun slice — is the substantive per-block guarantee (the span audit only rechecked
it at completions). A slice's within-slice order is unconstrained; a trace whose slices
interleave (blocks of different slices interspersed) is flagged `INTERLEAVED`.

This file is the fast, UNVERIFIED twin of the trust-chain core: the ledger menu is
decidable outright (`Progress.lean`'s final section — `Decidable (LedgerStep …)`,
`Decidable (ReserveFor …)`, and `replayB_sound`: a passing span replay is a
ledger-conforming completion order of the proven menu), while this exe computes the
same ledger semantics over hash sets, fast enough for whole corpora, and adds the
positional diagnostics (shapes, guard, entry) the certificate deliberately omits — the
Δ3 axis. Its verdicts have screening standing; certificates come from `decide`-ing the
menu itself.

Each `M` line is Java's complete imprinted registry immediately before the following
placement. The movement pass independently checks every record's kind-specific stance,
standability, freshness, support, landing column, and schematic gates, then requires the
selected block and actual stance to be exactly one of those records. The order pass checks
every schematic record against the reconstructed gate/peel/reservation ledger and every
scaffold record against the next residual cell of a recorded pillar choice. This is an
exact snapshot of the Java menu, not the older inference from the chosen placement alone.
The order pass also checks the producer direction. A reconstructed cell-ready owner or
gate-clean next pillar residual may be absent only when one of its gate-box cells belongs
to a strictly lower pending slice. That is Java's conservative whole-slice gate map;
absence without the explicit descending blocker fails.

Persistent scaffolding is included as an explicit two-stage trace. A `K` line is
the historical `scaffoldOnto` or forced-proximity commitment (target block, exact
shape, bottom-up cells) emitted at selection time; later `C` lines must consume those
cells in order. Selection and each cell's own gate are checked against Java's staged
commitment protocol. At each actual scaffold placement the checker separately tests
the readily executable fields of `Braid.HistoricalPillarMenu`: target gates,
peel/reserve state, the current cell's staged gate, low-cell order, entry seal, and
the shared post-work accessibility guarantee. Whole-shape cleanliness remains required
for its ordinary arm; the
historical arm admits a dirty `diag2` lower cell and later recognizes the exact
residual `diag1`. The checker also treats every active historical residual as a real
gate of its target and runs the anchored no-strand check after scaffold placements,
not only schematic blocks. `PillarHistory` and
`BraidSched.executeHistoricalPillar` prove the corresponding history-bearing menu and
transition for re-based cases; `executeRetainedHistoricalPillar` proves the cross-level
case preserves history, the complete `WorkPost`, and every structural scheduler field
unconditionally. `WorkPost` now separates `ResidencyPost` from
`WorkAccess`, matching the two executable checks instead of calling the residency
certificate alone accessibility. This executable is still not a soundness theorem for the
full record: its boolean guard/residency checks need equivalence proofs to the propositions,
and the history-derived owed filter needs a refinement to `WorkAccess`'s ready population.

Trace mapping notes (the honest gaps, PLAN §13):
* Block-by-block: the built set carries partial slices exactly as they occur, and the
  ledger is judged against them per block. The proof-side twin (`replayB_sound`) still
  certifies a slice-atomic completion order; reconciling it to the block granularity is
  the remaining Lean work (PLAN §13, the block-granular lift), of which the physics
  (`Step.placeBlock`) and the within-slice refinement (`fill_slice`) are done.
* Terrain: the model's ground is the infinite plane below `y = 0`. A trace maps iff
  every terrain cell lies strictly below every schematic cell (shift by terrain top
  + 1); anything else is `SKIP`ped with a reason. The infinite plane can only widen
  the menu relative to Java's finite slab — safe for a membership check.
* Feet: each placement line carries the Java superposition's honest level - the max of
  the escape guarantee and the highest owed work's approach - TOGETHER WITH its escape
  certificate, the witness chain (exit stance whose plane floods to the exterior,
  landing corridor at or below it and itself open, climb by walk connectivity, at-feet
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

structure Wld where
  schem : Std.HashSet C3
  x0 : Int
  x1 : Int
  z0 : Int
  z1 : Int
  slices : Array (Array C3)
  lvl : Array Int
  sliceOf : Std.HashMap C3 Nat

partial def components (cells : Array C3) (schem : Std.HashSet C3) : Array (Array C3) := Id.run do
  let mut seen : Std.HashSet C3 := ∅
  let mut out : Array (Array C3) := #[]
  for c in cells do
    if seen.contains c then
      continue
    let mut comp : Array C3 := #[c]
    seen := seen.insert c
    let mut i := 0
    while i < comp.size do
      let q := comp[i]!
      i := i + 1
      for d in dirs do
        let n := q.side d
        if schem.contains n && !seen.contains n then
          seen := seen.insert n
          comp := comp.push n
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

/-- Generic band BFS over columns from the exterior boundary ring (`extOf`: every
column beyond the schematic's xz-bounds; the padded ring represents it); a column is
blocked iff `blocked` says so. -/
partial def floodBy (w : Wld) (blocked : Col → Bool) : Std.HashSet Col := Id.run do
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
  let mut i := 0
  while i < queue.size do
    let c := queue[i]!
    i := i + 1
    for d in dirs do
      let n : Col := (c.1 + d.1, c.2 + d.2)
      if !reached.contains n && w.inBox n && !blocked n then
        reached := reached.insert n
        queue := queue.push n
  return reached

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

/-- Whole-slice erasure rounds: peels are first-touch rounds (`HasPeel`), `eras[k]` is
the cells erased before round `k` (`erasedUpTo`). -/
partial def mkBand (w : Wld) (y : Int) : Band := Id.run do
  let cand := (List.range w.slices.size).filter fun i => w.lvl[i]! == y || w.lvl[i]! == y + 1
  let mut peel : Std.HashMap Nat Nat := ∅
  let mut eras : Array (Std.HashSet C3) := #[∅]
  let mut E : Std.HashSet C3 := ∅
  let mut p := 0
  let mut go := true
  while go do
    let reach := flood w y E
    let newly := cand.filter fun i =>
      !peel.contains i &&
      (w.slices[i]!).any fun q =>
        (q.y == y || q.y == y + 1) &&
        dirs.any fun d => reach.contains (q.x + d.1, q.z + d.2)
    if newly.isEmpty then
      go := false
    else
      for i in newly do
        peel := peel.insert i p
        for q in w.slices[i]! do
          E := E.insert q
      eras := eras.push E
      p := p + 1
  return ⟨peel, eras⟩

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
partial def leaveRankOf (w : Wld) (b : Band) (y : Int) (i : Nat) : Option Nat := Id.run do
  for d in List.range (b.eras.size + 1) do
    let E := b.eras[min d (b.eras.size - 1)]!
    let reach := flood w y E
    if (w.slices[i]!).any fun q =>
        dirs.any fun dd => reach.contains (q.x + dd.1, q.z + dd.2) then
      return some d
  return none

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

def fits (w : Wld) (built : Std.HashSet C3) (sh : Shp) : Bool :=
  solid built sh.supp && sh.cells.all fun c => !solid built c && !w.schem.contains c

def cleanSh (w : Wld) (built : Std.HashSet C3) (sh : Shp) : Bool :=
  sh.cells.all fun c => c.gateCells.all fun q => !w.schem.contains q || built.contains q

def gatesOk (w : Wld) (built : Std.HashSet C3) (i : Nat) : Bool :=
  (w.slices[i]!).all fun b => b.gateCells.all fun q => !w.schem.contains q || built.contains q

/-- The charge of pending slice `j` in band `y` — reach form at its own level, leave
form one below (`Charges`). Returns `(rank, isLeaveForm)`. -/
def Data.chargeOf (D : Data) (y : Int) (j : Nat) : Option (Nat × Bool) :=
  if D.w.lvl[j]! == y then (D.hasPeel y j).map ((·, false))
  else if D.w.lvl[j]! == y - 1 then (D.leaves.get? (y, j)).map ((·, true))
  else none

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
    (shapes b).any fun sh => fits D.w built sh && !cleanSh D.w built sh

def Data.walkReach (D : Data) (built : Std.HashSet C3) (i : Nat) (h : Int) : Bool :=
  (D.w.slices[i]!).any fun b =>
    !built.contains b &&
    (shapes b).any fun sh =>
      fits D.w built sh && cleanSh D.w built sh && sh.approach ≤ h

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

def Data.frozen (D : Data) (built : Std.HashSet C3) (i : Nat) (pending : List Nat) : Bool :=
  let T := D.w.slices[i]!
  pending.any fun iR =>
    iR != i &&
    (let ug := D.unbuiltDirectGates built iR
     !ug.isEmpty && ug.all (fun q => T.any (· == q)) && !D.gapSeeded iR &&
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

/-- The stronger state-derived population used by the `WorkAccess` diagnostic. Once a
slice passes these gates, every unbuilt block is checked, including blocks whose Java
`Work` is still parked without an imprinted stance. This is intentionally not an exact
dump of Java's current menu. -/
def Data.owedReady (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (begun bornAbove : Std.HashSet Nat) (pillarLocked : Nat → Bool) (i : Nat) : Bool :=
  gatesOk D.w built i &&
    !D.waiting built i &&
    !D.sealed begun i pending &&
    D.eligible i pending &&
    !D.frozen built i pending &&
    !bornAbove.contains i &&
    !pillarLocked i

/-- The preemption guard (`Conforming`'s guard): every other unlocked, unsuspended
pending slice must stay walk-reachable at the superposition plane - the trace's feet
hint, `max(escape guarantee, highest owed approach)`, which the Java descent invariant
maintains as attainable at every step. Judging at the landing row instead would model
a single-band player; the superposition legitimately serves below higher serviceable
work because it is entitled to climb back. -/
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
return walk at the approach band, or the gap wake one below the block. -/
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
  (sh.name == "gap" && feetY == b.y - 1 &&
    (let reach := liveReach D.w built (b.y - 1)
     dirs.any fun d => reach.contains (b.x + d.1, b.z + d.2)))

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
      if !fits D.w built sh then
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
exterior); climb from `c` to `w` by walk connectivity; claim `w.y + j`. -/
inductive Cert where
  | direct (w : C3) (j : Bool)
  | maneuver (b : C3) (bj : Bool) (c : C3) (cf : Bool) (w : C3) (j : Bool)

/-- One plan step. `place`/`scaffold` carry the feet hint: the Java superposition's
honest level at that placement, `max(escape guarantee, approach of the highest owed
work)` - the plane the descent invariant entitles the player to claim (see
`Planner.PlanStep.feetHint`) - together with its escape certificate. `walk` and `ret`
are the movement script the movement pass validates block-by-block. -/
structure RecordedWork where
  scaffold : Bool
  block : C3
  stance : C3

inductive TStep where
  | walk (c : C3)
  | place (c : C3) (feet : Int) (es : C3) (ey : Int) (cert : Cert)
  | scaffold (c : C3) (feet : Int) (es : C3) (ey : Int) (cert : Cert)
  | menuSnapshot (works : List RecordedWork)
  | pillarChoice (target : C3) (shape : String) (forced : Bool) (cells : List C3)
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

def parseWorks : List Int → Option (List RecordedWork)
  | [] => some []
  | k :: bx :: byy :: bz :: sx :: sy :: sz :: rest =>
    if k != 0 && k != 1 then
      none
    else
      (parseWorks rest).map (⟨k == 1, ⟨bx, byy, bz⟩, ⟨sx, sy, sz⟩⟩ :: ·)
  | _ => none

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
    | "M" :: count :: fields =>
      match count.toNat?, parseInts fields >>= parseWorks with
      | some n, some works =>
        if works.length != n then
          return .error s!"bad work menu count: {line}"
        steps := steps.push (.menuSnapshot works)
      | _, _ => return .error s!"bad work menu: {line}"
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
          | "R", [x, y, z, d] => steps := steps.push (.ret ⟨x, y, z⟩ (d == 1))
          | _, _ => return .error s!"bad line: {line}"
  match start with
  | none => return .error "no START"
  | some s => return .ok ⟨name, s, terrain, blocks, steps⟩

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

/-- A walk BFS over stances: bounded because every stance rests on a solid cell. Early-exits on
reaching `to_`. -/
partial def walkConnected (solid : Std.HashSet C3) (from_ to_ : C3) : Bool := Id.run do
  if !canStand solid from_ then
    return false
  if from_ == to_ then
    return true
  let mut seen : Std.HashSet C3 := ∅
  let mut queue : Array C3 := #[from_]
  seen := seen.insert from_
  let mut i := 0
  while i < queue.size do
    let a := queue[i]!
    i := i + 1
    for (dx, dz) in dirs do
      for dy in [(-1 : Int), 0, 1] do
        let b := MC3 a dx dy dz
        if seen.contains b then
          continue
        if !canStand solid b then
          continue
        if dy == -1 && solid.contains (MC3 b 0 2 0) then
          continue -- descending drops the head through an extra block: 3-tall destination
        if dy == 1 && solid.contains (MC3 a 0 2 0) then
          continue -- ascending needs the same extra clearance above the starting stance
        if b == to_ then
          return true
        seen := seen.insert b
        queue := queue.push b
  return false

/-- The flat two-row escape flood (`PlanValidator.openToTheOutside`): from `feet`,
walking columns whose body rows (`feet.y`, `feet.y + 1`) are clear of SEALING blocks
(terrain + schematic placements; scaffolds read as air), must leave the schematic's
x/z bounds. -/
partial def flatEscapes (sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (feet : C3) : Bool := Id.run do
  let mut seen : Std.HashSet Col := ∅
  let mut queue : Array Col := #[(feet.x, feet.z)]
  seen := seen.insert (feet.x, feet.z)
  let mut i := 0
  while i < queue.size do
    let (cx, cz) := queue[i]!
    i := i + 1
    if sealing.contains ⟨cx, feet.y, cz⟩ || sealing.contains ⟨cx, feet.y + 1, cz⟩ then
      continue -- body blocked: not walkable through
    if cx < minX || cx > maxX || cz < minZ || cz > maxZ then
      return true -- escaped the schematic's bounds
    for (dx, dz) in dirs do
      let n : Col := (cx + dx, cz + dz)
      if !seen.contains n then
        seen := seen.insert n
        queue := queue.push n
  return false

/-- The climb-reachable stance set: `walkConnected`'s BFS as a set - the navmesh component
of a stance, by the exact 12-move repertoire over the literal post-placement solids.
Unlike the withdrawn virtual-footing experiment, every path this computes is directly
executable by Lean's `Climb`; no owed block or hypothetical pillar is assumed built. -/
partial def climbSet (solid : Std.HashSet C3) (from_ : C3) :
    Std.HashSet C3 := Id.run do
  if !canStand solid from_ then
    return ∅
  let mut seen : Std.HashSet C3 := ∅
  let mut queue : Array C3 := #[from_]
  seen := seen.insert from_
  let mut i := 0
  while i < queue.size do
    let a := queue[i]!
    i := i + 1
    for (dx, dz) in dirs do
      for dy in [(-1 : Int), 0, 1] do
        let b := MC3 a dx dy dz
        if seen.contains b then
          continue
        if !canStand solid b then
          continue
        if dy == -1 && solid.contains (MC3 b 0 2 0) then
          continue
        if dy == 1 && solid.contains (MC3 a 0 2 0) then
          continue
        seen := seen.insert b
        queue := queue.push b
  return seen

/-- The candidate stances for placing pending block `w`: its own cell (the jump stance)
and the four cardinal perches one level up - exactly `Work.potentialStances`. -/
def stancesOf (w : C3) : List C3 := w :: dirs.map fun d => MC3 w d.1 1 d.2

/-- The columns open to the exterior at feet plane `p`: the two-row flood seeded from the
ring outside the schematic bounds (padded, so terrain slabs a little wider than the
schematic do not fake a seal). A cell at plane `p` `flatEscapes` iff its column is
here. -/
partial def openRegion (sealing : Std.HashSet C3) (minX maxX minZ maxZ p : Int) :
    Std.HashSet Col := Id.run do
  let lox := minX - 3
  let hix := maxX + 3
  let loz := minZ - 3
  let hiz := maxZ + 3
  let mut seen : Std.HashSet Col := ∅
  let mut queue : Array Col := #[]
  let mut x := lox
  while x ≤ hix do
    for z in [loz, hiz] do
      if !seen.contains (x, z) then
        seen := seen.insert (x, z)
        queue := queue.push (x, z)
    x := x + 1
  let mut z := loz
  while z ≤ hiz do
    for x' in [lox, hix] do
      if !seen.contains (x', z) then
        seen := seen.insert (x', z)
        queue := queue.push (x', z)
    z := z + 1
  let mut region : Std.HashSet Col := ∅
  let mut i := 0
  while i < queue.size do
    let (cx, cz) := queue[i]!
    i := i + 1
    if sealing.contains ⟨cx, p, cz⟩ || sealing.contains ⟨cx, p + 1, cz⟩ then
      continue
    region := region.insert (cx, cz)
    for (dx, dz) in dirs do
      let n : Col := (cx + dx, cz + dz)
      if n.1 ≥ lox && n.1 ≤ hix && n.2 ≥ loz && n.2 ≤ hiz && !seen.contains n then
        seen := seen.insert n
        queue := queue.push n
  return region

/-- **The anchored no-strand guard** - the menu's accessibility condition, judged on the
post-placement world from the perch the placement forces (the player ends atop the fresh
block). Every owed block must remain reachable by a certificate-shaped chain: a navmesh
CLIMB from the perch (the 12-move BFS), or the RETURN maneuver - exit at a climb-reachable
stance whose flat corridor (at its plane, or one above by the at-feet jump) reaches the
exterior, descend outside, and enter at the target's own approach corridor
(`approachOf` = the work's plane + 1, its stance repertoire's uniform entry band), at or
below the exit plane and itself open to the exterior - or land the same way at ANY owed
work's corridor and climb from that landing to the target by connectivity (the reunion:
the low door of the target's component). This is `Navmesh.descentThreat` /
`imagineDescentThreatIfPlacedAt` in per-work form: the Java plans under exactly this
invariant, so real placements pass; a placement that would strand the player below owed
work (the low block of a reunion pair, say) is off the menu, the stranded work the
      reason. Every climb and reunion stance uses the literal post-placement solid set.
      An earlier version added every owed block and every hypothetical delivery-pillar cell
      as virtual footing. That made the judgment non-executable without a separate
      linearization theorem and could hide dependency cycles. Removing it changes none of
      the 66 accepted traces in the current corpus; the only rejection remains the
      independent `bridgingSandwich` mismatch. The caller filters out work still re-locked
      behind a recorded pillar residual or born above the verified feet hint; that work
      becomes owed when its deliverer lands. -/
def strandReason (solid sealing _schem : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (perch : C3) (es : C3) (ey : Int) (owed : List C3) : Option C3 := Id.run do
  if owed.isEmpty then
    return none
  let R := climbSet solid perch
  -- the open regions at every plane in play, computed once each
  let mut planes : List Int := [ey]
  for s in R.toList do
    for p in [s.y, s.y + 1] do
      if !planes.contains p then
        planes := p :: planes
  for w in owed do
    if !planes.contains (w.y + 1) then
      planes := (w.y + 1) :: planes
  let mut regions : Std.HashMap Int (Std.HashSet Col) := ∅
  for p in planes do
    regions := regions.insert p (openRegion sealing minX maxX minZ maxZ p)
  let openAt (p : Int) (c : Col) : Bool := ((regions.get? p).map (·.contains c)).getD false
  -- the best exit plane: a climb-reachable stance whose flat corridor (at its own plane,
  -- or one above by the at-feet jump) reaches the exterior - and the maintained escape
  -- guarantee, RETAINED only while its stance stays climb-reachable from this perch
  -- (`imagineDescentThreatIfPlacedAt`'s escapeAfter: severance re-bases to the perch)
  let mut exitPlane : Int := -1000000
  for s in R.toList do
    for p in [s.y, s.y + 1] do
      if exitPlane < p && openAt p (s.x, s.z) then
        exitPlane := p
  if exitPlane < ey && R.contains es && openAt ey (es.x, es.z) then
    exitPlane := ey
  -- a work's approach corridor is open: its plane + 1, at its own or a cardinal column
  let corridorOpen (w : C3) : Bool :=
    w.y + 1 ≤ exitPlane &&
      ((w.x, w.z) :: dirs.map fun d => (w.x + d.1, w.z + d.2)).any (openAt (w.y + 1))
  -- the reunion landings: owed works with open corridors and standable stances; the climb
  -- from any of them counts
  let mut L : Std.HashSet C3 := ∅
  for l in owed do
    if corridorOpen l then
      for sl in stancesOf l do
        if canStand solid sl && !L.contains sl then
          for r in (climbSet solid sl).toList do
            L := L.insert r
  for w in owed do
    if !((stancesOf w).any fun s => R.contains s || L.contains s) && !corridorOpen w then
      return some w
  return none

/-- Verify one escape certificate against the pre-placement world: every link a checkable fact -
reachability by the exact move rules, corridor openness by the exterior flood, the descent by level
arithmetic, and the claimed feet exactly `w.y + j` with the jump bonus admissible only at a pending
schematic cell. -/
def checkCert (solid sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (player : C3) (feet : Int) : Cert → Option String
  | .direct w j => Id.run do
    if !canStand solid w then
      return some s!"cert: claimed stance {w.str} not standable"
    if !walkConnected solid player w then
      return some s!"cert: claimed stance {w.str} not reachable from {player.str}"
    if feet != w.y + (if j then 1 else 0) then
      return some s!"cert: feet {feet} is not the claimed stance's level at {w.str}"
    return none
  | .maneuver b bj c cf w j => Id.run do
    if !canStand solid b then
      return some s!"cert: exit stance {b.str} not standable"
    if !walkConnected solid player b then
      return some s!"cert: exit stance {b.str} not reachable from {player.str}"
    let exit := if bj then MC3 b 0 1 0 else b
    if !flatEscapes sealing minX maxX minZ maxZ exit then
      return some s!"cert: exit plane {exit.str} not flat-open to the exterior"
    if !canStand solid c then
      return some s!"cert: landing stance {c.str} not standable"
    let corridor := if cf then MC3 c 0 1 0 else c
    if corridor.y > exit.y then
      return some s!"cert: landing corridor {corridor.str} above the exit {exit.str}"
    if !flatEscapes sealing minX maxX minZ maxZ corridor then
      return some s!"cert: landing corridor {corridor.str} not flat-open to the exterior"
    if !walkConnected solid c w then
      return some s!"cert: claimed stance {w.str} not reachable from the landing {c.str}"
    if feet != w.y + (if j then 1 else 0) then
      return some s!"cert: feet {feet} is not the claimed stance's level at {w.str}"
    return none

/-- The state-local contract shared by every Java work, checked against a registry
snapshot rather than reconstructed from the later placement order. Kind affects only
the stance repertoire and schematic/scaffold ownership; support, headroom, gates, and
standability are common. -/
def checkWorkMenu (schem solid : Std.HashSet C3) (works : List RecordedWork) :
    Option String := Id.run do
  if works.isEmpty then
    return some "imprinted work menu is empty before a placement"
  let mut seen : Std.HashSet C3 := ∅
  for work in works do
    if seen.contains work.block then
      return some s!"two imprinted works occupy {work.block.str}"
    seen := seen.insert work.block
    if solid.contains work.block then
      return some s!"imprinted work {work.block.str} is already solid"
    if work.scaffold then
      if schem.contains work.block then
        return some s!"scaffold work occupies schematic cell {work.block.str}"
      if work.stance != work.block then
        return some s!"scaffold work {work.block.str} has non-jump stance {work.stance.str}"
    else
      if !schem.contains work.block then
        return some s!"schematic work {work.block.str} is outside the schematic"
      if !(work.stance == work.block ||
          (work.stance.y == work.block.y + 1 &&
            dirs.any fun d => work.stance == MC3 work.block d.1 1 d.2)) then
        return some s!"schematic work {work.block.str} has impossible stance {work.stance.str}"
    if !canStand solid work.stance then
      return some s!"work {work.block.str} has non-standable stance {work.stance.str}"
    let faces := (dirs.map fun d => MC3 work.block d.1 0 d.2) ++
      [MC3 work.block 0 1 0, MC3 work.block 0 (-1) 0]
    if !(faces.any solid.contains) then
      return some s!"work {work.block.str} has no placement support"
    if solid.contains (MC3 work.block 0 1 0) ||
        solid.contains (MC3 work.block 0 2 0) then
      return some s!"work {work.block.str} has a blocked landing column"
    for q in work.block.gateCells do
      if schem.contains q && !solid.contains q then
        return some s!"work {work.block.str} is live above unplaced gate {q.str}"
    if work.scaffold &&
        works.any fun other =>
          other.block == MC3 work.block 0 1 0 || other.block == MC3 work.block 0 2 0 then
      return some s!"scaffold work {work.block.str} has live work in its jump column"
  return none

/-- Replay the movement script; `none` = every step valid, `some reason` at the first violation. -/
def movementReplay (t : Trace) : Option String := Id.run do
  let mut solid : Std.HashSet C3 := ∅ -- terrain + every placement: the walkable world
  let mut sealing : Std.HashSet C3 := ∅ -- terrain + schematic only: what seals corridors
  let schem : Std.HashSet C3 := t.blocks.foldl (fun s c => s.insert c) ∅
  for c in t.terrain do
    solid := solid.insert c
    sealing := sealing.insert c
  let minX := t.blocks.foldl (fun a c => min a c.x) 1000000
  let maxX := t.blocks.foldl (fun a c => max a c.x) (-1000000)
  let minZ := t.blocks.foldl (fun a c => min a c.z) 1000000
  let maxZ := t.blocks.foldl (fun a c => max a c.z) (-1000000)
  let mut player := t.start
  let mut menuBefore : Option (List RecordedWork) := none
  for step in t.steps do
    match step with
    | .walk c =>
      if menuBefore.isSome then
        return some "work menu snapshot is not immediately followed by a placement"
      if !canStand solid c then
        return some s!"walk target {c.str} not standable"
      if !walkConnected solid player c then
        return some s!"walk target {c.str} not reachable from {player.str}"
      player := c
    | .menuSnapshot works =>
      if menuBefore.isSome then
        return some "two consecutive work menu snapshots"
      if let some reason := checkWorkMenu schem solid works then
        return some s!"WORK MENU: {reason}"
      menuBefore := some works
    | .place b f es ey cert =>
      let some works := menuBefore
        | return some s!"schematic placement {b.str} has no work menu snapshot"
      let some selected := works.find? fun work => !work.scaffold && work.block == b
        | return some s!"schematic placement {b.str} is absent from Java's imprinted menu"
      if selected.stance != player then
        return some (s!"schematic work {b.str} is imprinted at {selected.stance.str}, " ++
          s!"not the actual stance {player.str}")
      menuBefore := none
      if let some e := checkCert solid sealing minX maxX minZ maxZ player f cert then
        return some e
      -- the emitted escape guarantee is a verified fact: standable stance, plane at the
      -- stance or one above, flat corridor open to the exterior
      if !canStand solid es then
        return some s!"escape stance {es.str} not standable"
      if ey != es.y && ey != es.y + 1 then
        return some s!"escape plane {ey} is not the stance's level or one above at {es.str}"
      if !flatEscapes sealing minX maxX minZ maxZ ⟨es.x, ey, es.z⟩ then
        return some s!"escape corridor at plane {ey} over {es.str} does not reach the exterior"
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
      let some works := menuBefore
        | return some s!"scaffold placement {b.str} has no work menu snapshot"
      let some selected := works.find? fun work => work.scaffold && work.block == b
        | return some s!"scaffold placement {b.str} is absent from Java's imprinted menu"
      if selected.stance != player then
        return some (s!"scaffold work {b.str} is imprinted at {selected.stance.str}, " ++
          s!"not the actual stance {player.str}")
      menuBefore := none
      if let some e := checkCert solid sealing minX maxX minZ maxZ player f cert then
        return some e
      if !canStand solid es then
        return some s!"escape stance {es.str} not standable"
      if ey != es.y && ey != es.y + 1 then
        return some s!"escape plane {ey} is not the stance's level or one above at {es.str}"
      if !flatEscapes sealing minX maxX minZ maxZ ⟨es.x, ey, es.z⟩ then
        return some s!"escape corridor at plane {ey} over {es.str} does not reach the exterior"
      if solid.contains b then
        return some s!"scaffold into solid {b.str}"
      if player != b then
        return some s!"scaffold not at the player's own feet: {player.str} vs {b.str}"
      solid := solid.insert b
      player := MC3 b 0 1 0
      if !canStand solid player then
        return some s!"player stranded unstandable atop scaffold {b.str}"
    | .pillarChoice _ _ _ _ =>
      if menuBefore.isSome then
        return some "work menu snapshot is not immediately followed by a placement"
    | .ret c descend =>
      if menuBefore.isSome then
        return some "work menu snapshot is not immediately followed by a placement"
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
  if menuBefore.isSome then
    return some "trace ends after a work menu snapshot"
  return none

inductive Verdict where
  | pass (interleaved : Bool) (nslices : Nat)
  | skip (reason : String)
  | fail (detail : List String)

/-- Replay a trace: the movement pass first (block-granular, raw coordinates, nothing positional
trusted), then the order pass against the menu (slice spans, the feet hint as the superposition
plane). -/
def replay (t : Trace) : Verdict := Id.run do
  if t.blocks.isEmpty then
    return .skip "empty schematic"
  if let some reason := movementReplay t then
    return .fail [s!"MOVEMENT: {reason}"]
  let tmax : Int := t.terrain.foldl (fun a c => max a c.y) (-1000000)
  let smin : Int := t.blocks.foldl (fun a c => min a c.y) 1000000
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
  let minX := t.blocks.foldl (fun a c => min a c.x) 1000000
  let maxX := t.blocks.foldl (fun a c => max a c.x) (-1000000)
  let minZ := t.blocks.foldl (fun a c => min a c.z) 1000000
  let maxZ := t.blocks.foldl (fun a c => max a c.z) (-1000000)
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
  -- born-above tracking: a slice whose gates complete while its approach (lvl + 1) sits
  -- ABOVE the instant's verified feet plane is the peel-born-above class - the mint
  -- invariant re-locks it behind a scaffold pillar and delivers it by continuation, so
  -- the descent obligation exempts it (the audited global form "guarantee covers ALL
  -- unlocked work" is FALSE exactly for this class)
  let mut unlockSeen : Std.HashSet Nat := ∅
  let mut bornAbove : Std.HashSet Nat := ∅
  let mut scaffoldBuilt : Std.HashSet C3 := ∅
  let mut pillarChoices : List RecordedPillarChoice := []
  for step in t.steps do
    match step with
    | .walk _ => pure ()
    | .ret _ _ => pure ()
    | .menuSnapshot works =>
      let pillarLocked (j : Nat) : Bool :=
        pillarChoices.any fun active =>
          match w.sliceOf.get? active.target with
          | none => false
          | some i => i == j && active.cells.any fun q => !scaffoldBuilt.contains q
      for work in works do
        let b := sh work.block
        if work.scaffold then
          let committed := pillarChoices.any fun choice =>
            match choice.cells.find? fun q => !scaffoldBuilt.contains q with
            | some q => q == b
            | none => false
          if !committed then
            return .fail [s!"WORK MENU: scaffold {work.block.str} is not the next " ++
              "residual cell of any recorded pillar choice"]
        else
          let some i := w.sliceOf.get? b
            | return .fail [s!"WORK MENU: schematic work {work.block.str} has no slice"]
          if !pending.contains i then
            return .fail [s!"WORK MENU: schematic work {work.block.str} is in finished slice {i}"]
          if !gatesOk D.w built i then
            return .fail [s!"WORK MENU: schematic work {work.block.str} has incomplete gates"]
          if !D.eligible i pending then
            return .fail [s!"WORK MENU: schematic work {work.block.str} is not peel-eligible"]
          if !D.reserveOk built i pending then
            return .fail [s!"WORK MENU: schematic work {work.block.str} is reserve-frozen"]
          if pillarLocked i then
            return .fail [s!"WORK MENU: schematic work {work.block.str} is still pillar-locked"]
      -- Producer completeness, independently reconstructed from the ledger. Java's
      -- gate map is intentionally more conservative than `gatesOk`: a gate cell belongs
      -- to an entire slice, and Java waits for that whole lower slice to finish. Thus a
      -- cell-ready owner may lack an imprint only with an explicit lower pending slice
      -- containing one of its gate cells. The minimum-level ready owner cannot take this
      -- exception. The same rule applies to the next cell of a historical pillar.
      for j in pending do
        if D.owedReady built pending begun bornAbove pillarLocked j then
          let represented := works.any fun work =>
            !work.scaffold &&
              match w.sliceOf.get? (sh work.block) with
              | some i => i == j
              | none => false
          if !represented then
            let wholeSliceBlocker := (w.slices[j]!).any fun b =>
              b.gateCells.any fun q =>
                if !w.schem.contains q then false else
                  match w.sliceOf.get? q with
                  | some i => pending.contains i && w.lvl[i]! < w.lvl[j]!
                  | none => false
            if !wholeSliceBlocker then
              return .fail [s!"WORK MENU: ready schematic slice {j} has no imprinted " ++
                "Work and no lower pending whole-slice gate owner"]
      for choice in pillarChoices do
        match choice.cells.find? fun q => !scaffoldBuilt.contains q with
        | none => pure ()
        | some c =>
          let clean := c.gateCells.all fun q =>
            !w.schem.contains q || built.contains q
          let represented := works.any fun work => work.scaffold && sh work.block == c
          if clean && !represented then
            let wholeSliceBlocker := c.gateCells.any fun q =>
              if !w.schem.contains q then false else
                match w.sliceOf.get? q with
                | some i => pending.contains i && w.lvl[i]! < c.y
                | none => false
            if !wholeSliceBlocker then
              return .fail [s!"WORK MENU: gate-clean pillar residual {c.str} for " ++
                s!"{choice.shape}@{choice.target.str} has no imprinted scaffold Work " ++
                "and no lower pending whole-slice gate owner"]
    | .pillarChoice target name forced cells =>
      let target' := sh target
      let cells' := cells.map sh
      match D.checkPillarChoice built solidLive pending begun target' name cells' false with
      | some reason =>
        let mode := if forced then "forced" else "scored"
        return .fail [s!"PILLAR CHOICE {mode} {name}@{target.str} OFF-MENU: {reason}"]
      | none =>
        pillarChoices := ⟨target', name, forced, cells'⟩ :: pillarChoices
    | .scaffold b f pes pey _ =>
      -- the addScaffold gate: never in a schematic cell, and every schematic cell in the
      -- scaffold's own gate box already built (the model's `Step.scaffold` preconditions)
      let c := sh b
      if w.schem.contains c then
        return .fail [s!"scaffold {b.str} placed in a schematic cell"]
      if !(c.gateCells.all fun q => !w.schem.contains q || built.contains q) then
        return .fail [s!"scaffold {b.str} violates the addScaffold gate (a schematic " ++
          "cell in its gate box is unbuilt)"]
      let choice? := pillarChoices.find? fun choice =>
        match choice.cells.find? fun q => !scaffoldBuilt.contains q with
        | some q => q == c
        | none => false
      let some choice := choice?
        | return .fail [
            s!"scaffold {b.str} is not the next residual cell of any recorded pillar choice"]
      let (shapeNow, cellsNow) :=
        match choice.cells with
        | first :: _ =>
          if scaffoldBuilt.contains first then ("diag1", [c]) else (choice.shape, choice.cells)
        | [] => (choice.shape, choice.cells)
      let stagedDirty :=
        choice.shape == "diag2" &&
          match choice.cells with
          | lower :: upper :: [] =>
            lower == c && !scaffoldBuilt.contains lower &&
              upper.gateCells.any fun q => w.schem.contains q && !built.contains q
          | _ => false
      match D.checkPillarChoice built solidLive pending begun
          choice.target shapeNow cellsNow (!stagedDirty) with
      | some reason =>
        return .fail [
          s!"SCAFFOLD {b.str} PASSES THE STAGED JAVA CHOICE PROTOCOL BUT IS OFF THE " ++
            s!"PROVED HISTORICAL PILLAR MENU for {choice.shape}@{choice.target.str}: {reason}"]
      | none => pure ()
      solidLive := solidLive.insert c
      scaffoldBuilt := scaffoldBuilt.insert c
      let pillarLocked (j : Nat) : Bool :=
        pillarChoices.any fun active =>
          match w.sliceOf.get? active.target with
          | none => false
          | some i => i == j && active.cells.any fun q => !scaffoldBuilt.contains q
      -- A final scaffold can hard-unlock its target. Record that unlock at this
      -- placement's verified superposition plane, just as for a schematic gate.
      for j in pending do
        if !unlockSeen.contains j && gatesOk D.w built j && !pillarLocked j then
          unlockSeen := unlockSeen.insert j
          if w.lvl[j]! + 1 > f - shift then
            bornAbove := bornAbove.insert j
      -- The staged operational guard/residency check: after the literal scaffold
      -- placement, every future block of every unlocked, unsuspended,
      -- non-pillar-locked target must retain direct/reunion access or its approach
      -- corridor. This is stronger than Java's imprinted-work descent guard.
      let mut owed : List C3 := []
      for j in pending do
        if D.owedReady built pending begun bornAbove pillarLocked j then
          for q in w.slices[j]! do
            if !built.contains q then
              owed := q :: owed
      match strandReason solidLive sealingLive w.schem minX maxX minZ maxZ
          (MC3 c 0 1 0) (sh pes) (pey - shift) owed with
      | some ws =>
        return .fail [s!"scaffold {b.str} STRANDS the player: owed block {ws.str} " ++
          "is unreachable from the forced perch and verified descending reunion"]
      | none => pure ()
    | .place p f pes pey _ =>
      let c := sh p
      match w.sliceOf.get? c with
      | none => return .fail [s!"placement {p.str} not in schematic"]
      | some i =>
        let feetY := f - shift
        if prevSlice != some i then
          switches := switches + 1
        prevSlice := some i
        let pillarLocked (j : Nat) : Bool :=
          pillarChoices.any fun active =>
            match w.sliceOf.get? active.target with
            | none => false
            | some k => k == j && active.cells.any fun q => !scaffoldBuilt.contains q
        if pillarLocked i then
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
        -- place the block; a slice finishes when its last cell lands
        built := built.insert c
        solidLive := solidLive.insert c
        sealingLive := sealingLive.insert c
        remCount := remCount.set! i (remCount[i]! - 1)
        if remCount[i]! == 0 then
          pending := pending.filter (· != i)
          last := some i
        -- record fresh unlocks at this instant's verified plane
        for j in pending do
          if !unlockSeen.contains j && gatesOk D.w built j then
            unlockSeen := unlockSeen.insert j
            if w.lvl[j]! + 1 > feetY then
              bornAbove := bornAbove.insert j
        -- the anchored no-strand guard: the placement leaves the player atop the fresh
        -- block, and every future block of a ready slice must retain direct/reunion
        -- access or its approach corridor. Parked blocks are included, so this remains
        -- a stronger diagnostic rather than an exact Java-menu replay.
        let mut owed : List C3 := []
        for j in pending do
          if D.owedReady built pending begun bornAbove pillarLocked j then
            for q in w.slices[j]! do
              if !built.contains q then
                owed := q :: owed
        match strandReason solidLive sealingLive w.schem minX maxX minZ maxZ (MC3 c 0 1 0)
            (sh pes) (pey - shift) owed with
        | some ws =>
          let mut lines := [s!"block {p.str} of slice {i} STRANDS the player: owed block " ++
            s!"{ws.str} is unreachable from the forced perch (no climb, no descending " ++
            "return whose landing covers it)"]
          for j in pending do
            lines := lines ++ [D.statusLine built pending j]
          return .fail lines
        | none => pure ()
  for choice in pillarChoices do
    if choice.cells.any fun c => !scaffoldBuilt.contains c then
      return .fail [s!"pillar choice for {choice.target.str} was not fully placed: " ++
        s!"{choice.cells.filter (fun c => !scaffoldBuilt.contains c) |>.map (·.str)}"]
  if !pending.isEmpty then
    return .fail [s!"{pending.length} slices left unplaced"]
  if begun.size != w.slices.size then
    return .fail [s!"placed {begun.size} slices but schematic has {w.slices.size}"]
  return .pass (switches > w.slices.size) w.slices.size

/-- The menu, evaluated at an instant: replay the first `k` schematic placements (with
every intervening scaffold), then judge EVERY pending slice - the ledger and positional
serve checks at the instant's feet plane (the `k+1`-th placement's hint, the plane Java
chose under), and the anchored no-strand guard per candidate block. This is the
counterfactual reading the replay gate cannot see: the replay checks the block Java
chose; this enumerates what the menu offered and why the rest was off it. -/
partial def menuAt (t : Trace) (k : Nat) : List String := Id.run do
  let tmax : Int := t.terrain.foldl (fun a c => max a c.y) (-1000000)
  let smin : Int := t.blocks.foldl (fun a c => min a c.y) 1000000
  let shift : Int := if t.terrain.isEmpty then min smin 0 else tmax + 1
  let sh (c : C3) : C3 := ⟨c.x, c.y - shift, c.z⟩
  let w := mkWld (t.blocks.map sh)
  let D := mkData w
  let minX := t.blocks.foldl (fun a c => min a c.x) 1000000
  let maxX := t.blocks.foldl (fun a c => max a c.x) (-1000000)
  let minZ := t.blocks.foldl (fun a c => min a c.z) 1000000
  let maxZ := t.blocks.foldl (fun a c => max a c.z) (-1000000)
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
  let mut feetY : Int := 1000000
  let mut esNow : C3 := ⟨0, 1000000, 0⟩
  let mut eyNow : Int := -1000000
  let mut nP := 0
  let mut stopped := false
  let mut unlockSeen : Std.HashSet Nat := ∅
  let mut bornAbove : Std.HashSet Nat := ∅
  for step in t.steps do
    if !stopped then
      match step with
      | .scaffold b _ _ _ _ =>
        solidLive := solidLive.insert (sh b)
      | .pillarChoice _ _ _ _ => pure ()
      | .place p f pes pey _ =>
        if nP == k then
          feetY := f - shift
          esNow := sh pes
          eyNow := pey - shift
          stopped := true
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
        for j' in pending' do
          if gatesOk D.w built' j' && !D.waiting built' j' &&
              !D.sealed begun' j' pending' &&
              D.eligible j' pending' && !D.frozen built' j' pending' &&
              !(bornAbove.contains j' ||
                (!unlockSeen.contains j' && w.lvl[j']! + 1 > feetY)) then
            for q in w.slices[j']! do
              if q != bb && !built'.contains q then
                owed := q :: owed
        let verdict := match strandReason solid' sealing' w.schem minX maxX minZ maxZ
            (MC3 bb 0 1 0) esNow eyNow owed with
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
  let mut nPass := 0
  let mut nInter := 0
  let mut nSkip := 0
  let mut nFail := 0
  for f in files do
    let text ← IO.FS.readFile f
    match parseTrace text with
    | .error e =>
      nFail := nFail + 1
      IO.println s!"FAIL {f} parse: {e}"
    | .ok t =>
      match replay t with
      | .pass interleaved n =>
        if interleaved then
          nInter := nInter + 1
          IO.println s!"PASS-INTERLEAVED {t.name} ({n} slices)"
        else
          nPass := nPass + 1
      | .skip r =>
        nSkip := nSkip + 1
        IO.println s!"SKIP {t.name}: {r}"
      | .fail lines =>
        nFail := nFail + 1
        IO.println s!"FAIL {t.name} [{f}]"
        for l in lines do
          IO.println s!"  {l}"
  IO.println (s!"== conformance: {nPass} pass, {nInter} pass-interleaved, " ++
    s!"{nSkip} skip, {nFail} fail ({files.size} traces)")
  return if nFail == 0 then 0 else 1
