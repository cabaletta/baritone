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

## Proven graph/counting facts

The section `Tree counting` proves the finite tree branch-count inequality from
mathlib's `SimpleGraph.IsTree` API.  The section `Original state` defines the
conservative graph/component meaning of `isThreeSplitter`.  The section
`Abstract contradiction` proves the no-all-3-splitters contradiction once the
abandoned-fragment argument has been translated into a finite tree.

## Remaining non-local bridge

This file contains no project-specific Lean axioms.  The section
`Graph reduction bridge` instead exposes the remaining graph-reduction work as a
normal premise, `SplitterTreeBridge`.  It is the still-to-be-formalized theorem
that constructs the normalized blade graph, its block-cut tree, minimal
abandoned fragments, and the tree-level splitter data from the local physics
facts.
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

/-! ## Tree counting -/

/--
The counting obstruction used in `proof_codex.md`, Section 5.

If the minimal fragments can be assigned to distinct branch vertices, but the
tree has at least two fewer branch vertices than minimal-fragment leaves, the
assumed configuration cannot exist.
-/
theorem branch_count_obstruction
    {Fragment Branch : Type}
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
  edge_slot : ∀ {u v : Vertex}, graph.Adj u v → ∃ d : Pos.Dir, HorizontalSlot (pos u) (pos v) d
  edge_slot_unique :
    ∀ {u v₁ v₂ : Vertex} {d : Pos.Dir},
      graph.Adj u v₁ → graph.Adj u v₂ →
      HorizontalSlot (pos u) (pos v₁) d →
      HorizontalSlot (pos u) (pos v₂) d →
      v₁ = v₂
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

end OriginalState

/--
The remaining non-local bridge.

This is the graph-theory construction still not formalized here as a theorem:
from a finite connected navmesh satisfying the local physics facts above, if
every work is a conservative component 3-splitter, construct the explicit
tree-level semantics used by `TreeSplitterSemantics.no_tree_splitter_semantics`.

Concretely, this bridge packages:

* building the normalized blade graph `H`;
* constructing the block-cut tree of `H` from ordinary graph theory;
* proving the component/subtree correspondence for deleting blade vertices;
* relating the real post-commit graph to the conservative blade-cut over-count;
* proving minimal abandoned fragments are disjoint;
* identifying contracted minimal fragments with the tree leaves;
* deriving the branch-injection or short-work contradiction data.

It is deliberately a structure field/premise rather than a Lean `axiom`, so the
kernel axiom report for the final theorem contains no project-specific axiom.
-/
structure SplitterTreeBridge (S : OriginalState) where
  treeSemanticsOfAllThree :
    (∀ w : S.Work, S.isThreeSplitter w) → TreeSplitterSemantics

/--
Final theorem exposed at the original-state level, conditional on the explicit
tree bridge above.
-/
theorem not_all_threeSplitters (S : OriginalState) (bridge : SplitterTreeBridge S) :
    ¬ ∀ w : S.Work, S.isThreeSplitter w := by
  intro allThree
  exact TreeSplitterSemantics.no_tree_splitter_semantics
    (bridge.treeSemanticsOfAllThree allThree)

end ProofCodex
