import Mathlib

/-!
# Machine-checked core of the §9 scheduler guarantees

See `README.md` for the planner-facing API (assumptions in, theorems out) and
`OUTLINE.md` for a guided tour of this file.  This file is organized so the
remaining assumptions are easy to audit.

## Original input model

The sections `Coordinates`, `World`, `Movement footprints`, `Frozen/proximity
rule`, and `Degree bound` formalize facts that come directly from the
Minecraft-style model:

* block positions are integer coordinates;
* a player position is valid iff feet/head are air and support below is solid;
* a movement edge can require an air cell only at an endpoint, one above an
  endpoint, or two above an endpoint;
* the planner exposes one representative stance per work, while the multi-stance
  layer may mark any subset of physical stances live;
* open-sky keeps the 3×2×3 player-height box above each current work clear of
  blocks and other current work targets;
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
formalize the heart of the abstract counting argument (see `OUTLINE.md` §5-§6)
directly on a finite tree:

* `TreeBetween`: a `Between`/`Side` calculus for the unique tree path, the
  cut/path reachability bridge, the **nesting lemma** `side_nest`
  (see OUTLINE.md §5), and the path-convexity of a side
  (`side_convex`, `side_subset_of_notMem`);
* `FragmentTree.Config.minimal_disjoint`: **minimal abandoned fragments are
  disjoint** (the flagged non-laminar
  subtlety), proved from nesting and minimality;
* `FragmentTree.Config.short_contradiction`: the **§12.5 finish** (strong form),
  no minimal fragment contains any work's blade;
* the **branch-count data**: a chosen abandoning witness work per minimal
  fragment (`chosenWork`), with the **injective** branch map `A ↦ b(w_A)`
  (`chosenBlade_injective`, resting on the proved Lemma A), each `b(w_A)` lying
  outside every minimal fragment (`chosenBlade_notMem`), and -- on a finite
  vertex set -- `b(w_A)` **separating `A` from two distinct other minimal
  fragments** (`chosenBlade_separates`, the degree-≥3 evidence);
* `FragmentTree.Config.false_of_branchCount`: the tree-level theorem, deriving the
  contradiction from the residual contracted-tree count via the *proved* injective
  branch map and the *proved* `branch_count_obstruction`.

These were *assumed* fields in `TreeSplitterSemantics`; they are now theorems.

## Closed graph/tree bridge

The block-cut tree is **fully constructed** as the gadget graph
`gadgetEmbedding`: nodes are `Vertex ⊕ Work`, each blade vertex's navmesh edges are
rerouted through a fresh blade node `inr w` (leaving the residual `inl (blade w)`
as a pendant), so its two facts hold outright -- node distinctness is
`Sum.inl ≠ Sum.inr`, and faithfulness (`gFaithful`) is a walk projection showing a
path avoiding the blade node projects to a navmesh path avoiding the blade.  The
graph is a **proved** connected (`gConnected`); its spanning tree
(`Connected.exists_isTree_le`) and the tree-level 3-splitter configuration are then
**derived** (`toConfig`, via `TreeBetween.side_ne_of_separated`).

The Steiner-tree branch count is also constructed: for any nonempty tree-level
configuration, `branchCount_of_steiner` builds the rooted Steiner subtree spanning
one chosen terminal in each minimal fragment, proves each chosen blade has degree
at least three in it, proves every leaf is a terminal, and applies the finite-tree
leaf/branch inequality.  Consequently `not_all_realThreeSplitters` has no
project-specific premise beyond `Nonempty Work`, which is logically necessary
because `∀ w : Work, ...` is vacuous when `Work` is empty.
-/

namespace Proof3Splitters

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

/-- There are only four cardinal directions. -/
theorem Dir.no_five_distinct {dir : Fin 5 → Dir} (hinj : Function.Injective dir) :
    False := by
  have hcard := Fintype.card_le_of_injective dir hinj
  simp at hcard

/--
Pigeonhole form used by the multi-stance geometry: two side-stance directions
plus a kept lower connection and two abandoned cut directions cannot all be
distinct cardinal directions. The side-stance directions are "reserved" because
`sideStance_same_slot_edge_survives_place` proves committing the block cannot
sever edges in those same slots.
-/
theorem Dir.no_two_side_dirs_plus_three_other_dirs
    {side₁ side₂ kept cut₁ cut₂ : Dir}
    (hside : side₁ ≠ side₂)
    (hkept_side₁ : kept ≠ side₁) (hkept_side₂ : kept ≠ side₂)
    (hcut₁_side₁ : cut₁ ≠ side₁) (hcut₁_side₂ : cut₁ ≠ side₂)
    (hcut₂_side₁ : cut₂ ≠ side₁) (hcut₂_side₂ : cut₂ ≠ side₂)
    (hcut₁_kept : cut₁ ≠ kept) (hcut₂_kept : cut₂ ≠ kept)
    (hcut : cut₁ ≠ cut₂) :
    False := by
  let dirs : Fin 5 → Dir := ![side₁, side₂, kept, cut₁, cut₂]
  exact Dir.no_five_distinct (dir := dirs) (by
    intro i j hij
    fin_cases i <;> fin_cases j <;> simp [dirs] at hij ⊢ <;> aesop)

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

/-- The five physical stances for placing block `S`: the jump-place stance `S`
or one of the four side-place stances. -/
def PotentialStance (S h : Pos) : Prop :=
  h = S ∨ ∃ dir : Pos.Dir, SideStance S dir h

/-- The open-sky box above a current work: one horizontal block of slack, and the
two player-height cells above the work. -/
def OpenSkyBoxAbove (S p : Pos) : Prop :=
  S.x - 1 ≤ p.x ∧ p.x ≤ S.x + 1 ∧
  S.y + 1 ≤ p.y ∧ p.y ≤ S.y + 2 ∧
  S.z - 1 ≤ p.z ∧ p.z ≤ S.z + 1

theorem openSkyBox_up (S : Pos) : OpenSkyBoxAbove S (Pos.up S) := by
  simp [OpenSkyBoxAbove, Pos.up]

theorem openSkyBox_up_up (S : Pos) : OpenSkyBoxAbove S (Pos.up (Pos.up S)) := by
  simp [OpenSkyBoxAbove, Pos.up]

theorem sideStance_openSkyBox {S h : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h) : OpenSkyBoxAbove S h := by
  subst h
  cases dir <;> simp [OpenSkyBoxAbove, Pos.horiz, Pos.up] <;> omega

theorem sideStance_head_openSkyBox {S h : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h) : OpenSkyBoxAbove S (Pos.up h) := by
  subst h
  cases dir <;> simp [OpenSkyBoxAbove, Pos.horiz, Pos.up] <;> omega

/--
If a side stance for `T` sits at `A.down`, then `A` itself is in `T`'s open-sky
box. This is the middle-blade geometry used to rule out another work being live
exactly at `A.down`.
-/
theorem sideStance_middle_openSkyBox {A T h : Pos} {dir : Pos.Dir}
    (hmid : h = Pos.down A) (hside : SideStance T dir h) :
    OpenSkyBoxAbove T A := by
  cases A
  cases T
  cases h
  cases dir <;> simp [SideStance, OpenSkyBoxAbove, Pos.horiz, Pos.up, Pos.down] at hmid hside ⊢ <;>
    omega

/-- Side stance and post-commit stub are flat horizontal neighbors. -/
theorem sideStance_flatNeighbor {S h : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h) : h = Pos.horiz (Stub S) dir := by
  subst h
  cases dir <;> ext <;> simp [Stub, Pos.horiz, Pos.up]

theorem sideStance_dir_ne_of_pos_ne {S a b : Pos} {dirA dirB : Pos.Dir}
    (ha : SideStance S dirA a) (hb : SideStance S dirB b) (hne : a ≠ b) :
    dirA ≠ dirB := by
  intro hdir
  apply hne
  subst a
  subst b
  rw [hdir]

theorem Pos.horiz_ne_self (p : Pos) (dir : Pos.Dir) : Pos.horiz p dir ≠ p := by
  intro h
  cases dir
  · have hz := congrArg Pos.z h
    simp [Pos.horiz] at hz
  · have hz := congrArg Pos.z h
    simp [Pos.horiz] at hz
  · have hx := congrArg Pos.x h
    simp [Pos.horiz] at hx
  · have hx := congrArg Pos.x h
    simp [Pos.horiz] at hx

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

