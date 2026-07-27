import Braid

/-!
# Limits of the state-compatible paved-tie premise

This reduced schematic has one Java-style bottom slice and every block has a
schematic-or-ground gate witness. Its explicit slices cover the schematic and are
pairwise disjoint. It previously refuted `DeepPavedTiesB`, but only because the
checker quantified over pillar cells that cannot be the bottom-up committed fit:

* the old `diag1` candidate's support lies in the charge-protected erased prefix;
* another association uses a shape cell occupied by the schematic; and
* the remaining bad cell is the upper cell of a `diag2`, while the fit is committed
  from its lower head cell, which has the required low route.

The state-scoped checker now accepts the complete explicit partition. This file
keeps the former counterexample as a positive regression against reintroducing any
of those proof over-approximations.

The second schematic below is the next boundary. It is also floor-only,
support-seeded, and has exactly one bottom slice, but it still refutes the refined
empty-scaffold `DeepPavedTiesB`. Its bad fit is a whole, bottom-up `diag1`: the head
cell `(2,2,3)` is free and its schematic support `(2,1,3)` survives the protected
erasure, but neither requested route exists. The Java planner nevertheless completes
and validates the corresponding `AsciiWorld`. Thus even the refined static premise
still quantifies over a realizable fit that need not be the fit actually committed
in a reachable far-deep thaw.
-/

namespace Builder

def deepCp (x y z : ℤ) : Pos := ⟨x, y, z⟩

def deepCounterX : Finset Pos := [deepCp 1 3 3].toFinset
def deepCounterU : Finset Pos := [deepCp 1 1 1].toFinset

def deepCounterSlices : List (Finset Pos) :=
  [
    [deepCp 3 4 3].toFinset,
    [deepCp 1 4 4].toFinset,
    [deepCp 3 2 3].toFinset,
    [deepCp 2 3 2].toFinset,
    [deepCp 2 1 3, deepCp 3 1 3].toFinset,
    [deepCp 1 2 2].toFinset,
    [deepCp 0 4 2, deepCp 0 4 3].toFinset,
    [deepCp 2 0 1, deepCp 3 0 1, deepCp 3 0 2].toFinset,
    deepCounterX,
    [deepCp 0 2 1].toFinset,
    [deepCp 1 2 0].toFinset,
    [deepCp 1 3 1].toFinset,
    [deepCp 2 2 1].toFinset,
    [deepCp 2 3 4].toFinset,
    deepCounterU
  ]

def deepCounterSchematic : Finset Pos :=
  [
    deepCp 0 2 1, deepCp 0 4 2, deepCp 0 4 3, deepCp 1 1 1, deepCp 1 2 0,
    deepCp 1 2 2, deepCp 1 3 1, deepCp 1 3 3, deepCp 1 4 4, deepCp 2 0 1,
    deepCp 2 1 3, deepCp 2 2 1, deepCp 2 3 2, deepCp 2 3 4, deepCp 3 0 1,
    deepCp 3 0 2, deepCp 3 1 3, deepCp 3 2 3, deepCp 3 4 3
  ].toFinset

theorem deepCounter_seeded : ∀ p ∈ deepCounterSchematic, ∃ q,
    gateBox p q ∧ (q.y < 0 ∨ q ∈ deepCounterSchematic) := by
  intro p hp
  simp [deepCounterSchematic, deepCp] at hp
  rcases hp with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
    rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · exact ⟨deepCp 1 1 1, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 1 2 2, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 1 3 3, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 1 (-1) 1, by decide, Or.inl (by decide)⟩
  · exact ⟨deepCp 1 1 1, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 1 1 1, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 1 1 1, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 2 1 3, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 2 3 4, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 2 (-1) 1, by decide, Or.inl (by decide)⟩
  · exact ⟨deepCp 2 (-1) 3, by decide, Or.inl (by decide)⟩
  · exact ⟨deepCp 2 0 1, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 1 2 2, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 2 1 3, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 3 (-1) 1, by decide, Or.inl (by decide)⟩
  · exact ⟨deepCp 3 (-1) 2, by decide, Or.inl (by decide)⟩
  · exact ⟨deepCp 3 (-1) 3, by decide, Or.inl (by decide)⟩
  · exact ⟨deepCp 3 1 3, by decide, Or.inr (by decide)⟩
  · exact ⟨deepCp 3 2 3, by decide, Or.inr (by decide)⟩

set_option maxRecDepth 10000 in
theorem deepCounter_partition :
    listUnion deepCounterSlices = deepCounterSchematic ∧
      deepCounterSlices.Pairwise (fun A B => Disjoint A B) := by
  decide

