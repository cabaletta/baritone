import Definitions

/-!
# What a valid plan is

The Lean mirror of the Java `PlanValidator`: the physics plus THE constraint, with no
strategy content — nothing in this file names an order, a rank, or a menu.

* `Step`: the legal events. A return maneuver (`returnManeuver`, the planner's
  `RETURN_MANEUVER_TO`) goes only level or down, and launches only with no scaffolding
  standing — a maneuver abandons where the player stands, so a pillar left up across
  one is a pillar nothing will ever come back to break; a move is one navmesh step —
  a cardinal step, at most one level up or down, onto a standable landing — the only
  ascent over existing terrain; a scaffold is jump-placed at the
  feet — solid support below, two cells of headroom, never in a schematic cell — under
  the `cellGateBoxClear` gate; a scaffold is broken only at a `BreakSight` cell — the
  in-game reach whitelist of the validator's `assertUnscaffoldSight`, three cells below
  the feet, each with its stance's real line of sight; a block is placed from a jump or
  side stance with every
  schematic cell in its own gate box already built, the player ending atop it.
  These are `PLACE_AT`/`PLACE_SCAFFOLD_AT`/`UNSCAFFOLD_AT` with their stance, support,
  sight, and headroom checks.
* `Run`: a step sequence whose every state satisfies a given invariant. `Inv` is the one
  the validator re-derives from physics — gate soundness (`GateSound`) plus scaffolds
  never sitting in schematic cells — and `OpenSky` is its transposed reading
  (`Inv.openSky`, `proof/Progress.lean`, derives one from the other).
* `Walk`/`Maneuver`: the player's movement between placements — flat cardinal steps
  through open columns, free descending travel between exterior columns, and at most
  one final drop off the corridor onto the landing (the validator's `descendOntoWork`
  arrival). Two flat floods joined outside, descent-only: the maneuver's exact shape.
* `Escape`: a level walk between a column and the exterior — the validator's
  `assertOpenToTheOutside` flood, as a path witness rather than an assertion.
* `WalkRun`: a `Run` whose every `returnManeuver` is `Justified` by a `Maneuver` — the
  honest, on-foot reading of a plan.
* `AmbientRun`/`ValidatorRun`: the validator's exterior-flood rows, paired with a
  `WalkRun`. The tower's final theorems conclude in this validator-strength relation.
* `BurstShape`: the validator's burst-discipline state machine as a shape of the event
  list — scaffolding appears only inside the atomic burst `S [S] P U [U]`, nothing
  interleaved.