/-- Horizontal offset is still nonzero after raising both positions twice. -/
theorem Pos.up_up_horiz_ne_up_up (p : Pos) (d : Pos.Dir) :
    Pos.up (Pos.up (Pos.horiz p d)) ≠ Pos.up (Pos.up p) := by
  intro h
  exact Pos.horiz_ne_self p d (by
    have h' := congrArg Pos.down (congrArg Pos.down h)
    simpa using h')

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

/-- Pigeonhole form of the movement degree bound: one player position cannot
have five distinct grounded-move neighbours, because every neighbour occupies
one of the four horizontal cardinal slots and each slot is unique. -/
theorem moveGraph_no_five_distinct_neighbors {w : World} {p : Pos} {n : Fin 5 → Pos}
    (hadj : ∀ i, w.moveGraph.Adj p (n i))
    (hinj : Function.Injective n) : False := by
  classical
  let dirOf : Fin 5 → Pos.Dir := fun i => Classical.choose (moveGraph_adj_slot (hadj i))
  have hdirInj : Function.Injective dirOf := by
    intro i j hdir
    apply hinj
    have hi : HorizontalSlot p (n i) (dirOf i) := by
      simpa [dirOf] using Classical.choose_spec (moveGraph_adj_slot (hadj i))
    have hj : HorizontalSlot p (n j) (dirOf i) := by
      rw [hdir]
      simpa [dirOf] using Classical.choose_spec (moveGraph_adj_slot (hadj j))
    exact moveGraph_slot_unique (hadj i) (hadj j) hi hj
  have hcard := Fintype.card_le_of_injective dirOf hdirInj
  simp at hcard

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

/-- If a cell is air after placing `C`, it was already air before placing `C`. -/
theorem air_of_air_place {w : World} {C X : Pos} (h : (w.place C).Air X) : w.Air X := by
  intro hs
  exact h (Or.inr hs)

/-- If a side stance and the post-placement stub are both standable, they are in
the same post-placement navmesh component. -/
theorem sideStance_adj_stub_after_place {w : World} {S h : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h)
    (hstub : (w.place S).Valid (Stub S))
    (hside : (w.place S).Valid h) :
    (w.place S).moveGraph.Adj (Stub S) h := by
  have hflat := sideStance_flatNeighbor hh
  refine (SimpleGraph.fromRel_adj (w.place S).Step (Stub S) h).mpr ⟨?_, Or.inl ?_⟩
  · rw [hflat]
    exact Ne.symm (Pos.horiz_ne_self (Stub S) dir)
  · exact ⟨hstub, hside, dir, Or.inl hflat⟩

/-- If the jump stance is valid, the side stance is valid, and the jump headroom
exists, then the jump stance is already connected to that side stance before the
placement. -/
theorem jumpStance_adj_sideStance_before_place {w : World} {S h : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h)
    (hjump : w.Valid S)
    (hside : w.Valid h)
    (hhead : w.Air (Pos.up (Pos.up S))) :
    w.moveGraph.Adj S h := by
  subst h
  refine (SimpleGraph.fromRel_adj w.Step S (Pos.up (Pos.horiz S dir))).mpr ⟨?_, Or.inl ?_⟩
  · intro h
    have hy := congrArg Pos.y h
    cases dir <;> simp [Pos.horiz, Pos.up] at hy
  · exact ⟨hjump, hside, dir, Or.inr ⟨rfl, hhead⟩⟩

/-- A player position away from the placed cell (and whose head is away from it)
stays a player position: placing only adds solidity, and the two air cells are
untouched. -/
theorem valid_place_of_valid {w : World} {C p : Pos} (h : w.Valid p)
    (hp : p ≠ C) (hpu : Pos.up p ≠ C) : (w.place C).Valid p := by
  obtain ⟨hair, hairu, hsolid⟩ := h
  exact ⟨air_place_of_air hair hp, air_place_of_air hairu hpu, Or.inr hsolid⟩

/-- A side-place stance for `S` remains a valid player position after `S` is
placed: the placement cell is neither its feet nor its head. -/
theorem sideStance_valid_after_place_of_valid {w : World} {S h : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h) (hvalid : w.Valid h) :
    (w.place S).Valid h := by
  refine valid_place_of_valid hvalid ?_ ?_
  · subst h
    cases dir <;> exact Pos.ne_of_y_ne (by simp [Pos.horiz, Pos.up])
  · subst h
    cases dir <;> exact Pos.ne_of_y_ne (by simp [Pos.horiz, Pos.up]; omega)

/-- Two side-place stances for the same block are connected in the true
post-placement navmesh through the new stub `S.up`. -/
theorem sideStances_reachable_after_place {w : World} {S a b : Pos} {dirA dirB : Pos.Dir}
    (ha : SideStance S dirA a)
    (hb : SideStance S dirB b)
    (hstub : (w.place S).Valid (Stub S))
    (hva : w.Valid a)
    (hvb : w.Valid b) :
    (w.place S).moveGraph.Reachable a b := by
  have haValid : (w.place S).Valid a := sideStance_valid_after_place_of_valid ha hva
  have hbValid : (w.place S).Valid b := sideStance_valid_after_place_of_valid hb hvb
  have hAdjA : (w.place S).moveGraph.Adj (Stub S) a :=
    sideStance_adj_stub_after_place ha hstub haValid
  have hAdjB : (w.place S).moveGraph.Adj (Stub S) b :=
    sideStance_adj_stub_after_place hb hstub hbValid
  exact hAdjA.symm.reachable.trans hAdjB.reachable

/--
Two valid physical stances for the same placement are never able to act as two
independent same-work components in the relevant geometry:

* if either is the jump stance, the two stances are already connected before
  placement by the jump/ascend move, using the headroom that the post-placement
  stub needs;
* if both are side stances, they are connected after placement through the new
  stub `S.up`.

This is the local form of the "one work cannot enliven two genuinely separate
prongs" argument. -/
theorem potentialStances_reachable_before_or_after_place {w : World} {S a b : Pos}
    (ha : PotentialStance S a)
    (hb : PotentialStance S b)
    (hstub : (w.place S).Valid (Stub S))
    (hva : w.Valid a)
    (hvb : w.Valid b) :
    w.moveGraph.Reachable a b ∨ (w.place S).moveGraph.Reachable a b := by
  have hhead : w.Air (Pos.up (Pos.up S)) := by
    simpa [Stub, Pos.up] using air_of_air_place hstub.2.1
  rcases ha with rfl | ⟨dirA, hsideA⟩
  · rcases hb with rfl | ⟨dirB, hsideB⟩
    · exact Or.inl (SimpleGraph.Reachable.refl _)
    · exact Or.inl (jumpStance_adj_sideStance_before_place hsideB hva hvb hhead).reachable
  · rcases hb with rfl | ⟨dirB, hsideB⟩
    · exact Or.inl (jumpStance_adj_sideStance_before_place hsideA hvb hva hhead).symm.reachable
    · exact Or.inr (sideStances_reachable_after_place hsideA hsideB hstub hva hvb)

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

/-- A valid side stance is standing on the horizontal neighbor block. -/
theorem sideStance_support_solid {w : World} {S h : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h) (hvalid : w.Valid h) :
    w.solid (Pos.horiz S dir) := by
  subst h
  simpa [World.Valid, SideStance] using hvalid.2.2

/--
If a side stance exists in direction `dir`, then the lower blade position
`S.down.down` cannot ascend in that same slot: the would-be ascend target's
head is the side-stance support block, which is solid.
-/
theorem sideStance_same_slot_ascend_target_invalid
    {w : World} {S h : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h) (hvalid : w.Valid h) :
    ¬ w.Valid (Pos.up (Pos.horiz (Pos.down2 S) dir)) := by
  intro hv
  have hsolid : w.solid (Pos.horiz S dir) := sideStance_support_solid hh hvalid
  have hair : w.Air (Pos.horiz S dir) := by
    cases dir <;> simpa [World.Valid, Pos.down2, Pos.horiz, Pos.up, Pos.down] using hv.2.1
  exact hair hsolid

/-- A flat edge in a blade slot survives placing the headroom cell. -/
theorem moveGraph_flat_slot_survives_place_headroom {w : World} {D : Pos} (dir : Pos.Dir)
    (hadj : w.moveGraph.Adj D (Pos.horiz D dir)) :
    (w.place (Pos.up (Pos.up D))).moveGraph.Adj D (Pos.horiz D dir) := by
  obtain ⟨hne, hor⟩ := (SimpleGraph.fromRel_adj w.Step D (Pos.horiz D dir)).mp hadj
  refine (SimpleGraph.fromRel_adj (w.place (Pos.up (Pos.up D))).Step
    D (Pos.horiz D dir)).mpr ⟨hne, ?_⟩
  rcases hor with hstep | hrev
  · exact Or.inl ((place_headroom_cuts_ascend_only D).2.1 dir hstep)
  · exact Or.inr (step_place hrev
      (Pos.ne_of_y_ne (by simp only [Pos.up_y, Pos.horiz_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y, Pos.horiz_y]; omega))
      (Pos.up_up_horiz_ne_up_up D dir)
      (Pos.ne_of_y_ne (by simp only [Pos.up_y]; omega))
      (Pos.ne_of_y_ne (by simp only [Pos.up_y]; omega)))

/-- A descend edge in a blade slot survives placing the headroom cell. -/
theorem moveGraph_descend_slot_survives_place_headroom {w : World} {D : Pos} (dir : Pos.Dir)
    (hadj : w.moveGraph.Adj D (Pos.down (Pos.horiz D dir))) :
    (w.place (Pos.up (Pos.up D))).moveGraph.Adj D (Pos.down (Pos.horiz D dir)) := by
  obtain ⟨hne, hor⟩ := (SimpleGraph.fromRel_adj w.Step D
    (Pos.down (Pos.horiz D dir))).mp hadj
  refine (SimpleGraph.fromRel_adj (w.place (Pos.up (Pos.up D))).Step
    D (Pos.down (Pos.horiz D dir))).mpr ⟨hne, ?_⟩
  rcases hor with hstep | hrev
  · exfalso
    rcases step_dy hstep with hy | hy <;>
      simp only [Pos.down_y, Pos.horiz_y] at hy <;> omega
  · exact Or.inr ((place_headroom_cuts_ascend_only D).2.2.1 dir hrev)

/--
Correct "side stance consumes a blade slot" form: it does not forbid an edge in
that direction. Instead, it proves any old edge from the blade in that horizontal
slot survives placing `S`. The side support block rules out only the killed ascend
target; the remaining target cases are flat or descend, both preserved by
`place_headroom_cuts_ascend_only`.
-/
theorem sideStance_same_slot_edge_survives_place
    {w : World} {S h q : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h) (hvalid : w.Valid h)
    (hadj : w.moveGraph.Adj (Pos.down2 S) q)
    (hslot : HorizontalSlot (Pos.down2 S) q dir) :
    (w.place S).moveGraph.Adj (Pos.down2 S) q := by
  obtain ⟨height, hq⟩ := moveGraph_adj_target hadj hslot
  cases height with
  | down =>
      have hadjDown :
          w.moveGraph.Adj (Pos.down2 S) (Pos.down (Pos.horiz (Pos.down2 S) dir)) := by
        simpa [SlotHeight.target, hq] using hadj
      simpa [SlotHeight.target, hq] using
        moveGraph_descend_slot_survives_place_headroom (w := w)
          (D := Pos.down2 S) dir hadjDown
  | flat =>
      have hadjFlat :
          w.moveGraph.Adj (Pos.down2 S) (Pos.horiz (Pos.down2 S) dir) := by
        simpa [SlotHeight.target, hq] using hadj
      simpa [SlotHeight.target, hq] using
        moveGraph_flat_slot_survives_place_headroom (w := w)
          (D := Pos.down2 S) dir hadjFlat
  | up =>
      exfalso
      have hvq : w.Valid q := (moveGraph_adj_valid hadj).2
      rw [hq] at hvq
      exact sideStance_same_slot_ascend_target_invalid hh hvalid hvq

/--
Middle-blade analogue: if the blade is `S.down`, a side-stance support block in
direction `dir` rules out every possible old edge from that blade in the same
horizontal slot. Flat and ascend targets put the player's body in the support
block; the descend target would have to ascend through that support as headroom.
-/
theorem sideStance_middle_slot_no_edge
    {w : World} {S h q : Pos} {dir : Pos.Dir}
    (hh : SideStance S dir h) (hvalid : w.Valid h)
    (hadj : w.moveGraph.Adj (Pos.down S) q)
    (hslot : HorizontalSlot (Pos.down S) q dir) :
    False := by
  have hsolid : w.solid (Pos.horiz S dir) := sideStance_support_solid hh hvalid
  obtain ⟨height, hq⟩ := moveGraph_adj_target hadj hslot
  cases height with
  | down =>
      have hrel := (SimpleGraph.fromRel_adj w.Step (Pos.down S) q).mp hadj
      rw [hq] at hrel
      rcases hrel.2 with hstep | hrev
      · rcases step_dy hstep with hy | hy
        · cases dir <;> simp [SlotHeight.target, Pos.down, Pos.horiz] at hy
        · cases dir <;> simp [SlotHeight.target, Pos.down, Pos.horiz] at hy <;> omega
      · obtain ⟨_, _, d', hd'⟩ := hrev
        rcases hd' with hflat | ⟨_hasc, hair⟩
        · have hy := congrArg Pos.y hflat
          cases dir <;> cases d' <;> simp [SlotHeight.target, Pos.down, Pos.horiz] at hy <;> omega
        · have hairSupport : w.Air (Pos.horiz S dir) := by
            cases dir <;> simpa [SlotHeight.target, Pos.down, Pos.horiz, Pos.up] using hair
          exact hairSupport hsolid
  | flat =>
      have hvq : w.Valid q := (moveGraph_adj_valid hadj).2
      rw [hq] at hvq
      have hairSupport : w.Air (Pos.horiz S dir) := by
        cases dir <;>
          simpa [World.Valid, SlotHeight.target, Pos.down, Pos.horiz, Pos.up] using hvq.2.1
      exact hairSupport hsolid
  | up =>
      have hvq : w.Valid q := (moveGraph_adj_valid hadj).2
      rw [hq] at hvq
      have hairSupport : w.Air (Pos.horiz S dir) := by
        cases dir <;>
          simpa [World.Valid, SlotHeight.target, Pos.down, Pos.horiz, Pos.up] using hvq.1
      exact hairSupport hsolid

end World

/-! ## Tree counting -/

/--
The counting obstruction (the finite-tree branch-count bound; `OUTLINE.md` §3).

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
    {V : Type*} [Fintype V]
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
Finite nontrivial tree form of the leaf/branch bound (`OUTLINE.md` §3).
-/
theorem tree_branch_count_bound
    {V : Type*} [Fintype V] [Nontrivial V]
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

theorem degree_ge_three_of_three_neighbors
    {V : Type*} {G : SimpleGraph V} {v a b c : V}
    [Fintype (G.neighborSet v)]
    (ha : G.Adj v a) (hb : G.Adj v b) (hc : G.Adj v c)
    (hab : a ≠ b) (hac : a ≠ c) (hbc : b ≠ c) :
    3 ≤ G.degree v := by
  classical
  let f : Fin 3 → G.neighborSet v := fun i =>
    if h0 : i = 0 then ⟨a, by simpa [h0] using ha⟩
    else if h1 : i = 1 then ⟨b, by simpa [h1] using hb⟩
    else ⟨c, by
      have hi : i = 2 := by omega
      simpa [hi] using hc⟩
  have hinj : Function.Injective f := by
    intro i j hij
    fin_cases i <;> fin_cases j <;>
      simp [f, hab, hac, hbc, Ne.symm hab, Ne.symm hac, Ne.symm hbc] at hij ⊢
  have hle : Fintype.card (Fin 3) ≤ Fintype.card (G.neighborSet v) :=
    Fintype.card_le_of_injective f hinj
  rw [SimpleGraph.card_neighborSet_eq_degree] at hle
  simpa using hle

theorem degree_ge_two_of_two_neighbors
    {V : Type*} {G : SimpleGraph V} {v a b : V}
    [Fintype (G.neighborSet v)]
    (ha : G.Adj v a) (hb : G.Adj v b) (hab : a ≠ b) :
    2 ≤ G.degree v := by
  classical
  let f : Fin 2 → G.neighborSet v := fun i =>
    if h0 : i = 0 then ⟨a, by simpa [h0] using ha⟩
    else ⟨b, by
      have hi : i = 1 := by omega
      simpa [hi] using hb⟩
  have hinj : Function.Injective f := by
    intro i j hij
    fin_cases i <;> fin_cases j <;> simp [f, hab, Ne.symm hab] at hij ⊢
  have hle : Fintype.card (Fin 2) ≤ Fintype.card (G.neighborSet v) :=
    Fintype.card_le_of_injective f hinj
  rw [SimpleGraph.card_neighborSet_eq_degree] at hle
  simpa using hle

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
Formal version of the final contradiction (`OUTLINE.md` §6).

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
below uses the conservative blade-cut graph as `G`; the final tree argument proves
that this conservative definition is incompatible with all nonempty work sets
splitting.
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

/-- Multi-stance liveness: a component is live if it contains any active stance
of some still-pending work. `liveStance w p` is intentionally a relation, so the
planner may choose any subset of a work's physical stances to be live. -/
def GraphComponentLiveMulti
    {V Work : Type}
    (G : SimpleGraph V)
    (liveStance : Work → V → Prop)
    (committed : Work)
    (C : G.ConnectedComponent) : Prop :=
  ∃ w : Work, ∃ p : V, w ≠ committed ∧ liveStance w p ∧ p ∈ C.supp

/-- Abandoned-live component under multi-stance liveness. -/
def GraphAbandonedComponentMulti
    {V Work : Type}
    (G : SimpleGraph V)
    (liveStance : Work → V → Prop)
    (committed : Work)
    (kept : G.ConnectedComponent)
    (C : G.ConnectedComponent) : Prop :=
  C ≠ kept ∧ GraphComponentLiveMulti G liveStance committed C

/-- Graph-level 3-splitter under multi-stance liveness. -/
def GraphThreeSplitterMulti
    {V Work : Type}
    (G : SimpleGraph V)
    (liveStance : Work → V → Prop)
    (committed : Work)
    (kept : G.ConnectedComponent) : Prop :=
  ∃ C₁ C₂ : G.ConnectedComponent,
    C₁ ≠ C₂ ∧
      GraphAbandonedComponentMulti G liveStance committed kept C₁ ∧
      GraphAbandonedComponentMulti G liveStance committed kept C₂

/--
Replacement for the one-stance-per-work counting step. If every pair of active
stances for the same work is reachable in the graph being counted, then two
distinct live components of a multi-stance splitter are witnessed by two distinct
owner works. Enlivening an arbitrary subset of physical stances is therefore
harmless once physical geometry proves same-owner active stances cannot straddle
two counted components. -/
theorem GraphThreeSplitterMulti_has_two_distinct_live_owners
    {V Work : Type} {G : SimpleGraph V} {liveStance : Work → V → Prop}
    {committed : Work} {kept : G.ConnectedComponent}
    (owner_connected :
      ∀ {w : Work} {p q : V}, liveStance w p → liveStance w q → G.Reachable p q)
    (h : GraphThreeSplitterMulti G liveStance committed kept) :
    ∃ w₁ w₂ : Work, w₁ ≠ committed ∧ w₂ ≠ committed ∧ w₁ ≠ w₂ := by
  rcases h with ⟨C₁, C₂, hCne,
    ⟨_hC₁kept, w₁, p₁, hw₁, hp₁live, hp₁C₁⟩,
    ⟨_hC₂kept, w₂, p₂, hw₂, hp₂live, hp₂C₂⟩⟩
  refine ⟨w₁, w₂, hw₁, hw₂, ?_⟩
  intro hw
  apply hCne
  have hreach : G.Reachable p₁ p₂ := owner_connected hp₁live (by simpa [hw] using hp₂live)
  rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hp₂C₂
  have hp₁C₂ : p₁ ∈ C₂.supp := by
    rw [← hp₂C₂, SimpleGraph.ConnectedComponent.mem_supp_iff]
    rw [SimpleGraph.ConnectedComponent.eq]
    exact hreach
  exact ConnectedComponent.eq_of_common_vertex hp₁C₁ hp₁C₂

/--
If every active stance of every still-pending work reaches that work's single
representative stance in the graph being counted, then a multi-stance splitter is
already a single-stance splitter. This is the component-level collapse needed to
reuse the existing tree proof unchanged.
-/
theorem GraphThreeSplitterMulti.to_single_of_connected_to_rep
    {V Work : Type} {G : SimpleGraph V} {liveStance : Work → V → Prop}
    {stanceVertex : Work → V} {committed : Work}
    (connected_to_rep :
      ∀ {w : Work} {p : V}, w ≠ committed → liveStance w p →
        G.Reachable p (stanceVertex w))
    (h : GraphThreeSplitterMulti G liveStance committed
      (G.connectedComponentMk (stanceVertex committed))) :
    GraphThreeSplitter G stanceVertex committed
      (G.connectedComponentMk (stanceVertex committed)) := by
  rcases h with ⟨C₁, C₂, hCne,
    ⟨hC₁kept, w₁, p₁, hw₁, hp₁live, hp₁C₁⟩,
    ⟨hC₂kept, w₂, p₂, hw₂, hp₂live, hp₂C₂⟩⟩
  have hrep₁C₁ : stanceVertex w₁ ∈ C₁.supp := by
    rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hp₁C₁
    rw [← hp₁C₁, SimpleGraph.ConnectedComponent.mem_supp_iff]
    rw [SimpleGraph.ConnectedComponent.eq]
    exact (connected_to_rep hw₁ hp₁live).symm
  have hrep₂C₂ : stanceVertex w₂ ∈ C₂.supp := by
    rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hp₂C₂
    rw [← hp₂C₂, SimpleGraph.ConnectedComponent.mem_supp_iff]
    rw [SimpleGraph.ConnectedComponent.eq]
    exact (connected_to_rep hw₂ hp₂live).symm
  exact ⟨C₁, C₂, hCne,
    ⟨hC₁kept, w₁, hw₁, hrep₁C₁⟩,
    ⟨hC₂kept, w₂, hw₂, hrep₂C₂⟩⟩

/--
If a `G`-walk from `s` to `t` is not an `H`-reachability, then some edge of the
walk is absent from `H`, and the prefix before that edge is still `H`-reachable
from `s`. This is the generic "first cut edge on a path" extraction.
-/
theorem walk_not_reachable_has_bad_edge
    {V : Type*} {G H : SimpleGraph V} {s t : V}
    (W : G.Walk s t) (hnot : ¬ H.Reachable s t) :
    ∃ u v : V, G.Adj u v ∧ ¬ H.Adj u v ∧ H.Reachable s u := by
  induction W with
  | nil => exact absurd (SimpleGraph.Reachable.refl _) hnot
  | @cons u v t hadj tail ih =>
      by_cases hH : H.Adj u v
      · have htail : ¬ H.Reachable v t := fun hr => hnot (hH.reachable.trans hr)
        obtain ⟨a, b, hGab, hbad, hreach⟩ := ih htail
        exact ⟨a, b, hGab, hbad, hH.reachable.trans hreach⟩
      · exact ⟨u, v, hadj, hH, SimpleGraph.Reachable.refl _⟩

/--
Boundary form specialized to deleting one vertex's incident edges. If `d` cannot
reach `t` after deleting `c`'s incidence, and `d` is not itself `c`, then the
surviving `d`-component contains some old neighbor of `c`.
-/
theorem deleteIncidence_separation_has_boundary
    {V : Type*} {G : SimpleGraph V} {c d t : V}
    (W : G.Walk d t)
    (hdc : d ≠ c)
    (hnot : ¬ (G.deleteIncidenceSet c).Reachable d t) :
    ∃ n : V, G.Adj c n ∧ (G.deleteIncidenceSet c).Reachable d n := by
  induction W with
  | nil => exact absurd (SimpleGraph.Reachable.refl _) hnot
  | @cons u v w hadj tail ih =>
      by_cases hvc : v = c
      · subst hvc
        exact ⟨u, hadj.symm, SimpleGraph.Reachable.refl _⟩
      · have hedge : (G.deleteIncidenceSet c).Adj u v :=
          SimpleGraph.deleteIncidenceSet_adj.mpr ⟨hadj, hdc, hvc⟩
        have htail : ¬ (G.deleteIncidenceSet c).Reachable v w :=
          fun hr => hnot (hedge.reachable.trans hr)
        obtain ⟨n, hcn, hreach⟩ := ih hvc htail
        exact ⟨n, hcn, hedge.reachable.trans hreach⟩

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

/-- Refinement transfer for the multi-stance splitter property. -/
theorem GraphThreeSplitterMulti.mono_le
    {V Work : Type} {H G : SimpleGraph V} (hHG : H ≤ G)
    {liveStance : Work → V → Prop} {committed : Work} {keptVertex : V}
    (h : GraphThreeSplitterMulti G liveStance committed
      (G.connectedComponentMk keptVertex)) :
    GraphThreeSplitterMulti H liveStance committed
      (H.connectedComponentMk keptVertex) := by
  obtain ⟨C₁, C₂, hCne,
    ⟨hC₁kept, v₁, p₁, hv₁, hp₁live, hp₁mem⟩,
    ⟨hC₂kept, v₂, p₂, hv₂, hp₂live, hp₂mem⟩⟩ := h
  rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hp₁mem hp₂mem
  refine ⟨H.connectedComponentMk p₁, H.connectedComponentMk p₂, ?_,
          ⟨?_, v₁, p₁, hv₁, hp₁live, ?_⟩,
          ⟨?_, v₂, p₂, hv₂, hp₂live, ?_⟩⟩
  · intro hD
    rw [SimpleGraph.ConnectedComponent.eq] at hD
    apply hCne
    rw [← hp₁mem, ← hp₂mem, SimpleGraph.ConnectedComponent.eq]
    exact hD.mono hHG
  · intro hD
    rw [SimpleGraph.ConnectedComponent.eq] at hD
    apply hC₁kept
    rw [← hp₁mem, SimpleGraph.ConnectedComponent.eq]
    exact hD.mono hHG
  · exact (SimpleGraph.ConnectedComponent.mem_supp_iff _ _).mpr rfl
  · intro hD
    rw [SimpleGraph.ConnectedComponent.eq] at hD
    apply hC₂kept
    rw [← hp₂mem, SimpleGraph.ConnectedComponent.eq]
    exact hD.mono hHG
  · exact (SimpleGraph.ConnectedComponent.mem_supp_iff _ _).mpr rfl

/-! ## Original state and graph reduction -/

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
  /-- The representative stance is one of the physical stances for this work. -/
  stance_potential : ∀ w : Work, PotentialStance (block w) (pos (stanceVertex w))
  /-- The current normalized blade vertex for this work. -/
  blade : Work → Vertex
  /-- The blade vertex is one of `{block, block.down, block.down.down}`. -/
  blade_candidate : ∀ w : Work, BladeCandidate (block w) (pos (blade w))
  eligible : Pos → Prop
  work_eligible : ∀ w : Work, eligible (block w)
  frozen : FrozenInvariant eligible
  /-- Open-sky lemma, air half: the two cells above every current work's 3x3
  footprint are currently air. -/
  open_sky_air : ∀ (w : Work) (p : Pos), OpenSkyBoxAbove (block w) p → world.Air p
  /-- Open-sky lemma, work half: no current work intends to place a block inside
  another current work's open-sky box. -/
  open_sky_no_work : ∀ (w other : Work), ¬ OpenSkyBoxAbove (block w) (block other)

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

/-- A current navmesh vertex is one of the physical stances for `w`'s block. -/
def potentialStanceVertex (S : OriginalState) (w : S.Work) (v : S.Vertex) : Prop :=
  PotentialStance (S.block w) (S.pos v)

/-- The representative stance is physically valid for its work. -/
theorem stanceVertex_potential (S : OriginalState) (w : S.Work) :
    S.potentialStanceVertex w (S.stanceVertex w) :=
  S.stance_potential w

/-- A live-stance relation selects an arbitrary subset of physical stances. -/
def PhysicallyValidLiveStance (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) :
    Prop :=
  ∀ {w : S.Work} {v : S.Vertex}, liveStance w v → S.potentialStanceVertex w v

/--
Original-state lift of `potentialStances_reachable_before_or_after_place`.
Any two valid physical stance vertices for the same work are connected either in
the current full movement graph, or in the true full movement graph after that
work's block is placed. The second case is exactly the side/side case connected
through the new stub `block.up`.
-/
theorem potentialStance_vertices_reachable_before_or_after_own_place
    (S : OriginalState) {w : S.Work} {a b : S.Vertex}
    (ha : S.potentialStanceVertex w a)
    (hb : S.potentialStanceVertex w b)
    (hstub : (S.world.place (S.block w)).Valid (Stub (S.block w))) :
    S.world.moveGraph.Reachable (S.pos a) (S.pos b) ∨
      (S.world.place (S.block w)).moveGraph.Reachable (S.pos a) (S.pos b) :=
  World.potentialStances_reachable_before_or_after_place ha hb hstub
    (S.vertex_valid a) (S.vertex_valid b)

/-- Distinct side-stance vertices for one work consume distinct cardinal directions. -/
theorem sideStance_dirs_distinct_of_vertices_ne
    (S : OriginalState) {w : S.Work} {a b : S.Vertex} {dirA dirB : Pos.Dir}
    (ha : SideStance (S.block w) dirA (S.pos a))
    (hb : SideStance (S.block w) dirB (S.pos b))
    (hne : a ≠ b) :
    dirA ≠ dirB :=
  sideStance_dir_ne_of_pos_ne ha hb (fun hpos => hne (S.pos_injective hpos))

/--
Shape split for a distinct pair of physical stances of the same work. Either one
of them is the jump-place stance, or both are side-place stances with explicit
directions.
-/
theorem potentialStance_pair_cases_of_ne
    (S : OriginalState) {w : S.Work} {a b : S.Vertex}
    (ha : S.potentialStanceVertex w a)
    (hb : S.potentialStanceVertex w b)
    (hne : a ≠ b) :
    (S.pos a = S.block w ∧ ∃ dirB, SideStance (S.block w) dirB (S.pos b)) ∨
    ((∃ dirA, SideStance (S.block w) dirA (S.pos a)) ∧ S.pos b = S.block w) ∨
    (∃ dirA dirB,
      SideStance (S.block w) dirA (S.pos a) ∧
      SideStance (S.block w) dirB (S.pos b) ∧ dirA ≠ dirB) := by
  rcases ha with haJump | ⟨dirA, haSide⟩
  · rcases hb with hbJump | ⟨dirB, hbSide⟩
    · exfalso
      apply hne
      exact S.pos_injective (by rw [haJump, hbJump])
    · exact Or.inl ⟨haJump, dirB, hbSide⟩
  · rcases hb with hbJump | ⟨dirB, hbSide⟩
    · exact Or.inr (Or.inl ⟨⟨dirA, haSide⟩, hbJump⟩)
    · exact Or.inr (Or.inr ⟨dirA, dirB, haSide, hbSide,
        S.sideStance_dirs_distinct_of_vertices_ne haSide hbSide hne⟩)

/-- Distinct works have distinct normalized blade vertices. -/
theorem blade_injective (S : OriginalState) : Function.Injective S.blade := by
  intro w₁ w₂ hblade
  exact S.sameBlade_sameWork
    (D := S.pos (S.blade w₁))
    (S.blade_candidate w₁)
    (by simpa [hblade] using S.blade_candidate w₂)

/-- **§9.5 keep-upper, step 1 (P-1 + L1 geometry).**  Given Rule P-1 -- a block is
placed at or below the player's feet, so `block w` is at or below the placing stance's
height (`hP1`) -- the blade sits at or below the stance too: by L1 (`blade_candidate`)
the blade is the placed cell or one/two below it, never above.  This is the height
half of "the player remains on the side above the work it cuts off": the cut at the
blade is below the stance, so the stance is on the upper side. -/
theorem blade_y_le_stance (S : OriginalState) (w : S.Work)
    (hP1 : (S.block w).y ≤ (S.pos (S.stanceVertex w)).y) :
    (S.pos (S.blade w)).y ≤ (S.pos (S.stanceVertex w)).y := by
  rcases S.blade_candidate w with h | h | h <;> rw [h]
  · exact hP1
  · simp only [Pos.down_y]; omega
  · simp only [Pos.down2_y]; omega

/-- The blade sits at or below the placed block (L1: it is the placed cell or one/two
below). -/
theorem blade_y_le_block (S : OriginalState) (w : S.Work) :
    (S.pos (S.blade w)).y ≤ (S.block w).y := by
  -- the `blade = block` case closes by `rfl` (`le_refl`); the two below cases need omega
  rcases S.blade_candidate w with h | h | h <;> rw [h] <;>
    simp only [Pos.down_y, Pos.down2_y] <;> omega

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

/-- If two vertices are not reachable after a commit, they are not the same vertex. -/
theorem ne_of_not_committed_reachable
    (S : OriginalState) {committed : S.Work} {a b : S.Vertex}
    (h : ¬ (S.committedGraph committed).Reachable a b) : a ≠ b := by
  intro hab
  subst b
  exact h (SimpleGraph.Reachable.refl _)

/-- No other current work block occupies an open-sky cell above `owner`. -/
theorem block_ne_of_openSkyBox
    (S : OriginalState) {owner other : S.Work} {p : Pos}
    (hsky : OpenSkyBoxAbove (S.block owner) p) :
    p ≠ S.block other := by
  intro hp
  exact S.open_sky_no_work owner other (by simpa [hp] using hsky)

/--
Jump/side case: the direct ascend edge from the jump stance to a side stance of
`owner` survives committing any different work. The only non-endpoint air cell the
edge needs is `owner.block.up.up`; the open-sky invariant says no other work can
be placed there (or in the side stance's feet/head cells), and the air half gives
the original jump headroom.
-/
theorem jump_side_adj_after_other_commit
    (S : OriginalState) {owner committed : S.Work} {jump side : S.Vertex} {dir : Pos.Dir}
    (howner : owner ≠ committed)
    (hjump : S.pos jump = S.block owner)
    (hside : SideStance (S.block owner) dir (S.pos side)) :
    (S.committedGraph committed).Adj jump side := by
  have hJumpValid : S.world.Valid (S.block owner) := by
    simpa [hjump] using S.vertex_valid jump
  have hSideValid : S.world.Valid (S.pos side) := S.vertex_valid side
  have hHead : S.world.Air (Pos.up (Pos.up (S.block owner))) :=
    S.open_sky_air owner (Pos.up (Pos.up (S.block owner))) (openSkyBox_up_up (S.block owner))
  have hOldStep : S.world.Step (S.block owner) (S.pos side) :=
    ⟨hJumpValid, hSideValid, dir, Or.inr ⟨hside, hHead⟩⟩
  have hC_ne_owner : S.block owner ≠ S.block committed := by
    intro h
    exact howner (S.work_ext owner committed h)
  have hC_ne_owner_up : Pos.up (S.block owner) ≠ S.block committed :=
    S.block_ne_of_openSkyBox (openSkyBox_up (S.block owner))
  have hC_ne_owner_up_up : Pos.up (Pos.up (S.block owner)) ≠ S.block committed :=
    S.block_ne_of_openSkyBox (openSkyBox_up_up (S.block owner))
  have hC_ne_side : S.pos side ≠ S.block committed :=
    S.block_ne_of_openSkyBox (sideStance_openSkyBox hside)
  have hC_ne_side_up : Pos.up (S.pos side) ≠ S.block committed :=
    S.block_ne_of_openSkyBox (sideStance_head_openSkyBox hside)
  have hNewStep : (S.world.place (S.block committed)).Step (S.block owner) (S.pos side) :=
    World.step_place hOldStep hC_ne_owner hC_ne_owner_up hC_ne_owner_up_up
      hC_ne_side hC_ne_side_up
  have hne : S.block owner ≠ S.pos side := by
    intro h
    rw [hside] at h
    have hy := congrArg Pos.y h
    cases dir <;> simp [Pos.horiz, Pos.up] at hy
  change (S.world.place (S.block committed)).moveGraph.Adj (S.pos jump) (S.pos side)
  rw [hjump]
  exact (SimpleGraph.fromRel_adj (S.world.place (S.block committed)).Step
    (S.block owner) (S.pos side)).mpr ⟨hne, Or.inl hNewStep⟩

/-- Reachability form of `jump_side_adj_after_other_commit`. -/
theorem jump_side_reachable_after_other_commit
    (S : OriginalState) {owner committed : S.Work} {jump side : S.Vertex} {dir : Pos.Dir}
    (howner : owner ≠ committed)
    (hjump : S.pos jump = S.block owner)
    (hside : SideStance (S.block owner) dir (S.pos side)) :
    (S.committedGraph committed).Reachable jump side :=
  (S.jump_side_adj_after_other_commit howner hjump hside).reachable

/--
Open-sky consequence for the multi-stance proof: if another commit separates two
physical stances of the same work, neither side of the separated pair can be the
jump-place stance. The only remaining shape is side/side in two distinct
directions.
-/
theorem separated_physical_stances_are_side_side
    (S : OriginalState) {owner committed : S.Work} {p : S.Vertex}
    (howner : owner ≠ committed)
    (hp : S.potentialStanceVertex owner p)
    (hsep : ¬ (S.committedGraph committed).Reachable p (S.stanceVertex owner)) :
    ∃ dirP dirRep : Pos.Dir,
      SideStance (S.block owner) dirP (S.pos p) ∧
      SideStance (S.block owner) dirRep (S.pos (S.stanceVertex owner)) ∧
      dirP ≠ dirRep := by
  have hne : p ≠ S.stanceVertex owner := S.ne_of_not_committed_reachable hsep
  rcases S.potentialStance_pair_cases_of_ne hp (S.stanceVertex_potential owner) hne with
    ⟨hjump, dirRep, hsideRep⟩ |
    ⟨⟨dirP, hsideP⟩, hrepJump⟩ |
    ⟨dirP, dirRep, hsideP, hsideRep, hdirs⟩
  · exact (hsep (S.jump_side_reachable_after_other_commit howner hjump hsideRep)).elim
  · have hreach :
        (S.committedGraph committed).Reachable (S.stanceVertex owner) p :=
      S.jump_side_reachable_after_other_commit howner hrepJump hsideP
    exact (hsep hreach.symm).elim
  · exact ⟨dirP, dirRep, hsideP, hsideRep, hdirs⟩

/--
If the owner's blade is the placed block itself, then that blade vertex is the
jump stance and remains connected to every side stance after any other commit.
So another commit cannot separate two side stances of that owner.
-/
theorem sideSide_separation_forbids_block_blade
    (S : OriginalState) {owner committed : S.Work} {p : S.Vertex} {dirP dirRep : Pos.Dir}
    (howner : owner ≠ committed)
    (hblade : S.pos (S.blade owner) = S.block owner)
    (hsideP : SideStance (S.block owner) dirP (S.pos p))
    (hsideRep : SideStance (S.block owner) dirRep (S.pos (S.stanceVertex owner)))
    (hsep : ¬ (S.committedGraph committed).Reachable p (S.stanceVertex owner)) :
    False := by
  have hreachP :
      (S.committedGraph committed).Reachable (S.blade owner) p :=
    S.jump_side_reachable_after_other_commit howner hblade hsideP
  have hreachRep :
      (S.committedGraph committed).Reachable (S.blade owner) (S.stanceVertex owner) :=
    S.jump_side_reachable_after_other_commit howner hblade hsideRep
  exact hsep (hreachP.symm.trans hreachRep)

/--
If `w`'s blade is the lower headroom blade `block.down.down`, then a valid
side-stance direction for `w` is not a direction that committing `w` can sever.
Any old navmesh edge out of the blade in that horizontal slot still exists in
the real post-commit graph.
-/
theorem sideStance_same_slot_edge_in_committedGraph
    (S : OriginalState) {w : S.Work} {stance q : S.Vertex} {dir : Pos.Dir}
    (hblade : S.pos (S.blade w) = Pos.down2 (S.block w))
    (hside : SideStance (S.block w) dir (S.pos stance))
    (hadj : S.graph.Adj (S.blade w) q)
    (hslot : HorizontalSlot (S.pos (S.blade w)) (S.pos q) dir) :
    (S.committedGraph w).Adj (S.blade w) q := by
  change (S.world.place (S.block w)).moveGraph.Adj
    (S.pos (S.blade w)) (S.pos q)
  rw [hblade]
  exact World.sideStance_same_slot_edge_survives_place hside (S.vertex_valid stance)
    (by simpa [hblade] using S.grounded.mp hadj)
    (by simpa [hblade] using hslot)

/--
If `w`'s blade is the middle candidate `block.down`, a valid side stance in
direction `dir` rules out any old graph edge from the blade in that same slot.
-/
theorem middleBlade_no_sideStance_slot_edge
    (S : OriginalState) {w : S.Work} {stance q : S.Vertex} {dir : Pos.Dir}
    (hblade : S.pos (S.blade w) = Pos.down (S.block w))
    (hside : SideStance (S.block w) dir (S.pos stance))
    (hadj : S.graph.Adj (S.blade w) q)
    (hslot : HorizontalSlot (S.pos (S.blade w)) (S.pos q) dir) :
    False := by
  exact World.sideStance_middle_slot_no_edge hside (S.vertex_valid stance)
    (by simpa [hblade] using S.grounded.mp hadj)
    (by simpa [hblade] using hslot)

/--
Middle-blade direction count. With two distinct side stances, their support
directions cannot carry blade edges at all. Therefore three further distinct
blade-edge directions would require five cardinal directions.
-/
theorem middleBlade_two_sideStances_forbid_three_edge_dirs
    (S : OriginalState) {w : S.Work}
    {sideStance₁ sideStance₂ nbr₀ nbr₁ nbr₂ : S.Vertex}
    {sideDir₁ sideDir₂ dir₀ dir₁ dir₂ : Pos.Dir}
    (hblade : S.pos (S.blade w) = Pos.down (S.block w))
    (hside₁ : SideStance (S.block w) sideDir₁ (S.pos sideStance₁))
    (hside₂ : SideStance (S.block w) sideDir₂ (S.pos sideStance₂))
    (hsideVertices : sideStance₁ ≠ sideStance₂)
    (hadj₀ : S.graph.Adj (S.blade w) nbr₀)
    (hadj₁ : S.graph.Adj (S.blade w) nbr₁)
    (hadj₂ : S.graph.Adj (S.blade w) nbr₂)
    (hslot₀ : HorizontalSlot (S.pos (S.blade w)) (S.pos nbr₀) dir₀)
    (hslot₁ : HorizontalSlot (S.pos (S.blade w)) (S.pos nbr₁) dir₁)
    (hslot₂ : HorizontalSlot (S.pos (S.blade w)) (S.pos nbr₂) dir₂)
    (hdir₀₁ : dir₀ ≠ dir₁)
    (hdir₀₂ : dir₀ ≠ dir₂)
    (hdir₁₂ : dir₁ ≠ dir₂) :
    False := by
  have hsideDirs : sideDir₁ ≠ sideDir₂ :=
    S.sideStance_dirs_distinct_of_vertices_ne hside₁ hside₂ hsideVertices
  have hdir₀_side₁ : dir₀ ≠ sideDir₁ := by
    intro h
    exact S.middleBlade_no_sideStance_slot_edge hblade hside₁ hadj₀ (by simpa [h] using hslot₀)
  have hdir₀_side₂ : dir₀ ≠ sideDir₂ := by
    intro h
    exact S.middleBlade_no_sideStance_slot_edge hblade hside₂ hadj₀ (by simpa [h] using hslot₀)
  have hdir₁_side₁ : dir₁ ≠ sideDir₁ := by
    intro h
    exact S.middleBlade_no_sideStance_slot_edge hblade hside₁ hadj₁ (by simpa [h] using hslot₁)
  have hdir₁_side₂ : dir₁ ≠ sideDir₂ := by
    intro h
    exact S.middleBlade_no_sideStance_slot_edge hblade hside₂ hadj₁ (by simpa [h] using hslot₁)
  have hdir₂_side₁ : dir₂ ≠ sideDir₁ := by
    intro h
    exact S.middleBlade_no_sideStance_slot_edge hblade hside₁ hadj₂ (by simpa [h] using hslot₂)
  have hdir₂_side₂ : dir₂ ≠ sideDir₂ := by
    intro h
    exact S.middleBlade_no_sideStance_slot_edge hblade hside₂ hadj₂ (by simpa [h] using hslot₂)
  exact Pos.Dir.no_two_side_dirs_plus_three_other_dirs hsideDirs
    hdir₀_side₁ hdir₀_side₂
    hdir₁_side₁ hdir₁_side₂ hdir₂_side₁ hdir₂_side₂
    hdir₁₀ hdir₂₀ hdir₁₂
where
  hdir₁₀ : dir₁ ≠ dir₀ := fun h => hdir₀₁ h.symm
  hdir₂₀ : dir₂ ≠ dir₀ := fun h => hdir₀₂ h.symm

/--
No different current work has a physical stance at `w`'s middle blade
`block.down`. If that stance were a jump stance, the two works would share a blade
column and violate the frozen/proximity rule. If it were a side stance, `w`'s block
would lie in the other work's open-sky box.
-/
theorem no_potentialStance_at_middle_blade
    (S : OriginalState) {w other : S.Work}
    (hother : other ≠ w)
    (hblade : S.pos (S.blade w) = Pos.down (S.block w)) :
    ¬ S.potentialStanceVertex other (S.blade w) := by
  intro hpot
  rcases hpot with hjump | ⟨dir, hside⟩
  · have hsame : w = other :=
      S.sameBlade_sameWork (S.blade_candidate w) (Or.inl hjump)
    exact hother hsame.symm
  · exact S.open_sky_no_work other w (sideStance_middle_openSkyBox hblade hside)

/--
Contrapositive form used by the cross-hypothetical pigeonhole argument: if an
old blade edge in a direction is genuinely absent after committing the work,
that direction cannot also be occupied by a valid side stance for the same work.
-/
theorem no_sideStance_in_cut_slot
    (S : OriginalState) {w : S.Work} {stance q : S.Vertex} {dir : Pos.Dir}
    (hblade : S.pos (S.blade w) = Pos.down2 (S.block w))
    (hside : SideStance (S.block w) dir (S.pos stance))
    (hadj : S.graph.Adj (S.blade w) q)
    (hslot : HorizontalSlot (S.pos (S.blade w)) (S.pos q) dir)
    (hcut : ¬ (S.committedGraph w).Adj (S.blade w) q) :
    False :=
  hcut (S.sideStance_same_slot_edge_in_committedGraph hblade hside hadj hslot)

/-- A genuinely cut blade edge cannot use any direction occupied by a valid side
stance for the same lower-blade placement. -/
theorem cut_slot_ne_sideStance_dir
    (S : OriginalState) {w : S.Work} {stance q : S.Vertex} {sideDir cutDir : Pos.Dir}
    (hblade : S.pos (S.blade w) = Pos.down2 (S.block w))
    (hside : SideStance (S.block w) sideDir (S.pos stance))
    (hadj : S.graph.Adj (S.blade w) q)
    (hslot : HorizontalSlot (S.pos (S.blade w)) (S.pos q) cutDir)
    (hcut : ¬ (S.committedGraph w).Adj (S.blade w) q) :
    cutDir ≠ sideDir := by
  intro hdir
  exact S.no_sideStance_in_cut_slot hblade hside hadj (by simpa [hdir] using hslot) hcut

/--
Cross-hypothetical direction-count core. If two distinct side stances of a
lower-blade placement are known to be split-relevant, their two side directions
are unavailable as severed slots for that placement (`cut_slot_ne_sideStance_dir`).
If the kept/player side also needs a third direction, then two further genuinely
cut directions would require five cardinal directions.

The remaining geometric work is to derive the `keptDir` hypotheses and the two
cut-edge witnesses from component separation. Once those are available, this
lemma is the pigeonhole contradiction.
-/
theorem lowerBlade_two_sideStances_plus_kept_dir_forbid_two_cut_dirs
    (S : OriginalState) {w : S.Work}
    {sideStance₁ sideStance₂ cutNbr₁ cutNbr₂ : S.Vertex}
    {sideDir₁ sideDir₂ keptDir cutDir₁ cutDir₂ : Pos.Dir}
    (hblade : S.pos (S.blade w) = Pos.down2 (S.block w))
    (hside₁ : SideStance (S.block w) sideDir₁ (S.pos sideStance₁))
    (hside₂ : SideStance (S.block w) sideDir₂ (S.pos sideStance₂))
    (hsideVertices : sideStance₁ ≠ sideStance₂)
    (hkept_side₁ : keptDir ≠ sideDir₁)
    (hkept_side₂ : keptDir ≠ sideDir₂)
    (hcut₁adj : S.graph.Adj (S.blade w) cutNbr₁)
    (hcut₂adj : S.graph.Adj (S.blade w) cutNbr₂)
    (hcut₁slot : HorizontalSlot (S.pos (S.blade w)) (S.pos cutNbr₁) cutDir₁)
    (hcut₂slot : HorizontalSlot (S.pos (S.blade w)) (S.pos cutNbr₂) cutDir₂)
    (hcut₁gone : ¬ (S.committedGraph w).Adj (S.blade w) cutNbr₁)
    (hcut₂gone : ¬ (S.committedGraph w).Adj (S.blade w) cutNbr₂)
    (hcut₁_kept : cutDir₁ ≠ keptDir)
    (hcut₂_kept : cutDir₂ ≠ keptDir)
    (hcutDirs : cutDir₁ ≠ cutDir₂) :
    False := by
  have hsideDirs : sideDir₁ ≠ sideDir₂ :=
    S.sideStance_dirs_distinct_of_vertices_ne hside₁ hside₂ hsideVertices
  have hcut₁_side₁ : cutDir₁ ≠ sideDir₁ :=
    S.cut_slot_ne_sideStance_dir hblade hside₁ hcut₁adj hcut₁slot hcut₁gone
  have hcut₁_side₂ : cutDir₁ ≠ sideDir₂ :=
    S.cut_slot_ne_sideStance_dir hblade hside₂ hcut₁adj hcut₁slot hcut₁gone
  have hcut₂_side₁ : cutDir₂ ≠ sideDir₁ :=
    S.cut_slot_ne_sideStance_dir hblade hside₁ hcut₂adj hcut₂slot hcut₂gone
  have hcut₂_side₂ : cutDir₂ ≠ sideDir₂ :=
    S.cut_slot_ne_sideStance_dir hblade hside₂ hcut₂adj hcut₂slot hcut₂gone
  exact Pos.Dir.no_two_side_dirs_plus_three_other_dirs hsideDirs
    hkept_side₁ hkept_side₂
    hcut₁_side₁ hcut₁_side₂ hcut₂_side₁ hcut₂_side₂
    hcut₁_kept hcut₂_kept hcutDirs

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

/--
Component-boundary extraction for the conservative blade cut. If `x` is separated
from `y` by deleting `w`'s blade incidence, and `x` is not the blade itself, then
the surviving `x`-component contains an old blade neighbor, with its cardinal slot
recorded.
-/
theorem cutGraph_separation_has_boundary_slot
    (S : OriginalState) (w : S.Work) {x y : S.Vertex}
    (hxblade : x ≠ S.blade w)
    (hafter : ¬ (S.cutGraph w).Reachable x y) :
    ∃ q : S.Vertex, ∃ dir : Pos.Dir,
      S.graph.Adj (S.blade w) q ∧
      (S.cutGraph w).Reachable x q ∧
      HorizontalSlot (S.pos (S.blade w)) (S.pos q) dir := by
  obtain ⟨W⟩ := S.graph_connected.preconnected x y
  obtain ⟨q, hadj, hreach⟩ :=
    deleteIncidence_separation_has_boundary (G := S.graph) (c := S.blade w)
      (d := x) (t := y) W hxblade (by simpa [cutGraph] using hafter)
  obtain ⟨dir, hslot⟩ := S.edge_slot hadj
  exact ⟨q, dir, hadj, by simpa [cutGraph] using hreach, hslot⟩

/--
If two vertices were connected in the old navmesh but not after the real commit
of `w`, then some old edge incident to `w`'s blade was genuinely removed by that
commit. This turns component separation into a concrete cut slot.
-/
theorem committed_separation_has_cut_blade_edge
    (S : OriginalState) (w : S.Work) {x y : S.Vertex}
    (hbefore : S.graph.Reachable x y)
    (hafter : ¬ (S.committedGraph w).Reachable x y) :
    ∃ q : S.Vertex, S.graph.Adj (S.blade w) q ∧
      ¬ (S.committedGraph w).Adj (S.blade w) q := by
  obtain ⟨W⟩ := hbefore
  obtain ⟨u, v, hGuv, hbad, _hprefix⟩ :=
    walk_not_reachable_has_bad_edge (G := S.graph) (H := S.committedGraph w) W hafter
  have hworldAdj : S.world.moveGraph.Adj (S.pos u) (S.pos v) := S.grounded.mp hGuv
  have hworldCut : ¬ (S.world.place (S.block w)).moveGraph.Adj (S.pos u) (S.pos v) := by
    intro h
    exact hbad h
  have hincident : S.pos u = S.pos (S.blade w) ∨ S.pos v = S.pos (S.blade w) := by
    exact affected_edge_incident_to_blade
      (S := S.block w) (D := S.pos (S.blade w))
      (hDvalid := S.vertex_valid (S.blade w))
      (hDcandidate := S.blade_candidate w)
      (hu := S.vertex_valid u) (hv := S.vertex_valid v)
      (World.moveGraph_place_cut_reads_air hworldAdj hworldCut)
  rcases hincident with hu | hv
  · have hu' : u = S.blade w := S.pos_injective hu
    refine ⟨v, ?_, ?_⟩
    · simpa [hu'] using hGuv
    · intro h
      exact hbad (by simpa [hu'] using h)
  · have hv' : v = S.blade w := S.pos_injective hv
    refine ⟨u, ?_, ?_⟩
    · simpa [hv'] using hGuv.symm
    · intro h
      exact hbad (by simpa [hv'] using h.symm)

/-- Slot-refined form of `committed_separation_has_cut_blade_edge`. -/
theorem committed_separation_has_cut_blade_slot
    (S : OriginalState) (w : S.Work) {x y : S.Vertex}
    (hbefore : S.graph.Reachable x y)
    (hafter : ¬ (S.committedGraph w).Reachable x y) :
    ∃ q : S.Vertex, ∃ dir : Pos.Dir,
      S.graph.Adj (S.blade w) q ∧
      HorizontalSlot (S.pos (S.blade w)) (S.pos q) dir ∧
      ¬ (S.committedGraph w).Adj (S.blade w) q := by
  obtain ⟨q, hadj, hcut⟩ := S.committed_separation_has_cut_blade_edge w hbefore hafter
  obtain ⟨dir, hslot⟩ := S.edge_slot hadj
  exact ⟨q, dir, hadj, hslot, hcut⟩

/-- **§9.5 keep-upper (navmesh, edge form).**  Committing `e` cannot sever a navmesh
edge between two vertices *strictly above* the placed block `block e`.  The blade
sits at or below the block (`blade_y_le_block`), so an above-block vertex is never the
blade; deleting the blade's incidence therefore leaves such an edge untouched.  This
is the navmesh content of "the player remains above the work it cuts off": the entire
upper navmesh survives the cut. -/
theorem upper_edge_survives_cut (S : OriginalState) (e : S.Work) {u v : S.Vertex}
    (hu : (S.block e).y < (S.pos u).y) (hv : (S.block e).y < (S.pos v).y)
    (huv : S.graph.Adj u v) : (S.cutGraph e).Adj u v := by
  have hbe : (S.pos (S.blade e)).y ≤ (S.block e).y := S.blade_y_le_block e
  change (S.graph.deleteIncidenceSet (S.blade e)).Adj u v
  refine SimpleGraph.deleteIncidenceSet_adj.mpr ⟨huv, ?_, ?_⟩
  · intro h; rw [h] at hu; omega
  · intro h; rw [h] at hv; omega

/-- **§9.5 keep-upper (navmesh, reachability form).**  A navmesh path all of whose
vertices lie strictly above the placed block survives committing `e`: the upper region
stays connected through the cut.  So anything the stance can reach via an upper path
-- the player being above the block (P-1) -- it still reaches after the cut, which is
the reachability the `coverage` co-location `hcoE` needs.  Induction on the walk,
edge by edge via `upper_edge_survives_cut`. -/
theorem upper_reachable_survives_cut (S : OriginalState) (e : S.Work) {u v : S.Vertex}
    (W : S.graph.Walk u v) (hW : ∀ x ∈ W.support, (S.block e).y < (S.pos x).y) :
    (S.cutGraph e).Reachable u v := by
  induction W with
  | nil => exact SimpleGraph.Reachable.refl _
  | @cons a b c hadj p ih =>
    have ha : (S.block e).y < (S.pos a).y := hW a (SimpleGraph.Walk.start_mem_support _)
    have hb : (S.block e).y < (S.pos b).y :=
      hW b (by rw [SimpleGraph.Walk.support_cons]; exact List.mem_cons_of_mem _ p.start_mem_support)
    have hsub : ∀ x ∈ p.support, (S.block e).y < (S.pos x).y :=
      fun x hx => hW x (by rw [SimpleGraph.Walk.support_cons]; exact List.mem_cons_of_mem _ hx)
    exact (S.upper_edge_survives_cut e ha hb hadj).reachable.trans (ih hsub)

/-- **Above-block reachability.**  `u` reaches `v` by a navmesh path that stays strictly
above `block e` throughout.  This is the blade-*free* form of the §9.5 keep-upper
co-location: it never mentions the cut, only the geometry "the connecting route is higher
than the placed block." -/
def UpperReachable (S : OriginalState) (e : S.Work) (u v : S.Vertex) : Prop :=
  ∃ W : S.graph.Walk u v, ∀ x ∈ W.support, (S.block e).y < (S.pos x).y

/-- Above-block reachability survives the cut: an `UpperReachable` route is, in
particular, a `cutGraph e`-reachability (`upper_reachable_survives_cut`).  This is the
bridge that lets the keep-upper geometry discharge a blade-mentioning co-location
hypothesis. -/
theorem cutGraph_reachable_of_upper (S : OriginalState) {e : S.Work} {u v : S.Vertex}
    (h : S.UpperReachable e u v) : (S.cutGraph e).Reachable u v := by
  obtain ⟨W, hW⟩ := h
  exact S.upper_reachable_survives_cut e W hW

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

/-- Multi-stance conservative liveness. -/
def componentLiveMulti (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop)
    (w : S.Work) (C : S.CutComponent w) : Prop :=
  GraphComponentLiveMulti (S.cutGraph w) liveStance w C

/-- Conservative abandoned live component for `w`: live, and not the kept side. -/
def abandonedComponent (S : OriginalState) (w : S.Work) (C : S.CutComponent w) : Prop :=
  GraphAbandonedComponent (S.cutGraph w) S.stanceVertex w (S.keptComponent w) C

/-- Multi-stance conservative abandoned-live component. -/
def abandonedComponentMulti (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop)
    (w : S.Work) (C : S.CutComponent w) : Prop :=
  GraphAbandonedComponentMulti (S.cutGraph w) liveStance w (S.keptComponent w) C

/-- A work is short in a post-cut component if its representative stance and
normalized blade vertex both lie in that component. -/
def shortInComponent (S : OriginalState) (C : Set S.Vertex) (w : S.Work) : Prop :=
  S.stanceVertex w ∈ C ∧ S.blade w ∈ C

/--
Concrete conservative 3-splitter definition used in this file.

Committing `w` is a 3-splitter if the old-edge blade cut has at least two
distinct abandoned live components.  This is the `H`/tree over-count from the
markdown proof; the real post-commit splitter predicate implies this conservative
predicate by `isThreeSplitter_of_real`.
-/
def isThreeSplitter (S : OriginalState) (w : S.Work) : Prop :=
  GraphThreeSplitter (S.cutGraph w) S.stanceVertex w (S.keptComponent w)

/-- Conservative 3-splitter under arbitrary physical stance-subset liveness. -/
def isThreeSplitterMulti (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop)
    (w : S.Work) : Prop :=
  GraphThreeSplitterMulti (S.cutGraph w) liveStance w (S.keptComponent w)

/--
An abandoned conservative multi-live component either is live at the deleted blade
vertex itself, or it contains a surviving boundary neighbor of the blade. The
second case records the boundary edge's cardinal slot.
-/
theorem abandonedComponentMulti_boundary_or_blade_live
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) {w : S.Work}
    {C : S.CutComponent w}
    (hC : S.abandonedComponentMulti liveStance w C) :
    (∃ owner : S.Work, ∃ p : S.Vertex,
      owner ≠ w ∧ liveStance owner p ∧ p ∈ C.supp ∧ p = S.blade w) ∨
    (∃ q : S.Vertex, ∃ dir : Pos.Dir,
      S.graph.Adj (S.blade w) q ∧
      q ∈ C.supp ∧
      HorizontalSlot (S.pos (S.blade w)) (S.pos q) dir) := by
  rcases hC with ⟨hCkept, owner, p, howner, hpLive, hpC⟩
  by_cases hpblade : p = S.blade w
  · exact Or.inl ⟨owner, p, howner, hpLive, hpC, hpblade⟩
  · have hnot : ¬ (S.cutGraph w).Reachable p (S.stanceVertex w) := by
      intro hreach
      apply hCkept
      rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hpC
      rw [← hpC]
      unfold keptComponent
      rw [SimpleGraph.ConnectedComponent.eq]
      exact hreach
    obtain ⟨q, dir, hadj, hpq, hslot⟩ :=
      S.cutGraph_separation_has_boundary_slot w hpblade hnot
    have hqC : q ∈ C.supp := by
      rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hpC
      rw [← hpC, SimpleGraph.ConnectedComponent.mem_supp_iff]
      rw [SimpleGraph.ConnectedComponent.eq]
      exact hpq.symm
    exact Or.inr ⟨q, dir, hadj, hqC, hslot⟩

/--
Two-component form of `abandonedComponentMulti_boundary_or_blade_live`. A
conservative multi-3-splitter either has an abandoned component made live at the
blade vertex itself, or it supplies two boundary edges in distinct cardinal
directions.
-/
theorem isThreeSplitterMulti_boundary_slots_or_blade_live
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) {w : S.Work}
    (h : S.isThreeSplitterMulti liveStance w) :
    (∃ C : S.CutComponent w,
      S.abandonedComponentMulti liveStance w C ∧
      ∃ owner : S.Work, ∃ p : S.Vertex,
        owner ≠ w ∧ liveStance owner p ∧ p ∈ C.supp ∧ p = S.blade w) ∨
    (∃ C₁ C₂ : S.CutComponent w,
      ∃ q₁ q₂ : S.Vertex, ∃ dir₁ dir₂ : Pos.Dir,
        C₁ ≠ C₂ ∧
        S.abandonedComponentMulti liveStance w C₁ ∧
        S.abandonedComponentMulti liveStance w C₂ ∧
        S.graph.Adj (S.blade w) q₁ ∧
        q₁ ∈ C₁.supp ∧
        HorizontalSlot (S.pos (S.blade w)) (S.pos q₁) dir₁ ∧
        S.graph.Adj (S.blade w) q₂ ∧
        q₂ ∈ C₂.supp ∧
        HorizontalSlot (S.pos (S.blade w)) (S.pos q₂) dir₂ ∧
        dir₁ ≠ dir₂) := by
  rcases h with ⟨C₁, C₂, hCne, hC₁, hC₂⟩
  rcases S.abandonedComponentMulti_boundary_or_blade_live liveStance hC₁ with hblade₁ | hboundary₁
  · exact Or.inl ⟨C₁, hC₁, hblade₁⟩
  rcases S.abandonedComponentMulti_boundary_or_blade_live liveStance hC₂ with hblade₂ | hboundary₂
  · exact Or.inl ⟨C₂, hC₂, hblade₂⟩
  rcases hboundary₁ with ⟨q₁, dir₁, hadj₁, hq₁C₁, hslot₁⟩
  rcases hboundary₂ with ⟨q₂, dir₂, hadj₂, hq₂C₂, hslot₂⟩
  have hdirs : dir₁ ≠ dir₂ := by
    intro hdir
    have hq : q₁ = q₂ :=
      S.edge_slot_unique hadj₁ hadj₂ hslot₁ (by simpa [hdir] using hslot₂)
    apply hCne
    exact ConnectedComponent.eq_of_common_vertex hq₁C₁ (by simpa [← hq] using hq₂C₂)
  exact Or.inr ⟨C₁, C₂, q₁, q₂, dir₁, dir₂, hCne, hC₁, hC₂,
    hadj₁, hq₁C₁, hslot₁, hadj₂, hq₂C₂, hslot₂, hdirs⟩

/--
Middle-blade side/side obstruction, modulo the only remaining exceptional shape:
an abandoned component live exactly at the deleted blade vertex. If there is no
such blade-live component, then the kept component boundary plus the two abandoned
component boundaries give three distinct blade-edge directions, while the two side
stances reserve two more directions.
-/
theorem middleBlade_sideSide_splitter_has_blade_live
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) {w : S.Work} {p : S.Vertex}
    {dirP dirRep : Pos.Dir}
    (hblade : S.pos (S.blade w) = Pos.down (S.block w))
    (hsideP : SideStance (S.block w) dirP (S.pos p))
    (hsideRep : SideStance (S.block w) dirRep (S.pos (S.stanceVertex w)))
    (hsideVertices : p ≠ S.stanceVertex w)
    (hsplit : S.isThreeSplitterMulti liveStance w) :
    ∃ C : S.CutComponent w,
      S.abandonedComponentMulti liveStance w C ∧
      ∃ owner : S.Work, ∃ bladeLive : S.Vertex,
        owner ≠ w ∧ liveStance owner bladeLive ∧
        bladeLive ∈ C.supp ∧ bladeLive = S.blade w := by
  rcases S.isThreeSplitterMulti_boundary_slots_or_blade_live liveStance hsplit with
    hbladeLive | hbounds
  · exact hbladeLive
  rcases hbounds with ⟨C₁, C₂, q₁, q₂, dir₁, dir₂, hCne, hC₁, hC₂,
    hadj₁, hq₁C₁, hslot₁, hadj₂, hq₂C₂, hslot₂, hdir₁₂⟩
  rcases hC₁ with ⟨hC₁kept, owner₁, p₁, _howner₁, _hp₁live, hp₁C₁⟩
  have hrep_ne_blade : S.stanceVertex w ≠ S.blade w := by
    intro h
    have hpos : S.pos (S.stanceVertex w) = S.pos (S.blade w) := by rw [h]
    rw [hblade] at hpos
    rw [hsideRep] at hpos
    have hy := congrArg Pos.y hpos
    cases dirRep <;> simp [Pos.horiz, Pos.up, Pos.down] at hy <;> omega
  have hrep_not_reach_p₁ : ¬ (S.cutGraph w).Reachable (S.stanceVertex w) p₁ := by
    intro hreach
    apply hC₁kept
    rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hp₁C₁
    rw [← hp₁C₁]
    unfold keptComponent
    rw [SimpleGraph.ConnectedComponent.eq]
    exact hreach.symm
  obtain ⟨q₀, dir₀, hadj₀, hrepq₀, hslot₀⟩ :=
    S.cutGraph_separation_has_boundary_slot w hrep_ne_blade hrep_not_reach_p₁
  have hq₀Kept : q₀ ∈ (S.keptComponent w).supp := by
    unfold keptComponent
    rw [SimpleGraph.ConnectedComponent.mem_supp_iff]
    rw [SimpleGraph.ConnectedComponent.eq]
    exact hrepq₀.symm
  have hdir₀₁ : dir₀ ≠ dir₁ := by
    intro hdir
    have hq : q₀ = q₁ :=
      S.edge_slot_unique hadj₀ hadj₁ hslot₀ (by simpa [hdir] using hslot₁)
    exact hC₁kept
      (ConnectedComponent.eq_of_common_vertex hq₁C₁ (by simpa [← hq] using hq₀Kept))
  have hdir₀₂ : dir₀ ≠ dir₂ := by
    intro hdir
    have hq : q₀ = q₂ :=
      S.edge_slot_unique hadj₀ hadj₂ hslot₀ (by simpa [hdir] using hslot₂)
    exact hC₂.1
      (ConnectedComponent.eq_of_common_vertex hq₂C₂ (by simpa [← hq] using hq₀Kept))
  exact False.elim (S.middleBlade_two_sideStances_forbid_three_edge_dirs
    hblade hsideP hsideRep hsideVertices
    hadj₀ hadj₁ hadj₂ hslot₀ hslot₁ hslot₂ hdir₀₁ hdir₀₂ hdir₁₂)

/-- Middle-blade side/side case, fully closed for physically valid live stances. -/
theorem middleBlade_sideSide_not_isThreeSplitterMulti
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) {w : S.Work} {p : S.Vertex}
    {dirP dirRep : Pos.Dir}
    (hphys : S.PhysicallyValidLiveStance liveStance)
    (hblade : S.pos (S.blade w) = Pos.down (S.block w))
    (hsideP : SideStance (S.block w) dirP (S.pos p))
    (hsideRep : SideStance (S.block w) dirRep (S.pos (S.stanceVertex w)))
    (hsideVertices : p ≠ S.stanceVertex w) :
    ¬ S.isThreeSplitterMulti liveStance w := by
  intro hsplit
  obtain ⟨_C, _hC, owner, bladeLive, howner, hLive, _hmem, hbladeLive⟩ :=
    S.middleBlade_sideSide_splitter_has_blade_live liveStance
      hblade hsideP hsideRep hsideVertices hsplit
  subst bladeLive
  exact S.no_potentialStance_at_middle_blade howner hblade (hphys hLive)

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

/-- **At most one abandoned-live fragment of a non-splitter's cut** (the planner never
commits a 3-splitter).  Committing `e` being a non-3-splitter means cutting at its
blade leaves at most one abandoned *live* component besides the kept/player side:
any two are equal.  In the planner's terms, `blade e` has navmesh degree `≤ 4` but its
*abandoned-live* degree is `≤ 1` -- so the placement strands a single live region.
This is immediate: two distinct abandoned-live components *are* a 3-splitter. -/
theorem abandonedComponent_unique_of_not_isThreeSplitter (S : OriginalState) {e : S.Work}
    (he : ¬ S.isThreeSplitter e) {C₁ C₂ : S.CutComponent e}
    (h₁ : S.abandonedComponent e C₁) (h₂ : S.abandonedComponent e C₂) : C₁ = C₂ := by
  by_contra hne
  exact he ⟨C₁, C₂, hne, h₁, h₂⟩

/-- The kept/player component in the **real** post-commit navmesh. -/
def realKeptComponent (S : OriginalState) (w : S.Work) :
    (S.committedGraph w).ConnectedComponent :=
  (S.committedGraph w).connectedComponentMk (S.stanceVertex w)

/-- **Real** 3-splitter: the actual post-commit navmesh `committedGraph` has at
least two distinct abandoned live components.  This is the predicate stated against
the true planner graph, not the conservative over-count. -/
def realThreeSplitter (S : OriginalState) (w : S.Work) : Prop :=
  GraphThreeSplitter (S.committedGraph w) S.stanceVertex w (S.realKeptComponent w)

/-- Real 3-splitter under arbitrary physical stance-subset liveness. -/
def realThreeSplitterMulti (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop)
    (w : S.Work) : Prop :=
  GraphThreeSplitterMulti (S.committedGraph w) liveStance w (S.realKeptComponent w)

/--
Every abandoned live component of a real multi-stance splitter is separated from
the kept side by at least one concrete blade edge that the real commit actually
removed. This extracts the two cut-prong slots needed by the lower-blade
pigeonhole argument.
-/
theorem realThreeSplitterMulti_has_two_cut_blade_slots
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) {w : S.Work}
    (h : S.realThreeSplitterMulti liveStance w) :
    ∃ q₁ q₂ : S.Vertex, ∃ dir₁ dir₂ : Pos.Dir,
      S.graph.Adj (S.blade w) q₁ ∧
      HorizontalSlot (S.pos (S.blade w)) (S.pos q₁) dir₁ ∧
      ¬ (S.committedGraph w).Adj (S.blade w) q₁ ∧
      S.graph.Adj (S.blade w) q₂ ∧
      HorizontalSlot (S.pos (S.blade w)) (S.pos q₂) dir₂ ∧
      ¬ (S.committedGraph w).Adj (S.blade w) q₂ := by
  rcases h with ⟨C₁, C₂, _hCne,
    ⟨hC₁kept, owner₁, p₁, _howner₁, _hp₁live, hp₁mem⟩,
    ⟨hC₂kept, owner₂, p₂, _howner₂, _hp₂live, hp₂mem⟩⟩
  have hnot₁ : ¬ (S.committedGraph w).Reachable p₁ (S.stanceVertex w) := by
    intro hreach
    apply hC₁kept
    rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hp₁mem
    rw [← hp₁mem]
    unfold realKeptComponent
    rw [SimpleGraph.ConnectedComponent.eq]
    exact hreach
  have hnot₂ : ¬ (S.committedGraph w).Reachable p₂ (S.stanceVertex w) := by
    intro hreach
    apply hC₂kept
    rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hp₂mem
    rw [← hp₂mem]
    unfold realKeptComponent
    rw [SimpleGraph.ConnectedComponent.eq]
    exact hreach
  obtain ⟨q₁, dir₁, hq₁adj, hq₁slot, hq₁cut⟩ :=
    S.committed_separation_has_cut_blade_slot w
      (S.graph_connected.preconnected p₁ (S.stanceVertex w)) hnot₁
  obtain ⟨q₂, dir₂, hq₂adj, hq₂slot, hq₂cut⟩ :=
    S.committed_separation_has_cut_blade_slot w
      (S.graph_connected.preconnected p₂ (S.stanceVertex w)) hnot₂
  exact ⟨q₁, q₂, dir₁, dir₂, hq₁adj, hq₁slot, hq₁cut, hq₂adj, hq₂slot, hq₂cut⟩

/--
If every active stance of every uncommitted work reaches that work's representative
stance after committing `w`, then multi-stance real splitting implies the existing
single-stance real splitter predicate.
-/
theorem realThreeSplitter_of_realMulti_connected
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) {w : S.Work}
    (connected_to_rep :
      ∀ {owner : S.Work} {p : S.Vertex}, owner ≠ w → liveStance owner p →
        (S.committedGraph w).Reachable p (S.stanceVertex owner))
    (h : S.realThreeSplitterMulti liveStance w) :
    S.realThreeSplitter w :=
  GraphThreeSplitterMulti.to_single_of_connected_to_rep connected_to_rep h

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

/-- Real multi-stance splitters also refine to conservative multi-stance splitters. -/
theorem isThreeSplitterMulti_of_realMulti
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) (w : S.Work)
    (h : S.realThreeSplitterMulti liveStance w) : S.isThreeSplitterMulti liveStance w :=
  GraphThreeSplitterMulti.mono_le (S.cutGraph_le_committedGraph w) h

