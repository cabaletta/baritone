import Mathlib

/-!
# Formal skeleton for `proof_codex.md`

This file is organized so the remaining assumptions are easy to audit.

## Original input model

The sections `Coordinates`, `World`, `Movement footprints`, `Frozen/proximity
rule`, and `Degree bound` formalize facts that come directly from the
Minecraft-style model:

* block positions are integer coordinates;
* a player position is valid iff feet/head are air and support below is solid;
* a movement edge can require an air cell only at an endpoint, one above an
  endpoint, or two above an endpoint;
* the planner exposes only one current stance per work;
* frozen/proximity rules forbid two eligible placements in the same blade
  column;
* four cardinal horizontal directions give degree at most four when every
  outgoing edge occupies one such direction.

The section `Movement graph grounded in air/solid` then *grounds* the navmesh
adjacency itself in the air/solid predicate: `World.moveGraph` is the symmetric
closure of the primitive move relation `World.Step` (flat to a cardinal neighbor;
ascend to `up (horiz p d)` when the headroom `up (up p)` is air; both endpoints
valid).  From this single relation it *derives* the horizontal-slot structure
(`moveGraph_adj_slot` = `edge_slot`, `moveGraph_slot_unique` = `edge_slot_unique`,
hence degree at most four), shows the air-footprint of an edge is exactly its
`AirReadByEndpoint` cells (`step_air_footprint`), and proves which edges a
placement cuts -- in particular that committing a block at the headroom cell
`D.up.up` cuts `D`'s ascend edges but leaves `D` valid with its flat and descend
edges intact (`place_headroom_cuts_ascend_only`).  `OriginalState` now carries a
`grounded` field tying its `graph` to `moveGraph`, so `edge_slot`/`edge_slot_unique`
are theorems rather than assumptions.  Building on this, the conservative blade cut
`cutGraph` is *proved sound* against the real post-commit navmesh `committedGraph`
(`cutGraph_le_committedGraph`: committing a block only cuts blade-incident edges),
so separation transfers in the direction needed for the over-count
(`cut_not_reachable_of_committed`).  The planner-facing splitter bridge is then
closed at the component level: by the refinement-transfer lemma
`GraphThreeSplitter.mono_le`, a real 3-splitter (`realThreeSplitter`, stated against
`committedGraph`) is a conservative one (`isThreeSplitter_of_real`), so the final
contradiction is also available phrased against the true navmesh
(`not_all_realThreeSplitters`).

## Proven graph/counting facts

The section `Tree counting` proves the finite tree branch-count inequality from
mathlib's `SimpleGraph.IsTree` API.  The section `Original state` defines the
conservative graph/component meaning of `isThreeSplitter`.  The section
`Abstract contradiction` proves the no-all-3-splitters contradiction once the
abandoned-fragment argument has been translated into a finite tree.

## Proven combinatorial core (tree betweenness)

The sections `Tree betweenness` and `Tree-level 3-splitter configuration`
formalize the heart of `proof_codex.md` §4-§6 (equally `proof_claude.md`
§12.3-§12.5) directly on a finite tree:

* `TreeBetween`: a `Between`/`Side` calculus for the unique tree path, the
  cut/path reachability bridge, the **nesting lemma** `side_nest`
  (codex Lemma 2 / proof_claude L2), and the path-convexity of a side
  (`side_convex`, `side_subset_of_notMem`);
* `FragmentTree.Config.minimal_disjoint`: **minimal abandoned fragments are
  disjoint** (codex Lemma 7 / proof_claude Lemma A -- the flagged non-laminar
  subtlety), proved from nesting and minimality;
* `FragmentTree.Config.short_contradiction`: the **§12.5 finish** (strong form),
  no minimal fragment contains any work's blade;
* the **codex §12.4 branch data**: a chosen abandoning witness work per minimal
  fragment (`chosenWork`), with the **injective** branch map `A ↦ b(w_A)`
  (`chosenBlade_injective`, resting on the proved Lemma A), each `b(w_A)` lying
  outside every minimal fragment (`chosenBlade_notMem`), and -- on a finite
  vertex set -- `b(w_A)` **separating `A` from two distinct other minimal
  fragments** (`chosenBlade_separates`, the degree-≥3 evidence);
* `FragmentTree.Config.false_of_branchCount`: the tree-level theorem, deriving the
  contradiction from the residual contracted-tree count via the *proved* injective
  branch map and the *proved* `branch_count_obstruction`.

These were *assumed* fields in `TreeSplitterSemantics`; they are now theorems.

## Remaining non-local bridge

This file contains no project-specific Lean axioms.  The section
`Original-state bridge and final theorem` exposes the remaining graph-reduction
work as a normal premise, `SplitterTreeBridge`, now reduced to a **single** part.

The block-cut tree (codex Lemma 6) is **fully constructed** as the gadget graph
`gadgetEmbedding`: nodes are `Vertex ⊕ Work`, each blade vertex's navmesh edges are
rerouted through a fresh blade node `inr w` (leaving the residual `inl (blade w)`
as a pendant), so its two facts hold outright -- node distinctness is
`Sum.inl ≠ Sum.inr`, and faithfulness (`gFaithful`) is a walk projection showing a
path avoiding the blade node projects to a navmesh path avoiding the blade.  The
graph is a **proved** connected (`gConnected`); its spanning tree
(`Connected.exists_isTree_le`) and the tree-level 3-splitter configuration are then
**derived** (`toConfig`, via `TreeBetween.side_ne_of_separated`).

The one remaining premise is the contracted-tree branch count `BranchCount` (codex
§12.4); the branch map's **injectivity** -- the genuinely hard combinatorial step
(Lemma A) -- is now *proved* and consumed inside `false_of_branchCount`; only the
Steiner-tree contraction and its leaf/branch inequality (graph contraction, absent
from mathlib) are left open.
-/

namespace ProofCodex

open Finset SimpleGraph

/-! ## Coordinates -/

/-- Integer block/player coordinates. -/
structure Pos where
  x : Int
  y : Int
  z : Int
  deriving DecidableEq, Repr

namespace Pos

@[ext]
theorem ext {p q : Pos} (hx : p.x = q.x) (hy : p.y = q.y) (hz : p.z = q.z) : p = q := by
  cases p
  cases q
  simp_all

/-- One block above. -/
def up (p : Pos) : Pos := { p with y := p.y + 1 }

/-- One block below. -/
def down (p : Pos) : Pos := { p with y := p.y - 1 }

/-- Two blocks below. -/
def down2 (p : Pos) : Pos := down (down p)

@[simp] theorem up_x (p : Pos) : (up p).x = p.x := rfl
@[simp] theorem up_y (p : Pos) : (up p).y = p.y + 1 := rfl
@[simp] theorem up_z (p : Pos) : (up p).z = p.z := rfl
@[simp] theorem down_x (p : Pos) : (down p).x = p.x := rfl
@[simp] theorem down_y (p : Pos) : (down p).y = p.y - 1 := rfl
@[simp] theorem down_z (p : Pos) : (down p).z = p.z := rfl
@[simp] theorem down2_x (p : Pos) : (down2 p).x = p.x := rfl
@[simp] theorem down2_y (p : Pos) : (down2 p).y = p.y - 2 := by
  simp [down2, down]
  omega
@[simp] theorem down2_z (p : Pos) : (down2 p).z = p.z := rfl

@[simp] theorem down_up (p : Pos) : down (up p) = p := by
  ext <;> simp [up, down]

@[simp] theorem up_down (p : Pos) : up (down p) = p := by
  ext <;> simp [up, down]

@[simp] theorem up_down2 (p : Pos) : up (down2 p) = down p := by
  ext <;> simp [up, down, down2]

@[simp] theorem up_up_down2 (p : Pos) : up (up (down2 p)) = p := by
  ext <;> simp [up, down, down2]

@[simp] theorem down_up_up (p : Pos) : down (up (up p)) = up p := by
  ext <;> simp [up, down]

@[simp] theorem down_down_up_up (p : Pos) : down (down (up (up p))) = p := by
  ext <;> simp [up, down]

/-- The four horizontal cardinal directions. -/
inductive Dir where
  | north | south | east | west
  deriving DecidableEq, Fintype, Repr

open Dir

/-- Horizontal neighbor in a cardinal direction. -/
def horiz (p : Pos) : Dir → Pos
  | north => { p with z := p.z - 1 }
  | south => { p with z := p.z + 1 }
  | east => { p with x := p.x + 1 }
  | west => { p with x := p.x - 1 }

theorem horiz_injective (p : Pos) : Function.Injective (horiz p) := by
  intro a b h
  cases a <;> cases b <;> simp [horiz] at h ⊢ <;> omega

@[simp] theorem card_dir : Fintype.card Dir = 4 := by
  decide

end Pos

/-! ## World and valid player positions -/

/-- A world is represented by the set of solid cells; air means not solid. -/
structure World where
  solid : Pos → Prop

namespace World

def Air (w : World) (p : Pos) : Prop := ¬ w.solid p

/-- Player-valid position: feet/head air, support below solid. -/
def Valid (w : World) (p : Pos) : Prop :=
  w.Air p ∧ w.Air (Pos.up p) ∧ w.solid (Pos.down p)

theorem not_valid_up_of_valid {w : World} {p : Pos} (hp : w.Valid p) :
    ¬ w.Valid (Pos.up p) := by
  intro hup
  exact hp.1 (by simpa [Valid, Pos.down_up] using hup.2.2)

theorem not_valid_down_of_valid {w : World} {p : Pos} (hp : w.Valid p) :
    ¬ w.Valid (Pos.down p) := by
  intro hdown
  exact hdown.1 hp.2.2

theorem not_valid_up2_of_valid {w : World} {p : Pos} (hp : w.Valid p) :
    ¬ w.Valid (Pos.up (Pos.up p)) := by
  intro hup2
  exact hp.2.1 (by simpa [Valid, Pos.down_up_up] using hup2.2.2)

theorem not_valid_down2_of_valid {w : World} {p : Pos} (hp : w.Valid p) :
    ¬ w.Valid (Pos.down2 p) := by
  intro hdown2
  exact hdown2.2.1 (by simpa [Valid, Pos.up_down2] using hp.2.2)

theorem valid_up_excludes_flat {w : World} {p : Pos} (hp : w.Valid (Pos.up p)) :
    ¬ w.Valid p := by
  simpa using not_valid_down_of_valid hp

theorem valid_up_excludes_down {w : World} {p : Pos} (hp : w.Valid (Pos.up p)) :
    ¬ w.Valid (Pos.down p) := by
  simpa [Pos.down2] using not_valid_down2_of_valid hp

end World

/-! ## Movement footprints and unique blades -/

/--
`AirReadByEndpoint S p` says an edge whose endpoint is `p` could have required
the cell `S` to be air under the primitive move rules.
-/
def AirReadByEndpoint (S p : Pos) : Prop :=
  S = p ∨ S = Pos.up p ∨ S = Pos.up (Pos.up p)

/--
`BladeCandidate S D` is the local set `{S, S.down, S.down.down}` from Lemma 1.
-/
def BladeCandidate (S D : Pos) : Prop :=
  D = S ∨ D = Pos.down S ∨ D = Pos.down2 S

theorem airRead_bladeCandidate {S p : Pos} :
    AirReadByEndpoint S p → BladeCandidate S p := by
  intro h
  rcases h with rfl | h | h
  · exact Or.inl rfl
  · subst S
    exact Or.inr (Or.inl (by simp))
  · subst S
    exact Or.inr (Or.inr (by simp [Pos.down2]))

/-- At most one of `{S, S.down, S.down.down}` can be a valid player position. -/
theorem valid_bladeCandidate_unique {w : World} {S p q : Pos}
    (hp : w.Valid p) (hq : w.Valid q)
    (hpc : BladeCandidate S p) (hqc : BladeCandidate S q) : p = q := by
  rcases hpc with rfl | rfl | rfl <;>
  rcases hqc with rfl | rfl | rfl
  · rfl
  · exfalso
    exact World.not_valid_down_of_valid hp hq
  · exfalso
    exact World.not_valid_down2_of_valid hp hq
  · exfalso
    exact World.not_valid_down_of_valid hq hp
  · rfl
  · exfalso
    exact World.not_valid_down_of_valid hp hq
  · exfalso
    exact World.not_valid_down2_of_valid hq hp
  · exfalso
    exact World.not_valid_down_of_valid hq hp
  · rfl

/-- Over-approximation: an old edge may be invalidated by placing `S` only if
one of its endpoints reads `S` as an air cell. -/
def EdgeReadsAir (S u v : Pos) : Prop :=
  AirReadByEndpoint S u ∨ AirReadByEndpoint S v

/--
If a valid candidate `D` is the blade for `S`, then every affected edge is
incident to `D`.
-/
theorem affected_edge_incident_to_blade {w : World} {S D u v : Pos}
    (hDvalid : w.Valid D) (hDcandidate : BladeCandidate S D)
    (hu : w.Valid u) (hv : w.Valid v)
    (hread : EdgeReadsAir S u v) : u = D ∨ v = D := by
  rcases hread with huRead | hvRead
  · left
    exact valid_bladeCandidate_unique hu hDvalid (airRead_bladeCandidate huRead) hDcandidate
  · right
    exact valid_bladeCandidate_unique hv hDvalid (airRead_bladeCandidate hvRead) hDcandidate

/-! ## Frozen/proximity rule and distinct blades -/

/-- Equivalent form of `S ∈ {D, D.up, D.up.up}`. -/
def WorkInBladeColumn (S D : Pos) : Prop :=
  S = D ∨ S = Pos.up D ∨ S = Pos.up (Pos.up D)

theorem bladeCandidate_workInBladeColumn {S D : Pos} :
    BladeCandidate S D → WorkInBladeColumn S D := by
  intro h
  rcases h with rfl | h | h
  · exact Or.inl rfl
  · subst D
    exact Or.inr (Or.inl (by simp))
  · subst D
    exact Or.inr (Or.inr (by simp))

/--
The proximity conflict used here: same column and vertical distance at most
two.  This is the theorem-relevant consequence of the builder's frozen-zone
ordering.
-/
def FrozenConflict (S T : Pos) : Prop :=
  S.x = T.x ∧ S.z = T.z ∧ S.y - T.y ≤ (2 : Int) ∧ T.y - S.y ≤ (2 : Int)

theorem workInSameBladeColumn_conflicts {S T D : Pos}
    (hS : WorkInBladeColumn S D) (hT : WorkInBladeColumn T D) : FrozenConflict S T := by
  rcases hS with rfl | rfl | rfl <;>
  rcases hT with rfl | rfl | rfl <;>
  simp [FrozenConflict, Pos.up] <;> omega

def AtMostOne {α : Type} (P : α → Prop) : Prop :=
  ∀ a b, P a → P b → a = b

/-- Original planner/frozen-zone assumption, stated as a conflict rule. -/
def FrozenInvariant (eligible : Pos → Prop) : Prop :=
  ∀ S T, eligible S → eligible T → FrozenConflict S T → S = T

/-- The exact unlock invariant used by the proof. -/
def VerticalUnlockInvariant (eligible : Pos → Prop) : Prop :=
  ∀ D, AtMostOne fun S => eligible S ∧ WorkInBladeColumn S D

theorem frozen_implies_verticalUnlock {eligible : Pos → Prop}
    (frozen : FrozenInvariant eligible) : VerticalUnlockInvariant eligible := by
  intro D S T hS hT
  exact frozen S T hS.1 hT.1 (workInSameBladeColumn_conflicts hS.2 hT.2)

/-- Distinct eligible works cannot share a blade. -/
theorem same_blade_same_work
    {eligible : Pos → Prop} (unlock : VerticalUnlockInvariant eligible)
    {S T D : Pos}
    (hS : eligible S) (hT : eligible T)
    (hSD : BladeCandidate S D) (hTD : BladeCandidate T D) : S = T := by
  exact unlock D S T
    ⟨hS, bladeCandidate_workInBladeColumn hSD⟩
    ⟨hT, bladeCandidate_workInBladeColumn hTD⟩

/-! ## Stances and stub geometry -/

def Stub (S : Pos) : Pos := Pos.up S

/-- A side stance stands one block above a horizontal neighbor of the placed block. -/
def SideStance (S : Pos) (dir : Pos.Dir) (h : Pos) : Prop :=
  h = Pos.up (Pos.horiz S dir)

/-- Side stance and post-commit stub are flat horizontal neighbors. -/
theorem sideStance_flatNeighbor {S h : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h) : h = Pos.horiz (Stub S) dir := by
  subst h
  cases dir <;> ext <;> simp [Stub, Pos.horiz, Pos.up]

/-! ## Degree bound -/

