import Braid

/-!
# The remaining static route premise is not universal

This reduced schematic has one Java-style bottom slice and every block has a
schematic-or-ground gate witness. Its explicit slices cover the schematic and are
pairwise disjoint. Nevertheless the exact checker refutes `DeepPavedTiesB`: for
`X = {(1,3,3)}`, `U = {(1,1,1)}`, `y = 2`, `r = 0`, and `d = 1`, the viable
`diag1` cell `(1,3,2)` has neither route demanded by `TiePavedB`.

The floor-only Java planner completes the corresponding world, so this is a
counterexample to the proof's static over-approximation, not a Java failure. The
route obligation must be narrowed to the committed fit in a reachable thaw state.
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

def hasSchematicGateB (schematic S : Finset Pos) : Bool :=
  S.fold (· || ·) false fun b =>
    schematic.fold (· || ·) false fun q => decide (gateBox b q)

theorem deepCounter_partition :
    listUnion deepCounterSlices = deepCounterSchematic ∧
      deepCounterSlices.Pairwise (fun A B => Disjoint A B) := by
  native_decide

theorem deepCounter_oneBottom :
    (deepCounterSlices.filter fun S =>
      !(hasSchematicGateB deepCounterSchematic S)).length = 1 := by
  native_decide

theorem deepCounter_not_deepPaved :
    ¬ DeepPavedTiesB deepCounterSchematic deepCounterSlices := by
  intro h
  dsimp only [DeepPavedTiesB] at h
  have hpaved := h deepCounterX (by native_decide) 2 (by native_decide)
    (by native_decide) 0 (by native_decide)
    deepCounterU (by native_decide) (by native_decide)
    1 (by native_decide) (by native_decide)
  exact (by native_decide : ¬
    TiePavedB deepCounterSchematic deepCounterSlices 2 deepCounterX 1) hpaved

end Builder