/-- Real-post-commit version of `middleBlade_sideSide_not_isThreeSplitterMulti`. -/
theorem middleBlade_sideSide_not_realThreeSplitterMulti
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) {w : S.Work} {p : S.Vertex}
    {dirP dirRep : Pos.Dir}
    (hphys : S.PhysicallyValidLiveStance liveStance)
    (hblade : S.pos (S.blade w) = Pos.down (S.block w))
    (hsideP : SideStance (S.block w) dirP (S.pos p))
    (hsideRep : SideStance (S.block w) dirRep (S.pos (S.stanceVertex w)))
    (hsideVertices : p ≠ S.stanceVertex w) :
    ¬ S.realThreeSplitterMulti liveStance w := by
  intro hreal
  exact S.middleBlade_sideSide_not_isThreeSplitterMulti liveStance hphys
    hblade hsideP hsideRep hsideVertices
    (S.isThreeSplitterMulti_of_realMulti liveStance w hreal)

end OriginalState

/-! ## Tree betweenness

This section formalizes the combinatorial core (the abstract tree argument; see
`OUTLINE.md` §5-§6) on an arbitrary finite tree, replacing what were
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

/-- **Nesting core (see OUTLINE.md §5), betweenness form.**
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

/-- If two representatives lie in different sides of `T - a`, then `a` lies on
the tree path between them. -/
theorem between_of_side_ne (hT : T.IsTree) {a x y : V} (hy : y ≠ a)
    (hne : Side T a x ≠ Side T a y) : Between hT x a y := by
  by_contra hbtw
  have hxmem : x ∈ Side T a y := (mem_side_iff_not_between hT hy).2 hbtw
  exact hne (side_eq_of_reach hxmem)