/--
`HorizontalSlot src dst dir` says `dst` lies in the horizontal column reached by
moving from `src` in `dir`; the vertical coordinate is deliberately ignored so
this covers flat, ascend, and descend moves.
-/
def HorizontalSlot (src dst : Pos) (dir : Pos.Dir) : Prop :=
  dst.x = (Pos.horiz src dir).x ∧ dst.z = (Pos.horiz src dir).z

/-- The three vertical target heights possible in one horizontal movement slot. -/
inductive SlotHeight where
  | down | flat | up
  deriving DecidableEq, Fintype, Repr

namespace SlotHeight

/-- Position in a cardinal horizontal slot at one of the three movement heights. -/
def target (src : Pos) (dir : Pos.Dir) : SlotHeight → Pos
  | down => Pos.down (Pos.horiz src dir)
  | flat => Pos.horiz src dir
  | up => Pos.up (Pos.horiz src dir)

theorem target_injective (src : Pos) (dir : Pos.Dir) :
    Function.Injective (target src dir) := by
  intro a b h
  cases dir <;> cases a <;> cases b <;>
    simp [target, Pos.horiz, Pos.up, Pos.down] at h ⊢ <;> omega

theorem valid_target_unique {w : World} {src : Pos} {dir : Pos.Dir} {a b : SlotHeight}
    (ha : w.Valid (target src dir a)) (hb : w.Valid (target src dir b)) : a = b := by
  cases a <;> cases b
  · rfl
  · exfalso
    exact World.not_valid_down_of_valid (by simpa [target] using hb)
      (by simpa [target] using ha)
  · exfalso
    exact World.valid_up_excludes_down (by simpa [target] using hb)
      (by simpa [target] using ha)
  · exfalso
    exact World.not_valid_down_of_valid (by simpa [target] using ha)
      (by simpa [target] using hb)
  · rfl
  · exfalso
    exact World.valid_up_excludes_flat (by simpa [target] using hb)
      (by simpa [target] using ha)
  · exfalso
    exact World.valid_up_excludes_down (by simpa [target] using ha)
      (by simpa [target] using hb)
  · exfalso
    exact World.valid_up_excludes_flat (by simpa [target] using ha)
      (by simpa [target] using hb)
  · rfl

theorem up_excludes_flat {w : World} {src : Pos} {dir : Pos.Dir}
    (hup : w.Valid (target src dir up)) : ¬ w.Valid (target src dir flat) := by
  intro hflat
  exact SlotHeight.noConfusion (valid_target_unique hup hflat)

theorem up_excludes_down {w : World} {src : Pos} {dir : Pos.Dir}
    (hup : w.Valid (target src dir up)) : ¬ w.Valid (target src dir down) := by
  intro hdown
  exact SlotHeight.noConfusion (valid_target_unique hup hdown)

end SlotHeight

/--
If every neighbor of `u` is assigned to one of four horizontal cardinal slots,
and two vertices cannot occupy the same coordinate, then `degree u ≤ 4`.

For the full ascend/descend movement model, the `cardinal_edges` premise should
be discharged by projecting each move to its horizontal direction and using
vertical-validity uniqueness to show that two neighbors cannot share a slot.
-/
theorem degree_le_four_of_cardinal_edges
    {V : Type} [Fintype V]
    (G : SimpleGraph V) [DecidableRel G.Adj]
    (pos : V → Pos)
    (pos_injective : Function.Injective pos)
    (u : V)
    (cardinal_edges : ∀ {v : V}, G.Adj u v → ∃ d : Pos.Dir, pos v = Pos.horiz (pos u) d) :
    G.degree u ≤ 4 := by
  classical
  let directionOfNeighbor : G.neighborSet u → Pos.Dir :=
    fun n => Classical.choose (cardinal_edges n.2)
  have directionOfNeighbor_injective : Function.Injective directionOfNeighbor := by
    intro a b hdir
    dsimp [directionOfNeighbor] at hdir
    apply Subtype.ext
    apply pos_injective
    have ha := Classical.choose_spec (cardinal_edges a.2)
    have hb := Classical.choose_spec (cardinal_edges b.2)
    rw [ha, hb, hdir]
  have hcard := Fintype.card_le_of_injective directionOfNeighbor directionOfNeighbor_injective
  rw [SimpleGraph.card_neighborSet_eq_degree] at hcard
  simpa using hcard

/--
More faithful degree bound for the original movement model: flat, ascend, and
descend moves may have different `y`, but each edge still occupies one
horizontal slot and there is at most one edge per slot.
-/
theorem degree_le_four_of_unique_cardinal_slots
    {V : Type} [Fintype V]
    (G : SimpleGraph V) [DecidableRel G.Adj]
    (pos : V → Pos)
    (u : V)
    (edge_slot : ∀ {v : V}, G.Adj u v → ∃ d : Pos.Dir, HorizontalSlot (pos u) (pos v) d)
    (slot_unique :
      ∀ {v₁ v₂ : V} {d : Pos.Dir},
        G.Adj u v₁ → G.Adj u v₂ →
        HorizontalSlot (pos u) (pos v₁) d →
        HorizontalSlot (pos u) (pos v₂) d →
        v₁ = v₂) :
    G.degree u ≤ 4 := by
  classical
  let directionOfNeighbor : G.neighborSet u → Pos.Dir :=
    fun n => Classical.choose (edge_slot n.2)
  have directionOfNeighbor_injective : Function.Injective directionOfNeighbor := by
    intro a b hdir
    apply Subtype.ext
    have haSlot : HorizontalSlot (pos u) (pos a) (directionOfNeighbor a) := by
      simpa [directionOfNeighbor] using
        Classical.choose_spec (edge_slot (show G.Adj u a from a.2))
    have hbSlot : HorizontalSlot (pos u) (pos b) (directionOfNeighbor a) := by
      rw [hdir]
      simpa [directionOfNeighbor] using
        Classical.choose_spec (edge_slot (show G.Adj u b from b.2))
    exact slot_unique (show G.Adj u a from a.2) (show G.Adj u b from b.2)
      haSlot hbSlot
  have hcard := Fintype.card_le_of_injective directionOfNeighbor directionOfNeighbor_injective
  rw [SimpleGraph.card_neighborSet_eq_degree] at hcard
  simpa using hcard

/-! ## Movement graph grounded in air/solid

The previous sections take the navmesh `graph`, its `edge_slot`/`edge_slot_unique`
structure, and the air-footprint predicate `AirReadByEndpoint` as *inputs*.  This
section grounds all of them in the primitive air/solid world predicate:

* a position `p` is a player position exactly when `World.Valid p` holds
  (`p.down` solid, `p` and `p.up` air);
* `p` connects to its flat cardinal neighbor whenever both are player positions;
* `p` connects to the one-up neighbor `up (horiz p d)` (and, reversed, the
  one-down neighbor) when, in addition, the jump-headroom cell `up (up p)` of the
  lower position is air.

From this single relation we *derive* the horizontal-slot structure (hence degree
at most four), and we characterize exactly which cells an edge reads as air --
hence which edges a placement can cut.  The last point is the geometric heart of
the argument: placing a block at the headroom cell `D.up.up` cuts `D`'s ascend
edges while leaving `D` a valid position with its flat/descend edges intact. -/

/-- The opposite cardinal direction. -/
def Pos.Dir.opp : Pos.Dir → Pos.Dir
  | .north => .south
  | .south => .north
  | .east => .west
  | .west => .east

/-- Horizontal moves preserve the vertical coordinate. -/
@[simp] theorem Pos.horiz_y (p : Pos) (d : Pos.Dir) : (Pos.horiz p d).y = p.y := by
  cases d <;> rfl

/-- Positions with different heights are different. -/
theorem Pos.ne_of_y_ne {p q : Pos} (h : p.y ≠ q.y) : p ≠ q :=
  fun he => h (congrArg Pos.y he)

/-- A horizontal slot is symmetric under reversing the direction. -/
theorem Pos.horizontalSlot_symm {p q : Pos} {d : Pos.Dir} (h : HorizontalSlot p q d) :
    HorizontalSlot q p d.opp := by
  simp only [HorizontalSlot] at h ⊢
  obtain ⟨hx, hz⟩ := h
  cases d <;> simp_all [Pos.Dir.opp, Pos.horiz]

namespace World

/-- A *directed* primitive move from `p`: either a flat step to the cardinal
neighbor `horiz p d`, or a one-block ascend to `up (horiz p d)` (which
additionally needs the jump-headroom cell `up (up p)` to be air).  Both endpoints
must be player positions. -/
def Step (w : World) (p q : Pos) : Prop :=
  w.Valid p ∧ w.Valid q ∧ ∃ d : Pos.Dir,
    q = Pos.horiz p d ∨ (q = Pos.up (Pos.horiz p d) ∧ w.Air (Pos.up (Pos.up p)))

/-- The navmesh as the symmetric closure of `Step`: flat moves both ways, and an
ascend paired with its reverse descend. -/
def moveGraph (w : World) : SimpleGraph Pos := SimpleGraph.fromRel w.Step

/-- Every directed move occupies one horizontal cardinal slot. -/
theorem step_slot {w : World} {p q : Pos} (h : w.Step p q) :
    ∃ d : Pos.Dir, HorizontalSlot p q d := by
  obtain ⟨_, _, d, hd⟩ := h
  refine ⟨d, ?_⟩
  rcases hd with hflat | ⟨hasc, _⟩
  · rw [hflat]; exact ⟨rfl, rfl⟩
  · rw [hasc]; exact ⟨rfl, rfl⟩

/-- **`edge_slot`, derived.**  Every edge of the movement graph occupies one
horizontal cardinal slot. -/
theorem moveGraph_adj_slot {w : World} {p q : Pos} (h : (w.moveGraph).Adj p q) :
    ∃ d : Pos.Dir, HorizontalSlot p q d := by
  have h' := (SimpleGraph.fromRel_adj w.Step p q).mp h
  rcases h'.2 with hpq | hqp
  · exact step_slot hpq
  · obtain ⟨d, hd⟩ := step_slot hqp
    exact ⟨d.opp, Pos.horizontalSlot_symm hd⟩

/-- Both endpoints of an edge are player positions. -/
theorem moveGraph_adj_valid {w : World} {p q : Pos} (h : (w.moveGraph).Adj p q) :
    w.Valid p ∧ w.Valid q := by
  have h' := (SimpleGraph.fromRel_adj w.Step p q).mp h
  rcases h'.2 with hpq | hqp
  · exact ⟨hpq.1, hpq.2.1⟩
  · exact ⟨hqp.2.1, hqp.1⟩

/-- A directed move changes `y` by zero (flat) or one (ascend). -/
theorem step_dy {w : World} {p q : Pos} (h : w.Step p q) :
    q.y = p.y ∨ q.y = p.y + 1 := by
  obtain ⟨_, _, d, hd⟩ := h
  rcases hd with hflat | ⟨hasc, _⟩
  · left; rw [hflat]; simp
  · right; rw [hasc]; simp

/-- An edge changes `y` by at most one in either direction. -/
theorem moveGraph_adj_dy {w : World} {p q : Pos} (h : (w.moveGraph).Adj p q) :
    q.y = p.y ∨ q.y = p.y + 1 ∨ q.y = p.y - 1 := by
  have h' := (SimpleGraph.fromRel_adj w.Step p q).mp h
  rcases h'.2 with hpq | hqp
  · rcases step_dy hpq with hy | hy
    · exact Or.inl hy
    · exact Or.inr (Or.inl hy)
  · rcases step_dy hqp with hy | hy
    · exact Or.inl hy.symm
    · right; right; omega

/-- An edge's far endpoint, pinned to a horizontal slot, is exactly one of the
three movement heights of that slot (descend/flat/ascend). -/
theorem moveGraph_adj_target {w : World} {p q : Pos} {d : Pos.Dir}
    (hadj : (w.moveGraph).Adj p q) (hs : HorizontalSlot p q d) :
    ∃ hgt : SlotHeight, q = SlotHeight.target p d hgt := by
  obtain ⟨hx, hz⟩ := hs
  have hy := moveGraph_adj_dy hadj
  rcases hy with hy | hy | hy
  · refine ⟨SlotHeight.flat, Pos.ext ?_ ?_ ?_⟩ <;> simp [SlotHeight.target] <;> omega
  · refine ⟨SlotHeight.up, Pos.ext ?_ ?_ ?_⟩ <;> simp [SlotHeight.target] <;> omega
  · refine ⟨SlotHeight.down, Pos.ext ?_ ?_ ?_⟩ <;> simp [SlotHeight.target] <;> omega

/-- **`edge_slot_unique`, derived.**  At a fixed vertex `p`, a horizontal cardinal
slot carries at most one edge: two neighbors in the same slot coincide.  The
engine is the proved `valid_target_unique` -- only one of the three movement
heights of a slot can be a valid player position. -/
theorem moveGraph_slot_unique {w : World} {p q₁ q₂ : Pos} {d : Pos.Dir}
    (h₁ : (w.moveGraph).Adj p q₁) (h₂ : (w.moveGraph).Adj p q₂)
    (hs₁ : HorizontalSlot p q₁ d) (hs₂ : HorizontalSlot p q₂ d) : q₁ = q₂ := by
  obtain ⟨g₁, hq₁⟩ := moveGraph_adj_target h₁ hs₁
  obtain ⟨g₂, hq₂⟩ := moveGraph_adj_target h₂ hs₂
  have hv₁ : w.Valid (SlotHeight.target p d g₁) := by
    rw [← hq₁]; exact (moveGraph_adj_valid h₁).2
  have hv₂ : w.Valid (SlotHeight.target p d g₂) := by
    rw [← hq₂]; exact (moveGraph_adj_valid h₂).2
  have hg : g₁ = g₂ := SlotHeight.valid_target_unique hv₁ hv₂
  rw [hq₁, hq₂, hg]

/-- **Degree at most four, derived.**  The map sending each neighbor of `p` to its
cardinal slot is injective, so `p` has at most four neighbors (one per cardinal
direction).  This is the concrete-graph form of
`degree_le_four_of_unique_cardinal_slots`. -/
theorem moveGraph_neighbor_slot_injective {w : World} (p : Pos) :
    Function.Injective fun q : (w.moveGraph).neighborSet p =>
      Classical.choose (moveGraph_adj_slot q.2) := by
  intro a b hab
  apply Subtype.ext
  have ha := Classical.choose_spec (moveGraph_adj_slot a.2)
  have hb := Classical.choose_spec (moveGraph_adj_slot b.2)
  change Classical.choose (moveGraph_adj_slot a.2)
    = Classical.choose (moveGraph_adj_slot b.2) at hab
  rw [← hab] at hb
  exact moveGraph_slot_unique a.2 b.2 ha hb

/-! ### Which edges does a placement cut?

Committing a placement makes a cell solid (was air).  An edge `p ~ q` can only be
destroyed if its construction *read* that cell as air.  We make this precise and
then isolate the phenomenon that originally caused trouble: placing the
jump-headroom cell `D.up.up` cuts `D`'s ascend edges while leaving `D` a valid
position with all its flat and descend edges intact -- it cuts *some but not all*
of `D`'s edges. -/

/-- Placing a block at `C`: the cell `C` becomes solid, all others unchanged. -/
def place (w : World) (C : Pos) : World := ⟨fun p => p = C ∨ w.solid p⟩

@[simp] theorem place_solid (w : World) (C p : Pos) :
    (w.place C).solid p ↔ p = C ∨ w.solid p := Iff.rfl

/-- Cells other than the placed one keep their air status. -/
theorem air_place_of_air {w : World} {C X : Pos} (h : w.Air X) (hne : X ≠ C) :
    (w.place C).Air X := by
  simp only [World.Air, place_solid, not_or]
  exact ⟨hne, h⟩

/-- The placed cell is no longer air. -/
theorem not_air_place_self (w : World) (C : Pos) : ¬ (w.place C).Air C := by
  simp [World.Air]

/-- A player position away from the placed cell (and whose head is away from it)
stays a player position: placing only adds solidity, and the two air cells are
untouched. -/
theorem valid_place_of_valid {w : World} {C p : Pos} (h : w.Valid p)
    (hp : p ≠ C) (hpu : Pos.up p ≠ C) : (w.place C).Valid p := by
  obtain ⟨hair, hairu, hsolid⟩ := h
  exact ⟨air_place_of_air hair hp, air_place_of_air hairu hpu, Or.inr hsolid⟩

/-- **A flat move reads air only at its two position cells**, never at the ascend
headroom; so it survives any placement off those four cells. -/
theorem flatStep_place {w : World} {D C : Pos} {d : Pos.Dir}
    (h : w.Step D (Pos.horiz D d))
    (h1 : D ≠ C) (h2 : Pos.up D ≠ C)
    (h3 : Pos.horiz D d ≠ C) (h4 : Pos.up (Pos.horiz D d) ≠ C) :
    (w.place C).Step D (Pos.horiz D d) := by
  obtain ⟨hvD, hvq, _⟩ := h
  exact ⟨valid_place_of_valid hvD h1 h2, valid_place_of_valid hvq h3 h4, d, Or.inl rfl⟩