set_option maxRecDepth 10000 in
theorem deepCounter_oneBottom :
    OneBottomFilterB deepCounterSchematic deepCounterSlices := by
  decide

theorem deepCounter_deepPaved_flat :
    DeepPavedTiesB deepCounterSchematic deepCounterSlices ∅ := by
  native_decide

/-! ## An accepted static counterexample to the refined premise -/

def acceptedCounterX : Finset Pos := [deepCp 3 2 3].toFinset
def acceptedCounterU : Finset Pos := [deepCp 2 0 2, deepCp 3 0 2].toFinset

def acceptedCounterSlices : List (Finset Pos) :=
  [
    acceptedCounterU,
    [deepCp 0 1 0, deepCp 0 1 1, deepCp 0 1 2, deepCp 0 1 3,
      deepCp 1 1 1, deepCp 1 1 2, deepCp 2 1 0, deepCp 2 1 1,
      deepCp 3 1 0].toFinset,
    [deepCp 2 2 2].toFinset,
    [deepCp 2 1 3].toFinset,
    [deepCp 3 2 1].toFinset,
    [deepCp 0 3 1, deepCp 0 3 2, deepCp 1 3 2, deepCp 1 3 3].toFinset,
    [deepCp 1 3 0].toFinset,
    [deepCp 2 3 4, deepCp 3 3 0, deepCp 3 3 2, deepCp 3 3 3,
      deepCp 3 3 4, deepCp 4 3 0, deepCp 4 3 1, deepCp 4 3 2,
      deepCp 4 3 3].toFinset,
    [deepCp 0 2 1].toFinset,
    [deepCp 2 2 4].toFinset,
    acceptedCounterX,
    [deepCp 4 2 2].toFinset,
    [deepCp 1 2 0].toFinset,
    [deepCp 1 2 3].toFinset
  ]

def acceptedCounterSchematic : Finset Pos :=
  [
    deepCp 0 1 0, deepCp 0 1 1, deepCp 0 1 2, deepCp 0 1 3,
    deepCp 0 2 1, deepCp 0 3 1, deepCp 0 3 2,
    deepCp 1 1 1, deepCp 1 1 2, deepCp 1 2 0, deepCp 1 2 3,
    deepCp 1 3 0, deepCp 1 3 2, deepCp 1 3 3,
    deepCp 2 0 2, deepCp 2 1 0, deepCp 2 1 1, deepCp 2 1 3,
    deepCp 2 2 2, deepCp 2 2 4, deepCp 2 3 4,
    deepCp 3 0 2, deepCp 3 1 0, deepCp 3 2 1, deepCp 3 2 3,
    deepCp 3 3 0, deepCp 3 3 2, deepCp 3 3 3, deepCp 3 3 4,
    deepCp 4 2 2, deepCp 4 3 0, deepCp 4 3 1, deepCp 4 3 2,
    deepCp 4 3 3
  ].toFinset

def acceptedSeedWitnesses : Finset Pos :=
  acceptedCounterSchematic ∪
    acceptedCounterSchematic.image (fun p => p.down) ∪
    acceptedCounterSchematic.image fun p => p.down.down

theorem acceptedCounter_above :
    ∀ p ∈ acceptedCounterSchematic, 0 ≤ p.y := by
  decide

set_option maxRecDepth 10000 in
theorem acceptedCounter_seededB :
    ∀ p ∈ acceptedCounterSchematic, ∃ q ∈ acceptedSeedWitnesses,
      gateBox p q ∧ (q.y < 0 ∨ q ∈ acceptedCounterSchematic) := by
  decide

theorem acceptedCounter_seeded :
    ∀ p ∈ acceptedCounterSchematic, ∃ q,
      gateBox p q ∧ (q.y < 0 ∨ q ∈ acceptedCounterSchematic) := by
  intro p hp
  obtain ⟨q, -, hgate, hq⟩ := acceptedCounter_seededB p hp
  exact ⟨q, hgate, hq⟩

set_option maxRecDepth 10000 in
theorem acceptedCounter_partition :
    listUnion acceptedCounterSlices = acceptedCounterSchematic ∧
      acceptedCounterSlices.Pairwise (fun A B => Disjoint A B) := by
  decide

set_option maxRecDepth 10000 in
theorem acceptedCounter_oneBottom :
    OneBottomFilterB acceptedCounterSchematic acceptedCounterSlices := by
  decide

theorem acceptedCounter_badTie :
    ¬ TiePavedB acceptedCounterSchematic acceptedCounterSlices ∅
      1 acceptedCounterX 1 := by
  native_decide

theorem acceptedCounter_not_deepPaved :
    ¬ DeepPavedTiesB acceptedCounterSchematic acceptedCounterSlices ∅ := by
  native_decide

end Builder