/-- **Nesting on sides.**  If `u` separates `v` from `w`, then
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
(the disjointness lemma, OUTLINE.md §6). -/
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
block-cut tree `T` has been built (see OUTLINE.md §5-§6):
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
§12.5 finish (`not_hasShortWork`) and the branch-count fact that `b(w_A)` lies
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

/-! ### No-short branch data

In the markdown finish, the "no short work" case chooses, for each minimal
fragment `A`, a witness work `w_A` whose single stance lies in `A`, and observes
that `A ↦ b(w_A)` is injective with every `b(w_A)` lying outside the whole family
`M` of minimal fragments.  Both facts are now consequences of the *proved* Lemma
A (disjointness) and the strong §12.5 finish, and need no separate hypothesis:
the short case is in fact impossible, so this branch data always exists. -/

/-- **"Outside `M`".**  No minimal fragment contains any work's blade.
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

/-- **`A ↦ b(w_A)` is injective** (branch-count step): `A ↦ w_A` is injective and
distinct works have distinct blades. -/
theorem chosenBlade_injective : Function.Injective C.chosenBlade := by
  intro M N h
  exact C.chosenWork_injective (C.blade_inj h)

/-- Each chosen branch vertex `b(w_A)` lies outside *every* minimal fragment. -/
theorem chosenBlade_notMem (M N : C.Minimal) : C.chosenBlade M ∉ N.1 :=
  C.blade_notMem_minimal N.2 (C.chosenWork M)

/-! ### Rooted Steiner support

For the residual count we use the minimal subtree spanned by one representative
terminal in each minimal fragment.  The definitions below are deliberately
rooted: fixing a root fragment, the Steiner support is the union of the tree
paths from the root terminal to every other terminal.  This avoids carrying an
extra pair-of-terminals index while describing the same finite subtree. -/

/-- The terminal point used for a minimal fragment: the single stance of its
chosen live witness work. -/
noncomputable def terminal (M : C.Minimal) : V :=
  C.stance (C.chosenWork M)

theorem terminal_mem (M : C.Minimal) : C.terminal M ∈ M.1 :=
  C.chosenWork_stance_mem M

/-- Distinct minimal fragments have distinct representative terminals. -/
theorem terminal_injective : Function.Injective C.terminal := by
  intro M N hMN
  apply Subtype.ext
  apply C.minimal_disjoint M.2 N.2
  refine ⟨C.terminal M, C.terminal_mem M, ?_⟩
  rw [hMN]
  exact C.terminal_mem N

/-- The rooted Steiner support: all vertices on a path from the root terminal to
some minimal-fragment terminal. -/
def SteinerSupport (root : C.Minimal) : Set V :=
  {x | ∃ M : C.Minimal, TreeBetween.Between C.isTree (C.terminal root) x (C.terminal M)}

/-- The single root-to-`M` path support used to build `SteinerSupport`. -/
def RootPath (root M : C.Minimal) : Set V :=
  {x | TreeBetween.Between C.isTree (C.terminal root) x (C.terminal M)}

theorem root_mem_steiner (root : C.Minimal) :
    C.terminal root ∈ C.SteinerSupport root :=
  ⟨root, TreeBetween.between_left C.isTree _ _⟩

theorem terminal_mem_steiner (root M : C.Minimal) :
    C.terminal M ∈ C.SteinerSupport root :=
  ⟨M, TreeBetween.between_right C.isTree _ _⟩

theorem root_mem_rootPath (root M : C.Minimal) :
    C.terminal root ∈ C.RootPath root M :=
  TreeBetween.between_left C.isTree _ _

theorem rootPath_connected (root M : C.Minimal) :
    (T.induce (C.RootPath root M)).Connected := by
  simpa [RootPath, TreeBetween.Between] using
    (TreeBetween.treeWalk C.isTree (C.terminal root) (C.terminal M)).connected_induce_support

/-- The rooted Steiner support is connected: it is a union of connected root
paths, and every root path contains the root terminal. -/
theorem steiner_connected (root : C.Minimal) :
    (T.induce (C.SteinerSupport root)).Connected := by
  classical
  haveI : Nonempty C.Minimal := ⟨root⟩
  let paths : Set (Set V) := Set.range (C.RootPath root)
  have hpaths_nonempty : paths.Nonempty := Set.range_nonempty _
  have hpaths_inter :
      ∀ {s t : Set V}, s ∈ paths → t ∈ paths → (s ∩ t).Nonempty := by
    rintro s t ⟨M, rfl⟩ ⟨N, rfl⟩
    exact ⟨C.terminal root, C.root_mem_rootPath root M, C.root_mem_rootPath root N⟩
  have hpaths_connected :
      ∀ {s : Set V}, s ∈ paths → (T.induce s).Connected := by
    rintro s ⟨M, rfl⟩
    exact C.rootPath_connected root M
  have hsUnion : ⋃₀ paths = C.SteinerSupport root := by
    ext x
    simp [paths, SteinerSupport, RootPath]
  rw [← hsUnion]
  exact T.induce_sUnion_connected_of_pairwise_not_disjoint
    hpaths_nonempty hpaths_inter hpaths_connected

/-- The rooted Steiner graph, as an induced graph on the rooted path support. -/
def steinerGraph (root : C.Minimal) : SimpleGraph (C.SteinerSupport root) :=
  T.induce (C.SteinerSupport root)

theorem steiner_isTree (root : C.Minimal) : (C.steinerGraph root).IsTree where
  connected := C.steiner_connected root
  isAcyclic := C.isTree.isAcyclic.induce _

theorem treeWalk_snd_mem_support {x y : V} (hxy : x ≠ y) :
    (TreeBetween.treeWalk C.isTree x y).snd ∈
      (TreeBetween.treeWalk C.isTree x y).support :=
  List.mem_of_mem_tail
    ((TreeBetween.treeWalk C.isTree x y).snd_mem_tail_support
      (SimpleGraph.Walk.not_nil_of_ne hxy))

/-- If `b` lies on the root-to-`M` terminal path, then the first step from `b`
toward `M` is a vertex of the rooted Steiner support. -/
theorem snd_mem_steiner_of_between_right (root M : C.Minimal) {b : V}
    (hb : TreeBetween.Between C.isTree (C.terminal root) b (C.terminal M))
    (hbM : b ≠ C.terminal M) :
    (TreeBetween.treeWalk C.isTree b (C.terminal M)).snd ∈ C.SteinerSupport root := by
  refine ⟨M, ?_⟩
  unfold TreeBetween.Between
  rw [← TreeBetween.treeWalk_append C.isTree hb,
    SimpleGraph.Walk.mem_support_append_iff]
  exact Or.inr (C.treeWalk_snd_mem_support hbM)

theorem steiner_adj_snd_of_between_right (root M : C.Minimal) {b : V}
    (hbmem : b ∈ C.SteinerSupport root)
    (hb : TreeBetween.Between C.isTree (C.terminal root) b (C.terminal M))
    (hbM : b ≠ C.terminal M) :
    (C.steinerGraph root).Adj ⟨b, hbmem⟩
      ⟨(TreeBetween.treeWalk C.isTree b (C.terminal M)).snd,
        C.snd_mem_steiner_of_between_right root M hb hbM⟩ := by
  simpa [steinerGraph] using
    (TreeBetween.treeWalk C.isTree b (C.terminal M)).adj_snd
      (SimpleGraph.Walk.not_nil_of_ne hbM)