/-- General edge-preservation: a move survives a placement outside the air cells
its endpoints read -- `{p, p.up, p.up.up}` at the source, `{q, q.up}` at the
target.  These are exactly the `AirReadByEndpoint` cells. -/
theorem step_place {w : World} {p q C : Pos} (h : w.Step p q)
    (h1 : p ≠ C) (h2 : Pos.up p ≠ C) (h3 : Pos.up (Pos.up p) ≠ C)
    (h4 : q ≠ C) (h5 : Pos.up q ≠ C) :
    (w.place C).Step p q := by
  obtain ⟨hvp, hvq, d, hd⟩ := h
  refine ⟨valid_place_of_valid hvp h1 h2, valid_place_of_valid hvq h4 h5, d, ?_⟩
  rcases hd with hflat | ⟨hasc, hair⟩
  · exact Or.inl hflat
  · exact Or.inr ⟨hasc, air_place_of_air hair h3⟩

/-- **`AirReadByEndpoint`, grounded.**  If placing a block at `C` cuts the edge
`p ~ q`, then `C` is one of the air cells read at an endpoint -- precisely,
`AirReadByEndpoint C p` or `AirReadByEndpoint C q`.  So the local over-approxima-
tion used earlier is exactly the concrete air-footprint of a move. -/
theorem step_air_footprint {w : World} {p q C : Pos} (h : w.Step p q)
    (hcut : ¬ (w.place C).Step p q) : AirReadByEndpoint C p ∨ AirReadByEndpoint C q := by
  by_contra hcon
  simp only [AirReadByEndpoint, not_or] at hcon
  obtain ⟨⟨hp, hpu, hpuu⟩, ⟨hq, hqu, _⟩⟩ := hcon
  exact hcut (step_place h (Ne.symm hp) (Ne.symm hpu) (Ne.symm hpuu)
    (Ne.symm hq) (Ne.symm hqu))

/-- **Edge survival, lifted to `moveGraph`.**  An (undirected) edge `p ~ q`
survives a placement at `C` whenever neither endpoint reads `C` as one of its air
cells -- the symmetric-closure form of `step_place`. -/
theorem moveGraph_place_adj {w : World} {C p q : Pos}
    (h : w.moveGraph.Adj p q)
    (hp : ¬ AirReadByEndpoint C p) (hq : ¬ AirReadByEndpoint C q) :
    (w.place C).moveGraph.Adj p q := by
  obtain ⟨hne, hor⟩ := (SimpleGraph.fromRel_adj w.Step p q).mp h
  simp only [AirReadByEndpoint, not_or] at hp hq
  obtain ⟨hp1, hp2, hp3⟩ := hp
  obtain ⟨hq1, hq2, hq3⟩ := hq
  refine (SimpleGraph.fromRel_adj (w.place C).Step p q).mpr ⟨hne, ?_⟩
  rcases hor with hpq | hqp
  · exact Or.inl (step_place hpq (Ne.symm hp1) (Ne.symm hp2) (Ne.symm hp3)
      (Ne.symm hq1) (Ne.symm hq2))
  · exact Or.inr (step_place hqp (Ne.symm hq1) (Ne.symm hq2) (Ne.symm hq3)
      (Ne.symm hp1) (Ne.symm hp2))

/-- Contrapositive of `moveGraph_place_adj`: if a placement at `C` cuts the edge
`p ~ q`, then an endpoint reads `C` as air (`EdgeReadsAir`). -/
theorem moveGraph_place_cut_reads_air {w : World} {C p q : Pos}
    (h : w.moveGraph.Adj p q) (hcut : ¬ (w.place C).moveGraph.Adj p q) :
    EdgeReadsAir C p q := by
  by_contra hcon
  rw [EdgeReadsAir, not_or] at hcon
  exact hcut (moveGraph_place_adj h hcon.1 hcon.2)

/-- **Placing the headroom cuts ascend moves.**  After placing a block at the
jump-headroom cell `D.up.up`, no ascend move out of `D` remains: every ascend to
`up (horiz D d)` needs `D.up.up` to be air, which the placement destroyed. -/
theorem ascend_cut {w : World} (D : Pos) (d : Pos.Dir) :
    ¬ (w.place (Pos.up (Pos.up D))).Step D (Pos.up (Pos.horiz D d)) := by
  rintro ⟨_, _, d', hd'⟩
  rcases hd' with hflat | ⟨_, hair⟩
  · apply_fun Pos.y at hflat
    simp only [Pos.up_y, Pos.horiz_y] at hflat
    omega
  · exact not_air_place_self w (Pos.up (Pos.up D)) hair

/-- **Placing `D.up.up` cuts some but not all of `D`'s edges.**  This is the
geometric subtlety the proof must respect: committing a block at the headroom cell
`D.up.up`

* keeps `D` a valid player position;
* preserves every flat move out of `D`;
* preserves every descend move out of `D` (the lower neighbor still ascends to
  `D`); yet
* destroys every ascend move out of `D`.

The flat and descend moves survive because their air-footprints avoid `D.up.up`,
while every ascend move reads exactly `D.up.up` as its jump headroom. -/
theorem place_headroom_cuts_ascend_only {w : World} (D : Pos) :
    (w.Valid D → (w.place (Pos.up (Pos.up D))).Valid D) ∧
    (∀ d, w.Step D (Pos.horiz D d) →
      (w.place (Pos.up (Pos.up D))).Step D (Pos.horiz D d)) ∧
    (∀ d, w.Step (Pos.down (Pos.horiz D d)) D →
      (w.place (Pos.up (Pos.up D))).Step (Pos.down (Pos.horiz D d)) D) ∧
    (∀ d, ¬ (w.place (Pos.up (Pos.up D))).Step D (Pos.up (Pos.horiz D d))) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hD
    exact valid_place_of_valid hD
      (Pos.ne_of_y_ne (by simp only [Pos.up_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y]; omega))
  · intro d h
    exact flatStep_place h
      (Pos.ne_of_y_ne (by simp only [Pos.up_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y, Pos.horiz_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y, Pos.horiz_y]; omega))
  · intro d h
    exact step_place h
      (Pos.ne_of_y_ne (by simp only [Pos.up_y, Pos.down_y, Pos.horiz_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y, Pos.down_y, Pos.horiz_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y, Pos.down_y, Pos.horiz_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y]; omega))
  · intro d
    exact ascend_cut D d

end World

/-! ## Tree counting -/

/--
The counting obstruction used in `proof_codex.md`, Section 5.

If the minimal fragments can be assigned to distinct branch vertices, but the
tree has at least two fewer branch vertices than minimal-fragment leaves, the
assumed configuration cannot exist.
-/
theorem branch_count_obstruction
    {Fragment Branch : Type*}
    [Fintype Fragment] [Fintype Branch]
    (chosenBladeBranch : Fragment → Branch)
    (branchInjective : Function.Injective chosenBladeBranch)
    (branchBound : Fintype.card Branch + 2 ≤ Fintype.card Fragment) :
    False := by
  have fragments_le_branches :
      Fintype.card Fragment ≤ Fintype.card Branch :=
    Fintype.card_le_of_injective chosenBladeBranch branchInjective
  omega

/--
Pure degree-count form of the tree leaf/branch bound.