One deliberate representational stutter remains. The validator rejects a return to a
walk-connected target (`!replay.connected(player, pos)`), while the abstract entry helper
always spells its first administrative transition as `returnManeuver`, even when the
target is already the current feet. That equality case changes no state; Java emits no
step there, and the concrete-trace checker still enforces Java's real-return test. Apart
from that stutter, `ValidatorRun` carries the exterior checks Java asserts: both return
corridors and the post-jump flat flood after every block or scaffold placement. Placement
granularity matches the validator: `Step.placeBlock` is its block-by-block form (one
cell, jump or perch stance, feet ending atop the block), and `proof/Strategy.lean`'s
`placed_against_solid` makes the placement physics explicit — every block lands against
an existing solid face, the cell below or a cardinal neighbour, ground included. The
validator's remaining placement row is rendered too: a mid-burst `PLACE_AT` sweeps the
served block's same-level schematic component and rejects a placed slice-mate
(`PlanValidator.java`'s `sameLevelSlice` loop under `!scaffolds.isEmpty()`), and
`Step.placeBlock`'s `hmate` is that check verbatim — `σ.scaf ≠ ∅`, the model's reading
of a standing burst, triggers `SliceFresh`, so a validator-illegal burst is not a `Step`
at all and the guaranteed runs are validator-clean by construction.

This file contains definitions only. Every proof about these relations — and the
arithmetic model of the Java descent guard — lives in `proof/Strategy.lean`.
-/

namespace Builder

inductive Event where
  | returnManeuver (target : Pos)
  | move (target : Pos)
  | scaffold
  | unscaffold (c : Pos)
  | placeBlock (b : Pos)

/-- The in-game reach for breaking a scaffold cell — the validator's
`assertUnscaffoldSight`. The breaker stands at `σ.feet` (a burst breaks its column right
after serving its block, standing atop that block) and may break exactly three cells,
each with the line of sight that stance really has: a cell beside and one below (look
down over the edge — the side and its head cell open), a cell beside and two below (the
same look one deeper — additionally the cell above the target open, which is why a
two-tall column vanishes top cell first), or the cell two directly below (sneak off some
edge and look under the very block being stood on — some cardinal direction open at all
four cells). -/
def BreakSight (σ : State) (c : Pos) : Prop :=
  (∃ d ∈ dirs, c = (σ.feet.side d).down ∧
    ¬ σ.solid (σ.feet.side d) ∧ ¬ σ.solid (σ.feet.side d).up) ∨
  (∃ d ∈ dirs, c = (σ.feet.side d).down.down ∧
    ¬ σ.solid (σ.feet.side d) ∧ ¬ σ.solid (σ.feet.side d).up ∧
    ¬ σ.solid (σ.feet.side d).down) ∨
  (c = σ.feet.down.down ∧ ∃ d ∈ dirs,
    ¬ σ.solid (σ.feet.side d) ∧ ¬ σ.solid (σ.feet.side d).up ∧
    ¬ σ.solid (σ.feet.side d).down ∧ ¬ σ.solid (σ.feet.side d).down.down)

/-- The target's entire same-level schematic component is untouched in `σ` — the
validator's mid-burst slice-mate check (`PlanValidator.java`'s `sameLevelSlice` sweep on a
`PLACE_AT` with scaffolding standing), as the recomputed component relation. Java enforces
it whenever a schematic block is served inside a scaffold burst: once any member of a
slice has landed, the rest of that slice must be continued from its ordinary frontier
rather than by erecting a stale pillar — and the sight-lines of the burst's own
unscaffolds lean on exactly this, since a placed slice-mate would be a solid cell
cardinally beside the block the player is about to stand on. -/
def SliceFresh (schematic : Finset Pos) (σ : State) (b : Pos) : Prop :=
  ∀ q ∈ schematic, Relation.ReflTransGen (sliceAdj schematic) b q → q ∉ σ.built