/-- If `b` lies on the root-to-`M` terminal path, then the first step from `b`
back toward the root is also a vertex of the rooted Steiner support. -/
theorem snd_mem_steiner_of_between_left (root M : C.Minimal) {b : V}
    (hb : TreeBetween.Between C.isTree (C.terminal root) b (C.terminal M))
    (hbroot : b ≠ C.terminal root) :
    (TreeBetween.treeWalk C.isTree b (C.terminal root)).snd ∈ C.SteinerSupport root := by
  refine ⟨M, ?_⟩
  apply TreeBetween.between_symm C.isTree
  have hbSym : TreeBetween.Between C.isTree (C.terminal M) b (C.terminal root) :=
    TreeBetween.between_symm C.isTree hb
  unfold TreeBetween.Between
  rw [← TreeBetween.treeWalk_append C.isTree hbSym,
    SimpleGraph.Walk.mem_support_append_iff]
  exact Or.inr (C.treeWalk_snd_mem_support hbroot)

theorem steiner_adj_snd_of_between_left (root M : C.Minimal) {b : V}
    (hbmem : b ∈ C.SteinerSupport root)
    (hb : TreeBetween.Between C.isTree (C.terminal root) b (C.terminal M))
    (hbroot : b ≠ C.terminal root) :
    (C.steinerGraph root).Adj ⟨b, hbmem⟩
      ⟨(TreeBetween.treeWalk C.isTree b (C.terminal root)).snd,
        C.snd_mem_steiner_of_between_left root M hb hbroot⟩ := by
  simpa [steinerGraph] using
    (TreeBetween.treeWalk C.isTree b (C.terminal root)).adj_snd
      (SimpleGraph.Walk.not_nil_of_ne hbroot)

theorem treeWalk_snd_mem_side {b x : V} (hbx : b ≠ x) :
    (TreeBetween.treeWalk C.isTree b x).snd ∈ Side T b x := by
  rw [TreeBetween.mem_side_iff_not_between C.isTree hbx.symm]
  intro hbad
  have hsnd : TreeBetween.Between C.isTree b (TreeBetween.treeWalk C.isTree b x).snd x :=
    C.treeWalk_snd_mem_support hbx
  have hb_snd_ne : b ≠ (TreeBetween.treeWalk C.isTree b x).snd :=
    ((TreeBetween.treeWalk C.isTree b x).adj_snd
      (SimpleGraph.Walk.not_nil_of_ne hbx)).ne
  have hnot :
      ¬ TreeBetween.Between C.isTree x b (TreeBetween.treeWalk C.isTree b x).snd :=
    TreeBetween.between_notMem C.isTree (TreeBetween.between_symm C.isTree hsnd) hb_snd_ne
  exact hnot (TreeBetween.between_symm C.isTree hbad)

theorem side_eq_of_treeWalk_snd_eq {b x y : V} (hbx : b ≠ x) (hby : b ≠ y)
    (h : (TreeBetween.treeWalk C.isTree b x).snd =
      (TreeBetween.treeWalk C.isTree b y).snd) :
    Side T b x = Side T b y := by
  have hx : (TreeBetween.treeWalk C.isTree b x).snd ∈ Side T b x :=
    C.treeWalk_snd_mem_side hbx
  have hy : (TreeBetween.treeWalk C.isTree b x).snd ∈ Side T b y := by
    rw [h]
    exact C.treeWalk_snd_mem_side hby
  exact (side_eq_of_mem hx).symm.trans (side_eq_of_mem hy)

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

/-- A minimal fragment lies in one side of any external vertex, so any point of
the fragment determines the same side as its chosen terminal. -/
theorem minimal_side_terminal_eq {d : V} (M : C.Minimal) (hd : d ∉ M.1) {p : V}
    (hp : p ∈ M.1) : Side T d p = Side T d (C.terminal M) :=
  C.inF_side_const M.2.1 hd hp (C.terminal_mem M)

/-- **Branch separation (proved): `b(w_A)` separates `A` from two others.**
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

/-- Each chosen branch vertex lies on a root-to-terminal path: among the three
terminal-containing sides it separates, at least one is different from the root
side. -/
theorem chosenBlade_between_root_terminal [Finite V] (root M : C.Minimal) :
    ∃ N : C.Minimal,
      TreeBetween.Between C.isTree (C.terminal root) (C.chosenBlade M) (C.terminal N) := by
  obtain ⟨B₁, _B₂, p₀, p₁, _p₂, hp₀, hp₁, _hp₂,
      _hB₁M, _hB₂M, _hB₁₂, h01, _h02, _h12⟩ := C.chosenBlade_separates M
  let b := C.chosenBlade M
  have hbM : b ∉ M.1 := C.chosenBlade_notMem M M
  have hbB₁ : b ∉ B₁.1 := C.chosenBlade_notMem M B₁
  have hterm_ne : ∀ N : C.Minimal, C.terminal N ≠ b := by
    intro N h
    have hbN : b ∈ N.1 := by
      rw [← h]
      exact C.terminal_mem N
    exact C.chosenBlade_notMem M N hbN
  have h0 :
      Side T b p₀ = Side T b (C.terminal M) :=
    C.minimal_side_terminal_eq M hbM hp₀
  have h1 :
      Side T b p₁ = Side T b (C.terminal B₁) :=
    C.minimal_side_terminal_eq B₁ hbB₁ hp₁
  have hM1 :
      Side T b (C.terminal M) ≠ Side T b (C.terminal B₁) := by
    intro h
    exact h01 (h0.trans (h.trans h1.symm))
  by_cases hrootM : Side T b (C.terminal root) = Side T b (C.terminal M)
  · refine ⟨B₁, TreeBetween.between_of_side_ne C.isTree (hterm_ne B₁) ?_⟩
    intro hrootB₁
    exact hM1 (hrootM.symm.trans hrootB₁)
  · exact ⟨M, TreeBetween.between_of_side_ne C.isTree (hterm_ne M) hrootM⟩

theorem chosenBlade_mem_steiner [Finite V] (root M : C.Minimal) :
    C.chosenBlade M ∈ C.SteinerSupport root :=
  C.chosenBlade_between_root_terminal root M

/-- Each chosen blade is a degree-≥3 branch vertex of the rooted Steiner tree.
The three neighbors are the first steps from the blade into the root side and
into two terminal sides different from the root side. -/
theorem chosenBlade_steiner_degree_ge_three [Finite V] (root M : C.Minimal)
    [Fintype ((C.steinerGraph root).neighborSet
      ⟨C.chosenBlade M, C.chosenBlade_mem_steiner root M⟩)] :
    3 ≤ (C.steinerGraph root).degree
      ⟨C.chosenBlade M, C.chosenBlade_mem_steiner root M⟩ := by
  classical
  obtain ⟨B₁, B₂, p₀, p₁, p₂, hp₀, hp₁, hp₂,
      _hB₁M, _hB₂M, _hB₁₂, h01, h02, h12⟩ := C.chosenBlade_separates M
  let b := C.chosenBlade M
  let side : C.Minimal → Set V := fun N => Side T b (C.terminal N)
  have hbmem : b ∈ C.SteinerSupport root := C.chosenBlade_mem_steiner root M
  have hterm_ne : ∀ N : C.Minimal, b ≠ C.terminal N := by
    intro N h
    have hbN : b ∈ N.1 := by
      rw [h]
      exact C.terminal_mem N
    exact C.chosenBlade_notMem M N hbN
  have hbM : b ∉ M.1 := C.chosenBlade_notMem M M
  have hbB₁ : b ∉ B₁.1 := C.chosenBlade_notMem M B₁
  have hbB₂ : b ∉ B₂.1 := C.chosenBlade_notMem M B₂
  have h0 : Side T b p₀ = side M :=
    C.minimal_side_terminal_eq M hbM hp₀
  have h1 : Side T b p₁ = side B₁ :=
    C.minimal_side_terminal_eq B₁ hbB₁ hp₁
  have h2 : Side T b p₂ = side B₂ :=
    C.minimal_side_terminal_eq B₂ hbB₂ hp₂
  have hM1 : side M ≠ side B₁ := by
    intro h
    exact h01 (h0.trans (h.trans h1.symm))
  have hM2 : side M ≠ side B₂ := by
    intro h
    exact h02 (h0.trans (h.trans h2.symm))
  have h12t : side B₁ ≠ side B₂ := by
    intro h
    exact h12 (h1.trans (h.trans h2.symm))
  let bv : C.SteinerSupport root := ⟨b, hbmem⟩
  have degree_of_two_terminal_sides :
      ∀ N₁ N₂ : C.Minimal,
        side root ≠ side N₁ → side root ≠ side N₂ → side N₁ ≠ side N₂ →
        3 ≤ (C.steinerGraph root).degree bv := by
    intro N₁ N₂ hroot1 hroot2 h12side
    have hbtw1 : TreeBetween.Between C.isTree (C.terminal root) b (C.terminal N₁) :=
      TreeBetween.between_of_side_ne C.isTree (hterm_ne N₁).symm hroot1
    have hbtw2 : TreeBetween.Between C.isTree (C.terminal root) b (C.terminal N₂) :=
      TreeBetween.between_of_side_ne C.isTree (hterm_ne N₂).symm hroot2
    let n₀ : C.SteinerSupport root :=
      ⟨(TreeBetween.treeWalk C.isTree b (C.terminal root)).snd,
        C.snd_mem_steiner_of_between_left root N₁ hbtw1 (hterm_ne root)⟩
    let n₁ : C.SteinerSupport root :=
      ⟨(TreeBetween.treeWalk C.isTree b (C.terminal N₁)).snd,
        C.snd_mem_steiner_of_between_right root N₁ hbtw1 (hterm_ne N₁)⟩
    let n₂ : C.SteinerSupport root :=
      ⟨(TreeBetween.treeWalk C.isTree b (C.terminal N₂)).snd,
        C.snd_mem_steiner_of_between_right root N₂ hbtw2 (hterm_ne N₂)⟩
    have hn₀ : (C.steinerGraph root).Adj bv n₀ :=
      C.steiner_adj_snd_of_between_left root N₁ hbmem hbtw1 (hterm_ne root)
    have hn₁ : (C.steinerGraph root).Adj bv n₁ :=
      C.steiner_adj_snd_of_between_right root N₁ hbmem hbtw1 (hterm_ne N₁)
    have hn₂ : (C.steinerGraph root).Adj bv n₂ :=
      C.steiner_adj_snd_of_between_right root N₂ hbmem hbtw2 (hterm_ne N₂)
    have hn₀₁ : n₀ ≠ n₁ := by
      intro h
      apply hroot1
      exact C.side_eq_of_treeWalk_snd_eq (hterm_ne root) (hterm_ne N₁)
        (congrArg Subtype.val h)
    have hn₀₂ : n₀ ≠ n₂ := by
      intro h
      apply hroot2
      exact C.side_eq_of_treeWalk_snd_eq (hterm_ne root) (hterm_ne N₂)
        (congrArg Subtype.val h)
    have hn₁₂ : n₁ ≠ n₂ := by
      intro h
      apply h12side
      exact C.side_eq_of_treeWalk_snd_eq (hterm_ne N₁) (hterm_ne N₂)
        (congrArg Subtype.val h)
    exact degree_ge_three_of_three_neighbors
      (G := C.steinerGraph root) (v := bv) (a := n₀) (b := n₁) (c := n₂)
      hn₀ hn₁ hn₂ hn₀₁ hn₀₂ hn₁₂
  by_cases hrootM : side root = side M
  · exact degree_of_two_terminal_sides B₁ B₂
      (fun h => hM1 (hrootM.symm.trans h))
      (fun h => hM2 (hrootM.symm.trans h))
      h12t
  · by_cases hrootB₁ : side root = side B₁
    · exact degree_of_two_terminal_sides M B₂ hrootM
        (fun h => h12t (hrootB₁.symm.trans h))
        hM2
    · exact degree_of_two_terminal_sides M B₁ hrootM hrootB₁ hM1

/-- Leaves of the rooted Steiner tree are terminals.  If a support vertex lies
strictly inside the root-to-`M` terminal path, the first step toward the root and
the first step toward `M` are distinct adjacent support vertices, so its degree
is at least two. -/
theorem steiner_leaf_terminal [Finite V] (root : C.Minimal)
    [∀ v : C.SteinerSupport root, Fintype ((C.steinerGraph root).neighborSet v)]
    {v : C.SteinerSupport root}
    (hdeg : (C.steinerGraph root).degree v = 1) :
    ∃ M : C.Minimal, v.1 = C.terminal M := by
  classical
  rcases v.2 with ⟨M, hbtw⟩
  by_cases hroot : v.1 = C.terminal root
  · exact ⟨root, hroot⟩
  by_cases hM : v.1 = C.terminal M
  · exact ⟨M, hM⟩
  have hside_ne :
      Side T v.1 (C.terminal root) ≠ Side T v.1 (C.terminal M) := by
    intro hside
    have hmem : C.terminal root ∈ Side T v.1 (C.terminal M) := by
      rw [← hside]
      exact self_mem_side _ _
    have hnot := (TreeBetween.mem_side_iff_not_between C.isTree (Ne.symm hM)).1 hmem
    exact hnot hbtw
  let n₀ : C.SteinerSupport root :=
    ⟨(TreeBetween.treeWalk C.isTree v.1 (C.terminal root)).snd,
      C.snd_mem_steiner_of_between_left root M hbtw hroot⟩
  let n₁ : C.SteinerSupport root :=
    ⟨(TreeBetween.treeWalk C.isTree v.1 (C.terminal M)).snd,
      C.snd_mem_steiner_of_between_right root M hbtw hM⟩
  have hn₀ : (C.steinerGraph root).Adj v n₀ :=
    C.steiner_adj_snd_of_between_left root M v.2 hbtw hroot
  have hn₁ : (C.steinerGraph root).Adj v n₁ :=
    C.steiner_adj_snd_of_between_right root M v.2 hbtw hM
  have hn₀₁ : n₀ ≠ n₁ := by
    intro h
    apply hside_ne
    exact C.side_eq_of_treeWalk_snd_eq hroot hM (congrArg Subtype.val h)
  have htwo : 2 ≤ (C.steinerGraph root).degree v :=
    degree_ge_two_of_two_neighbors hn₀ hn₁ hn₀₁
  omega

/-! ### Tree-level theorem

The two proved facts above combine: no minimal fragment can contain a short work
(`not_hasShortWork`, from the §12.5 finish), yet the short-work lemma (the residual
branch-count, which here is allowed to consume the *proved* disjointness of
minimal fragments) says one must.  Their contradiction is `false_of_lemma8`. -/

/-- Distinct minimal fragments are disjoint — the proved Lemma A, packaged as a
hypothesis the residual count may use. -/
def Disjointness (C : Config T) : Prop :=
  ∀ ⦃A B : Set V⦄, C.IsMin A → C.IsMin B → (A ∩ B).Nonempty → A = B

/-- Some minimal fragment contains a short work (the short-work lemma). -/
def HasShortWork (C : Config T) : Prop :=
  ∃ A : Set V, C.IsMin A ∧ ∃ w : C.Work, C.stance w ∈ A ∧ C.blade w ∈ A

/-- Lemma A, in the packaged form. -/
theorem disjointness (C : Config T) : C.Disjointness :=
  fun _ _ hA hB hI => C.minimal_disjoint hA hB hI

/-- The §12.5 finish: no minimal fragment contains a short work. -/
theorem not_hasShortWork (C : Config T) : ¬ C.HasShortWork := by
  rintro ⟨A, hA, w, _, hbw⟩
  exact C.short_contradiction hA hbw

/-- **Tree-level no-forced-3-split theorem.**  Modulo the short-work lemma (`lemma8`,
the branch-count existence of a short work, allowed to use the proved
disjointness), no `T`-3-splitter configuration exists.  The proof feeds the
proved `disjointness` (Lemma A) into Lemma 8 and contradicts it with the proved
`not_hasShortWork` (the §12.5 finish). -/
theorem false_of_lemma8 (C : Config T)
    (lemma8 : C.Disjointness → C.HasShortWork) : False :=
  C.not_hasShortWork (lemma8 C.disjointness)

/-! ### The contracted-tree branch count (residual, now thinner)

This is the part that genuinely needs the contracted Steiner tree `K` (graph
contraction, absent from mathlib): the branch-count step's "contract each `A ∈ M` to a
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
  Branch : Type*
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