If every vertex has positive degree and the degree sum is `2 * |V| - 2`, then
the number of degree-at-least-three branch vertices is at most the number of
degree-one leaves minus two.
-/
theorem degree_count_bound_from_sum
    {V : Type} [Fintype V]
    (degree : V → Nat)
    (degree_pos : ∀ v, 1 ≤ degree v)
    (sum_degree : (∑ v : V, (degree v : Int)) + 2 = 2 * (Fintype.card V : Int)) :
    Fintype.card {v : V // 3 ≤ degree v} + 2 ≤
      Fintype.card {v : V // degree v = 1} := by
  classical
  let leaf : V → Prop := fun v => degree v = 1
  let branch : V → Prop := fun v => 3 ≤ degree v
  have hpoint : ∀ v : V,
      (if branch v then (1 : Int) else 0) ≤
        (degree v : Int) - 2 + (if leaf v then (1 : Int) else 0) := by
    intro v
    dsimp [branch, leaf]
    by_cases hleaf : degree v = 1
    · simp [hleaf]
    · by_cases hbranch : 3 ≤ degree v
      · simp [hbranch, hleaf]
        omega
      · simp [hbranch, hleaf]
        have hp := degree_pos v
        omega
  have hsum := Finset.sum_le_sum (fun v _ => hpoint v) (s := (Finset.univ : Finset V))
  simp only [Finset.sum_add_distrib, Finset.sum_sub_distrib] at hsum
  have hbranchsum :
      (∑ v : V, (if branch v then (1 : Int) else 0)) =
        (Fintype.card {v : V // branch v} : Int) := by
    rw [Finset.sum_boole (R := Int) branch Finset.univ]
    simp [Fintype.card_subtype]
  have hleafsum :
      (∑ v : V, (if leaf v then (1 : Int) else 0)) =
        (Fintype.card {v : V // leaf v} : Int) := by
    rw [Finset.sum_boole (R := Int) leaf Finset.univ]
    simp [Fintype.card_subtype]
  have htwo : (∑ _v : V, (2 : Int)) = 2 * (Fintype.card V : Int) := by
    simp [mul_comm]
  rw [hbranchsum, hleafsum, htwo] at hsum
  have hsum_degree' : (∑ v : V, (degree v : Int)) = 2 * (Fintype.card V : Int) - 2 := by
    omega
  rw [hsum_degree'] at hsum
  change (Fintype.card {v : V // branch v} : Int) ≤
    2 * (Fintype.card V : Int) - 2 - 2 * (Fintype.card V : Int) +
      (Fintype.card {v : V // leaf v} : Int) at hsum
  have hint : (Fintype.card {v : V // branch v} : Int) + 2 ≤
      (Fintype.card {v : V // leaf v} : Int) := by
    omega
  exact_mod_cast hint

/--
Finite nontrivial tree form of the leaf/branch bound used by
`proof_codex.md`, Section 5.
-/
theorem tree_branch_count_bound
    {V : Type} [Fintype V] [Nontrivial V]
    (G : SimpleGraph V) [DecidableRel G.Adj]
    (hG : G.IsTree) :
    Fintype.card {v : V // 3 ≤ G.degree v} + 2 ≤
      Fintype.card {v : V // G.degree v = 1} := by
  classical
  refine degree_count_bound_from_sum (degree := fun v => G.degree v) ?pos ?sum
  · intro v
    exact Nat.succ_le_of_lt (hG.preconnected.degree_pos_of_nontrivial v)
  · have hsumNat : ∑ v : V, G.degree v = 2 * #G.edgeFinset :=
      G.sum_degrees_eq_twice_card_edges
    have hedge : #G.edgeFinset + 1 = Fintype.card V := hG.card_edgeFinset
    have hedgeInt : (#G.edgeFinset : Int) + 1 = (Fintype.card V : Int) := by
      exact_mod_cast hedge
    have hsumInt : (∑ v : V, (G.degree v : Int)) = 2 * (#G.edgeFinset : Int) := by
      exact_mod_cast hsumNat
    omega

/-! ## Abstract contradiction -/

/--
The abstract data left by the graph/tree part of the proof under the
contradictory assumption that every available work is a 3-splitter.

`Fragment` is the finite set `M` of inclusion-minimal abandoned live fragments.
`Work` is the finite set of available placements.  `Branch` is the set of
degree-at-least-three branch vertices in the minimal subtree spanning `M`.
-/
structure AbstractCounterexample where
  Fragment : Type
  Work : Type
  Branch : Type
  [fragmentFinite : Fintype Fragment]
  [workFinite : Fintype Work]
  [branchFinite : Fintype Branch]
  /-- `short A w` means `w`'s representative stance and normalized blade both
  lie in the minimal fragment `A`. -/
  short : Fragment → Work → Prop

  /-- A live work chosen for each minimal fragment. -/
  chosenWork : Fragment → Work

  /-- The branch vertex `b(w_A)` obtained from the chosen work for `A`. -/
  chosenBladeBranch : Fragment → Branch

  /--
  If no minimal fragment contains a short work, the map
  `A ↦ b(w_A)` is injective.  In the markdown proof this is Lemma 5
  plus distinct blades for distinct works.
  -/
  branchInjectiveIfNoShort :
    (∀ A w, ¬ short A w) → Function.Injective chosenBladeBranch

  /--
  A finite tree with `n` terminal leaves has at most `n - 2` branch vertices.
  Here the leaves are the contracted minimal fragments.  When the spanning
  object is represented as a nontrivial finite simple tree, this is supplied by
  `tree_branch_count_bound`.
  -/
  branchBound :
    Fintype.card Branch + 2 ≤ Fintype.card Fragment

  /--
  A short work inside a minimal fragment creates a strictly smaller abandoned
  live fragment, contradicting inclusion-minimality.
  -/
  shortContradictsMinimal :
    ∀ A w, short A w → False

attribute [instance] AbstractCounterexample.fragmentFinite
attribute [instance] AbstractCounterexample.workFinite
attribute [instance] AbstractCounterexample.branchFinite

/--
Formal version of the last two sections of `proof_codex.md`.

After the proof has built the blade tree and established the listed abstract
hypotheses, the contradictory "all works are 3-splitters" state is impossible.
-/
theorem no_abstract_counterexample (S : AbstractCounterexample) : False := by
  classical
  by_cases hShort : ∃ A : S.Fragment, ∃ w : S.Work, S.short A w
  · rcases hShort with ⟨A, w, hAw⟩
    exact S.shortContradictsMinimal A w hAw
  · have hNoShort : ∀ A w, ¬ S.short A w := by
      intro A w hAw
      exact hShort ⟨A, w, hAw⟩
    have hInjective : Function.Injective S.chosenBladeBranch :=
      S.branchInjectiveIfNoShort hNoShort
    exact branch_count_obstruction
      S.chosenBladeBranch
      hInjective
      S.branchBound

/-! ## Concrete tree-level contradiction -/

/--
Tree-level splitter data.  This is no longer allowed to assume the branch-count
inequality directly; it must exhibit an actual finite tree.

`Fragment` represents the inclusion-minimal abandoned live fragments.  The
field `fragmentLeaf` says that after contracting each minimal fragment, those
fragments are exactly the leaves of the finite tree.
-/
structure TreeCounterexample where
  Node : Type
  Work : Type
  Fragment : Type
  [nodeFinite : Fintype Node]
  [nodeNontrivial : Nontrivial Node]
  tree : SimpleGraph Node
  [adjDecidable : DecidableRel tree.Adj]
  tree_isTree : tree.IsTree
  [workFinite : Fintype Work]
  [fragmentFinite : Fintype Fragment]
  /-- `short A w`: `w`'s stance and blade both lie in minimal fragment `A`. -/
  short : Fragment → Work → Prop

  /--
  The branch vertex obtained from a live witness work for each minimal fragment,
  in the no-short case.  Its type already says it has degree at least three.
  -/
  chosenBladeBranch : Fragment → {v : Node // 3 ≤ tree.degree v}

  /--
  If there is no short work, distinct minimal fragments choose distinct branch
  vertices.  This is the tree-level form of one-stance-per-work plus distinct
  work blades.
  -/
  branchInjectiveIfNoShort :
    (∀ A w, ¬ short A w) → Function.Injective chosenBladeBranch

  /-- Minimal fragments are exactly the leaves of the contracted tree. -/
  fragmentLeaf : Fragment ≃ {v : Node // tree.degree v = 1}

  /--
  A short work inside a minimal fragment creates a strictly smaller abandoned
  live fragment, contradicting minimality.
  -/
  shortContradictsMinimal :
    ∀ A w, short A w → False

attribute [instance] TreeCounterexample.nodeFinite
attribute [instance] TreeCounterexample.nodeNontrivial
attribute [instance] TreeCounterexample.adjDecidable
attribute [instance] TreeCounterexample.workFinite
attribute [instance] TreeCounterexample.fragmentFinite

/--
The contradiction from an actual finite tree.  The branch/leaf inequality is
proved by `tree_branch_count_bound`, not assumed.
-/
theorem no_tree_counterexample (S : TreeCounterexample) : False := by
  classical
  by_cases hShort : ∃ A : S.Fragment, ∃ w : S.Work, S.short A w
  · rcases hShort with ⟨A, w, hAw⟩
    exact S.shortContradictsMinimal A w hAw
  · have hNoShort : ∀ A w, ¬ S.short A w := by
      intro A w hAw
      exact hShort ⟨A, w, hAw⟩
    have hInjective : Function.Injective S.chosenBladeBranch :=
      S.branchInjectiveIfNoShort hNoShort
    have hBranchBoundLeaves :
        Fintype.card {v : S.Node // 3 ≤ S.tree.degree v} + 2 ≤
          Fintype.card {v : S.Node // S.tree.degree v = 1} :=
      tree_branch_count_bound S.tree S.tree_isTree
    have hLeafCard :
        Fintype.card {v : S.Node // S.tree.degree v = 1} = Fintype.card S.Fragment := by
      exact Fintype.card_congr S.fragmentLeaf.symm
    have hBranchBound :
        Fintype.card {v : S.Node // 3 ≤ S.tree.degree v} + 2 ≤ Fintype.card S.Fragment := by
      simpa [hLeafCard] using hBranchBoundLeaves
    exact branch_count_obstruction
      S.chosenBladeBranch
      hInjective
      hBranchBound

/-! ## Decomposed tree splitter semantics -/

/-- A work is short in a fragment exactly when its stance and normalized blade
both lie in that fragment. -/
def TreeShort
    {Node Work Fragment : Type}
    (stanceNode : Work → Node)
    (bladeNode : Work → Node)
    (contains : Fragment → Set Node)
    (A : Fragment) (w : Work) : Prop :=
  stanceNode w ∈ contains A ∧ bladeNode w ∈ contains A

/--
Tree-level splitter semantics, split into smaller inputs that mirror the
markdown proof more closely than `TreeCounterexample`.

This structure is still a tree-level semantic object: it does not construct the
block-cut tree from the original navmesh.  It does, however, make the exact
remaining obligations explicit and proves the final counting contradiction from
them without any project-specific Lean axiom.
-/
structure TreeSplitterSemantics where
  Node : Type
  Work : Type
  Fragment : Type
  [nodeFinite : Fintype Node]
  [nodeNontrivial : Nontrivial Node]
  tree : SimpleGraph Node
  [adjDecidable : DecidableRel tree.Adj]
  tree_isTree : tree.IsTree
  [workFinite : Fintype Work]
  [fragmentFinite : Fintype Fragment]
  /-- The tree node carrying the single current stance for a work. -/
  stanceNode : Work → Node
  /-- The normalized blade node for a work. -/
  bladeNode : Work → Node
  /-- Distinct works have distinct normalized blades. -/
  bladeNode_injective : Function.Injective bladeNode

  /-- Membership of a tree node in a minimal abandoned live fragment. -/
  contains : Fragment → Set Node
  /-- The work chosen to witness that a minimal fragment is live. -/
  chosenWork : Fragment → Work
  /-- The chosen live work's one stance lies in that fragment. -/
  chosenStance_mem : ∀ A : Fragment, stanceNode (chosenWork A) ∈ contains A
  /-- Minimal fragments are disjoint. -/
  fragments_disjoint :
    ∀ {A B : Fragment}, A ≠ B → Disjoint (contains A) (contains B)

  /--
  In the no-short case, the chosen live work for each fragment supplies a
  degree-at-least-three branch vertex.
  -/
  branchOfNoShort :
    (∀ A w, ¬ TreeShort stanceNode bladeNode contains A w) →
      Fragment → {v : Node // 3 ≤ tree.degree v}
  /-- That branch vertex is the normalized blade of the chosen live work. -/
  branchOfNoShort_blade :
    ∀ (hNoShort : ∀ A w, ¬ TreeShort stanceNode bladeNode contains A w) (A : Fragment),
      (branchOfNoShort hNoShort A : Node) = bladeNode (chosenWork A)

  /-- Minimal fragments are exactly the leaves of the contracted spanning tree. -/
  fragmentLeaf : Fragment ≃ {v : Node // tree.degree v = 1}

  /--
  `ProperSubfragment B A` means the abandoned fragment `B` is a strict smaller
  member of the abandoned-fragment family than the minimal fragment `A`.
  -/
  ProperSubfragment : Fragment → Fragment → Prop
  /-- A short work creates a smaller abandoned live fragment. -/
  smallerOfShort :
    ∀ A w, TreeShort stanceNode bladeNode contains A w → ∃ B : Fragment, ProperSubfragment B A
  /-- The fragments indexed here are inclusion-minimal. -/
  minimal : ∀ A B : Fragment, ¬ ProperSubfragment B A

attribute [instance] TreeSplitterSemantics.nodeFinite
attribute [instance] TreeSplitterSemantics.nodeNontrivial
attribute [instance] TreeSplitterSemantics.adjDecidable
attribute [instance] TreeSplitterSemantics.workFinite
attribute [instance] TreeSplitterSemantics.fragmentFinite

namespace TreeSplitterSemantics

/-- `short A w`: `w`'s stance and blade both lie in minimal fragment `A`. -/
def short (S : TreeSplitterSemantics) (A : S.Fragment) (w : S.Work) : Prop :=
  TreeShort S.stanceNode S.bladeNode S.contains A w

/-- One stance per work plus disjoint fragments makes the chosen live work injective. -/
theorem chosenWork_injective (S : TreeSplitterSemantics) :
    Function.Injective S.chosenWork := by
  intro A B hwork
  by_contra hne
  have hdisj := S.fragments_disjoint hne
  have hA : S.stanceNode (S.chosenWork A) ∈ S.contains A :=
    S.chosenStance_mem A
  have hB : S.stanceNode (S.chosenWork A) ∈ S.contains B := by
    simpa [hwork] using S.chosenStance_mem B
  exact (Set.disjoint_left.mp hdisj hA) hB

/-- Under the no-short hypothesis, fragment-to-branch is injective. -/
theorem branch_injective_if_no_short (S : TreeSplitterSemantics)
    (hNoShort : ∀ A w, ¬ S.short A w) :
    Function.Injective (S.branchOfNoShort hNoShort) := by
  intro A B hbranch
  apply S.chosenWork_injective
  apply S.bladeNode_injective
  have hA := S.branchOfNoShort_blade hNoShort A
  have hB := S.branchOfNoShort_blade hNoShort B
  calc
    S.bladeNode (S.chosenWork A)
        = (S.branchOfNoShort hNoShort A : S.Node) := hA.symm
    _ = (S.branchOfNoShort hNoShort B : S.Node) := congrArg Subtype.val hbranch
    _ = S.bladeNode (S.chosenWork B) := hB

/-- Minimality turns any short work into an immediate contradiction. -/
theorem shortContradictsMinimal (S : TreeSplitterSemantics) :
    ∀ A w, S.short A w → False := by
  intro A w hshort
  rcases S.smallerOfShort A w hshort with ⟨B, hBA⟩
  exact S.minimal A B hBA

/-- Package the decomposed semantic inputs into the older compact tree counterexample. -/
def toTreeCounterexample (S : TreeSplitterSemantics) : TreeCounterexample where
  Node := S.Node
  Work := S.Work
  Fragment := S.Fragment
  nodeFinite := S.nodeFinite
  nodeNontrivial := S.nodeNontrivial
  tree := S.tree
  adjDecidable := S.adjDecidable
  tree_isTree := S.tree_isTree
  workFinite := S.workFinite
  fragmentFinite := S.fragmentFinite
  short := S.short
  chosenBladeBranch :=
    S.branchOfNoShort (fun A w hshort => S.shortContradictsMinimal A w hshort)
  branchInjectiveIfNoShort := fun hNoShort => S.branch_injective_if_no_short hNoShort
  fragmentLeaf := S.fragmentLeaf
  shortContradictsMinimal := S.shortContradictsMinimal

/-- The full tree-level contradiction from explicit tree splitter semantics. -/
theorem no_tree_splitter_semantics (S : TreeSplitterSemantics) : False :=
  no_tree_counterexample S.toTreeCounterexample

end TreeSplitterSemantics

/-! ## Component-level splitter definition -/

/-- A connected component is live if it contains the single representative
stance of some pending work other than the work just committed. -/
def GraphComponentLive
    {V Work : Type}
    (G : SimpleGraph V)
    (stanceVertex : Work → V)
    (committed : Work)
    (C : G.ConnectedComponent) : Prop :=
  ∃ v : Work, v ≠ committed ∧ stanceVertex v ∈ C.supp

/-- A live component is abandoned when it is not the kept/player component. -/
def GraphAbandonedComponent
    {V Work : Type}
    (G : SimpleGraph V)
    (stanceVertex : Work → V)
    (committed : Work)
    (kept : G.ConnectedComponent)
    (C : G.ConnectedComponent) : Prop :=
  C ≠ kept ∧ GraphComponentLive G stanceVertex committed C

/--
Graph-level 3-splitter definition: after a commit, there are at least two
distinct abandoned live connected components.

For the real planner graph, `G` should be the post-commit navmesh and `kept`
should be the component containing the player/stub.  `OriginalState.isThreeSplitter`
below uses the conservative blade-cut graph as `G`; the remaining bridge proves
that this conservative definition is incompatible with all works splitting.
-/
def GraphThreeSplitter
    {V Work : Type}
    (G : SimpleGraph V)
    (stanceVertex : Work → V)
    (committed : Work)
    (kept : G.ConnectedComponent) : Prop :=
  ∃ C₁ C₂ : G.ConnectedComponent,
    C₁ ≠ C₂ ∧
      GraphAbandonedComponent G stanceVertex committed kept C₁ ∧
      GraphAbandonedComponent G stanceVertex committed kept C₂

/-- **Refinement transfer for the 3-splitter property.**  If `H ≤ G` and committing
`committed` is a graph 3-splitter on `G` (taking `kept` to be the `G`-component of
the committed stance), then it is a 3-splitter on the coarser-cut graph `H` too
(taking `kept` to be the `H`-component of that stance).

Deleting *more* edges (`H`) only refines the connectivity partition, so two distinct
abandoned live `G`-components yield two distinct abandoned live `H`-components --
witnessed by the very other-work stances that made them live.  The three facts
"distinct", "not the kept side", and "live" each follow from `H.Reachable ⟹
G.Reachable` (`Reachable.mono hHG`): two stances separated in `G` are *a fortiori*
separated in `H`, and a stance unreachable from the committed one in `G` is
unreachable from it in `H`. -/
theorem GraphThreeSplitter.mono_le {V Work : Type} {H G : SimpleGraph V} (hHG : H ≤ G)
    {stanceVertex : Work → V} {committed : Work}
    (h : GraphThreeSplitter G stanceVertex committed
      (G.connectedComponentMk (stanceVertex committed))) :
    GraphThreeSplitter H stanceVertex committed
      (H.connectedComponentMk (stanceVertex committed)) := by
  obtain ⟨C₁, C₂, hCne,
    ⟨hC₁kept, v₁, hv₁, hv₁mem⟩, ⟨hC₂kept, v₂, hv₂, hv₂mem⟩⟩ := h
  rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hv₁mem hv₂mem
  refine ⟨H.connectedComponentMk (stanceVertex v₁),
          H.connectedComponentMk (stanceVertex v₂), ?_,
          ⟨?_, v₁, hv₁, ?_⟩, ⟨?_, v₂, hv₂, ?_⟩⟩
  · intro hD
    rw [SimpleGraph.ConnectedComponent.eq] at hD
    apply hCne
    rw [← hv₁mem, ← hv₂mem, SimpleGraph.ConnectedComponent.eq]
    exact hD.mono hHG
  · intro hD
    rw [SimpleGraph.ConnectedComponent.eq] at hD
    apply hC₁kept
    rw [← hv₁mem, SimpleGraph.ConnectedComponent.eq]
    exact hD.mono hHG
  · exact (SimpleGraph.ConnectedComponent.mem_supp_iff _ _).mpr rfl
  · intro hD
    rw [SimpleGraph.ConnectedComponent.eq] at hD
    apply hC₂kept
    rw [← hv₂mem, SimpleGraph.ConnectedComponent.eq]
    exact hD.mono hHG
  · exact (SimpleGraph.ConnectedComponent.mem_supp_iff _ _).mpr rfl

/-! ## Original state and graph-reduction bridge -/

/--
Original-style input state.  These are intended to be world/planner facts, not
facts invented by the proof.

`stanceVertex : Work → Vertex` is the one-stance-per-work planner spec: each
pending work contributes exactly one current navmesh vertex to liveness.
-/
structure OriginalState where
  world : World

  /-- Finite current navmesh vertices. -/
  Vertex : Type
  [vertexFinite : Fintype Vertex]
  graph : SimpleGraph Vertex
  [adjDecidable : DecidableRel graph.Adj]
  pos : Vertex → Pos
  pos_injective : Function.Injective pos
  vertex_valid : ∀ v : Vertex, world.Valid (pos v)
  /-- **The navmesh is grounded in air/solid.**  An edge is exactly a primitive
  movement (`World.Step`, symmetrized): the navmesh is the world's `moveGraph`
  pulled back along the coordinate embedding.  This replaces the previously
  *assumed* `edge_slot`/`edge_slot_unique` fields -- they are now derived. -/
  grounded : ∀ {u v : Vertex}, graph.Adj u v ↔ world.moveGraph.Adj (pos u) (pos v)
  graph_connected : graph.Connected

  /-- Pending works are counted by block position. -/
  Work : Type
  [workFinite : Fintype Work]
  block : Work → Pos
  work_ext : ∀ w₁ w₂ : Work, block w₁ = block w₂ → w₁ = w₂
  /-- The single current representative stance for this work. -/
  stanceVertex : Work → Vertex
  /-- The current normalized blade vertex for this work. -/
  blade : Work → Vertex
  /-- The blade vertex is one of `{block, block.down, block.down.down}`. -/
  blade_candidate : ∀ w : Work, BladeCandidate (block w) (pos (blade w))
  eligible : Pos → Prop
  work_eligible : ∀ w : Work, eligible (block w)
  frozen : FrozenInvariant eligible

attribute [instance] OriginalState.vertexFinite
attribute [instance] OriginalState.adjDecidable
attribute [instance] OriginalState.workFinite

namespace OriginalState

theorem verticalUnlock (S : OriginalState) : VerticalUnlockInvariant S.eligible :=
  frozen_implies_verticalUnlock S.frozen

/-- Local physics plus frozen ordering gives injective work blades. -/
theorem sameBlade_sameWork (S : OriginalState) {w₁ w₂ : S.Work} {D : Pos}
    (h₁ : BladeCandidate (S.block w₁) D)
    (h₂ : BladeCandidate (S.block w₂) D) : w₁ = w₂ := by
  apply S.work_ext
  exact same_blade_same_work (S.verticalUnlock)
    (S.work_eligible w₁) (S.work_eligible w₂) h₁ h₂

/-- **`edge_slot`, derived.**  Every navmesh edge occupies one horizontal cardinal
slot -- because it is a primitive movement (`World.moveGraph_adj_slot`). -/
theorem edge_slot (S : OriginalState) {u v : S.Vertex} (h : S.graph.Adj u v) :
    ∃ d : Pos.Dir, HorizontalSlot (S.pos u) (S.pos v) d :=
  World.moveGraph_adj_slot (S.grounded.mp h)

/-- **`edge_slot_unique`, derived.**  A cardinal slot at a vertex carries at most
one edge -- from `World.moveGraph_slot_unique` and injectivity of `pos`. -/
theorem edge_slot_unique (S : OriginalState) {u v₁ v₂ : S.Vertex} {d : Pos.Dir}
    (h₁ : S.graph.Adj u v₁) (h₂ : S.graph.Adj u v₂)
    (hs₁ : HorizontalSlot (S.pos u) (S.pos v₁) d)
    (hs₂ : HorizontalSlot (S.pos u) (S.pos v₂) d) : v₁ = v₂ :=
  S.pos_injective
    (World.moveGraph_slot_unique (S.grounded.mp h₁) (S.grounded.mp h₂) hs₁ hs₂)

/-- The current navmesh has degree at most four at every vertex. -/
theorem degree_le_four (S : OriginalState) (u : S.Vertex) : S.graph.degree u ≤ 4 :=
  degree_le_four_of_unique_cardinal_slots S.graph S.pos u
    (fun h => S.edge_slot h)
    (fun h₁ h₂ hs₁ hs₂ => S.edge_slot_unique h₁ h₂ hs₁ hs₂)

def stance (S : OriginalState) (w : S.Work) : Pos :=
  S.pos (S.stanceVertex w)

/-- Distinct works have distinct normalized blade vertices. -/
theorem blade_injective (S : OriginalState) : Function.Injective S.blade := by
  intro w₁ w₂ hblade
  exact S.sameBlade_sameWork
    (D := S.pos (S.blade w₁))
    (S.blade_candidate w₁)
    (by simpa [hblade] using S.blade_candidate w₂)

/-- Conservative old-edge graph after committing `w`: all old edges incident to
the blade are removed.  The blade vertex remains as an isolated old vertex, so
the destroyed jump/blade component is easy to exclude. -/
def cutGraph (S : OriginalState) (w : S.Work) : SimpleGraph S.Vertex :=
  S.graph.deleteIncidenceSet (S.blade w)

/-- The **real** post-commit navmesh: the world with the block cell `block w` now
solid (`World.place`), its `moveGraph` pulled back along the coordinate embedding.
This is the actual graph the planner sees after committing `w`; `cutGraph` is its
conservative over-approximation. -/
def committedGraph (S : OriginalState) (w : S.Work) : SimpleGraph S.Vertex :=
  SimpleGraph.comap S.pos (S.world.place (S.block w)).moveGraph

/-- **Soundness of the conservative blade cut.**  Every edge that survives the
conservative cut also survives the real commit, i.e. `cutGraph w ≤ committedGraph w`.
Equivalently: committing `w` can only destroy navmesh edges incident to the blade
vertex.  This is the localization the grounding section makes precise -- by
`World.moveGraph_place_adj` an edge dies only if an endpoint reads `block w` as
air, and by `affected_edge_incident_to_blade` (via the unique valid blade
candidate) any such endpoint *is* the blade vertex. -/
theorem cutGraph_le_committedGraph (S : OriginalState) (w : S.Work) :
    S.cutGraph w ≤ S.committedGraph w := by
  intro u v hadj
  simp only [cutGraph, SimpleGraph.deleteIncidenceSet_adj] at hadj
  obtain ⟨hG, hu, hv⟩ := hadj
  change (S.world.place (S.block w)).moveGraph.Adj (S.pos u) (S.pos v)
  refine World.moveGraph_place_adj (S.grounded.mp hG) ?_ ?_
  · intro hread
    exact hu (S.pos_injective (valid_bladeCandidate_unique (S.vertex_valid u)
      (S.vertex_valid (S.blade w)) (airRead_bladeCandidate hread) (S.blade_candidate w)))
  · intro hread
    exact hv (S.pos_injective (valid_bladeCandidate_unique (S.vertex_valid v)
      (S.vertex_valid (S.blade w)) (airRead_bladeCandidate hread) (S.blade_candidate w)))

/-- Reachability transfers from the conservative cut up to the real commit. -/
theorem committedGraph_reachable_of_cut (S : OriginalState) (w : S.Work)
    {u v : S.Vertex} (h : (S.cutGraph w).Reachable u v) :
    (S.committedGraph w).Reachable u v :=
  h.mono (S.cutGraph_le_committedGraph w)

/-- The planner-facing direction: anything the **real** commit separates, the
conservative blade cut separates too.  So a vertex abandoned by the real commit is
abandoned by the conservative cut -- the implication `real 3-splitter ⟹
conservative 3-splitter` at the reachability level. -/
theorem cut_not_reachable_of_committed (S : OriginalState) (w : S.Work)
    {u v : S.Vertex} (h : ¬ (S.committedGraph w).Reachable u v) :
    ¬ (S.cutGraph w).Reachable u v :=
  fun hc => h (S.committedGraph_reachable_of_cut w hc)

/-- Connected components after the conservative blade cut. -/
abbrev CutComponent (S : OriginalState) (w : S.Work) :=
  (S.cutGraph w).ConnectedComponent

/-- The component containing `w`'s representative stance: the kept/player side
in the conservative over-count. -/
def keptComponent (S : OriginalState) (w : S.Work) : S.CutComponent w :=
  (S.cutGraph w).connectedComponentMk (S.stanceVertex w)

/-- A post-cut component is live if it contains some other pending work's single
representative stance. -/
def componentLive (S : OriginalState) (w : S.Work) (C : S.CutComponent w) : Prop :=
  GraphComponentLive (S.cutGraph w) S.stanceVertex w C

/-- Conservative abandoned live component for `w`: live, and not the kept side. -/
def abandonedComponent (S : OriginalState) (w : S.Work) (C : S.CutComponent w) : Prop :=
  GraphAbandonedComponent (S.cutGraph w) S.stanceVertex w (S.keptComponent w) C

/-- A work is short in a post-cut component if its representative stance and
normalized blade vertex both lie in that component. -/
def shortInComponent (S : OriginalState) (C : Set S.Vertex) (w : S.Work) : Prop :=
  S.stanceVertex w ∈ C ∧ S.blade w ∈ C

/--
Concrete conservative 3-splitter definition used in this file.

Committing `w` is a 3-splitter if the old-edge blade cut has at least two
distinct abandoned live components.  This is the `H`/tree over-count from the
markdown proof; proving that the real post-commit splitter predicate implies
this conservative predicate is part of the remaining graph-reduction bridge.
-/
def isThreeSplitter (S : OriginalState) (w : S.Work) : Prop :=
  GraphThreeSplitter (S.cutGraph w) S.stanceVertex w (S.keptComponent w)

theorem isThreeSplitter_has_two_live_components (S : OriginalState) {w : S.Work}
    (h : S.isThreeSplitter w) :
    ∃ C₁ C₂ : S.CutComponent w,
      C₁ ≠ C₂ ∧ S.componentLive w C₁ ∧ S.componentLive w C₂ := by
  rcases h with ⟨C₁, C₂, hne, hC₁, hC₂⟩
  exact ⟨C₁, C₂, hne, hC₁.2, hC₂.2⟩

theorem abandonedComponent_not_kept (S : OriginalState) {w : S.Work}
    {C : S.CutComponent w} (hC : S.abandonedComponent w C) :
    C ≠ S.keptComponent w :=
  hC.1

theorem abandonedComponent_live (S : OriginalState) {w : S.Work}
    {C : S.CutComponent w} (hC : S.abandonedComponent w C) :
    S.componentLive w C :=
  hC.2

/--
The two live components in the conservative splitter definition are witnessed by
two distinct other works.  This is where one-stance-per-work starts doing real
work at the component level: one stance vertex cannot live in two different
connected components.
-/
theorem isThreeSplitter_has_two_distinct_live_works (S : OriginalState) {w : S.Work}
    (h : S.isThreeSplitter w) :
    ∃ v₁ v₂ : S.Work, v₁ ≠ w ∧ v₂ ≠ w ∧ v₁ ≠ v₂ := by
  rcases h with ⟨C₁, C₂, hCne, hC₁, hC₂⟩
  rcases hC₁.2 with ⟨v₁, hv₁w, hv₁C₁⟩
  rcases hC₂.2 with ⟨v₂, hv₂w, hv₂C₂⟩
  refine ⟨v₁, v₂, hv₁w, hv₂w, ?_⟩
  intro hv
  apply hCne
  exact ConnectedComponent.eq_of_common_vertex hv₁C₁ (by simpa [hv] using hv₂C₂)

theorem not_isThreeSplitter_of_subsingleton_work (S : OriginalState)
    [Subsingleton S.Work] (w : S.Work) :
    ¬ S.isThreeSplitter w := by
  intro h
  rcases S.isThreeSplitter_has_two_distinct_live_works h with ⟨v₁, _v₂, hv₁w, _hv₂w, _hne⟩
  exact hv₁w (Subsingleton.elim v₁ w)

/-- The kept/player component in the **real** post-commit navmesh. -/
def realKeptComponent (S : OriginalState) (w : S.Work) :
    (S.committedGraph w).ConnectedComponent :=
  (S.committedGraph w).connectedComponentMk (S.stanceVertex w)

/-- **Real** 3-splitter: the actual post-commit navmesh `committedGraph` has at
least two distinct abandoned live components.  This is the predicate stated against
the true planner graph, not the conservative over-count. -/
def realThreeSplitter (S : OriginalState) (w : S.Work) : Prop :=
  GraphThreeSplitter (S.committedGraph w) S.stanceVertex w (S.realKeptComponent w)

/-- **The planner-facing bridge, completed at the component level.**  A real
3-splitter is a conservative 3-splitter.  The conservative blade cut deletes a
superset of the real commit's edges (`cutGraph_le_committedGraph`), so by the
refinement-transfer lemma `GraphThreeSplitter.mono_le` the two real abandoned live
components refine into two conservative ones.  Consequently "every work is a real
3-splitter" entails "every work is a conservative 3-splitter", which the tree
counting argument refutes -- so the real planner cannot make every work a
3-splitter either. -/
theorem isThreeSplitter_of_real (S : OriginalState) (w : S.Work)
    (h : S.realThreeSplitter w) : S.isThreeSplitter w :=
  GraphThreeSplitter.mono_le (S.cutGraph_le_committedGraph w) h

end OriginalState

/-! ## Tree betweenness

This section formalizes the combinatorial core of `proof_codex.md` §4-§6 (equally
`proof_claude.md` §12.3-§12.5) on an arbitrary finite tree, replacing what were
previously assumed fields of `TreeSplitterSemantics`.

The single primitive is `Between`: `b` lies on the unique tree path from `x` to
`y`.  In a tree the path is unique, so this is a well-defined ternary relation,
and the cut/component reasoning the markdown does by hand becomes membership
reasoning about path supports.  A "side of a blade `b`" (a component of `T - b`)
is recovered as `Side b r = {x | ¬ Between x b r}` (the vertices reachable from a
representative `r` without crossing `b`). -/

namespace TreeBetween

variable {V : Type*} {T : SimpleGraph V}

/-- The unique tree path from `x` to `y`, as a walk. -/
noncomputable def treeWalk (hT : T.IsTree) (x y : V) : T.Walk x y :=
  Classical.choose (hT.existsUnique_path x y)

theorem treeWalk_isPath (hT : T.IsTree) (x y : V) : (treeWalk hT x y).IsPath :=
  (Classical.choose_spec (hT.existsUnique_path x y)).1

theorem treeWalk_unique (hT : T.IsTree) {x y : V} (q : T.Walk x y) (hq : q.IsPath) :
    q = treeWalk hT x y :=
  (Classical.choose_spec (hT.existsUnique_path x y)).2 q hq

/-- `Between x b y`: the vertex `b` lies on the unique tree path from `x` to `y`. -/
def Between (hT : T.IsTree) (x b y : V) : Prop :=
  b ∈ (treeWalk hT x y).support

theorem between_left (hT : T.IsTree) (x y : V) : Between hT x x y := by
  exact (treeWalk hT x y).start_mem_support

theorem between_right (hT : T.IsTree) (x y : V) : Between hT x y y := by
  exact (treeWalk hT x y).end_mem_support

theorem treeWalk_reverse (hT : T.IsTree) (x y : V) :
    (treeWalk hT y x).reverse = treeWalk hT x y :=
  (treeWalk_unique hT _ ((treeWalk_isPath hT y x).reverse)).symm ▸ rfl

theorem between_symm (hT : T.IsTree) {x b y : V} (h : Between hT x b y) :
    Between hT y b x := by
  have : b ∈ (treeWalk hT y x).reverse.support := by
    rw [treeWalk_reverse]; exact h
  rwa [SimpleGraph.Walk.support_reverse, List.mem_reverse] at this

theorem treeWalk_self (hT : T.IsTree) (x : V) : treeWalk hT x x = SimpleGraph.Walk.nil :=
  (treeWalk_unique hT SimpleGraph.Walk.nil SimpleGraph.Walk.IsPath.nil).symm

theorem between_self (hT : T.IsTree) {x b : V} : Between hT x b x ↔ b = x := by
  unfold Between
  rw [treeWalk_self]
  simp

/-- The unique tree path through a midpoint `m` is the concatenation of the two
sub-paths.  Because the result is *the* unique path, the concatenation is
automatically itself a path -- no internal-disjointness argument is needed. -/
theorem treeWalk_append (hT : T.IsTree) {x m y : V} (h : Between hT x m y) :
    (treeWalk hT x m).append (treeWalk hT m y) = treeWalk hT x y := by
  classical
  have hm : m ∈ (treeWalk hT x y).support := h
  have ht : (treeWalk hT x y).takeUntil m hm = treeWalk hT x m :=
    treeWalk_unique hT _ ((treeWalk_isPath hT x y).takeUntil hm)
  have hd : (treeWalk hT x y).dropUntil m hm = treeWalk hT m y :=
    treeWalk_unique hT _ ((treeWalk_isPath hT x y).dropUntil hm)
  rw [← ht, ← hd]
  exact SimpleGraph.Walk.take_spec _ hm

/-- Betweenness splits at any midpoint of the path: a vertex on `[x,y]` is on
`[x,m]` or on `[m,y]`, when `m` itself is on `[x,y]`. -/
theorem between_split (hT : T.IsTree) {x m y : V} (h : Between hT x m y) (b : V) :
    Between hT x b y ↔ Between hT x b m ∨ Between hT m b y := by
  unfold Between
  rw [← treeWalk_append hT h, SimpleGraph.Walk.mem_support_append_iff]

/-- Any walk in `T - a` starting away from `a` never visits `a`. -/
theorem deleteIncidenceSet_support_avoid {a : V} :
    ∀ {x y : V} (W : (T.deleteIncidenceSet a).Walk x y), x ≠ a → a ∉ W.support := by
  intro x y W
  induction W with
  | nil => intro hx; simpa using hx.symm
  | cons hadj p ih =>
      intro hx
      rw [SimpleGraph.Walk.support_cons, List.mem_cons, not_or]
      exact ⟨fun h => hx h.symm, ih (SimpleGraph.deleteIncidenceSet_adj.mp hadj).2.2⟩

/-- **Cut/path bridge.**  For vertices `x, y` distinct from `a`, the two are
connected in `T - a` (same component / side of the cut) iff `a` is *not* on the
unique tree path between them.  This is what lets the component reasoning of the
markdown proof be done as betweenness reasoning. -/
theorem cutReach_iff_not_between (hT : T.IsTree) {a x y : V} (hx : x ≠ a) :
    (T.deleteIncidenceSet a).Reachable x y ↔ ¬ Between hT x a y := by
  classical
  constructor
  · rintro ⟨W⟩
    have havoid : a ∉ W.support := deleteIncidenceSet_support_avoid W hx
    have hp : ∀ e ∈ W.edges, e ∈ T.edgeSet := fun e he =>
      (SimpleGraph.edgeSet_subset_edgeSet.mpr (SimpleGraph.deleteIncidenceSet_le T a))
        (W.edges_subset_edgeSet he)
    have hsupp : (W.transfer T hp).support = W.support := W.support_transfer hp
    have htp : ((W.transfer T hp).toPath : T.Walk x y) = treeWalk hT x y :=
      treeWalk_unique hT _ (W.transfer T hp).toPath.2
    intro hbtw
    unfold Between at hbtw
    rw [← htp] at hbtw
    have hmem : a ∈ (W.transfer T hp).support :=
      SimpleGraph.Walk.support_toPath_subset_support _ hbtw
    rw [hsupp] at hmem
    exact havoid hmem
  · intro hbtw
    refine ⟨(treeWalk hT x y).transfer (T.deleteIncidenceSet a) ?_⟩
    intro e he
    induction e using Sym2.ind with
    | _ p q =>
      have hadj : T.Adj p q := (treeWalk hT x y).adj_of_mem_edges he
      have hps : p ∈ (treeWalk hT x y).support :=
        (treeWalk hT x y).fst_mem_support_of_mem_edges he
      have hqs : q ∈ (treeWalk hT x y).support :=
        (treeWalk hT x y).snd_mem_support_of_mem_edges he
      rw [SimpleGraph.mem_edgeSet, SimpleGraph.deleteIncidenceSet_adj]
      exact ⟨hadj, fun h => hbtw (h ▸ hps), fun h => hbtw (h ▸ hqs)⟩

/-- If `v` is on the path `x → u`, then `u` is not on the initial segment `x → v`.
The basic "the path does not double back" fact, from path support uniqueness. -/
theorem between_notMem (hT : T.IsTree) {x v u : V} (h : Between hT x v u) (huv : u ≠ v) :
    ¬ Between hT x u v := by
  classical
  have hw : v ∈ (treeWalk hT x u).support := h
  have htake : (treeWalk hT x u).takeUntil v hw = treeWalk hT x v :=
    treeWalk_unique hT _ ((treeWalk_isPath hT x u).takeUntil hw)
  have hnot :=
    SimpleGraph.Walk.endpoint_notMem_support_takeUntil (treeWalk_isPath hT x u) hw huv
  rw [htake] at hnot
  exact hnot

/-- **Nesting core (codex Lemma 2 / proof_claude L2), betweenness form.**
If `u` separates `v` from `w`, and `v` is on the path `x → u`, then `u` is on
the path `x → w`.  Proved through the reachability bridge, so that transitivity
of "reachable while avoiding `u`" does the work. -/
theorem between_nest (hT : T.IsTree) {v u w x : V} (hvu : v ≠ u) (hxu : x ≠ u)
    (hvuw : Between hT v u w) (hxvu : Between hT x v u) : Between hT x u w := by
  classical
  by_contra hcon
  have hxw : (T.deleteIncidenceSet u).Reachable x w := (cutReach_iff_not_between hT hxu).mpr hcon
  have hxv : (T.deleteIncidenceSet u).Reachable x v :=
    (cutReach_iff_not_between hT hxu).mpr (between_notMem hT hxvu hvu.symm)
  have hvw : (T.deleteIncidenceSet u).Reachable v w := hxv.symm.trans hxw
  exact (cutReach_iff_not_between hT hvu).mp hvw hvuw

/-! ### Sides (components of `T - blade`)

`Side hT a r` is the connected component of `T - a` containing the representative
`r`; equivalently (for `r ≠ a`) the set of vertices `x` with `a` not on the path
`x → r`.  These are the "abandoned/kept fragments" of the markdown proof. -/

/-- The side (component of `T - a`) containing representative `r`.  This needs
only the graph, not tree-ness. -/
def Side (T : SimpleGraph V) (a r : V) : Set V := {x | (T.deleteIncidenceSet a).Reachable x r}

theorem deleteIncidenceSet_reach_blade {a r : V}
    (h : (T.deleteIncidenceSet a).Reachable a r) : a = r := by
  obtain ⟨W⟩ := h
  cases W with
  | nil => rfl
  | cons hadj _ => exact absurd rfl (SimpleGraph.deleteIncidenceSet_adj.mp hadj).2.1

theorem mem_side_iff_not_between (hT : T.IsTree) {a r : V} (hr : r ≠ a) {x : V} :
    x ∈ Side T a r ↔ ¬ Between hT x a r := by
  by_cases hx : x = a
  · rw [hx]; simp only [Side, Set.mem_setOf_eq]
    exact ⟨fun hreach => absurd hreach (fun h => hr (deleteIncidenceSet_reach_blade h).symm),
           fun h => absurd (between_left hT a r) h⟩
  · exact cutReach_iff_not_between hT hx

theorem self_mem_side (a r : V) : r ∈ Side T a r :=
  SimpleGraph.Reachable.refl r

theorem blade_notMem_side (hT : T.IsTree) {a r : V} (hr : r ≠ a) : a ∉ Side T a r := by
  rw [mem_side_iff_not_between hT hr]
  exact fun h => h (between_left hT a r)

theorem side_eq_of_reach {a r r' : V}
    (h : (T.deleteIncidenceSet a).Reachable r r') : Side T a r = Side T a r' := by
  ext x
  exact ⟨fun hx => hx.trans h, fun hx => hx.trans h.symm⟩

/-- `deleteIncidenceSet` is monotone in the graph: deleting `a`'s incident edges in
a subgraph stays below doing so in the supergraph. -/
theorem deleteIncidenceSet_mono {G H : SimpleGraph V} (h : H ≤ G) (a : V) :
    H.deleteIncidenceSet a ≤ G.deleteIncidenceSet a := by
  intro u v huv
  rw [SimpleGraph.deleteIncidenceSet_adj] at huv ⊢
  exact ⟨h huv.1, huv.2.1, huv.2.2⟩

/-- **Separation transfers down to a spanning subtree.**  If deleting `a`'s
incidence in the larger graph `G` separates `x` from `y`, then `x` and `y` lie in
distinct sides of any subgraph `T ≤ G` cut at `a` (e.g. a spanning tree): a
`T`-walk avoiding `a` is a `G`-walk avoiding `a`, so non-separation in `T` would
contradict separation in `G`.  This is the lemma that lets the tree configuration
run on a *spanning tree* of the navmesh for the separation it needs, instead of a
bespoke block-cut tree. -/
theorem side_ne_of_separated {G : SimpleGraph V} (hTG : T ≤ G) {a x y : V}
    (h : ¬ (G.deleteIncidenceSet a).Reachable x y) : Side T a x ≠ Side T a y := by
  intro heq
  have hmem : x ∈ Side T a y := by rw [← heq]; exact self_mem_side a x
  exact h (hmem.mono (deleteIncidenceSet_mono hTG a))

/-- **Nesting on sides (codex Lemma 2).**  If `u` separates `v` from `w`, then
the side of `u` containing `w` is contained in the side of `v` containing `u`.
In the markdown: every component of `T - u` other than the one holding `v` lies
inside the `v`-side fragment `A`. -/
theorem side_nest (hT : T.IsTree) {v u w : V} (hvu : v ≠ u) (hwu : w ≠ u)
    (hvw : Between hT v u w) : Side T u w ⊆ Side T v u := by
  intro x hxs
  rw [mem_side_iff_not_between hT hwu] at hxs
  rw [mem_side_iff_not_between hT (Ne.symm hvu)]
  have hxu : x ≠ u := by
    intro h; apply hxs; rw [h]; exact between_left hT u w
  exact fun hxvu => hxs (between_nest hT hvu hxu hvw hxvu)

/-- Betweenness transitivity: `a ∈ [x,b]` and `y ∈ [a,b]` give `y ∈ [x,b]`.
Immediate from `between_split`. -/
theorem between_trans1 (hT : T.IsTree) {x a b y : V}
    (h1 : Between hT x a b) (h2 : Between hT a y b) : Between hT x y b := by
  rw [between_split hT h1 y]; exact Or.inr h2

/-- A side is determined by any of its members as the representative. -/
theorem side_eq_of_mem {a r x : V} (hx : x ∈ Side T a r) : Side T a x = Side T a r :=
  side_eq_of_reach hx

/-- **Crossing forces blade membership.**  If the `a`-side and `b`-side of a
common point `p` are not nested (`A ⊄ B`), then `b` lies in `A`.  This is the
tree fact behind "two crossing cut-sides each contain the other's mouth"
(codex Lemma 7). -/
theorem cross_blade_mem (hT : T.IsTree) {a b p : V} (hpa : p ≠ a) (hpb : p ≠ b)
    (hsub : ¬ (Side T a p ⊆ Side T b p)) : b ∈ Side T a p := by
  by_contra hb
  rw [mem_side_iff_not_between hT hpa, not_not] at hb
  apply hsub
  intro x hx
  rw [mem_side_iff_not_between hT hpa] at hx
  rw [mem_side_iff_not_between hT hpb]
  exact fun hxbp => hx (between_trans1 hT hxbp hb)

/-- **A side is path-convex.**  A side `Side T c r` (a component of `T - c`) is a
subtree: if its endpoints `x, y` both lie in it, so does every vertex `b` on the
tree path between them.  This is the connectivity of a component, in betweenness
form. -/
theorem side_convex (hT : T.IsTree) {c r x y b : V} (hr : r ≠ c)
    (hx : x ∈ Side T c r) (hy : y ∈ Side T c r) (hb : Between hT x b y) :
    b ∈ Side T c r := by
  have hxc : x ≠ c := fun h => hr (deleteIncidenceSet_reach_blade (h ▸ hx)).symm
  have hxy : ¬ Between hT x c y := (cutReach_iff_not_between hT hxc).mp (hx.trans hy.symm)
  have hbc : b ≠ c := fun h => hxy (h ▸ hb)
  have hbcx : ¬ Between hT b c x :=
    fun h => hxy ((between_split hT hb c).mpr (Or.inl (between_symm hT h)))
  exact ((cutReach_iff_not_between hT hbc).mpr hbcx).trans hx

/-- **A side lies entirely on one side of any external vertex.**  If `d ∉ Side T c r`
and `y ∈ Side T c r`, then the whole side sits in the `d`-component holding `y`.
This is the §12.4 fact that the abandoned fragment `A` is "kept" (lies in a single
component) when an external blade `d` is cut. -/
theorem side_subset_of_notMem (hT : T.IsTree) {c r d y : V} (hr : r ≠ c)
    (hy : y ∈ Side T c r) (hd : d ∉ Side T c r) :
    Side T c r ⊆ Side T d y := by
  have hyd : y ≠ d := fun h => hd (h ▸ hy)
  intro x hx
  rw [mem_side_iff_not_between hT hyd]
  intro hbtw
  exact hd (side_convex hT hr hx hy hbtw)

end TreeBetween

/-! ## Tree-level 3-splitter configuration

This packages the abstract data the markdown proof works with *after* the
block-cut tree `T` has been built (codex §3 onward / proof_claude §12.3 onward):
a finite tree, a finite set of pending works each carrying one blade vertex and
one stance vertex, and the contradictory hypothesis that every work is a
`T`-3-splitter (its blade abandons at least two distinct live sides other than
the side holding its own stance).

The fields `fragments_disjoint` (Lemma A) and the short-work contradiction
(§12.5 finish) were *assumed* in `TreeSplitterSemantics`; here they are
**proved** as `Config.minimal_disjoint` and `Config.short_contradiction`, with
the nesting lemma doing the work. -/

namespace FragmentTree

open TreeBetween

variable {V : Type*} (T : SimpleGraph V)

/-- The tree-level 3-splitter configuration. -/
structure Config where
  isTree : T.IsTree
  Work : Type
  blade : Work → V
  stance : Work → V
  blade_inj : Function.Injective blade
  /-- A work's stance is a genuine vertex of a side, not the destroyed blade. -/
  stance_ne_blade : ∀ w, stance w ≠ blade w
  /-- Every work is a 3-splitter: its blade abandons two distinct live sides,
  each different from the kept side (the side holding the work's own stance). -/
  threeSplitter : ∀ w : Work, ∃ v₁ v₂ : Work,
    stance v₁ ≠ blade w ∧ stance v₂ ≠ blade w ∧
    Side T (blade w) (stance v₁) ≠ Side T (blade w) (stance w) ∧
    Side T (blade w) (stance v₂) ≠ Side T (blade w) (stance w) ∧
    Side T (blade w) (stance v₁) ≠ Side T (blade w) (stance v₂)

namespace Config

variable {T} (C : Config T)

/-- The abandoned-live-fragment family: `X` is a side of some work's blade,
holding another work's stance, and different from that work's kept side. -/
def InF (X : Set V) : Prop :=
  ∃ w v : C.Work, X = Side T (C.blade w) (C.stance v) ∧
    C.stance v ≠ C.blade w ∧ X ≠ Side T (C.blade w) (C.stance w)

/-- `A` is inclusion-minimal in the abandoned-fragment family. -/
def IsMin (A : Set V) : Prop :=
  C.InF A ∧ ∀ X, C.InF X → X ⊆ A → A ⊆ X

/-- **§12.5 finish (proved), strong form.**  No minimal fragment can contain *any*
work's blade: if `C.blade w ∈ A` for a minimal `A`, then `w` (a 3-splitter)
abandons a strictly smaller fragment, contradicting minimality of `A`.

This is stronger than the markdown's "short work" statement -- it needs only the
blade membership, not the stance membership -- and so it discharges both the
§12.5 finish (`not_hasShortWork`) and the codex §12.4 fact that `b(w_A)` lies
outside every minimal fragment (`blade_notMem_minimal`). -/
theorem short_contradiction {A : Set V} (hA : C.IsMin A)
    {w : C.Work} (hbw : C.blade w ∈ A) : False := by
  obtain ⟨wA, vA, hAeq, hvA, _⟩ := hA.1
  -- A's mouth `c` is the creating blade; `c ∉ A`.
  have hc_notin : C.blade wA ∉ A := by
    rw [hAeq]; exact blade_notMem_side C.isTree hvA
  have hbw_ne : C.blade w ≠ C.blade wA := fun h => hc_notin (h ▸ hbw)
  -- `Side c (blade w) = A`
  have hAbeq : Side T (C.blade wA) (C.blade w) = A := by
    rw [hAeq]; exact side_eq_of_mem (by rw [← hAeq]; exact hbw)
  -- one shared step: any abandoned side of `blade w` not containing `c` is ⊊ A.
  have step : ∀ v : C.Work, C.stance v ≠ C.blade w →
      Side T (C.blade w) (C.stance v) ≠ Side T (C.blade w) (C.stance w) →
      C.blade wA ∉ Side T (C.blade w) (C.stance v) → False := by
    intro v hv hk hc
    rw [mem_side_iff_not_between C.isTree hv] at hc
    rw [not_not] at hc
    have hsub : Side T (C.blade w) (C.stance v) ⊆ Side T (C.blade wA) (C.blade w) :=
      side_nest C.isTree (Ne.symm hbw_ne) hv hc
    rw [hAbeq] at hsub
    have hInF : C.InF (Side T (C.blade w) (C.stance v)) := ⟨w, v, rfl, hv, hk⟩
    have hAsub := hA.2 _ hInF hsub
    exact (blade_notMem_side C.isTree hv) (hAsub hbw)
  -- two abandoned sides; at least one avoids `c`.
  obtain ⟨v₁, v₂, hv₁, hv₂, hk₁, hk₂, hne⟩ := C.threeSplitter w
  have hcase : C.blade wA ∉ Side T (C.blade w) (C.stance v₁) ∨
      C.blade wA ∉ Side T (C.blade w) (C.stance v₂) := by
    by_contra h
    simp only [not_or, not_not] at h
    exact hne ((side_eq_of_mem h.1).symm.trans (side_eq_of_mem h.2))
  rcases hcase with h | h
  · exact step v₁ hv₁ hk₁ h
  · exact step v₂ hv₂ hk₂ h

/-- **Lemma A (proved): minimal fragments are disjoint.**  Two minimal abandoned
fragments that meet are equal; equivalently distinct minimal fragments are
disjoint.  This is the markdown's flagged non-laminar subtlety; the engine is the
nesting lemma plus minimality. -/
theorem minimal_disjoint {A B : Set V} (hA : C.IsMin A) (hB : C.IsMin B)
    (hInter : (A ∩ B).Nonempty) : A = B := by
  obtain ⟨wA, vA, hAeq, hvA, _⟩ := hA.1
  obtain ⟨wB, vB, hBeq, hvB, _⟩ := hB.1
  obtain ⟨p, hpA, hpB⟩ := hInter
  -- rewrite A, B with common representative p
  rw [hAeq] at hpA
  rw [hBeq] at hpB
  have hpa : p ≠ C.blade wA := by
    intro h; rw [h] at hpA; exact blade_notMem_side C.isTree hvA hpA
  have hpb : p ≠ C.blade wB := by
    intro h; rw [h] at hpB; exact blade_notMem_side C.isTree hvB hpB
  have hApeq : Side T (C.blade wA) p = A := (side_eq_of_mem hpA).trans hAeq.symm
  have hBpeq : Side T (C.blade wB) p = B := (side_eq_of_mem hpB).trans hBeq.symm
  by_cases hab : C.blade wA = C.blade wB
  · rw [← hApeq, ← hBpeq, hab]
  -- distinct blades: comparable or crossing
  by_cases hAB : A ⊆ B
  · exact Set.Subset.antisymm hAB (hB.2 A hA.1 hAB)
  by_cases hBA : B ⊆ A
  · exact Set.Subset.antisymm (hA.2 B hB.1 hBA) hBA
  -- crossing: `blade wB ∈ A`, `blade wA ∈ B`
  exfalso
  have hbA : C.blade wB ∈ Side T (C.blade wA) p :=
    cross_blade_mem C.isTree hpa hpb (by rw [hApeq, hBpeq]; exact hAB)
  have haB : C.blade wA ∈ Side T (C.blade wB) p :=
    cross_blade_mem C.isTree hpb hpa (by rw [hApeq, hBpeq]; exact hBA)
  -- B is the side of `blade wB` holding `blade wA`; A is the side of `blade wA`
  -- holding `blade wB`.
  have hBaeq : Side T (C.blade wB) (C.blade wA) = B := (side_eq_of_mem haB).trans hBpeq
  have hAbeq : Side T (C.blade wA) (C.blade wB) = A := (side_eq_of_mem hbA).trans hApeq
  have hbA_A : C.blade wB ∈ A := by rw [← hApeq]; exact hbA
  -- `blade wB`'s work is a 3-splitter: a second side `C' ≠ B`, which nests ⊊ A.
  have step : ∀ v : C.Work, C.stance v ≠ C.blade wB →
      Side T (C.blade wB) (C.stance v) ≠ Side T (C.blade wB) (C.stance wB) →
      Side T (C.blade wB) (C.stance v) ≠ B → False := by
    intro v hv hk hCne
    -- `blade wA ∉ C'`
    have hnotin : C.blade wA ∉ Side T (C.blade wB) (C.stance v) := by
      intro hin
      exact hCne ((side_eq_of_mem hin).symm.trans hBaeq)
    rw [mem_side_iff_not_between C.isTree hv, not_not] at hnotin
    have hsub : Side T (C.blade wB) (C.stance v) ⊆ Side T (C.blade wA) (C.blade wB) :=
      side_nest C.isTree hab hv hnotin
    rw [hAbeq] at hsub
    have hInF : C.InF (Side T (C.blade wB) (C.stance v)) := ⟨wB, v, rfl, hv, hk⟩
    exact (blade_notMem_side C.isTree hv) (hA.2 _ hInF hsub hbA_A)
  obtain ⟨v₁, v₂, hv₁, hv₂, hk₁, hk₂, hne⟩ := C.threeSplitter wB
  rcases eq_or_ne (Side T (C.blade wB) (C.stance v₁)) B with h1 | h1
  · exact step v₂ hv₂ hk₂ (fun h => hne (h1.trans h.symm))
  · exact step v₁ hv₁ hk₁ h1

/-! ### No-short branch data (codex §12.4)

In the markdown finish, the "no short work" case chooses, for each minimal
fragment `A`, a witness work `w_A` whose single stance lies in `A`, and observes
that `A ↦ b(w_A)` is injective with every `b(w_A)` lying outside the whole family
`M` of minimal fragments.  Both facts are now consequences of the *proved* Lemma
A (disjointness) and the strong §12.5 finish, and need no separate hypothesis:
the short case is in fact impossible, so this branch data always exists. -/

/-- **codex §12.4 "outside `M`".**  No minimal fragment contains any work's blade.
A direct corollary of the strong `short_contradiction`. -/
theorem blade_notMem_minimal {A : Set V} (hA : C.IsMin A) (w : C.Work) :
    C.blade w ∉ A :=
  fun h => C.short_contradiction hA h

/-- Every abandoned fragment is nonempty: it holds the stance witnessing its
liveness. -/
theorem exists_mem_of_inF {X : Set V} (hX : C.InF X) : ∃ p : V, p ∈ X := by
  obtain ⟨_, v, hXeq, _, _⟩ := hX
  exact ⟨C.stance v, by rw [hXeq]; exact self_mem_side _ _⟩

/-- Every minimal fragment is live: it holds the stance of some work (the work
that abandoned it, recovered from `InF`). -/
theorem exists_stance_witness {A : Set V} (hA : C.IsMin A) :
    ∃ w : C.Work, C.stance w ∈ A := by
  obtain ⟨_, v, hAeq, _, _⟩ := hA.1
  exact ⟨v, by rw [hAeq]; exact self_mem_side _ _⟩

/-- The index type of minimal fragments. -/
abbrev Minimal (C : Config T) : Type _ := {A : Set V // C.IsMin A}

/-- A chosen abandoning-witness work `w_A` for each minimal fragment. -/
noncomputable def chosenWork (M : C.Minimal) : C.Work :=
  (C.exists_stance_witness M.2).choose

theorem chosenWork_stance_mem (M : C.Minimal) :
    C.stance (C.chosenWork M) ∈ M.1 :=
  (C.exists_stance_witness M.2).choose_spec

/-- **`A ↦ w_A` is injective.**  Distinct minimal fragments are disjoint (the
*proved* Lemma A), and a witness work has a single stance, so it cannot witness
two fragments at once. -/
theorem chosenWork_injective : Function.Injective C.chosenWork := by
  intro M N hMN
  apply Subtype.ext
  apply C.minimal_disjoint M.2 N.2
  refine ⟨C.stance (C.chosenWork M), C.chosenWork_stance_mem M, ?_⟩
  rw [hMN]
  exact C.chosenWork_stance_mem N

/-- The branch vertex `b(w_A)` chosen for a minimal fragment: the blade of its
witness work. -/
noncomputable def chosenBlade (M : C.Minimal) : V :=
  C.blade (C.chosenWork M)

theorem chosenBlade_eq (M : C.Minimal) : C.chosenBlade M = C.blade (C.chosenWork M) := rfl

/-- **`A ↦ b(w_A)` is injective** (codex §12.4): `A ↦ w_A` is injective and
distinct works have distinct blades. -/
theorem chosenBlade_injective : Function.Injective C.chosenBlade := by
  intro M N h
  exact C.chosenWork_injective (C.blade_inj h)

/-- Each chosen branch vertex `b(w_A)` lies outside *every* minimal fragment. -/
theorem chosenBlade_notMem (M N : C.Minimal) : C.chosenBlade M ∉ N.1 :=
  C.blade_notMem_minimal N.2 (C.chosenWork M)

/-- **Descent to a minimal fragment.**  On a finite vertex set the abandoned
fragment family satisfies the descending chain condition, so every fragment
contains an inclusion-minimal one.  This is the finiteness step behind "each
abandoned side of `w_A` holds a member of `M`". -/
theorem exists_isMin_subset [Finite V] {X : Set V} (hX : C.InF X) :
    ∃ A : Set V, C.IsMin A ∧ A ⊆ X := by
  classical
  let G : Set (Set V) := {Y | C.InF Y ∧ Y ⊆ X}
  have hXG : X ∈ G := ⟨hX, subset_rfl⟩
  have hGfin : G.Finite := Set.toFinite G
  obtain ⟨A, hAX, hAmin⟩ := Set.Finite.exists_le_minimal hGfin hXG
  refine ⟨A, ⟨hAmin.1.1, ?_⟩, hAX⟩
  intro Y hYF hYA
  exact hAmin.2 ⟨hYF, hYA.trans hAX⟩ hYA

/-- An abandoned fragment lies in a *single* side of any external vertex `d`:
it is connected and misses `d`, so all of its points see the same `d`-component.
-/
theorem inF_side_const {Y : Set V} (hY : C.InF Y) {d : V} (hd : d ∉ Y) {p q : V}
    (hp : p ∈ Y) (hq : q ∈ Y) : Side T d p = Side T d q := by
  obtain ⟨w, v, hYeq, hv, _⟩ := hY
  rw [hYeq] at hp hq hd
  have hsub : Side T (C.blade w) (C.stance v) ⊆ Side T d p :=
    side_subset_of_notMem C.isTree hv hp hd
  exact (side_eq_of_mem (hsub hq)).symm

/-- **codex §12.4 separation (proved): `b(w_A)` separates `A` from two others.**
For each minimal fragment `M`, its chosen branch vertex `b(w_A) = chosenBlade M`
sends `M` and two *distinct other* minimal fragments `B₁, B₂` into three pairwise
distinct components of `T - b(w_A)` (witnessed by representatives `p₀ ∈ M`,
`p₁ ∈ B₁`, `p₂ ∈ B₂`).  This is the degree-≥3 evidence the contracted-tree count
consumes; the distinctness of the three sides is the genuine geometric content,
and forces `B₁, B₂ ≠ M` and `B₁ ≠ B₂` (each fragment is connected and misses the
blade, so it lies in one component).  Needs finiteness only to descend each
abandoned side to a minimal fragment. -/
theorem chosenBlade_separates [Finite V] (M : C.Minimal) :
    ∃ (B₁ B₂ : C.Minimal) (p₀ p₁ p₂ : V),
      p₀ ∈ M.1 ∧ p₁ ∈ B₁.1 ∧ p₂ ∈ B₂.1 ∧
      B₁ ≠ M ∧ B₂ ≠ M ∧ B₁ ≠ B₂ ∧
      Side T (C.chosenBlade M) p₀ ≠ Side T (C.chosenBlade M) p₁ ∧
      Side T (C.chosenBlade M) p₀ ≠ Side T (C.chosenBlade M) p₂ ∧
      Side T (C.chosenBlade M) p₁ ≠ Side T (C.chosenBlade M) p₂ := by
  obtain ⟨v₁, v₂, hv₁, hv₂, hk₁, hk₂, hne⟩ := C.threeSplitter (C.chosenWork M)
  have hInF₁ : C.InF (Side T (C.blade (C.chosenWork M)) (C.stance v₁)) :=
    ⟨C.chosenWork M, v₁, rfl, hv₁, hk₁⟩
  have hInF₂ : C.InF (Side T (C.blade (C.chosenWork M)) (C.stance v₂)) :=
    ⟨C.chosenWork M, v₂, rfl, hv₂, hk₂⟩
  obtain ⟨B₁, hB₁min, hB₁sub⟩ := C.exists_isMin_subset hInF₁
  obtain ⟨B₂, hB₂min, hB₂sub⟩ := C.exists_isMin_subset hInF₂
  obtain ⟨p₁, hp₁⟩ := C.exists_mem_of_inF hB₁min.1
  obtain ⟨p₂, hp₂⟩ := C.exists_mem_of_inF hB₂min.1
  -- the chosen blade lies outside `M`, and `M` holds the witness stance `p₀`.
  have hp₀ : C.stance (C.chosenWork M) ∈ M.1 := C.chosenWork_stance_mem M
  have hbM : C.chosenBlade M ∉ M.1 := C.chosenBlade_notMem M M
  -- the three component identities
  have e1 : Side T (C.chosenBlade M) p₁ = Side T (C.blade (C.chosenWork M)) (C.stance v₁) := by
    rw [C.chosenBlade_eq]; exact side_eq_of_mem (hB₁sub hp₁)
  have e2 : Side T (C.chosenBlade M) p₂ = Side T (C.blade (C.chosenWork M)) (C.stance v₂) := by
    rw [C.chosenBlade_eq]; exact side_eq_of_mem (hB₂sub hp₂)
  have e0 : Side T (C.chosenBlade M) (C.stance (C.chosenWork M)) =
      Side T (C.blade (C.chosenWork M)) (C.stance (C.chosenWork M)) := by rw [C.chosenBlade_eq]
  -- the three sides are pairwise distinct
  have d01 : Side T (C.chosenBlade M) (C.stance (C.chosenWork M)) ≠
      Side T (C.chosenBlade M) p₁ := by rw [e0, e1]; exact Ne.symm hk₁
  have d02 : Side T (C.chosenBlade M) (C.stance (C.chosenWork M)) ≠
      Side T (C.chosenBlade M) p₂ := by rw [e0, e2]; exact Ne.symm hk₂
  have d12 : Side T (C.chosenBlade M) p₁ ≠ Side T (C.chosenBlade M) p₂ := by
    rw [e1, e2]; exact hne
  -- distinct components force distinct fragments (each fragment is connected, misses the blade)
  have hB₁M : (⟨B₁, hB₁min⟩ : C.Minimal) ≠ M := by
    intro h
    exact d01 (C.inF_side_const M.2.1 hbM hp₀ (congrArg Subtype.val h ▸ hp₁))
  have hB₂M : (⟨B₂, hB₂min⟩ : C.Minimal) ≠ M := by
    intro h
    exact d02 (C.inF_side_const M.2.1 hbM hp₀ (congrArg Subtype.val h ▸ hp₂))
  have hB₁₂ : (⟨B₁, hB₁min⟩ : C.Minimal) ≠ ⟨B₂, hB₂min⟩ := by
    intro h
    have hBeq : B₁ = B₂ := congrArg Subtype.val h
    have hp₂' : p₂ ∈ B₁ := by rw [hBeq]; exact hp₂
    exact d12 (C.inF_side_const hB₁min.1 (C.chosenBlade_notMem M ⟨B₁, hB₁min⟩) hp₁ hp₂')
  exact ⟨⟨B₁, hB₁min⟩, ⟨B₂, hB₂min⟩, C.stance (C.chosenWork M), p₁, p₂,
    hp₀, hp₁, hp₂, hB₁M, hB₂M, hB₁₂, d01, d02, d12⟩

/-! ### Tree-level theorem

The two proved facts above combine: no minimal fragment can contain a short work
(`not_hasShortWork`, from the §12.5 finish), yet codex Lemma 8 (the residual
branch-count, which here is allowed to consume the *proved* disjointness of
minimal fragments) says one must.  Their contradiction is `false_of_lemma8`. -/

/-- Distinct minimal fragments are disjoint — the proved Lemma A, packaged as a
hypothesis the residual count may use. -/
def Disjointness (C : Config T) : Prop :=
  ∀ ⦃A B : Set V⦄, C.IsMin A → C.IsMin B → (A ∩ B).Nonempty → A = B

/-- Some minimal fragment contains a short work (codex Lemma 8). -/
def HasShortWork (C : Config T) : Prop :=
  ∃ A : Set V, C.IsMin A ∧ ∃ w : C.Work, C.stance w ∈ A ∧ C.blade w ∈ A

/-- Lemma A, in the packaged form. -/
theorem disjointness (C : Config T) : C.Disjointness :=
  fun _ _ hA hB hI => C.minimal_disjoint hA hB hI

/-- The §12.5 finish: no minimal fragment contains a short work. -/
theorem not_hasShortWork (C : Config T) : ¬ C.HasShortWork := by
  rintro ⟨A, hA, w, _, hbw⟩
  exact C.short_contradiction hA hbw

/-- **Tree-level no-forced-3-split theorem.**  Modulo codex Lemma 8 (`lemma8`,
the branch-count existence of a short work, allowed to use the proved
disjointness), no `T`-3-splitter configuration exists.  The proof feeds the
proved `disjointness` (Lemma A) into Lemma 8 and contradicts it with the proved
`not_hasShortWork` (the §12.5 finish). -/
theorem false_of_lemma8 (C : Config T)
    (lemma8 : C.Disjointness → C.HasShortWork) : False :=
  C.not_hasShortWork (lemma8 C.disjointness)

/-! ### The contracted-tree branch count (residual, now thinner)

This is the part that genuinely needs the contracted Steiner tree `K` (graph
contraction, absent from mathlib): codex §12.4's "contract each `A ∈ M` to a
leaf, let `K` span them; each `b(w_A)` is a degree-≥3 branch vertex of `K`, and a
tree with `≤|M|` leaves has `≤|M|-2` branch vertices."

`BranchCount` packages exactly that residual and *nothing more*: a finite set
`Branch` of `K`-branch vertices, the fact (`factors`) that each chosen branch
vertex `b(w_A)` is realized inside `Branch`, and the leaf/branch count (`bound`).
Crucially the **injectivity** of `A ↦ b(w_A)` -- the genuinely hard combinatorial
step, resting on the *proved* Lemma A (`chosenBlade_injective`) -- is no longer
assumed; it is discharged here, and the final contradiction is the *proved*
`branch_count_obstruction`. -/

/-- The residual contracted-tree branch count.  `toBranch` sends each minimal
fragment to its branch vertex in `K`; `branchVertex` reads that back to the tree
vertex `b(w_A)` (so `factors` pins `toBranch` to the proved `chosenBlade` map);
`bound` is the leaf/branch inequality for `K`. -/
structure BranchCount (C : Config T) where
  /-- The (finite) set of branch vertices of the contracted tree `K`. -/
  Branch : Type
  [branchFinite : Fintype Branch]
  [minimalFinite : Fintype C.Minimal]
  /-- Each minimal fragment's branch vertex `b(w_A)` as an element of `Branch`. -/
  toBranch : C.Minimal → Branch
  /-- The underlying tree vertex of a branch element. -/
  branchVertex : Branch → V
  /-- `toBranch` realizes exactly the proved chosen branch vertex `b(w_A)`. -/
  factors : ∀ M : C.Minimal, branchVertex (toBranch M) = C.chosenBlade M
  /-- A tree with `≤|M|` leaves has `≤|M|-2` degree-≥3 branch vertices. -/
  bound : Fintype.card Branch + 2 ≤ Fintype.card C.Minimal

/-- **Tree-level no-forced-3-split theorem, via the contracted-tree count.**  The
branch map `A ↦ b(w_A)` is injective by the *proved* Lemma A
(`chosenBlade_injective`); composing with the count bound and the *proved*
`branch_count_obstruction` gives the contradiction.  Only the contracted-tree
construction behind `BranchCount` remains a premise. -/
theorem false_of_branchCount (C : Config T) (bc : C.BranchCount) : False := by
  letI := bc.branchFinite
  letI := bc.minimalFinite
  have inj : Function.Injective bc.toBranch := by
    intro M N h
    apply C.chosenBlade_injective
    rw [← bc.factors M, ← bc.factors N, h]
  exact branch_count_obstruction bc.toBranch inj bc.bound

end Config

end FragmentTree

/-! ## Original-state bridge and final theorem -/

/--
**The block-cut tree, reduced to its essence.**  Rather than assume a whole
`FragmentTree.Config` can be built (codex Lemma 6), we isolate the *two* facts the
block-cut tree actually supplies and derive everything else.

A `NavmeshTreeEmbedding` is a finite connected *bookkeeping* graph on nodes `Node`,
together with an embedding `embed` of the navmesh vertices (where stances live) and
a node `bladeNode w` carrying each work's blade, subject to exactly two
assumptions:

* **node distinctness** (`embed_ne_bladeNode`): a stance node is never a blade node
  -- the one structural thing the block-cut tree's block-vs-articulation typing
  buys (it is what makes `stance_ne_blade` hold even for short works, where the
  stance *position* coincides with the blade position);
* **faithfulness** (`faithful`): a bookkeeping path avoiding `w`'s blade node
  projects to a navmesh path avoiding `w`'s blade, so the bookkeeping cut at
  `bladeNode w` separates at least as much as the conservative blade cut
  `cutGraph w` (codex Lemma 6's component correspondence, in the one direction the
  separation argument needs).

From these the tree-ness and the full tree-level 3-splitter configuration are
*proved* (`toConfig`): the tree is a spanning tree of the bookkeeping graph
(mathlib's `Connected.exists_isTree_le`), and `threeSplitter` follows from the
graph-level splitter via `TreeBetween.side_ne_of_separated`. -/
structure NavmeshTreeEmbedding (S : OriginalState) where
  Node : Type
  graph : SimpleGraph Node
  connected : graph.Connected
  /-- Where each navmesh vertex sits among the nodes; stances live here. -/
  embed : S.Vertex → Node
  /-- The (articulation) node carrying each work's blade. -/
  bladeNode : S.Work → Node
  bladeNode_inj : Function.Injective bladeNode
  /-- A stance node is never a blade node. -/
  embed_ne_bladeNode : ∀ (v : S.Vertex) (w : S.Work), embed v ≠ bladeNode w
  /-- A bookkeeping path avoiding `w`'s blade node projects to a navmesh path
  avoiding `w`'s blade. -/
  faithful : ∀ (w : S.Work) {x y : S.Vertex},
    (graph.deleteIncidenceSet (bladeNode w)).Reachable (embed x) (embed y) →
    (S.cutGraph w).Reachable x y

namespace NavmeshTreeEmbedding

variable {S : OriginalState} (emb : NavmeshTreeEmbedding S)

/-- A fixed spanning tree of the bookkeeping graph (every connected graph has
one). -/
noncomputable def spanningTree : SimpleGraph emb.Node :=
  emb.connected.exists_isTree_le.choose

theorem spanningTree_le : emb.spanningTree ≤ emb.graph :=
  emb.connected.exists_isTree_le.choose_spec.1

theorem spanningTree_isTree : emb.spanningTree.IsTree :=
  emb.connected.exists_isTree_le.choose_spec.2

/-- **The block-cut tree residual, discharged.**  Given the node-distinct, faithful
embedding, every conservative 3-splitter hypothesis yields a genuine tree-level
`FragmentTree.Config` on a spanning tree of the bookkeeping graph.  Tree-ness and
the `threeSplitter` separation are *derived*; only `embed_ne_bladeNode` and
`faithful` are assumed. -/
noncomputable def toConfig (h : ∀ w : S.Work, S.isThreeSplitter w) :
    FragmentTree.Config emb.spanningTree where
  isTree := emb.spanningTree_isTree
  Work := S.Work
  blade := emb.bladeNode
  stance := fun w => emb.embed (S.stanceVertex w)
  blade_inj := emb.bladeNode_inj
  stance_ne_blade := fun w => emb.embed_ne_bladeNode (S.stanceVertex w) w
  threeSplitter := by
    intro w
    have key : ∀ a b : S.Work,
        (S.cutGraph w).connectedComponentMk (S.stanceVertex a)
          ≠ (S.cutGraph w).connectedComponentMk (S.stanceVertex b) →
        TreeBetween.Side emb.spanningTree (emb.bladeNode w) (emb.embed (S.stanceVertex a))
          ≠ TreeBetween.Side emb.spanningTree (emb.bladeNode w) (emb.embed (S.stanceVertex b)) := by
      intro a b hne
      apply TreeBetween.side_ne_of_separated emb.spanningTree_le
      intro hr
      exact hne (SimpleGraph.ConnectedComponent.eq.mpr (emb.faithful w hr))
    obtain ⟨C₁, C₂, hCne,
      ⟨hC₁kept, v₁, _hv₁w, hv₁mem⟩, ⟨hC₂kept, v₂, _hv₂w, hv₂mem⟩⟩ := h w
    rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hv₁mem hv₂mem
    refine ⟨v₁, v₂, emb.embed_ne_bladeNode (S.stanceVertex v₁) w,
                    emb.embed_ne_bladeNode (S.stanceVertex v₂) w, ?_, ?_, ?_⟩
    · exact key v₁ w (by rw [hv₁mem]; exact hC₁kept)
    · exact key v₂ w (by rw [hv₂mem]; exact hC₂kept)
    · exact key v₁ v₂ (by rw [hv₁mem, hv₂mem]; exact hCne)

end NavmeshTreeEmbedding

/-! ### Constructing the embedding: the gadget graph

We now *build* a `NavmeshTreeEmbedding` outright, discharging even its two premises.
Nodes are `S.Vertex ⊕ S.Work`: each navmesh vertex is `inl`, and each work gets a
fresh blade node `inr w` -- so stance and blade nodes are automatically distinct.
The graph reroutes a blade vertex `S.blade w`'s navmesh edges through its blade node
`inr w`, leaving `inl (S.blade w)` attached to `inr w` only as a pendant.  Then
cutting `inr w` reproduces deleting the blade vertex's incidence, which is exactly
`faithful`. -/

namespace OriginalState

variable (S : OriginalState)

/-- The node a navmesh vertex or work projects to: `inl u ↦ u`, `inr w ↦ blade w`. -/
def gProj : S.Vertex ⊕ S.Work → S.Vertex := Sum.elim id S.blade

@[simp] theorem gProj_inl (u : S.Vertex) : S.gProj (Sum.inl u) = u := rfl
@[simp] theorem gProj_inr (w : S.Work) : S.gProj (Sum.inr w) = S.blade w := rfl

/-- A node is *canonical* unless it is the pendant copy `inl (blade w)` of a blade
vertex (whose role has been moved to the blade node `inr w`). -/
def gCanonical : S.Vertex ⊕ S.Work → Prop
  | Sum.inl u => u ∉ Set.range S.blade
  | Sum.inr _ => True

/-- The pendant edge tying the residual copy `inl (blade w)` to its blade node. -/
def gPendant (a b : S.Vertex ⊕ S.Work) : Prop :=
  ∃ w : S.Work, (a = Sum.inl (S.blade w) ∧ b = Sum.inr w) ∨
                (a = Sum.inr w ∧ b = Sum.inl (S.blade w))

/-- Adjacency of the gadget graph: a rerouted navmesh edge between canonical nodes,
or a pendant edge. -/
def gAdj (a b : S.Vertex ⊕ S.Work) : Prop :=
  (S.gCanonical a ∧ S.gCanonical b ∧ S.graph.Adj (S.gProj a) (S.gProj b)) ∨ S.gPendant a b

theorem gPendant_symm {a b} (h : S.gPendant a b) : S.gPendant b a := by
  obtain ⟨w, h | h⟩ := h
  · exact ⟨w, Or.inr ⟨h.2, h.1⟩⟩
  · exact ⟨w, Or.inl ⟨h.2, h.1⟩⟩

/-- The gadget graph. -/
def gGraph : SimpleGraph (S.Vertex ⊕ S.Work) where
  Adj := S.gAdj
  symm := by
    constructor
    rintro a b (⟨ha, hb, hadj⟩ | hp)
    · exact Or.inl ⟨hb, ha, hadj.symm⟩
    · exact Or.inr (S.gPendant_symm hp)
  loopless := by
    constructor
    rintro a (⟨_, _, hadj⟩ | ⟨w, h | h⟩)
    · exact hadj.ne rfl
    · exact absurd (h.1.symm.trans h.2) (by simp)
    · exact absurd (h.1.symm.trans h.2) (by simp)

@[simp] theorem gGraph_adj {a b} : (S.gGraph).Adj a b ↔ S.gAdj a b := Iff.rfl

/-- The canonical node representing a navmesh vertex: its blade node if it is a
blade vertex, else itself. -/
noncomputable def gRep (s : S.Vertex) : S.Vertex ⊕ S.Work := by
  classical
  exact if h : s ∈ Set.range S.blade then Sum.inr h.choose else Sum.inl s

theorem gProj_gRep (s : S.Vertex) : S.gProj (S.gRep s) = s := by
  unfold gRep; split
  · rename_i h; exact h.choose_spec
  · rfl

theorem gCanonical_gRep (s : S.Vertex) : S.gCanonical (S.gRep s) := by
  unfold gRep; split
  · trivial
  · rename_i h; exact h

theorem gRep_adj {s t : S.Vertex} (h : S.graph.Adj s t) :
    S.gGraph.Adj (S.gRep s) (S.gRep t) :=
  Or.inl ⟨S.gCanonical_gRep s, S.gCanonical_gRep t, by
    simp only [S.gProj_gRep]; exact h⟩

/-- The canonical-representative graph hom `S.graph →g gGraph`. -/
noncomputable def gRepHom : S.graph →g S.gGraph where
  toFun := S.gRep
  map_rel' := fun h => S.gRep_adj h

/-- Every node reaches the canonical representative of its projection (it either is
that representative, or is the pendant copy of a blade vertex). -/
theorem gReach_rep (a : S.Vertex ⊕ S.Work) :
    S.gGraph.Reachable a (S.gRep (S.gProj a)) := by
  rcases a with u | w
  · simp only [gProj_inl]
    unfold gRep
    split
    · rename_i hu
      refine SimpleGraph.Adj.reachable ?_
      rw [gGraph_adj]
      exact Or.inr ⟨hu.choose, Or.inl ⟨by rw [hu.choose_spec], rfl⟩⟩
    · exact SimpleGraph.Reachable.refl _
  · simp only [gProj_inr]
    unfold gRep
    split
    · rename_i hw
      simp [S.blade_injective hw.choose_spec]
    · rename_i hw
      exact absurd ⟨w, rfl⟩ hw

/-- The gadget graph is connected. -/
theorem gConnected : S.gGraph.Connected := by
  haveI : Nonempty S.Vertex := S.graph_connected.nonempty
  rw [SimpleGraph.connected_iff]
  refine ⟨fun a b => ?_, ⟨Sum.inl (Classical.arbitrary S.Vertex)⟩⟩
  refine (S.gReach_rep a).trans
    ((?_ : S.gGraph.Reachable (S.gRep (S.gProj a)) (S.gRep (S.gProj b))).trans
      (S.gReach_rep b).symm)
  exact (S.graph_connected.preconnected (S.gProj a) (S.gProj b)).map S.gRepHom

/-- A canonical node distinct from `inr w` projects off `w`'s blade. -/
theorem gProj_ne_blade {a : S.Vertex ⊕ S.Work} {w : S.Work}
    (hc : S.gCanonical a) (hne : a ≠ Sum.inr w) : S.gProj a ≠ S.blade w := by
  cases a with
  | inl u =>
    intro he; simp only [gProj_inl] at he
    exact hc ⟨w, he.symm⟩
  | inr w' =>
    intro he; simp only [gProj_inr] at he
    exact hne (congrArg Sum.inr (S.blade_injective he))

/-- A pendant edge collapses under projection. -/
theorem gPendant_proj_eq {a b : S.Vertex ⊕ S.Work} (h : S.gPendant a b) :
    S.gProj a = S.gProj b := by
  obtain ⟨w, ⟨ha, hb⟩ | ⟨ha, hb⟩⟩ := h <;> subst ha <;> subst hb <;> rfl

/-- **Faithfulness, core form.**  Projecting a `gGraph`-walk that avoids the blade
node `inr w` yields a `cutGraph w`-reachability between the projected endpoints:
every step is either a rerouted navmesh edge avoiding `w`'s blade, or a pendant
step that collapses. -/
theorem gReachProj (w : S.Work) {a b : S.Vertex ⊕ S.Work}
    (W : (S.gGraph.deleteIncidenceSet (Sum.inr w)).Walk a b) :
    (S.cutGraph w).Reachable (S.gProj a) (S.gProj b) := by
  induction W with
  | nil => exact SimpleGraph.Reachable.refl _
  | cons h p ih =>
    rw [SimpleGraph.deleteIncidenceSet_adj, gGraph_adj] at h
    obtain ⟨hg, hane, hcne⟩ := h
    rcases hg with ⟨hca, hcc, hsadj⟩ | hpend
    · refine SimpleGraph.Reachable.trans (SimpleGraph.Adj.reachable ?_) ih
      simp only [OriginalState.cutGraph, SimpleGraph.deleteIncidenceSet_adj]
      exact ⟨hsadj, S.gProj_ne_blade hca hane, S.gProj_ne_blade hcc hcne⟩
    · rw [S.gPendant_proj_eq hpend]; exact ih

/-- **Faithfulness** of the gadget embedding. -/
theorem gFaithful (w : S.Work) {x y : S.Vertex}
    (h : (S.gGraph.deleteIncidenceSet (Sum.inr w)).Reachable (Sum.inl x) (Sum.inl y)) :
    (S.cutGraph w).Reachable x y := by
  obtain ⟨W⟩ := h
  simpa only [gProj_inl] using S.gReachProj w W

/-- **The constructed embedding.**  Navmesh vertices are `inl`, each work's blade
node is `inr w`; the two `NavmeshTreeEmbedding` premises hold outright: node
distinctness is `Sum.inl ≠ Sum.inr`, and faithfulness is `gFaithful`. -/
noncomputable def gadgetEmbedding : NavmeshTreeEmbedding S where
  Node := S.Vertex ⊕ S.Work
  graph := S.gGraph
  connected := S.gConnected
  embed := Sum.inl
  bladeNode := Sum.inr
  bladeNode_inj := Sum.inr_injective
  embed_ne_bladeNode := fun _ _ => Sum.inl_ne_inr
  faithful := S.gFaithful

end OriginalState

/--
The remaining non-local bridge, now reduced to a **single** premise: the
contracted-tree branch count.

The combinatorial heart of the markdown proof is no longer assumed.  The nesting
lemma (`TreeBetween.side_nest`, codex Lemma 2), the disjointness of minimal
fragments (`FragmentTree.Config.minimal_disjoint`, codex Lemma 7 /
proof_claude Lemma A -- the flagged non-laminar subtlety), the short-work
contradiction (`FragmentTree.Config.short_contradiction`, codex §6 / §12.5
finish), the choice of an abandoning witness work per minimal fragment, and the
**injectivity** of `A ↦ b(w_A)` (`FragmentTree.Config.chosenBlade_injective`,
codex §12.4, resting on the proved Lemma A) are all **proved** on a finite tree.
The block-cut tree (codex Lemma 6) is now **fully constructed** as the gadget graph
`gadgetEmbedding`: its two facts (distinct stance/blade nodes, faithful blade cut)
are *proved*, the tree is a *proved* spanning tree, and the tree-level 3-splitter
configuration is *derived* (`toConfig`).  What remains a premise is only:

* `branchCount`: the contracted-tree branch count (codex §12.4): the finite set
  of degree-≥3 branch vertices of the Steiner tree `K` spanning the contracted
  minimal fragments, the fact that each `b(w_A)` is realized among them, and the
  leaf/branch inequality.  Its injective consumption of the chosen branch vertices
  is now *proved*; only the contraction-and-count (graph contraction, absent from
  mathlib) is left open.

It is a structure premise, not a Lean `axiom`, so the kernel axiom report for the
final theorem still contains no project-specific axiom. -/
structure SplitterTreeBridge (S : OriginalState) where
  branchCount : ∀ (h : ∀ w : S.Work, S.isThreeSplitter w),
    FragmentTree.Config.BranchCount (S.gadgetEmbedding.toConfig h)

/--
Final theorem at the original-state level: under the bridge, not every available
work is a (conservative) 3-splitter.  The proof builds the tree-level configuration
from the *constructed* gadget embedding (`gadgetEmbedding.toConfig`, every part of
the block-cut tree now proved) and contradicts the count via the proved
`branch_count_obstruction`, through `FragmentTree.Config.false_of_branchCount`. -/
theorem not_all_threeSplitters (S : OriginalState) (bridge : SplitterTreeBridge S) :
    ¬ ∀ w : S.Work, S.isThreeSplitter w := by
  intro allThree
  exact (S.gadgetEmbedding.toConfig allThree).false_of_branchCount
    (bridge.branchCount allThree)

/--
The same conclusion phrased against the **real** post-commit navmesh: under the
bridge, not every available work is a *real* 3-splitter.  This is the planner-facing
statement -- it speaks about `committedGraph`, the actual world-after-placement
move graph, with no conservative over-approximation in the hypothesis.  It follows
because each real 3-splitter is a conservative one (`isThreeSplitter_of_real`,
itself resting on the grounded `cutGraph_le_committedGraph`), reducing to
`not_all_threeSplitters`. -/
theorem not_all_realThreeSplitters (S : OriginalState) (bridge : SplitterTreeBridge S) :
    ¬ ∀ w : S.Work, S.realThreeSplitter w :=
  fun allReal => not_all_threeSplitters S bridge
    (fun w => S.isThreeSplitter_of_real w (allReal w))

end ProofCodex