/-- The physics plus THE constraint. A return maneuver may only go to the same height or
lower — the idealized, descent-only reading of the planner's `RETURN_MANEUVER_TO`; its
actual movement is what `Justified` below demands — and it launches scaffold-free
(`hscaf`, the validator's `scaffolds.isEmpty()` at every `RETURN_MANEUVER_TO`): a
maneuver is the one action that abandons where the player stands, so a pillar left up
across one is a pillar nothing will ever come back to break. A move is one navmesh step — a cardinal
step to a standable stance one level down, level, or one level up (the plain Minecraft
jump), with the extra headroom cell a descent needs at the destination and an ascent
needs over the source. It is the single-step form of `Move` below, and the only event
that raises the feet over existing terrain. A scaffold is jump-placed at the player's
own feet: solid support below, two cells of headroom for the jump, never a schematic
cell, and — the plus constraint, the Java `cellGateBoxClear` gate — every schematic cell
in its own gate box already built. A block is placed from a jump stance (feet at the
block's own cell) or a side stance (feet one above a cardinal neighbour), with its *own*
gate box built, the player ending atop the fresh block — the movement replay's exact
semantics, and the tower's placement form. A scaffold is broken only within the player's
in-game reach: the target must be one of `BreakSight`'s three whitelisted cells relative
to the feet, with that stance's real line of sight open — the validator's
`assertUnscaffoldSight`.
Dependencies are the plus shape and nothing else; no ordering between unrelated blocks is
imposed anywhere. -/
inductive Step (schematic : Finset Pos) : State → Event → State → Prop
  | returnManeuver {σ : State} {t : Pos}
      (hdesc : t.y ≤ σ.feet.y)
      (hcell : ¬ σ.solid t) (hhead : ¬ σ.solid t.up) (hstand : σ.solid t.down)
      (hscaf : σ.scaf = ∅) :
      Step schematic σ (.returnManeuver t) ⟨σ.built, σ.scaf, t⟩
  | move {σ : State} {t : Pos}
      (hadj : colAdj σ.feet.col t.col)
      (hy : t.y = σ.feet.y - 1 ∨ t.y = σ.feet.y ∨ t.y = σ.feet.y + 1)
      (hstand : σ.solid t.down) (hcell : ¬ σ.solid t) (hhead : ¬ σ.solid t.up)
      (hdesc : t.y = σ.feet.y - 1 → ¬ σ.solid t.up.up)
      (hasc : t.y = σ.feet.y + 1 → ¬ σ.solid σ.feet.up.up) :
      Step schematic σ (.move t) ⟨σ.built, σ.scaf, t⟩
  | scaffold {σ : State}
      (hcell : ¬ σ.solid σ.feet) (hschem : σ.feet ∉ schematic)
      (hstand : σ.solid σ.feet.down)
      (hhead1 : ¬ σ.solid σ.feet.up) (hhead2 : ¬ σ.solid σ.feet.up.up)
      (hgate : ∀ q ∈ schematic, gateBox σ.feet q → q ∈ σ.built) :
      Step schematic σ .scaffold ⟨σ.built, insert σ.feet σ.scaf, σ.feet.up⟩
  | unscaffold {σ : State} {c : Pos}
      (hc : c ∈ σ.scaf) (hsight : BreakSight σ c) :
      Step schematic σ (.unscaffold c) ⟨σ.built, σ.scaf.erase c, σ.feet⟩
  | placeBlock {σ : State} {b : Pos}
      (hb : b ∈ schematic)
      (hair : ¬ σ.solid b)
      (hstance : σ.feet = b ∨ ∃ d ∈ dirs, σ.feet = (b.side d).up)
      (hstand : σ.solid σ.feet.down)
      (hhead : ¬ σ.solid σ.feet.up)
      (hgate : ∀ q ∈ schematic, gateBox b q → q ∈ σ.built)
      (hmate : σ.scaf ≠ ∅ → SliceFresh schematic σ b) :
      Step schematic σ (.placeBlock b) ⟨insert b σ.built, σ.scaf, b.up⟩

/-- A run whose every state (including the endpoints) satisfies the invariant `I`. -/
inductive Run (schematic : Finset Pos) (I : State → Prop) :
    State → List Event → State → Prop
  | nil {σ : State} (h : I σ) : Run schematic I σ [] σ
  | cons {σ σ' σ'' : State} {e : Event} {es : List Event} (h : I σ)
      (hstep : Step schematic σ e σ') (hrest : Run schematic I σ' es σ'') :
      Run schematic I σ (e :: es) σ''

/-! ## The invariant, from the plus constraint alone -/

/-- The two-high plus box above every *unplaced* schematic block is air. -/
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

/-- The corridor walk: flat cardinal steps through open columns (the two body cells free
of built blocks — the scaffold fiat covers the footing, exactly the validator's flat
body-flood), plus free travel between exterior columns, descending. Every interior step
stays in its horizontal plane: the flood that justifies it is flat — what a band peel
number ranks. -/
inductive Walk (Ext : ℤ × ℤ → Prop) (σ : State) : Pos → Pos → Prop
  | refl {p : Pos} : Walk Ext σ p p
  | step {p q r : Pos} (h : Walk Ext σ p q) (hadj : colAdj q.col r.col) (hy : r.y = q.y)
      (hopen : openCol σ r.y r.col) : Walk Ext σ p r
  | free {p q r : Pos} (h : Walk Ext σ p q) (hq : Ext q.col) (hr : Ext r.col)
      (hy : r.y ≤ q.y) : Walk Ext σ p r

/-- The return maneuver's movement: a corridor walk, optionally ending in one final
descending step off the corridor into the landing stance — the validator's
`descendOntoWork` arrival (travel the work's `(y + 1, y + 2)` plane, drop onto it). The
drop is terminal by construction — no constructor extends a `Maneuver` — so a justified
returnManeuver can never staircase down through the interior: its descent happens outside
(`Walk.free`) or in this one last step. The drop carries the corridor's own row: Java
seeds the descend-onto flood at `pos.up` with body `(pos.up, pos.up.up)`, so the landing
column is open both at its own plane (`hopen` — the target and head cells) and one above
(`hopen1` — the corridor row, whose lower cell restates the landing's head cell and whose
upper cell is the corridor's own headroom). -/
inductive Maneuver (Ext : ℤ × ℤ → Prop) (σ : State) : Pos → Pos → Prop
  | walk {p q : Pos} (h : Walk Ext σ p q) : Maneuver Ext σ p q
  | drop {p q r : Pos} (h : Walk Ext σ p q) (hadj : colAdj q.col r.col)
      (hy : r.y = q.y - 1) (hopen : openCol σ r.y r.col)
      (hopen1 : openCol σ (r.y + 1) r.col) : Maneuver Ext σ p r

/-! ## Walk-justified runs -/

/-- An event is justified when its movement is walkable: a returnManeuver must be a legal
maneuver from the current feet to its target. Scaffold jumps and placements move the
feet by the step's own physics and need nothing more. -/
def Justified (Ext : ℤ × ℤ → Prop) (σ : State) : Event → Prop
  | .returnManeuver t => Maneuver Ext σ σ.feet t
  | _ => True

/-- A run in which every returnManeuver is walk-justified in its pre-state — the honest,
maneuver-based reading of a `Run`. -/
inductive WalkRun (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (I : State → Prop) :
    State → List Event → State → Prop
  | nil {σ : State} (h : I σ) : WalkRun Ext schematic I σ [] σ
  | cons {σ σ' σ'' : State} {e : Event} {es : List Event} (h : I σ)
      (hstep : Step schematic σ e σ') (hj : Justified Ext σ e)
      (hrest : WalkRun Ext schematic I σ' es σ'') : WalkRun Ext schematic I σ (e :: es) σ''

/-! ## Validator-strength ambient rests

`Step` is the local physics relation, so it deliberately does not mention an exterior:
a physically legal placement in an arbitrary state need not be a sensible scheduler
choice.  `PlanValidator`, however, additionally requires the live player to retain a
flat route to the exterior after every schematic/scaffold placement and on both sides of
every return maneuver.  This companion relation records exactly that strategy-level
condition without parameterizing the generic physics by `Ext`.

The model event erases Java's `descendOntoWork` bit.  Accordingly a return target carries
the disjunction of the two validator corridor spellings: the target's own plane for a
flat return, or its `+1` plane for the one terminal-drop return.  A concrete trace fixes
one arm; an abstract strategy run need only exhibit the arm its `Maneuver` uses. -/

/-- The ambient-flood obligation attached to one event and its post-state. -/
def AmbientAfter (Ext : ℤ × ℤ → Prop) (σ : State) (e : Event) (σ' : State) : Prop :=
  match e with
  | .returnManeuver t =>
      t = σ.feet ∨
        (Escape Ext σ σ.feet.y σ.feet.col ∧
          (Escape Ext σ t.y t.col ∨ Escape Ext σ (t.y + 1) t.col))
  | .scaffold => Escape Ext σ' σ'.feet.y σ'.feet.col
  | .placeBlock _ => Escape Ext σ' σ'.feet.y σ'.feet.col
  | _ => True

/-- The validator's ambient-flood row along the same state-indexed event sequence as a
`Run`.  It is kept separate from `WalkRun` so the local physics remains reusable. -/
inductive AmbientRun (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) :
    State → List Event → State → Prop
  | nil {σ : State} : AmbientRun Ext schematic σ [] σ
  | cons {σ σ' σ'' : State} {e : Event} {es : List Event}
      (hstep : Step schematic σ e σ') (hambient : AmbientAfter Ext σ e σ')
      (hrest : AmbientRun Ext schematic σ' es σ'') :
      AmbientRun Ext schematic σ (e :: es) σ''

/-- The common valid-plan relation: honest movement plus every ambient flood asserted by
Java's validator.  Terminal exactness and burst discipline remain theorem conjuncts,
because they concern the whole plan rather than one transition. -/
structure ValidatorRun (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos) (I : State → Prop)
    (σ : State) (es : List Event) (σ' : State) : Prop where
  walk : WalkRun Ext schematic I σ es σ'
  ambient : AmbientRun Ext schematic σ es σ'

/-! ## The burst grammar

The validator's burst-discipline state machine (`validateInner`'s `burstPhase`):
scaffolding exists only inside the atomic burst, whose exact step shape is `S [S] P U [U]`
with nothing interleaved — one or two scaffold cells jump-placed back to back, the one
block they serve, then every raised cell broken again before anything else happens.
`BurstShape` is that machine as a shape of the event list: a `.scaffold` can enter a list
only through a whole burst atom. The `skip` arm admits any non-scaffold event — a bare
`.unscaffold` included, exactly as the machine's idle phase does: idle never consults the
burst discipline for an `UNSCAFFOLD_AT`, leaving its rejection to the standing-scaffold
membership check (`Step.unscaffold`'s `hc`, unsatisfiable at the scaffold-free states
idle describes). -/

/-- The burst grammar: the event list factors into non-scaffold events and whole burst
atoms — `scaffold`, an optional second `scaffold`, the served `placeBlock`, then one
`unscaffold` per raised cell, adjacent and in this order. -/
inductive BurstShape : List Event → Prop
  | nil : BurstShape []
  | skip {e : Event} {es : List Event} (he : e ≠ .scaffold) (h : BurstShape es) :
      BurstShape (e :: es)
  | burst1 {b c : Pos} {es : List Event} (h : BurstShape es) :
      BurstShape (.scaffold :: .placeBlock b :: .unscaffold c :: es)
  | burst2 {b c₁ c₂ : Pos} {es : List Event} (h : BurstShape es) :
      BurstShape (.scaffold :: .scaffold :: .placeBlock b :: .unscaffold c₁ ::
        .unscaffold c₂ :: es)

/-! ## The navmesh move

`Walk` is the maneuver movement — level or descending, floorless by the scaffold fiat.
The navmesh's own connectivity is richer and stricter at once: every step lands on a
standable stance (solid footing, two clear cells), may ascend one block (the plain
Minecraft jump), and descending needs a three-tall destination while ascending needs one
extra cell over the source — the exact twelve-move repertoire the conformance movement
pass replays. `Move` is that relation, the model's reading of "walk-connected" in the
Java `Navmesh`; the accessibility guard below speaks it. -/

/-- One navmesh move to a cardinal neighbour, one level down, level, or one level up. -/
inductive Move (σ : State) : Pos → Pos → Prop
  | refl {p : Pos} : Move σ p p
  | step {p q r : Pos} (h : Move σ p q) (hadj : colAdj q.col r.col)
      (hy : r.y = q.y - 1 ∨ r.y = q.y ∨ r.y = q.y + 1)
      (hstand : σ.solid r.down) (hcell : ¬ σ.solid r) (hhead : ¬ σ.solid r.up)
      (hdesc : r.y = q.y - 1 → ¬ σ.solid r.up.up)
      (hasc : r.y = q.y + 1 → ¬ σ.solid q.up.up) : Move σ p r

/-- A pending block's potential stances: its own cell (the jump stance — stand in the
cell, on its support, and place at the feet) or a cardinal perch one level up — exactly
the Java `Work.potentialStances` and the movement pass's placement repertoire. Both
forms put the entering player's feet plane at `w.y + 1`: the work's uniform approach. -/
def workStance (w s : Pos) : Prop := s = w ∨ ∃ d ∈ dirs, s = (w.side d).up

/-- A standable stance: solid footing, the feet and head cells clear. What a `Move`
guarantees at every step, stated for the endpoints a route needs it at. -/
def stanceOK (σ : State) (s : Pos) : Prop :=
  σ.solid s.down ∧ ¬ σ.solid s ∧ ¬ σ.solid s.up

/-- **Anchored future accessibility** — the stronger checker's reachability condition,
judged from the perch a placement forces against an owed set that may include blocks
without a current standable stance. The block `w` stays spatially available when a
certificate-shaped chain exists: a `Move` from
the perch to one of its stances, or the return maneuver — move to an exit stance whose
flat corridor reaches the exterior at its own plane, descend outside, land at some owed
block `l`, and move from the landing stance to a stance of `w`. The landing takes one
of two forms. Ordinarily the walk comes in along `l`'s approach corridor (`l.y + 1`, at
or below the exit plane and itself open to the exterior) and ends in a standable stance
of `l`. The second form is Java's flat leap (`Navmesh.descentThreat`'s
`stance == blockPos && escapeY == blockPos.y` arm; the checker's `leapOk`): land ON the
block's own standable jump stance through the flat corridor at the block's own plane
and column, one below the ordinary entry band — the `+1` is consumed by the landing's
jump-place, never by raised travel. Landing at `w` itself is the direct arm; landing
lower in its component and moving is the reunion — the low door. Every arm of the
predicate is realizable movement (`access_place`). The landing stance is standable
where it is used (`stanceOK`; the exit's standability is the move's own conclusion).
The executable checker supplies its selected top targets separately and uses every
pending unbuilt schematic cell as a possible reunion door; Java's target loop itself
ranges only over currently imprinted work, while its movement may return through retained
earlier-frontier work. -/
def AccessibleFrom (Ext : ℤ × ℤ → Prop) (σ : State)
    (owed : Set Pos) (perch w : Pos) : Prop :=
  (∃ s, workStance w s ∧ Move σ perch s) ∨
  (∃ e, Move σ perch e ∧ Escape Ext σ e.y e.col ∧
    ∃ l ∈ owed, ∃ sl,
      ((l.y + 1 ≤ e.y ∧ Escape Ext σ (l.y + 1) l.col ∧ workStance l sl ∧
          stanceOK σ sl) ∨
        (sl = l ∧ l.y ≤ e.y ∧ Escape Ext σ l.y l.col ∧ stanceOK σ l)) ∧
      ∃ sw, workStance w sw ∧ Move σ sl sw)

/-- **Accessibility of a pillar base's jump stance** — Java's bundle handle. A committed
column's `Work` has `blockPos` the column's BASE cell and `netBlock` the one schematic
block the burst serves, and its stance repertoire is the jump-place at the base ALONE —
`potentialStances() = [blockPos]`, kept forever (`Navmesh.java:669` skips `pillarBase`
works in the bottom-to-side reimprint upgrade) — so `approachOf` reads `base.y + 1` and
`Navmesh.descentThreat` judges the handle exactly like any work, per that one stance.
This is `AccessibleFrom` with the stance repertoire specialized to `= a`: the direct
move; the return maneuver entering at the handle's own approach plane (`a.y + 1`) in the
base's OWN column — a side corridor would serve a side stance the handle does not
have — backed by the base's standable jump stance; descentThreat's flat-leap arm, which
at a handle degenerates to `escapeY = base.y` (`stance == blockPos` holds outright);
or the reunion — land at an owed schematic block either way and move over. The two
self-landing forms are inlined rather than riding the `l ∈ owed` quantification because
the base is not a schematic cell. Probed at 100.0000% over 1,706,959 minted-handle
loop-top instants: every arm fires on real plans and no single arm dominates. -/
def HandleAccessibleFrom (Ext : ℤ × ℤ → Prop) (σ : State)
    (owed : Set Pos) (perch a : Pos) : Prop :=
  Move σ perch a ∨
  (∃ e, Move σ perch e ∧ Escape Ext σ e.y e.col ∧
    ((a.y + 1 ≤ e.y ∧ Escape Ext σ (a.y + 1) a.col ∧ stanceOK σ a) ∨
     (a.y ≤ e.y ∧ Escape Ext σ a.y a.col ∧ stanceOK σ a) ∨
     (∃ l ∈ owed, ∃ sl,
        ((l.y + 1 ≤ e.y ∧ Escape Ext σ (l.y + 1) l.col ∧ workStance l sl ∧
            stanceOK σ sl) ∨
          (sl = l ∧ l.y ≤ e.y ∧ Escape Ext σ l.y l.col ∧ stanceOK σ l)) ∧
        Move σ sl a)))

end Builder