/-- The rooted Steiner tree supplies the residual branch count. -/
noncomputable def branchCount_of_steiner [Finite V] (root : C.Minimal) :
    C.BranchCount := by
  classical
  let minimalFinite : Fintype C.Minimal := Fintype.ofFinite _
  letI : Fintype C.Minimal := minimalFinite
  letI : Fintype (C.SteinerSupport root) := Fintype.ofFinite _
  letI : DecidableRel (C.steinerGraph root).Adj := Classical.decRel _
  haveI : Nontrivial (C.SteinerSupport root) := by
    obtain ⟨B₁, _B₂, _p₀, _p₁, _p₂, _hp₀, _hp₁, _hp₂,
      hB₁root, _hB₂root, _hB₁₂, _h01, _h02, _h12⟩ := C.chosenBlade_separates root
    refine ⟨⟨⟨C.terminal root, C.terminal_mem_steiner root root⟩,
      ⟨C.terminal B₁, C.terminal_mem_steiner root B₁⟩, ?_⟩⟩
    intro h
    apply hB₁root
    apply C.terminal_injective
    exact (congrArg Subtype.val h).symm
  let Branch := {v : C.SteinerSupport root // 3 ≤ (C.steinerGraph root).degree v}
  let branchFinite : Fintype Branch := inferInstance
  letI : Fintype Branch := branchFinite
  let Leaf := {v : C.SteinerSupport root // (C.steinerGraph root).degree v = 1}
  have hLeafLe : Fintype.card Leaf ≤ Fintype.card C.Minimal := by
    let leafTerminal : Leaf → C.Minimal := fun L =>
      (C.steiner_leaf_terminal root L.2).choose
    have hleafTerminal_inj : Function.Injective leafTerminal := by
      intro L₁ L₂ h
      apply Subtype.ext
      apply Subtype.ext
      have h₁ := (C.steiner_leaf_terminal root L₁.2).choose_spec
      have h₂ := (C.steiner_leaf_terminal root L₂.2).choose_spec
      calc
        (L₁.1 : V) = C.terminal (leafTerminal L₁) := h₁
        _ = C.terminal (leafTerminal L₂) := by rw [h]
        _ = (L₂.1 : V) := h₂.symm
    exact Fintype.card_le_of_injective leafTerminal hleafTerminal_inj
  have hTreeBound :
      Fintype.card Branch + 2 ≤ Fintype.card Leaf := by
    simpa [Branch, Leaf] using
      tree_branch_count_bound (C.steinerGraph root) (C.steiner_isTree root)
  have hBound : Fintype.card Branch + 2 ≤ Fintype.card C.Minimal :=
    hTreeBound.trans hLeafLe
  exact {
    Branch := Branch
    branchFinite := branchFinite
    minimalFinite := minimalFinite
    toBranch := fun M =>
      ⟨⟨C.chosenBlade M, C.chosenBlade_mem_steiner root M⟩,
        C.chosenBlade_steiner_degree_ge_three root M⟩
    branchVertex := fun B => B.1.1
    factors := fun _ => rfl
    bound := hBound
  }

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

/-- Under a nonempty work set, the all-3-splitter hypothesis produces at least
one minimal abandoned fragment. -/
theorem exists_minimal [Finite V] [Nonempty C.Work] : Nonempty C.Minimal := by
  let w : C.Work := Classical.arbitrary C.Work
  obtain ⟨v₁, _v₂, hv₁, _hv₂, hk₁, _hk₂, _hne⟩ := C.threeSplitter w
  have hInF : C.InF (Side T (C.blade w) (C.stance v₁)) :=
    ⟨w, v₁, rfl, hv₁, hk₁⟩
  obtain ⟨A, hAmin, _hsub⟩ := C.exists_isMin_subset hInF
  exact ⟨⟨A, hAmin⟩⟩

/-- **Tree-level no-forced-3-split theorem, with the Steiner count constructed.** -/
theorem false_of_steiner [Finite V] [Nonempty C.Work] : False := by
  let root : C.Minimal := Classical.choice C.exists_minimal
  exact C.false_of_branchCount (C.branchCount_of_steiner root)

end Config

end FragmentTree

/-! ## Original-state bridge and final theorem -/

/--
**The block-cut tree, reduced to its essence.**  Rather than assume a whole
`FragmentTree.Config` can be built, we isolate the *two* facts the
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
  `cutGraph w` (the block-cut tree's component correspondence, in the one direction the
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
  /-- The converse lift: a navmesh path avoiding `w`'s blade lifts to a bookkeeping
  path avoiding `w`'s blade node.  Makes the embedding connectivity-faithful both
  ways, which the liveness-hint grounding needs to certify that a still-pending work
  *survives* a placement (is still reachable after the cut). -/
  coFaithful : ∀ (w : S.Work) {x y : S.Vertex},
    (S.cutGraph w).Reachable x y →
    (graph.deleteIncidenceSet (bladeNode w)).Reachable (embed x) (embed y)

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

/-- A navmesh vertex `z` (other than `w`'s blade) reaches its canonical
representative `gRep z` while avoiding the blade node `inr w`: either `z` is
canonical and `gRep z = inl z` (trivially), or `z` is some blade `blade w''` and the
pendant edge `inl (blade w'') -- inr w''` links them (with `w'' ≠ w`, so it avoids
`inr w`). -/
theorem gLink (w : S.Work) {z : S.Vertex} (hz : z ≠ S.blade w) :
    (S.gGraph.deleteIncidenceSet (Sum.inr w)).Reachable (Sum.inl z) (S.gRep z) := by
  unfold gRep
  split
  · rename_i hzr
    have hchoose : S.blade hzr.choose = z := hzr.choose_spec
    have hne : hzr.choose ≠ w := fun he => hz (by rw [← hchoose, he])
    refine SimpleGraph.Adj.reachable ?_
    rw [SimpleGraph.deleteIncidenceSet_adj, gGraph_adj]
    exact ⟨Or.inr ⟨hzr.choose, Or.inl ⟨by rw [hchoose], rfl⟩⟩,
      Sum.inl_ne_inr, fun he => hne (Sum.inr_injective he)⟩
  · exact SimpleGraph.Reachable.refl _

/-- **Co-faithfulness** of the gadget embedding (the converse of `gFaithful`).  A
navmesh path avoiding `w`'s blade lifts, vertex by vertex through `gRep`, to a
bookkeeping path avoiding `w`'s blade node: each navmesh edge maps to a rerouted
gadget edge (`gRep_adj`, off `inr w` since its endpoints avoid `blade w`), and each
endpoint is linked to its representative by `gLink`. -/
theorem gCoFaithful (w : S.Work) {x y : S.Vertex}
    (h : (S.cutGraph w).Reachable x y) :
    (S.gGraph.deleteIncidenceSet (Sum.inr w)).Reachable (Sum.inl x) (Sum.inl y) := by
  obtain ⟨W⟩ := h
  induction W with
  | nil => exact SimpleGraph.Reachable.refl _
  | @cons a b _ hadj p ih =>
    simp only [OriginalState.cutGraph, SimpleGraph.deleteIncidenceSet_adj] at hadj
    obtain ⟨hg, ha, hb⟩ := hadj
    have hga : S.gRep a ≠ Sum.inr w := fun he => ha (by
      have h1 := S.gProj_gRep a; rw [he, S.gProj_inr] at h1; exact h1.symm)
    have hgb : S.gRep b ≠ Sum.inr w := fun he => hb (by
      have h1 := S.gProj_gRep b; rw [he, S.gProj_inr] at h1; exact h1.symm)
    have hedge : (S.gGraph.deleteIncidenceSet (Sum.inr w)).Adj (S.gRep a) (S.gRep b) :=
      SimpleGraph.deleteIncidenceSet_adj.mpr ⟨S.gRep_adj hg, hga, hgb⟩
    exact ((S.gLink w ha).trans (hedge.reachable.trans (S.gLink w hb).symm)).trans ih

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
  coFaithful := S.gCoFaithful

end OriginalState

/--
Final theorem at the original-state level: if there is at least one pending work,
not every available work is a (conservative) 3-splitter.  The proof builds the
tree-level configuration from the constructed gadget embedding, then uses the
proved rooted-Steiner branch count (`FragmentTree.Config.branchCount_of_steiner`)
inside `FragmentTree.Config.false_of_steiner`.

The explicit `Nonempty S.Work` premise is necessary: for an empty work set,
`∀ w : S.Work, ...` is vacuously true. -/
theorem not_all_threeSplitters (S : OriginalState) [Nonempty S.Work] :
    ¬ ∀ w : S.Work, S.isThreeSplitter w := by
  intro allThree
  haveI : Finite S.gadgetEmbedding.Node := by
    dsimp [OriginalState.gadgetEmbedding]
    infer_instance
  haveI : Nonempty (S.gadgetEmbedding.toConfig allThree).Work := by
    change Nonempty S.Work
    infer_instance
  exact (S.gadgetEmbedding.toConfig allThree).false_of_steiner

/--
The same conclusion phrased against the **real** post-commit navmesh.  This is the
planner-facing statement -- it speaks about `committedGraph`, the actual
world-after-placement move graph, with no conservative over-approximation in the
hypothesis.  It follows because each real 3-splitter is a conservative one
(`isThreeSplitter_of_real`, itself resting on the grounded
`cutGraph_le_committedGraph`), reducing to `not_all_threeSplitters`. -/
theorem not_all_realThreeSplitters (S : OriginalState) [Nonempty S.Work] :
    ¬ ∀ w : S.Work, S.realThreeSplitter w :=
  fun allReal => not_all_threeSplitters S
    (fun w => S.isThreeSplitter_of_real w (allReal w))

/--
Multi-stance reduction theorem. If arbitrary active stances of the same
uncommitted work are always connected to that work's representative stance after
any commit, then the existing one-stance theorem already rules out "all works are
multi-stance real 3-splitters".
-/
theorem not_all_realThreeSplittersMulti_of_connected_to_stance
    (S : OriginalState) [Nonempty S.Work]
    (liveStance : S.Work → S.Vertex → Prop)
    (connected_to_rep :
      ∀ {committed owner : S.Work} {p : S.Vertex}, owner ≠ committed → liveStance owner p →
        (S.committedGraph committed).Reachable p (S.stanceVertex owner)) :
    ¬ ∀ w : S.Work, S.realThreeSplitterMulti liveStance w := by
  intro allMulti
  exact not_all_realThreeSplitters S
    (fun w => S.realThreeSplitter_of_realMulti_connected liveStance
      (fun howner hp => connected_to_rep howner hp) (allMulti w))

/--
The exact remaining geometric obligation: if committing some other work could
separate an active stance of `owner` from `owner`'s representative stance, then
`owner` itself is not a multi-stance 3-splitter. Under that obstruction, the
all-multi-3-splitters state is impossible.
-/
def SameOwnerSeparationObstruction
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) : Prop :=
  ∀ {owner committed : S.Work} {p : S.Vertex}, owner ≠ committed → liveStance owner p →
    ¬ (S.committedGraph committed).Reachable p (S.stanceVertex owner) →
    ¬ S.realThreeSplitterMulti liveStance owner

/--
The reduced geometric obligation after the open-sky jump/side case has been
proved: only two distinct side stances of the same work can still be a separated
same-owner pair.
-/
def SideSideSeparationObstruction
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) : Prop :=
  ∀ {owner committed : S.Work} {p : S.Vertex} {dirP dirRep : Pos.Dir},
    owner ≠ committed →
    liveStance owner p →
    SideStance (S.block owner) dirP (S.pos p) →
    SideStance (S.block owner) dirRep (S.pos (S.stanceVertex owner)) →
    dirP ≠ dirRep →
    ¬ (S.committedGraph committed).Reachable p (S.stanceVertex owner) →
    ¬ S.realThreeSplitterMulti liveStance owner

/--
After the block-blade and middle-blade side/side cases are closed, the remaining
local obligation is only the lower-blade case `blade = block.down.down`.
-/
def LowerBladeSideSideSeparationObstruction
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) : Prop :=
  ∀ {owner committed : S.Work} {p : S.Vertex} {dirP dirRep : Pos.Dir},
    owner ≠ committed →
    liveStance owner p →
    S.pos (S.blade owner) = Pos.down2 (S.block owner) →
    SideStance (S.block owner) dirP (S.pos p) →
    SideStance (S.block owner) dirRep (S.pos (S.stanceVertex owner)) →
    dirP ≠ dirRep →
    ¬ (S.committedGraph committed).Reachable p (S.stanceVertex owner) →
    ¬ S.realThreeSplitterMulti liveStance owner

/--
Concrete lower-blade extraction still to prove: from a separated side/side pair
and an alleged real multi-splitter, extract exactly the five-direction hypotheses
consumed by `lowerBlade_two_sideStances_plus_kept_dir_forbid_two_cut_dirs`.
-/
def LowerBladeDirectionExtraction
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop) : Prop :=
  ∀ {owner committed : S.Work} {p : S.Vertex} {dirP dirRep : Pos.Dir},
    owner ≠ committed →
    liveStance owner p →
    S.pos (S.blade owner) = Pos.down2 (S.block owner) →
    SideStance (S.block owner) dirP (S.pos p) →
    SideStance (S.block owner) dirRep (S.pos (S.stanceVertex owner)) →
    dirP ≠ dirRep →
    ¬ (S.committedGraph committed).Reachable p (S.stanceVertex owner) →
    S.realThreeSplitterMulti liveStance owner →
    ∃ cutNbr₁ cutNbr₂ : S.Vertex, ∃ keptDir cutDir₁ cutDir₂ : Pos.Dir,
      keptDir ≠ dirP ∧
      keptDir ≠ dirRep ∧
      S.graph.Adj (S.blade owner) cutNbr₁ ∧
      S.graph.Adj (S.blade owner) cutNbr₂ ∧
      HorizontalSlot (S.pos (S.blade owner)) (S.pos cutNbr₁) cutDir₁ ∧
      HorizontalSlot (S.pos (S.blade owner)) (S.pos cutNbr₂) cutDir₂ ∧
      ¬ (S.committedGraph owner).Adj (S.blade owner) cutNbr₁ ∧
      ¬ (S.committedGraph owner).Adj (S.blade owner) cutNbr₂ ∧
      cutDir₁ ≠ keptDir ∧
      cutDir₂ ≠ keptDir ∧
      cutDir₁ ≠ cutDir₂

/-- The concrete lower-blade direction extraction implies the lower-blade obstruction. -/
theorem lowerBladeSideSideSeparationObstruction_of_directionExtraction
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop)
    (hextract : LowerBladeDirectionExtraction S liveStance) :
    LowerBladeSideSideSeparationObstruction S liveStance := by
  intro owner committed p dirP dirRep howner hpLive hblade hsideP hsideRep hdirs hsep hreal
  have hsideVertices : p ≠ S.stanceVertex owner :=
    S.ne_of_not_committed_reachable hsep
  obtain ⟨cutNbr₁, cutNbr₂, keptDir, cutDir₁, cutDir₂,
    hkeptP, hkeptRep, hcut₁adj, hcut₂adj, hcut₁slot, hcut₂slot,
    hcut₁gone, hcut₂gone, hcut₁kept, hcut₂kept, hcutDirs⟩ :=
    hextract howner hpLive hblade hsideP hsideRep hdirs hsep hreal
  exact S.lowerBlade_two_sideStances_plus_kept_dir_forbid_two_cut_dirs
    hblade hsideP hsideRep hsideVertices hkeptP hkeptRep
    hcut₁adj hcut₂adj hcut₁slot hcut₂slot hcut₁gone hcut₂gone
    hcut₁kept hcut₂kept hcutDirs

/--
Open-sky closes the block-blade case, and physical live stances plus open-sky close
the middle-blade case. Therefore proving the lower-blade side/side obstruction is
enough to obtain the full side/side obstruction.
-/
theorem sideSideSeparationObstruction_of_lowerBlade
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop)
    (hphys : S.PhysicallyValidLiveStance liveStance)
    (hlower : LowerBladeSideSideSeparationObstruction S liveStance) :
    SideSideSeparationObstruction S liveStance := by
  intro owner committed p dirP dirRep howner hpLive hsideP hsideRep hdirs hsep
  have hsideVertices : p ≠ S.stanceVertex owner :=
    S.ne_of_not_committed_reachable hsep
  rcases S.blade_candidate owner with hblock | hmiddle | hlowerBlade
  · exact False.elim
      (S.sideSide_separation_forbids_block_blade howner hblock hsideP hsideRep hsep)
  · exact S.middleBlade_sideSide_not_realThreeSplitterMulti liveStance hphys
      hmiddle hsideP hsideRep hsideVertices
  · exact hlower howner hpLive hlowerBlade hsideP hsideRep hdirs hsep

/--
Open-sky removes the jump/side cases from `SameOwnerSeparationObstruction`.
For physically valid live stances, it remains only to prove the side/side
pigeonhole case.
-/
theorem sameOwnerSeparationObstruction_of_sideSide
    (S : OriginalState) (liveStance : S.Work → S.Vertex → Prop)
    (hphys : S.PhysicallyValidLiveStance liveStance)
    (hside : SideSideSeparationObstruction S liveStance) :
    SameOwnerSeparationObstruction S liveStance := by
  intro owner committed p howner hpLive hsep
  obtain ⟨dirP, dirRep, hsideP, hsideRep, hdirs⟩ :=
    S.separated_physical_stances_are_side_side howner (hphys hpLive) hsep
  exact hside howner hpLive hsideP hsideRep hdirs hsep

/--
Under the all-multi-splitters contradiction hypothesis, the separation
obstruction immediately gives the desired connectivity of every active stance to
its work's representative after every other commit.
-/
theorem sameOwnerStance_connected_of_allMulti_and_obstruction
    (S : OriginalState)
    (liveStance : S.Work → S.Vertex → Prop)
    (allMulti : ∀ w : S.Work, S.realThreeSplitterMulti liveStance w)
    (obstruction : SameOwnerSeparationObstruction S liveStance)
    {owner committed : S.Work} {p : S.Vertex}
    (howner : owner ≠ committed) (hp : liveStance owner p) :
    (S.committedGraph committed).Reachable p (S.stanceVertex owner) := by
  by_contra hnot
  exact (obstruction howner hp hnot) (allMulti owner)

theorem not_all_realThreeSplittersMulti_of_separation_obstruction
    (S : OriginalState) [Nonempty S.Work]
    (liveStance : S.Work → S.Vertex → Prop)
    (obstruction : SameOwnerSeparationObstruction S liveStance) :
    ¬ ∀ w : S.Work, S.realThreeSplitterMulti liveStance w := by
  intro allMulti
  exact not_all_realThreeSplittersMulti_of_connected_to_stance S liveStance
    (by
      intro committed owner p howner hp
      by_contra hnot
      exact (obstruction howner hp hnot) (allMulti owner))
    allMulti

/--
Planner-facing multi-stance reduction after open-sky. Any subset of physical
stances may be marked live; to rule out an all-multi-splitter state it is enough
to prove only the side/side separation obstruction, because jump/side separation
has already been discharged by `jump_side_reachable_after_other_commit`.
-/
theorem not_all_realThreeSplittersMulti_of_physical_sideSide
    (S : OriginalState) [Nonempty S.Work]
    (liveStance : S.Work → S.Vertex → Prop)
    (hphys : S.PhysicallyValidLiveStance liveStance)
    (hside : SideSideSeparationObstruction S liveStance) :
    ¬ ∀ w : S.Work, S.realThreeSplitterMulti liveStance w :=
  not_all_realThreeSplittersMulti_of_separation_obstruction S liveStance
    (sameOwnerSeparationObstruction_of_sideSide S liveStance hphys hside)

/--
Sharper planner-facing multi-stance reduction. It is enough to prove the
lower-blade side/side obstruction; open-sky and physical stance validity discharge
the jump/side, block-blade, and middle-blade cases.
-/
theorem not_all_realThreeSplittersMulti_of_physical_lowerBlade
    (S : OriginalState) [Nonempty S.Work]
    (liveStance : S.Work → S.Vertex → Prop)
    (hphys : S.PhysicallyValidLiveStance liveStance)
    (hlower : LowerBladeSideSideSeparationObstruction S liveStance) :
    ¬ ∀ w : S.Work, S.realThreeSplitterMulti liveStance w :=
  not_all_realThreeSplittersMulti_of_physical_sideSide S liveStance hphys
    (sideSideSeparationObstruction_of_lowerBlade S liveStance hphys hlower)

/-! ## Liveness-hint locality (PLAN.md §9.6)

PLAN.md §9.6 makes the *completeness* promise underwriting the planner's liveness
hints.  A pending work that would shear the surface into three or more live fragments
is a **3-splitter**; the greedy parks it and drops a **deadness subscription** --
"wake me if a region beside me dies".  The scheme's invariant is *every deadness
subscriber is currently a 3-splitter*; the **inductive step** is: a placement that
downgrades a subscriber (3 -> 2, making it buildable) must wake it.  This section
proves that step on the navmesh spanning tree (`Side`/`Between` from `TreeBetween`).

The placement commits a work that is *not itself a 3-splitter*.  Both of its effects
are now modelled: `committed` leaves the pending set, **and its blade severs the
navmesh** -- so a work whose stance is stranded behind the cut becomes unreachable.
`LiveAfterIn o` is liveness within the probe's after-component: a side holds a
still-pending work (not `committed`) whose stance still *survives the cut from `o`*
(`survivesCut o`, an abstract relation grounded to navmesh reachability avoiding the
committed blade).  `LiveBefore` is the pre-placement liveness (committed still
counts, no cut).

Nothing about a region being dead is *assumed*; it is forced, by *either* mechanism:

* `before_not_after_cause` -- if a region was live before but is dead after, its lost
  witness either **is the committed work** (§9.6's *"made dead by the work we just
  did disappearing"*) or **was stranded beyond the cut** (*"disconnected by the blade
  of what we just did"*).  Exactly §9.6's two mechanisms, derived.
* `downgrade_kills_side` -- a downgrade forces one of the gate's abandoned sides dead
  (`LiveBefore` but `¬ LiveAfterIn o`).

The locality then turns on one engine lemma:

* `not_threeSplitterAfter_of_blade_in_deadAfter` -- **no still-3-splitter's blade
  lies inside a dead side.**  Every still-live side of such an inner blade must reach
  out through the gate (at most one does); the rest nest inside the dead region (cut
  off, or stranded behind the cut), so cannot be live -- and a 3-splitter needs two.
* `wake_downgraded_from` / `no_threeSplitterAfter_before_gate` -- the **inductive
  step**: a probe fired from anywhere in a freshly-dead side of the downgraded gate
  `w` reaches `w` before any surviving 3-splitter (none lies between the origin and
  the gate).

Probe origins vs. receiver.  The planner fires from the surviving neighbours of the
placement's blade and from the stub `S.up()` -- all inside the dead region; the
receiver (a 3-splitter's subscription) sits at its abandoned `D` side, met by a probe
traversing `D`.  `wake_downgraded_from` takes an arbitrary dead-region origin,
covering every actual probe.  What stays an *input* (geometry, not a tree fact): that
some fired probe lands in the dead side (`coverage`).  The result is on the abstract
spanning tree, not yet wired to `committedGraph`.  Clean axioms throughout. -/

namespace LivenessHint

open TreeBetween

variable {V : Type*} {T : SimpleGraph V}

/-- A placement scenario on the navmesh spanning tree.  `pending` is the pending set
*before* the placement (it includes `committed`).  The placement commits `committed`
(removing it from pending) and severs the navmesh at its blade `cut`. -/
structure Scenario (T : SimpleGraph V) where
  isTree : T.IsTree
  Work : Type
  blade : Work → V
  stance : Work → V
  /-- Distinct works have distinct blades (frozen-zone ordering, `blade_injective`). -/
  blade_inj : Function.Injective blade
  /-- Works pending before the placement (including the one about to be committed). -/
  pending : Work → Prop
  /-- The work this placement commits. -/
  committed : Work
  committed_pending : pending committed
  /-- Whether vertex `x` still reaches `o` after the placement's blade is cut -- i.e.
  is *not* stranded behind it.  Abstract here (any "survives the cut from `o`"
  relation); grounded to navmesh reachability avoiding the committed work's blade. -/
  survivesCut : V → V → Prop

namespace Scenario

variable (Sc : Scenario T)

/-- Live *before* the placement: holds a pending work's stance (`committed` counts,
no cut yet). -/
def LiveBefore (X : Set V) : Prop := ∃ v : Sc.Work, Sc.pending v ∧ Sc.stance v ∈ X

/-- Live *after* the placement, as seen from probe-component `o`.  `X` holds the
stance of a still-pending work (not `committed`) that *survives the cut from `o`*
(`survivesCut o`) rather than being stranded behind the placement's blade.  This is
where the navmesh severing enters: a work hidden past the cut stops counting. -/
def LiveAfterIn (o : V) (X : Set V) : Prop :=
  ∃ v : Sc.Work, Sc.pending v ∧ v ≠ Sc.committed ∧
    Sc.stance v ∈ X ∧ Sc.survivesCut o (Sc.stance v)

theorem liveAfterIn_mono {o : V} {X Y : Set V} (hXY : X ⊆ Y)
    (h : Sc.LiveAfterIn o X) : Sc.LiveAfterIn o Y := by
  obtain ⟨v, hv, hvc, hvX, hvcut⟩ := h
  exact ⟨v, hv, hvc, hXY hvX, hvcut⟩

/-- **The two kill mechanisms, derived.**  If a region was live before the placement
but is dead after (from `o`'s component), then its lost witness either **is the
committed work** -- §9.6's *"made dead by the work we just did disappearing"* -- or
**fails to survive the cut** (`¬ survivesCut o (stance v)`) -- §9.6's *"disconnected
by the blade of what we just did"*.  Neither is assumed; both fall out of the
definitions. -/
theorem before_not_after_cause {o : V} {X : Set V}
    (hb : Sc.LiveBefore X) (ha : ¬ Sc.LiveAfterIn o X) :
    ∃ v : Sc.Work, Sc.pending v ∧ Sc.stance v ∈ X ∧
      (v = Sc.committed ∨ ¬ Sc.survivesCut o (Sc.stance v)) := by
  obtain ⟨v, hv, hvX⟩ := hb
  refine ⟨v, hv, hvX, ?_⟩
  by_cases hvc : v = Sc.committed
  · exact Or.inl hvc
  · exact Or.inr (fun hcut => ha ⟨v, hv, hvc, hvX, hcut⟩)

/-- `w`'s kept (player) side: the side of its blade holding its own stance. -/
def keptSide (w : Sc.Work) : Set V := Side T (Sc.blade w) (Sc.stance w)

/-- `X` is an **abandoned side** of `w`: a genuine side of `w`'s blade, not `w`'s
own kept side.  (Liveness is tracked separately, before vs after.) -/
def AbandonedSide (w : Sc.Work) (X : Set V) : Prop :=
  (∃ r : V, X = Side T (Sc.blade w) r ∧ r ≠ Sc.blade w) ∧ X ≠ Sc.keptSide w

/-- `w` **was a 3-splitter** (when it subscribed): two distinct abandoned sides,
both live against the pre-placement liveness. -/
def ThreeSplitterBefore (w : Sc.Work) : Prop :=
  ∃ A B : Set V, A ≠ B ∧
    Sc.AbandonedSide w A ∧ Sc.LiveBefore A ∧ Sc.AbandonedSide w B ∧ Sc.LiveBefore B

/-- `w` **is still a 3-splitter** after the placement, judged within `o`'s
after-component: two distinct abandoned sides, both live against the post-placement,
post-cut liveness `LiveAfterIn o`.  A subscriber with `¬ ThreeSplitterAfter o w` is
exactly one that just downgraded -- whether because a region's work was consumed or
because the cut stranded it. -/
def ThreeSplitterAfter (o : V) (w : Sc.Work) : Prop :=
  ∃ A B : Set V, A ≠ B ∧
    Sc.AbandonedSide w A ∧ Sc.LiveAfterIn o A ∧ Sc.AbandonedSide w B ∧ Sc.LiveAfterIn o B

/-- **The engine.**  No still-3-splitter's blade lies inside a dead side.  If
`D = Side T (blade w) o` is dead (`¬ LiveAfterIn o D`) and `blade w'` lies in `D`,
then `w'` is not a 3-splitter after: any still-live abandoned side of `w'` must
contain the gate `blade w` (otherwise it nests inside `D` by the nesting lemma, and
its witness -- which survives the cut (`survivesCut o`) -- would make `D` live too),
so there is at most one such side, not the two a 3-splitter needs.  This is where
both kill mechanisms are handled uniformly: a stranded witness is excluded by the
`survivesCut o` conjunct of `LiveAfterIn`, carried opaquely through the nesting. -/
theorem not_threeSplitterAfter_of_blade_in_deadAfter
    {o : V} {w w' : Sc.Work} (ho : o ≠ Sc.blade w)
    (hdead : ¬ Sc.LiveAfterIn o (Side T (Sc.blade w) o))
    (hin : Sc.blade w' ∈ Side T (Sc.blade w) o) :
    ¬ Sc.ThreeSplitterAfter o w' := by
  rintro ⟨A, B, hAB, hAside, hAlive, hBside, hBlive⟩
  have hbwD : Sc.blade w ∉ Side T (Sc.blade w) o := blade_notMem_side Sc.isTree ho
  have hne : Sc.blade w' ≠ Sc.blade w := fun h => hbwD (h ▸ hin)
  -- every still-live abandoned side of `w'` is the single side containing `blade w`.
  have key : ∀ X, Sc.AbandonedSide w' X → Sc.LiveAfterIn o X →
      X = Side T (Sc.blade w') (Sc.blade w) := by
    rintro X ⟨⟨r, rfl, hrne⟩, -⟩ hlive
    by_cases hbw : Sc.blade w ∈ Side T (Sc.blade w') r
    · exact (side_eq_of_mem hbw).symm
    · exfalso
      have hbtw : Between Sc.isTree (Sc.blade w) (Sc.blade w') r := by
        by_contra hb
        exact hbw ((mem_side_iff_not_between Sc.isTree hrne).mpr hb)
      have hsub : Side T (Sc.blade w') r ⊆ Side T (Sc.blade w) (Sc.blade w') :=
        side_nest Sc.isTree (Ne.symm hne) hrne hbtw
      have heqD : Side T (Sc.blade w) (Sc.blade w') = Side T (Sc.blade w) o :=
        side_eq_of_mem hin
      obtain ⟨v, hv, hvc, hvX, hvcut⟩ := hlive
      exact hdead ⟨v, hv, hvc, (heqD ▸ hsub) hvX, hvcut⟩
  exact hAB ((key A hAside hAlive).trans (key B hBside hBlive).symm)

/-- **Downgrade forces a dead side -- derived, not assumed.**  If `w` was a
3-splitter and is no longer one (within `o`'s after-component), then one of its two
abandoned live sides is now dead: it was `LiveBefore` but is `¬ LiveAfterIn o`.  By
`before_not_after_cause`, that death is either the committed work going away or a
witness stranded beyond the cut -- both genuine §9.6 mechanisms.  The witness `r` is
a representative of the dead side. -/
theorem downgrade_kills_side {o : V} {w : Sc.Work}
    (hbefore : Sc.ThreeSplitterBefore w) (hafter : ¬ Sc.ThreeSplitterAfter o w) :
    ∃ r : V, r ≠ Sc.blade w ∧ Side T (Sc.blade w) r ≠ Sc.keptSide w ∧
      Sc.LiveBefore (Side T (Sc.blade w) r) ∧ ¬ Sc.LiveAfterIn o (Side T (Sc.blade w) r) := by
  obtain ⟨A, B, hAB, hAside, hAlive, hBside, hBlive⟩ := hbefore
  -- one of the two abandoned live sides must be dead after, else `w` still splits.
  by_cases hA : Sc.LiveAfterIn o A
  · by_cases hB : Sc.LiveAfterIn o B
    · exact absurd ⟨A, B, hAB, hAside, hA, hBside, hB⟩ hafter
    · obtain ⟨r, hreq, hrne⟩ := hBside.1
      subst hreq
      exact ⟨r, hrne, hBside.2, hBlive, hB⟩
  · obtain ⟨r, hreq, hrne⟩ := hAside.1
    subst hreq
    exact ⟨r, hrne, hAside.2, hAlive, hA⟩

/-- **The inductive step, for any dead-region probe origin.**  Let `o` be a vertex in
a freshly-dead side of the gate `w` (`Side T (blade w) o` is dead): the planner fires
from the placement's blade neighbours and the stub `S.up()`, all inside the dead
region.  Then any work `w'` that is *still* a 3-splitter and whose blade the probe
from `o` reaches on its way to `w` must share `w`'s blade.  So the probe meets the
downgraded gate `w` before any surviving 3-splitter.  `downgrade_kills_side` provides
that such a dead side exists; `coverage` (an input) places a probe origin in it. -/
theorem wake_downgraded_from {o : V} {w : Sc.Work} (ho : o ≠ Sc.blade w)
    (hdead : ¬ Sc.LiveAfterIn o (Side T (Sc.blade w) o))
    {w' : Sc.Work} (hw' : Sc.ThreeSplitterAfter o w')
    (hbtw : Between Sc.isTree o (Sc.blade w') (Sc.blade w)) :
    Sc.blade w' = Sc.blade w := by
  by_contra hne
  have hin : Sc.blade w' ∈ Side T (Sc.blade w) o := by
    rw [mem_side_iff_not_between Sc.isTree ho]
    intro hb
    exact between_notMem Sc.isTree hbtw (Ne.symm hne) (between_symm Sc.isTree hb)
  exact Sc.not_threeSplitterAfter_of_blade_in_deadAfter ho hdead hin hw'

/-- **The inductive step (clean form).**  For the freshly-downgraded gate `w`
(`¬ ThreeSplitterAfter o w`) with the probe origin `o` in one of its dead sides, no
surviving 3-splitter's blade lies between `o` and `blade w`.  So the probe reaches
`w` (the gate at the dead region's boundary) without passing any work that is still a
3-splitter -- the wake is never preempted, by whichever mechanism caused the death.
This is the inductive step for *subscribers ⊆ current 3-splitters*. -/
theorem no_threeSplitterAfter_before_gate {o : V} {w : Sc.Work} (ho : o ≠ Sc.blade w)
    (hdead : ¬ Sc.LiveAfterIn o (Side T (Sc.blade w) o))
    (hdown : ¬ Sc.ThreeSplitterAfter o w)
    {w' : Sc.Work} (hw' : Sc.ThreeSplitterAfter o w')
    (hbtw : Between Sc.isTree o (Sc.blade w') (Sc.blade w)) :
    False :=
  hdown (Sc.blade_inj (Sc.wake_downgraded_from ho hdead hw' hbtw) ▸ hw')

/-- **Traversal-order independence -- the gate precedes *every* survivor.**  No
betweenness is assumed.  The freshly-downgraded gate `w` (dead side at `o`) lies on
the unique tree path from the probe origin `o` to *every* surviving 3-splitter `w'`:
`Between o (blade w) (blade w')`.  The reason is forced by the engine -- a survivor's
blade cannot lie in the dead side `Side T (blade w) o`, so it sits strictly beyond the
gate, and any path from `o` out to it crosses `blade w` first.  Hence, *whatever order
the bookkeeping tour is walked*, the probe meets the downgraded gate before reaching
any surviving 3-splitter: a counterexample would need a path to a live region `w'`
that skips the bottleneck `w` gating the dead region, which the tree forbids. -/
theorem gate_between_survivor {o : V} {w w' : Sc.Work} (ho : o ≠ Sc.blade w)
    (hdead : ¬ Sc.LiveAfterIn o (Side T (Sc.blade w) o))
    (hw' : Sc.ThreeSplitterAfter o w') :
    Between Sc.isTree o (Sc.blade w) (Sc.blade w') := by
  have hnotin : Sc.blade w' ∉ Side T (Sc.blade w) o := fun hin =>
    Sc.not_threeSplitterAfter_of_blade_in_deadAfter ho hdead hin hw'
  rw [mem_side_iff_not_between Sc.isTree ho, not_not] at hnotin
  exact between_symm Sc.isTree hnotin

/-- The freshly-downgraded gate is never the committed work itself: the placement is
not a 3-splitter (`committed_not_threeSplitter`), so it was never a subscriber. -/
theorem downgraded_ne_committed {w : Sc.Work}
    (committed_not_threeSplitter : ¬ Sc.ThreeSplitterBefore Sc.committed)
    (hbefore : Sc.ThreeSplitterBefore w) : w ≠ Sc.committed :=
  fun h => committed_not_threeSplitter (h ▸ hbefore)

end Scenario

end LivenessHint

/-- **Severing produces a boundary neighbour.**  In any graph, if `d` reaches `t` but
cannot once `c`'s incidence is deleted, then some neighbour `n` of `c` is still
reachable from `d` avoiding `c` -- the boundary of `d`'s surviving component toward
the cut.  (A `d`-to-`t` walk must hit `c`; the first vertex from which it steps onto a
`c`-incident edge is such a neighbour, still reached without crossing `c`.) -/
theorem severed_has_boundary {V : Type*} {G : SimpleGraph V} {c : V} {d t : V}
    (W : G.Walk d t) : d ≠ c → ¬ (G.deleteIncidenceSet c).Reachable d t →
    ∃ n, G.Adj c n ∧ (G.deleteIncidenceSet c).Reachable d n := by
  induction W with
  | nil => intro _ hc; exact absurd (SimpleGraph.Reachable.refl _) hc
  | @cons u v w h p ih =>
    intro hdc hc
    by_cases hvc : v = c
    · subst hvc; exact ⟨u, h.symm, SimpleGraph.Reachable.refl _⟩
    · have hedge : (G.deleteIncidenceSet c).Adj u v :=
        SimpleGraph.deleteIncidenceSet_adj.mpr ⟨h, hdc, hvc⟩
      have hvw : ¬ (G.deleteIncidenceSet c).Reachable v w := fun hr => hc (hedge.reachable.trans hr)
      obtain ⟨n, hcn, hreach⟩ := ih hvc hvw
      exact ⟨n, hcn, hedge.reachable.trans hreach⟩

/-! ### Grounding the liveness scenario in the real navmesh

The abstract `LivenessHint.Scenario` is instantiated from a real `OriginalState`,
reusing the gadget embedding (`gadgetEmbedding`) so that `blade`, `stance`, the
spanning tree, and the cut are all the genuine navmesh objects.  Nodes are
`S.Vertex ⊕ S.Work`; `blade := inr`, `stance := inl ∘ stanceVertex`, so the
`Scenario`'s sides are sides of the *faithful* bookkeeping tree.  Pending = all
current works; `committed` is the work being placed; `survivesCut` is grounded to
gadget reachability avoiding `inr committed` (faithful to the navmesh cut at
`blade committed`).

Both directions of the liveness-hint hypotheses are grounded:

* `threeSplitterBefore_of_isThreeSplitter` -- the **subscriber** notion: a real
  conservative 3-splitter (`isThreeSplitter`, against the actual blade-cut navmesh)
  is a tree-level `ThreeSplitterBefore`.  Separation transfers up via
  `side_ne_of_separated` + the gadget's `faithful`.
* `threeSplitterAfter_of_survivors` -- the **survivor** notion: a work still a
  3-splitter whose witnesses survive the placement is a tree-level
  `ThreeSplitterAfter`.  Separation transfers up as before; survival lifts *into* the
  gadget via the reverse lift `gCoFaithful` (the navmesh-faithful direction the
  tree-cut model could not provide).

So both the downgraded gate (subscriber) and the surviving 3-splitters that must not
preempt it are real navmesh notions; the residual input is `coverage` (a fired probe
lands in the dead side). -/

namespace OriginalState

variable (S : OriginalState)

/-- The liveness-hint scenario of a real state, placing work `e`.  Built on the
gadget bookkeeping tree, with the genuine navmesh blades and stances. -/
noncomputable def probeScenario (e : S.Work) :
    LivenessHint.Scenario S.gadgetEmbedding.spanningTree where
  isTree := S.gadgetEmbedding.spanningTree_isTree
  Work := S.Work
  blade := S.gadgetEmbedding.bladeNode
  stance := fun w => S.gadgetEmbedding.embed (S.stanceVertex w)
  blade_inj := S.gadgetEmbedding.bladeNode_inj
  pending := fun _ => True
  committed := e
  committed_pending := trivial
  survivesCut := fun o x => (S.gGraph.deleteIncidenceSet (Sum.inr e)).Reachable x o

/-- **Subscriber capture.**  A real conservative 3-splitter is a tree-level
`ThreeSplitterBefore` of the probe scenario: its two abandoned live navmesh
components give two distinct abandoned `LiveBefore` sides, by transferring the real
component separation to the spanning tree (`side_ne_of_separated` + `faithful`). -/
theorem threeSplitterBefore_of_isThreeSplitter {e w : S.Work} (h : S.isThreeSplitter w) :
    (S.probeScenario e).ThreeSplitterBefore w := by
  have key : ∀ a b : S.Work,
      (S.cutGraph w).connectedComponentMk (S.stanceVertex a)
        ≠ (S.cutGraph w).connectedComponentMk (S.stanceVertex b) →
      TreeBetween.Side S.gadgetEmbedding.spanningTree (S.gadgetEmbedding.bladeNode w)
          (S.gadgetEmbedding.embed (S.stanceVertex a))
        ≠ TreeBetween.Side S.gadgetEmbedding.spanningTree (S.gadgetEmbedding.bladeNode w)
          (S.gadgetEmbedding.embed (S.stanceVertex b)) := by
    intro a b hne
    apply TreeBetween.side_ne_of_separated S.gadgetEmbedding.spanningTree_le
    intro hr
    exact hne (SimpleGraph.ConnectedComponent.eq.mpr (S.gadgetEmbedding.faithful w hr))
  obtain ⟨C₁, C₂, hCne,
    ⟨hC₁kept, v₁, _hv₁w, hv₁mem⟩, ⟨hC₂kept, v₂, _hv₂w, hv₂mem⟩⟩ := h
  rw [SimpleGraph.ConnectedComponent.mem_supp_iff] at hv₁mem hv₂mem
  exact ⟨_, _, key v₁ v₂ (by rw [hv₁mem, hv₂mem]; exact hCne),
    ⟨⟨_, rfl, S.gadgetEmbedding.embed_ne_bladeNode _ w⟩, key v₁ w (by rw [hv₁mem]; exact hC₁kept)⟩,
    ⟨v₁, trivial, TreeBetween.self_mem_side _ _⟩,
    ⟨⟨_, rfl, S.gadgetEmbedding.embed_ne_bladeNode _ w⟩, key v₂ w (by rw [hv₂mem]; exact hC₂kept)⟩,
    ⟨v₂, trivial, TreeBetween.self_mem_side _ _⟩⟩

/-- **Survivor capture.**  A work `w'` still a 3-splitter in the current navmesh (its
witnesses `v₁, v₂` separated by `blade w'` into two abandoned sides) whose witnesses
*survive the placement* (each still reaches the probe origin `o₀` avoiding `blade e`)
is a tree-level `ThreeSplitterAfter` from `inl o₀`.  Separation transfers up to the
spanning tree (`side_ne_of_separated` + `faithful`); survival lifts into the gadget
(`gCoFaithful`).  So the inductive step's surviving-3-splitter hypothesis is met by
genuine survivors -- the converse direction of the grounding, exactly enabled by the
reverse lift. -/
theorem threeSplitterAfter_of_survivors {e w' v₁ v₂ : S.Work} {o₀ : S.Vertex}
    (hv₁e : v₁ ≠ e) (hv₂e : v₂ ≠ e)
    (hsep : (S.cutGraph w').connectedComponentMk (S.stanceVertex v₁)
              ≠ (S.cutGraph w').connectedComponentMk (S.stanceVertex v₂))
    (hk₁ : (S.cutGraph w').connectedComponentMk (S.stanceVertex v₁)
              ≠ (S.cutGraph w').connectedComponentMk (S.stanceVertex w'))
    (hk₂ : (S.cutGraph w').connectedComponentMk (S.stanceVertex v₂)
              ≠ (S.cutGraph w').connectedComponentMk (S.stanceVertex w'))
    (hs₁ : (S.cutGraph e).Reachable (S.stanceVertex v₁) o₀)
    (hs₂ : (S.cutGraph e).Reachable (S.stanceVertex v₂) o₀) :
    (S.probeScenario e).ThreeSplitterAfter (Sum.inl o₀) w' := by
  have key : ∀ a b : S.Work,
      (S.cutGraph w').connectedComponentMk (S.stanceVertex a)
        ≠ (S.cutGraph w').connectedComponentMk (S.stanceVertex b) →
      TreeBetween.Side S.gadgetEmbedding.spanningTree (S.gadgetEmbedding.bladeNode w')
          (S.gadgetEmbedding.embed (S.stanceVertex a))
        ≠ TreeBetween.Side S.gadgetEmbedding.spanningTree (S.gadgetEmbedding.bladeNode w')
          (S.gadgetEmbedding.embed (S.stanceVertex b)) := by
    intro a b hne
    apply TreeBetween.side_ne_of_separated S.gadgetEmbedding.spanningTree_le
    intro hr
    exact hne (SimpleGraph.ConnectedComponent.eq.mpr (S.gadgetEmbedding.faithful w' hr))
  exact ⟨_, _, key v₁ v₂ hsep,
    ⟨⟨_, rfl, S.gadgetEmbedding.embed_ne_bladeNode _ w'⟩, key v₁ w' hk₁⟩,
    ⟨v₁, trivial, hv₁e, TreeBetween.self_mem_side _ _, S.gCoFaithful e hs₁⟩,
    ⟨⟨_, rfl, S.gadgetEmbedding.embed_ne_bladeNode _ w'⟩, key v₂ w' hk₂⟩,
    ⟨v₂, trivial, hv₂e, TreeBetween.self_mem_side _ _, S.gCoFaithful e hs₂⟩⟩

/-- **Dead-side grounding.**  The §9.6 downgrade trigger -- *"a region the gate `w`
gates went fully work-free"* -- as the real navmesh condition: no still-pending work
`v ≠ e` has its stance reachable to the probe origin `o₀` both avoiding `w`'s blade
(on `o₀`'s side of the gate) and avoiding `e`'s blade (surviving the placement).
This yields the abstract dead-side hypothesis `¬ LiveAfterIn (inl o₀) (side of inr w
at inl o₀)`: a counterexample stance would be in the tree side (so `cutGraph w`-reaches
`o₀`, by `faithful`) and survive the cut (so `cutGraph e`-reaches `o₀`, by `faithful`),
contradicting work-freeness.  Note both lifts go tree/gadget ==> navmesh, the safe
direction. -/
theorem notLiveAfterIn_of_real_dead {e w : S.Work} {o₀ : S.Vertex}
    (hdead : ∀ v : S.Work, v ≠ e →
      ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) o₀ ∧
         (S.cutGraph e).Reachable (S.stanceVertex v) o₀)) :
    ¬ (S.probeScenario e).LiveAfterIn (Sum.inl o₀)
        (TreeBetween.Side S.gadgetEmbedding.spanningTree (Sum.inr w) (Sum.inl o₀)) := by
  rintro ⟨v, -, hve, hmem, hsurv⟩
  refine hdead v hve ⟨?_, ?_⟩
  · have hmono := TreeBetween.deleteIncidenceSet_mono S.gadgetEmbedding.spanningTree_le (Sum.inr w)
    exact S.gadgetEmbedding.faithful w (hmem.mono hmono)
  · exact S.gadgetEmbedding.faithful e hsurv

/-- **The grounded inductive step -- order-independent, no betweenness assumed.**
Assemble the real-navmesh hypotheses: from a probe fired at `inl o₀` inside a freshly
work-free region the gate `w` gates (`hdead`), for *every* work `w'` that is still a
3-splitter with surviving witnesses (`hw'`, the grounded survivor), the downgraded
gate `w` lies on the bookkeeping-tour path from the probe to `w'`:
`Between (inl o₀) (inr w) (inr w')`.  So whatever order the tour is walked, the probe
meets the downgraded gate **before** any surviving 3-splitter -- the wake is never
preempted.  The former `hbtw` is now *derived* (a survivor's blade cannot sit in the
dead region, so it lies beyond the gate, which the tree path must cross first).  The
only residual input is `coverage` (that `o₀` is where a probe was fired). -/
theorem wake_downgraded_grounded {e w w' : S.Work} {o₀ : S.Vertex}
    (hdead : ∀ v : S.Work, v ≠ e →
      ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) o₀ ∧
         (S.cutGraph e).Reachable (S.stanceVertex v) o₀))
    (hw' : (S.probeScenario e).ThreeSplitterAfter (Sum.inl o₀) w') :
    TreeBetween.Between S.gadgetEmbedding.spanningTree_isTree
      (Sum.inl o₀) (Sum.inr w) (Sum.inr w') :=
  (S.probeScenario e).gate_between_survivor Sum.inl_ne_inr
    (S.notLiveAfterIn_of_real_dead hdead) hw'

/-- Origins of the §9.6 probes when committing `e`: the consumed work's stance (the
stub/stance probe -- the player's resulting position) and the surviving
navmesh-neighbours of the placement's blade (the `≤ deg(blade) ≤ 4` cut probes). -/
def probeOrigins (e : S.Work) (o : S.Vertex) : Prop :=
  o = S.stanceVertex e ∨ S.graph.Adj (S.blade e) o

/-- **Cut-probe coverage.**  Whenever committing `e` *severs* a region from a work's
stance (`d` reaches `stance v` before, but not after the blade cut), a fired probe
origin -- a surviving neighbour of the placement's blade -- lies in that region
(reachable from `d` avoiding the blade).  So the cut probes land in every fragment
the severing strands; this is the navmesh content of `coverage` for the
"disconnected by the blade" mechanism (the complementary work-disappearing mechanism
is the stance/stub origin).  Direct from `severed_has_boundary`. -/
theorem cutProbe_covers {e v : S.Work} {d : S.Vertex} (hd : d ≠ S.blade e)
    (hbefore : S.graph.Reachable d (S.stanceVertex v))
    (hafter : ¬ (S.cutGraph e).Reachable d (S.stanceVertex v)) :
    ∃ o, S.probeOrigins e o ∧ (S.cutGraph e).Reachable d o := by
  obtain ⟨W⟩ := hbefore
  obtain ⟨n, hadj, hreach⟩ := severed_has_boundary W hd hafter
  exact ⟨n, Or.inr hadj, hreach⟩

/-- **The second wake (work-disappearing), via the stance/stub probe.**  When
committing `e` empties `e`'s own stance region of its last work -- `e` itself, by
Rule C-7 -- the region around `stanceVertex e` (avoiding both the gate's blade and the
placement's blade) is work-free (`hdead`).  Then the stance origin -- which *is* a
`probeOrigin` (the first disjunct: the stance/stub case) -- wakes the gate of that
region before every surviving 3-splitter.  This is `wake_downgraded_grounded` at the
stance origin `o₀ := stanceVertex e`.  **Spec note:** firing from this *pre-placement
stance* -- the player position the block was placed from -- rather than the
post-placement stub `S.up()` lets the probe run on the pre-placement navmesh, so no
placement-created vertex need be modelled; the stance lies in the region that loses
the work, and the cut/work-removal enter only through the liveness predicates.
Together with `cutProbe_covers` (the blade-neighbour origins, second disjunct) this
covers both §9.6 wake mechanisms. -/
theorem stanceProbe_wakes {e w w' : S.Work}
    (hdead : ∀ v : S.Work, v ≠ e →
      ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) (S.stanceVertex e) ∧
         (S.cutGraph e).Reachable (S.stanceVertex v) (S.stanceVertex e)))
    (hw' : (S.probeScenario e).ThreeSplitterAfter (Sum.inl (S.stanceVertex e)) w') :
    S.probeOrigins e (S.stanceVertex e) ∧
      TreeBetween.Between S.gadgetEmbedding.spanningTree_isTree
        (Sum.inl (S.stanceVertex e)) (Sum.inr w) (Sum.inr w') :=
  ⟨Or.inl rfl, S.wake_downgraded_grounded hdead hw'⟩

/-- **The first wake (severing), via a cut probe -- the dual of `stanceProbe_wakes`.**
The other §9.6 mechanism: committing `e` *severs* `d`'s access to a pending work `v`
(`hbefore`/`hafter`), stranding a region.  Then `cutProbe_covers` produces a genuinely
fired probe origin `o` -- a surviving navmesh-neighbour of the placement's blade, still
reachable from `d` after the cut -- sitting in that stranded region.  If the whole
stranded region is dead w.r.t. the gate `w` (`hdead`, a region-level hypothesis over
*every* `o` the cut leaves reachable from `d`), then the probe fired from `o` wakes the
downgraded gate `w` **before every surviving 3-splitter** `w'`: `wake_downgraded_grounded`
at that `o`.  Together with `stanceProbe_wakes` this assembles *both* §9.6 wake
mechanisms end-to-end -- fired origin *and* order-independent wake -- the severing case
here, the work-disappearing case there.  The region-level `hdead` is exactly origin-
independent (`hdead_region_indep`), so requiring it over the whole region rather than
the produced `o` costs nothing. -/
theorem cutProbe_wakes {e w w' v : S.Work} {d : S.Vertex} (hd : d ≠ S.blade e)
    (hbefore : S.graph.Reachable d (S.stanceVertex v))
    (hafter : ¬ (S.cutGraph e).Reachable d (S.stanceVertex v))
    (hdead : ∀ o : S.Vertex, (S.cutGraph e).Reachable d o →
      ∀ u : S.Work, u ≠ e →
        ¬ ((S.cutGraph w).Reachable (S.stanceVertex u) o ∧
           (S.cutGraph e).Reachable (S.stanceVertex u) o)) :
    ∃ o : S.Vertex, S.probeOrigins e o ∧ (S.cutGraph e).Reachable d o ∧
      ((S.probeScenario e).ThreeSplitterAfter (Sum.inl o) w' →
        TreeBetween.Between S.gadgetEmbedding.spanningTree_isTree
          (Sum.inl o) (Sum.inr w) (Sum.inr w')) := by
  obtain ⟨o, hporig, hreach⟩ := S.cutProbe_covers hd hbefore hafter
  exact ⟨o, hporig, hreach, fun hw' => S.wake_downgraded_grounded (hdead o hreach) hw'⟩

/-- **The north star, stated with no abstract leakage (work-disappearing mechanism).**
Every hypothesis and conclusion is a *navmesh* notion -- the abstract `ThreeSplitterAfter`
is discharged internally by `threeSplitterAfter_of_survivors`.  Reading it as the §9.6
inductive step: `w` is the gate being woken; `w'` ranges over the *surviving* current
3-splitters (its two abandoned sides, separated by `blade w'` via `hsep` and distinct from
its kept side via `hk₁`/`hk₂`, still both reach the stance probe origin after the cut via
`hs₁`/`hs₂` -- so `w'` is genuinely still a 3-splitter); `hdead` is the downgrade trigger
(the gate's region around the stance lost all its reachable pending work, `e` being the
consumed one).  Conclusion: the stance origin is a fired `probeOrigin`, and on the
bookkeeping tour the probe meets the downgraded gate `w` **before** every surviving
3-splitter `w'` -- order-independent, so the listener at `w`'s dead side is woken first.
This is `stanceProbe_wakes` precomposed with the survivor grounding; the cut mechanism
packages identically via `cutProbe_wakes` + `threeSplitterAfter_of_survivors`. -/
theorem stanceProbe_wakes_concrete {e w w' v₁ v₂ : S.Work}
    (hv₁e : v₁ ≠ e) (hv₂e : v₂ ≠ e)
    (hsep : (S.cutGraph w').connectedComponentMk (S.stanceVertex v₁)
              ≠ (S.cutGraph w').connectedComponentMk (S.stanceVertex v₂))
    (hk₁ : (S.cutGraph w').connectedComponentMk (S.stanceVertex v₁)
              ≠ (S.cutGraph w').connectedComponentMk (S.stanceVertex w'))
    (hk₂ : (S.cutGraph w').connectedComponentMk (S.stanceVertex v₂)
              ≠ (S.cutGraph w').connectedComponentMk (S.stanceVertex w'))
    (hs₁ : (S.cutGraph e).Reachable (S.stanceVertex v₁) (S.stanceVertex e))
    (hs₂ : (S.cutGraph e).Reachable (S.stanceVertex v₂) (S.stanceVertex e))
    (hdead : ∀ v : S.Work, v ≠ e →
      ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) (S.stanceVertex e) ∧
         (S.cutGraph e).Reachable (S.stanceVertex v) (S.stanceVertex e))) :
    S.probeOrigins e (S.stanceVertex e) ∧
      TreeBetween.Between S.gadgetEmbedding.spanningTree_isTree
        (Sum.inl (S.stanceVertex e)) (Sum.inr w) (Sum.inr w') :=
  S.stanceProbe_wakes hdead
    (S.threeSplitterAfter_of_survivors hv₁e hv₂e hsep hk₁ hk₂ hs₁ hs₂)

/-- **The dead-region condition is origin-independent.**  The `hdead` hypothesis of
`wake_downgraded_grounded` ("no still-pending work reaches the probe origin avoiding
both the gate's blade and the placement's blade") depends only on the *region*, not
the chosen origin: if `o₀` and `o₁` are mutually reachable both avoiding the gate's
blade and avoiding the placement's blade -- i.e. lie in the same dead region -- then
`hdead` holds at `o₀` iff it holds at `o₁` (here, transfer from `o₀` to `o₁`).

This is the mathematical core of *"one ping for D≠S"*: every probe origin sitting in
the same dead region wakes exactly the same gates, so the planner needs only **one**
ping per dead region.  Combined with §9.5 keep-upper (which places the stance *and*
the surviving blade-neighbours in the one dead region a non-3-splitter cut creates),
the single stance ping subsumes the cut-pings.  The remaining input is precisely that
§9.5 co-location fact -- a navmesh-geometry statement, not a tree fact. -/
theorem hdead_region_indep {e w : S.Work} {o₀ o₁ : S.Vertex}
    (hw : (S.cutGraph w).Reachable o₀ o₁) (he : (S.cutGraph e).Reachable o₀ o₁)
    (h : ∀ v : S.Work, v ≠ e →
      ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) o₀ ∧
         (S.cutGraph e).Reachable (S.stanceVertex v) o₀)) :
    ∀ v : S.Work, v ≠ e →
      ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) o₁ ∧
         (S.cutGraph e).Reachable (S.stanceVertex v) o₁) := by
  rintro v hv ⟨hrw, hre⟩
  exact h v hv ⟨hrw.trans hw.symm, hre.trans he.symm⟩

/-- **Cut-pings are redundant for D≠S (modulo §9.5 co-location).**  Suppose a cut-ping
origin `o` (a surviving blade-neighbour) sees a dead region (`hdead`), and -- the §9.5
keep-upper fact -- `o` lies in the *same* dead region as the stance (mutually
reachable avoiding both the gate's blade and the placement's blade: `hcoW`, `hcoE`).
Then the **stance ping already wakes the same gate** `w` before every surviving
3-splitter: by `hdead_region_indep` the dead-region condition transfers from `o` to
the stance, and `wake_downgraded_grounded` fires from the stance.  So when the §9.5
co-location holds, the planner needs only the single stance ping; the ≤4 cut-pings
add nothing.  The only thing assumed is `hcoW`/`hcoE` -- the keep-upper navmesh
geometry (blade below stance ⟹ stance and surviving neighbours share the dead
region), the residual input. -/
theorem cutPing_redundant {e w w' : S.Work} {o : S.Vertex}
    (hcoW : (S.cutGraph w).Reachable o (S.stanceVertex e))
    (hcoE : (S.cutGraph e).Reachable o (S.stanceVertex e))
    (hdead : ∀ v : S.Work, v ≠ e →
      ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) o ∧
         (S.cutGraph e).Reachable (S.stanceVertex v) o))
    (hw' : (S.probeScenario e).ThreeSplitterAfter (Sum.inl (S.stanceVertex e)) w') :
    TreeBetween.Between S.gadgetEmbedding.spanningTree_isTree
      (Sum.inl (S.stanceVertex e)) (Sum.inr w) (Sum.inr w') :=
  S.wake_downgraded_grounded (S.hdead_region_indep hcoW hcoE hdead) hw'

/-- **D≠S one-ping, with the co-location discharged to keep-upper geometry.**  Both
graph-cut co-location hypotheses of `cutPing_redundant` are now replaced by *blade-free*
above-block reachability (`UpperReachable`): the cut-ping origin `o` reaches the stance by
a route staying above `block w` (`hupW`) and above `block e` (`hupE`).  Since each blade
sits at/below its block (`blade_y_le_block`), such an upper route survives both cuts
(`cutGraph_reachable_of_upper`), supplying `hcoW`/`hcoE`.  So the stance ping subsumes the
cut-ping whenever the keep-upper geometry holds, and the only inputs left are the two
above-block routes -- a purely spatial "player and surviving region sit above the placed
blocks, connected above them" statement, with the navmesh cut fully eliminated from the
hypotheses. -/
theorem cutPing_redundant_of_upper {e w w' : S.Work} {o : S.Vertex}
    (hupW : S.UpperReachable w o (S.stanceVertex e))
    (hupE : S.UpperReachable e o (S.stanceVertex e))
    (hdead : ∀ v : S.Work, v ≠ e →
      ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) o ∧
         (S.cutGraph e).Reachable (S.stanceVertex v) o))
    (hw' : (S.probeScenario e).ThreeSplitterAfter (Sum.inl (S.stanceVertex e)) w') :
    TreeBetween.Between S.gadgetEmbedding.spanningTree_isTree
      (Sum.inl (S.stanceVertex e)) (Sum.inr w) (Sum.inr w') :=
  S.cutPing_redundant (S.cutGraph_reachable_of_upper hupW)
    (S.cutGraph_reachable_of_upper hupE) hdead hw'

/-! ### The placement mechanism dichotomy -- exhaustive cases

Every committed placement `e` (never a 3-splitter, by this file's main guarantee) affects
the navmesh in exactly one of three ways, classified by whether its cut strands a still-
pending work and -- if so -- whether the blade coincides with the stance:

* **severs nothing** (`¬ SeversLiveWork e`): the cut isolates no live work, so the only
  thing the placement removes is `e` itself.  Any downgrade is then *work-disappearing*,
  woken from the stance (`stanceProbe_wakes`).
* **severs, `blade e = stanceVertex e` (D == S)**: the cut at the stance cell strands a
  live region; the planner fires from the (`≤ 4`) severed edges around the stance.
* **severs, `blade e ≠ stanceVertex e` (D ≠ S)**: the cut below the stance strands a live
  region; covered identically by a cut probe.

The two severing cases collapse for *coverage* -- `cutProbe_wakes` is uniform in the
blade/stance geometry; the D==S vs D≠S split governs only the *number* of pings (the
`cutPing_redundant`/`hdead_region_indep` optimization).  And because the placement is
never a 3-splitter, the stranded live region is *unique*
(`abandonedComponent_unique_of_not_isThreeSplitter`), so "the severed fragment" is well
defined.

The substantive content is `downgrade_mechanism`: the grounded form of the abstract
`before_not_after_cause`.  Whatever work's loss triggers a gate's downgrade, the cause is
exhaustively one of the two §9.6 mechanisms -- the work was *consumed* (it is `e`) or it
was *stranded by the cut* (`≠ e`, graph-reachable before by connectivity, not reachable
after).  The stranded branch hands `cutProbe_covers` its hypotheses verbatim
(`severed_fires_probe`). -/

/-- The placement `e` **severs a live work**: some still-pending `v ≠ e` has its stance
cut off from the placing stance by the blade.  (Before the placement the navmesh is
connected, so every such `v` *was* reachable; this says the cut disconnects one.) -/
def SeversLiveWork (e : S.Work) : Prop :=
  ∃ v : S.Work, v ≠ e ∧ ¬ (S.cutGraph e).Reachable (S.stanceVertex e) (S.stanceVertex v)

/-- **Exhaustive trichotomy of placements.**  Every placement either severs no live work,
or severs with `blade = stance` (D == S), or severs with `blade ≠ stance` (D ≠ S).  These
three are mutually exclusive and exhaustive -- the case skeleton of the §9.6 argument. -/
theorem placement_trichotomy (e : S.Work) :
    (¬ S.SeversLiveWork e) ∨
    (S.SeversLiveWork e ∧ S.blade e = S.stanceVertex e) ∨
    (S.SeversLiveWork e ∧ S.blade e ≠ S.stanceVertex e) := by
  by_cases hs : S.SeversLiveWork e
  · rcases eq_or_ne (S.blade e) (S.stanceVertex e) with h | h
    · exact Or.inr (Or.inl ⟨hs, h⟩)
    · exact Or.inr (Or.inr ⟨hs, h⟩)
  · exact Or.inl hs

/-- **A severed live work lands in a unique abandoned component.**  The work `v ≠ e` that
`SeversLiveWork` produces sits in a `cutGraph e`-component distinct from the kept/stance
side, i.e. an `abandonedComponent`.  Since `e` is never a 3-splitter, that component is
*unique* (`abandonedComponent_unique_of_not_isThreeSplitter`): there is at most one
stranded live fragment, so "the" severed region is well defined. -/
theorem severs_abandonedComponent {e : S.Work} (h : S.SeversLiveWork e) :
    ∃ C : S.CutComponent e, S.abandonedComponent e C := by
  obtain ⟨v, hve, hnr⟩ := h
  refine ⟨(S.cutGraph e).connectedComponentMk (S.stanceVertex v), ?_, v, hve, ?_⟩
  · intro hC
    exact hnr ((SimpleGraph.ConnectedComponent.eq.mp hC).symm)
  · exact (SimpleGraph.ConnectedComponent.mem_supp_iff _ _).mpr rfl

/-- **Mechanism dichotomy -- the grounded `before_not_after_cause`.**  Suppose work `v`
kept gate `w`'s region at `o` alive before the placement (`hbefore`: its stance reaches
`o` avoiding `w`'s blade) but no longer keeps it live afterwards (`hgone`: the body of the
dead-region condition `hdead`).  Then the loss is *exactly one* of the two §9.6
mechanisms: either `v = e` (the **consumed** work -- work-disappearing, woken from the
stance), or `v ≠ e` was **stranded by the cut** -- reachable to `o` in the full navmesh
(by connectivity) but not after deleting `e`'s blade.  The stranded alternative is
verbatim the `cutProbe_covers` severing input (`severed_fires_probe`). -/
theorem downgrade_mechanism {e w : S.Work} {o : S.Vertex} {v : S.Work}
    (hbefore : (S.cutGraph w).Reachable (S.stanceVertex v) o)
    (hgone : ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) o ∧
                (S.cutGraph e).Reachable (S.stanceVertex v) o)) :
    v = e ∨ (S.graph.Reachable o (S.stanceVertex v) ∧
             ¬ (S.cutGraph e).Reachable o (S.stanceVertex v)) := by
  rcases eq_or_ne v e with rfl | hne
  · exact Or.inl rfl
  · exact Or.inr ⟨S.graph_connected.preconnected o (S.stanceVertex v),
      fun hsurv => hgone ⟨hbefore, hsurv.symm⟩⟩

/-- **The severing branch fires a cut probe.**  A work stranded from `o` by the cut
(`hsev`, the severing alternative of `downgrade_mechanism`) means `cutProbe_covers`
produces a fired probe origin in `o`'s surviving fragment -- the bridge from the mechanism
dichotomy into `cutProbe_wakes`. -/
theorem severed_fires_probe {e v : S.Work} {o : S.Vertex} (ho : o ≠ S.blade e)
    (hsev : S.graph.Reachable o (S.stanceVertex v) ∧
            ¬ (S.cutGraph e).Reachable o (S.stanceVertex v)) :
    ∃ o', S.probeOrigins e o' ∧ (S.cutGraph e).Reachable o o' :=
  S.cutProbe_covers ho hsev.1 hsev.2

/-- **Capstone -- every downgrade cause is covered, by exhaustive cases.**  Combine the
mechanism dichotomy with cut-probe coverage: any work `v` whose loss downgrades gate `w`
at a probe-eligible origin `o` is *either* the consumed placement `e` itself (the
work-disappearing trigger -- woken from the stance by `stanceProbe_wakes`) *or* it caused
a genuine sever, for which a probe origin `o'` is fired in `o`'s surviving fragment
(`cutProbe_wakes`).  No third possibility -- this is the §9.6 case skeleton
(`placement_trichotomy`) discharged at the level of *why* a region died: consumption or
severing, each with its wake.  The `o ≠ blade e` side-condition is the only input (the
origin is a real navmesh vertex, not the deleted blade). -/
theorem mechanism_fires_probe {e w : S.Work} {o : S.Vertex} {v : S.Work}
    (ho : o ≠ S.blade e)
    (hbefore : (S.cutGraph w).Reachable (S.stanceVertex v) o)
    (hgone : ¬ ((S.cutGraph w).Reachable (S.stanceVertex v) o ∧
                (S.cutGraph e).Reachable (S.stanceVertex v) o)) :
    v = e ∨ ∃ o', S.probeOrigins e o' ∧ (S.cutGraph e).Reachable o o' := by
  rcases S.downgrade_mechanism hbefore hgone with h | hsev
  · exact Or.inl h
  · exact Or.inr (S.severed_fires_probe ho hsev)

/-- **The monolithic capstone -- every downgrade is woken, no geometric residual.**  The
downgraded gate `w` gates a region that went work-free after committing `e` (`hdead`,
region-level over everything the cut leaves reachable from a representative `o ≠ blade e`).
*One* case split -- does that dead region still reach the stance? -- fires the right probe
with no further hypothesis:

* **reaches the stance** (`cutGraph e`-reachable): the work-disappearing picture -- fire
  the *stance* probe (`stanceVertex e` is a `probeOrigin`, and `hdead` transfers to it for
  free, as it lies in the region);
* **severed from the stance**: the cut stranded the region -- by graph connectivity the
  stance reached `o` *before*, so `cutProbe_covers` fires a surviving blade-neighbour
  *inside* the stranded region.

Either way a genuinely **fired** probe origin `o'` (reachable from `o`) wakes the gate
**before every** surviving 3-splitter `w'` -- the `∀ w'` sits inside the `∃ o'`, evaluated
at the produced origin.  This is the full §9.6 inductive step: the *only* inputs are
`o ≠ blade e` (the region has a real representative) and the region-level deadness.  The
earlier `hconsume`/co-location residual is gone -- firing the cut probe (not the stance
probe) into a stranded region needs no co-location at all -- so neither branch is vacuous.
The cause classification (`downgrade_mechanism`: consumed `e` vs. stranded `≠ e`) is the
complementary *why*; this is the coverage-relevant *which probe*. -/
theorem downgrade_woken {e w : S.Work} {o : S.Vertex} (ho : o ≠ S.blade e)
    (hdead : ∀ o' : S.Vertex, (S.cutGraph e).Reachable o o' →
      ∀ u : S.Work, u ≠ e →
        ¬ ((S.cutGraph w).Reachable (S.stanceVertex u) o' ∧
           (S.cutGraph e).Reachable (S.stanceVertex u) o')) :
    ∃ o' : S.Vertex, S.probeOrigins e o' ∧ (S.cutGraph e).Reachable o o' ∧
      ∀ w' : S.Work, (S.probeScenario e).ThreeSplitterAfter (Sum.inl o') w' →
        TreeBetween.Between S.gadgetEmbedding.spanningTree_isTree
          (Sum.inl o') (Sum.inr w) (Sum.inr w') := by
  by_cases hreach : (S.cutGraph e).Reachable o (S.stanceVertex e)
  · exact ⟨S.stanceVertex e, Or.inl rfl, hreach,
      fun w' hw' => S.wake_downgraded_grounded (hdead _ hreach) hw'⟩
  · obtain ⟨o', hporig, hreach'⟩ :=
      S.cutProbe_covers ho (S.graph_connected.preconnected o (S.stanceVertex e)) hreach
    exact ⟨o', hporig, hreach',
      fun w' hw' => S.wake_downgraded_grounded (hdead _ hreach') hw'⟩

/-! ### The probe-count bound (PLAN §9.6)

How many probes does a single placement fire?  `probeOrigins` answers it
structurally: every origin is either the one work-completion origin
`stanceVertex e`, or a navmesh neighbour of the blade.  Since the navmesh has
degree at most four (one cardinal direction each, derived from the grounded move
graph), there are **at most four** cut-probe origins, hence at most five probes in
all. -/

/-- **Degree at most four, on the real navmesh.**  Every navmesh vertex has at most
four neighbours: the grounded move graph gives each edge a horizontal cardinal slot
(`World.moveGraph_adj_slot`) and a slot carries at most one edge
(`World.moveGraph_slot_unique`).  Concrete-state form of
`degree_le_four_of_unique_cardinal_slots`. -/
theorem graph_degree_le_four (S : OriginalState) (v : S.Vertex) :
    S.graph.degree v ≤ 4 :=
  degree_le_four_of_unique_cardinal_slots S.graph S.pos v
    (fun {_x} h => World.moveGraph_adj_slot (S.grounded.mp h))
    (fun {_x₁ _x₂ _d} h₁ h₂ s₁ s₂ =>
      S.pos_injective
        (World.moveGraph_slot_unique (S.grounded.mp h₁) (S.grounded.mp h₂) s₁ s₂))

/-- **At most four cut probes.**  The cut-probe origins are exactly the navmesh
neighbours of the placement's blade (the second disjunct of `probeOrigins`), and the
blade has at most four of them.  Combined with the single work-completion probe from
`stanceVertex e` (the first disjunct), a placement fires at most five probes in all
(`probeOrigins_ncard_le_five`). -/
theorem cutProbe_count_le_four (S : OriginalState) (e : S.Work) :
    S.graph.degree (S.blade e) ≤ 4 :=
  S.graph_degree_le_four (S.blade e)

/-- **At most five probes per placement.**  Every probe origin lies in
`{stanceVertex e} ∪ (neighbours of blade e)`, whose size is at most `1 + 4 = 5`. -/
theorem probeOrigins_ncard_le_five (S : OriginalState) (e : S.Work) :
    {o : S.Vertex | S.probeOrigins e o}.ncard ≤ 5 := by
  classical
  have hsub : {o : S.Vertex | S.probeOrigins e o}
      ⊆ ↑(insert (S.stanceVertex e) (S.graph.neighborFinset (S.blade e))) := by
    intro o ho
    rcases ho with h | h
    · exact Finset.mem_coe.mpr (Finset.mem_insert.mpr (Or.inl h))
    · exact Finset.mem_coe.mpr
        (Finset.mem_insert.mpr (Or.inr ((S.graph.mem_neighborFinset _ _).mpr h)))
  calc {o : S.Vertex | S.probeOrigins e o}.ncard
      ≤ (↑(insert (S.stanceVertex e) (S.graph.neighborFinset (S.blade e))) : Set S.Vertex).ncard :=
        Set.ncard_le_ncard hsub (Set.toFinite _)
    _ = (insert (S.stanceVertex e) (S.graph.neighborFinset (S.blade e))).card :=
        Set.ncard_coe_finset _
    _ ≤ (S.graph.neighborFinset (S.blade e)).card + 1 := Finset.card_insert_le _ _
    _ = S.graph.degree (S.blade e) + 1 := by rw [SimpleGraph.card_neighborFinset_eq_degree]
    _ ≤ 5 := by have := S.graph_degree_le_four (S.blade e); omega

end OriginalState

end Proof3Splitters
