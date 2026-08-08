import Conformance
import Braid

/-!
# Reflection: the checker's booleans are the model's propositions

`Conformance.lean` is an executable over hash sets; `Strategy.lean`/`Rules.lean`/`Braid.lean`
are propositions over `Finset Pos`. The conformance sweep is only evidence about the model
if those two agree, and "agree" has to be a theorem, not a reading. This file proves the
agreement, one predicate at a time, as `boolPredicate = true ↔ modelProposition`.

**Where the shift lives.** `Conformance.replay` maps the whole trace through `sh` once —
`w := mkWld (t.blocks.map sh)`, and `built`, `solidLive`, `w.schem`, `w.slices` are all
filled with already-shifted cells — so every predicate in the checker is evaluated in
post-shift coordinates. The bridge is therefore coordinate-IDENTITY (`toPos ⟨x,y,z⟩ =
⟨x,y,z⟩`) and every lemma here is stated post-shift. Nothing in this file needs to know
the shift exists; reconciling the trace's raw coordinates with the model's ground plane is
`replay`'s ingestion, checked separately by the `SKIP` filter.

**What is assumed rather than proved.** The correspondences between the checker's
concrete state and the model's are hypotheses, named at each lemma:

* `hschem`/`hbuilt`/`hsolid` — hash-set membership against `Finset`/`State.solid`
  membership. `hsolid` is stated against the model's `State.solid` PREDICATE, not against
  `σ.built`, because the checker materializes the ground rows into `solidLive` where the
  model has a `p.y < 0` disjunct.
* `hslice` — the checker's slice array against a model slice family `Tof`. Proving the
  checker's connected-components slicer equals `theSlices` is deliberately out of scope
  here; every lemma that needs slices is parameterized over the correspondence instead.
* `hinj` — distinct slice indices name distinct slices, which the model states as `C ≠ T`
  and the checker as `j != i`.
* `hbegun` — the replay's `begun` bookkeeping against `Begun`.

Each is a real proof obligation for the eventual end-to-end theorem, and each is written
so that discharging it is a separate, self-contained job. One of those jobs is done: the
band correspondence's roster — `hschem`, `hslice`, `hinj` and the two registry facts the
charge row reads — is discharged against `mkWld`/`mkData`/`components` below, so the
charge row's headline rows are stated unconditionally at the data the checker builds
(`eligible_iff_mkWld`). See "The hypothesis roster, spent".
-/

namespace Reflect

open Builder
open Conformance (C3 Shp Wld Data Col)

/-! ## The data bridge -/

/-- The checker's cell as a model cell. Coordinate-identity: see the shift note above. -/
def toPos (c : C3) : Pos := ⟨c.x, c.y, c.z⟩

/-- The model's cell as a checker cell. -/
def ofPos (p : Pos) : C3 := ⟨p.x, p.y, p.z⟩

@[simp] theorem toPos_ofPos (p : Pos) : toPos (ofPos p) = p := rfl

@[simp] theorem ofPos_toPos (c : C3) : ofPos (toPos c) = c := rfl

theorem toPos_injective : Function.Injective toPos := by
  intro a b h
  have hx : a.x = b.x := congrArg Pos.x h
  have hy : a.y = b.y := congrArg Pos.y h
  have hz : a.z = b.z := congrArg Pos.z h
  cases a; cases b; simp_all

@[simp] theorem toPos_eq_iff (a b : C3) : toPos a = toPos b ↔ a = b :=
  ⟨fun h => toPos_injective h, fun h => by rw [h]⟩

@[simp] theorem toPos_x (c : C3) : (toPos c).x = c.x := rfl
@[simp] theorem toPos_y (c : C3) : (toPos c).y = c.y := rfl
@[simp] theorem toPos_z (c : C3) : (toPos c).z = c.z := rfl

@[simp] theorem toPos_down_one (c : C3) : toPos (c.down 1) = (toPos c).down := rfl

@[simp] theorem toPos_down_two (c : C3) : toPos (c.down 2) = (toPos c).down.down := by
  apply Pos.ext <;> simp [toPos, Conformance.C3.down, Pos.down]
  ring

@[simp] theorem toPos_side (c : C3) (d : ℤ × ℤ) : toPos (c.side d) = (toPos c).side d := rfl

/-- The two direction lists are the same literal. -/
theorem dirs_eq : Conformance.dirs = Builder.dirs := rfl

/-! ## `plusCells` / `gateCells` — the plus-shaped boxes -/

theorem mem_plusCells_iff (b c : C3) :
    c ∈ b.plusCells ↔ inPlus (toPos b) (toPos c) := by
  simp only [Conformance.C3.plusCells, inPlus, List.mem_cons, List.mem_map, ← dirs_eq]
  constructor
  · rintro (rfl | ⟨d, hd, rfl⟩)
    · exact Or.inl rfl
    · exact Or.inr ⟨d, hd, rfl⟩
  · rintro (h | ⟨d, hd, h⟩)
    · exact Or.inl (toPos_injective h)
    · exact Or.inr ⟨d, hd, (toPos_injective h).symm⟩

theorem mem_gateCells_iff (b q : C3) :
    q ∈ b.gateCells ↔ gateBox (toPos b) (toPos q) := by
  simp only [Conformance.C3.gateCells, gateBox, List.mem_flatMap, List.mem_cons,
    List.not_mem_nil, or_false]
  constructor
  · rintro ⟨c, hc, (rfl | rfl)⟩
    · exact ⟨toPos c, (mem_plusCells_iff b c).mp hc, Or.inl (by simp)⟩
    · exact ⟨toPos c, (mem_plusCells_iff b c).mp hc, Or.inr (by simp)⟩
  · rintro ⟨c, hc, hq⟩
    refine ⟨ofPos c, (mem_plusCells_iff b (ofPos c)).mpr (by simpa using hc), ?_⟩
    rcases hq with h | h
    · exact Or.inl (toPos_injective (by simpa using h))
    · exact Or.inr (toPos_injective (by simpa using h))

/-! ## Boolean plumbing

Two helpers, so that no proof below ever case-splits on a hash-set lookup (which is a
`match` on a bucket probe, not on a `Bool` variable, and defeats dependent elimination). -/

theorem bool_of_not {b : Bool} (h : ¬ (b = true)) : b = false := by
  cases b with
  | false => rfl
  | true => exact absurd rfl h

/-- The checker compares cells with the derived `BEq`; the model with `Eq`. -/
theorem c3_beq_iff (a b : C3) : (a == b) = true ↔ a = b := by
  cases a; cases b
  simp only [BEq.beq, Conformance.instBEqC3.beq, Bool.and_eq_true, decide_eq_true_eq,
    Conformance.C3.mk.injEq]

/-- The derived `BEq` on the checker's cell is lawful — `C3` is three `Int`s — and its
derived `Hashable` respects it. `deriving BEq, Hashable` supplies neither fact, and
without them none of the `Std.HashSet`/`Std.HashMap` lemmas fire on a cell-keyed
structure, which is what every erasure-accumulator argument below needs. -/
instance c3LawfulBEq : LawfulBEq C3 where
  eq_of_beq h := (c3_beq_iff _ _).mp h
  rfl := (c3_beq_iff _ _).mpr rfl

instance c3LawfulHashable : LawfulHashable C3 where
  hash_eq a b h := by rw [eq_of_beq h]

/-! ## Solidity and stances -/

/-- `Conformance.solid` against `State.solid`, at a scaffold-free state. The checker's
`built` carries schematic placements only, so the model's scaffold disjunct has to be
empty for the two to agree — which is exactly the state class the no-strand deferral now
judges at, and exactly what `Gates`'s owed conjunct turns on (see `gates_owed_empty`). -/
theorem solid_iff {built : Std.HashSet C3} {σ : State} (p : C3)
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built)
    (hscaf : σ.scaf = ∅) :
    Conformance.solid built p = true ↔ σ.solid (toPos p) := by
  have hno : toPos p ∉ σ.scaf := by rw [hscaf]; simp
  simp only [Conformance.solid, State.solid, Bool.or_eq_true, decide_eq_true_eq, hbuilt,
    toPos_y]
  tauto

/-- `canStand` against `Rules.lean`'s `stanceOK`. The hypothesis is about the model's
solid PREDICATE because the checker materializes the ground rows into its set. -/
theorem canStand_iff {solidSet : Std.HashSet C3} {σ : State} (s : C3)
    (hsolid : ∀ c : C3, solidSet.contains c = true ↔ σ.solid (toPos c)) :
    Conformance.canStand solidSet s = true ↔ stanceOK σ (toPos s) := by
  have hd : toPos (Conformance.MC3 s 0 (-1) 0) = (toPos s).down := by
    apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.down]
    ring
  have hu : toPos (Conformance.MC3 s 0 1 0) = (toPos s).up := by
    apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.up]
  have hfree : ∀ c : C3, (!solidSet.contains c) = true ↔ ¬ σ.solid (toPos c) := by
    intro c
    simp only [Bool.not_eq_true', Bool.eq_false_iff, ne_eq, hsolid]
  simp only [Conformance.canStand, stanceOK, Bool.and_eq_true, hsolid, hfree, hd, hu]
  tauto

/-! ## Shapes -/

/-- The checker's `Shp` record renders the model's `Shape` at `b`: same support, same
pillar cells in the same order, same approach band. -/
def ShpOf (b : C3) (s : Shp) (S : Shape) : Prop :=
  S.dirOK ∧ toPos s.supp = S.support (toPos b) ∧
    s.cells.map toPos = S.cells (toPos b) ∧ s.approach = approachY S (toPos b)

/-- Every record the checker enumerates renders some model shape. -/
theorem shapes_sound (b : C3) {s : Shp} (hs : s ∈ Conformance.shapes b) :
    ∃ S, ShpOf b s S := by
  simp only [Conformance.shapes, List.mem_cons, List.mem_flatMap] at hs
  rcases hs with rfl | rfl | ⟨d, hd, hmem⟩
  · exact ⟨Shape.direct, trivial, rfl, rfl, rfl⟩
  · exact ⟨Shape.gap, trivial, by simp [Shape.support], by simp [Shape.cells], rfl⟩
  · simp only [List.not_mem_nil, or_false] at hmem
    rw [dirs_eq] at hd
    rcases hmem with rfl | rfl | rfl
    · exact ⟨Shape.lateral d, hd, rfl, rfl, rfl⟩
    · exact ⟨Shape.diag1 d, hd, by simp [Shape.support], by simp [Shape.cells], rfl⟩
    · exact ⟨Shape.diag2 d, hd, by simp [Shape.support], by simp [Shape.cells], rfl⟩

/-- Every model shape with a legal direction is enumerated. -/
theorem shapes_complete (b : C3) (S : Shape) (hd : S.dirOK) :
    ∃ s ∈ Conformance.shapes b, ShpOf b s S := by
  cases S with
  | direct =>
    refine ⟨⟨"direct", b.down 1, [], b.y⟩, ?_, trivial, rfl, rfl, rfl⟩
    simp [Conformance.shapes]
  | gap =>
    refine ⟨⟨"gap", b.down 2, [b.down 1], b.y⟩, ?_, trivial, by simp [Shape.support],
      by simp [Shape.cells], rfl⟩
    simp [Conformance.shapes]
  | lateral d =>
    have hd' : d ∈ Conformance.dirs := by rw [dirs_eq]; exact hd
    refine ⟨⟨"lateral", b.side d, [], b.y + 1⟩, ?_, hd, rfl, rfl, rfl⟩
    simp only [Conformance.shapes, List.mem_cons, List.mem_flatMap]
    exact Or.inr (Or.inr ⟨d, hd', by simp⟩)
  | diag1 d =>
    have hd' : d ∈ Conformance.dirs := by rw [dirs_eq]; exact hd
    refine ⟨⟨"diag1", (b.side d).down 1, [b.side d], b.y⟩, ?_, hd, rfl, rfl, rfl⟩
    simp only [Conformance.shapes, List.mem_cons, List.mem_flatMap]
    exact Or.inr (Or.inr ⟨d, hd', by simp⟩)
  | diag2 d =>
    have hd' : d ∈ Conformance.dirs := by rw [dirs_eq]; exact hd
    refine ⟨⟨"diag2", (b.side d).down 2, [(b.side d).down 1, b.side d], b.y⟩, ?_, hd,
      by simp [Shape.support], by simp [Shape.cells], rfl⟩
    simp only [Conformance.shapes, List.mem_cons, List.mem_flatMap]
    exact Or.inr (Or.inr ⟨d, hd', by simp⟩)

/-- `fits` against `Strategy.lean`'s `ShapeFits`. -/
theorem fits_iff {w : Wld} {built : Std.HashSet C3} {σ : State} {schematic : Finset Pos}
    {b : C3} {s : Shp} {S : Shape} (hcorr : ShpOf b s S)
    (hschem : ∀ c : C3, w.schem.contains c = true ↔ toPos c ∈ schematic)
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built)
    (hscaf : σ.scaf = ∅) :
    Conformance.fits w built s = true ↔ ShapeFits schematic σ (toPos b) S := by
  obtain ⟨hdir, hsupp, hcells, -⟩ := hcorr
  constructor
  · intro h
    simp only [Conformance.fits, Bool.and_eq_true, List.all_eq_true] at h
    refine ⟨hdir, hsupp ▸ (solid_iff _ hbuilt hscaf).mp h.1, ?_⟩
    intro c hc
    rw [← hcells, List.mem_map] at hc
    obtain ⟨c', hc', rfl⟩ := hc
    have hb := h.2 c' hc'
    simp only [Bool.not_eq_true', Bool.eq_false_iff, ne_eq] at hb
    exact ⟨fun hsl => hb.1 ((solid_iff (built := built) c' hbuilt hscaf).mpr hsl),
      fun hsc => hb.2 ((hschem c').mpr hsc)⟩
  · rintro ⟨-, hsu, hce⟩
    simp only [Conformance.fits, Bool.and_eq_true, List.all_eq_true]
    refine ⟨(solid_iff _ hbuilt hscaf).mpr (hsupp ▸ hsu), ?_⟩
    intro c' hc'
    have hc : toPos c' ∈ S.cells (toPos b) := by
      rw [← hcells, List.mem_map]; exact ⟨c', hc', rfl⟩
    obtain ⟨h1, h2⟩ := hce _ hc
    simp only [Bool.not_eq_true']
    exact ⟨bool_of_not fun hh => h1 ((solid_iff (built := built) c' hbuilt hscaf).mp hh),
      bool_of_not fun hh => h2 ((hschem c').mp hh)⟩

/-! ## Cleanliness and gates -/

/-- `cleanSh` against `Conforming.clean`'s clause: every pillar cell's own gate box built. -/
theorem cleanSh_iff {w : Wld} {built : Std.HashSet C3} {σ : State} {schematic : Finset Pos}
    {b : C3} {s : Shp} {S : Shape} (hcorr : ShpOf b s S)
    (hschem : ∀ c : C3, w.schem.contains c = true ↔ toPos c ∈ schematic)
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built) :
    Conformance.cleanSh w built s = true ↔
      ∀ c ∈ S.cells (toPos b), ∀ q ∈ schematic, gateBox c q → q ∈ σ.built := by
  obtain ⟨-, -, hcells, -⟩ := hcorr
  simp only [Conformance.cleanSh, List.all_eq_true, Bool.or_eq_true, Bool.not_eq_true',
    Bool.eq_false_iff, ne_eq]
  constructor
  · intro h c hc q hq hgb
    rw [← hcells, List.mem_map] at hc
    obtain ⟨c', hc', rfl⟩ := hc
    have hx := h c' hc' (ofPos q) ((mem_gateCells_iff c' (ofPos q)).mpr (by simpa using hgb))
    rcases hx with hn | hy
    · exact absurd ((hschem (ofPos q)).mpr (by simpa using hq)) hn
    · simpa using (hbuilt (ofPos q)).mp hy
  · intro h c' hc' q hq
    have hc : toPos c' ∈ S.cells (toPos b) := by
      rw [← hcells, List.mem_map]; exact ⟨c', hc', rfl⟩
    by_cases hs : w.schem.contains q = true
    · exact Or.inr ((hbuilt q).mpr
        (h _ hc _ ((hschem q).mp hs) ((mem_gateCells_iff c' q).mp hq)))
    · exact Or.inl hs

/-- The refutation form, spelled out so no proof below needs `push_neg`. -/
theorem cleanSh_false_iff {w : Wld} {built : Std.HashSet C3} {σ : State}
    {schematic : Finset Pos} {b : C3} {s : Shp} {S : Shape} (hcorr : ShpOf b s S)
    (hschem : ∀ c : C3, w.schem.contains c = true ↔ toPos c ∈ schematic)
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built) :
    Conformance.cleanSh w built s = false ↔
      ∃ c ∈ S.cells (toPos b), ∃ q ∈ schematic, gateBox c q ∧ q ∉ σ.built := by
  rw [Bool.eq_false_iff, ne_eq, cleanSh_iff hcorr hschem hbuilt]
  constructor
  · intro h
    by_contra hcon
    exact h fun c hc q hq hgb => by
      by_contra hnq
      exact hcon ⟨c, hc, q, hq, hgb, hnq⟩
  · rintro ⟨c, hc, q, hq, hgb, hnq⟩ hall
    exact hnq (hall c hc q hq hgb)

/-- `gatesOk` against `Gates`'s SCHEMATIC conjunct. The owed/pillar conjunct has no
checker counterpart; `gates_owed_empty` and `gates_owed_not_vacuous` say exactly when
that omission is sound. -/
theorem gatesOk_iff {w : Wld} {built : Std.HashSet C3} {σ : State} {schematic : Finset Pos}
    {i : Nat} {T : Finset Pos}
    (hschem : ∀ c : C3, w.schem.contains c = true ↔ toPos c ∈ schematic)
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built)
    (hslice : ∀ c : C3, c ∈ w.slices[i]! ↔ toPos c ∈ T) :
    Conformance.gatesOk w built i = true ↔
      ∀ b ∈ T, ∀ q ∈ schematic, gateBox b q → q ∈ σ.built := by
  simp only [Conformance.gatesOk, Array.all_eq_true', List.all_eq_true, Bool.or_eq_true,
    Bool.not_eq_true', Bool.eq_false_iff, ne_eq]
  constructor
  · intro h b hb q hq hgb
    have hb' : ofPos b ∈ w.slices[i]! := (hslice (ofPos b)).mpr (by simpa using hb)
    have hx := h _ hb' (ofPos q) ((mem_gateCells_iff (ofPos b) (ofPos q)).mpr (by simpa using hgb))
    rcases hx with hn | hy
    · exact absurd ((hschem (ofPos q)).mpr (by simpa using hq)) hn
    · simpa using (hbuilt (ofPos q)).mp hy
  · intro h b hb q hq
    by_cases hs : w.schem.contains q = true
    · exact Or.inr ((hbuilt q).mpr
        (h _ ((hslice b).mp hb) _ ((hschem q).mp hs) ((mem_gateCells_iff b q).mp hq)))
    · exact Or.inl hs

/-! ## The `Gates` owed conjunct: what the checker's omission costs

The inventory listed `Gates`'s second conjunct as having no checker counterpart — the
first candidate UNDER-strictness the harness has produced. These three lemmas settle when
that is sound. -/

/-- With nothing owed, `Gates` IS the schematic conjunct — for any scaffold set. This is
the sound case, and it is the case the checker judges: a slice with a committed pillar
cell is `pillarLocked`, and no block of a pillar-locked slice is admitted. -/
theorem gates_owed_empty (schematic built T scaf : Finset Pos) :
    Gates schematic built T ∅ scaf ↔ ∀ b ∈ T, ∀ q ∈ schematic, gateBox b q → q ∈ built := by
  simp [Gates]

/-- `σ.scaf = ∅` alone does NOT make the owed conjunct vacuous — it makes it maximally
demanding: no owed cell may lie in any block's pillar box. Concretely, one block owing
the cell directly beneath it already fails, with an empty schematic and nothing built. -/
theorem gates_owed_not_vacuous :
    ¬ Gates (∅ : Finset Pos) ∅ {(⟨0, 0, 0⟩ : Pos)} {(⟨0, -1, 0⟩ : Pos)} ∅ := by
  intro h
  have hx := h.2 ⟨0, 0, 0⟩ (by simp) ⟨0, -1, 0⟩ (by simp) (Or.inl (by simp [Pos.down]))
  simp at hx

/-- And with an empty scaffold set the owed conjunct is exactly a pillar-box exclusion. -/
theorem gates_scaf_empty (schematic built T owed : Finset Pos) :
    Gates schematic built T owed ∅ ↔
      (∀ b ∈ T, ∀ q ∈ schematic, gateBox b q → q ∈ built) ∧
        ∀ b ∈ T, ∀ c ∈ owed, ¬ pillarBox b c := by
  simp only [Gates]
  constructor
  · rintro ⟨h1, h2⟩
    refine ⟨h1, fun b hb c hc hp => ?_⟩
    have hx := h2 b hb c hc hp
    simp at hx
  · rintro ⟨h1, h2⟩
    exact ⟨h1, fun b hb c hc hp => absurd hp (h2 b hb c hc)⟩

/-! ## Waiting -/

/-- `Data.waiting` against `Strategy.lean`'s `Waiting`, at the population
`BraidConforming` uses it at (`T \ σ.built`) — which is what the checker's own
`!built.contains b` filter renders. -/
theorem waiting_iff {D : Data} {built : Std.HashSet C3} {σ : State} {schematic : Finset Pos}
    {i : Nat} {T : Finset Pos}
    (hschem : ∀ c : C3, D.w.schem.contains c = true ↔ toPos c ∈ schematic)
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built)
    (hslice : ∀ c : C3, c ∈ D.w.slices[i]! ↔ toPos c ∈ T)
    (hscaf : σ.scaf = ∅) :
    Data.waiting D built i = true ↔ Waiting schematic σ (T \ σ.built) := by
  simp only [Data.waiting, Array.any_eq_true', Bool.and_eq_true, Bool.not_eq_true',
    Bool.eq_false_iff, ne_eq, List.any_eq_true, Waiting, Finset.mem_sdiff]
  constructor
  · rintro ⟨b, hb, hnb, s, hs, hfit, hcl⟩
    obtain ⟨S, hcorr⟩ := shapes_sound b hs
    obtain ⟨c, hc, q, hq, hgb, hnq⟩ :=
      (cleanSh_false_iff hcorr hschem hbuilt).mp (bool_of_not hcl)
    exact ⟨toPos b, ⟨(hslice b).mp hb, fun hcb => hnb ((hbuilt b).mpr hcb)⟩,
      S, (fits_iff hcorr hschem hbuilt hscaf).mp hfit, c, hc, q, hq, hgb, hnq⟩
  · rintro ⟨b, ⟨hbT, hbB⟩, S, hfit, c, hc, q, hq, hgb, hnq⟩
    obtain ⟨s, hs, hcorr⟩ := shapes_complete (ofPos b) S hfit.hdir
    refine ⟨ofPos b, (hslice (ofPos b)).mpr (by simpa using hbT),
      fun hcb => hbB (by simpa using (hbuilt (ofPos b)).mp hcb), s, hs, ?_, ?_⟩
    · exact (fits_iff hcorr hschem hbuilt hscaf).mpr (by simpa using hfit)
    · exact fun hcl =>
        hnq ((cleanSh_iff hcorr hschem hbuilt).mp hcl c (by simpa using hc) q hq hgb)

/-! ## Sealing -/

/-- `Data.sealed` against `Braid.lean`'s `SealedOnCol` — the own-column arm of the
sealed suspension, which is exactly what the checker's loop computes. The wide
`SealedOn` is rendered jointly with `Data.javaGatesOk`: see `sealedOn_of_gate_owner`
and `not_sealedOn_iff_checker` below. `hinj` is where the checker's index inequality
`j != i` meets the model's set inequality `C ≠ T`. -/
theorem sealed_iff {D : Data} {σ : State} {begun : Std.HashSet Nat} {i : Nat}
    {pending : List Nat} {Tof : Nat → Finset Pos}
    (hslice : ∀ j : Nat, ∀ c : C3, c ∈ D.w.slices[j]! ↔ toPos c ∈ Tof j)
    (hinj : ∀ j ∈ pending, j ≠ i → Tof j ≠ Tof i)
    (hbegun : ∀ j : Nat, begun.contains j = true ↔ Begun σ (Tof j)) :
    Data.sealed D begun i pending = true ↔ SealedOnCol σ (pending.map Tof) (Tof i) := by
  simp only [Data.sealed, List.any_eq_true, Bool.and_eq_true, bne_iff_ne, ne_eq,
    Array.any_eq_true', Bool.or_eq_true, c3_beq_iff, SealedOnCol, List.mem_map]
  constructor
  · rintro ⟨j, hj, ⟨hne, hbeg⟩, p, hp, q, hq, hpq⟩
    refine ⟨Tof j, ⟨j, hj, rfl⟩, hinj j hj hne, (hbegun j).mp hbeg,
      toPos p, (hslice i p).mp hp, ?_⟩
    rcases hpq with rfl | rfl
    · exact Or.inl (by simpa using (hslice j (p.down 1)).mp hq)
    · exact Or.inr (by simpa using (hslice j (p.down 2)).mp hq)
  · rintro ⟨C, ⟨j, hj, rfl⟩, hne, hbeg, p, hp, hpd⟩
    refine ⟨j, hj, ⟨fun hji => hne (by rw [hji]), (hbegun j).mpr hbeg⟩, ofPos p,
      (hslice i (ofPos p)).mpr (by simpa using hp), ?_⟩
    rcases hpd with h | h
    · exact ⟨ofPos p.down, (hslice j (ofPos p.down)).mpr (by simpa using h),
        Or.inl (toPos_injective (by simp))⟩
    · exact ⟨ofPos p.down.down, (hslice j (ofPos p.down.down)).mpr (by simpa using h),
        Or.inr (toPos_injective (by simp))⟩

/-! ## Walk-reachability -/

/-- `Data.walkReach` against `Strategy.lean`'s `WalkReach`, again at `T \ σ.built`. -/
theorem walkReach_iff {D : Data} {built : Std.HashSet C3} {σ : State} {schematic : Finset Pos}
    {i : Nat} {T : Finset Pos} {h : ℤ}
    (hschem : ∀ c : C3, D.w.schem.contains c = true ↔ toPos c ∈ schematic)
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built)
    (hslice : ∀ c : C3, c ∈ D.w.slices[i]! ↔ toPos c ∈ T)
    (hscaf : σ.scaf = ∅) :
    Data.walkReach D built i h = true ↔ WalkReach schematic σ (T \ σ.built) h := by
  simp only [Data.walkReach, Array.any_eq_true', Bool.and_eq_true, Bool.not_eq_true',
    Bool.eq_false_iff, ne_eq, List.any_eq_true, WalkReach, Finset.mem_sdiff,
    decide_eq_true_eq]
  constructor
  · rintro ⟨b, hb, hnb, s, hs, ⟨hfit, hcl⟩, happ⟩
    obtain ⟨S, hcorr⟩ := shapes_sound b hs
    have hap := hcorr.2.2.2
    exact ⟨toPos b, ⟨(hslice b).mp hb, fun hcb => hnb ((hbuilt b).mpr hcb)⟩, S,
      (fits_iff hcorr hschem hbuilt hscaf).mp hfit,
      (cleanSh_iff hcorr hschem hbuilt).mp hcl, hap ▸ happ⟩
  · rintro ⟨b, ⟨hbT, hbB⟩, S, hfit, hcl, happ⟩
    obtain ⟨s, hs, hcorr⟩ := shapes_complete (ofPos b) S hfit.hdir
    have hap := hcorr.2.2.2
    refine ⟨ofPos b, (hslice (ofPos b)).mpr (by simpa using hbT),
      fun hcb => hbB (by simpa using (hbuilt (ofPos b)).mp hcb), s, hs,
      ⟨(fits_iff hcorr hschem hbuilt hscaf).mpr (by simpa using hfit), ?_⟩, ?_⟩
    · exact (cleanSh_iff hcorr hschem hbuilt).mpr (by simpa using hcl)
    · rw [hap]; simpa using happ

/-! ## The band-flood blocker

`bandBlocked` is the one part of the flood cluster that is state-free and mechanical, so
it is proved here; the flood itself is round 2 (see the scouting note below). -/

/-- The checker's `blocked` argument to `flood` against `Strategy.lean`'s `bandBlocked`. -/
theorem bandBlocked_iff {w : Wld} {erased : Std.HashSet C3} {schematic : Finset Pos}
    {E : Set Pos} {y : ℤ} (c : Conformance.Col)
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hE : ∀ q : C3, erased.contains q = true ↔ toPos q ∈ E) :
    ([y, y + 1].any fun yy =>
        w.schem.contains ⟨c.1, yy, c.2⟩ && !erased.contains ⟨c.1, yy, c.2⟩) = true ↔
      bandBlocked schematic y E c := by
  simp only [List.any_cons, List.any_nil, Bool.or_false, Bool.or_eq_true, Bool.and_eq_true,
    Bool.not_eq_true', Bool.eq_false_iff, ne_eq, hschem, hE, bandBlocked, colPos]
  rfl

/-! ## The flood row: the checker's BFS is the model's `FloodReach`

`floodBy` is two passes over the padded box: a seeding walk of the boundary ring, then
`floodScan`, a fuel-bounded BFS that never dequeues. Both are proved here against
`Strategy.lean`'s `FloodReach`, and the result is stated once over an abstract blocker, so
`flood` and `liveReach` are two instantiations of one induction rather than two proofs.

Three things the statement has to get right:

1. **`Ext` is the padded ring, not "the exterior".** `FloodReach.ext` admits an `Ext`
   column unconditionally, and `floodBy` seeds exactly the padded box's boundary ring.
   `ExtOf` below is "on or beyond the ring", which makes the seeds `ext`-reachable.
2. **No padding hypothesis is needed.** `mkWld` pads the schematic's bounds by 2, and one
   might expect that to be a premise — the reason no ring column is blocked. It is not:
   both sides admit ring columns *without consulting the blocker* (`FloodReach.ext` takes
   no freeness argument; the seeding loops' only guard is `!reached.contains`). Padding is
   a fact about the checker's inputs, not a hypothesis of the bridge.
3. **`hin` is not optional.** The model's flood leaves the box freely; the checker's
   cannot. Outside the box the two disagree trivially (`ExtOf` holds, `reached` does not),
   so the biconditional is in-box only and every downstream consumer inherits the bound.
   That the disagreement is harmless is `ext_of_not_inBox` and `ext_of_adj_out`: an
   out-of-box column is `Ext` anyway, and a step back into the box lands on a seed.
-/

/-- The model's `Ext` for a checker world: on or beyond the padded box's boundary ring. -/
def ExtOf (w : Wld) : ℤ × ℤ → Prop :=
  fun c => ¬ (w.x0 < c.1 ∧ c.1 < w.x1 ∧ w.z0 < c.2 ∧ c.2 < w.z1)

/-- `Id`'s bind is application. The `do` blocks in `floodBy` are pure state threading, and
this is what lets `simp` collapse them to the `forIn` skeleton. -/
theorem id_bind_eq {α β : Type} (x : Id α) (f : α → Id β) : (x >>= f) = f x := rfl

/-- And `Id`'s `pure` is the identity. `id_bind_eq`'s companion: a `do` block with early
`return`s but no loop leaves `pure (some msg)` in front of every exit, and `simp` does not
see through it on its own. -/
theorem id_pure_eq {α : Type} (a : α) : (pure a : Id α) = a := rfl

/-- Push a loop body's `if` inside the `ForInStep.yield`, so the body reaches the
`fun a b => pure (yield (g a b))` shape `forIn_id_foldl` matches. -/
theorem ite_pure_yield {β : Type} (c : Prop) [Decidable c] (A B : β) :
    (if c then (pure (ForInStep.yield A) : Id (ForInStep β)) else pure (ForInStep.yield B))
      = pure (ForInStep.yield (if c then A else B)) := by
  split <;> rfl

/-- A `for` loop in `Id` whose body always yields is a `List.foldl`. -/
theorem forIn_id_foldl {α β : Type} (l : List α) (g : α → β → β) (init : β) :
    (forIn (m := Id) l init (fun a b => pure (ForInStep.yield (g a b))))
      = l.foldl (fun b a => g a b) init := by
  induction l generalizing init with
  | nil => rfl
  | cons a t ih =>
    simp only [List.forIn_cons, pure_bind, List.foldl_cons]
    exact ih _

/-- The seeding pass's accumulator: the queue and the reached set, in the field order the
`do` elaborator gives `floodBy`'s two mutable variables. -/
abbrev SeedSt := MProd (Array Col) (Std.HashSet Col)

/-- One seeding insertion — `floodBy`'s `if !reached.contains (x, z)` guard, pushing the
column onto the queue and into the reached set together. -/
def seedIns (st : SeedSt) (c : Col) : SeedSt :=
  if (!st.snd.contains c) = true then ⟨st.fst.push c, st.snd.insert c⟩ else ⟨st.fst, st.snd⟩

/-- One `x` of the first seeding loop: the two columns `(x, z0)` and `(x, z1)`. -/
def seedRow (w : Wld) (st : SeedSt) (x : ℤ) : SeedSt :=
  seedIns (seedIns st (x, w.z0)) (x, w.z1)

/-- One `z` of the second seeding loop: the two columns `(x0, z)` and `(x1, z)`. -/
def seedCol (w : Wld) (st : SeedSt) (z : ℤ) : SeedSt :=
  seedIns (seedIns st (w.x0, z)) (w.x1, z)

/-- `floodBy`'s seeding pass as a fold. -/
def seedSt (w : Wld) : SeedSt :=
  (Conformance.intRange w.z0 w.z1).foldl (seedCol w)
    ((Conformance.intRange w.x0 w.x1).foldl (seedRow w) ⟨#[], ∅⟩)

/-- `floodBy` is its seeding fold followed by `floodScan`. This is the whole content of
the `do` block: the two nested `for`s carry no control flow beyond the fold. -/
theorem floodBy_eq (w : Wld) (blocked : Col → Bool) :
    Conformance.floodBy w blocked =
      Conformance.floodScan w blocked (Conformance.boxVolume w + 1)
        (seedSt w).snd (seedSt w).fst 0 := by
  unfold Conformance.floodBy seedSt
  simp only [Id.run, id_bind_eq, ite_pure_yield, forIn_id_foldl]
  rfl

/-! ### The seeded ring

`floodBy` seeds by walking the padded box's boundary ring, guarding each insertion on
`!reached.contains`. The pass is characterised by one running invariant (`SeedInv`) plus
one completeness fact (`seedSt_complete`); the fold helpers below are what let both be
one induction over `intRange` rather than four. -/

theorem seedIns_contains (st : SeedSt) (c n : Col) :
    (seedIns st c).snd.contains n = true ↔ st.snd.contains n = true ∨ n = c := by
  unfold seedIns
  cases hc : st.snd.contains c with
  | true =>
    simp only [Bool.not_true, Bool.false_eq_true, if_false]
    refine ⟨Or.inl, ?_⟩
    rintro (h | rfl)
    · exact h
    · exact hc
  | false =>
    simp only [Bool.not_false, if_true, Std.HashSet.contains_insert, Bool.or_eq_true,
      beq_iff_eq]
    refine ⟨?_, ?_⟩
    · rintro (rfl | h)
      · exact Or.inr rfl
      · exact Or.inl h
    · rintro (h | rfl)
      · exact Or.inr h
      · exact Or.inl rfl

theorem seedIns_mono {st : SeedSt} {c n : Col} (h : st.snd.contains n = true) :
    (seedIns st c).snd.contains n = true := (seedIns_contains st c n).mpr (Or.inl h)

theorem seedIns_self (st : SeedSt) (c : Col) : (seedIns st c).snd.contains c = true :=
  (seedIns_contains st c c).mpr (Or.inr rfl)

/-- The checker's box test, in arithmetic. -/
theorem inBox_iff {w : Wld} {c : Col} :
    w.inBox c = true ↔ w.x0 ≤ c.1 ∧ c.1 ≤ w.x1 ∧ w.z0 ≤ c.2 ∧ c.2 ≤ w.z1 := by
  simp only [Conformance.Wld.inBox, Bool.and_eq_true, decide_eq_true_eq, and_assoc]

theorem mem_intRange {a b x : ℤ} : x ∈ Conformance.intRange a b ↔ a ≤ x ∧ x ≤ b := by
  simp [Conformance.intRange]
  constructor
  · rintro ⟨k, hk, rfl⟩
    omega
  · rintro ⟨h1, h2⟩
    exact ⟨(x - a).toNat, by omega, by omega⟩

/-- The seeding pass's running invariant. -/
def SeedInv (w : Wld) (st : SeedSt) : Prop :=
  (∀ m ∈ st.fst.toList, st.snd.contains m = true) ∧
    (∀ n, st.snd.contains n = true → n ∈ st.fst.toList) ∧ st.fst.toList.Nodup ∧
    (∀ n, st.snd.contains n = true → w.inBox n = true ∧ ExtOf w n)

theorem seedIns_inv {w : Wld} {st : SeedSt} {c : Col} (hin : w.inBox c = true)
    (hext : ExtOf w c) (h : SeedInv w st) : SeedInv w (seedIns st c) := by
  obtain ⟨hq, hrq, hnd, hr⟩ := h
  unfold seedIns
  cases hc : st.snd.contains c with
  | true =>
    simp only [Bool.not_true, Bool.false_eq_true, if_false]
    exact ⟨hq, hrq, hnd, hr⟩
  | false =>
    simp only [Bool.not_false, if_true]
    have hnotq : c ∉ st.fst.toList := by
      intro hm
      rw [hq c hm] at hc
      exact absurd hc (by decide)
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro m hm
      rw [Array.toList_push, List.mem_append] at hm
      simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]
      rcases hm with hm | hm
      · exact Or.inr (hq m hm)
      · simp only [List.mem_singleton] at hm
        exact Or.inl hm.symm
    · intro n hn
      simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq] at hn
      rw [Array.toList_push, List.mem_append]
      rcases hn with rfl | hn
      · exact Or.inr (by simp)
      · exact Or.inl (hrq n hn)
    · rw [Array.toList_push]
      refine List.nodup_append.mpr ⟨hnd, List.nodup_singleton c, ?_⟩
      rintro a ha b hb rfl
      simp only [List.mem_singleton] at hb
      exact hnotq (hb ▸ ha)
    · intro n hn
      simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq] at hn
      rcases hn with rfl | hn
      · exact ⟨hin, hext⟩
      · exact hr n hn




theorem foldl_seed_mono {α : Type} (f : SeedSt → α → SeedSt)
    (hf : ∀ st a n, st.snd.contains n = true → (f st a).snd.contains n = true) :
    ∀ (l : List α) (st : SeedSt) {n : Col}, st.snd.contains n = true →
      (l.foldl f st).snd.contains n = true := by
  intro l
  induction l with
  | nil => intro st n h; exact h
  | cons a t ih => intro st n h; exact ih _ (hf _ _ _ h)

theorem foldl_seed_hit {α : Type} (f : SeedSt → α → SeedSt)
    (hf : ∀ st a n, st.snd.contains n = true → (f st a).snd.contains n = true)
    {a : α} {n : Col} (hn : ∀ st, (f st a).snd.contains n = true) :
    ∀ (l : List α), a ∈ l → ∀ st : SeedSt, (l.foldl f st).snd.contains n = true := by
  intro l
  induction l with
  | nil => intro h; simp at h
  | cons b t ih =>
    intro ha st
    rcases List.mem_cons.mp ha with rfl | hmem
    · exact foldl_seed_mono f hf t _ (hn st)
    · exact ih hmem _

theorem foldl_seed_inv {α : Type} (f : SeedSt → α → SeedSt) (w : Wld) :
    ∀ (l : List α), (∀ a ∈ l, ∀ st, SeedInv w st → SeedInv w (f st a)) →
      ∀ st, SeedInv w st → SeedInv w (l.foldl f st) := by
  intro l
  induction l with
  | nil => intro _ st h; exact h
  | cons a t ih =>
    intro hall st h
    exact ih (fun b hb => hall b (List.mem_cons_of_mem a hb)) _ (hall a (by simp) _ h)

theorem seedRow_mono {w : Wld} (st : SeedSt) (x : ℤ) {n : Col}
    (h : st.snd.contains n = true) : (seedRow w st x).snd.contains n = true :=
  seedIns_mono (seedIns_mono h)

theorem seedCol_mono {w : Wld} (st : SeedSt) (z : ℤ) {n : Col}
    (h : st.snd.contains n = true) : (seedCol w st z).snd.contains n = true :=
  seedIns_mono (seedIns_mono h)

theorem seedRow_inv {w : Wld} {x : ℤ} (hx : w.x0 ≤ x) (hx' : x ≤ w.x1) (hz : w.z0 ≤ w.z1)
    {st : SeedSt} (h : SeedInv w st) : SeedInv w (seedRow w st x) := by
  refine seedIns_inv (inBox_iff.mpr ⟨hx, hx', hz, le_refl _⟩) (fun hcon => ?_)
    (seedIns_inv (inBox_iff.mpr ⟨hx, hx', le_refl _, hz⟩) (fun hcon => ?_) h)
  · exact absurd hcon.2.2.2 (lt_irrefl _)
  · exact absurd hcon.2.2.1 (lt_irrefl _)

theorem seedCol_inv {w : Wld} {z : ℤ} (hz : w.z0 ≤ z) (hz' : z ≤ w.z1) (hx : w.x0 ≤ w.x1)
    {st : SeedSt} (h : SeedInv w st) : SeedInv w (seedCol w st z) := by
  refine seedIns_inv (inBox_iff.mpr ⟨hx, le_refl _, hz, hz'⟩) (fun hcon => ?_)
    (seedIns_inv (inBox_iff.mpr ⟨le_refl _, hx, hz, hz'⟩) (fun hcon => ?_) h)
  · exact absurd hcon.2.1 (lt_irrefl _)
  · exact absurd hcon.1 (lt_irrefl _)

theorem seedInv_empty (w : Wld) : SeedInv w (⟨#[], ∅⟩ : SeedSt) := by
  refine ⟨?_, ?_, ?_, ?_⟩ <;> simp

theorem seedSt_inv (w : Wld) (hx : w.x0 ≤ w.x1) (hz : w.z0 ≤ w.z1) : SeedInv w (seedSt w) := by
  refine foldl_seed_inv (seedCol w) w _ (fun z hz' st hst => ?_) _
    (foldl_seed_inv (seedRow w) w _ (fun x hx' st hst => ?_) _ (seedInv_empty w))
  · exact seedCol_inv (mem_intRange.mp hz').1 (mem_intRange.mp hz').2 hx hst
  · exact seedRow_inv (mem_intRange.mp hx').1 (mem_intRange.mp hx').2 hz hst

/-- Every in-box `Ext` column is seeded. In-box plus `ExtOf` says the column sits *on* the
ring — one of its coordinates is at a box edge — and the two seeding loops enumerate
exactly those. No padding hypothesis appears: the seeding never consults `blocked`, so a
ring column is reached whether or not it carries a schematic cell. -/
theorem seedSt_complete (w : Wld) {n : Col}
    (hin : w.inBox n = true) (hext : ExtOf w n) : (seedSt w).snd.contains n = true := by
  obtain ⟨nx, nz⟩ := n
  simp only [Conformance.Wld.inBox, Bool.and_eq_true, decide_eq_true_eq] at hin
  obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := hin
  have hcase : nx = w.x0 ∨ nx = w.x1 ∨ nz = w.z0 ∨ nz = w.z1 := by
    by_contra hcon
    exact hext ⟨by omega, by omega, by omega, by omega⟩
  unfold seedSt
  have hmonoC : ∀ st z m, st.snd.contains m = true → (seedCol w st z).snd.contains m = true :=
    fun st z m h => seedCol_mono st z h
  have hmonoR : ∀ st x m, st.snd.contains m = true → (seedRow w st x).snd.contains m = true :=
    fun st x m h => seedRow_mono st x h
  rcases hcase with h | h | h | h
  · subst h
    exact foldl_seed_hit (seedCol w) hmonoC (a := nz) (n := (w.x0, nz))
      (fun st => seedIns_mono (seedIns_self _ _)) _ (mem_intRange.mpr ⟨h3, h4⟩) _
  · subst h
    exact foldl_seed_hit (seedCol w) hmonoC (a := nz) (n := (w.x1, nz))
      (fun st => seedIns_self _ _) _ (mem_intRange.mpr ⟨h3, h4⟩) _
  · subst h
    refine foldl_seed_mono (seedCol w) hmonoC _ _ ?_
    exact foldl_seed_hit (seedRow w) hmonoR (a := nx) (n := (nx, w.z0))
      (fun st => seedIns_mono (seedIns_self _ _)) _ (mem_intRange.mpr ⟨h1, h2⟩) _
  · subst h
    refine foldl_seed_mono (seedCol w) hmonoC _ _ ?_
    exact foldl_seed_hit (seedRow w) hmonoR (a := nx) (n := (nx, w.z1))
      (fun st => seedIns_self _ _) _ (mem_intRange.mpr ⟨h1, h2⟩) _

/-- The queue's length is bounded by the box, which is `floodBy`'s fuel. A duplicate-free
list of in-box columns injects into the box's `Finset`. -/
theorem length_le_boxVolume {w : Wld} {l : List Col} (hnd : l.Nodup)
    (hbox : ∀ m ∈ l, w.inBox m = true) : l.length ≤ Conformance.boxVolume w := by
  have hsub : l.toFinset ⊆ (Finset.Icc w.x0 w.x1) ×ˢ (Finset.Icc w.z0 w.z1) := by
    intro m hm
    rw [List.mem_toFinset] at hm
    have hb := inBox_iff.mp (hbox m hm)
    simp only [Finset.mem_product, Finset.mem_Icc]
    exact ⟨⟨hb.1, hb.2.1⟩, hb.2.2.1, hb.2.2.2⟩
  have hcard := Finset.card_le_card hsub
  rw [List.toFinset_card_of_nodup hnd, Finset.card_product, Int.card_Icc, Int.card_Icc] at hcard
  have e1 : w.x1 + 1 - w.x0 = w.x1 - w.x0 + 1 := by ring
  have e2 : w.z1 + 1 - w.z0 = w.z1 - w.z0 + 1 := by ring
  rw [e1, e2] at hcard
  exact hcard


/-! ### Absorbing one scanned column's neighbours

`floodAbsorb` is a `foldl` over `dirs`, and the four directions are *not* independent:
each reads the `reached` its predecessor left. So the induction is on the direction list,
and it carries the queue tail explicitly — `absorb_fold_spec`'s `t` is exactly the block
of columns this call appended, which is what the scan needs to know that a newly reached
column is still pending. -/

/-- `floodAbsorb`'s body as a `foldl` step over the direction list. -/
def absorbF (w : Wld) (blocked : Col → Bool) (c : Col)
    (acc : Std.HashSet Col × Array Col) (d : ℤ × ℤ) : Std.HashSet Col × Array Col :=
  if !acc.1.contains (c.1 + d.1, c.2 + d.2) && w.inBox (c.1 + d.1, c.2 + d.2) &&
      !blocked (c.1 + d.1, c.2 + d.2) then
    (acc.1.insert (c.1 + d.1, c.2 + d.2), acc.2.push (c.1 + d.1, c.2 + d.2))
  else acc

theorem floodAbsorb_eq (w : Wld) (blocked : Col → Bool) (c : Col)
    (st : Std.HashSet Col × Array Col) :
    Conformance.floodAbsorb w blocked c st = Conformance.dirs.foldl (absorbF w blocked c) st :=
  rfl

theorem absorb_fold_spec (w : Wld) (blocked : Col → Bool) (c : Col) :
    ∀ (ds : List (ℤ × ℤ)) (R : Std.HashSet Col) (Q : Array Col),
      ∃ t : List Col,
        (ds.foldl (absorbF w blocked c) (R, Q)).2.toList = Q.toList ++ t ∧
        (∀ m, (ds.foldl (absorbF w blocked c) (R, Q)).1.contains m = true ↔
            R.contains m = true ∨ m ∈ t) ∧
        (∀ m ∈ t, w.inBox m = true ∧ blocked m = false ∧
            (∃ d ∈ ds, m = (c.1 + d.1, c.2 + d.2)) ∧ R.contains m = false) ∧
        t.Nodup ∧
        (∀ d ∈ ds, w.inBox (c.1 + d.1, c.2 + d.2) = true →
            blocked (c.1 + d.1, c.2 + d.2) = false →
            (ds.foldl (absorbF w blocked c) (R, Q)).1.contains (c.1 + d.1, c.2 + d.2) = true) := by
  intro ds
  induction ds with
  | nil =>
    intro R Q
    exact ⟨[], by simp, by simp, by simp, by simp, by simp⟩
  | cons d ds ih =>
    intro R Q
    rw [List.foldl_cons]
    by_cases hg : (!R.contains (c.1 + d.1, c.2 + d.2) && w.inBox (c.1 + d.1, c.2 + d.2) &&
        !blocked (c.1 + d.1, c.2 + d.2)) = true
    · have habs : absorbF w blocked c (R, Q) d =
          (R.insert (c.1 + d.1, c.2 + d.2), Q.push (c.1 + d.1, c.2 + d.2)) := if_pos hg
      rw [habs]
      obtain ⟨t1, hq1, hc1, hp1, hnd1, hh1⟩ :=
        ih (R.insert (c.1 + d.1, c.2 + d.2)) (Q.push (c.1 + d.1, c.2 + d.2))
      simp only [Bool.and_eq_true, Bool.not_eq_true'] at hg
      obtain ⟨⟨hgR, hgB⟩, hgb⟩ := hg
      have hins : ∀ m, (R.insert (c.1 + d.1, c.2 + d.2)).contains m = true ↔
          m = (c.1 + d.1, c.2 + d.2) ∨ R.contains m = true := by
        intro m
        simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]
        exact ⟨fun h => h.imp Eq.symm id, fun h => h.imp Eq.symm id⟩
      have hnotmem : (c.1 + d.1, c.2 + d.2) ∉ t1 := by
        intro hm
        have := (hp1 _ hm).2.2.2
        rw [(hins _).mpr (Or.inl rfl)] at this
        exact absurd this (by decide)
      refine ⟨(c.1 + d.1, c.2 + d.2) :: t1, ?_, ?_, ?_, ?_, ?_⟩
      · rw [hq1, Array.toList_push, List.append_assoc, List.cons_append, List.nil_append]
      · intro m
        rw [hc1 m, hins m]
        constructor
        · rintro ((rfl | h) | h)
          · exact Or.inr (by simp)
          · exact Or.inl h
          · exact Or.inr (List.mem_cons_of_mem _ h)
        · rintro (h | h)
          · exact Or.inl (Or.inr h)
          · rcases List.mem_cons.mp h with rfl | h
            · exact Or.inl (Or.inl rfl)
            · exact Or.inr h
      · intro m hm
        rcases List.mem_cons.mp hm with rfl | hm
        · exact ⟨hgB, hgb, ⟨d, by simp, rfl⟩, hgR⟩
        · obtain ⟨p1, p2, ⟨d', hd', p3⟩, p4⟩ := hp1 m hm
          refine ⟨p1, p2, ⟨d', List.mem_cons_of_mem _ hd', p3⟩, ?_⟩
          by_contra hcon
          rw [Bool.not_eq_false] at hcon
          rw [(hins m).mpr (Or.inr hcon)] at p4
          exact absurd p4 (by decide)
      · exact List.nodup_cons.mpr ⟨hnotmem, hnd1⟩
      · intro d' hd' hbox hblk
        rcases List.mem_cons.mp hd' with rfl | hd'
        · exact (hc1 _).mpr (Or.inl ((hins _).mpr (Or.inl rfl)))
        · exact hh1 d' hd' hbox hblk
    · have habs : absorbF w blocked c (R, Q) d = (R, Q) := if_neg hg
      rw [habs]
      obtain ⟨t1, hq1, hc1, hp1, hnd1, hh1⟩ := ih R Q
      refine ⟨t1, hq1, hc1, ?_, hnd1, ?_⟩
      · intro m hm
        obtain ⟨p1, p2, ⟨d', hd', p3⟩, p4⟩ := hp1 m hm
        exact ⟨p1, p2, ⟨d', List.mem_cons_of_mem _ hd', p3⟩, p4⟩
      · intro d' hd' hbox hblk
        rcases List.mem_cons.mp hd' with rfl | hd'
        · have hR : R.contains (c.1 + d'.1, c.2 + d'.2) = true := by
            by_contra hcon
            rw [Bool.not_eq_true] at hcon
            exact hg (by simp [hcon, hbox, hblk])
          exact (hc1 _).mpr (Or.inl hR)
        · exact hh1 d' hd' hbox hblk




theorem floodAbsorb_spec (w : Wld) (blocked : Col → Bool) (c : Col)
    (R : Std.HashSet Col) (Q : Array Col) :
    ∃ t : List Col,
      (Conformance.floodAbsorb w blocked c (R, Q)).2.toList = Q.toList ++ t ∧
      (∀ m, (Conformance.floodAbsorb w blocked c (R, Q)).1.contains m = true ↔
          R.contains m = true ∨ m ∈ t) ∧
      (∀ m ∈ t, w.inBox m = true ∧ blocked m = false ∧ colAdj c m ∧ R.contains m = false) ∧
      t.Nodup ∧
      (∀ n, colAdj c n → w.inBox n = true → blocked n = false →
          (Conformance.floodAbsorb w blocked c (R, Q)).1.contains n = true) := by
  rw [floodAbsorb_eq]
  obtain ⟨t, h1, h2, h3, h4, h5⟩ := absorb_fold_spec w blocked c Conformance.dirs R Q
  refine ⟨t, h1, h2, ?_, h4, ?_⟩
  · intro m hm
    obtain ⟨p1, p2, ⟨d, hd, p3⟩, p4⟩ := h3 m hm
    exact ⟨p1, p2, ⟨d, hd, p3⟩, p4⟩
  · rintro n ⟨d, hd, rfl⟩ hbox hblk
    exact h5 d hd hbox hblk

/-- The absorb step's membership characterisation, standalone: one call adds exactly the
unblocked in-box cardinal neighbours of `c`. -/
theorem floodAbsorb_contains_iff (w : Wld) (blocked : Col → Bool) (c : Col)
    (R : Std.HashSet Col) (Q : Array Col) (n : Col) :
    (Conformance.floodAbsorb w blocked c (R, Q)).1.contains n = true ↔
      R.contains n = true ∨ (colAdj c n ∧ w.inBox n = true ∧ blocked n = false) := by
  obtain ⟨t, -, hc1, hp1, -, hh1⟩ := floodAbsorb_spec w blocked c R Q
  constructor
  · intro h
    rcases (hc1 n).mp h with h1 | h1
    · exact Or.inl h1
    · obtain ⟨p1, p2, p3, -⟩ := hp1 n h1
      exact Or.inr ⟨p3, p1, p2⟩
  · rintro (h | ⟨h1, h2, h3⟩)
    · exact (hc1 n).mpr (Or.inl h)
    · exact hh1 n h1 h2 h3

/-- The scan's three-part invariant, over an abstract blocker, and what it yields at exit.

The invariant is `sound` (everything reached is `FloodReach`), `qsub` (the queue is inside
the reached set — the scan never dequeues, so this is one half of "the queue IS the reached
set"), `nodup`/`inbox` (which bound the queue by the box, hence by the fuel), and `expand`:
every reached column is either still pending — in `queue.drop i` — or already expanded.
At exit `drop i` is empty, so `expand` says the reached set is closed under one unblocked
in-box step, which is exactly what inverts `FloodReach.step`.

`boxVolume w ≤ fuel + i` is the fuel accounting: the sum is constant along the recursion,
so reaching `fuel = 0` forces `i ≥ boxVolume w ≥ queue.size` and the scan really is done. -/
theorem floodScan_spec (w : Wld) (blocked : Col → Bool) {S : Finset Pos} {y : ℤ} {E : Set Pos}
    (hblk : ∀ n : Col, blocked n = true ↔ bandBlocked S y E n) :
    ∀ (fuel : ℕ) (R : Std.HashSet Col) (Q : Array Col) (i : ℕ),
      (∀ n, R.contains n = true → FloodReach (ExtOf w) S y E n) →
      (∀ m ∈ Q.toList, R.contains m = true) →
      Q.toList.Nodup →
      (∀ n, R.contains n = true → w.inBox n = true) →
      (∀ m, R.contains m = true → m ∈ Q.toList.drop i ∨
        ∀ n, colAdj m n → w.inBox n = true → blocked n = false → R.contains n = true) →
      Conformance.boxVolume w ≤ fuel + i →
      (∀ n, R.contains n = true →
          (Conformance.floodScan w blocked fuel R Q i).contains n = true) ∧
      (∀ n, (Conformance.floodScan w blocked fuel R Q i).contains n = true →
          FloodReach (ExtOf w) S y E n) ∧
      (∀ m n, (Conformance.floodScan w blocked fuel R Q i).contains m = true → colAdj m n →
          w.inBox n = true → blocked n = false →
          (Conformance.floodScan w blocked fuel R Q i).contains n = true) := by
  intro fuel
  induction fuel with
  | zero =>
    intro R Q i hsound hqsub hnd hbox hexp hfuel
    have hlen : Q.toList.length ≤ Conformance.boxVolume w :=
      length_le_boxVolume hnd (fun m hm => hbox m (hqsub m hm))
    have hdrop : Q.toList.drop i = [] := List.drop_eq_nil_iff.mpr (by omega)
    refine ⟨fun n h => h, hsound, ?_⟩
    intro m n hm hadj hbox' hblk'
    rcases hexp m hm with h | h
    · rw [hdrop] at h; exact absurd h (by simp)
    · exact h n hadj hbox' hblk'
  | succ fuel ih =>
    intro R Q i hsound hqsub hnd hbox hexp hfuel
    rw [Conformance.floodScan]
    by_cases hlt : i < Q.size
    · rw [dif_pos hlt]
      have hbq : Q[i]'hlt ∈ Q.toList := by
        rw [← Array.getElem_toList hlt]
        exact List.getElem_mem _
      obtain ⟨t, hq1, hc1, hp1, hnd1, hh1⟩ := floodAbsorb_spec w blocked (Q[i]'hlt) R Q
      rcases hab : Conformance.floodAbsorb w blocked (Q[i]'hlt) (R, Q) with ⟨R', Q'⟩
      simp only [hab] at hq1 hc1 hh1
      dsimp only
      have hRR' : ∀ n, R.contains n = true → R'.contains n = true :=
        fun n h => (hc1 n).mpr (Or.inl h)
      have hfree : ∀ n, blocked n = false → ¬ bandBlocked S y E n := by
        intro n h hcon
        rw [← hblk n] at hcon
        rw [hcon] at h
        exact absurd h (by decide)
      have hsound' : ∀ n, R'.contains n = true → FloodReach (ExtOf w) S y E n := by
        intro n hn
        rcases (hc1 n).mp hn with h | h
        · exact hsound n h
        · obtain ⟨-, hb, hadj, -⟩ := hp1 n h
          exact FloodReach.step (hsound _ (hqsub _ hbq)) hadj (hfree n hb)
      have hqsub' : ∀ m ∈ Q'.toList, R'.contains m = true := by
        intro m hm
        rw [hq1, List.mem_append] at hm
        rcases hm with hm | hm
        · exact hRR' m (hqsub m hm)
        · exact (hc1 m).mpr (Or.inr hm)
      have hdisj : ∀ m ∈ Q.toList, m ∉ t := by
        intro m hm hmt
        have := (hp1 m hmt).2.2.2
        rw [hqsub m hm] at this
        exact absurd this (by decide)
      have hnd' : Q'.toList.Nodup := by
        rw [hq1]
        refine List.nodup_append.mpr ⟨hnd, hnd1, ?_⟩
        rintro a ha b hb rfl
        exact hdisj a ha hb
      have hbox' : ∀ n, R'.contains n = true → w.inBox n = true := by
        intro n hn
        rcases (hc1 n).mp hn with h | h
        · exact hbox n h
        · exact (hp1 n h).1
      have hilen : i + 1 ≤ Q.toList.length := by
        rw [Array.length_toList]; omega
      have hdropQ' : Q'.toList.drop (i + 1) = Q.toList.drop (i + 1) ++ t := by
        rw [hq1, List.drop_append_of_le_length hilen]
      have hexp' : ∀ m, R'.contains m = true → m ∈ Q'.toList.drop (i + 1) ∨
          ∀ n, colAdj m n → w.inBox n = true → blocked n = false → R'.contains n = true := by
        intro m hm
        rcases (hc1 m).mp hm with h | h
        · rcases hexp m h with hd | hd
          · rw [List.drop_eq_getElem_cons (by omega : i < Q.toList.length)] at hd
            rcases List.mem_cons.mp hd with hd | hd
            · refine Or.inr ?_
              rw [Array.getElem_toList hlt] at hd
              subst hd
              exact fun n hadj hb hbl => hh1 n hadj hb hbl
            · exact Or.inl (by rw [hdropQ']; exact List.mem_append_left _ hd)
          · exact Or.inr (fun n hadj hb hbl => hRR' n (hd n hadj hb hbl))
        · exact Or.inl (by rw [hdropQ']; exact List.mem_append_right _ h)
      obtain ⟨m1, m2, m3⟩ := ih R' Q' (i + 1) hsound' hqsub' hnd' hbox' hexp' (by omega)
      exact ⟨fun n hn => m1 n (hRR' n hn), m2, m3⟩
    · rw [dif_neg hlt]
      have hdrop : Q.toList.drop i = [] := by
        refine List.drop_eq_nil_iff.mpr ?_
        rw [Array.length_toList]
        omega
      refine ⟨fun n h => h, hsound, ?_⟩
      intro m n hm hadj hbox' hblk'
      rcases hexp m hm with h | h
      · rw [hdrop] at h; exact absurd h (by simp)
      · exact h n hadj hbox' hblk'


/-! ### The two floods

Everything above is stated over an abstract checker-side `blocked : Col → Bool` matched
to a model-side `bandBlocked S y E`, so `flood` and `liveReach` are two instantiations of
one induction. `liveReach`'s blocker is literally `bandBlocked σ.built y ∅` — the built
set in the schematic slot, nothing erased — so it needs no separate machinery. -/

/-- Outside the box is `Ext`. This is why the model's flood may leave the box freely while
the checker's may not, and hence why `hin` is not optional: off the box the two disagree
trivially, and every consumer of `flood_iff` inherits the bound. -/
theorem ext_of_not_inBox {w : Wld} {c : Col} (h : ¬ w.inBox c = true) : ExtOf w c := by
  rw [inBox_iff] at h
  intro hcon
  exact h ⟨le_of_lt hcon.1, le_of_lt hcon.2.1, le_of_lt hcon.2.2.1, le_of_lt hcon.2.2.2⟩

/-- A step from outside the box into it lands on the ring. This is the case of
`FloodReach.step` the checker cannot follow — it never left — and it does not have to:
the landing column is a seed. -/
theorem ext_of_adj_out {w : Wld} {c c' : Col} (hc : ¬ w.inBox c = true) (hadj : colAdj c c')
    (hc' : w.inBox c' = true) : ExtOf w c' := by
  rw [inBox_iff] at hc hc'
  obtain ⟨d, hd, rfl⟩ := hadj
  intro hcon
  simp only [Builder.dirs, List.mem_cons, List.not_mem_nil, or_false] at hd
  refine hc ?_
  rcases hd with rfl | rfl | rfl | rfl <;> dsimp only at hcon hc' ⊢ <;> omega

/-- The flood row's theorem: inside the box, the checker's BFS is the model's
`FloodReach`. Soundness is the scan invariant read off at exit; completeness is an
induction on the `FloodReach` derivation, whose two cases are the seeding pass
(`seedSt_complete`, for `ext` and for re-entry from outside) and the scan's closure. -/
theorem floodBy_iff {w : Wld} {blocked : Col → Bool} {S : Finset Pos} {y : ℤ} {E : Set Pos}
    (hblk : ∀ n : Col, blocked n = true ↔ bandBlocked S y E n)
    {c : Col} (hin : w.inBox c = true) :
    (Conformance.floodBy w blocked).contains c = true ↔ FloodReach (ExtOf w) S y E c := by
  have hb := inBox_iff.mp hin
  obtain ⟨hqs, hrqs, hnds, hrs⟩ := seedSt_inv w (le_trans hb.1 hb.2.1)
    (le_trans hb.2.2.1 hb.2.2.2)
  rw [floodBy_eq]
  obtain ⟨hmono, hsound, hclosed⟩ :=
    floodScan_spec w blocked hblk (Conformance.boxVolume w + 1) (seedSt w).snd (seedSt w).fst 0
      (fun n hn => FloodReach.ext (hrs n hn).2) hqs hnds (fun n hn => (hrs n hn).1)
      (fun m hm => Or.inl (by rw [List.drop_zero]; exact hrqs m hm)) (by omega)
  refine ⟨fun h => hsound c h, ?_⟩
  have key : ∀ c' : Col, FloodReach (ExtOf w) S y E c' → w.inBox c' = true →
      (Conformance.floodScan w blocked (Conformance.boxVolume w + 1) (seedSt w).snd
        (seedSt w).fst 0).contains c' = true := by
    intro c' h
    induction h with
    | ext hc => exact fun hin' => hmono _ (seedSt_complete w hin' hc)
    | @step a b hprev hadj hfree ihp =>
      intro hin'
      by_cases hain : w.inBox a = true
      · have hbl : blocked b = false := by
          by_contra hcon
          rw [Bool.not_eq_false] at hcon
          exact hfree ((hblk b).mp hcon)
        exact hclosed a b (ihp hain) hadj hin' hbl
      · exact hmono _ (seedSt_complete w hin' (ext_of_adj_out hain hadj hin'))
  exact fun h => key c h hin

/-- The static band flood (`Conformance.flood`) against `FloodReach` at the schematic
blocker. -/
theorem flood_iff {w : Wld} {erased : Std.HashSet C3} {schematic : Finset Pos} {E : Set Pos}
    {y : ℤ} (c : Col)
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hE : ∀ q : C3, erased.contains q = true ↔ toPos q ∈ E)
    (hin : w.inBox c = true) :
    (Conformance.flood w y erased).contains c = true ↔ FloodReach (ExtOf w) schematic y E c :=
  floodBy_iff (fun n => bandBlocked_iff n hschem hE) hin

/-- `liveReach`'s blocker is `bandBlocked` with the built set in the schematic slot and
nothing erased. -/
theorem liveBlocked_iff {built : Std.HashSet C3} {B : Finset Pos} {y : ℤ} (c : Col)
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B) :
    ([y, y + 1].any fun yy => built.contains (⟨c.1, yy, c.2⟩ : C3)) = true ↔
      bandBlocked B y ∅ c := by
  simp only [List.any_cons, List.any_nil, Bool.or_false, Bool.or_eq_true, hbuilt, bandBlocked,
    colPos, Set.mem_empty_iff_false, not_false_eq_true, and_true]
  rfl

/-- The live walk (`Conformance.liveReach`) against `FloodReach` over the built set. Note
what this is *not*: `Rules.lean`'s `Escape` additionally demands `openCol` at the seed and
`0 ≤ y` at every column, neither of which the checker's ring seeding imposes. The gap is a
checker relaxation, not a difference in the flood, and closing it is a separate lemma. -/
theorem liveReach_iff {w : Wld} {built : Std.HashSet C3} {B : Finset Pos} {y : ℤ} (c : Col)
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B)
    (hin : w.inBox c = true) :
    (Conformance.liveReach w built y).contains c = true ↔ FloodReach (ExtOf w) B y ∅ c :=
  floodBy_iff (fun n => liveBlocked_iff n hbuilt) hin

/-- The live walk is a *relaxation* of the model's corridor, not a rendering of it: every
`Escape` column is a `FloodReach` column of the built set at the same feet height. -/
theorem floodReach_of_escape {Ext : ℤ × ℤ → Prop} {σ : State} {y : ℤ} {c : ℤ × ℤ}
    (h : Escape Ext σ y c) : FloodReach Ext σ.built y ∅ c := by
  induction h with
  | ext hc _ => exact FloodReach.ext hc
  | step _ hadj hopen ih =>
    refine FloodReach.step ih hadj ?_
    rintro (⟨h1, -⟩ | ⟨h1, -⟩)
    · exact hopen.2.1 h1
    · exact hopen.2.2 h1

/-- So `liveReach` over-approximates `Escape` in the box. The converse — what a consumer
of `Data.enterable` actually needs — fails by exactly the two clauses `Escape` carries and
the flood does not: `openCol` at the *seed* (the flood admits a ring column whatever sits
in it), and `openCol`'s `0 ≤ y` at every column (the checker's blocker never looks at `y`,
and `Data.enterable`'s wake arm floods at `b.y - 1`, which is `-1` for a ground-level
block). The first is discharged by `mkWld`'s padding — with `σ.built ⊆ schematic` and the
bounds padded by 2, no ring column is ever built — and the second is a side condition the
checker does not impose. Both are separate lemmas, not part of the flood. -/
theorem liveReach_of_escape {w : Wld} {built : Std.HashSet C3} {σ : State} {y : ℤ} (c : Col)
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hin : w.inBox c = true) (h : Escape (ExtOf w) σ y c) :
    (Conformance.liveReach w built y).contains c = true :=
  (liveReach_iff c hbuilt hin).mpr (floodReach_of_escape h)

/-! ### The corridor gap, closed

Round 3 left `liveReach` proved a *relaxation* of `Escape`, separated by exactly two
clauses: `openCol`'s `0 ≤ y`, and `openCol` at the seed. Both are now discharged. The
first is a hypothesis the caller supplies — `Data.enterable`'s wake arm now carries it,
which is what makes the checker's only sub-ground flood impossible. The second is the
padding fact: with `σ.built ⊆ schematic` and the box padded by 2, no exterior column
holds a built cell at any height, so every `Ext` seed is open for free. -/

/-- Under padding, an exterior column carries no built cell at any height: `mkWld`'s box
is padded past the schematic's bounds, and nothing outside the schematic is ever built. -/
theorem ext_not_built {w : Wld} {schematic : Finset Pos} {σ : State}
    (hpad : ∀ p ∈ schematic, w.x0 + 2 ≤ p.x ∧ p.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ p.z ∧ p.z ≤ w.z1 - 2)
    (hbs : ∀ p ∈ σ.built, p ∈ schematic) {e : ℤ × ℤ} (he : ExtOf w e) (h : ℤ) :
    colPos e h ∉ σ.built := by
  intro hmem
  obtain ⟨h1, h2, h3, h4⟩ := hpad _ (hbs _ hmem)
  dsimp only at h1 h2 h3 h4
  exact he ⟨by omega, by omega, by omega, by omega⟩

/-- The converse of `floodReach_of_escape`: above ground and with the exterior open, the
built-set flood IS the model's corridor. Every stepped-to column is unblocked, which is
`openCol` minus the ground clause; the seed is open by hypothesis. -/
theorem escape_of_floodReach {w : Wld} {σ : State} {y : ℤ} {c : Col} (hy : 0 ≤ y)
    (hext : ∀ e : ℤ × ℤ, ExtOf w e → colPos e y ∉ σ.built ∧ colPos e (y + 1) ∉ σ.built)
    (h : FloodReach (ExtOf w) σ.built y ∅ c) : Escape (ExtOf w) σ y c := by
  induction h with
  | ext hc => exact Escape.ext hc ⟨hy, (hext _ hc).1, (hext _ hc).2⟩
  | @step a b hprev hadj hfree ih =>
    exact Escape.step ih hadj ⟨hy, fun hb => hfree (Or.inl ⟨hb, by simp⟩),
      fun hb => hfree (Or.inr ⟨hb, by simp⟩)⟩

/-- So in the box, above ground, with the exterior open, `liveReach` is exactly `Escape`.
The checker's live walk is no longer a relaxation — it is the model's corridor. -/
theorem liveReach_iff_escape {w : Wld} {built : Std.HashSet C3} {σ : State} {y : ℤ}
    (c : Col) (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hin : w.inBox c = true) (hy : 0 ≤ y)
    (hext : ∀ e : ℤ × ℤ, ExtOf w e → colPos e y ∉ σ.built ∧ colPos e (y + 1) ∉ σ.built) :
    (Conformance.liveReach w built y).contains c = true ↔ Escape (ExtOf w) σ y c :=
  ⟨fun h => escape_of_floodReach hy hext ((liveReach_iff c hbuilt hin).mp h),
    fun h => liveReach_of_escape c hbuilt hin h⟩

/-! ## The charge cluster: first contact

`Touched` and `LeaveTouched` are the atoms both faces of the band are built from —
`bandRound`'s per-round filter and `leaveRankOf`'s search test are literally these two
tests at a given erasure. Both are proved here against the flood row.

This is where `mkWld`'s two-cell padding finally earns its keep. `flood_iff` is in-box
only, and the column these tests query is a *neighbour* of a schematic column; it is in
the box precisely because the box was padded past the schematic's bounds. The round-3
finding stands — padding is not a premise of the flood — but it is a premise here. -/

/-- Cardinal adjacency of columns is symmetric. The checker looks outward from a slice
cell to a flooded neighbour; the model looks inward from the flood to the cell. -/
theorem colAdj_symm {c c' : Col} (h : colAdj c c') : colAdj c' c := by
  obtain ⟨d, hd, rfl⟩ := h
  simp only [Builder.dirs, List.mem_cons, List.not_mem_nil, or_false] at hd
  rcases hd with rfl | rfl | rfl | rfl
  · exact ⟨(-1, 0), by simp [Builder.dirs], by simp⟩
  · exact ⟨(1, 0), by simp [Builder.dirs], by simp⟩
  · exact ⟨(0, -1), by simp [Builder.dirs], by simp⟩
  · exact ⟨(0, 1), by simp [Builder.dirs], by simp⟩

/-- `mkWld` pads the schematic's xz-bounds by 2, so a cardinal neighbour of a schematic
column is still in the box — which is what lets `flood_iff` be applied to it. -/
theorem inBox_nbr {w : Wld} {schematic : Finset Pos} {q : Pos} {d : ℤ × ℤ}
    (hpad : ∀ p ∈ schematic, w.x0 + 2 ≤ p.x ∧ p.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ p.z ∧ p.z ≤ w.z1 - 2)
    (hq : q ∈ schematic) (hd : d ∈ Builder.dirs) :
    w.inBox (q.x + d.1, q.z + d.2) = true := by
  obtain ⟨h1, h2, h3, h4⟩ := hpad q hq
  obtain ⟨b1, b2, b3, b4⟩ := dirs_bound hd
  refine inBox_iff.mpr ⟨?_, ?_, ?_, ?_⟩ <;> dsimp only <;> omega

/-- The shared body of `Touched` and `LeaveTouched`: a flooded column cardinally
adjacent to a column of `T`, with an arbitrary side condition on the cell. -/
theorem contact_iff {w : Wld} {erased : Std.HashSet C3} {schematic : Finset Pos}
    {E : Set Pos} {y : ℤ} {S : Array C3} {T : Finset Pos} {row : C3 → Bool}
    {Row : Pos → Prop} (hrow : ∀ q : C3, row q = true ↔ Row (toPos q))
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hE : ∀ q : C3, erased.contains q = true ↔ toPos q ∈ E)
    (hpad : ∀ p ∈ schematic, w.x0 + 2 ≤ p.x ∧ p.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ p.z ∧ p.z ≤ w.z1 - 2)
    (hslice : ∀ c : C3, c ∈ S ↔ toPos c ∈ T) (hsub : ∀ q ∈ T, q ∈ schematic) :
    (S.any fun q => row q &&
        Conformance.dirs.any fun d =>
          (Conformance.flood w y erased).contains (q.x + d.1, q.z + d.2)) = true ↔
      ∃ c c', FloodReach (ExtOf w) schematic y E c ∧ colAdj c c' ∧
        ∃ q ∈ T, q.col = c' ∧ Row q := by
  simp only [Array.any_eq_true', Bool.and_eq_true, List.any_eq_true]
  constructor
  · rintro ⟨q, hq, hr, d, hd, hcon⟩
    have hqT : toPos q ∈ T := (hslice q).mp hq
    have hin := inBox_nbr hpad (hsub _ hqT) hd
    refine ⟨(q.x + d.1, q.z + d.2), (q.x, q.z), (flood_iff _ hschem hE hin).mp hcon, ?_,
      toPos q, hqT, rfl, (hrow q).mp hr⟩
    exact colAdj_symm ⟨d, hd, rfl⟩
  · rintro ⟨c, c', hreach, hadj, q, hqT, rfl, hr⟩
    obtain ⟨d, hd, hc⟩ := colAdj_symm hadj
    have hin : w.inBox (q.x + d.1, q.z + d.2) = true := inBox_nbr hpad (hsub _ hqT) hd
    refine ⟨ofPos q, (hslice (ofPos q)).mpr (by simpa using hqT), (hrow (ofPos q)).mpr
      (by simpa using hr), d, hd, ?_⟩
    exact (flood_iff _ hschem hE hin).mpr (hc ▸ hreach)

/-- `bandRound`'s per-round test against `Touched` (`Strategy.lean`'s first-contact
predicate for a band slice): the flood laps a column of the slice in one of the band's
two rows. -/
theorem touched_iff {w : Wld} {erased : Std.HashSet C3} {schematic : Finset Pos}
    {E : Set Pos} {y : ℤ} {S : Array C3} {T : Finset Pos}
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hE : ∀ q : C3, erased.contains q = true ↔ toPos q ∈ E)
    (hpad : ∀ p ∈ schematic, w.x0 + 2 ≤ p.x ∧ p.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ p.z ∧ p.z ≤ w.z1 - 2)
    (hslice : ∀ c : C3, c ∈ S ↔ toPos c ∈ T) (hsub : ∀ q ∈ T, q ∈ schematic) :
    (S.any fun q => (q.y == y || q.y == y + 1) &&
        Conformance.dirs.any fun d =>
          (Conformance.flood w y erased).contains (q.x + d.1, q.z + d.2)) = true ↔
      Touched (ExtOf w) schematic y E T :=
  contact_iff (Row := fun q => q.y = y ∨ q.y = y + 1)
    (fun q => by simp only [Bool.or_eq_true, beq_iff_eq]; rfl)
    hschem hE hpad hslice hsub

/-- `leaveRankOf`'s search test against `LeaveTouched` (`Strategy.lean`'s escape-plane
contact): the same first contact with the row constraint dropped — the slice sits one
below the band's rows and never blocks the walk. -/
theorem leaveTouched_iff {w : Wld} {erased : Std.HashSet C3} {schematic : Finset Pos}
    {E : Set Pos} {y : ℤ} {S : Array C3} {T : Finset Pos}
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hE : ∀ q : C3, erased.contains q = true ↔ toPos q ∈ E)
    (hpad : ∀ p ∈ schematic, w.x0 + 2 ≤ p.x ∧ p.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ p.z ∧ p.z ≤ w.z1 - 2)
    (hslice : ∀ c : C3, c ∈ S ↔ toPos c ∈ T) (hsub : ∀ q ∈ T, q ∈ schematic) :
    (S.any fun q =>
        Conformance.dirs.any fun d =>
          (Conformance.flood w y erased).contains (q.x + d.1, q.z + d.2)) = true ↔
      LeaveTouched (ExtOf w) schematic y E T := by
  have h := contact_iff (y := y) (Row := fun _ => True) (row := fun _ => true)
    (fun q => by simp) hschem hE hpad hslice hsub
  simpa [LeaveTouched] using h

/-! ### The escape-plane rank search

`leaveRankOf` is a bounded upward scan with an early `return`: the first erasure round
whose flood laps the slice's footprint. `HasLeaveRank` is "least such round". They agree
once the checker's `eras` array is known to render the model's `erasedUpTo` — which is
the band's other face, taken as a hypothesis here exactly as `hslice` is, and discharged
by the `mkBand` correspondence (see the scouting note below).

`hEras` bundles two facts: per-index agreement, and *saturation* — the array clamps at
its last entry, so the hypothesis forces the model's erasure to be constant from there
on. Saturation is what makes the bounded scan complete. -/

/-- A `for` loop over a list with an early `return` finds the first passing element. -/
theorem forIn_id_early {α : Type} (test : α → Bool) :
    ∀ (l : List α),
      (forIn (m := Id) l (⟨none, PUnit.unit⟩ : MProd (Option (Option α)) PUnit)
        (fun d _ => if test d = true
          then (pure (ForInStep.done ⟨some (some d), PUnit.unit⟩) : Id _)
          else pure (ForInStep.yield ⟨none, PUnit.unit⟩))).fst
      = (l.find? test).map some := by
  intro l
  induction l with
  | nil => rfl
  | cons a t ih =>
    simp only [List.forIn_cons, List.find?_cons]
    cases hb : test a with
    | true => rfl
    | false => exact ih

/-- The first index of `List.range n` passing `P`, spelled as "least, and in range". -/
theorem find?_range_eq_some {P : ℕ → Bool} : ∀ {n d : ℕ},
    (List.range n).find? P = some d ↔ d < n ∧ P d = true ∧ ∀ k < d, P k = false := by
  intro n
  induction n with
  | zero => intro d; simp
  | succ n ih =>
    intro d
    rw [List.range_succ, List.find?_append]
    cases hf : (List.range n).find? P with
    | some e =>
      obtain ⟨he1, he2, he3⟩ := ih.mp hf
      change some e = some d ↔ _
      constructor
      · intro hh
        obtain rfl : e = d := Option.some.inj hh
        exact ⟨by omega, he2, he3⟩
      · rintro ⟨-, hd2, hd3⟩
        obtain rfl : e = d := by
          rcases lt_trichotomy d e with hlt | heq | hgt
          · rw [he3 d hlt] at hd2; exact absurd hd2 (by simp)
          · exact heq.symm
          · rw [hd3 e hgt] at he2; exact absurd he2 (by simp)
        rfl
    | none =>
      have hn : ∀ k < n, P k = false := by
        intro k hk
        have hx := List.find?_eq_none.mp hf k (List.mem_range.mpr hk)
        simpa using hx
      change List.find? P [n] = some d ↔ _
      rw [List.find?_cons, List.find?_nil]
      by_cases hpn : P n = true
      · simp only [hpn]
        constructor
        · intro hh
          obtain rfl : n = d := Option.some.inj hh
          exact ⟨by omega, hpn, hn⟩
        · rintro ⟨hd1, hd2, -⟩
          obtain rfl : d = n := by
            by_contra hne
            rw [hn d (by omega)] at hd2
            exact absurd hd2 (by simp)
          rfl
      · have hpn' : P n = false := by simpa using hpn
        simp only [hpn', reduceCtorEq, false_iff, not_and]
        intro hd1 hd2
        exfalso
        rcases Nat.lt_or_ge d n with hlt | hge
        · rw [hn d hlt] at hd2
          exact absurd hd2 (by simp)
        · rw [show d = n by omega, hpn'] at hd2
          exact absurd hd2 (by simp)

/-- `leaveRankOf` is the first-hit search over the erasure rounds. -/
theorem leaveRankOf_eq (w : Wld) (b : Conformance.Band) (y : ℤ) (i : ℕ) :
    Conformance.leaveRankOf w b y i =
      (List.range (b.eras.size + 1)).find? (fun d =>
        (w.slices[i]!).any fun q => Conformance.dirs.any fun dd =>
          (Conformance.flood w y (b.eras[min d (b.eras.size - 1)]!)).contains
            (q.x + dd.1, q.z + dd.2)) := by
  unfold Conformance.leaveRankOf
  simp only [Id.run, id_bind_eq, forIn_id_early]
  cases (List.range (b.eras.size + 1)).find? (fun d =>
    (w.slices[i]!).any fun q => Conformance.dirs.any fun dd =>
      (Conformance.flood w y (b.eras[min d (b.eras.size - 1)]!)).contains
        (q.x + dd.1, q.z + dd.2)) <;> rfl

/-- Saturation: `eras` clamps at its last entry, so `hEras` forces the model's erasure to
be constant from `eras.size - 1` on. This is what makes the bounded scan complete. -/
theorem erasedUpTo_sat {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {y : ℤ} {b : Conformance.Band}
    (hEras : ∀ k : ℕ, ∀ q : C3, (b.eras[min k (b.eras.size - 1)]!).contains q = true ↔
      toPos q ∈ erasedUpTo (ExtOf w) schematic slices y k)
    {k : ℕ} (hk : b.eras.size - 1 ≤ k) :
    erasedUpTo (ExtOf w) schematic slices y k
      = erasedUpTo (ExtOf w) schematic slices y (b.eras.size - 1) := by
  ext p
  have h1 := hEras k (ofPos p)
  have h2 := hEras (b.eras.size - 1) (ofPos p)
  rw [min_eq_right hk] at h1
  rw [min_self] at h2
  rw [toPos_ofPos] at h1 h2
  rw [← h1, ← h2]

/-- `leaveRankOf` against `Strategy.lean`'s `HasLeaveRank`: the checker's first-hit scan
is the model's least first-contact round. -/
theorem leaveRankOf_iff {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {y : ℤ} {b : Conformance.Band} {i : ℕ} {T : Finset Pos} {d : ℕ}
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hEras : ∀ k : ℕ, ∀ q : C3, (b.eras[min k (b.eras.size - 1)]!).contains q = true ↔
      toPos q ∈ erasedUpTo (ExtOf w) schematic slices y k)
    (hpad : ∀ p ∈ schematic, w.x0 + 2 ≤ p.x ∧ p.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ p.z ∧ p.z ≤ w.z1 - 2)
    (hslice : ∀ c : C3, c ∈ w.slices[i]! ↔ toPos c ∈ T) (hsub : ∀ q ∈ T, q ∈ schematic) :
    Conformance.leaveRankOf w b y i = some d ↔
      HasLeaveRank (ExtOf w) schematic slices y T d := by
  have hstep : ∀ k : ℕ,
      ((w.slices[i]!).any fun q => Conformance.dirs.any fun dd =>
          (Conformance.flood w y (b.eras[min k (b.eras.size - 1)]!)).contains
            (q.x + dd.1, q.z + dd.2)) = true ↔
        LeaveTouched (ExtOf w) schematic y
          (erasedUpTo (ExtOf w) schematic slices y k) T :=
    fun k => leaveTouched_iff hschem (hEras k) hpad hslice hsub
  rw [leaveRankOf_eq, find?_range_eq_some]
  constructor
  · rintro ⟨-, h2, h3⟩
    refine ⟨(hstep d).mp h2, fun k hk hcon => ?_⟩
    exact absurd ((hstep k).mpr hcon) (by rw [h3 k hk]; simp)
  · rintro ⟨h1, h2⟩
    have hbound : d < b.eras.size + 1 := by
      by_contra hcon
      have hge : b.eras.size - 1 ≤ d := by omega
      exact h2 (b.eras.size - 1) (by omega)
        (erasedUpTo_sat hEras hge ▸ h1)
    exact ⟨hbound, (hstep d).mpr h1, fun k hk => by
      by_contra hcon
      exact h2 k hk ((hstep k).mp (by simpa using hcon))⟩

/-- And the `none` case: no round ever laps the footprint. -/
theorem leaveRankOf_none_iff {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {y : ℤ} {b : Conformance.Band} {i : ℕ} {T : Finset Pos}
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hEras : ∀ k : ℕ, ∀ q : C3, (b.eras[min k (b.eras.size - 1)]!).contains q = true ↔
      toPos q ∈ erasedUpTo (ExtOf w) schematic slices y k)
    (hpad : ∀ p ∈ schematic, w.x0 + 2 ≤ p.x ∧ p.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ p.z ∧ p.z ≤ w.z1 - 2)
    (hslice : ∀ c : C3, c ∈ w.slices[i]! ↔ toPos c ∈ T) (hsub : ∀ q ∈ T, q ∈ schematic) :
    Conformance.leaveRankOf w b y i = none ↔
      ∀ k : ℕ, ¬ LeaveTouched (ExtOf w) schematic y
        (erasedUpTo (ExtOf w) schematic slices y k) T := by
  have hstep : ∀ k : ℕ,
      ((w.slices[i]!).any fun q => Conformance.dirs.any fun dd =>
          (Conformance.flood w y (b.eras[min k (b.eras.size - 1)]!)).contains
            (q.x + dd.1, q.z + dd.2)) = true ↔
        LeaveTouched (ExtOf w) schematic y
          (erasedUpTo (ExtOf w) schematic slices y k) T :=
    fun k => leaveTouched_iff hschem (hEras k) hpad hslice hsub
  rw [leaveRankOf_eq, List.find?_eq_none]
  constructor
  · intro h k hcon
    rcases Nat.lt_or_ge k (b.eras.size + 1) with hk | hk
    · exact h k (List.mem_range.mpr hk) ((hstep k).mpr hcon)
    · refine h (b.eras.size - 1) (List.mem_range.mpr (by omega)) ((hstep _).mpr ?_)
      exact erasedUpTo_sat hEras (by omega : b.eras.size - 1 ≤ k) ▸ hcon
  · intro h k _
    exact fun hcon => h k ((hstep k).mp hcon)

/-! ### Towards the erasure face

The pieces of `eras_iff` that stand alone: the checker's per-round candidate filter
against `Touched`, the level argument that keeps non-candidates out of the model's
union, and the two accumulator characterisations the round's step needs. -/

/-- The band's candidates, spelled out. -/
theorem mem_bandCand_iff {w : Wld} {y : ℤ} {i : ℕ} :
    i ∈ Conformance.bandCand w y ↔
      i < w.slices.size ∧ (w.lvl[i]! = y ∨ w.lvl[i]! = y + 1) := by
  simp [Conformance.bandCand, List.mem_filter, List.mem_range]

/-- `bandRound` stamps exactly the unstamped candidates the model's `Touched` picks out at
the same erasure. This is the bridge between one checker round and one `erasedUpTo` step. -/
theorem mem_bandRound_iff {w : Wld} {erased : Std.HashSet C3} {schematic : Finset Pos}
    {E : Set Pos} {y : ℤ} {Tof : ℕ → Finset Pos} {cand : List ℕ}
    {peel : Std.HashMap ℕ ℕ} (i : ℕ)
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hE : ∀ q : C3, erased.contains q = true ↔ toPos q ∈ E)
    (hpad : ∀ p ∈ schematic, w.x0 + 2 ≤ p.x ∧ p.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ p.z ∧ p.z ≤ w.z1 - 2)
    (hTof : ∀ j, ∀ c : C3, c ∈ w.slices[j]! ↔ toPos c ∈ Tof j)
    (hsubT : ∀ j, ∀ q ∈ Tof j, q ∈ schematic) :
    i ∈ Conformance.bandRound w y cand peel erased ↔
      i ∈ cand ∧ peel.contains i = false ∧
        Touched (ExtOf w) schematic y E (Tof i) := by
  simp only [Conformance.bandRound, List.mem_filter, Bool.and_eq_true, Bool.not_eq_true']
  constructor
  · rintro ⟨hc, hnp, ht⟩
    exact ⟨hc, hnp, (touched_iff hschem hE hpad (hTof i) (hsubT i)).mp ht⟩
  · rintro ⟨hc, hnp, ht⟩
    exact ⟨hc, hnp, (touched_iff hschem hE hpad (hTof i) (hsubT i)).mpr ht⟩

/-- A slice off the band's two rows is never `Touched`. This is the whole content of the
checker restricting its rounds to `bandCand` while the model's `erasedUpTo` unions over
every slice — and it is what `hlvl` (slices are single-level) is for. -/
theorem not_touched_of_level {w : Wld} {schematic : Finset Pos} {E : Set Pos} {y : ℤ}
    {Tof : ℕ → Finset Pos} {j : ℕ} (hlvl : ∀ q ∈ Tof j, q.y = w.lvl[j]!)
    (hoff : ¬ (w.lvl[j]! = y ∨ w.lvl[j]! = y + 1)) :
    ¬ Touched (ExtOf w) schematic y E (Tof j) := by
  rintro ⟨c, c', -, -, q, hq, -, hrow⟩
  rw [hlvl q hq] at hrow
  exact hoff hrow

/-- The peel map after one round: the old domain plus this round's stamps. -/
theorem foldl_peel_contains (l : List ℕ) (m : Std.HashMap ℕ ℕ) (p i : ℕ) :
    (l.foldl (fun m i => m.insert i p) m).contains i = true ↔ m.contains i = true ∨ i ∈ l := by
  induction l generalizing m with
  | nil => simp
  | cons a t ih =>
    simp only [List.foldl_cons, ih, Std.HashMap.contains_insert, Bool.or_eq_true, beq_iff_eq,
      List.mem_cons]
    constructor
    · rintro ((rfl | h) | h)
      · exact Or.inr (Or.inl rfl)
      · exact Or.inl h
      · exact Or.inr (Or.inr h)
    · rintro (h | rfl | h)
      · exact Or.inl (Or.inr h)
      · exact Or.inl (Or.inl rfl)
      · exact Or.inr h

/-- Inserting a list of cells. -/
theorem foldl_cellsL_contains (l : List C3) (s : Std.HashSet C3) (q : C3) :
    (l.foldl (fun s q => s.insert q) s).contains q = true ↔ s.contains q = true ∨ q ∈ l := by
  induction l generalizing s with
  | nil => simp
  | cons b t ih =>
    simp only [List.foldl_cons, ih, Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq,
      List.mem_cons]
    constructor
    · rintro ((rfl | h) | h)
      · exact Or.inr (Or.inl rfl)
      · exact Or.inl h
      · exact Or.inr (Or.inr h)
    · rintro (h | rfl | h)
      · exact Or.inl (Or.inr h)
      · exact Or.inl (Or.inl rfl)
      · exact Or.inr h

/-- Inserting a whole slice's cells. -/
theorem foldl_cells_contains (a : Array C3) (s : Std.HashSet C3) (q : C3) :
    (a.foldl (fun s q => s.insert q) s).contains q = true ↔ s.contains q = true ∨ q ∈ a := by
  rw [← Array.foldl_toList, foldl_cellsL_contains, Array.mem_toList_iff]

/-- The erasure after one round: the old erasure plus every cell of every slice stamped
this round. -/
theorem foldl_eras_contains (w : Wld) (l : List ℕ) (s : Std.HashSet C3) (q : C3) :
    ((l.foldl (fun s i => (w.slices[i]!).foldl (fun s q => s.insert q) s) s).contains q = true)
      ↔ s.contains q = true ∨ ∃ i ∈ l, q ∈ w.slices[i]! := by
  induction l generalizing s with
  | nil => simp
  | cons a t ih =>
    simp only [List.foldl_cons, ih, foldl_cells_contains, List.mem_cons]
    constructor
    · rintro ((h | h) | ⟨i, hi, hq⟩)
      · exact Or.inl h
      · exact Or.inr ⟨a, Or.inl rfl, h⟩
      · exact Or.inr ⟨i, Or.inr hi, hq⟩
    · rintro (h | ⟨i, (rfl | hi), hq⟩)
      · exact Or.inl (Or.inl h)
      · exact Or.inl (Or.inr hq)
      · exact Or.inr ⟨i, hi, hq⟩

/-- **One erasure round.** The model's `erasedUpTo` step and the checker's `bandRound`
add the same cells: the model unions the cells of every slice `Touched` at the current
erasure, the checker unions the cells of the *unstamped candidates* it stamps, and the
difference is absorbed on both sides — a slice off the band's rows is never `Touched`
(`not_touched_of_level`), and an already-stamped one is already erased (`hstamped`).

This is the mathematical content of the band's erasure face; what remains for `eras_iff`
is the bookkeeping induction that carries `hE` and `hstamped` from round to round. -/
theorem erasedUpTo_step {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} {p : ℕ} {peel : Std.HashMap ℕ ℕ} {E : Std.HashSet C3}
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hpad : ∀ q ∈ schematic, w.x0 + 2 ≤ q.x ∧ q.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ q.z ∧ q.z ≤ w.z1 - 2)
    (hTof : ∀ j, ∀ c : C3, c ∈ w.slices[j]! ↔ toPos c ∈ Tof j)
    (hsubT : ∀ j, ∀ q ∈ Tof j, q ∈ schematic)
    (hslices : slices = (List.range w.slices.size).map Tof)
    (hlvl : ∀ j, ∀ q ∈ Tof j, q.y = w.lvl[j]!)
    (hE : ∀ q : C3, E.contains q = true ↔
      toPos q ∈ erasedUpTo (ExtOf w) schematic slices y p)
    (hstamped : ∀ i, peel.contains i = true →
      ∀ q ∈ Tof i, q ∈ erasedUpTo (ExtOf w) schematic slices y p) :
    erasedUpTo (ExtOf w) schematic slices y (p + 1)
      = erasedUpTo (ExtOf w) schematic slices y p ∪
        {q | ∃ i ∈ Conformance.bandRound w y (Conformance.bandCand w y) peel E,
          q ∈ Tof i} := by
  ext q
  simp only [erasedUpTo, Set.mem_union, Set.mem_setOf_eq]
  constructor
  · rintro (h | ⟨S, hS, htch, hqS⟩)
    · exact Or.inl h
    · rw [hslices, List.mem_map] at hS
      obtain ⟨j, hj, rfl⟩ := hS
      rw [List.mem_range] at hj
      by_cases hpj : peel.contains j = true
      · exact Or.inl (hstamped j hpj q hqS)
      · refine Or.inr ⟨j, ?_, hqS⟩
        refine (mem_bandRound_iff j hschem hE hpad hTof hsubT).mpr ⟨?_, by simpa using hpj, htch⟩
        refine mem_bandCand_iff.mpr ⟨hj, ?_⟩
        by_contra hoff
        exact not_touched_of_level (hlvl j) hoff htch
  · rintro (h | ⟨i, hi, hqi⟩)
    · exact Or.inl h
    · obtain ⟨hcand, -, htch⟩ := (mem_bandRound_iff i hschem hE hpad hTof hsubT).mp hi
      refine Or.inr ⟨Tof i, ?_, htch, hqi⟩
      rw [hslices, List.mem_map]
      exact ⟨i, List.mem_range.mpr (mem_bandCand_iff.mp hcand).1, rfl⟩

/-! ### The erasure face

`erasedUpTo_step` carries the mathematics of one round; what follows is the bookkeeping
that runs it from round to round, and the fuel argument that says the scan really does
reach its fixed point. -/

/-- The correspondence between the checker's world and a model slice family. Six facts
that always travel together; `list` and `lvl` are slicer facts in the same family as
`tof` — weaker than the full slicer-vs-`theSlices` correspondence mathematically, but the
same plumbing, so they are hypotheses on the same terms. -/
structure BandCorr (w : Wld) (schematic : Finset Pos) (slices : List (Finset Pos))
    (Tof : ℕ → Finset Pos) : Prop where
  schem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic
  pad : ∀ q ∈ schematic, w.x0 + 2 ≤ q.x ∧ q.x ≤ w.x1 - 2 ∧ w.z0 + 2 ≤ q.z ∧ q.z ≤ w.z1 - 2
  tof : ∀ j, ∀ c : C3, c ∈ w.slices[j]! ↔ toPos c ∈ Tof j
  subT : ∀ j, ∀ q ∈ Tof j, q ∈ schematic
  list : slices = (List.range w.slices.size).map Tof
  lvl : ∀ j, ∀ q ∈ Tof j, q.y = w.lvl[j]!
  emp : ∀ j, w.slices.size ≤ j → Tof j = ∅

/-- Once a round adds nothing the model's erasure is stuck for good. -/
theorem erasedUpTo_const {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {p : ℕ}
    (h : erasedUpTo Ext schematic slices y (p + 1) = erasedUpTo Ext schematic slices y p) :
    ∀ k, p ≤ k → erasedUpTo Ext schematic slices y k
      = erasedUpTo Ext schematic slices y p := by
  intro k hk
  induction k, hk using Nat.le_induction with
  | base => rfl
  | succ k hk ih =>
    have e1 : erasedUpTo Ext schematic slices y (k + 1)
        = erasedUpTo Ext schematic slices y k ∪
          {q | ∃ S ∈ slices,
            Touched Ext schematic y (erasedUpTo Ext schematic slices y k) S ∧ q ∈ S} := rfl
    have e2 : erasedUpTo Ext schematic slices y (p + 1)
        = erasedUpTo Ext schematic slices y p ∪
          {q | ∃ S ∈ slices,
            Touched Ext schematic y (erasedUpTo Ext schematic slices y p) S ∧ q ∈ S} := rfl
    rw [e1, ih, ← e2, h]

/-- The band's candidate list is duplicate-free — it is a filter of `List.range`. -/
theorem bandCand_nodup (w : Wld) (y : ℤ) : (Conformance.bandCand w y).Nodup :=
  List.Nodup.filter _ List.nodup_range

theorem bandRound_nodup {w : Wld} {y : ℤ} {cand : List ℕ} {peel : Std.HashMap ℕ ℕ}
    {E : Std.HashSet C3} (h : cand.Nodup) :
    (Conformance.bandRound w y cand peel E).Nodup := by
  unfold Conformance.bandRound
  exact List.Nodup.filter _ h

/-- A stamped-this-round index is a candidate and was not stamped before. -/
theorem mem_bandRound_raw {w : Wld} {y : ℤ} {cand : List ℕ} {peel : Std.HashMap ℕ ℕ}
    {E : Std.HashSet C3} {i : ℕ} (h : i ∈ Conformance.bandRound w y cand peel E) :
    i ∈ cand ∧ peel.contains i = false := by
  simp only [Conformance.bandRound, List.mem_filter, Bool.and_eq_true, Bool.not_eq_true'] at h
  exact ⟨h.1, h.2.1⟩

/-- The peel map's *values* after a round, given that this round's stamps are fresh and
duplicate-free. Stated with `get? = none` rather than `contains = false` so that the
step needs no `contains`-to-`get?` bridge. -/
theorem foldl_peel_get : ∀ (l : List ℕ) (m : Std.HashMap ℕ ℕ) (p i r : ℕ),
    (∀ j ∈ l, m.get? j = none) → l.Nodup →
    ((l.foldl (fun m i => m.insert i p) m).get? i = some r ↔
      ((i ∈ l ∧ r = p) ∨ m.get? i = some r)) := by
  intro l
  induction l with
  | nil => intro m p i r _ _; simp
  | cons a t ih =>
    intro m p i r hdisj hnd
    obtain ⟨hant, hndt⟩ := List.nodup_cons.mp hnd
    have hins : ∀ j ∈ t, (m.insert a p).get? j = none := by
      intro j hj
      rw [Std.HashMap.get?_insert, if_neg]
      · exact hdisj j (List.mem_cons_of_mem _ hj)
      · intro hb
        exact hant ((by simpa using hb : a = j) ▸ hj)
    rw [List.foldl_cons, ih _ _ _ _ hins hndt, Std.HashMap.get?_insert]
    by_cases hai : a = i
    · rw [if_pos (by simpa using hai)]
      constructor
      · rintro (⟨hi, rfl⟩ | h)
        · exact Or.inl ⟨List.mem_cons_of_mem _ hi, rfl⟩
        · exact Or.inl ⟨List.mem_cons.mpr (Or.inl hai.symm), (Option.some.inj h).symm⟩
      · rintro (⟨hi, rfl⟩ | h)
        · exact Or.inr rfl
        · rw [← hai, hdisj a (by simp)] at h
          exact absurd h (by simp)
    · rw [if_neg (by simpa using hai)]
      constructor
      · rintro (⟨hi, rfl⟩ | h)
        · exact Or.inl ⟨List.mem_cons_of_mem _ hi, rfl⟩
        · exact Or.inr h
      · rintro (⟨hi, rfl⟩ | h)
        · rcases List.mem_cons.mp hi with heq | hi
          · exact absurd heq.symm hai
          · exact Or.inl ⟨hi, rfl⟩
        · exact Or.inr h

theorem getElem!_push_lt {α : Type} [Inhabited α] {a : Array α} {x : α} {i : ℕ}
    (h : i < a.size) : (a.push x)[i]! = a[i]! := by
  have h2 : i < (a.push x).size := by rw [Array.size_push]; omega
  rw [getElem!_pos (a.push x) i h2, Array.getElem_push_lt h, ← getElem!_pos a i h]

theorem getElem!_push_eq {α : Type} [Inhabited α] (a : Array α) (x : α) :
    (a.push x)[a.size]! = x := by
  have h2 : a.size < (a.push x).size := by rw [Array.size_push]; omega
  rw [getElem!_pos (a.push x) a.size h2, Array.getElem_push_eq]

/-- What the scan delivers: its `eras` array renders `erasedUpTo` index by index, and the
model's erasure is constant from the last entry on. -/
def ErasSpec (w : Wld) (schematic : Finset Pos) (slices : List (Finset Pos)) (y : ℤ)
    (Tof : ℕ → Finset Pos) (B : Conformance.Band) : Prop :=
  1 ≤ B.eras.size ∧
  (∀ j, j < B.eras.size → ∀ q : C3, (B.eras[j]!).contains q = true ↔
    toPos q ∈ erasedUpTo (ExtOf w) schematic slices y j) ∧
  (∀ k, B.eras.size - 1 ≤ k → erasedUpTo (ExtOf w) schematic slices y k
    = erasedUpTo (ExtOf w) schematic slices y (B.eras.size - 1)) ∧
  (∀ i r, B.peel.get? i = some r ↔ HasPeel (ExtOf w) schematic slices y (Tof i) r)

/-- A `Touched` slice is one of the band's candidates: it has a cell, so its index is in
range, and that cell sits in one of the band's two rows. -/
theorem cand_of_touched {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {E : Set Pos} {y : ℤ} {i : ℕ}
    (hc : BandCorr w schematic slices Tof)
    (h : Touched (ExtOf w) schematic y E (Tof i)) : i ∈ Conformance.bandCand w y := by
  refine mem_bandCand_iff.mpr ⟨?_, ?_⟩
  · by_contra hge
    obtain ⟨-, -, -, -, q, hq, -, -⟩ := h
    rw [hc.emp i (by omega)] at hq
    simp at hq
  · by_contra hoff
    exact not_touched_of_level (hc.lvl i) hoff h

/-- The peel loop's bookkeeping induction. The invariants are: `eras` has one entry per
completed round and each renders its own `erasedUpTo`; `E` is the last entry; every
stamped slice is already erased (what `erasedUpTo_step` consumes); and a duplicate-free
list of the stamped candidates at least as long as the round counter — which, with
`fuel + p` fixed at `cand.length + 1`, makes the out-of-fuel branch unreachable. -/
theorem bandScan_spec {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} (hc : BandCorr w schematic slices Tof) :
    ∀ (fuel : ℕ) (peel : Std.HashMap ℕ ℕ) (eras : Array (Std.HashSet C3))
      (E : Std.HashSet C3) (p : ℕ),
      eras.size = p + 1 →
      (∀ j, j ≤ p → ∀ q : C3, (eras[j]!).contains q = true ↔
        toPos q ∈ erasedUpTo (ExtOf w) schematic slices y j) →
      (∀ q : C3, E.contains q = true ↔
        toPos q ∈ erasedUpTo (ExtOf w) schematic slices y p) →
      (∀ i, peel.contains i = true → ∀ q ∈ Tof i,
        q ∈ erasedUpTo (ExtOf w) schematic slices y p) →
      (∀ i, peel.contains i = true ↔ (i ∈ Conformance.bandCand w y ∧
        ∃ j < p, Touched (ExtOf w) schematic y
          (erasedUpTo (ExtOf w) schematic slices y j) (Tof i))) →
      (∀ i r, peel.get? i = some r ↔
        (r < p ∧ HasPeel (ExtOf w) schematic slices y (Tof i) r)) →
      (∃ st : List ℕ, st.Nodup ∧ (∀ i, i ∈ st ↔ peel.contains i = true) ∧
        (∀ i ∈ st, i ∈ Conformance.bandCand w y) ∧ p ≤ st.length) →
      fuel + p = (Conformance.bandCand w y).length + 1 →
      ErasSpec w schematic slices y Tof
        (Conformance.bandScan w y (Conformance.bandCand w y) fuel peel eras E p) := by
  intro fuel
  induction fuel with
  | zero =>
    intro peel eras E p h1 h2 h3 h5 h4a h4b hst hfuel
    exfalso
    obtain ⟨st, hnd, hmem, hsub, hlen⟩ := hst
    have hcard : st.length ≤ (Conformance.bandCand w y).length := by
      have hss : st.toFinset ⊆ (Conformance.bandCand w y).toFinset := by
        intro i hi
        rw [List.mem_toFinset] at hi ⊢
        exact hsub i hi
      calc st.length = st.toFinset.card := (List.toFinset_card_of_nodup hnd).symm
        _ ≤ (Conformance.bandCand w y).toFinset.card := Finset.card_le_card hss
        _ ≤ (Conformance.bandCand w y).length := List.toFinset_card_le _
    omega
  | succ fuel ih =>
    intro peel eras E p h1 h2 h3 h5 h4a h4b hst hfuel
    have hstep := erasedUpTo_step (peel := peel) (E := E) hc.schem hc.pad hc.tof hc.subT
      hc.list hc.lvl h3 h5
    rw [Conformance.bandScan]
    by_cases hemp : (Conformance.bandRound w y (Conformance.bandCand w y) peel E).isEmpty = true
    · rw [if_pos hemp]
      have hnil : Conformance.bandRound w y (Conformance.bandCand w y) peel E = [] :=
        List.isEmpty_iff.mp hemp
      have hfix : erasedUpTo (ExtOf w) schematic slices y (p + 1)
          = erasedUpTo (ExtOf w) schematic slices y p := by
        rw [hstep, hnil]
        simp
      have hsz : (⟨peel, eras⟩ : Conformance.Band).eras = eras := rfl
      refine ⟨?_, ?_, ?_, ?_⟩
      · rw [hsz, h1]; omega
      · rw [hsz]
        intro j hj q
        rw [h1] at hj
        exact h2 j (by omega) q
      · rw [hsz, h1]
        intro k hk
        simp only [Nat.add_sub_cancel] at hk ⊢
        exact erasedUpTo_const hfix k hk
      · intro i r
        refine ⟨fun h => ((h4b i r).mp h).2, fun h => (h4b i r).mpr ⟨?_, h⟩⟩
        by_contra hge
        have hgep : p ≤ r := by omega
        have htp : Touched (ExtOf w) schematic y
            (erasedUpTo (ExtOf w) schematic slices y p) (Tof i) :=
          erasedUpTo_const hfix r hgep ▸ h.1
        rcases Nat.lt_or_ge p r with hlt | hle
        · exact h.2 p hlt htp
        · by_cases hcc : peel.contains i = true
          · obtain ⟨-, j, hj, ht⟩ := (h4a i).mp hcc
            exact h.2 j (by omega) ht
          · have hin : i ∈ Conformance.bandRound w y (Conformance.bandCand w y) peel E :=
              (mem_bandRound_iff i hc.schem h3 hc.pad hc.tof hc.subT).mpr
                ⟨cand_of_touched hc htp, by simpa using hcc, htp⟩
            rw [hnil] at hin
            simp at hin
    · rw [if_neg hemp]
      set newly := Conformance.bandRound w y (Conformance.bandCand w y) peel E with hnewly
      have hne : newly ≠ [] := fun h => hemp (by rw [h]; rfl)
      obtain ⟨st, hnd, hmem, hsub, hlen⟩ := hst
      have hfresh : ∀ j ∈ newly, peel.get? j = none := by
        intro j hj
        rcases hgj : peel.get? j with _ | rj
        · rfl
        · exact absurd ((h4a j).mpr ⟨(mem_bandRound_raw hj).1,
            ⟨rj, ((h4b j rj).mp hgj).1, ((h4b j rj).mp hgj).2.1⟩⟩)
            (by simp [(mem_bandRound_raw hj).2])
      refine ih _ _ _ _ ?_ ?_ ?_ ?_ ?_ ?_ ?_ (by omega)
      · rw [Array.size_push, h1]
      · intro j hj q
        rcases Nat.lt_or_ge j (p + 1) with hjp | hjp
        · rw [getElem!_push_lt (by omega : j < eras.size)]
          exact h2 j (by omega) q
        · have hjeq : j = eras.size := by omega
          subst hjeq
          rw [getElem!_push_eq, h1]
          rw [foldl_eras_contains, hstep]
          simp only [Set.mem_union, Set.mem_setOf_eq, h3]
          constructor
          · rintro (h | ⟨i, hi, hq⟩)
            · exact Or.inl h
            · exact Or.inr ⟨i, hi, (hc.tof i q).mp hq⟩
          · rintro (h | ⟨i, hi, hq⟩)
            · exact Or.inl h
            · exact Or.inr ⟨i, hi, (hc.tof i q).mpr hq⟩
      · intro q
        rw [foldl_eras_contains, hstep]
        simp only [Set.mem_union, Set.mem_setOf_eq, h3]
        constructor
        · rintro (h | ⟨i, hi, hq⟩)
          · exact Or.inl h
          · exact Or.inr ⟨i, hi, (hc.tof i q).mp hq⟩
        · rintro (h | ⟨i, hi, hq⟩)
          · exact Or.inl h
          · exact Or.inr ⟨i, hi, (hc.tof i q).mpr hq⟩
      · intro i hi q hq
        rcases (foldl_peel_contains newly peel p i).mp hi with hold | hnew
        · exact erasedUpTo_mono (Nat.le_succ p) (h5 i hold q hq)
        · rw [hstep]
          exact Or.inr ⟨i, hnew, hq⟩
      · intro i
        rw [foldl_peel_contains]
        constructor
        · rintro (h | h)
          · obtain ⟨hcd, j, hj, ht⟩ := (h4a i).mp h
            exact ⟨hcd, j, by omega, ht⟩
          · obtain ⟨hcd, -, ht⟩ :=
              (mem_bandRound_iff i hc.schem h3 hc.pad hc.tof hc.subT).mp h
            exact ⟨hcd, p, by omega, ht⟩
        · rintro ⟨hcd, j, hj, ht⟩
          by_cases hcc : peel.contains i = true
          · exact Or.inl hcc
          · refine Or.inr ((mem_bandRound_iff i hc.schem h3 hc.pad hc.tof hc.subT).mpr
              ⟨hcd, by simpa using hcc, ?_⟩)
            rcases Nat.lt_or_ge j p with hjp | hjp
            · exact absurd ((h4a i).mpr ⟨hcd, j, hjp, ht⟩) hcc
            · exact (by omega : j = p) ▸ ht
      · intro i r
        rw [foldl_peel_get _ _ _ _ _ hfresh (bandRound_nodup (bandCand_nodup w y))]
        constructor
        · rintro (⟨hi, rfl⟩ | h)
          · obtain ⟨hcd, hnc, ht⟩ :=
              (mem_bandRound_iff i hc.schem h3 hc.pad hc.tof hc.subT).mp hi
            refine ⟨by omega, ht, fun k hk htk => ?_⟩
            exact absurd ((h4a i).mpr ⟨hcd, k, hk, htk⟩) (by simp [hnc])
          · exact ⟨by have := ((h4b i r).mp h).1; omega, ((h4b i r).mp h).2⟩
        · rintro ⟨hrp, hhp⟩
          rcases Nat.lt_or_ge r p with hlt | hge
          · exact Or.inr ((h4b i r).mpr ⟨hlt, hhp⟩)
          · have hrp' : r = p := by omega
            subst hrp'
            refine Or.inl ⟨(mem_bandRound_iff i hc.schem h3 hc.pad hc.tof hc.subT).mpr
              ⟨cand_of_touched hc hhp.1, ?_, hhp.1⟩, rfl⟩
            by_contra hcc
            obtain ⟨-, j, hj, ht⟩ := (h4a i).mp (by simpa using hcc)
            exact hhp.2 j hj ht
      · refine ⟨newly ++ st, ?_, ?_, ?_, ?_⟩
        · refine List.nodup_append.mpr ⟨bandRound_nodup (bandCand_nodup w y), hnd, ?_⟩
          intro a ha b hb heq
          subst heq
          exact absurd ((hmem _).mp hb) (by simp [(mem_bandRound_raw ha).2])
        · intro i
          rw [foldl_peel_contains, List.mem_append]
          constructor
          · rintro (h | h)
            · exact Or.inr h
            · exact Or.inl ((hmem i).mp h)
          · rintro (h | h)
            · exact Or.inr ((hmem i).mpr h)
            · exact Or.inl h
        · intro i hi
          rcases List.mem_append.mp hi with h | h
          · exact (mem_bandRound_raw h).1
          · exact hsub i h
        · rw [List.length_append]
          have : 1 ≤ newly.length := List.length_pos_iff.mpr hne
          omega

/-- **`eras_iff`.** The checker's band erasure array renders the model's `erasedUpTo`, at
every index, with the array's clamp matching the model's fixed point. -/
theorem eras_iff {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} (hc : BandCorr w schematic slices Tof) (k : ℕ) (q : C3) :
    ((Conformance.mkBand w y).eras[min k ((Conformance.mkBand w y).eras.size - 1)]!).contains q
        = true ↔
      toPos q ∈ erasedUpTo (ExtOf w) schematic slices y k := by
  obtain ⟨hsz, hidx, hsat, -⟩ :=
    bandScan_spec (y := y) hc ((Conformance.bandCand w y).length + 1) ∅ #[∅] ∅ 0
      rfl (by intro j hj q; interval_cases j; simp [erasedUpTo])
      (by intro q; simp [erasedUpTo]) (by intro i hi; simp at hi)
      (by intro i; simp) (by intro i r; simp)
      ⟨[], List.nodup_nil, by intro i; simp, by intro i hi; simp at hi, by simp⟩ (by omega)
  have hmk : Conformance.mkBand w y
      = Conformance.bandScan w y (Conformance.bandCand w y)
        ((Conformance.bandCand w y).length + 1) ∅ #[∅] ∅ 0 := rfl
  rw [hmk]
  rcases Nat.lt_or_ge k
      ((Conformance.bandScan w y (Conformance.bandCand w y)
        ((Conformance.bandCand w y).length + 1) ∅ #[∅] ∅ 0).eras.size - 1) with hk | hk
  · rw [min_eq_left (by omega)]
    exact hidx k (by omega) q
  · rw [min_eq_right hk]
    rw [hidx _ (by omega) q, hsat k hk]

/-- `leaveRankOf` against `HasLeaveRank`, unconditionally: `eras_iff` discharges the
`hEras` hypothesis at the band the checker actually builds. -/
theorem leaveRankOf_mkBand_iff {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} {i d : ℕ} (hc : BandCorr w schematic slices Tof) :
    Conformance.leaveRankOf w (Conformance.mkBand w y) y i = some d ↔
      HasLeaveRank (ExtOf w) schematic slices y (Tof i) d :=
  leaveRankOf_iff hc.schem (fun k q => eras_iff hc k q) hc.pad (hc.tof i) (hc.subT i)

/-- And its `none` case. -/
theorem leaveRankOf_mkBand_none_iff {w : Wld} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {Tof : ℕ → Finset Pos} {y : ℤ} {i : ℕ}
    (hc : BandCorr w schematic slices Tof) :
    Conformance.leaveRankOf w (Conformance.mkBand w y) y i = none ↔
      ∀ k : ℕ, ¬ LeaveTouched (ExtOf w) schematic y
        (erasedUpTo (ExtOf w) schematic slices y k) (Tof i) :=
  leaveRankOf_none_iff hc.schem (fun k q => eras_iff hc k q) hc.pad (hc.tof i) (hc.subT i)

/-- A slice carries a peel only in the two bands its own level meets. So
`Data.eligible`'s restriction to `[lvl i, lvl i - 1]` is *not* a narrowing of
`PeelEligibleB`'s unrestricted `∀ y`: outside those two bands the model's hypothesis is
unsatisfiable. -/
theorem hasPeel_band {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} {j r : ℕ} (hlvl : ∀ q ∈ Tof j, q.y = w.lvl[j]!)
    (h : HasPeel (ExtOf w) schematic slices y (Tof j) r) :
    y = w.lvl[j]! ∨ y = w.lvl[j]! - 1 := by
  by_contra hcon
  refine not_touched_of_level hlvl (fun hoff => hcon ?_) h.1
  rcases hoff with h1 | h1
  · exact Or.inl h1.symm
  · exact Or.inr (by omega)

/-! ### The empty slice

`Touched` and `LeaveTouched` both assert *a cell of the slice* cardinally adjacent to the
flood, so a slice with no cells is touched in no round of any band: it carries no peel, no
leave rank, and charges nothing anywhere. That is the whole content of the five lemmas
below, and it is what lets the charge row drop the nonemptiness hypothesis the band round
banked. The checker agrees at an empty slice for its own reasons — its band scan stamps
only candidates, its leaf loop writes only in-range keys — but the agreement is *derived*
here, out of the correspondences already proved, rather than assumed; so the row stays
true of whatever family the slicer produces, out-of-range tail included. -/

/-- An empty slice is never touched. -/
theorem touched_empty {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ} {E : Set Pos} :
    ¬ Touched Ext schematic y E (∅ : Finset Pos) := by
  rintro ⟨-, -, -, -, q, hq, -, -⟩
  simp at hq

/-- Nor does an empty slice ever have an escape-plane contact. -/
theorem leaveTouched_empty {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    {E : Set Pos} : ¬ LeaveTouched Ext schematic y E (∅ : Finset Pos) := by
  rintro ⟨-, -, -, -, q, hq, -⟩
  simp at hq

/-- So it carries no peel in any band … -/
theorem hasPeel_empty {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {r : ℕ} :
    ¬ HasPeel Ext schematic slices y (∅ : Finset Pos) r := fun h => touched_empty h.1

/-- … no escape-plane rank … -/
theorem hasLeaveRank_empty {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {d : ℕ} :
    ¬ HasLeaveRank Ext schematic slices y (∅ : Finset Pos) d := fun h => leaveTouched_empty h.1

/-- … and charges no band at any depth. -/
theorem charges_empty {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {d : ℕ} :
    ¬ Charges Ext schematic slices y (∅ : Finset Pos) d := by
  rintro (⟨-, h⟩ | ⟨-, h⟩)
  · exact hasPeel_empty h
  · exact hasLeaveRank_empty h

/-! ### The charge row

`Data.hasPeel` and `Data.chargeOf` read the map `mkData` builds, so they take the registry
facts `hbands`/`hleaves` as hypotheses in the standing family; `hne` is the empty-`U` gap.
See the roster below. -/

/-- The scan's spec at the band the checker actually builds. -/
theorem mkBand_spec {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} (hc : BandCorr w schematic slices Tof) :
    ErasSpec w schematic slices y Tof (Conformance.mkBand w y) :=
  bandScan_spec (y := y) hc ((Conformance.bandCand w y).length + 1) ∅ #[∅] ∅ 0
    rfl (by intro j hj q; interval_cases j; simp [erasedUpTo])
    (by intro q; simp [erasedUpTo]) (by intro i hi; simp at hi)
    (by intro i; simp) (by intro i r; simp)
    ⟨[], List.nodup_nil, by intro i; simp, by intro i hi; simp at hi, by simp⟩ (by omega)

/-- The band's peel map against `HasPeel` (`Strategy.lean:223`). -/
theorem peel_mkBand_iff {w : Wld} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} (hc : BandCorr w schematic slices Tof) (i r : ℕ) :
    (Conformance.mkBand w y).peel.get? i = some r ↔
      HasPeel (ExtOf w) schematic slices y (Tof i) r :=
  (mkBand_spec hc).2.2.2 i r

/-- **`hasPeel ↔ HasPeel`.** -/
theorem hasPeel_iff {D : Data} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} (hc : BandCorr D.w schematic slices Tof)
    (hbands : D.bands.get? y = some (Conformance.mkBand D.w y)) (i r : ℕ) :
    D.hasPeel y i = some r ↔ HasPeel (ExtOf D.w) schematic slices y (Tof i) r := by
  rw [Conformance.Data.hasPeel, hbands]
  exact peel_mkBand_iff hc i r

/-- With a nonempty slice, the model's level conjunct is the checker's `lvl` test. This is
where `hne` is spent: for an empty `U` the model's conjunct is vacuous at every `y`. -/
theorem level_iff {w : Wld} {Tof : ℕ → Finset Pos} {j : ℕ} {y : ℤ}
    (hlvl : ∀ q ∈ Tof j, q.y = w.lvl[j]!) (hne : (Tof j).Nonempty) :
    (∀ q ∈ Tof j, q.y = y) ↔ w.lvl[j]! = y := by
  obtain ⟨q0, hq0⟩ := hne
  constructor
  · intro h; rw [← hlvl q0 hq0]; exact h q0 hq0
  · intro h q hq; rw [hlvl q hq, h]

/-- **`chargeOf ↔ Charges`** (`Strategy.lean:264`).

Two registry hypotheses, both narrowed to what the row actually reads: the band at `y`,
and the leaf entry at `(y, j)` *only in the branch that reads it* — the checker consults
`leaves` exactly when `j` sits one level below the band, which is exactly the key
`mkData`'s leaf loop writes.

The empty slice is not assumed away. Where the band round took `(Tof j).Nonempty` — the
model's level conjunct being vacuous at an empty `U` while the checker dispatches on the
single band `w.lvl[j]!` — the two sides are now shown to agree there: the model charges
nothing (`charges_empty`), and the checker's registries answer `none`, which `hasPeel_iff`
and `leaveRankOf_mkBand_iff` deliver out of the same correspondence rather than out of a
fact about which keys `mkData` happens to write. -/
theorem chargeOf_iff {D : Data} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} {j d : ℕ} (hc : BandCorr D.w schematic slices Tof)
    (hbands : D.bands.get? y = some (Conformance.mkBand D.w y))
    (hleaves : D.w.lvl[j]! = y - 1 → D.leaves.get? (y, j)
      = Conformance.leaveRankOf D.w (Conformance.mkBand D.w y) y j) :
    (∃ b, D.chargeOf y j = some (d, b)) ↔
      Charges (ExtOf D.w) schematic slices y (Tof j) d := by
  by_cases hne : (Tof j).Nonempty
  · have hlev := level_iff (y := y) (hc.lvl j) hne
    have hlev2 := level_iff (y := y - 1) (hc.lvl j) hne
    rw [Conformance.Data.chargeOf, Charges]
    by_cases h1 : D.w.lvl[j]! = y
    · rw [if_pos (by simpa using h1)]
      cases hp : D.hasPeel y j with
      | none =>
        constructor
        · rintro ⟨b, hb⟩; simp at hb
        · rintro (⟨-, hhp⟩ | ⟨h2, -⟩)
          · rw [(hasPeel_iff hc hbands j d).mpr hhp] at hp; simp at hp
          · exact absurd (hlev2.mp h2) (by omega)
      | some r =>
        constructor
        · rintro ⟨b, hb⟩
          simp only [Option.map_some, Option.some.injEq, Prod.mk.injEq] at hb
          exact Or.inl ⟨hlev.mpr h1, hb.1 ▸ (hasPeel_iff hc hbands j r).mp hp⟩
        · rintro (⟨-, hhp⟩ | ⟨h2, -⟩)
          · refine ⟨false, ?_⟩
            rw [(hasPeel_iff hc hbands j d).mpr hhp] at hp
            simp [Option.some.inj hp]
          · exact absurd (hlev2.mp h2) (by omega)
    · rw [if_neg (by simpa using h1)]
      by_cases h2 : D.w.lvl[j]! = y - 1
      · rw [if_pos (by simpa using h2), hleaves h2]
        cases hl : Conformance.leaveRankOf D.w (Conformance.mkBand D.w y) y j with
        | none =>
          constructor
          · rintro ⟨b, hb⟩; simp at hb
          · rintro (⟨ha, -⟩ | ⟨-, hhl⟩)
            · exact absurd (hlev.mp ha) h1
            · rw [(leaveRankOf_mkBand_iff hc).mpr hhl] at hl; simp at hl
        | some r =>
          constructor
          · rintro ⟨b, hb⟩
            simp only [Option.map_some, Option.some.injEq, Prod.mk.injEq] at hb
            exact Or.inr ⟨hlev2.mpr h2, hb.1 ▸ (leaveRankOf_mkBand_iff hc).mp hl⟩
          · rintro (⟨ha, -⟩ | ⟨-, hhl⟩)
            · exact absurd (hlev.mp ha) h1
            · refine ⟨true, ?_⟩
              rw [(leaveRankOf_mkBand_iff hc).mpr hhl] at hl
              simp [Option.some.inj hl]
      · rw [if_neg (by simpa using h2)]
        constructor
        · rintro ⟨b, hb⟩; simp at hb
        · rintro (⟨ha, -⟩ | ⟨ha, -⟩)
          · exact absurd (hlev.mp ha) h1
          · exact absurd (hlev2.mp ha) h2
  · have hemp : Tof j = ∅ := Finset.not_nonempty_iff_eq_empty.mp hne
    have hpnone : D.hasPeel y j = none := by
      cases hp : D.hasPeel y j with
      | none => rfl
      | some r => exact absurd (hemp ▸ (hasPeel_iff hc hbands j r).mp hp) hasPeel_empty
    constructor
    · rintro ⟨b, hb⟩
      exfalso
      rw [Conformance.Data.chargeOf] at hb
      by_cases h1 : (D.w.lvl[j]! == y) = true
      · rw [if_pos h1, hpnone] at hb
        simp at hb
      · rw [if_neg h1] at hb
        by_cases h2 : (D.w.lvl[j]! == y - 1) = true
        · rw [if_pos h2, hleaves (by simpa using h2)] at hb
          cases hl : Conformance.leaveRankOf D.w (Conformance.mkBand D.w y) y j with
          | none => rw [hl] at hb; simp at hb
          | some e =>
            exact absurd (hemp ▸ (leaveRankOf_mkBand_iff hc).mp hl) hasLeaveRank_empty
        · rw [if_neg h2] at hb
          simp at hb
    · intro h
      exact absurd (hemp ▸ h) charges_empty

/-- **`chargeBlocks`** is "some charge is strictly deeper than `r`". -/
theorem chargeBlocks_iff {D : Data} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} {j r : ℕ} (hc : BandCorr D.w schematic slices Tof)
    (hbands : D.bands.get? y = some (Conformance.mkBand D.w y))
    (hleaves : D.w.lvl[j]! = y - 1 → D.leaves.get? (y, j)
      = Conformance.leaveRankOf D.w (Conformance.mkBand D.w y) y j) :
    D.chargeBlocks y j r = false ↔
      ∀ d, Charges (ExtOf D.w) schematic slices y (Tof j) d → d ≤ r := by
  rw [Conformance.Data.chargeBlocks]
  cases hco : D.chargeOf y j with
  | none =>
    constructor
    · intro _ d hd
      obtain ⟨b, hb⟩ := (chargeOf_iff hc hbands hleaves).mpr hd
      rw [hco] at hb
      simp at hb
    · intro _
      rfl
  | some dp =>
    obtain ⟨d0, b0⟩ := dp
    simp only [decide_eq_false_iff_not, Nat.not_lt]
    constructor
    · intro h d hd
      obtain ⟨b, hb⟩ := (chargeOf_iff hc hbands hleaves).mpr hd
      rw [hco] at hb
      have : d = d0 := congrArg Prod.fst (Option.some.inj hb).symm
      omega
    · intro h
      exact h d0 ((chargeOf_iff hc hbands hleaves).mp ⟨b0, hco⟩)

/-- A slice's peel in a band is unique — it is a least element. -/
theorem hasPeel_unique {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)} {y : ℤ} {S : Finset Pos} {r r' : ℕ}
    (h : HasPeel Ext schematic slices y S r) (h' : HasPeel Ext schematic slices y S r') :
    r = r' := by
  rcases lt_trichotomy r r' with hlt | heq | hgt
  · exact absurd h.1 (h'.2 r hlt)
  · exact heq
  · exact absurd h'.1 (h.2 r' hgt)

/-- **`eligible ↔ PeelEligibleB`** (`Strategy.lean:369`) — the row the charge cluster
serves, and the gate on every placement the order pass admits.

Three quantifier differences are absorbed rather than assumed. The checker tests only the
two bands `[lvl i, lvl i - 1]` while the model quantifies over all `y`, which is sound
because `hasPeel_band` makes the model's hypothesis unsatisfiable elsewhere — and it is
also why the registry hypotheses are asked for at those two bands only, which is all
`mkData`'s `ys` set can supply. The checker's `j == i` meets the model's `U ≠ T` through
`hdisj`: distinct slices share no cell, so a *nonempty* pending slice differs from `T`,
and an empty one charges nothing and needs no separation at all. And the leaf hypothesis
is asked for only in the branch that reads it, matching the single key the leaf loop
writes for each index. -/
theorem eligible_iff {D : Data} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {i : ℕ} {pending : List ℕ}
    (hc : BandCorr D.w schematic slices Tof)
    (hbands : ∀ y : ℤ, (y = D.w.lvl[i]! ∨ y = D.w.lvl[i]! - 1) →
      D.bands.get? y = some (Conformance.mkBand D.w y))
    (hleaves : ∀ (y : ℤ) (k : ℕ), (y = D.w.lvl[i]! ∨ y = D.w.lvl[i]! - 1) →
      D.w.lvl[k]! = y - 1 →
      D.leaves.get? (y, k) = Conformance.leaveRankOf D.w (Conformance.mkBand D.w y) y k)
    (hdisj : ∀ a b : ℕ, a ≠ b → ∀ q ∈ Tof a, q ∉ Tof b) :
    D.eligible i pending = true ↔
      PeelEligibleB (ExtOf D.w) schematic slices (pending.map Tof) (Tof i) := by
  have key : ∀ y : ℤ, (y = D.w.lvl[i]! ∨ y = D.w.lvl[i]! - 1) →
      (((match D.hasPeel y i with
        | none => true
        | some r => pending.all fun j => j == i || !D.chargeBlocks y j r) = true)
      ↔ (∀ r, HasPeel (ExtOf D.w) schematic slices y (Tof i) r →
          ∀ U ∈ pending.map Tof, U ≠ Tof i →
            ∀ d, Charges (ExtOf D.w) schematic slices y U d → d ≤ r)) := by
    intro y hy
    cases hp : D.hasPeel y i with
    | none =>
      simp only [true_iff]
      intro r hhp
      rw [(hasPeel_iff hc (hbands y hy) i r).mpr hhp] at hp
      simp at hp
    | some r0 =>
      constructor
      · intro hall r hhp U hU hUT d hd
        obtain rfl : r = r0 := hasPeel_unique hhp ((hasPeel_iff hc (hbands y hy) i r0).mp hp)
        obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hU
        have hjc := List.all_eq_true.mp hall j hj
        simp only [Bool.or_eq_true, beq_iff_eq, Bool.not_eq_true'] at hjc
        rcases hjc with heq | hcb
        · exact absurd (by rw [heq] : Tof j = Tof i) hUT
        · exact (chargeBlocks_iff hc (hbands y hy) (hleaves y j hy)).mp hcb d hd
      · intro hall
        refine List.all_eq_true.mpr fun j hj => ?_
        simp only [Bool.or_eq_true, beq_iff_eq, Bool.not_eq_true']
        by_cases hji : j = i
        · exact Or.inl hji
        · refine Or.inr ((chargeBlocks_iff hc (hbands y hy) (hleaves y j hy)).mpr ?_)
          by_cases hnej : (Tof j).Nonempty
          · obtain ⟨q, hq⟩ := hnej
            exact hall r0 ((hasPeel_iff hc (hbands y hy) i r0).mp hp) (Tof j)
              (List.mem_map.mpr ⟨j, hj, rfl⟩) (fun heq => hdisj j i hji q hq (heq ▸ hq))
          · intro d hd
            exact absurd ((Finset.not_nonempty_iff_eq_empty.mp hnej) ▸ hd) charges_empty
  rw [Conformance.Data.eligible]
  simp only [List.all_cons, List.all_nil, Bool.and_true, Bool.and_eq_true, PeelEligibleB]
  constructor
  · rintro ⟨k1, k2⟩ y r hhp U hU hUT d hd
    rcases hasPeel_band (hc.lvl i) hhp with h | h
    · subst h; exact (key _ (Or.inl rfl)).mp k1 r hhp U hU hUT d hd
    · subst h; exact (key _ (Or.inr rfl)).mp k2 r hhp U hU hUT d hd
  · intro h
    exact ⟨(key _ (Or.inl rfl)).mpr fun r hhp => h _ r hhp,
      (key _ (Or.inr rfl)).mpr fun r hhp => h _ r hhp⟩

/-! ### Ingestion: the family the slicer names

Three roster entries turn out not to be obligations at all. `BandCorr.tof` and
`BandCorr.list` are correspondences between the checker's slices and *a* model family —
and nothing forces that family to be quantified over. Constructing it as the image of the
checker's own slices under the coordinate bridge makes both definitional, and
`BandCorr.emp` falls out of the out-of-range `getElem!` default.

What this does *not* do is identify the checker's slices with `theSlices`. The rows are
stated over an abstract family and consume it only through membership, so they are true
of whatever family the slicer produces; a full `theSlices` equality would additionally
need the slicer proved to compute 4-connected components of the schematic, which is a
statement about `compScan`'s fixed point, not about the bridge. The distinction matters:
`eligible_iff` at `TofOf` says *the checker's Boolean is the model's proposition at the
checker's own slice family*, which is exactly what a conformance sweep needs, and is
strictly weaker than saying the family is the right one. -/

/-- The model slice family the checker's slicer actually names. -/
def TofOf (w : Wld) (j : ℕ) : Finset Pos := ((w.slices[j]!).toList.map toPos).toFinset

@[simp] theorem mem_TofOf {w : Wld} {j : ℕ} {c : C3} :
    toPos c ∈ TofOf w j ↔ c ∈ w.slices[j]! := by
  simp only [TofOf, List.mem_toFinset, List.mem_map, Array.mem_toList_iff]
  constructor
  · rintro ⟨c', hc', he⟩
    exact toPos_injective he ▸ hc'
  · intro h
    exact ⟨c, h, rfl⟩

/-- Out of range the slicer's array is the `getElem!` default, so the family is empty. -/
theorem TofOf_empty {w : Wld} {j : ℕ} (h : w.slices.size ≤ j) : TofOf w j = ∅ := by
  have hd : w.slices[j]! = (#[] : Array C3) := getElem!_neg w.slices j (by omega)
  ext q
  constructor
  · intro hq
    have hm : ofPos q ∈ w.slices[j]! := mem_TofOf.mp (by simpa using hq)
    rw [hd] at hm
    simp at hm
  · intro hq
    simp at hq

/-- **The roster, shrunk.** With the family constructed rather than quantified,
`BandCorr` needs four facts, not seven: two about `mkWld` (`schem`, `pad`) and two about
the slicer (`subT`, `lvl`). -/
theorem bandCorr_of {w : Wld} {schematic : Finset Pos}
    (hschem : ∀ q : C3, w.schem.contains q = true ↔ toPos q ∈ schematic)
    (hpad : ∀ q ∈ schematic, w.x0 + 2 ≤ q.x ∧ q.x ≤ w.x1 - 2 ∧
      w.z0 + 2 ≤ q.z ∧ q.z ≤ w.z1 - 2)
    (hsubT : ∀ j, ∀ q ∈ TofOf w j, q ∈ schematic)
    (hlvl : ∀ j, ∀ q ∈ TofOf w j, q.y = w.lvl[j]!) :
    BandCorr w schematic ((List.range w.slices.size).map (TofOf w)) (TofOf w) where
  schem := hschem
  pad := hpad
  tof := fun _ _ => mem_TofOf.symm
  subT := hsubT
  list := rfl
  lvl := hlvl
  emp := fun _ h => TofOf_empty h

/-! ## Ingestion 1: `mkWld`

The world record the checker builds from a trace's cell list. Its `schem` field is one
`for`-loop's fold and its four bounds are `foldl`-min/max over the same list, so the two
`BandCorr` facts that are *not* about the slicer fall straight out.

The `do` blocks come apart by the recipe: `Id`'s bind is application (`id_bind_eq`), an
`Array` loop is its `toList` loop (`Array.forIn_toList`, backwards), and a body that
always yields is a fold (`forIn_id_foldl`). What is left is a structure literal under a
`pure`, and a field projection through it is `rfl` — which is why the `sliceOf` loop, the
one field nothing here reads, never has to be reduced at all. -/

/-- The model schematic the checker's ingestion names: the image of its own cell list,
exactly as `TofOf` names the slice family. -/
def SchemOf (cells : Array C3) : Finset Pos := (cells.toList.map toPos).toFinset

@[simp] theorem mem_SchemOf {cells : Array C3} {q : C3} :
    toPos q ∈ SchemOf cells ↔ q ∈ cells := by
  simp only [SchemOf, List.mem_toFinset, List.mem_map, Array.mem_toList_iff]
  constructor
  · rintro ⟨c', hc', he⟩
    exact toPos_injective he ▸ hc'
  · intro h
    exact ⟨q, h, rfl⟩

theorem exists_of_mem_SchemOf {cells : Array C3} {q : Pos} (hq : q ∈ SchemOf cells) :
    ∃ c ∈ cells, toPos c = q := by
  simpa only [SchemOf, List.mem_toFinset, List.mem_map, Array.mem_toList_iff] using hq

theorem mkWld_schem_eq (cells : Array C3) :
    (Conformance.mkWld cells).schem = cells.foldl (fun s c => s.insert c) ∅ := by
  unfold Conformance.mkWld
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl, Array.foldl_toList]
  rfl

theorem mkWld_x0 (cells : Array C3) :
    (Conformance.mkWld cells).x0
      = (cells.map (·.x)).foldl min ((cells.map (·.x))[0]!) - 2 := by
  unfold Conformance.mkWld
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl, Array.foldl_toList]
  rfl

theorem mkWld_x1 (cells : Array C3) :
    (Conformance.mkWld cells).x1
      = (cells.map (·.x)).foldl max ((cells.map (·.x))[0]!) + 2 := by
  unfold Conformance.mkWld
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl, Array.foldl_toList]
  rfl

theorem mkWld_z0 (cells : Array C3) :
    (Conformance.mkWld cells).z0
      = (cells.map (·.z)).foldl min ((cells.map (·.z))[0]!) - 2 := by
  unfold Conformance.mkWld
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl, Array.foldl_toList]
  rfl

theorem mkWld_z1 (cells : Array C3) :
    (Conformance.mkWld cells).z1
      = (cells.map (·.z)).foldl max ((cells.map (·.z))[0]!) + 2 := by
  unfold Conformance.mkWld
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl, Array.foldl_toList]
  rfl

theorem mkWld_slices (cells : Array C3) :
    (Conformance.mkWld cells).slices
      = Conformance.components cells (Conformance.mkWld cells).schem := by
  rw [mkWld_schem_eq]
  unfold Conformance.mkWld
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl, Array.foldl_toList]
  rfl

theorem mkWld_lvl (cells : Array C3) :
    (Conformance.mkWld cells).lvl
      = (Conformance.mkWld cells).slices.map (fun S => S[0]!.y) := by
  rw [mkWld_slices, mkWld_schem_eq]
  unfold Conformance.mkWld
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl, Array.foldl_toList]
  rfl

/-- **`BandCorr.schem`, discharged.** The schematic set is the cell list, inserted. -/
theorem mkWld_schem (cells : Array C3) (q : C3) :
    (Conformance.mkWld cells).schem.contains q = true ↔ toPos q ∈ SchemOf cells := by
  rw [mkWld_schem_eq, ← Array.foldl_toList, foldl_cellsL_contains, mem_SchemOf,
    ← Array.mem_toList_iff]
  simp

theorem foldl_min_le : ∀ (l : List ℤ) (a : ℤ), l.foldl min a ≤ a := by
  intro l
  induction l with
  | nil => intro a; exact le_refl a
  | cons b t ih => intro a; exact le_trans (ih (min a b)) (min_le_left a b)

theorem foldl_min_le_of_mem : ∀ (l : List ℤ) (a x : ℤ), x ∈ l → l.foldl min a ≤ x := by
  intro l
  induction l with
  | nil => intro a x hx; simp at hx
  | cons b t ih =>
    intro a x hx
    rcases List.mem_cons.mp hx with rfl | hx
    · exact le_trans (foldl_min_le t (min a x)) (min_le_right a x)
    · exact ih (min a b) x hx

theorem le_foldl_max : ∀ (l : List ℤ) (a : ℤ), a ≤ l.foldl max a := by
  intro l
  induction l with
  | nil => intro a; exact le_refl a
  | cons b t ih => intro a; exact le_trans (le_max_left a b) (ih (max a b))

theorem le_foldl_max_of_mem : ∀ (l : List ℤ) (a x : ℤ), x ∈ l → x ≤ l.foldl max a := by
  intro l
  induction l with
  | nil => intro a x hx; simp at hx
  | cons b t ih =>
    intro a x hx
    rcases List.mem_cons.mp hx with rfl | hx
    · exact le_trans (le_max_right a x) (le_foldl_max t (max a x))
    · exact ih (max a b) x hx

/-- **`BandCorr.pad`, discharged.** The box is the schematic's own extent, padded by two
in each horizontal direction, so every schematic cell sits two inside the boundary ring —
the fact `contact_iff` spends to know a neighbour of a schematic column is still in the
box. The empty cell list needs no special case: the bounds degenerate to `[-2, 2]` and
the claim is vacuous. -/
theorem mkWld_pad (cells : Array C3) : ∀ q ∈ SchemOf cells,
    (Conformance.mkWld cells).x0 + 2 ≤ q.x ∧ q.x ≤ (Conformance.mkWld cells).x1 - 2 ∧
    (Conformance.mkWld cells).z0 + 2 ≤ q.z ∧ q.z ≤ (Conformance.mkWld cells).z1 - 2 := by
  intro q hq
  obtain ⟨c, hc, rfl⟩ := exists_of_mem_SchemOf hq
  have hx : c.x ∈ (cells.map (·.x)).toList := by
    rw [Array.toList_map]
    exact List.mem_map_of_mem (Array.mem_toList_iff.mpr hc)
  have hz : c.z ∈ (cells.map (·.z)).toList := by
    rw [Array.toList_map]
    exact List.mem_map_of_mem (Array.mem_toList_iff.mpr hc)
  rw [mkWld_x0, mkWld_x1, mkWld_z0, mkWld_z1]
  rw [← Array.foldl_toList, ← Array.foldl_toList, ← Array.foldl_toList, ← Array.foldl_toList]
  refine ⟨?_, ?_, ?_, ?_⟩
  · have := foldl_min_le_of_mem _ ((cells.map (·.x))[0]!) _ hx
    simp only [toPos]
    omega
  · have := le_foldl_max_of_mem _ ((cells.map (·.x))[0]!) _ hx
    simp only [toPos]
    omega
  · have := foldl_min_le_of_mem _ ((cells.map (·.z))[0]!) _ hz
    simp only [toPos]
    omega
  · have := le_foldl_max_of_mem _ ((cells.map (·.z))[0]!) _ hz
    simp only [toPos]
    omega

/-! ## Ingestion 2: `mkData`

The two registries. `mkData` runs three loops: a `HashSet` fill collecting every level and
its two neighbours, a `HashMap` fill banding each collected level, and a `Std.Range` loop
that ranks each slice in the band one above it.

Two shapes are new here. The `Std.Range` loop is core's `Std.Legacy.Range`, whose
`forIn_eq_forIn_range'` rewrites it to a `List.range'` loop — so the existing recipe
extends, needing only `forIn_range_id_foldl` to package the arithmetic. And the leaf
loop's body is a nested `match` rather than a bare yield, which `forIn_id_foldl` cannot
match syntactically; `forIn_id_foldl'` takes the pointwise equality instead, and
`leafBody` supplies it by `split`.

The `bands` loop iterates a hash set, so its order is not known — and does not need to be:
every insertion writes the *same* value at its key, so `foldl_bands_get` reads the map
after the fold without knowing which insertion won. -/

/-- `mkData`'s level set: every slice level and its two neighbours. -/
def ysOf (w : Wld) : Std.HashSet ℤ :=
  w.lvl.toList.foldl (fun b a => ((b.insert (a - 1)).insert a).insert (a + 1)) ∅

/-- `mkData`'s band registry: one `mkBand` per collected level. -/
def bandsOf (w : Wld) : Std.HashMap ℤ Conformance.Band :=
  (ysOf w).toList.foldl (fun b a => b.insert a (Conformance.mkBand w a)) ∅

/-- One iteration of `mkData`'s leaf loop. -/
def leafStep (w : Wld) (bands : Std.HashMap ℤ Conformance.Band)
    (m : Std.HashMap (ℤ × ℕ) ℕ) (i : ℕ) : Std.HashMap (ℤ × ℕ) ℕ :=
  match bands.get? (w.lvl[i]! + 1) with
  | none => m
  | some b =>
    match Conformance.leaveRankOf w b (w.lvl[i]! + 1) i with
    | some d => m.insert (w.lvl[i]! + 1, i) d
    | none => m

/-- `forIn_id_foldl` when the body only *equals* a yield pointwise — the shape a loop body
with a `match` in it has. -/
theorem forIn_id_foldl' {α β : Type} (l : List α) (g : α → β → β) (init : β)
    (f : α → β → Id (ForInStep β)) (hf : ∀ a b, f a b = pure (ForInStep.yield (g a b))) :
    (forIn (m := Id) l init f) = l.foldl (fun b a => g a b) init := by
  have : f = fun a b => pure (ForInStep.yield (g a b)) := funext fun a => funext fun b => hf a b
  rw [this, forIn_id_foldl]

/-- A `for i in [:n]` loop in `Id` is a fold over `List.range n`. Core rewrites the range
loop to a `List.range' start size step` loop; at `[:n]` that list is `List.range n`. -/
theorem forIn_range_id_foldl {β : Type} {n : ℕ} {g : ℕ → β → β} {init : β}
    {f : ℕ → β → Id (ForInStep β)} (hf : ∀ a b, f a b = pure (ForInStep.yield (g a b))) :
    (forIn (m := Id) [:n] init f) = (List.range n).foldl (fun b a => g a b) init := by
  rw [Std.Legacy.Range.forIn_eq_forIn_range']
  have hr : List.range' (0 : ℕ) (Std.Legacy.Range.size [:n]) 1 = List.range n := by
    simp [List.range_eq_range']
  rw [show ([:n] : Std.Legacy.Range).start = 0 from rfl,
    show ([:n] : Std.Legacy.Range).step = 1 from rfl, hr]
  exact forIn_id_foldl' _ g init f hf

theorem leafBody (w : Wld) (bands : Std.HashMap ℤ Conformance.Band)
    (i : ℕ) (r : Std.HashMap (ℤ × ℕ) ℕ) :
    (match bands.get? (w.lvl[i]! + 1) with
      | none => (pure (ForInStep.yield r) : Id (ForInStep (Std.HashMap (ℤ × ℕ) ℕ)))
      | some b =>
        match Conformance.leaveRankOf w b (w.lvl[i]! + 1) i with
        | some d => pure (ForInStep.yield (r.insert (w.lvl[i]! + 1, i) d))
        | none => pure (ForInStep.yield r))
      = pure (ForInStep.yield (leafStep w bands r i)) := by
  unfold leafStep
  split
  · rfl
  · split <;> rfl

theorem mkData_w (w : Wld) : (Conformance.mkData w).w = w := rfl

theorem mkData_bands_eq (w : Wld) : (Conformance.mkData w).bands = bandsOf w := by
  unfold Conformance.mkData
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl,
    Std.HashSet.forIn_eq_forIn_toList]
  rfl

theorem mkData_leaves_eq (w : Wld) :
    (Conformance.mkData w).leaves
      = (List.range w.slices.size).foldl (leafStep w (bandsOf w)) ∅ := by
  unfold Conformance.mkData
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl,
    Std.HashSet.forIn_eq_forIn_toList]
  exact forIn_range_id_foldl (leafBody w (bandsOf w))

theorem foldl_ys_mono : ∀ (l : List ℤ) (s : Std.HashSet ℤ) (q : ℤ), s.contains q = true →
    (l.foldl (fun b a => ((b.insert (a - 1)).insert a).insert (a + 1)) s).contains q = true := by
  intro l
  induction l with
  | nil => intro s q h; exact h
  | cons a t ih =>
    intro s q h
    exact ih _ q (by simp [Std.HashSet.contains_insert, h])

theorem foldl_ys_hit : ∀ (l : List ℤ) (s : Std.HashSet ℤ) (x q : ℤ), x ∈ l →
    (q = x - 1 ∨ q = x ∨ q = x + 1) →
    (l.foldl (fun b a => ((b.insert (a - 1)).insert a).insert (a + 1)) s).contains q = true := by
  intro l
  induction l with
  | nil => intro s x q hx; simp at hx
  | cons a t ih =>
    intro s x q hx hq
    rcases List.mem_cons.mp hx with rfl | hx
    · refine foldl_ys_mono t _ q ?_
      rcases hq with rfl | rfl | rfl <;> simp [Std.HashSet.contains_insert]
    · exact ih _ x q hx hq

/-- Every slice's own band and its two neighbours are collected. -/
theorem ysOf_contains (w : Wld) {k : ℕ} (hk : k < w.lvl.size) {q : ℤ}
    (hq : q = w.lvl[k]! - 1 ∨ q = w.lvl[k]! ∨ q = w.lvl[k]! + 1) :
    (ysOf w).contains q = true := by
  have hm : w.lvl[k]! ∈ w.lvl.toList := by
    rw [getElem!_pos w.lvl k hk]
    exact Array.mem_toList_iff.mpr (Array.getElem_mem hk)
  exact foldl_ys_hit _ _ _ _ hm hq

/-- Order-free: every insertion writes `mkBand w y` at key `y`, so whichever one the hash
set's iteration order puts last, the map reads the same. -/
theorem foldl_bands_get (w : Wld) :
    ∀ (l : List ℤ) (m : Std.HashMap ℤ Conformance.Band) (y : ℤ),
      (m.get? y = some (Conformance.mkBand w y) ∨ y ∈ l) →
      (l.foldl (fun b a => b.insert a (Conformance.mkBand w a)) m).get? y
        = some (Conformance.mkBand w y) := by
  intro l
  induction l with
  | nil =>
    intro m y h
    rcases h with h | h
    · exact h
    · simp at h
  | cons a t ih =>
    intro m y h
    rw [List.foldl_cons]
    refine ih _ y ?_
    by_cases hy : y ∈ t
    · exact Or.inr hy
    · refine Or.inl ?_
      rw [Std.HashMap.get?_insert]
      by_cases hay : a = y
      · rw [if_pos (by simpa using hay), hay]
      · rw [if_neg (by simpa using hay)]
        rcases h with h | h
        · exact h
        · rcases List.mem_cons.mp h with rfl | h
          · exact absurd rfl hay
          · exact absurd h hy

theorem bandsOf_get (w : Wld) {y : ℤ} (hy : (ysOf w).contains y = true) :
    (bandsOf w).get? y = some (Conformance.mkBand w y) :=
  foldl_bands_get w _ ∅ y (Or.inr (Std.HashSet.mem_toList.mpr
    (Std.HashSet.mem_iff_contains.mpr hy)))

/-- **`hbands`, discharged** — at the three bands a slice's level puts on the registry,
which covers the two the charge row reads. -/
theorem mkData_bands (w : Wld) {k : ℕ} (hk : k < w.lvl.size) {y : ℤ}
    (hy : y = w.lvl[k]! - 1 ∨ y = w.lvl[k]! ∨ y = w.lvl[k]! + 1) :
    (Conformance.mkData w).bands.get? y = some (Conformance.mkBand w y) := by
  rw [mkData_bands_eq]
  exact bandsOf_get w (ysOf_contains w hk hy)

/-- The leaf loop writes one key per index, so an index the loop never visits — or a key
whose second component is another index — is untouched. -/
theorem foldl_leaf_miss (w : Wld) (bands : Std.HashMap ℤ Conformance.Band) :
    ∀ (l : List ℕ) (m : Std.HashMap (ℤ × ℕ) ℕ) (k : ℕ) (y : ℤ), k ∉ l →
      (l.foldl (leafStep w bands) m).get? (y, k) = m.get? (y, k) := by
  intro l
  induction l with
  | nil => intro m k y _; rfl
  | cons a t ih =>
    intro m k y hk
    have hak : a ≠ k := fun h => hk (List.mem_cons.mpr (Or.inl h.symm))
    rw [List.foldl_cons, ih _ k y (fun h => hk (List.mem_cons_of_mem _ h))]
    unfold leafStep
    split
    · rfl
    · split
      · rw [Std.HashMap.get?_insert, if_neg (by simp [hak])]
      · rfl

theorem foldl_leaf_hit (w : Wld) (bands : Std.HashMap ℤ Conformance.Band) :
    ∀ (l : List ℕ) (m : Std.HashMap (ℤ × ℕ) ℕ) (k : ℕ) (b : Conformance.Band),
      k ∈ l → l.Nodup → bands.get? (w.lvl[k]! + 1) = some b →
      m.get? (w.lvl[k]! + 1, k) = none →
      (l.foldl (leafStep w bands) m).get? (w.lvl[k]! + 1, k)
        = Conformance.leaveRankOf w b (w.lvl[k]! + 1) k := by
  intro l
  induction l with
  | nil => intro m k b hk; simp at hk
  | cons a t ih =>
    intro m k b hk hnd hbb hm
    obtain ⟨hant, hndt⟩ := List.nodup_cons.mp hnd
    rw [List.foldl_cons]
    by_cases hak : a = k
    · subst hak
      rw [foldl_leaf_miss w bands t _ a _ hant]
      simp only [leafStep, hbb]
      cases hl : Conformance.leaveRankOf w b (w.lvl[a]! + 1) a with
      | none => exact hm
      | some d => rw [Std.HashMap.get?_insert, if_pos (by simp)]
    · refine ih _ k b ?_ hndt hbb ?_
      · rcases List.mem_cons.mp hk with h | h
        · exact absurd h.symm hak
        · exact h
      · unfold leafStep
        split
        · exact hm
        · split
          · rw [Std.HashMap.get?_insert, if_neg (by simp [hak]), hm]
          · exact hm

/-- **`hleaves`, discharged** — in range. The key is `(lvl k + 1, k)`, which is exactly
the band the charge row's leave arm reads for `k`. -/
theorem mkData_leaves_in (w : Wld) {k : ℕ} (hk : k < w.slices.size) (hk2 : k < w.lvl.size) :
    (Conformance.mkData w).leaves.get? (w.lvl[k]! + 1, k)
      = Conformance.leaveRankOf w (Conformance.mkBand w (w.lvl[k]! + 1)) (w.lvl[k]! + 1) k := by
  rw [mkData_leaves_eq]
  exact foldl_leaf_hit w _ _ ∅ k _ (List.mem_range.mpr hk) List.nodup_range
    (bandsOf_get w (ysOf_contains w hk2 (Or.inr (Or.inr rfl)))) (by simp)

/-- … and out of range the registry is silent. -/
theorem mkData_leaves_out (w : Wld) {k : ℕ} (hk : w.slices.size ≤ k) (y : ℤ) :
    (Conformance.mkData w).leaves.get? (y, k) = none := by
  rw [mkData_leaves_eq, foldl_leaf_miss w _ _ ∅ k y (by simp; omega)]
  simp

/-! ## Ingestion 3: `components`

The slicer. One `compScan` invariant carries all four slicer facts at once, because they
are all statements about what a component's growth can add: `compAbsorb` pushes only cells
`schem` contains (`subT`), moves only by `C3.side` so never changes level (`lvl`), pushes
into `seen` and the component together (so a component is contained in the seen set), and
pushes only cells `seen` did not already hold — which, since `seen` starts as the outer
loop's own seen set plus the seed, is exactly disjointness from every component emitted
earlier (`hinj`). The seed itself is the sixth field: a component is never empty (`hne`).

`CompInv`'s `old` parameter is what makes the last of these work. It is the `seen` the
outer loop held when the component was seeded; `oldsub` says the scan's `seen` only ever
grows past it, and `fresh` says nothing in the component was in it. Both halves of
`seen`'s content are modelled — schematic cells the scan reached, and the outer loop's own
start cells — because `components` seeds from `cells`, not from `schem`. -/

/-- `compAbsorb`'s body as a fold step: absorb one neighbour. -/
def compIns (schem : Std.HashSet C3) (st : Std.HashSet C3 × Array C3) (n : C3) :
    Std.HashSet C3 × Array C3 :=
  if schem.contains n && !st.1.contains n then (st.1.insert n, st.2.push n) else st

theorem compAbsorb_eq (schem : Std.HashSet C3) (q : C3) (st : Std.HashSet C3 × Array C3) :
    Conformance.compAbsorb schem q st
      = (Conformance.dirs.map (q.side ·)).foldl (compIns schem) st := by
  simp only [List.foldl_map]
  rfl

/-- What one component's growth preserves. -/
structure CompInv (schem old : Std.HashSet C3) (y : ℤ) (st : Std.HashSet C3 × Array C3) :
    Prop where
  sub : ∀ q ∈ st.2, schem.contains q = true
  lev : ∀ q ∈ st.2, q.y = y
  incl : ∀ q ∈ st.2, st.1.contains q = true
  fresh : ∀ q ∈ st.2, old.contains q = false
  oldsub : ∀ q : C3, old.contains q = true → st.1.contains q = true
  ne : 0 < st.2.size

theorem compIns_inv {schem old : Std.HashSet C3} {y : ℤ} {st : Std.HashSet C3 × Array C3}
    {n : C3} (hn : n.y = y) (h : CompInv schem old y st) :
    CompInv schem old y (compIns schem st n) := by
  unfold compIns
  by_cases hg : (schem.contains n && !st.1.contains n) = true
  · rw [if_pos hg]
    simp only [Bool.and_eq_true, Bool.not_eq_true'] at hg
    obtain ⟨hsn, hns⟩ := hg
    have hnold : old.contains n = false := by
      cases ho : old.contains n with
      | false => rfl
      | true => rw [h.oldsub n ho] at hns; exact absurd hns (by simp)
    have hins : ∀ q : C3, (st.1.insert n).contains q = true ↔ n = q ∨ st.1.contains q = true := by
      intro q
      simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro q hq
      rcases Array.mem_push.mp hq with hq | rfl
      · exact h.sub q hq
      · exact hsn
    · intro q hq
      rcases Array.mem_push.mp hq with hq | rfl
      · exact h.lev q hq
      · exact hn
    · intro q hq
      rcases Array.mem_push.mp hq with hq | rfl
      · exact (hins q).mpr (Or.inr (h.incl q hq))
      · exact (hins q).mpr (Or.inl rfl)
    · intro q hq
      rcases Array.mem_push.mp hq with hq | rfl
      · exact h.fresh q hq
      · exact hnold
    · intro q hq
      exact (hins q).mpr (Or.inr (h.oldsub q hq))
    · rw [Array.size_push]
      omega
  · rw [if_neg hg]
    exact h

theorem foldl_compIns_inv {schem old : Std.HashSet C3} {y : ℤ} :
    ∀ (l : List C3) (st : Std.HashSet C3 × Array C3), (∀ n ∈ l, n.y = y) →
      CompInv schem old y st → CompInv schem old y (l.foldl (compIns schem) st) := by
  intro l
  induction l with
  | nil => intro st _ h; exact h
  | cons a t ih =>
    intro st hl h
    exact ih _ (fun n hn => hl n (List.mem_cons_of_mem _ hn))
      (compIns_inv (hl a (List.mem_cons_self ..)) h)

/-- The four side neighbours are at the scanned cell's own level: this is where `lvl`
comes from, and it is the whole reason a component is single-level. -/
theorem compAbsorb_inv {schem old : Std.HashSet C3} {y : ℤ} {st : Std.HashSet C3 × Array C3}
    {q : C3} (hq : q.y = y) (h : CompInv schem old y st) :
    CompInv schem old y (Conformance.compAbsorb schem q st) := by
  rw [compAbsorb_eq]
  refine foldl_compIns_inv _ st ?_ h
  intro n hn
  simp only [List.mem_map] at hn
  obtain ⟨d, -, rfl⟩ := hn
  exact hq

theorem compScan_inv {schem old : Std.HashSet C3} {y : ℤ} :
    ∀ (fuel : ℕ) (seen : Std.HashSet C3) (comp : Array C3) (i : ℕ),
      CompInv schem old y (seen, comp) →
      CompInv schem old y (Conformance.compScan schem fuel seen comp i) := by
  intro fuel
  induction fuel with
  | zero => intro seen comp i h; exact h
  | succ f ih =>
    intro seen comp i h
    rw [Conformance.compScan]
    by_cases hlt : i < comp.size
    · rw [dif_pos hlt]
      have hmem : comp[i]'hlt ∈ comp := Array.getElem_mem hlt
      have habs := compAbsorb_inv (h.lev _ hmem) h
      rcases hab : Conformance.compAbsorb schem (comp[i]'hlt) (seen, comp) with ⟨seen', comp'⟩
      rw [hab] at habs
      dsimp only
      exact ih seen' comp' (i + 1) habs
    · rw [dif_neg hlt]
      exact h

theorem not_mem_default (q : C3) : q ∉ (default : Array C3) := by
  intro hq
  rw [show (default : Array C3) = #[] from rfl] at hq
  simp at hq

/-- The slicer's accumulator: the component array and the seen set, in the field order the
`do` elaborator gives `components`'s two mutable variables. -/
abbrev CompSt := MProd (Array (Array C3)) (Std.HashSet C3)

/-- One iteration of `components`'s outer loop; the `continue` is a yield of the state
unchanged. -/
def compStep (schem : Std.HashSet C3) (fuel : ℕ) (st : CompSt) (c : C3) : CompSt :=
  if st.snd.contains c = true then ⟨st.fst, st.snd⟩
  else ⟨st.fst.push (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2,
        (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).1⟩

theorem components_eq (cells : Array C3) (schem : Std.HashSet C3) :
    Conformance.components cells schem
      = (cells.toList.foldl (compStep schem (schem.size + cells.size + 1)) ⟨#[], ∅⟩).fst := by
  unfold Conformance.components
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, ite_pure_yield, forIn_id_foldl]
  rfl

/-- What the outer loop preserves: the four slicer facts, indexed. Out-of-range indices
read the `getElem!` default `#[]`, so all but `ne` are unconditional. -/
structure OutInv (schem : Std.HashSet C3) (st : CompSt) : Prop where
  sub : ∀ (j : ℕ), ∀ q ∈ st.fst[j]!, schem.contains q = true
  lev : ∀ (j : ℕ), ∀ q ∈ st.fst[j]!, q.y = (st.fst[j]!)[0]!.y
  ne : ∀ (j : ℕ), j < st.fst.size → 0 < (st.fst[j]!).size
  incl : ∀ (j : ℕ), ∀ q ∈ st.fst[j]!, st.snd.contains q = true
  disj : ∀ (a b : ℕ), a ≠ b → ∀ q ∈ st.fst[a]!, q ∉ st.fst[b]!

theorem compStep_inv {schem : Std.HashSet C3} {fuel : ℕ} {st : CompSt} {c : C3}
    (hc : schem.contains c = true) (h : OutInv schem st) :
    OutInv schem (compStep schem fuel st c) := by
  unfold compStep
  by_cases hs : st.snd.contains c = true
  · rw [if_pos hs]
    exact h
  · rw [if_neg hs]
    have hsf : st.snd.contains c = false := bool_of_not hs
    have hinv : CompInv schem st.snd c.y
        (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0) := by
      refine compScan_inv fuel _ _ 0 ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
      · intro q hq; rw [show q = c from by simpa using hq]; exact hc
      · intro q hq; rw [show q = c from by simpa using hq]
      · intro q hq
        rw [show q = c from by simpa using hq]
        simp [Std.HashSet.contains_insert]
      · intro q hq; rw [show q = c from by simpa using hq]; exact hsf
      · intro q hq; simp [Std.HashSet.contains_insert, hq]
      · simp
    have hP0 : (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2[0]!
        ∈ (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2 := by
      rw [getElem!_pos _ 0 hinv.ne]
      exact Array.getElem_mem hinv.ne
    have hlev0 := hinv.lev _ hP0
    have key : ∀ j, ∀ r : C3,
        r ∈ (st.fst.push (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2)[j]! →
        (j < st.fst.size ∧ r ∈ st.fst[j]!) ∨
        (j = st.fst.size ∧ r ∈ (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2) := by
      intro j r hr
      by_cases h1 : j < st.fst.size
      · rw [getElem!_push_lt h1] at hr
        exact Or.inl ⟨h1, hr⟩
      · by_cases h2 : j = st.fst.size
        · subst h2
          rw [getElem!_push_eq] at hr
          exact Or.inr ⟨rfl, hr⟩
        · rw [getElem!_neg _ _ (by rw [Array.size_push]; omega)] at hr
          exact absurd hr (not_mem_default r)
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro j q hq
      rcases key j q hq with ⟨-, hq'⟩ | ⟨-, hq'⟩
      · exact h.sub j q hq'
      · exact hinv.sub q hq'
    · intro j q hq
      by_cases h1 : j < st.fst.size
      · rw [getElem!_push_lt h1] at hq ⊢
        exact h.lev j q hq
      · by_cases h2 : j = st.fst.size
        · subst h2
          rw [getElem!_push_eq] at hq ⊢
          rw [hinv.lev q hq, hlev0]
        · rw [getElem!_neg _ _ (by rw [Array.size_push]; omega)] at hq
          exact absurd hq (not_mem_default q)
    · intro j hj
      rw [Array.size_push] at hj
      by_cases h1 : j < st.fst.size
      · rw [getElem!_push_lt h1]
        exact h.ne j h1
      · have h2 : j = st.fst.size := by omega
        subst h2
        rw [getElem!_push_eq]
        exact hinv.ne
    · intro j q hq
      rcases key j q hq with ⟨-, hq'⟩ | ⟨-, hq'⟩
      · exact hinv.oldsub q (h.incl j q hq')
      · exact hinv.incl q hq'
    · intro a b hab q hqa hqb
      rcases key a q hqa with ⟨-, hqa'⟩ | ⟨ha, hqa'⟩ <;>
        rcases key b q hqb with ⟨-, hqb'⟩ | ⟨hb, hqb'⟩
      · exact h.disj a b hab q hqa' hqb'
      · have h1 := h.incl a q hqa'
        rw [hinv.fresh q hqb'] at h1
        simp at h1
      · have h1 := h.incl b q hqb'
        rw [hinv.fresh q hqa'] at h1
        simp at h1
      · exact hab (ha.trans hb.symm)

theorem foldl_compStep_inv {schem : Std.HashSet C3} {fuel : ℕ} :
    ∀ (l : List C3) (st : CompSt), (∀ c ∈ l, schem.contains c = true) →
      OutInv schem st → OutInv schem (l.foldl (compStep schem fuel) st) := by
  intro l
  induction l with
  | nil => intro st _ h; exact h
  | cons a t ih =>
    intro st hl h
    exact ih _ (fun c hc => hl c (List.mem_cons_of_mem _ hc))
      (compStep_inv (hl a (List.mem_cons_self ..)) h)

theorem outInv_init (schem : Std.HashSet C3) : OutInv schem (⟨#[], ∅⟩ : CompSt) := by
  have hemp : ∀ j : ℕ, ∀ q : C3, q ∉ (#[] : Array (Array C3))[j]! := by
    intro j q
    rw [getElem!_neg _ _ (by simp)]
    exact not_mem_default q
  exact ⟨fun j q hq => absurd hq (hemp j q), fun j q hq => absurd hq (hemp j q),
    fun j hj => absurd hj (by simp), fun j q hq => absurd hq (hemp j q),
    fun a b _ q hq => absurd hq (hemp a q)⟩

theorem components_outInv (cells : Array C3) (schem : Std.HashSet C3)
    (hseed : ∀ c ∈ cells, schem.contains c = true) :
    OutInv schem
      (cells.toList.foldl (compStep schem (schem.size + cells.size + 1)) ⟨#[], ∅⟩) :=
  foldl_compStep_inv _ _ (fun c hc => hseed c (Array.mem_toList_iff.mp hc)) (outInv_init schem)

theorem components_sub (cells : Array C3) (schem : Std.HashSet C3)
    (hseed : ∀ c ∈ cells, schem.contains c = true) (j : ℕ) :
    ∀ q ∈ (Conformance.components cells schem)[j]!, schem.contains q = true := by
  rw [components_eq]
  exact (components_outInv cells schem hseed).sub j

theorem components_lev (cells : Array C3) (schem : Std.HashSet C3)
    (hseed : ∀ c ∈ cells, schem.contains c = true) (j : ℕ) :
    ∀ q ∈ (Conformance.components cells schem)[j]!,
      q.y = ((Conformance.components cells schem)[j]!)[0]!.y := by
  rw [components_eq]
  exact (components_outInv cells schem hseed).lev j

theorem components_ne (cells : Array C3) (schem : Std.HashSet C3)
    (hseed : ∀ c ∈ cells, schem.contains c = true) (j : ℕ)
    (hj : j < (Conformance.components cells schem).size) :
    0 < ((Conformance.components cells schem)[j]!).size := by
  rw [components_eq] at hj ⊢
  exact (components_outInv cells schem hseed).ne j hj

theorem components_disj (cells : Array C3) (schem : Std.HashSet C3)
    (hseed : ∀ c ∈ cells, schem.contains c = true) (a b : ℕ) (hab : a ≠ b) :
    ∀ q ∈ (Conformance.components cells schem)[a]!,
      q ∉ (Conformance.components cells schem)[b]! := by
  rw [components_eq]
  exact (components_outInv cells schem hseed).disj a b hab

/-! ### The slicer never pushes a cell twice

`compIns`'s push is guarded by the scan's own `seen`, and every cell already pushed is IN
`seen` — so a component's array is duplicate-free. The two facts ride together as their
own pair beside `CompInv`: `Nodup` cannot cross a push without the inclusion, and the
inclusion alone needs no level and no `old`, so the ladder is four one-step mirrors of
the invariant's. The consumer is the exact-count relation `OCntE`: `remCount` equals the
unbuilt count only if no slice counts a cell twice. -/

def CompNodup (st : Std.HashSet C3 × Array C3) : Prop :=
  st.2.toList.Nodup ∧ ∀ q ∈ st.2, st.1.contains q = true

theorem compIns_nodup {schem : Std.HashSet C3} {st : Std.HashSet C3 × Array C3} {n : C3}
    (h : CompNodup st) : CompNodup (compIns schem st n) := by
  obtain ⟨hnd, hincl⟩ := h
  unfold compIns
  by_cases hg : (schem.contains n && !st.1.contains n) = true
  · rw [if_pos hg]
    simp only [Bool.and_eq_true, Bool.not_eq_true'] at hg
    have hnotm : n ∉ st.2.toList := fun hm => by
      rw [hincl n (Array.mem_toList_iff.mp hm)] at hg
      exact absurd hg.2 (by simp)
    have hins : ∀ q : C3, (st.1.insert n).contains q = true ↔ n = q ∨ st.1.contains q = true := by
      intro q
      simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]
    refine ⟨?_, ?_⟩
    · rw [Array.toList_push]
      refine List.nodup_append.mpr ⟨hnd, List.nodup_singleton n, ?_⟩
      rintro a ha b hb rfl
      simp only [List.mem_singleton] at hb
      exact hnotm (hb ▸ ha)
    · intro q hq
      rcases Array.mem_push.mp hq with hq | rfl
      · exact (hins q).mpr (Or.inr (hincl q hq))
      · exact (hins q).mpr (Or.inl rfl)
  · rw [if_neg hg]
    exact ⟨hnd, hincl⟩

theorem foldl_compIns_nodup {schem : Std.HashSet C3} :
    ∀ (l : List C3) (st : Std.HashSet C3 × Array C3),
      CompNodup st → CompNodup (l.foldl (compIns schem) st) := by
  intro l
  induction l with
  | nil => intro st h; exact h
  | cons a t ih => intro st h; exact ih _ (compIns_nodup h)

theorem compAbsorb_nodup {schem : Std.HashSet C3} {q : C3} {st : Std.HashSet C3 × Array C3}
    (h : CompNodup st) : CompNodup (Conformance.compAbsorb schem q st) := by
  rw [compAbsorb_eq]
  exact foldl_compIns_nodup _ st h

theorem compScan_nodup {schem : Std.HashSet C3} :
    ∀ (fuel : ℕ) (seen : Std.HashSet C3) (comp : Array C3) (i : ℕ),
      CompNodup (seen, comp) → CompNodup (Conformance.compScan schem fuel seen comp i) := by
  intro fuel
  induction fuel with
  | zero => intro seen comp i h; exact h
  | succ f ih =>
    intro seen comp i h
    rw [Conformance.compScan]
    by_cases hlt : i < comp.size
    · rw [dif_pos hlt]
      have habs := compAbsorb_nodup (schem := schem) (q := comp[i]'hlt) h
      rcases hab : Conformance.compAbsorb schem (comp[i]'hlt) (seen, comp) with ⟨seen', comp'⟩
      rw [hab] at habs
      dsimp only
      exact ih seen' comp' (i + 1) habs
    · rw [dif_neg hlt]
      exact h

theorem compStep_nodup {schem : Std.HashSet C3} {fuel : ℕ} {st : CompSt} {c : C3}
    (h : ∀ j : ℕ, (st.fst[j]! : Array C3).toList.Nodup) (j : ℕ) :
    ((compStep schem fuel st c).fst[j]! : Array C3).toList.Nodup := by
  unfold compStep
  by_cases hs : st.snd.contains c = true
  · rw [if_pos hs]
    exact h j
  · rw [if_neg hs]
    change ((st.fst.push
        (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2)[j]! : Array C3).toList.Nodup
    by_cases h1 : j < st.fst.size
    · rw [getElem!_push_lt h1]
      exact h j
    · by_cases h2 : j = st.fst.size
      · subst h2
        rw [getElem!_push_eq]
        refine (compScan_nodup fuel _ _ 0 ⟨?_, ?_⟩).1
        · simp
        · intro q hq
          rw [show q = c from by simpa using hq]
          simp [Std.HashSet.contains_insert]
      · rw [getElem!_neg _ _ (by rw [Array.size_push]; omega)]
        rw [show (default : Array C3) = #[] from rfl]
        simp

theorem foldl_compStep_nodup {schem : Std.HashSet C3} {fuel : ℕ} :
    ∀ (l : List C3) (st : CompSt), (∀ j : ℕ, (st.fst[j]! : Array C3).toList.Nodup) →
      ∀ j : ℕ, ((l.foldl (compStep schem fuel) st).fst[j]! : Array C3).toList.Nodup := by
  intro l
  induction l with
  | nil => intro st h j; exact h j
  | cons a t ih => intro st h j; exact ih _ (compStep_nodup h) j

theorem components_nodup (cells : Array C3) (schem : Std.HashSet C3) (j : ℕ) :
    ((Conformance.components cells schem)[j]! : Array C3).toList.Nodup := by
  rw [components_eq]
  refine foldl_compStep_nodup _ _ (fun i => ?_) j
  rw [getElem!_neg _ _ (by simp)]
  rw [show (default : Array C3) = #[] from rfl]
  simp

/-! ### The slicer's facts at `mkWld`

`components` is seeded from the cell list and filtered by the schematic set, and at
`mkWld` those are the same cells — which is the one input hypothesis the invariant needs
(`mkWld_seed`). The level array is the components' first cells' levels, so `lvl` reads off
`components_lev` once the component is known nonempty. -/

theorem mkWld_seed (cells : Array C3) :
    ∀ c ∈ cells, (Conformance.mkWld cells).schem.contains c = true :=
  fun c hc => (mkWld_schem cells c).mpr (mem_SchemOf.mpr hc)

theorem mkWld_slices_sub (cells : Array C3) (j : ℕ) :
    ∀ q ∈ (Conformance.mkWld cells).slices[j]!,
      (Conformance.mkWld cells).schem.contains q = true := by
  rw [mkWld_slices]
  exact components_sub cells _ (mkWld_seed cells) j

theorem mkWld_slices_lev (cells : Array C3) (j : ℕ) :
    ∀ q ∈ (Conformance.mkWld cells).slices[j]!,
      q.y = ((Conformance.mkWld cells).slices[j]!)[0]!.y := by
  rw [mkWld_slices]
  exact components_lev cells _ (mkWld_seed cells) j

theorem mkWld_slices_ne (cells : Array C3) {j : ℕ}
    (hj : j < (Conformance.mkWld cells).slices.size) :
    0 < ((Conformance.mkWld cells).slices[j]!).size := by
  rw [mkWld_slices] at hj ⊢
  exact components_ne cells _ (mkWld_seed cells) j hj

theorem mkWld_slices_disj (cells : Array C3) {a b : ℕ} (hab : a ≠ b) :
    ∀ q ∈ (Conformance.mkWld cells).slices[a]!, q ∉ (Conformance.mkWld cells).slices[b]! := by
  rw [mkWld_slices]
  exact components_disj cells _ (mkWld_seed cells) a b hab

/-- **A slice array holds no cell twice.** The scan's `seen` guard is the dedup, and this
is what sharpens the counting invariant's `≤` into the exact count `OCntE`. -/
theorem mkWld_slices_nodup (cells : Array C3) (j : ℕ) :
    ((Conformance.mkWld cells).slices[j]! : Array C3).toList.Nodup := by
  rw [mkWld_slices]
  exact components_nodup cells _ j

theorem mkWld_lvl_size (cells : Array C3) :
    (Conformance.mkWld cells).lvl.size = (Conformance.mkWld cells).slices.size := by
  rw [mkWld_lvl, Array.size_map]

theorem mkWld_lvl_get (cells : Array C3) {j : ℕ}
    (hj : j < (Conformance.mkWld cells).slices.size) :
    (Conformance.mkWld cells).lvl[j]! = ((Conformance.mkWld cells).slices[j]!)[0]!.y := by
  rw [mkWld_lvl, getElem!_pos _ j (by rw [Array.size_map]; exact hj), Array.getElem_map,
    ← getElem!_pos _ j hj]

theorem mem_slices_of_mem_TofOf {cells : Array C3} {j : ℕ} {q : Pos}
    (hq : q ∈ TofOf (Conformance.mkWld cells) j) :
    ofPos q ∈ (Conformance.mkWld cells).slices[j]! :=
  mem_TofOf.mp (by simpa using hq)

theorem lt_size_of_mem_TofOf {cells : Array C3} {j : ℕ} {q : Pos}
    (hq : q ∈ TofOf (Conformance.mkWld cells) j) :
    j < (Conformance.mkWld cells).slices.size := by
  by_contra hge
  have hm := mem_slices_of_mem_TofOf hq
  rw [getElem!_neg (Conformance.mkWld cells).slices j hge] at hm
  rw [show (default : Array C3) = #[] from rfl] at hm
  simp at hm

/-- **`BandCorr.subT`, discharged.** -/
theorem mkWld_subT (cells : Array C3) (j : ℕ) :
    ∀ q ∈ TofOf (Conformance.mkWld cells) j, q ∈ SchemOf cells := by
  intro q hq
  have h := mkWld_slices_sub cells j _ (mem_slices_of_mem_TofOf hq)
  rw [mkWld_schem] at h
  simpa using h

/-- **`BandCorr.lvl`, discharged.** -/
theorem mkWld_lvl_of (cells : Array C3) (j : ℕ) :
    ∀ q ∈ TofOf (Conformance.mkWld cells) j, q.y = (Conformance.mkWld cells).lvl[j]! := by
  intro q hq
  rw [mkWld_lvl_get cells (lt_size_of_mem_TofOf hq)]
  exact mkWld_slices_lev cells j _ (mem_slices_of_mem_TofOf hq)

/-- **`hne`, discharged** — in range. A component always holds its seed. Out of range the
family is empty by `TofOf_empty`, which is why the charge row asks for disjointness rather
than nonemptiness: `charges_empty` covers the tail. -/
theorem mkWld_TofOf_nonempty (cells : Array C3) {j : ℕ}
    (hj : j < (Conformance.mkWld cells).slices.size) :
    (TofOf (Conformance.mkWld cells) j).Nonempty := by
  have h := mkWld_slices_ne cells hj
  refine ⟨toPos (((Conformance.mkWld cells).slices[j]!)[0]!), mem_TofOf.mpr ?_⟩
  rw [getElem!_pos _ 0 h]
  exact Array.getElem_mem h

/-- **`hinj`, discharged**, in the form the row consumes: distinct components share no
cell. Out of range both sides are empty, and empty is disjoint from everything, so this
needs no range guard at all. -/
theorem mkWld_TofOf_disj (cells : Array C3) {a b : ℕ} (hab : a ≠ b) :
    ∀ q ∈ TofOf (Conformance.mkWld cells) a, q ∉ TofOf (Conformance.mkWld cells) b := by
  intro q hqa hqb
  exact mkWld_slices_disj cells hab _ (mem_slices_of_mem_TofOf hqa)
    (mem_slices_of_mem_TofOf hqb)

/-- **The band correspondence, unconditionally**, at the world the checker builds and the
schematic and slice family it names. -/
theorem bandCorr_mkWld (cells : Array C3) :
    BandCorr (Conformance.mkWld cells) (SchemOf cells)
      ((List.range (Conformance.mkWld cells).slices.size).map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells)) :=
  bandCorr_of (mkWld_schem cells) (mkWld_pad cells) (mkWld_subT cells) (mkWld_lvl_of cells)

/-! ## Ingestion 4: the family identified

Round 9 stopped at "the checker's Boolean is the model's proposition at the checker's own
slice family" and recorded, as the honest limit, that identifying that family with
`theSlices` would need `compScan`'s fixed point — a *completeness* statement, where every
fact so far had been fuel-monotone soundness. This section pays that. The model's
`component schematic p` is `schematic.filter (ReflTransGen (sliceAdj schematic) p)`, an
inductive closure, which is the shape `floodScan_spec` and `bandScan_spec` already bridge;
what is new is only that the scan must be shown to have *finished*.

Two halves, and they are the two directions of the identification.

*Soundness* (`CompFix.conn`): every cell the scan pushes is one `sliceAdj` step from the
cell being scanned, so by induction everything in the component is `ReflTransGen`-reachable
from the seed. `compAbsorb` moves by `C3.side` and pushes only under `schem.contains`,
which is exactly `sliceAdj`'s two demands.

*Completeness* (`compScan_fix`'s second conjunct): at exit the component is closed under
schematic side-adjacency, which inverts `ReflTransGen`. This is where the fuel is spent.
The scan's index advances by one per step and the component is duplicate-free and
schematic, so it can never outgrow `schematic.card`; passing `schematic.card ≤ i + fuel`
therefore forces the scan to exit by exhausting its index rather than its fuel, and the
"processed prefix" invariant then covers the whole component.

Closure is a fact about the *outer* loop, not the scan alone: the scan only learns that a
schematic neighbour is in `seen`, and `seen` is the new component *plus* everything earlier
components took. Ruling out the second case is `OutFix.closed`'s own preservation step —
an earlier component containing a neighbour of this one would, being closed and
`sliceAdj`-symmetric, already contain this component's seed, contradicting the outer
loop's `continue` guard. -/

@[simp] theorem ofPos_side (p : Pos) (d : ℤ × ℤ) : ofPos (p.side d) = (ofPos p).side d := rfl

theorem compIns_mono {schem : Std.HashSet C3} {st : Std.HashSet C3 × Array C3} {n m : C3}
    (h : st.1.contains m = true) : (compIns schem st n).1.contains m = true := by
  unfold compIns
  split
  · simp [Std.HashSet.contains_insert, h]
  · exact h

theorem foldl_compIns_mono {schem : Std.HashSet C3} :
    ∀ (l : List C3) (st : Std.HashSet C3 × Array C3) (m : C3), st.1.contains m = true →
      (l.foldl (compIns schem) st).1.contains m = true := by
  intro l
  induction l with
  | nil => intro st m h; exact h
  | cons a t ih => intro st m h; exact ih _ m (compIns_mono h)

theorem compIns_self {schem : Std.HashSet C3} {st : Std.HashSet C3 × Array C3} {n : C3}
    (hn : schem.contains n = true) : (compIns schem st n).1.contains n = true := by
  unfold compIns
  by_cases hg : (schem.contains n && !st.1.contains n) = true
  · rw [if_pos hg]
    simp [Std.HashSet.contains_insert]
  · rw [if_neg hg]
    simp only [Bool.and_eq_true, Bool.not_eq_true', hn, true_and] at hg
    cases hc : st.1.contains n with
    | true => rfl
    | false => exact absurd hc hg

theorem foldl_compIns_hit {schem : Std.HashSet C3} :
    ∀ (l : List C3) (st : Std.HashSet C3 × Array C3) (n : C3), n ∈ l →
      schem.contains n = true → (l.foldl (compIns schem) st).1.contains n = true := by
  intro l
  induction l with
  | nil => intro st n hn; simp at hn
  | cons a t ih =>
    intro st n hn hs
    rcases List.mem_cons.mp hn with rfl | hn
    · exact foldl_compIns_mono t _ n (compIns_self hs)
    · exact ih _ n hn hs

theorem compIns_prefix (schem : Std.HashSet C3) (st : Std.HashSet C3 × Array C3) (n : C3) :
    ∃ t : List C3, (compIns schem st n).2.toList = st.2.toList ++ t := by
  unfold compIns
  split
  · exact ⟨[n], by simp⟩
  · exact ⟨[], by simp⟩

theorem foldl_compIns_prefix {schem : Std.HashSet C3} :
    ∀ (l : List C3) (st : Std.HashSet C3 × Array C3),
      ∃ t : List C3, (l.foldl (compIns schem) st).2.toList = st.2.toList ++ t := by
  intro l
  induction l with
  | nil => intro st; exact ⟨[], by simp⟩
  | cons a t ih =>
    intro st
    obtain ⟨t1, h1⟩ := compIns_prefix schem st a
    obtain ⟨t2, h2⟩ := ih (compIns schem st a)
    exact ⟨t1 ++ t2, by rw [List.foldl_cons, h2, h1, List.append_assoc]⟩

theorem prefix_getElem {A B : Array C3} {t : List C3} (h : B.toList = A.toList ++ t)
    (k : ℕ) (hk : k < A.size) (hk' : k < B.size) : B[k]'hk' = A[k]'hk := by
  have e1 : B[k]'hk' = B.toList[k]'(by simpa using hk') := (Array.getElem_toList _).symm
  have e2 : A[k]'hk = A.toList[k]'(by simpa using hk) := (Array.getElem_toList _).symm
  rw [e1, e2]
  simp only [h]
  exact List.getElem_append_left (by simpa using hk)

theorem prefix_size {A B : Array C3} {t : List C3} (h : B.toList = A.toList ++ t) :
    A.size ≤ B.size := by
  have : B.toList.length = A.toList.length + t.length := by rw [h, List.length_append]
  simpa using Nat.le.intro this.symm

/-! ### The scan's connectivity half

`CompFix` is a companion to `CompInv` rather than more fields on it: it needs the model
schematic and the seed as parameters, and keeping the two apart leaves round 9's slicer
row untouched. `seenEq` is the sharper form of `CompInv`'s `incl`/`oldsub` — `seen` is
*exactly* the outer loop's own seen set plus this component — and it is what turns the
scan's "the neighbour is in `seen`" into a two-case split at the outer loop. -/

structure CompFix (schem : Std.HashSet C3) (schematic : Finset Pos) (seed : C3)
    (old : Std.HashSet C3) (st : Std.HashSet C3 × Array C3) : Prop where
  sub : ∀ q ∈ st.2, schem.contains q = true
  conn : ∀ q ∈ st.2, Relation.ReflTransGen (sliceAdj schematic) (toPos seed) (toPos q)
  seenEq : ∀ q : C3, st.1.contains q = true ↔ old.contains q = true ∨ q ∈ st.2
  nd : st.2.toList.Nodup

theorem compIns_fix {schem : Std.HashSet C3} {schematic : Finset Pos}
    {seed : C3} {old : Std.HashSet C3} {st : Std.HashSet C3 × Array C3} {n : C3}
    (hn : schem.contains n = true →
      Relation.ReflTransGen (sliceAdj schematic) (toPos seed) (toPos n))
    (h : CompFix schem schematic seed old st) :
    CompFix schem schematic seed old (compIns schem st n) := by
  unfold compIns
  by_cases hg : (schem.contains n && !st.1.contains n) = true
  · rw [if_pos hg]
    simp only [Bool.and_eq_true, Bool.not_eq_true'] at hg
    obtain ⟨hsn, hns⟩ := hg
    have hnc : n ∉ st.2 := by
      intro hm
      rw [(h.seenEq n).mpr (Or.inr hm)] at hns
      exact absurd hns (by simp)
    have hins : ∀ m : C3, (st.1.insert n).contains m = true ↔ n = m ∨ st.1.contains m = true := by
      intro m
      simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro q hq
      rcases Array.mem_push.mp hq with hq | rfl
      · exact h.sub q hq
      · exact hsn
    · intro q hq
      rcases Array.mem_push.mp hq with hq | rfl
      · exact h.conn q hq
      · exact hn hsn
    · intro m
      rw [hins m, Array.mem_push]
      constructor
      · rintro (rfl | hm)
        · exact Or.inr (Or.inr rfl)
        · rcases (h.seenEq m).mp hm with hm | hm
          · exact Or.inl hm
          · exact Or.inr (Or.inl hm)
      · rintro (hm | hm | rfl)
        · exact Or.inr ((h.seenEq m).mpr (Or.inl hm))
        · exact Or.inr ((h.seenEq m).mpr (Or.inr hm))
        · exact Or.inl rfl
    · rw [Array.toList_push, List.nodup_append]
      refine ⟨h.nd, List.nodup_singleton n, ?_⟩
      intro a ha b hb
      rw [List.mem_singleton] at hb
      subst hb
      intro hab
      exact hnc (Array.mem_toList_iff.mp (hab ▸ ha))
  · rw [if_neg hg]
    exact h

theorem foldl_compIns_fix {schem : Std.HashSet C3} {schematic : Finset Pos}
    {seed : C3} {old : Std.HashSet C3} :
    ∀ (l : List C3) (st : Std.HashSet C3 × Array C3),
      (∀ n ∈ l, schem.contains n = true →
        Relation.ReflTransGen (sliceAdj schematic) (toPos seed) (toPos n)) →
      CompFix schem schematic seed old st →
      CompFix schem schematic seed old (l.foldl (compIns schem) st) := by
  intro l
  induction l with
  | nil => intro st _ h; exact h
  | cons a t ih =>
    intro st hl h
    exact ih _ (fun n hn => hl n (List.mem_cons_of_mem _ hn))
      (compIns_fix (hl a (List.mem_cons_self ..)) h)

theorem compAbsorb_fix {schem : Std.HashSet C3} {schematic : Finset Pos}
    (hschem : ∀ q : C3, schem.contains q = true ↔ toPos q ∈ schematic)
    {seed : C3} {old : Std.HashSet C3} {st : Std.HashSet C3 × Array C3} {q : C3}
    (hq : q ∈ st.2) (h : CompFix schem schematic seed old st) :
    CompFix schem schematic seed old (Conformance.compAbsorb schem q st) := by
  rw [compAbsorb_eq]
  refine foldl_compIns_fix _ st ?_ h
  intro n hn hsn
  simp only [List.mem_map] at hn
  obtain ⟨d, hd, rfl⟩ := hn
  refine (h.conn q hq).tail ⟨(hschem _).mp hsn, d, ?_, ?_⟩
  · rw [← dirs_eq]; exact hd
  · simp

theorem compScan_seen_mono {schem : Std.HashSet C3} :
    ∀ (fuel : ℕ) (seen : Std.HashSet C3) (comp : Array C3) (i : ℕ) (m : C3),
      seen.contains m = true →
      (Conformance.compScan schem fuel seen comp i).1.contains m = true := by
  intro fuel
  induction fuel with
  | zero => intro seen comp i m h; exact h
  | succ f ih =>
    intro seen comp i m h
    rw [Conformance.compScan]
    by_cases hlt : i < comp.size
    · rw [dif_pos hlt]
      rcases hab : Conformance.compAbsorb schem (comp[i]'hlt) (seen, comp) with ⟨seen', comp'⟩
      dsimp only
      refine ih seen' comp' (i + 1) m ?_
      have : (Conformance.compAbsorb schem (comp[i]'hlt) (seen, comp)).1.contains m = true := by
        rw [compAbsorb_eq]
        exact foldl_compIns_mono _ (seen, comp) m h
      rw [hab] at this
      exact this
    · rw [dif_neg hlt]
      exact h

/-- A duplicate-free array of schematic cells injects into the schematic. -/
theorem array_size_le_card {A : Array C3} {schematic : Finset Pos}
    (hnd : A.toList.Nodup) (hsub : ∀ q ∈ A, toPos q ∈ schematic) : A.size ≤ schematic.card := by
  have hnd' : (A.toList.map toPos).Nodup := hnd.map toPos_injective
  have hsub' : (A.toList.map toPos).toFinset ⊆ schematic := by
    intro x hx
    simp only [List.mem_toFinset, List.mem_map, Array.mem_toList_iff] at hx
    obtain ⟨c, hc, rfl⟩ := hx
    exact hsub c hc
  have := Finset.card_le_card hsub'
  rw [List.toFinset_card_of_nodup hnd', List.length_map] at this
  simpa using this

/-! ### The fixed point

The first use of `compScan`'s fuel. Everything round 9 proved about the slicer was
preserved at every fuel, exhaustion included; closure is not, and needs the scan to have
run out of *index* rather than fuel. `array_size_le_card` is the bound that makes that
happen: a duplicate-free array of schematic cells injects into the schematic. -/

theorem compScan_sat_of_proc {schem seen : Std.HashSet C3} {comp : Array C3} {i : ℕ}
    (hproc : ∀ (k : ℕ) (hk : k < comp.size), k < i → ∀ d ∈ Conformance.dirs,
      schem.contains ((comp[k]'hk).side d) = true →
      seen.contains ((comp[k]'hk).side d) = true)
    (hle : comp.size ≤ i) :
    ∀ q ∈ comp, ∀ d ∈ Conformance.dirs, schem.contains (q.side d) = true →
      seen.contains (q.side d) = true := by
  intro q hq d hd hs
  obtain ⟨k, hk, rfl⟩ := Array.mem_iff_getElem.mp hq
  exact hproc k hk (by omega) d hd hs

theorem compScan_fix {schem : Std.HashSet C3} {schematic : Finset Pos}
    (hschem : ∀ q : C3, schem.contains q = true ↔ toPos q ∈ schematic)
    {seed : C3} {old : Std.HashSet C3} :
    ∀ (fuel : ℕ) (seen : Std.HashSet C3) (comp : Array C3) (i : ℕ),
      CompFix schem schematic seed old (seen, comp) →
      (∀ (k : ℕ) (hk : k < comp.size), k < i → ∀ d ∈ Conformance.dirs,
        schem.contains ((comp[k]'hk).side d) = true →
        seen.contains ((comp[k]'hk).side d) = true) →
      schematic.card ≤ i + fuel →
      CompFix schem schematic seed old (Conformance.compScan schem fuel seen comp i) ∧
      (∀ q ∈ (Conformance.compScan schem fuel seen comp i).2, ∀ d ∈ Conformance.dirs,
        schem.contains (q.side d) = true →
        (Conformance.compScan schem fuel seen comp i).1.contains (q.side d) = true) := by
  intro fuel
  induction fuel with
  | zero =>
    intro seen comp i hfix hproc hfuel
    have hcard : comp.size ≤ schematic.card :=
      array_size_le_card hfix.nd (fun q hq => (hschem q).mp (hfix.sub q hq))
    exact ⟨hfix, compScan_sat_of_proc (seen := seen) (comp := comp) hproc (by omega)⟩
  | succ f ih =>
    intro seen comp i hfix hproc hfuel
    rw [Conformance.compScan]
    by_cases hlt : i < comp.size
    · rw [dif_pos hlt]
      have hmem : comp[i]'hlt ∈ comp := Array.getElem_mem hlt
      have hfix' := compAbsorb_fix hschem hmem hfix
      obtain ⟨t, hpre0⟩ :=
        foldl_compIns_prefix (schem := schem)
          (Conformance.dirs.map ((comp[i]'hlt).side ·)) (seen, comp)
      have hpre : (Conformance.compAbsorb schem (comp[i]'hlt) (seen, comp)).2.toList
          = comp.toList ++ t := by rw [compAbsorb_eq]; exact hpre0
      have hmono : ∀ m : C3, seen.contains m = true →
          (Conformance.compAbsorb schem (comp[i]'hlt) (seen, comp)).1.contains m = true := by
        intro m hm
        rw [compAbsorb_eq]
        exact foldl_compIns_mono _ (seen, comp) m hm
      have hhit : ∀ d ∈ Conformance.dirs, schem.contains ((comp[i]'hlt).side d) = true →
          (Conformance.compAbsorb schem (comp[i]'hlt) (seen, comp)).1.contains
            ((comp[i]'hlt).side d) = true := by
        intro d hd hs
        rw [compAbsorb_eq]
        exact foldl_compIns_hit _ (seen, comp) _ (List.mem_map_of_mem hd) hs
      rcases hab : Conformance.compAbsorb schem (comp[i]'hlt) (seen, comp) with ⟨seen', comp'⟩
      simp only [hab] at hfix' hpre hmono hhit
      dsimp only
      refine ih seen' comp' (i + 1) hfix' ?_ (by omega)
      intro k hk hki d hd hs
      have hkc : k < comp.size := by omega
      have heq : comp'[k]'hk = comp[k]'hkc := prefix_getElem hpre k hkc hk
      rw [heq] at hs ⊢
      by_cases hki2 : k < i
      · exact hmono _ (hproc k hkc hki2 d hd hs)
      · have : k = i := by omega
        subst this
        exact hhit d hd hs
    · rw [dif_neg hlt]
      have hcard : comp.size ≤ schematic.card :=
        array_size_le_card hfix.nd (fun q hq => (hschem q).mp (hfix.sub q hq))
      exact ⟨hfix, compScan_sat_of_proc (seen := seen) (comp := comp) hproc (by omega)⟩

/-! ### The outer loop's closure

`OutFix.seenUnion` is the bookkeeping that makes the two-case split decidable: `seen` is
exactly the union of the components emitted so far. `closed_rtg` is the inversion — a
`sliceAdj` chain out of a closed array stays inside it — and it is used twice: once here,
to derive the contradiction that rules out a neighbour belonging to an earlier component,
and once below, for the `⊇` half of the identification. -/

theorem compAbsorb_size_mono (schem : Std.HashSet C3) (q : C3)
    (st : Std.HashSet C3 × Array C3) :
    st.2.size ≤ (Conformance.compAbsorb schem q st).2.size := by
  rw [compAbsorb_eq]
  obtain ⟨t, h⟩ := foldl_compIns_prefix (schem := schem) _ st
  exact prefix_size h

theorem compScan_size_mono {schem : Std.HashSet C3} :
    ∀ (fuel : ℕ) (seen : Std.HashSet C3) (comp : Array C3) (i : ℕ),
      comp.size ≤ (Conformance.compScan schem fuel seen comp i).2.size := by
  intro fuel
  induction fuel with
  | zero => intro seen comp i; exact le_refl _
  | succ f ih =>
    intro seen comp i
    rw [Conformance.compScan]
    by_cases hlt : i < comp.size
    · rw [dif_pos hlt]
      have h1 := compAbsorb_size_mono schem (comp[i]'hlt) (seen, comp)
      rcases hab : Conformance.compAbsorb schem (comp[i]'hlt) (seen, comp) with ⟨seen', comp'⟩
      simp only [hab] at h1
      dsimp only
      exact le_trans h1 (ih seen' comp' (i + 1))
    · rw [dif_neg hlt]

theorem closed_rtg {schem : Std.HashSet C3} {schematic : Finset Pos} {A : Array C3}
    (hschem : ∀ q : C3, schem.contains q = true ↔ toPos q ∈ schematic)
    (hclosed : ∀ q ∈ A, ∀ d ∈ Conformance.dirs, schem.contains (q.side d) = true →
      (q.side d) ∈ A)
    {n : C3} (hn : n ∈ A) :
    ∀ x, Relation.ReflTransGen (sliceAdj schematic) (toPos n) x → ofPos x ∈ A := by
  intro x hx
  induction hx with
  | refl => simpa using hn
  | tail hchain hstep ih =>
    obtain ⟨hz, d, hd, rfl⟩ := hstep
    refine hclosed _ ih d (by rw [dirs_eq]; exact hd) ?_
    rw [hschem]
    simpa using hz

structure OutFix (schem : Std.HashSet C3) (schematic : Finset Pos) (st : CompSt) : Prop where
  seenUnion : ∀ q : C3, st.snd.contains q = true ↔ ∃ j, j < st.fst.size ∧ q ∈ st.fst[j]!
  connj : ∀ (j : ℕ), ∀ q ∈ st.fst[j]!, Relation.ReflTransGen (sliceAdj schematic)
    (toPos ((st.fst[j]!)[0]!)) (toPos q)
  closed : ∀ (j : ℕ), ∀ q ∈ st.fst[j]!, ∀ d ∈ Conformance.dirs,
    schem.contains (q.side d) = true → (q.side d) ∈ st.fst[j]!

theorem compStep_fix {schem : Std.HashSet C3} {schematic : Finset Pos}
    (hschem : ∀ q : C3, schem.contains q = true ↔ toPos q ∈ schematic)
    {fuel : ℕ} (hfuel : schematic.card ≤ fuel) {st : CompSt} {c : C3}
    (hc : schem.contains c = true) (h : OutFix schem schematic st) :
    OutFix schem schematic (compStep schem fuel st c) := by
  unfold compStep
  by_cases hs : st.snd.contains c = true
  · rw [if_pos hs]
    exact h
  · rw [if_neg hs]
    have hsf : st.snd.contains c = false := bool_of_not hs
    have hcs : toPos c ∈ schematic := (hschem c).mp hc
    have hinit : CompFix schem schematic c st.snd (st.snd.insert c, #[c]) := by
      refine ⟨?_, ?_, ?_, ?_⟩
      · intro q hq; rw [show q = c from by simpa using hq]; exact hc
      · intro q hq; rw [show q = c from by simpa using hq]
      · intro m
        simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]
        constructor
        · rintro (rfl | hm)
          · exact Or.inr (by simp)
          · exact Or.inl hm
        · rintro (hm | hm)
          · exact Or.inr hm
          · refine Or.inl ?_
            have hmc : m = c := by simpa using hm
            exact hmc.symm
      · simp
    have hproc0 : ∀ (k : ℕ) (hk : k < (#[c] : Array C3).size), k < 0 →
        ∀ d ∈ Conformance.dirs,
        schem.contains (((#[c] : Array C3)[k]'hk).side d) = true →
        (st.snd.insert c).contains (((#[c] : Array C3)[k]'hk).side d) = true :=
      fun k _ hk0 => absurd hk0 (Nat.not_lt_zero k)
    have hf0 : schematic.card ≤ 0 + fuel := by omega
    obtain ⟨hfx, hnbr⟩ :=
      compScan_fix hschem fuel (st.snd.insert c) #[c] 0 hinit hproc0 hf0
    have hne0 : 0 < (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2.size :=
      compScan_size_mono (schem := schem) fuel (st.snd.insert c) #[c] 0
    have h0 : (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2[0]!
        ∈ (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2 := by
      rw [getElem!_pos _ 0 hne0]
      exact Array.getElem_mem hne0
    have hback : Relation.ReflTransGen (sliceAdj schematic)
        (toPos ((Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2[0]!)) (toPos c) :=
      sliceAdj_rtg_symm hcs (hfx.conn _ h0)
    have hkey : ∀ q ∈ (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2,
        ∀ d ∈ Conformance.dirs, schem.contains (q.side d) = true →
        (q.side d) ∈ (Conformance.compScan schem fuel (st.snd.insert c) #[c] 0).2 := by
      intro q hq d hd hsd
      rcases (hfx.seenEq _).mp (hnbr q hq d hd hsd) with hold | hin
      · exfalso
        obtain ⟨j0, hj0, hmem0⟩ := (h.seenUnion _).mp hold
        have hchain : Relation.ReflTransGen (sliceAdj schematic) (toPos (q.side d)) (toPos c) :=
          sliceAdj_rtg_symm hcs
            ((hfx.conn q hq).tail ⟨(hschem _).mp hsd, d, by rw [← dirs_eq]; exact hd, by simp⟩)
        have := closed_rtg hschem (h.closed j0) hmem0 (toPos c) hchain
        rw [ofPos_toPos] at this
        rw [(h.seenUnion c).mpr ⟨j0, hj0, this⟩] at hsf
        exact absurd hsf (by simp)
      · exact hin
    refine ⟨?_, ?_, ?_⟩
    · intro q
      dsimp only
      rw [(hfx.seenEq q)]
      constructor
      · rintro (hq | hq)
        · obtain ⟨j0, hj0, hm0⟩ := (h.seenUnion q).mp hq
          exact ⟨j0, by rw [Array.size_push]; omega, by rw [getElem!_push_lt hj0]; exact hm0⟩
        · exact ⟨st.fst.size, by rw [Array.size_push]; omega, by rw [getElem!_push_eq]; exact hq⟩
      · rintro ⟨j0, hj0, hm0⟩
        rw [Array.size_push] at hj0
        by_cases h1 : j0 < st.fst.size
        · rw [getElem!_push_lt h1] at hm0
          exact Or.inl ((h.seenUnion q).mpr ⟨j0, h1, hm0⟩)
        · have : j0 = st.fst.size := by omega
          subst this
          rw [getElem!_push_eq] at hm0
          exact Or.inr hm0
    · intro j q hq
      dsimp only at hq ⊢
      by_cases h1 : j < st.fst.size
      · rw [getElem!_push_lt h1] at hq ⊢
        exact h.connj j q hq
      · by_cases h2 : j = st.fst.size
        · subst h2
          rw [getElem!_push_eq] at hq ⊢
          exact hback.trans (hfx.conn q hq)
        · rw [getElem!_neg _ _ (by rw [Array.size_push]; omega)] at hq
          exact absurd hq (not_mem_default q)
    · intro j q hq d hd hsd
      dsimp only at hq ⊢
      by_cases h1 : j < st.fst.size
      · rw [getElem!_push_lt h1] at hq ⊢
        exact h.closed j q hq d hd hsd
      · by_cases h2 : j = st.fst.size
        · subst h2
          rw [getElem!_push_eq] at hq ⊢
          exact hkey q hq d hd hsd
        · rw [getElem!_neg _ _ (by rw [Array.size_push]; omega)] at hq
          exact absurd hq (not_mem_default q)

/-! ### What the slicer computes

Coverage closes the loop: the outer pass visits every cell of the input, so every cell is
seen, and `seenUnion` places it in some emitted component. -/

theorem foldl_compStep_fix {schem : Std.HashSet C3} {schematic : Finset Pos}
    (hschem : ∀ q : C3, schem.contains q = true ↔ toPos q ∈ schematic)
    {fuel : ℕ} (hfuel : schematic.card ≤ fuel) :
    ∀ (l : List C3) (st : CompSt), (∀ c ∈ l, schem.contains c = true) →
      OutFix schem schematic st → OutFix schem schematic (l.foldl (compStep schem fuel) st) := by
  intro l
  induction l with
  | nil => intro st _ h; exact h
  | cons a t ih =>
    intro st hl h
    exact ih _ (fun c hc => hl c (List.mem_cons_of_mem _ hc))
      (compStep_fix hschem hfuel (hl a (List.mem_cons_self ..)) h)

theorem outFix_init (schem : Std.HashSet C3) (schematic : Finset Pos) :
    OutFix schem schematic (⟨#[], ∅⟩ : CompSt) := by
  have hemp : ∀ j : ℕ, ∀ q : C3, q ∉ (#[] : Array (Array C3))[j]! := by
    intro j q
    rw [getElem!_neg _ _ (by simp)]
    exact not_mem_default q
  refine ⟨?_, fun j q hq => absurd hq (hemp j q), fun j q hq => absurd hq (hemp j q)⟩
  intro q
  constructor
  · intro h; simp at h
  · rintro ⟨j, hj, -⟩; simp at hj

theorem compStep_seen_mono {schem : Std.HashSet C3} {fuel : ℕ} {st : CompSt} {c m : C3}
    (h : st.snd.contains m = true) : (compStep schem fuel st c).snd.contains m = true := by
  unfold compStep
  split
  · exact h
  · exact compScan_seen_mono fuel _ _ 0 m (by simp [Std.HashSet.contains_insert, h])

theorem compStep_self {schem : Std.HashSet C3} {fuel : ℕ} {st : CompSt} {c : C3} :
    (compStep schem fuel st c).snd.contains c = true := by
  unfold compStep
  by_cases hs : st.snd.contains c = true
  · rw [if_pos hs]; exact hs
  · rw [if_neg hs]
    exact compScan_seen_mono fuel _ _ 0 c (by simp [Std.HashSet.contains_insert])

theorem foldl_compStep_seen_mono {schem : Std.HashSet C3} {fuel : ℕ} :
    ∀ (l : List C3) (st : CompSt) (m : C3), st.snd.contains m = true →
      (l.foldl (compStep schem fuel) st).snd.contains m = true := by
  intro l
  induction l with
  | nil => intro st m h; exact h
  | cons a t ih => intro st m h; exact ih _ m (compStep_seen_mono h)

theorem foldl_compStep_covered {schem : Std.HashSet C3} {fuel : ℕ} :
    ∀ (l : List C3) (st : CompSt) (c : C3), c ∈ l →
      (l.foldl (compStep schem fuel) st).snd.contains c = true := by
  intro l
  induction l with
  | nil => intro st c hc; simp at hc
  | cons a t ih =>
    intro st c hc
    rcases List.mem_cons.mp hc with rfl | hc
    · exact foldl_compStep_seen_mono t _ c compStep_self
    · exact ih _ c hc

theorem components_fix (cells : Array C3) (schem : Std.HashSet C3) (schematic : Finset Pos)
    (hschem : ∀ q : C3, schem.contains q = true ↔ toPos q ∈ schematic)
    (hfuel : schematic.card ≤ schem.size + cells.size + 1)
    (hseed : ∀ c ∈ cells, schem.contains c = true) :
    OutFix schem schematic
      (cells.toList.foldl (compStep schem (schem.size + cells.size + 1)) ⟨#[], ∅⟩) :=
  foldl_compStep_fix hschem hfuel _ _ (fun c hc => hseed c (Array.mem_toList_iff.mp hc))
    (outFix_init schem schematic)

theorem components_connj (cells : Array C3) (schem : Std.HashSet C3) (schematic : Finset Pos)
    (hschem : ∀ q : C3, schem.contains q = true ↔ toPos q ∈ schematic)
    (hfuel : schematic.card ≤ schem.size + cells.size + 1)
    (hseed : ∀ c ∈ cells, schem.contains c = true) (j : ℕ) :
    ∀ q ∈ (Conformance.components cells schem)[j]!,
      Relation.ReflTransGen (sliceAdj schematic)
        (toPos (((Conformance.components cells schem)[j]!)[0]!)) (toPos q) := by
  rw [components_eq]
  exact (components_fix cells schem schematic hschem hfuel hseed).connj j

theorem components_closed (cells : Array C3) (schem : Std.HashSet C3) (schematic : Finset Pos)
    (hschem : ∀ q : C3, schem.contains q = true ↔ toPos q ∈ schematic)
    (hfuel : schematic.card ≤ schem.size + cells.size + 1)
    (hseed : ∀ c ∈ cells, schem.contains c = true) (j : ℕ) :
    ∀ q ∈ (Conformance.components cells schem)[j]!, ∀ d ∈ Conformance.dirs,
      schem.contains (q.side d) = true → (q.side d) ∈ (Conformance.components cells schem)[j]! := by
  rw [components_eq]
  exact (components_fix cells schem schematic hschem hfuel hseed).closed j

theorem components_covered (cells : Array C3) (schem : Std.HashSet C3) (schematic : Finset Pos)
    (hschem : ∀ q : C3, schem.contains q = true ↔ toPos q ∈ schematic)
    (hfuel : schematic.card ≤ schem.size + cells.size + 1)
    (hseed : ∀ c ∈ cells, schem.contains c = true) {c : C3} (hc : c ∈ cells) :
    ∃ j, j < (Conformance.components cells schem).size ∧
      c ∈ (Conformance.components cells schem)[j]! := by
  have hseen := foldl_compStep_covered (schem := schem)
    (fuel := schem.size + cells.size + 1) cells.toList ⟨#[], ∅⟩ c (Array.mem_toList_iff.mpr hc)
  have h := ((components_fix cells schem schematic hschem hfuel hseed).seenUnion c).mp hseen
  rw [components_eq]
  exact h

/-! ### The identification

`TofOf w j` is the component through its own seed, and the emitted family is `theSlices`
up to order. Both directions of `mem_theSlices_iff` run through
`component_eq_of_mem` (`Progress.lean`): a component is named by any of its members, so
the model's per-cell components collapse onto the checker's per-index ones. -/

theorem schemOf_card_le (cells : Array C3) : (SchemOf cells).card ≤ cells.size := by
  have h := List.toFinset_card_le (cells.toList.map toPos)
  simpa [SchemOf] using h

theorem mkWld_fuel (cells : Array C3) :
    (SchemOf cells).card ≤ (Conformance.mkWld cells).schem.size + cells.size + 1 :=
  le_trans (schemOf_card_le cells) (by omega)

theorem mkWld_slices_connj (cells : Array C3) (j : ℕ) :
    ∀ q ∈ (Conformance.mkWld cells).slices[j]!,
      Relation.ReflTransGen (sliceAdj (SchemOf cells))
        (toPos (((Conformance.mkWld cells).slices[j]!)[0]!)) (toPos q) := by
  rw [mkWld_slices]
  exact components_connj cells _ (SchemOf cells) (mkWld_schem cells) (mkWld_fuel cells)
    (mkWld_seed cells) j

theorem mkWld_slices_closed (cells : Array C3) (j : ℕ) :
    ∀ q ∈ (Conformance.mkWld cells).slices[j]!, ∀ d ∈ Conformance.dirs,
      (Conformance.mkWld cells).schem.contains (q.side d) = true →
        (q.side d) ∈ (Conformance.mkWld cells).slices[j]! := by
  rw [mkWld_slices]
  exact components_closed cells _ (SchemOf cells) (mkWld_schem cells) (mkWld_fuel cells)
    (mkWld_seed cells) j

theorem mkWld_slices_covered (cells : Array C3) {c : C3} (hc : c ∈ cells) :
    ∃ j, j < (Conformance.mkWld cells).slices.size ∧ c ∈ (Conformance.mkWld cells).slices[j]! := by
  rw [mkWld_slices]
  exact components_covered cells _ (SchemOf cells) (mkWld_schem cells) (mkWld_fuel cells)
    (mkWld_seed cells) hc

theorem mkWld_seedOf_mem (cells : Array C3) {j : ℕ}
    (hj : j < (Conformance.mkWld cells).slices.size) :
    ((Conformance.mkWld cells).slices[j]!)[0]! ∈ (Conformance.mkWld cells).slices[j]! := by
  rw [getElem!_pos _ 0 (mkWld_slices_ne cells hj)]
  exact Array.getElem_mem (mkWld_slices_ne cells hj)

/-- **Per-slice identification.** -/
theorem TofOf_eq_component (cells : Array C3) {j : ℕ}
    (hj : j < (Conformance.mkWld cells).slices.size) :
    TofOf (Conformance.mkWld cells) j
      = component (SchemOf cells) (toPos (((Conformance.mkWld cells).slices[j]!)[0]!)) := by
  ext q
  rw [mem_component]
  constructor
  · intro hq
    refine ⟨mkWld_subT cells j q hq, ?_⟩
    have h := mkWld_slices_connj cells j _ (mem_slices_of_mem_TofOf hq)
    simpa using h
  · rintro ⟨-, hchain⟩
    have h := closed_rtg (mkWld_schem cells) (mkWld_slices_closed cells j)
      (mkWld_seedOf_mem cells hj) q hchain
    have := mem_TofOf (w := Conformance.mkWld cells) (j := j) (c := ofPos q)
    rw [toPos_ofPos] at this
    exact this.mpr h

theorem toPos_seed_mem_SchemOf (cells : Array C3) {j : ℕ}
    (hj : j < (Conformance.mkWld cells).slices.size) :
    toPos (((Conformance.mkWld cells).slices[j]!)[0]!) ∈ SchemOf cells :=
  mkWld_subT cells j _ (mem_TofOf.mpr (mkWld_seedOf_mem cells hj))

/-- **The family, identified.** -/
theorem mem_theSlices_iff (cells : Array C3) (S : Finset Pos) :
    S ∈ theSlices (SchemOf cells) ↔
      ∃ j, j < (Conformance.mkWld cells).slices.size ∧ S = TofOf (Conformance.mkWld cells) j := by
  constructor
  · intro hS
    obtain ⟨p, hp, rfl⟩ := mem_theSlices.mp hS
    obtain ⟨c, hc, rfl⟩ := exists_of_mem_SchemOf hp
    obtain ⟨j, hj, hcj⟩ := mkWld_slices_covered cells hc
    refine ⟨j, hj, ?_⟩
    rw [TofOf_eq_component cells hj]
    refine component_eq_of_mem ?_ (toPos_seed_mem_SchemOf cells hj)
    rw [← TofOf_eq_component cells hj]
    exact mem_TofOf.mpr hcj
  · rintro ⟨j, hj, rfl⟩
    rw [TofOf_eq_component cells hj]
    exact mem_theSlices.mpr ⟨_, toPos_seed_mem_SchemOf cells hj, rfl⟩

theorem TofOf_nodup_map (cells : Array C3) :
    ((List.range (Conformance.mkWld cells).slices.size).map
      (TofOf (Conformance.mkWld cells))).Nodup := by
  refine List.Nodup.map_on ?_ List.nodup_range
  intro a ha b hb hab
  by_contra hne
  obtain ⟨q, hq⟩ := mkWld_TofOf_nonempty cells (List.mem_range.mp ha)
  exact mkWld_TofOf_disj cells hne q hq (hab ▸ hq)

/-- **The family, as a list.** -/
theorem theSlices_perm (cells : Array C3) :
    (theSlices (SchemOf cells)).Perm
      ((List.range (Conformance.mkWld cells).slices.size).map
        (TofOf (Conformance.mkWld cells))) := by
  refine (List.perm_ext_iff_of_nodup (Finset.nodup_toList _) (TofOf_nodup_map cells)).mpr ?_
  intro S
  constructor
  · intro hS
    obtain ⟨j, hj, rfl⟩ := (mem_theSlices_iff cells S).mp hS
    exact List.mem_map.mpr ⟨j, List.mem_range.mpr hj, rfl⟩
  · intro hS
    obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hS
    exact (mem_theSlices_iff cells _).mpr ⟨j, List.mem_range.mp hj, rfl⟩

/-! ### The payoff

`theSlices_conn`, `theSlices_disj`, `theSlices_cover`, `theSlices_good_of_bottom`,
`theSlices_rkP`, `theSlices_rkL` — the entire premise stack `BraidSched.init` and
`braid_buildable_on_foot` consume (`Braid.lean:15398`) — are proven *about* `theSlices`.
`theSlices_perm` transports all of them to the checker's own list, and the two corollaries
below are the pattern: a `∀ S ∈ …` premise goes through `mem_theSlices_iff` alone, a
`List.Pairwise` or a `≠ []` needs the permutation. (The briefing's claim that membership
suffices for everything is not quite right: `theSlices_disj` is a `List.Pairwise` and
`BraidSched.init` also takes `hne : theSlices schematic ≠ []`. Both are list-shaped, and
both are why the permutation was worth taking.)

What the end-theorem round still owes, and this round does not touch: the two exteriors.
`ExtOf w` is the complement of the open padded box, `extOf schematic` is "strictly beyond
the schematic's bounds in some direction". `mkWld`'s two-cell padding puts the former's
boundary ring inside the latter, but the latter is strictly larger — a column one step
outside the schematic's x-range but well inside the padded box is `extOf` and not
`ExtOf` — so the ledger rows proved here at `ExtOf` and the strategy theorems stated at
`extOf` are still two different statements. That reconciliation, not the slice family, is
now the gap. -/

theorem mkWld_sliceConn (cells : Array C3) {j : ℕ}
    (hj : j < (Conformance.mkWld cells).slices.size) :
    SliceConn (TofOf (Conformance.mkWld cells) j) :=
  theSlices_conn _ ((mem_theSlices_iff cells _).mpr ⟨j, hj, rfl⟩)

theorem mkWld_pairwise_disjoint (cells : Array C3) :
    ((List.range (Conformance.mkWld cells).slices.size).map
      (TofOf (Conformance.mkWld cells))).Pairwise (fun A B => Disjoint A B) :=
  ((theSlices_perm cells).pairwise_iff (fun {_ _} h => h.symm)).mp theSlices_disj

/-! ## The charge row, unconditionally

The roster is spent. What the three ingestion jobs buy is that the charge row's remaining
hypotheses are now *theorems about the checker's own ingestion*, so the headline rows can
be restated with nothing assumed but `i < slices.size` — the slice being placed exists,
which is a fact about the trace and not about the bridge, and the one place a range guard
survives (the band registry only carries the levels some slice put there, so at a
nonexistent `i` the checker reads an empty registry and the model an empty slice; both
answer "eligible", but by different routes and the equality would need its own argument). -/

theorem hbands_mkWld (cells : Array C3) {i : ℕ}
    (hi : i < (Conformance.mkWld cells).slices.size) (y : ℤ)
    (hy : y = (Conformance.mkWld cells).lvl[i]! ∨ y = (Conformance.mkWld cells).lvl[i]! - 1) :
    (Conformance.mkData (Conformance.mkWld cells)).bands.get? y
      = some (Conformance.mkBand (Conformance.mkWld cells) y) := by
  refine mkData_bands _ (by rw [mkWld_lvl_size]; exact hi) ?_
  rcases hy with rfl | rfl
  · exact Or.inr (Or.inl rfl)
  · exact Or.inl rfl

theorem hleaves_mkWld (cells : Array C3) (y : ℤ) (k : ℕ)
    (hk : (Conformance.mkWld cells).lvl[k]! = y - 1) :
    (Conformance.mkData (Conformance.mkWld cells)).leaves.get? (y, k)
      = Conformance.leaveRankOf (Conformance.mkWld cells)
          (Conformance.mkBand (Conformance.mkWld cells) y) y k := by
  by_cases hks : k < (Conformance.mkWld cells).slices.size
  · have hy : y = (Conformance.mkWld cells).lvl[k]! + 1 := by omega
    subst hy
    exact mkData_leaves_in _ hks (by rw [mkWld_lvl_size]; exact hks)
  · have hge : (Conformance.mkWld cells).slices.size ≤ k := by omega
    rw [mkData_leaves_out _ hge y]
    cases hl : Conformance.leaveRankOf (Conformance.mkWld cells)
        (Conformance.mkBand (Conformance.mkWld cells) y) y k with
    | none => rfl
    | some e =>
      exact absurd ((TofOf_empty hge) ▸
        (leaveRankOf_mkBand_iff (bandCorr_mkWld cells)).mp hl) hasLeaveRank_empty

/-- **`hasPeel ↔ HasPeel` at the checker's own data.** -/
theorem hasPeel_iff_mkWld (cells : Array C3) {i : ℕ}
    (hi : i < (Conformance.mkWld cells).slices.size) (y : ℤ)
    (hy : y = (Conformance.mkWld cells).lvl[i]! ∨ y = (Conformance.mkWld cells).lvl[i]! - 1)
    (j r : ℕ) :
    (Conformance.mkData (Conformance.mkWld cells)).hasPeel y j = some r ↔
      HasPeel (ExtOf (Conformance.mkWld cells)) (SchemOf cells)
        ((List.range (Conformance.mkWld cells).slices.size).map
          (TofOf (Conformance.mkWld cells)))
        y (TofOf (Conformance.mkWld cells) j) r :=
  hasPeel_iff (bandCorr_mkWld cells) (hbands_mkWld cells hi y hy) j r

/-- **`chargeOf ↔ Charges` at the checker's own data.** -/
theorem chargeOf_iff_mkWld (cells : Array C3) {i : ℕ}
    (hi : i < (Conformance.mkWld cells).slices.size) (y : ℤ)
    (hy : y = (Conformance.mkWld cells).lvl[i]! ∨ y = (Conformance.mkWld cells).lvl[i]! - 1)
    (j d : ℕ) :
    (∃ b, (Conformance.mkData (Conformance.mkWld cells)).chargeOf y j = some (d, b)) ↔
      Charges (ExtOf (Conformance.mkWld cells)) (SchemOf cells)
        ((List.range (Conformance.mkWld cells).slices.size).map
          (TofOf (Conformance.mkWld cells)))
        y (TofOf (Conformance.mkWld cells) j) d :=
  chargeOf_iff (bandCorr_mkWld cells) (hbands_mkWld cells hi y hy)
    (fun hk => hleaves_mkWld cells y j hk)

/-- **`eligible ↔ PeelEligibleB` at the checker's own data** — the whole charge row with
nothing assumed about the ingestion, only that the placed slice exists. -/
theorem eligible_iff_mkWld (cells : Array C3) (i : ℕ) (pending : List ℕ)
    (hi : i < (Conformance.mkWld cells).slices.size) :
    (Conformance.mkData (Conformance.mkWld cells)).eligible i pending = true ↔
      PeelEligibleB (ExtOf (Conformance.mkWld cells)) (SchemOf cells)
        ((List.range (Conformance.mkWld cells).slices.size).map
          (TofOf (Conformance.mkWld cells)))
        (pending.map (TofOf (Conformance.mkWld cells)))
        (TofOf (Conformance.mkWld cells) i) :=
  eligible_iff (bandCorr_mkWld cells) (fun y hy => hbands_mkWld cells hi y hy)
    (fun y k _ hk => hleaves_mkWld cells y k hk)
    (fun _ _ hab => mkWld_TofOf_disj cells hab)

/-! ## The two exteriors

Round 10 named this as the end-theorem round's real obstacle, and it turns out to be
smaller than it looked: the two exteriors are *not* the same predicate, but they induce
*the same flood*, everywhere, with no side condition.

`ExtOf w` is the complement of the open padded box — `mkWld`'s bounding box grown by two
in each horizontal direction — and it is what every checker-side row is proved at, because
the checker's BFS seeds from that box's boundary ring. `extOf schematic`
(`Progress.lean:6529`) is "strictly beyond the schematic's bounds in some axis", and it is
what every `Braid.lean` theorem is stated at. `ExtOf w ⊆ extOf (SchemOf cells)` by the
two-cell pad (`extOf_of_ExtOf`); the converse fails as a *predicate* inclusion — a column
one step outside the schematic's x-range is still well inside the padded box.

But the flood does not care. A column beyond the schematic's bounds sits on an
axis-aligned ray running out to the padded box's own edge, and every column of that ray is
beyond the same bound, hence holds no schematic cell, hence is never `bandBlocked` at any
band or erasure. So the `ExtOf` flood walks out to any `extOf` column for free, and
`floodReach_of_extOf` needs no hypothesis at all — not even the padding, which only enters
the *other* direction. Both floods therefore agree as predicates, and every notion built
over them — `Touched`, `erasedUpTo`, `HasPeel`, `HasLeaveRank`, `Charges`,
`PeelEligibleB` — transports by congruence.

The congruence lemmas take a slice-list swap in the same stride, so the same pass also
moves the rows from `(range n).map (TofOf w)` onto `theSlices (SchemOf cells)` via round
10's permutation. The `_end` rows below are the result: the checker's Booleans, against the
model's propositions, at the exterior and the slice list `Braid.lean` uses.

One model-side lemma had to be supplied: `floodReach_extMono`, monotonicity of the flood
in `Ext`. The model has `FloodReach.mono` (`Progress.lean:1628`), which is monotonicity in
the *erasure* `E`, and nothing for the exterior. It is a statement about the model, but it
is an induction on the derivation, so it lives here rather than costing a model-file
edit. -/

theorem extOf_of_ExtOf (cells : Array C3) {c : ℤ × ℤ}
    (h : ExtOf (Conformance.mkWld cells) c) : extOf (SchemOf cells) c := by
  have hpad := mkWld_pad cells
  simp only [ExtOf, not_and, not_lt] at h
  unfold extOf
  by_cases h1 : c.1 ≤ (Conformance.mkWld cells).x0
  · exact Or.inl fun q hq => by have := (hpad q hq).1; omega
  · by_cases h2 : (Conformance.mkWld cells).x1 ≤ c.1
    · exact Or.inr (Or.inl fun q hq => by have := (hpad q hq).2.1; omega)
    · by_cases h3 : c.2 ≤ (Conformance.mkWld cells).z0
      · exact Or.inr (Or.inr (Or.inl fun q hq => by have := (hpad q hq).2.2.1; omega))
      · refine Or.inr (Or.inr (Or.inr fun q hq => ?_))
        have := (hpad q hq).2.2.2
        have h4 := h (by omega) (by omega) (by omega)
        omega

theorem floodReach_extMono {Ext Ext' : ℤ × ℤ → Prop} (hmono : ∀ c, Ext c → Ext' c)
    {schematic : Finset Pos} {y : ℤ} {E : Set Pos} {c : ℤ × ℤ}
    (h : FloodReach Ext schematic y E c) : FloodReach Ext' schematic y E c := by
  induction h with
  | ext hc => exact .ext (hmono _ hc)
  | step _ hadj hfree ih => exact ih.step hadj hfree

theorem floodReach_ray {Ext : ℤ × ℤ → Prop} {S : Finset Pos} {y : ℤ} {E : Set Pos}
    {d : ℤ × ℤ} (hd : d ∈ Builder.dirs) {c0 : ℤ × ℤ} (hbase : FloodReach Ext S y E c0) :
    ∀ (n : ℕ) (c : ℤ × ℤ), c = (c0.1 + (n : ℤ) * d.1, c0.2 + (n : ℤ) * d.2) →
      (∀ k : ℕ, k ≤ n → ¬ bandBlocked S y E (c0.1 + (k : ℤ) * d.1, c0.2 + (k : ℤ) * d.2)) →
      FloodReach Ext S y E c := by
  intro n
  induction n with
  | zero =>
    intro c hceq _
    subst hceq
    simpa using hbase
  | succ m ih =>
    intro c hceq hfree
    subst hceq
    refine (ih _ rfl (fun k hk => hfree k (by omega))).step ⟨d, hd, ?_⟩ ?_
    · simp only [Prod.mk.injEq]
      constructor <;> push_cast <;> ring
    · exact hfree (m + 1) le_rfl

/-! ### The routing

`floodReach_of_ray` is `floodReach_ray` with the freeness obligation phrased as "no
schematic cell has these coordinates", which is what each of the four `extOf` disjuncts
supplies directly; `floodReach_of_extOf` picks the ray by disjunct — west from `x0`, east
from `x1`, and the two `z` mirrors — and takes the ray's length from the box bound the
column fails, so the arithmetic is one `toNat` per case. -/

theorem floodReach_of_ray {Ext : ℤ × ℤ → Prop} {S : Finset Pos} {y : ℤ} {E : Set Pos}
    {d : ℤ × ℤ} (hd : d ∈ Builder.dirs) {c0 c : ℤ × ℤ}
    (hbase : FloodReach Ext S y E c0) (n : ℕ)
    (hceq : c = (c0.1 + (n : ℤ) * d.1, c0.2 + (n : ℤ) * d.2))
    (hfree : ∀ k : ℕ, k ≤ n → ∀ q ∈ S,
      ¬ (q.x = c0.1 + (k : ℤ) * d.1 ∧ q.z = c0.2 + (k : ℤ) * d.2)) :
    FloodReach Ext S y E c := by
  refine floodReach_ray hd hbase n c hceq ?_
  intro k hk hblk
  rcases hblk with ⟨hm, -⟩ | ⟨hm, -⟩ <;> exact hfree k hk _ hm ⟨rfl, rfl⟩

theorem floodReach_of_extOf {w : Wld} {S : Finset Pos} {y : ℤ} {E : Set Pos} {c : ℤ × ℤ}
    (hc : extOf S c) : FloodReach (ExtOf w) S y E c := by
  by_cases hE : ExtOf w c
  · exact .ext hE
  · simp only [ExtOf, not_not] at hE
    obtain ⟨hb1, hb2, hb3, hb4⟩ := hE
    rcases hc with h | h | h | h
    · refine floodReach_of_ray (d := (1, 0)) (by simp [Builder.dirs]) (c0 := (w.x0, c.2))
        (.ext (by simp [ExtOf])) (c.1 - w.x0).toNat ?_ ?_
      · have hn : (((c.1 - w.x0).toNat : ℕ) : ℤ) = c.1 - w.x0 := Int.toNat_of_nonneg (by omega)
        simp only [hn]
        refine Prod.ext ?_ ?_ <;> simp
      · rintro k hk q hq ⟨hqx, -⟩
        have hlt := h q hq
        have hn : (((c.1 - w.x0).toNat : ℕ) : ℤ) = c.1 - w.x0 := Int.toNat_of_nonneg (by omega)
        have hkn : ((k : ℤ)) ≤ (((c.1 - w.x0).toNat : ℕ) : ℤ) := Int.ofNat_le.mpr hk
        rw [hn] at hkn
        simp only at hqx
        omega
    · refine floodReach_of_ray (d := (-1, 0)) (by simp [Builder.dirs]) (c0 := (w.x1, c.2))
        (.ext (by simp [ExtOf])) (w.x1 - c.1).toNat ?_ ?_
      · have hn : (((w.x1 - c.1).toNat : ℕ) : ℤ) = w.x1 - c.1 := Int.toNat_of_nonneg (by omega)
        simp only [hn]
        refine Prod.ext ?_ ?_ <;> simp
      · rintro k hk q hq ⟨hqx, -⟩
        have hlt := h q hq
        have hn : (((w.x1 - c.1).toNat : ℕ) : ℤ) = w.x1 - c.1 := Int.toNat_of_nonneg (by omega)
        have hkn : ((k : ℤ)) ≤ (((w.x1 - c.1).toNat : ℕ) : ℤ) := Int.ofNat_le.mpr hk
        rw [hn] at hkn
        simp only at hqx
        omega
    · refine floodReach_of_ray (d := (0, 1)) (by simp [Builder.dirs]) (c0 := (c.1, w.z0))
        (.ext (by simp [ExtOf])) (c.2 - w.z0).toNat ?_ ?_
      · have hn : (((c.2 - w.z0).toNat : ℕ) : ℤ) = c.2 - w.z0 := Int.toNat_of_nonneg (by omega)
        simp only [hn]
        refine Prod.ext ?_ ?_ <;> simp
      · rintro k hk q hq ⟨-, hqz⟩
        have hlt := h q hq
        have hn : (((c.2 - w.z0).toNat : ℕ) : ℤ) = c.2 - w.z0 := Int.toNat_of_nonneg (by omega)
        have hkn : ((k : ℤ)) ≤ (((c.2 - w.z0).toNat : ℕ) : ℤ) := Int.ofNat_le.mpr hk
        rw [hn] at hkn
        simp only at hqz
        omega
    · refine floodReach_of_ray (d := (0, -1)) (by simp [Builder.dirs]) (c0 := (c.1, w.z1))
        (.ext (by simp [ExtOf])) (w.z1 - c.2).toNat ?_ ?_
      · have hn : (((w.z1 - c.2).toNat : ℕ) : ℤ) = w.z1 - c.2 := Int.toNat_of_nonneg (by omega)
        simp only [hn]
        refine Prod.ext ?_ ?_ <;> simp
      · rintro k hk q hq ⟨-, hqz⟩
        have hlt := h q hq
        have hn : (((w.z1 - c.2).toNat : ℕ) : ℤ) = w.z1 - c.2 := Int.toNat_of_nonneg (by omega)
        have hkn : ((k : ℤ)) ≤ (((w.z1 - c.2).toNat : ℕ) : ℤ) := Int.ofNat_le.mpr hk
        rw [hn] at hkn
        simp only at hqz
        omega

/-! ### The transfer

The `*_congr` family is deliberately stated over two independent swaps at once — the
exterior predicate and the slice list — because the end forms need both and the second is
free once the recursion is opened. `erasedUpTo_congr`'s induction is the only real work:
the two erasures must be shown equal at every round before `Touched` can be compared at
the next one. -/

theorem floodReach_ext_iff (cells : Array C3) (y : ℤ) (E : Set Pos) (c : ℤ × ℤ) :
    FloodReach (ExtOf (Conformance.mkWld cells)) (SchemOf cells) y E c ↔
      FloodReach (extOf (SchemOf cells)) (SchemOf cells) y E c := by
  constructor
  · exact floodReach_extMono (fun c' h => extOf_of_ExtOf cells h)
  · intro h
    induction h with
    | ext hc => exact floodReach_of_extOf hc
    | step _ hadj hfree ih => exact ih.step hadj hfree

theorem touched_congr {Ext Ext' : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    (hfl : ∀ (E : Set Pos) (c : ℤ × ℤ),
      FloodReach Ext schematic y E c ↔ FloodReach Ext' schematic y E c)
    (E : Set Pos) (S : Finset Pos) :
    Touched Ext schematic y E S ↔ Touched Ext' schematic y E S := by
  constructor <;> rintro ⟨c, c', hfr, hadj, q, hq, hcol, hrow⟩
  · exact ⟨c, c', (hfl E c).mp hfr, hadj, q, hq, hcol, hrow⟩
  · exact ⟨c, c', (hfl E c).mpr hfr, hadj, q, hq, hcol, hrow⟩

theorem leaveTouched_congr {Ext Ext' : ℤ × ℤ → Prop} {schematic : Finset Pos} {y : ℤ}
    (hfl : ∀ (E : Set Pos) (c : ℤ × ℤ),
      FloodReach Ext schematic y E c ↔ FloodReach Ext' schematic y E c)
    (E : Set Pos) (X : Finset Pos) :
    LeaveTouched Ext schematic y E X ↔ LeaveTouched Ext' schematic y E X := by
  constructor <;> rintro ⟨c, c', hfr, hadj, q, hq, hcol⟩
  · exact ⟨c, c', (hfl E c).mp hfr, hadj, q, hq, hcol⟩
  · exact ⟨c, c', (hfl E c).mpr hfr, hadj, q, hq, hcol⟩

theorem erasedUpTo_congr {Ext Ext' : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices slices' : List (Finset Pos)} {y : ℤ}
    (hfl : ∀ (E : Set Pos) (c : ℤ × ℤ),
      FloodReach Ext schematic y E c ↔ FloodReach Ext' schematic y E c)
    (hmem : ∀ S, S ∈ slices ↔ S ∈ slices') :
    ∀ k, erasedUpTo Ext schematic slices y k = erasedUpTo Ext' schematic slices' y k := by
  intro k
  induction k with
  | zero => rfl
  | succ k ih =>
    have e1 : erasedUpTo Ext schematic slices y (k + 1)
        = erasedUpTo Ext schematic slices y k ∪
          {q | ∃ S ∈ slices,
            Touched Ext schematic y (erasedUpTo Ext schematic slices y k) S ∧ q ∈ S} := rfl
    have e2 : erasedUpTo Ext' schematic slices' y (k + 1)
        = erasedUpTo Ext' schematic slices' y k ∪
          {q | ∃ S ∈ slices',
            Touched Ext' schematic y (erasedUpTo Ext' schematic slices' y k) S ∧ q ∈ S} := rfl
    rw [e1, e2, ih]
    ext q
    simp only [Set.mem_union, Set.mem_setOf_eq]
    constructor
    · rintro (h | ⟨S, hS, ht, hqS⟩)
      · exact Or.inl h
      · exact Or.inr ⟨S, (hmem S).mp hS, (touched_congr hfl _ S).mp ht, hqS⟩
    · rintro (h | ⟨S, hS, ht, hqS⟩)
      · exact Or.inl h
      · exact Or.inr ⟨S, (hmem S).mpr hS, (touched_congr hfl _ S).mpr ht, hqS⟩

theorem hasPeel_congr {Ext Ext' : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices slices' : List (Finset Pos)} {y : ℤ}
    (hfl : ∀ (E : Set Pos) (c : ℤ × ℤ),
      FloodReach Ext schematic y E c ↔ FloodReach Ext' schematic y E c)
    (hmem : ∀ S, S ∈ slices ↔ S ∈ slices') (T : Finset Pos) (r : ℕ) :
    HasPeel Ext schematic slices y T r ↔ HasPeel Ext' schematic slices' y T r := by
  unfold HasPeel
  rw [erasedUpTo_congr hfl hmem r, touched_congr hfl _ T]
  refine and_congr_right fun _ => forall_congr' fun k => ?_
  rw [erasedUpTo_congr hfl hmem k, touched_congr hfl _ T]

theorem hasLeaveRank_congr {Ext Ext' : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices slices' : List (Finset Pos)} {y : ℤ}
    (hfl : ∀ (E : Set Pos) (c : ℤ × ℤ),
      FloodReach Ext schematic y E c ↔ FloodReach Ext' schematic y E c)
    (hmem : ∀ S, S ∈ slices ↔ S ∈ slices') (X : Finset Pos) (d : ℕ) :
    HasLeaveRank Ext schematic slices y X d ↔ HasLeaveRank Ext' schematic slices' y X d := by
  unfold HasLeaveRank
  rw [erasedUpTo_congr hfl hmem d, leaveTouched_congr hfl _ X]
  refine and_congr_right fun _ => forall_congr' fun k => ?_
  rw [erasedUpTo_congr hfl hmem k, leaveTouched_congr hfl _ X]

theorem charges_congr {Ext Ext' : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices slices' : List (Finset Pos)} {y : ℤ}
    (hfl : ∀ (E : Set Pos) (c : ℤ × ℤ),
      FloodReach Ext schematic y E c ↔ FloodReach Ext' schematic y E c)
    (hmem : ∀ S, S ∈ slices ↔ S ∈ slices') (U : Finset Pos) (d : ℕ) :
    Charges Ext schematic slices y U d ↔ Charges Ext' schematic slices' y U d := by
  unfold Charges
  rw [hasPeel_congr hfl hmem U d, hasLeaveRank_congr hfl hmem U d]

theorem peelEligibleB_congr {Ext Ext' : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices slices' : List (Finset Pos)}
    (hfl : ∀ (y : ℤ) (E : Set Pos) (c : ℤ × ℤ),
      FloodReach Ext schematic y E c ↔ FloodReach Ext' schematic y E c)
    (hmem : ∀ S, S ∈ slices ↔ S ∈ slices') (remaining : List (Finset Pos)) (T : Finset Pos) :
    PeelEligibleB Ext schematic slices remaining T ↔
      PeelEligibleB Ext' schematic slices' remaining T := by
  unfold PeelEligibleB
  refine forall_congr' fun y => forall_congr' fun r => ?_
  rw [hasPeel_congr (hfl y) hmem T r]
  refine imp_congr_right fun _ => forall_congr' fun U => ?_
  refine forall_congr' fun _ => forall_congr' fun _ => forall_congr' fun d => ?_
  rw [charges_congr (hfl y) hmem U d]

/-! ### The consumption forms

The charge row as `Braid.lean` will read it. The exterior is `extOf (SchemOf cells)` and
the slice list is `theSlices (SchemOf cells)` — the exact arguments `theSlices_conn`,
`theSlices_disj`, `theSlices_cover`, `theSlices_rkP`, `theSlices_rkL` and
`BraidSched.init` are stated at (`Braid.lean:15398`). Nothing about the checker's own
`mkWld` box survives in the model-side reading; the only checker-shaped hypothesis left is
`i < slices.size`, the placed slice's existence. -/

theorem slices_mem_iff (cells : Array C3) (S : Finset Pos) :
    S ∈ (List.range (Conformance.mkWld cells).slices.size).map
        (TofOf (Conformance.mkWld cells)) ↔ S ∈ theSlices (SchemOf cells) :=
  ((theSlices_perm cells).mem_iff (a := S)).symm

theorem hasPeel_iff_end (cells : Array C3) {i : ℕ}
    (hi : i < (Conformance.mkWld cells).slices.size) (y : ℤ)
    (hy : y = (Conformance.mkWld cells).lvl[i]! ∨ y = (Conformance.mkWld cells).lvl[i]! - 1)
    (j r : ℕ) :
    (Conformance.mkData (Conformance.mkWld cells)).hasPeel y j = some r ↔
      HasPeel (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells)) y
        (TofOf (Conformance.mkWld cells) j) r :=
  (hasPeel_iff_mkWld cells hi y hy j r).trans
    (hasPeel_congr (fun E c => floodReach_ext_iff cells y E c) (slices_mem_iff cells) _ r)

theorem leaveRankOf_iff_end (cells : Array C3) (y : ℤ) (j d : ℕ) :
    Conformance.leaveRankOf (Conformance.mkWld cells)
        (Conformance.mkBand (Conformance.mkWld cells) y) y j = some d ↔
      HasLeaveRank (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells)) y
        (TofOf (Conformance.mkWld cells) j) d :=
  (leaveRankOf_mkBand_iff (bandCorr_mkWld cells)).trans
    (hasLeaveRank_congr (fun E c => floodReach_ext_iff cells y E c) (slices_mem_iff cells) _ d)

theorem chargeOf_iff_end (cells : Array C3) {i : ℕ}
    (hi : i < (Conformance.mkWld cells).slices.size) (y : ℤ)
    (hy : y = (Conformance.mkWld cells).lvl[i]! ∨ y = (Conformance.mkWld cells).lvl[i]! - 1)
    (j d : ℕ) :
    (∃ b, (Conformance.mkData (Conformance.mkWld cells)).chargeOf y j = some (d, b)) ↔
      Charges (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells)) y
        (TofOf (Conformance.mkWld cells) j) d :=
  (chargeOf_iff_mkWld cells hi y hy j d).trans
    (charges_congr (fun E c => floodReach_ext_iff cells y E c) (slices_mem_iff cells) _ d)

theorem eligible_iff_end (cells : Array C3) (i : ℕ) (pending : List ℕ)
    (hi : i < (Conformance.mkWld cells).slices.size) :
    (Conformance.mkData (Conformance.mkWld cells)).eligible i pending = true ↔
      PeelEligibleB (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
        (pending.map (TofOf (Conformance.mkWld cells)))
        (TofOf (Conformance.mkWld cells) i) :=
  (eligible_iff_mkWld cells i pending hi).trans
    (peelEligibleB_congr (fun y E c => floodReach_ext_iff cells y E c) (slices_mem_iff cells) _ _)

/-! ## The reservation cluster: the flood rows the menu theorem needs

Four rows of `Data`, against `Strategy.lean`'s reservation vocabulary. Two come out as
BICONDITIONALS and that is not a luxury: `frozen` reads `!gapSeeded` and `reserveOk` reads
`!(pending.any … drains …)`, so both consume the checker's rows NEGATED, and a negated
Boolean is only a model fact if the row is complete as well as sound. The two that stay
one-directional (`frozen`, `reserveOk`) are the ones the menu theorem itself only ever needs
in the sound direction.

**`lvl` is the hinge, and `mkData`'s leaf registry keys on it.** The model's `lvl R` is a
`min'` over the slice; the checker's is an array entry. They agree because a component never
leaves its level (`mkWld_lvl_of`) and is never empty (`mkWld_TofOf_nonempty`) — that is
`lvl_TofOf`, and every row below starts by rewriting with it. It matters twice over in
`drains`: `mkData` files slice `k`'s leave rank under the key `(lvl k + 1, k)`, and the row
reads `leaves.get? (lvl R - 1, U)`. Those are the same key exactly when `lvl U = lvl R - 2`
— which is the row's own first test. So the registry hypothesis is not an extra assumption
here; the arm's level test IS what puts the lookup in range, and the out-of-range case is
free: `mkData_leaves_out` answers `none`, so an accepting `drains` proves `iU` in range
rather than requiring it (`lt_size_of_leaves_some`). Only `iR` needs a range hypothesis.

**`gapSeeded` needs the erasure array read as a set.** `Data.erasedUpTo` clamps its round to
`eras.size - 1`; `ErasSpec` says the array renders the model's `erasedUpTo` below that bound
and that the model saturates above it, so the clamp is invisible (`dataErasedUpTo_iff`). With
that, the row is `flood_iff` under two quantifiers, and the `hin` side-condition is paid by
the padding: a plus column of a schematic cell is at worst one step out, and `mkWld` pads by
two (`inBox_plus`).

**Where the checker is stricter than the model, and why that is the right way round.**
`reserveOk` exempts the slice being placed (`iR == i`) and ignores drains by it
(`iU != i`), and its reserve disjunct asks for an unbuilt direct gate *outside* `T` rather
than merely an unbuilt one. All three differences say the same thing: the row is judged at
the state the placement is heading for, not the one it starts from. So `reserveOk_sound`
concludes `Reserved` at `remaining` minus `T` and `built` plus `T`, which is exactly the
post-slice state, and the checker's extra strength is what pays for the shift. The one
exclusion that is NOT a strengthening is `iU != iR`, and it costs nothing: `Drains R R` is
impossible for a nonempty `R`, because every drain cell sits two below `lvl R` while `lvl R`
is the minimum of `R`'s own heights (`drains_ne`). -/

theorem lvl_TofOf (cells : Array C3) {j : ℕ}
    (hj : j < (Conformance.mkWld cells).slices.size) :
    lvl (TofOf (Conformance.mkWld cells) j) = (Conformance.mkWld cells).lvl[j]! := by
  obtain ⟨q0, hq0⟩ := mkWld_TofOf_nonempty cells hj
  have hne : (TofOf (Conformance.mkWld cells) j).Nonempty := ⟨q0, hq0⟩
  rw [lvl, dif_pos hne]
  refine le_antisymm ?_ ?_
  · refine le_trans (Finset.min'_le _ (q0.y) (Finset.mem_image.mpr ⟨q0, hq0, rfl⟩)) ?_
    exact le_of_eq (mkWld_lvl_of cells j q0 hq0)
  · refine Finset.le_min' _ _ _ ?_
    intro v hv
    obtain ⟨q, hq, rfl⟩ := Finset.mem_image.mp hv
    exact le_of_eq (mkWld_lvl_of cells j q hq).symm

theorem dataErasedUpTo_iff {D : Data} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {Tof : ℕ → Finset Pos} {y : ℤ} (hc : BandCorr D.w schematic slices Tof)
    (hbands : D.bands.get? y = some (Conformance.mkBand D.w y)) (k : ℕ) (q : C3) :
    (D.erasedUpTo y k).contains q = true ↔
      toPos q ∈ erasedUpTo (ExtOf D.w) schematic slices y k := by
  obtain ⟨hsz, heras, hsat, -⟩ := mkBand_spec (y := y) hc
  rw [Conformance.Data.erasedUpTo, hbands]
  have hmin : min k ((Conformance.mkBand D.w y).eras.size - 1)
      < (Conformance.mkBand D.w y).eras.size := by omega
  have hset : erasedUpTo (ExtOf D.w) schematic slices y
        (min k ((Conformance.mkBand D.w y).eras.size - 1))
      = erasedUpTo (ExtOf D.w) schematic slices y k := by
    by_cases hk : k ≤ (Conformance.mkBand D.w y).eras.size - 1
    · rw [min_eq_left hk]
    · rw [min_eq_right (by omega), hsat k (by omega)]
  rw [heras _ hmin q, hset]

theorem lt_size_of_leaves_some (cells : Array C3) {y : ℤ} {iU d : ℕ}
    (h : (Conformance.mkData (Conformance.mkWld cells)).leaves.get? (y, iU) = some d) :
    iU < (Conformance.mkWld cells).slices.size := by
  by_contra hge
  rw [mkData_leaves_out _ (by omega) y] at h
  simp at h

theorem drains_iff_end (cells : Array C3) {iR : ℕ}
    (hiR : iR < (Conformance.mkWld cells).slices.size) (iU : ℕ) :
    (Conformance.mkData (Conformance.mkWld cells)).drains iR iU = true ↔
      Drains (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
        (TofOf (Conformance.mkWld cells) iR) (TofOf (Conformance.mkWld cells) iU) := by
  have hlvlR : lvl (TofOf (Conformance.mkWld cells) iR)
      = (Conformance.mkWld cells).lvl[iR]! := lvl_TofOf cells hiR
  constructor
  · intro h
    simp only [Conformance.Data.drains, mkData_w, Bool.and_eq_true, beq_iff_eq] at h
    obtain ⟨hlev, hm⟩ := h
    revert hm
    cases hp : (Conformance.mkData (Conformance.mkWld cells)).hasPeel
        ((Conformance.mkWld cells).lvl[iR]! - 1) iR with
    | none => simp
    | some r =>
      cases hl : (Conformance.mkData (Conformance.mkWld cells)).leaves.get?
          ((Conformance.mkWld cells).lvl[iR]! - 1, iU) with
      | none => simp
      | some d =>
        intro hrd
        simp only [decide_eq_true_eq] at hrd
        have hiU : iU < (Conformance.mkWld cells).slices.size := lt_size_of_leaves_some cells hl
        refine ⟨r, d, ?_, ?_, ?_, hrd⟩
        · rw [hlvlR]
          exact (hasPeel_iff_end cells hiR _ (Or.inr rfl) iR r).mp hp
        · intro q hq
          rw [hlvlR, mkWld_lvl_of cells iU q hq, hlev]
        · rw [hlvlR, show (Conformance.mkWld cells).lvl[iR]! - 1
                = (Conformance.mkWld cells).lvl[iU]! + 1 by omega]
          refine (leaveRankOf_iff_end cells _ iU d).mp ?_
          rw [← mkData_leaves_in (Conformance.mkWld cells) hiU
            (by rw [mkWld_lvl_size]; exact hiU)]
          rw [show (Conformance.mkWld cells).lvl[iU]! + 1
                = (Conformance.mkWld cells).lvl[iR]! - 1 by omega]
          exact hl
  · rintro ⟨r, d, hp, hlev, hl, hrd⟩
    have hUne : (TofOf (Conformance.mkWld cells) iU).Nonempty := by
      rcases Finset.eq_empty_or_nonempty (TofOf (Conformance.mkWld cells) iU) with he | hne
      · exact absurd (he ▸ hl) hasLeaveRank_empty
      · exact hne
    have hiU : iU < (Conformance.mkWld cells).slices.size := by
      by_contra hge
      exact absurd (TofOf_empty (by omega)) (Finset.nonempty_iff_ne_empty.mp hUne)
    obtain ⟨q0, hq0⟩ := hUne
    have hlev2 : (Conformance.mkWld cells).lvl[iU]!
        = (Conformance.mkWld cells).lvl[iR]! - 2 := by
      rw [← mkWld_lvl_of cells iU q0 hq0, hlev q0 hq0, hlvlR]
    have hleaf : (Conformance.mkData (Conformance.mkWld cells)).leaves.get?
        ((Conformance.mkWld cells).lvl[iR]! - 1, iU) = some d := by
      rw [show (Conformance.mkWld cells).lvl[iR]! - 1
            = (Conformance.mkWld cells).lvl[iU]! + 1 by omega]
      rw [mkData_leaves_in (Conformance.mkWld cells) hiU (by rw [mkWld_lvl_size]; exact hiU)]
      refine (leaveRankOf_iff_end cells _ iU d).mpr ?_
      rw [show (Conformance.mkWld cells).lvl[iU]! + 1
            = (Conformance.mkWld cells).lvl[iR]! - 1 by omega, ← hlvlR]
      exact hl
    have hpeel : (Conformance.mkData (Conformance.mkWld cells)).hasPeel
        ((Conformance.mkWld cells).lvl[iR]! - 1) iR = some r :=
      (hasPeel_iff_end cells hiR _ (Or.inr rfl) iR r).mpr (by rw [← hlvlR]; exact hp)
    simp only [Conformance.Data.drains, mkData_w, Bool.and_eq_true, beq_iff_eq,
      hpeel, hleaf, hlev2, decide_eq_true_eq]
    exact ⟨trivial, hrd⟩

theorem inBox_plus (cells : Array C3) {x c : Pos} (hx : x ∈ SchemOf cells) (h : inPlus x c) :
    (Conformance.mkWld cells).inBox (c.x, c.z) = true := by
  have hpad := (bandCorr_mkWld cells).pad
  rcases h with rfl | ⟨d, hd, rfl⟩
  · obtain ⟨h1, h2, h3, h4⟩ := hpad c hx
    exact inBox_iff.mpr ⟨by omega, by omega, by omega, by omega⟩
  · exact inBox_nbr hpad hx hd

theorem gapSeeded_congr {Ext Ext' : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices slices' : List (Finset Pos)}
    (hfl : ∀ (y : ℤ) (E : Set Pos) (c : ℤ × ℤ),
      FloodReach Ext schematic y E c ↔ FloodReach Ext' schematic y E c)
    (hmem : ∀ S, S ∈ slices ↔ S ∈ slices') (R : Finset Pos) :
    GapSeeded Ext schematic slices R ↔ GapSeeded Ext' schematic slices' R := by
  unfold GapSeeded
  refine exists_congr fun r => and_congr (hasPeel_congr (hfl _) hmem R r) ?_
  rw [erasedUpTo_congr (hfl _) hmem (r + 1)]
  exact exists_congr fun x => and_congr_right fun _ => exists_congr fun c =>
    and_congr_right fun _ => and_congr (hfl _ _ _) Iff.rfl

theorem gapSeeded_iff_mkWld (cells : Array C3) {iR : ℕ}
    (hiR : iR < (Conformance.mkWld cells).slices.size) :
    (Conformance.mkData (Conformance.mkWld cells)).gapSeeded iR = true ↔
      GapSeeded (ExtOf (Conformance.mkWld cells)) (SchemOf cells)
        ((List.range (Conformance.mkWld cells).slices.size).map
          (TofOf (Conformance.mkWld cells)))
        (TofOf (Conformance.mkWld cells) iR) := by
  have hlvlR : lvl (TofOf (Conformance.mkWld cells) iR)
      = (Conformance.mkWld cells).lvl[iR]! := lvl_TofOf cells hiR
  have hEr : ∀ (k : ℕ) (q : C3),
      ((Conformance.mkData (Conformance.mkWld cells)).erasedUpTo
        ((Conformance.mkWld cells).lvl[iR]! - 1) k).contains q = true ↔
      toPos q ∈ erasedUpTo (ExtOf (Conformance.mkWld cells)) (SchemOf cells)
        ((List.range (Conformance.mkWld cells).slices.size).map
          (TofOf (Conformance.mkWld cells))) ((Conformance.mkWld cells).lvl[iR]! - 1) k :=
    fun k q => dataErasedUpTo_iff (bandCorr_mkWld cells)
      (hbands_mkWld cells hiR _ (Or.inr rfl)) k q
  constructor
  · intro h
    simp only [Conformance.Data.gapSeeded, mkData_w] at h
    revert h
    cases hp : (Conformance.mkData (Conformance.mkWld cells)).hasPeel
        ((Conformance.mkWld cells).lvl[iR]! - 1) iR with
    | none => simp
    | some r =>
      intro h
      simp only [Array.any_eq_true', List.any_eq_true, Bool.and_eq_true, Bool.or_eq_true,
        Bool.not_eq_true', decide_eq_true_eq] at h
      obtain ⟨x, hx, c, hc, ⟨hreach, hfree⟩, hsupp⟩ := h
      have hxT : toPos x ∈ TofOf (Conformance.mkWld cells) iR := mem_TofOf.mpr hx
      have hplus : inPlus (toPos x) (toPos c) := (mem_plusCells_iff x c).mp hc
      refine ⟨r, by rw [hlvlR]; exact (hasPeel_iff_mkWld cells hiR _ (Or.inr rfl) iR r).mp hp,
        toPos x, hxT, toPos c, hplus, ?_, ?_, ?_⟩
      · rw [hlvlR]
        exact (flood_iff (w := Conformance.mkWld cells) (c := (c.x, c.z))
          (mkWld_schem cells) (hEr (r + 1))
          (inBox_plus cells (mkWld_subT cells iR _ hxT) hplus)).mp hreach
      · intro hcon
        have hct := (mkWld_schem cells (c.down 1)).mpr hcon
        rw [hfree] at hct
        exact absurd hct (by decide)
      · rcases hsupp with hs | hs
        · exact Or.inl (toPos_down_two c ▸ (mkWld_schem cells (c.down 2)).mp hs)
        · exact Or.inr (by simpa [toPos, ofPos, Conformance.C3.down, Pos.down] using hs)
  · rintro ⟨r, hp, x, hx, c, hplus, hreach, hfree, hsupp⟩
    rw [hlvlR] at hp hreach
    simp only [Conformance.Data.gapSeeded, mkData_w,
      (hasPeel_iff_mkWld cells hiR _ (Or.inr rfl) iR r).mpr hp, Array.any_eq_true',
      List.any_eq_true, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
      decide_eq_true_eq]
    refine ⟨ofPos x, mem_TofOf.mp (by simpa using hx), ofPos c, ?_, ⟨?_, ?_⟩, ?_⟩
    · exact (mem_plusCells_iff (ofPos x) (ofPos c)).mpr (by simpa using hplus)
    · exact (flood_iff (w := Conformance.mkWld cells) (c := (c.x, c.z))
        (mkWld_schem cells) (hEr (r + 1))
        (inBox_plus cells (mkWld_subT cells iR _ hx) hplus)).mpr hreach
    · cases hq : (Conformance.mkWld cells).schem.contains ((ofPos c).down 1)
      · rfl
      · exact absurd ((mkWld_schem cells _).mp hq) hfree
    · rcases hsupp with hs | hs
      · exact Or.inl ((mkWld_schem cells ((ofPos c).down 2)).mpr (by
          rw [toPos_down_two]; simpa using hs))
      · exact Or.inr (by simpa [toPos, ofPos, Conformance.C3.down, Pos.down] using hs)

theorem gapSeeded_iff_end (cells : Array C3) {iR : ℕ}
    (hiR : iR < (Conformance.mkWld cells).slices.size) :
    (Conformance.mkData (Conformance.mkWld cells)).gapSeeded iR = true ↔
      GapSeeded (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
        (TofOf (Conformance.mkWld cells) iR) :=
  (gapSeeded_iff_mkWld cells hiR).trans
    (gapSeeded_congr (fun y E c => floodReach_ext_iff cells y E c) (slices_mem_iff cells) _)

theorem unbuiltGate_iff (cells : Array C3) {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B) (iR : ℕ) (q : C3) :
    q ∈ (Conformance.mkData (Conformance.mkWld cells)).unbuiltDirectGates built iR ↔
      (∃ b ∈ TofOf (Conformance.mkWld cells) iR, ∃ c, inPlus b c ∧ toPos q = c.down) ∧
        toPos q ∈ SchemOf cells ∧ toPos q ∉ B := by
  have hnb : ∀ p : C3, built.contains p = false ↔ toPos p ∉ B := by
    intro p
    rw [← hbuilt p]
    cases built.contains p <;> simp
  simp only [Conformance.Data.unbuiltDirectGates, mkData_w, List.mem_filter, List.mem_flatMap,
    List.mem_map, Array.mem_toList_iff, Bool.and_eq_true, Bool.not_eq_true', mkWld_schem, hnb]
  constructor
  · rintro ⟨⟨b, hb, c, hc, rfl⟩, hs, hu⟩
    exact ⟨⟨toPos b, mem_TofOf.mpr hb, toPos c, (mem_plusCells_iff b c).mp hc, rfl⟩, hs, hu⟩
  · rintro ⟨⟨b, hb, c, hplus, hq⟩, hs, hu⟩
    refine ⟨⟨ofPos b, mem_TofOf.mp (by simpa using hb), ofPos c, ?_, ?_⟩, hs, hu⟩
    · exact (mem_plusCells_iff (ofPos b) (ofPos c)).mpr (by simpa using hplus)
    · exact toPos_injective (by simpa using hq.symm)

theorem mem_arr_iff_mem_TofOf {cells : Array C3} {i : ℕ} {q : C3} :
    ((Conformance.mkWld cells).slices[i]!).any (· == q) = true ↔
      toPos q ∈ TofOf (Conformance.mkWld cells) i := by
  rw [Array.any_eq_true', mem_TofOf]
  constructor
  · rintro ⟨a, ha, he⟩; exact (by simpa using he : a = q) ▸ ha
  · intro h; exact ⟨q, h, by simp⟩

theorem TofOf_ne (cells : Array C3) {a b : ℕ} (hab : a ≠ b)
    (ha : a < (Conformance.mkWld cells).slices.size) :
    TofOf (Conformance.mkWld cells) a ≠ TofOf (Conformance.mkWld cells) b := by
  intro he
  obtain ⟨q, hq⟩ := mkWld_TofOf_nonempty cells ha
  exact mkWld_TofOf_disj cells hab q hq (he ▸ hq)

theorem drains_ne {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {slices : List (Finset Pos)}
    {R U : Finset Pos} (h : Drains Ext schematic slices R U) (hR : R.Nonempty) : U ≠ R := by
  rintro rfl
  obtain ⟨r, d, hpk, hlev, hd, hrd⟩ := h
  obtain ⟨q, hq⟩ := hR
  have hle : lvl U ≤ q.y := by
    rw [lvl, dif_pos ⟨q, hq⟩]
    exact Finset.min'_le _ _ (Finset.mem_image.mpr ⟨q, hq, rfl⟩)
  rw [hlev q hq] at hle
  omega

theorem frozen_sound (cells : Array C3) {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B)
    {i : ℕ} {pending : List ℕ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).frozen built i pending = true) :
    Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) B
      (TofOf (Conformance.mkWld cells) i) := by
  simp only [Conformance.Data.frozen, mkData_w, List.any_eq_true, Bool.and_eq_true,
    bne_iff_ne, ne_eq, Bool.not_eq_true', List.isEmpty_eq_false_iff, List.all_eq_true] at h
  obtain ⟨iR, hiRm, hiRne, ⟨⟨hne, hall⟩, hgs⟩, iU, hiUm, ⟨hiUi, hiUR⟩, hdr⟩ := h
  have hiRlt := hpr iR hiRm
  have hiUlt := hpr iU hiUm
  refine ⟨TofOf (Conformance.mkWld cells) iR, List.mem_map.mpr ⟨iR, hiRm, rfl⟩,
    TofOf_ne cells hiRne hiRlt,
    ⟨TofOf (Conformance.mkWld cells) iU, List.mem_map.mpr ⟨iU, hiUm, rfl⟩,
      TofOf_ne cells hiUi hiUlt, (drains_iff_end cells hiRlt iU).mp hdr⟩, ?_, ?_, ?_⟩
  · obtain ⟨q, hq⟩ := List.exists_mem_of_ne_nil _ hne
    obtain ⟨⟨b, hb, c, hplus, hqc⟩, hs, hu⟩ := (unbuiltGate_iff cells hbuilt iR q).mp hq
    exact ⟨b, hb, c, hplus, hqc ▸ hs, hqc ▸ hu, hqc ▸ mem_arr_iff_mem_TofOf.mp (hall q hq)⟩
  · intro b hb c hplus hs hu
    have hmem : ofPos c.down ∈
        (Conformance.mkData (Conformance.mkWld cells)).unbuiltDirectGates built iR :=
      (unbuiltGate_iff cells hbuilt iR _).mpr ⟨⟨b, hb, c, hplus, by simp⟩, by simpa using hs,
        by simpa using hu⟩
    have := mem_arr_iff_mem_TofOf.mp (hall _ hmem)
    simpa using this
  · intro hcon
    rw [(gapSeeded_iff_end cells hiRlt).mpr hcon] at hgs
    exact absurd hgs (by decide)

/-- **`frozen`'s completeness half**, the direction tranche 1 left unspent and the one the
pillar row turned out to need: `checkPillarChoice` tests `frozen = false` where
`PillarOperational.nf` wants `¬ Frozen`, so this reader consumes the row NEGATED and a
negated Boolean is a model fact only if the row is complete. Mechanical, as the tranche-1
note predicted — every ingredient is already a biconditional (`drains_iff_end`,
`gapSeeded_iff_end`) or reads both ways (`unbuiltGate_iff`, `mem_arr_iff_mem_TofOf`), and
the two index inequalities the checker adds are free: `iR ≠ i` from `R ≠ T`, and `iU ≠ iR`
from `drains_ne` on a nonempty ring. -/
theorem frozen_complete (cells : Array C3) {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B)
    {i : ℕ} {pending : List ℕ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) B
      (TofOf (Conformance.mkWld cells) i)) :
    (Conformance.mkData (Conformance.mkWld cells)).frozen built i pending = true := by
  obtain ⟨R, hR, hRT, ⟨U, hU, hUT, hdr⟩, ⟨b0, hb0, c0, hplus0, hs0, hu0, hT0⟩, hall, hgs⟩ := h
  obtain ⟨iR, hiRm, rfl⟩ := List.mem_map.mp hR
  obtain ⟨iU, hiUm, rfl⟩ := List.mem_map.mp hU
  have hiRlt := hpr iR hiRm
  have hiRne : iR ≠ i := fun hh => hRT (by rw [hh])
  have hiUne : iU ≠ i := fun hh => hUT (by rw [hh])
  have hRne : (TofOf (Conformance.mkWld cells) iR).Nonempty := mkWld_TofOf_nonempty cells hiRlt
  have hURne : iU ≠ iR := fun he => (drains_ne hdr hRne) (by rw [he])
  have hq0 : ofPos c0.down ∈
      (Conformance.mkData (Conformance.mkWld cells)).unbuiltDirectGates built iR :=
    (unbuiltGate_iff cells hbuilt iR _).mpr ⟨⟨b0, hb0, c0, hplus0, by simp⟩,
      by simpa using hs0, by simpa using hu0⟩
  simp only [Conformance.Data.frozen, mkData_w, List.any_eq_true, Bool.and_eq_true,
    bne_iff_ne, ne_eq, Bool.not_eq_true', List.isEmpty_eq_false_iff, List.all_eq_true]
  refine ⟨iR, hiRm, hiRne, ⟨⟨List.ne_nil_of_mem hq0, fun q hq => ?_⟩, ?_⟩,
    iU, hiUm, ⟨hiUne, hURne⟩, (drains_iff_end cells hiRlt iU).mpr hdr⟩
  · obtain ⟨⟨b, hb, c, hpl, hqc⟩, hs, hu⟩ := (unbuiltGate_iff cells hbuilt iR q).mp hq
    exact mem_arr_iff_mem_TofOf.mpr (hqc ▸ hall b hb c hpl (hqc ▸ hs) (hqc ▸ hu))
  · cases hg : (Conformance.mkData (Conformance.mkWld cells)).gapSeeded iR with
    | false => rfl
    | true => exact absurd ((gapSeeded_iff_end cells hiRlt).mp hg) hgs

/-- The form `PillarOperational.nf` consumes. -/
theorem not_frozen_of_false (cells : Array C3) {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B)
    {i : ℕ} {pending : List ℕ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).frozen built i pending = false) :
    ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) B
      (TofOf (Conformance.mkWld cells) i) := by
  intro hc
  rw [frozen_complete cells hbuilt hpr hc] at h
  exact absurd h (by decide)

theorem reserveOk_sound (cells : Array C3) {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B)
    {i : ℕ} {pending : List ℕ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).reserveOk built i pending = true) :
    Reserved (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      ((pending.filter (fun j => j != i)).map (TofOf (Conformance.mkWld cells)))
      (B ∪ TofOf (Conformance.mkWld cells) i) := by
  simp only [Conformance.Data.reserveOk, mkData_w, List.all_eq_true, Bool.or_eq_true,
    beq_iff_eq] at h
  rintro R hR ⟨U, hU, hdr⟩
  obtain ⟨iR, hiRf, rfl⟩ := List.mem_map.mp hR
  obtain ⟨iU, hiUf, rfl⟩ := List.mem_map.mp hU
  rw [List.mem_filter] at hiRf hiUf
  obtain ⟨hiRm, hiRne⟩ := hiRf
  obtain ⟨hiUm, hiUne⟩ := hiUf
  simp only [bne_iff_ne, ne_eq] at hiRne hiUne
  have hiRlt := hpr iR hiRm
  have hRne : (TofOf (Conformance.mkWld cells) iR).Nonempty := mkWld_TofOf_nonempty cells hiRlt
  have hURne : iU ≠ iR := fun he => (drains_ne hdr hRne) (by rw [he])
  have hdrb : (Conformance.mkData (Conformance.mkWld cells)).drains iR iU = true :=
    (drains_iff_end cells hiRlt iU).mpr hdr
  rcases h iR hiRm with ((he | hno) | hgate) | hgs
  · exact absurd he hiRne
  · exfalso
    have hy : (pending.any fun j => ((j != i) && (j != iR)) &&
        (Conformance.mkData (Conformance.mkWld cells)).drains iR j) = true :=
      List.any_eq_true.mpr ⟨iU, hiUm, by simp [hiUne, hURne, hdrb]⟩
    rw [hy] at hno
    exact absurd hno (by decide)
  · left
    obtain ⟨q, hq, hnT⟩ := List.any_eq_true.mp hgate
    simp only [Bool.not_eq_true'] at hnT
    obtain ⟨⟨b, hb, c, hplus, hqc⟩, hs, hu⟩ := (unbuiltGate_iff cells hbuilt iR q).mp hq
    refine ⟨b, hb, c, hplus, by rw [← hqc]; exact hs, ?_⟩
    rw [Finset.mem_union, not_or]
    refine ⟨by rw [← hqc]; exact hu, ?_⟩
    intro hcon
    rw [mem_arr_iff_mem_TofOf.mpr (by rw [hqc]; exact hcon)] at hnT
    exact absurd hnT (by decide)
  · exact Or.inr ((gapSeeded_iff_end cells hiRlt).mp hgs)

/-! ## The positional cluster: the preemption guard and the entry corridor

**`preemptOk`, and why the plane "mismatch" was an artifact of where it was stated.** The
checker judges `walkReach built j (feetY + 1)`; `Conforming.preempt` wants
`WalkReach … (bT.y + 1) ∨ AccessAll` at the post-placement state. `WalkReach` is monotone
in its plane (`WalkReach.mono`, `Progress.lean:4431`), so the checker's arm gives the
model's first disjunct exactly when `feetY ≤ bT.y`, and when the hint sits higher it is the
model's SECOND disjunct that carries it — the anchored no-strand guard, which the order
pass checks separately at P3. Stated at the checker's own plane the row has no
side-condition at all, so that is how it is stated here; reconciling `feetY` with `bT.y`
belongs to `checkStep`, where `sh.supp.y < feetY` and `approachY` are both in scope.

**Every one of the five hypotheses is consumed in the direction that exists.** The row
must rule out five disjuncts to reach the sixth, and the polarities work out: `Gates` and
`PeelEligibleB` are pushed FORWARD into the checker (`gatesOk_iff`, `eligible_iff_end` —
both biconditionals), while `¬ Waiting` and `¬ Frozen` are used by contradiction against
the checker's positive disjuncts, so `waiting_iff`'s forward half and `frozen_sound` — the
SOUND direction, which is all tranche 1 proved — suffice. `frozen` never needs completeness
here, which is worth knowing before anyone spends it.

**`enterable`'s three arms are `DeliveredB`'s three disjuncts, and the row states what the
arms actually give.** The `last`-continuation arm is `Cont`'s support condition
(`Strategy.lean:518`) — NOT `ContB`'s, which additionally demands
`Escape Ext σ h (sh.support b).col` that the checker never tests; that corridor, if a
consumer wants it, comes from the placement's own `escapeCert` in the movement pass, and
must not be conjured here. The approach-band arm is `WalkReach`'s plane bound
(`Strategy.lean:508`).

**The wake arm is two arms, and finding out which was the round's real work.** Its two
shapes deliver against DIFFERENT model disjuncts, because they put their first pillar cell
in different columns. `gap` puts it at `b.down`, whose column is the block's own, and
`MintTouch` (`Braid.lean:352`) wants a corridor cardinally ADJACENT to that column — so the
any-neighbour test is exactly right and nothing is owed. `diag2` puts it at
`(b.side d).down`, one step over; the four columns cardinally adjacent to the BLOCK are
`b.col ± d` and `b.col ± perp`, and not one of them is adjacent to `b.col + d` (it is that
column itself, or diagonal, or two steps away), so `MintTouch` is unreachable from the
any-neighbour test — the intersection is empty, not merely narrow. What does fit is `ContB`
(`Braid.lean:329`): its altitude disjunct `(sh.support b).y + 1 = h` holds exactly at
`b.y - 2 + 1 = b.y - 1`, and it wants the corridor AT `(sh.support b).col = b.col + d`,
which IS one of the four. So the checker now pins that column for `diag2` and keeps
any-neighbour for `gap`, and the row's third conclusion is the two shapes' two corridor
forms. `shape_supp_inBox` pays the box side-condition for the pinned column out of the same
padding, which is why the row also asks for `s ∈ shapes b`.

All three corridor conclusions stop at `FloodReach`, which is exactly what `liveReach_iff`
delivers: `Escape` additionally demands `openCol` at every column, and
`escape_of_floodReach` charges `0 ≤ y` plus an exterior-unbuilt side condition for it. The
wake arm's own `0 ≤ b.y - 1` test is half of that and is carried in the conclusion; the
other half is ingestion, so the upgrade belongs to the consumer. `ShpOf` carries the
support, cells and approach across, and `inBox_nbr` pays `liveReach_iff`'s box condition out
of `mkWld`'s padding, which is why the row asks for `toPos b ∈ SchemOf cells`. -/

theorem preemptOk_sound (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hscaf : σ.scaf = ∅)
    {i : ℕ} {pending : List ℕ} {feetY : ℤ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).preemptOk built i pending feetY = true)
    {j : ℕ} (hj : j ∈ pending) (hji : j ≠ i)
    (hg : Gates (SchemOf cells) σ.built (TofOf (Conformance.mkWld cells) j))
    (hw : ¬ Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j \ σ.built))
    (hel : PeelEligibleB (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) (TofOf (Conformance.mkWld cells) j))
    (hfz : ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) σ.built
      (TofOf (Conformance.mkWld cells) j)) :
    WalkReach (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j \ σ.built) (feetY + 1) := by
  simp only [Conformance.Data.preemptOk, mkData_w, List.all_eq_true, Bool.or_eq_true,
    beq_iff_eq, Bool.not_eq_true'] at h
  rcases h j hj with (((((ha | hb) | hc) | hd) | he) | hf)
  · exact absurd ha hji
  · rw [(gatesOk_iff (w := Conformance.mkWld cells) (i := j)
      (T := TofOf (Conformance.mkWld cells) j)
      (mkWld_schem cells) hbuilt (fun c => mem_TofOf.symm)).mpr hg.1] at hb
    exact absurd hb (by decide)
  · exact absurd ((waiting_iff (D := Conformance.mkData (Conformance.mkWld cells)) (i := j)
      (T := TofOf (Conformance.mkWld cells) j)
      (mkWld_schem cells) hbuilt (fun c => mem_TofOf.symm) hscaf).mp hc) hw
  · rw [(eligible_iff_end cells j pending (hpr j hj)).mpr hel] at hd
    exact absurd hd (by decide)
  · exact absurd (frozen_sound (cells := cells) (B := σ.built) (i := j) (pending := pending)
      hbuilt hpr he) hfz
  · exact (walkReach_iff (D := Conformance.mkData (Conformance.mkWld cells)) (i := j)
      (T := TofOf (Conformance.mkWld cells) j) (h := feetY + 1)
      (mkWld_schem cells) hbuilt (fun c => mem_TofOf.symm) hscaf).mp hf

theorem shape_supp_inBox (cells : Array C3) {b : C3} {s : Shp}
    (hs : s ∈ Conformance.shapes b) (hb : toPos b ∈ SchemOf cells) :
    (Conformance.mkWld cells).inBox (s.supp.x, s.supp.z) = true := by
  simp only [Conformance.shapes, List.mem_cons, List.mem_flatMap] at hs
  rcases hs with rfl | rfl | ⟨d, hd, hmem⟩
  · exact inBox_plus cells hb (Or.inl rfl)
  · exact inBox_plus cells hb (Or.inl rfl)
  · simp only [List.not_mem_nil, or_false] at hmem
    rw [dirs_eq] at hd
    rcases hmem with rfl | rfl | rfl <;> exact inBox_plus cells hb (Or.inr ⟨d, hd, rfl⟩)

theorem enterable_sound (cells : Array C3) {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B)
    {b : C3} {s : Shp} {S : Shape} (hs : s ∈ Conformance.shapes b) (hcorr : ShpOf b s S)
    (hb : toPos b ∈ SchemOf cells) {last : Option ℕ} {feetY : ℤ}
    (h : (Conformance.mkData (Conformance.mkWld cells)).enterable built b s last feetY = true) :
    (∃ l, last = some l ∧
        (S.support (toPos b) ∈ TofOf (Conformance.mkWld cells) l ∨
          ∃ x ∈ TofOf (Conformance.mkWld cells) l, ∃ d ∈ dirs,
            S.support (toPos b) = x.side d)) ∨
    (approachY S (toPos b) ≤ feetY ∧
      ∃ ct, FloodReach (ExtOf (Conformance.mkWld cells)) B (approachY S (toPos b)) ∅ ct ∧
        colAdj (toPos b).col ct) ∨
    (feetY = (toPos b).y - 1 ∧ 0 ≤ (toPos b).y - 1 ∧
      ((∃ ct, FloodReach (ExtOf (Conformance.mkWld cells)) B ((toPos b).y - 1) ∅ ct ∧
          colAdj (toPos b).col ct) ∨
        FloodReach (ExtOf (Conformance.mkWld cells)) B ((toPos b).y - 1) ∅
          (S.support (toPos b)).col)) := by
  obtain ⟨-, hsupp, -, happ⟩ := hcorr
  simp only [Conformance.Data.enterable, mkData_w, Bool.or_eq_true, Bool.and_eq_true,
    List.any_eq_true, beq_iff_eq, decide_eq_true_eq] at h
  have hreach : ∀ (y : ℤ) (d : ℤ × ℤ), d ∈ Builder.dirs →
      (Conformance.liveReach (Conformance.mkWld cells) built y).contains
          (b.x + d.1, b.z + d.2) = true →
      ∃ ct, FloodReach (ExtOf (Conformance.mkWld cells)) B y ∅ ct ∧ colAdj (toPos b).col ct := by
    intro y d hd hc
    exact ⟨(b.x + d.1, b.z + d.2),
      (liveReach_iff (w := Conformance.mkWld cells) (B := B) (y := y) _ hbuilt
        (inBox_nbr (bandCorr_mkWld cells).pad hb hd)).mp hc, ⟨d, hd, rfl⟩⟩
  rcases h with (h1 | h2) | h3
  · left
    split at h1
    · rename_i _ l
      refine ⟨l, rfl, ?_⟩
      simp only [Bool.or_eq_true, Array.any_eq_true', List.any_eq_true, beq_iff_eq] at h1
      rcases h1 with ⟨x, hx, hxe⟩ | ⟨x, hx, d, hd, hxd⟩
      · exact Or.inl (by rw [← hsupp, ← hxe]; exact mem_TofOf.mpr hx)
      · refine Or.inr ⟨toPos x, mem_TofOf.mpr hx, d, by rwa [dirs_eq] at hd, ?_⟩
        rw [← hsupp, ← hxd]
        simp
    · simp at h1
  · obtain ⟨hap, d, hd, hc⟩ := h2
    exact Or.inr (Or.inl ⟨happ ▸ hap, happ ▸ hreach s.approach d (by rwa [dirs_eq] at hd) hc⟩)
  · obtain ⟨⟨-, hfy⟩, hy0⟩ := h3.1
    refine Or.inr (Or.inr ⟨hfy, hy0, ?_⟩)
    have hc := h3.2
    split at hc
    · refine Or.inr ?_
      rw [← hsupp]
      exact (liveReach_iff (w := Conformance.mkWld cells) (B := B) (y := b.y - 1) _ hbuilt
        (shape_supp_inBox cells hs hb)).mp hc
    · obtain ⟨d, hd, hcc⟩ := List.any_eq_true.mp hc
      exact Or.inl (hreach (b.y - 1) d (by rwa [dirs_eq] at hd) hcc)

/-! ### The corridor, at the model's exterior

`Escape` carries the same `Ext` parameter, so the same swap is owed there — and it comes
almost free: an `Escape` seed at an `extOf` column is a `FloodReach` over `σ.built`
(`extOf` is antitone in the schematic, so a beyond-the-schematic column is beyond the
built set too), and `escape_of_floodReach` converts it back. No second ray argument. -/

theorem extOf_antitone {S S' : Finset Pos} (h : S' ⊆ S) {c : ℤ × ℤ} (hc : extOf S c) :
    extOf S' c := by
  rcases hc with hx | hx | hx | hx
  · exact Or.inl fun q hq => hx q (h hq)
  · exact Or.inr (Or.inl fun q hq => hx q (h hq))
  · exact Or.inr (Or.inr (Or.inl fun q hq => hx q (h hq)))
  · exact Or.inr (Or.inr (Or.inr fun q hq => hx q (h hq)))

theorem escape_extMono {Ext Ext' : ℤ × ℤ → Prop} (hmono : ∀ c, Ext c → Ext' c)
    {σ : State} {y : ℤ} {c : ℤ × ℤ} (h : Escape Ext σ y c) : Escape Ext' σ y c := by
  induction h with
  | ext hc hopen => exact .ext (hmono _ hc) hopen
  | step _ hadj hopen ih => exact ih.step hadj hopen

theorem escape_of_extOf {w : Wld} {S : Finset Pos} {σ : State} {y : ℤ} {c : ℤ × ℤ}
    (hy : 0 ≤ y) (hbs : ∀ p ∈ σ.built, p ∈ S)
    (hext : ∀ e : ℤ × ℤ, ExtOf w e → colPos e y ∉ σ.built ∧ colPos e (y + 1) ∉ σ.built)
    (hc : extOf S c) : Escape (ExtOf w) σ y c :=
  escape_of_floodReach hy hext (floodReach_of_extOf (extOf_antitone hbs hc))

theorem escape_ext_iff (cells : Array C3) {σ : State} {y : ℤ} (c : ℤ × ℤ) (hy : 0 ≤ y)
    (hbs : ∀ p ∈ σ.built, p ∈ SchemOf cells)
    (hext : ∀ e : ℤ × ℤ, ExtOf (Conformance.mkWld cells) e →
      colPos e y ∉ σ.built ∧ colPos e (y + 1) ∉ σ.built) :
    Escape (ExtOf (Conformance.mkWld cells)) σ y c ↔ Escape (extOf (SchemOf cells)) σ y c := by
  constructor
  · exact escape_extMono (fun c' h => extOf_of_ExtOf cells h)
  · intro h
    induction h with
    | ext hc _ => exact escape_of_extOf hy hbs hext hc
    | step _ hadj hopen ih => exact ih.step hadj hopen

theorem liveReach_iff_escape_end (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    {y : ℤ} (c : Col) (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hin : (Conformance.mkWld cells).inBox c = true) (hy : 0 ≤ y)
    (hbs : ∀ p ∈ σ.built, p ∈ SchemOf cells) :
    (Conformance.liveReach (Conformance.mkWld cells) built y).contains c = true ↔
      Escape (extOf (SchemOf cells)) σ y c := by
  have hext : ∀ e : ℤ × ℤ, ExtOf (Conformance.mkWld cells) e →
      colPos e y ∉ σ.built ∧ colPos e (y + 1) ∉ σ.built := by
    intro e he
    exact ⟨ext_not_built (mkWld_pad cells) hbs he y,
      ext_not_built (mkWld_pad cells) hbs he (y + 1)⟩
  exact (liveReach_iff_escape c hbuilt hin hy hext).trans (escape_ext_iff cells c hy hbs hext)

/-! ## The navmesh: `climbSet` against `Climb`

The fourth BFS-computes-an-inductive-closure row, after the band flood, the erasure scan
and the slicer. What is new is the *step relation*: the flood steps on one negative guard
(`¬ bandBlocked`), the slicer on one positive one (`schem.contains`), but a navmesh move
carries seven side conditions, three of them conditional on the move's own Δy.

So the row opens with a table check rather than an invariant. `moveOK_iff` proves the
checker's twelve-move guard chain and `Climb.step`'s side conditions are the same
relation, cell for cell:

| `Climb.step` | checker |
| --- | --- |
| `hadj : colAdj q.col r.col` | `(dx, dz) ∈ dirs`, destination `MC3 a dx dy dz` |
| `hy : r.y ∈ {q.y - 1, q.y, q.y + 1}` | `dy ∈ [-1, 0, 1]` |
| `hstand : σ.solid r.down` | `canStand`'s first conjunct |
| `hcell : ¬ σ.solid r` | `canStand`'s second |
| `hhead : ¬ σ.solid r.up` | `canStand`'s third |
| `hdesc : r.y = q.y - 1 → ¬ σ.solid r.up.up` | `dy == -1 && solid.contains (MC3 b 0 2 0)` |
| `hasc : r.y = q.y + 1 → ¬ σ.solid q.up.up` | `dy == 1 && solid.contains (MC3 a 0 2 0)` |

The two conditional guards are the interesting entries: the checker states them as
*conjunctions with the Δy test*, the model as *implications from the Δy fact*, and those
agree only because the destination's Δy is determined by the move — which is why the
correspondence is a theorem and not a reading. `walkAbsorb` and `climbAbsorb` apply the
identical chain (`walkAbsorb` adds only the early exit on hitting its target before the
push), so both loops walk this same graph.

The rest is the `CompFix` shape: soundness carries `Climb`-reachability from the seed
along every push, and completeness at exit is closure under one legal move, which inverts
`Climb`'s own closure. The fuel is the semantic one — `canStand` puts a solid cell under
every queued stance and `c ↦ c.down` is injective, so the queue injects into `solid`. -/

@[simp] theorem toPos_MC3_down (c : C3) : toPos (Conformance.MC3 c 0 (-1) 0) = (toPos c).down := by
  apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.down]
  ring

@[simp] theorem toPos_MC3_up (c : C3) : toPos (Conformance.MC3 c 0 1 0) = (toPos c).up := by
  apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.up]

@[simp] theorem toPos_MC3_upup (c : C3) :
    toPos (Conformance.MC3 c 0 2 0) = (toPos c).up.up := by
  apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.up]
  ring

theorem mem_walkMoves {m : Int × Int × Int} :
    m ∈ Conformance.walkMoves ↔
      ((m.1, m.2.2) ∈ Conformance.dirs ∧ (m.2.1 = -1 ∨ m.2.1 = 0 ∨ m.2.1 = 1)) := by
  simp only [Conformance.walkMoves, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨d, hd, dy, hdy, rfl⟩
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hdy
    exact ⟨hd, hdy⟩
  · rintro ⟨hd, hdy⟩
    refine ⟨(m.1, m.2.2), hd, m.2.1, ?_, rfl⟩
    simp only [List.mem_cons, List.not_mem_nil, or_false]
    exact hdy

/-- The checker's one-move relation: `b` is one legal navmesh move from `a` — a move of
the twelve-move table whose destination is standable and whose vertical variants pass the
two headroom guards, exactly the guard chain `walkAbsorb`/`climbAbsorb` apply. -/
def MoveOK (solid : Std.HashSet C3) (a b : C3) : Prop :=
  ∃ m ∈ Conformance.walkMoves, b = Conformance.MC3 a m.1 m.2.1 m.2.2 ∧
    Conformance.canStand solid b = true ∧
    (m.2.1 = -1 → solid.contains (Conformance.MC3 b 0 2 0) = false) ∧
    (m.2.1 = 1 → solid.contains (Conformance.MC3 a 0 2 0) = false)

/-- `Climb.step`'s side conditions, packaged as a one-step relation. -/
def ClimbStep (σ : State) (q r : Pos) : Prop :=
  colAdj q.col r.col ∧ (r.y = q.y - 1 ∨ r.y = q.y ∨ r.y = q.y + 1) ∧
    σ.solid r.down ∧ ¬ σ.solid r ∧ ¬ σ.solid r.up ∧
    (r.y = q.y - 1 → ¬ σ.solid r.up.up) ∧ (r.y = q.y + 1 → ¬ σ.solid q.up.up)

theorem climb_of_step {σ : State} {p q r : Pos} (h : Climb σ p q) (hs : ClimbStep σ q r) :
    Climb σ p r :=
  h.step hs.1 hs.2.1 hs.2.2.1 hs.2.2.2.1 hs.2.2.2.2.1 hs.2.2.2.2.2.1 hs.2.2.2.2.2.2

/-- **The table check.** The checker's twelve-move guard chain and `Climb`'s per-step side
conditions are the same relation, cell for cell. -/
theorem moveOK_iff {solid : Std.HashSet C3} {σ : State}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c)) (a b : C3) :
    MoveOK solid a b ↔ ClimbStep σ (toPos a) (toPos b) := by
  have hfree : ∀ c : C3, solid.contains c = false ↔ ¬ σ.solid (toPos c) := by
    intro c
    rw [← hsolid c]
    cases h : solid.contains c <;> simp
  constructor
  · rintro ⟨m, hm, rfl, hst, hdesc, hasc⟩
    obtain ⟨hd, hdy⟩ := mem_walkMoves.mp hm
    have hstance := (canStand_iff (Conformance.MC3 a m.1 m.2.1 m.2.2) hsolid).mp hst
    refine ⟨⟨(m.1, m.2.2), by rw [← dirs_eq]; exact hd, ?_⟩, ?_,
      hstance.1, hstance.2.1, hstance.2.2, ?_, ?_⟩
    · simp [toPos, Pos.col, Conformance.MC3]
    · simp only [toPos_y, Conformance.MC3]
      rcases hdy with h | h | h <;> omega
    · intro hlow
      rw [← toPos_MC3_upup]
      refine (hfree _).mp (hdesc ?_)
      simp only [toPos_y, Conformance.MC3] at hlow
      omega
    · intro hhigh
      rw [← toPos_MC3_upup]
      refine (hfree _).mp (hasc ?_)
      simp only [toPos_y, Conformance.MC3] at hhigh
      omega
  · rintro ⟨⟨d, hd, hcol⟩, hy, hstand, hcell, hhead, hdesc, hasc⟩
    have hx : b.x = a.x + d.1 := by
      have := congrArg Prod.fst hcol; simpa [Pos.col, toPos] using this
    have hz : b.z = a.z + d.2 := by
      have := congrArg Prod.snd hcol; simpa [Pos.col, toPos] using this
    refine ⟨(d.1, (toPos b).y - (toPos a).y, d.2), mem_walkMoves.mpr ⟨by rw [dirs_eq]; exact hd,
      by simp only [toPos_y] at hy ⊢; omega⟩, ?_, ?_, ?_, ?_⟩
    · obtain ⟨bx, byy, bz⟩ := b
      simp only [Conformance.MC3, Conformance.C3.mk.injEq, toPos] at hx hz ⊢
      exact ⟨by omega, by omega, by omega⟩
    · exact (canStand_iff b hsolid).mpr ⟨hstand, hcell, hhead⟩
    · intro hlow
      refine (hfree _).mpr ?_
      have := hdesc (by simp only [toPos_y] at hlow ⊢; omega)
      rw [toPos_MC3_upup]
      exact this
    · intro hhigh
      refine (hfree _).mpr ?_
      have := hasc (by simp only [toPos_y] at hhigh ⊢; omega)
      rw [toPos_MC3_upup]
      exact this

/-! ### The absorb step

`climbIns` names the guard chain so the twelve moves can be folded over; the `hit` lemma
is the one that matters downstream — a legal move's destination is in `seen` after the
absorb, whether it was already there or the guards let it through. -/

def climbIns (solid : Std.HashSet C3) (a : C3) (s : Std.HashSet C3 × Array C3)
    (m : Int × Int × Int) : Std.HashSet C3 × Array C3 :=
  let b := Conformance.MC3 a m.1 m.2.1 m.2.2
  if s.1.contains b then s
  else if !Conformance.canStand solid b then s
  else if m.2.1 == (-1 : Int) && solid.contains (Conformance.MC3 b 0 2 0) then s
  else if m.2.1 == (1 : Int) && solid.contains (Conformance.MC3 a 0 2 0) then s
  else (s.1.insert b, s.2.push b)

theorem climbAbsorb_eq (solid : Std.HashSet C3) (a : C3) (st : Std.HashSet C3 × Array C3) :
    Conformance.climbAbsorb solid a st = Conformance.walkMoves.foldl (climbIns solid a) st := rfl

theorem climbIns_mono {solid : Std.HashSet C3} {a : C3} {s : Std.HashSet C3 × Array C3}
    {m : Int × Int × Int} {q : C3} (h : s.1.contains q = true) :
    (climbIns solid a s m).1.contains q = true := by
  unfold climbIns
  dsimp only
  split
  · exact h
  · split
    · exact h
    · split
      · exact h
      · split
        · exact h
        · simp [Std.HashSet.contains_insert, h]

theorem foldl_climbIns_mono {solid : Std.HashSet C3} {a : C3} :
    ∀ (l : List (Int × Int × Int)) (s : Std.HashSet C3 × Array C3) (q : C3),
      s.1.contains q = true → (l.foldl (climbIns solid a) s).1.contains q = true := by
  intro l
  induction l with
  | nil => intro s q h; exact h
  | cons b t ih => intro s q h; exact ih _ q (climbIns_mono h)

theorem climbIns_prefix (solid : Std.HashSet C3) (a : C3) (s : Std.HashSet C3 × Array C3)
    (m : Int × Int × Int) :
    ∃ t : List C3, (climbIns solid a s m).2.toList = s.2.toList ++ t := by
  unfold climbIns
  dsimp only
  split
  · exact ⟨[], by simp⟩
  · split
    · exact ⟨[], by simp⟩
    · split
      · exact ⟨[], by simp⟩
      · split
        · exact ⟨[], by simp⟩
        · exact ⟨[Conformance.MC3 a m.1 m.2.1 m.2.2], by simp⟩

theorem foldl_climbIns_prefix {solid : Std.HashSet C3} {a : C3} :
    ∀ (l : List (Int × Int × Int)) (s : Std.HashSet C3 × Array C3),
      ∃ t : List C3, (l.foldl (climbIns solid a) s).2.toList = s.2.toList ++ t := by
  intro l
  induction l with
  | nil => intro s; exact ⟨[], by simp⟩
  | cons b t ih =>
    intro s
    obtain ⟨t1, h1⟩ := climbIns_prefix solid a s b
    obtain ⟨t2, h2⟩ := ih (climbIns solid a s b)
    exact ⟨t1 ++ t2, by rw [List.foldl_cons, h2, h1, List.append_assoc]⟩

/-- The guard chain fires exactly on a legal move. -/
theorem climbIns_self {solid : Std.HashSet C3} {a : C3} {s : Std.HashSet C3 × Array C3}
    {m : Int × Int × Int}
    (hst : Conformance.canStand solid (Conformance.MC3 a m.1 m.2.1 m.2.2) = true)
    (hd : m.2.1 = -1 →
      solid.contains (Conformance.MC3 (Conformance.MC3 a m.1 m.2.1 m.2.2) 0 2 0) = false)
    (ha : m.2.1 = 1 → solid.contains (Conformance.MC3 a 0 2 0) = false) :
    (climbIns solid a s m).1.contains (Conformance.MC3 a m.1 m.2.1 m.2.2) = true := by
  unfold climbIns
  dsimp only
  split
  · next h => exact h
  · split
    · next h =>
      simp only [Bool.not_eq_true'] at h
      rw [h] at hst
      simp at hst
    · split
      · next h =>
        simp only [Bool.and_eq_true, beq_iff_eq] at h
        rw [hd h.1] at h
        exact absurd h.2 (by simp)
      · split
        · next h =>
          simp only [Bool.and_eq_true, beq_iff_eq] at h
          rw [ha h.1] at h
          exact absurd h.2 (by simp)
        · simp [Std.HashSet.contains_insert]

theorem foldl_climbIns_hit {solid : Std.HashSet C3} {a : C3} :
    ∀ (l : List (Int × Int × Int)) (s : Std.HashSet C3 × Array C3) (m : Int × Int × Int),
      m ∈ l → Conformance.canStand solid (Conformance.MC3 a m.1 m.2.1 m.2.2) = true →
      (m.2.1 = -1 →
        solid.contains (Conformance.MC3 (Conformance.MC3 a m.1 m.2.1 m.2.2) 0 2 0) = false) →
      (m.2.1 = 1 → solid.contains (Conformance.MC3 a 0 2 0) = false) →
      (l.foldl (climbIns solid a) s).1.contains (Conformance.MC3 a m.1 m.2.1 m.2.2) = true := by
  intro l
  induction l with
  | nil => intro s m hm; simp at hm
  | cons b t ih =>
    intro s m hm hst hd ha
    rcases List.mem_cons.mp hm with rfl | hm
    · exact foldl_climbIns_mono t _ _ (climbIns_self hst hd ha)
    · exact ih _ m hm hst hd ha

theorem climbAbsorb_hit {solid : Std.HashSet C3} {a b : C3} {st : Std.HashSet C3 × Array C3}
    (h : MoveOK solid a b) : (Conformance.climbAbsorb solid a st).1.contains b = true := by
  obtain ⟨m, hm, rfl, hst, hd, ha⟩ := h
  rw [climbAbsorb_eq]
  exact foldl_climbIns_hit _ st m hm hst hd ha

/-! ### The invariant and the semantic fuel

`ClimbFix` is `CompFix` with the connectivity carried by `Climb` instead of `sliceAdj`,
and without an `old` parameter: there is no outer loop here, so `seen` is *exactly* the
queue's content.

`climbFix_queue_le` is the semantic bound the scouting note promised, and it is
`array_size_le_card`'s argument with the injection made explicit: `stand` puts
`MC3 q 0 (-1) 0` in `solid` for every queued `q`, that map is injective, and the queue is
duplicate-free, so the queue injects into `solid`'s element list. `SolidOf` is the bridge
— the checker's solid set as a `Finset Pos` — and it costs one `Std.HashSet.length_toList`
to relate its cardinality back to `solid.size`. -/

structure ClimbFix (solid : Std.HashSet C3) (σ : State) (from_ : C3)
    (st : Std.HashSet C3 × Array C3) : Prop where
  stand : ∀ q ∈ st.2, Conformance.canStand solid q = true
  conn : ∀ q ∈ st.2, Climb σ (toPos from_) (toPos q)
  seenEq : ∀ q : C3, st.1.contains q = true ↔ q ∈ st.2
  nd : st.2.toList.Nodup

theorem climbIns_fix {solid : Std.HashSet C3} {σ : State} {from_ a : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    {st : Std.HashSet C3 × Array C3} {m : Int × Int × Int} (hm : m ∈ Conformance.walkMoves)
    (hcon : Climb σ (toPos from_) (toPos a)) (h : ClimbFix solid σ from_ st) :
    ClimbFix solid σ from_ (climbIns solid a st m) := by
  unfold climbIns
  dsimp only
  split
  · exact h
  · next g1 =>
    split
    · exact h
    · next g2 =>
      split
      · exact h
      · next g3 =>
        split
        · exact h
        · next g4 =>
          have hst : Conformance.canStand solid (Conformance.MC3 a m.1 m.2.1 m.2.2) = true := by
            simp only [Bool.not_eq_true'] at g2
            cases hc : Conformance.canStand solid (Conformance.MC3 a m.1 m.2.1 m.2.2) with
            | true => rfl
            | false => exact absurd hc g2
          have hd : m.2.1 = -1 →
              solid.contains (Conformance.MC3 (Conformance.MC3 a m.1 m.2.1 m.2.2) 0 2 0)
                = false := by
            intro he
            simp only [Bool.and_eq_true, beq_iff_eq, not_and] at g3
            exact bool_of_not (fun hcon2 => g3 he hcon2)
          have ha : m.2.1 = 1 → solid.contains (Conformance.MC3 a 0 2 0) = false := by
            intro he
            simp only [Bool.and_eq_true, beq_iff_eq, not_and] at g4
            exact bool_of_not (fun hcon2 => g4 he hcon2)
          have hmove : MoveOK solid a (Conformance.MC3 a m.1 m.2.1 m.2.2) :=
            ⟨m, hm, rfl, hst, hd, ha⟩
          have hclimb : Climb σ (toPos from_) (toPos (Conformance.MC3 a m.1 m.2.1 m.2.2)) :=
            climb_of_step hcon ((moveOK_iff hsolid a _).mp hmove)
          have hnc : Conformance.MC3 a m.1 m.2.1 m.2.2 ∉ st.2 := by
            intro hmem
            rw [(h.seenEq _).mpr hmem] at g1
            exact absurd g1 (by simp)
          have hins : ∀ q : C3,
              (st.1.insert (Conformance.MC3 a m.1 m.2.1 m.2.2)).contains q = true ↔
                Conformance.MC3 a m.1 m.2.1 m.2.2 = q ∨ st.1.contains q = true := by
            intro q
            simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]
          refine ⟨?_, ?_, ?_, ?_⟩
          · intro q hq
            rcases Array.mem_push.mp hq with hq | rfl
            · exact h.stand q hq
            · exact hst
          · intro q hq
            rcases Array.mem_push.mp hq with hq | rfl
            · exact h.conn q hq
            · exact hclimb
          · intro q
            rw [hins q, Array.mem_push]
            constructor
            · rintro (rfl | hq)
              · exact Or.inr rfl
              · exact Or.inl ((h.seenEq q).mp hq)
            · rintro (hq | rfl)
              · exact Or.inr ((h.seenEq q).mpr hq)
              · exact Or.inl rfl
          · rw [Array.toList_push, List.nodup_append]
            refine ⟨h.nd, List.nodup_singleton _, ?_⟩
            intro x hx y hy
            rw [List.mem_singleton] at hy
            subst hy
            intro hxy
            exact hnc (Array.mem_toList_iff.mp (hxy ▸ hx))

theorem foldl_climbIns_fix {solid : Std.HashSet C3} {σ : State} {from_ a : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hcon : Climb σ (toPos from_) (toPos a)) :
    ∀ (l : List (Int × Int × Int)) (st : Std.HashSet C3 × Array C3),
      (∀ m ∈ l, m ∈ Conformance.walkMoves) → ClimbFix solid σ from_ st →
      ClimbFix solid σ from_ (l.foldl (climbIns solid a) st) := by
  intro l
  induction l with
  | nil => intro st _ h; exact h
  | cons b t ih =>
    intro st hl h
    exact ih _ (fun m hm => hl m (List.mem_cons_of_mem _ hm))
      (climbIns_fix hsolid (hl b (List.mem_cons_self ..)) hcon h)

theorem climbAbsorb_fix {solid : Std.HashSet C3} {σ : State} {from_ a : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    {st : Std.HashSet C3 × Array C3} (ha : a ∈ st.2) (h : ClimbFix solid σ from_ st) :
    ClimbFix solid σ from_ (Conformance.climbAbsorb solid a st) := by
  rw [climbAbsorb_eq]
  exact foldl_climbIns_fix hsolid (h.conn a ha) _ st (fun _ hm => hm) h

/-! ### The semantic fuel bound -/

def SolidOf (solid : Std.HashSet C3) : Finset Pos := (solid.toList.map toPos).toFinset

theorem mem_SolidOf {solid : Std.HashSet C3} {q : C3} :
    toPos q ∈ SolidOf solid ↔ solid.contains q = true := by
  simp only [SolidOf, List.mem_toFinset, List.mem_map]
  constructor
  · rintro ⟨c, hc, he⟩
    rw [← toPos_injective he]
    exact Std.HashSet.mem_iff_contains.mp (Std.HashSet.mem_toList.mp hc)
  · intro h
    exact ⟨q, Std.HashSet.mem_toList.mpr (Std.HashSet.mem_iff_contains.mpr h), rfl⟩

theorem solidOf_card_le (solid : Std.HashSet C3) : (SolidOf solid).card ≤ solid.size := by
  have h := List.toFinset_card_le (solid.toList.map toPos)
  rw [List.length_map, Std.HashSet.length_toList] at h
  exact h

theorem array_size_le_card_inj {A : Array C3} {S : Finset Pos} {f : C3 → Pos}
    (hf : Function.Injective f) (hnd : A.toList.Nodup) (hsub : ∀ q ∈ A, f q ∈ S) :
    A.size ≤ S.card := by
  have hnd' : (A.toList.map f).Nodup := hnd.map hf
  have hsub' : (A.toList.map f).toFinset ⊆ S := by
    intro x hx
    simp only [List.mem_toFinset, List.mem_map, Array.mem_toList_iff] at hx
    obtain ⟨c, hc, rfl⟩ := hx
    exact hsub c hc
  have hc := Finset.card_le_card hsub'
  rw [List.toFinset_card_of_nodup hnd', List.length_map] at hc
  simpa using hc

theorem MC3_down_inj : Function.Injective (fun c : C3 => toPos (Conformance.MC3 c 0 (-1) 0)) := by
  intro a b h
  obtain ⟨ax, ay, az⟩ := a
  obtain ⟨bx, byy, bz⟩ := b
  simp only [toPos, Conformance.MC3, Pos.mk.injEq] at h
  simp only [Conformance.C3.mk.injEq]
  exact ⟨by omega, by omega, by omega⟩

theorem climbFix_queue_le {solid : Std.HashSet C3} {σ : State} {from_ : C3}
    {seen : Std.HashSet C3} {queue : Array C3} (h : ClimbFix solid σ from_ (seen, queue)) :
    queue.size ≤ solid.size := by
  refine le_trans (array_size_le_card_inj MC3_down_inj h.nd ?_) (solidOf_card_le solid)
  intro q hq
  refine mem_SolidOf.mpr ?_
  have := h.stand q hq
  simp only [Conformance.canStand, Bool.and_eq_true] at this
  exact this.1.1

/-! ### The scan and the headline

The scan returns only its `seen` set, so the three conclusions are stated over the result
rather than over a final pair: soundness, monotonicity (the caller's seed survives), and
closure. Closure is where the fuel is spent, exactly as in `compScan_fix`: the
processed-prefix invariant plus `queue.size ≤ solid.size ≤ i` at exit means every queued
stance has had its twelve moves absorbed. -/

theorem climbScan_spec {solid : Std.HashSet C3} {σ : State} {from_ : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c)) :
    ∀ (fuel : ℕ) (seen : Std.HashSet C3) (queue : Array C3) (i : ℕ),
      ClimbFix solid σ from_ (seen, queue) →
      (∀ (k : ℕ) (hk : k < queue.size), k < i → ∀ b, MoveOK solid (queue[k]'hk) b →
        seen.contains b = true) →
      solid.size ≤ i + fuel →
      (∀ q, (Conformance.climbScan solid fuel seen queue i).contains q = true →
          Climb σ (toPos from_) (toPos q)) ∧
      (∀ q, seen.contains q = true →
          (Conformance.climbScan solid fuel seen queue i).contains q = true) ∧
      (∀ q, (Conformance.climbScan solid fuel seen queue i).contains q = true →
          ∀ b, MoveOK solid q b →
            (Conformance.climbScan solid fuel seen queue i).contains b = true) := by
  intro fuel
  induction fuel with
  | zero =>
    intro seen queue i hfix hproc hfuel
    have hq := climbFix_queue_le hfix
    refine ⟨fun q hqc => hfix.conn q ((hfix.seenEq q).mp hqc), fun q h => h, ?_⟩
    intro q hqc b hmove
    obtain ⟨k, hk, rfl⟩ := Array.mem_iff_getElem.mp ((hfix.seenEq q).mp hqc)
    have hk2 : k < queue.size := hk
    exact hproc k hk2 (by omega) b hmove
  | succ f ih =>
    intro seen queue i hfix hproc hfuel
    rw [Conformance.climbScan]
    by_cases hlt : i < queue.size
    · rw [dif_pos hlt]
      have hmem : queue[i]'hlt ∈ queue := Array.getElem_mem hlt
      have hfix' := climbAbsorb_fix hsolid hmem hfix
      obtain ⟨t, hpre0⟩ := foldl_climbIns_prefix (solid := solid) (a := queue[i]'hlt)
        Conformance.walkMoves (seen, queue)
      have hpre : (Conformance.climbAbsorb solid (queue[i]'hlt) (seen, queue)).2.toList
          = queue.toList ++ t := by rw [climbAbsorb_eq]; exact hpre0
      have hmono : ∀ m : C3, seen.contains m = true →
          (Conformance.climbAbsorb solid (queue[i]'hlt) (seen, queue)).1.contains m = true := by
        intro m hm
        rw [climbAbsorb_eq]
        exact foldl_climbIns_mono _ (seen, queue) m hm
      have hhit : ∀ b, MoveOK solid (queue[i]'hlt) b →
          (Conformance.climbAbsorb solid (queue[i]'hlt) (seen, queue)).1.contains b = true :=
        fun b hb => climbAbsorb_hit hb
      rcases hab : Conformance.climbAbsorb solid (queue[i]'hlt) (seen, queue) with ⟨seen', queue'⟩
      simp only [hab] at hfix' hpre hmono hhit
      dsimp only
      have hproc' : ∀ (k : ℕ) (hk : k < queue'.size), k < i + 1 → ∀ b,
          MoveOK solid (queue'[k]'hk) b → seen'.contains b = true := by
        intro k hk hki b hmove
        have hkc : k < queue.size := by omega
        have heq : queue'[k]'hk = queue[k]'hkc := prefix_getElem hpre k hkc hk
        rw [heq] at hmove
        by_cases hki2 : k < i
        · exact hmono b (hproc k hkc hki2 b hmove)
        · have hke : k = i := by omega
          subst hke
          exact hhit b hmove
      obtain ⟨s1, s2, s3⟩ := ih seen' queue' (i + 1) hfix' hproc' (by omega)
      exact ⟨s1, fun q hq => s2 q (hmono q hq), s3⟩
    · rw [dif_neg hlt]
      refine ⟨fun q hqc => hfix.conn q ((hfix.seenEq q).mp hqc), fun q h => h, ?_⟩
      intro q hqc b hmove
      obtain ⟨k, hk, rfl⟩ := Array.mem_iff_getElem.mp ((hfix.seenEq q).mp hqc)
      have hk2 : k < queue.size := hk
      exact hproc k hk2 (by omega) b hmove

/-- A set closed under one legal move inverts `Climb`'s closure. -/
theorem climb_closed {solid : Std.HashSet C3} {σ : State} {S : Std.HashSet C3}
    (hclosed : ∀ q, S.contains q = true → ∀ b, MoveOK solid q b → S.contains b = true)
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c)) {p x : Pos} :
    Climb σ p x → S.contains (ofPos p) = true → S.contains (ofPos x) = true := by
  intro hx
  induction hx with
  | refl => exact id
  | step hpq hadj hy hstand hcell hhead hdesc hasc ih =>
    intro hp
    refine hclosed _ (ih hp) _ ?_
    refine (moveOK_iff hsolid _ _).mpr ?_
    rw [toPos_ofPos, toPos_ofPos]
    exact ⟨hadj, hy, hstand, hcell, hhead, hdesc, hasc⟩

/-- The seed state both scans start from — the queue is the seed alone, `seen` is exactly
that queue, and the seed climbs to itself by `Climb.refl`. The only thing it wants is
standability, which is what the callers' first guard establishes. -/
theorem climbFix_seed {solid : Std.HashSet C3} {σ : State} {from_ : C3}
    (hfrom : Conformance.canStand solid from_ = true) :
    ClimbFix solid σ from_ ((∅ : Std.HashSet C3).insert from_, #[from_]) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro q hq; rw [show q = from_ from by simpa using hq]; exact hfrom
  · intro q hq; rw [show q = from_ from by simpa using hq]; exact Climb.refl
  · intro q
    simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]
    constructor
    · rintro (rfl | hq)
      · simp
      · simp at hq
    · intro hq
      refine Or.inl ?_
      have hqf : q = from_ := by simpa using hq
      exact hqf.symm
  · simp

/-- **`climbSet ↔ Climb`.** The navmesh BFS computes exactly the model's climb component
of its seed — the fourth BFS-computes-an-inductive-closure row. -/
theorem climbSet_iff {solid : Std.HashSet C3} {σ : State} {from_ : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hfrom : Conformance.canStand solid from_ = true) (c : C3) :
    (Conformance.climbSet solid from_).contains c = true ↔ Climb σ (toPos from_) (toPos c) := by
  have hinit : ClimbFix solid σ from_ ((∅ : Std.HashSet C3).insert from_, #[from_]) :=
    climbFix_seed hfrom
  have hproc0 : ∀ (k : ℕ) (hk : k < (#[from_] : Array C3).size), k < 0 → ∀ b,
      MoveOK solid ((#[from_] : Array C3)[k]'hk) b →
      ((∅ : Std.HashSet C3).insert from_).contains b = true :=
    fun k _ hk0 => absurd hk0 (Nat.not_lt_zero k)
  have hf0 : solid.size ≤ 0 + (solid.size + 1) := by omega
  obtain ⟨hsound, hmono, hclosed⟩ :=
    climbScan_spec hsolid (solid.size + 1) ((∅ : Std.HashSet C3).insert from_) #[from_] 0
      hinit hproc0 hf0
  have hcs : Conformance.climbSet solid from_
      = Conformance.climbScan solid (solid.size + 1) ((∅ : Std.HashSet C3).insert from_)
          #[from_] 0 := by
    unfold Conformance.climbSet
    have hne : ¬((!Conformance.canStand solid from_) = true) := by simp [hfrom]
    rw [if_neg hne]
  rw [hcs]
  refine ⟨hsound c, fun h => ?_⟩
  have hseed : (Conformance.climbScan solid (solid.size + 1)
      ((∅ : Std.HashSet C3).insert from_) #[from_] 0).contains (ofPos (toPos from_)) = true := by
    rw [ofPos_toPos]
    exact hmono from_ (by simp [Std.HashSet.contains_insert])
  have := climb_closed hclosed hsolid h hseed
  rwa [ofPos_toPos] at this

/-- Out of stance the BFS is empty, and the model agrees for everything but the seed
itself: `Climb.refl` holds at any position, standable or not. -/
theorem climbSet_empty {solid : Std.HashSet C3} {from_ : C3}
    (hfrom : Conformance.canStand solid from_ = false) :
    Conformance.climbSet solid from_ = ∅ := by
  unfold Conformance.climbSet
  have hp : (!Conformance.canStand solid from_) = true := by simp [hfrom]
  rw [if_pos hp]

/-! ## `walkConnected` against `Climb`

The same graph, hunted instead of enumerated. `walkAbsorb` is `climbAbsorb` with one
clause spliced in *after* the four guards — a move that lands on `to_` answers `none`
rather than pushing — and the fold's `match acc with | none => none` head carries that
verdict past every later move. So the two absorbs are not merely similar: whenever the
walk absorb survives its twelve moves it has computed the climb absorb, cell for cell
(`walkAbsorb_some`), and when it does not, the guards that fired before the exit are
exactly `MoveOK`'s, so `walkAbsorb_none` hands back a legal move onto `to_`
(`walkAbsorb_none`). Every climb-side lemma above — the fix, the prefix, the monotonicity,
the hit, the semantic fuel bound — is therefore reusable verbatim, and only two facts are
new. Both are about the exit clause.

The invariant gains one bit, carried as a hypothesis rather than as a fifth `ClimbFix`
field because the structure is shared with the climb row: `to_ ∉ seen`. It is what makes a
`false` verdict mean something, and it survives every absorb for a reason the exit clause
supplies for free — the push is unreachable for `to_`, since the exit fires first. At the
scan's end `seen` is closed under one legal move, holds `from_` and does not hold `to_`,
and `climb_closed` turns that into `¬ Climb`. That is `walkScan_leaf`, and it is the whole
completeness half; the soundness half is one `climb_of_step` at the exiting move.

One shape correction to record, since the branch order is easy to misread: the
`from_ == to_` shortcut *is* `Climb.refl` and needs nothing of its own, but it sits after
the standability test, so it is not free of `hfrom`. At a non-standable seed the checker
answers `false` where the model answers `Climb.refl`, and the row carries `hfrom` for
exactly the reason `climbSet_iff` does — `walkConnected_of_notStand` records the gap on
the other side. -/

/-- One move of the walk BFS's fold: `climbIns` with the early exit spliced in after the
four guards, and the `none` verdict propagated past every later move. -/
def walkIns (solid : Std.HashSet C3) (to_ a : C3)
    (acc : Option (Std.HashSet C3 × Array C3)) (m : Int × Int × Int) :
    Option (Std.HashSet C3 × Array C3) :=
  match acc with
  | none => none
  | some s =>
    let b := Conformance.MC3 a m.1 m.2.1 m.2.2
    if s.1.contains b then some s
    else if !Conformance.canStand solid b then some s
    else if m.2.1 == (-1 : Int) && solid.contains (Conformance.MC3 b 0 2 0) then some s
    else if m.2.1 == (1 : Int) && solid.contains (Conformance.MC3 a 0 2 0) then some s
    else if b == to_ then none
    else some (s.1.insert b, s.2.push b)

theorem walkAbsorb_eq (solid : Std.HashSet C3) (to_ a : C3) (st : Std.HashSet C3 × Array C3) :
    Conformance.walkAbsorb solid to_ a st
      = Conformance.walkMoves.foldl (walkIns solid to_ a) (some st) := rfl

theorem foldl_walkIns_none (solid : Std.HashSet C3) (to_ a : C3) :
    ∀ l : List (Int × Int × Int), l.foldl (walkIns solid to_ a) none = none := by
  intro l
  induction l with
  | nil => rfl
  | cons b t ih =>
    rw [List.foldl_cons, show walkIns solid to_ a none b = none from rfl]
    exact ih

/-- **The splice, one move at a time.** Either the exit clause did not fire — and then the
walk step is the climb step, and `to_` cannot have entered `seen`, because the only cell
inserted is one the clause just declared different from `to_` — or it did, and its four
predecessors are `MoveOK`'s guards at `to_`. -/
theorem walkIns_cases (solid : Std.HashSet C3) (to_ a : C3)
    (s : Std.HashSet C3 × Array C3) (m : Int × Int × Int) :
    (walkIns solid to_ a (some s) m = some (climbIns solid a s m) ∧
        (s.1.contains to_ = false → (climbIns solid a s m).1.contains to_ = false)) ∨
      (walkIns solid to_ a (some s) m = none ∧
        (m ∈ Conformance.walkMoves → MoveOK solid a to_)) := by
  unfold walkIns climbIns
  dsimp only
  split_ifs with g1 g2 g3 g4 g5
  · exact Or.inl ⟨rfl, fun h => h⟩
  · exact Or.inl ⟨rfl, fun h => h⟩
  · exact Or.inl ⟨rfl, fun h => h⟩
  · exact Or.inl ⟨rfl, fun h => h⟩
  · refine Or.inr ⟨rfl, fun hm => ?_⟩
    have hbt : Conformance.MC3 a m.1 m.2.1 m.2.2 = to_ := by simpa using g5
    have hst : Conformance.canStand solid to_ = true := by
      rw [← hbt]
      cases hc : Conformance.canStand solid (Conformance.MC3 a m.1 m.2.1 m.2.2) with
      | true => rfl
      | false => exact absurd (show (!Conformance.canStand solid _) = true by simp [hc]) g2
    have hd : m.2.1 = -1 → solid.contains (Conformance.MC3 to_ 0 2 0) = false := by
      intro he
      rw [← hbt]
      simp only [Bool.and_eq_true, beq_iff_eq, not_and] at g3
      exact bool_of_not (fun hcon => g3 he hcon)
    have ha : m.2.1 = 1 → solid.contains (Conformance.MC3 a 0 2 0) = false := by
      intro he
      simp only [Bool.and_eq_true, beq_iff_eq, not_and] at g4
      exact bool_of_not (fun hcon => g4 he hcon)
    exact ⟨m, hm, hbt.symm, hst, hd, ha⟩
  · refine Or.inl ⟨rfl, fun hto => ?_⟩
    simp only [Std.HashSet.contains_insert, hto, Bool.or_false]
    exact bool_of_not g5

theorem foldl_walkIns_cases (solid : Std.HashSet C3) (to_ a : C3) :
    ∀ (l : List (Int × Int × Int)), (∀ m ∈ l, m ∈ Conformance.walkMoves) →
      ∀ s : Std.HashSet C3 × Array C3,
        (l.foldl (walkIns solid to_ a) (some s) = some (l.foldl (climbIns solid a) s) ∧
            (s.1.contains to_ = false →
              (l.foldl (climbIns solid a) s).1.contains to_ = false)) ∨
          (l.foldl (walkIns solid to_ a) (some s) = none ∧ MoveOK solid a to_) := by
  intro l
  induction l with
  | nil => intro _ s; exact Or.inl ⟨rfl, fun h => h⟩
  | cons b t ih =>
    intro hl s
    rcases walkIns_cases solid to_ a s b with ⟨he, hkeep⟩ | ⟨he, hmove⟩
    · rcases ih (fun m hm => hl m (List.mem_cons_of_mem _ hm)) (climbIns solid a s b) with
        ⟨he', hkeep'⟩ | ⟨he', hmove'⟩
      · refine Or.inl ⟨by simp only [List.foldl_cons]; rw [he, he'], fun hto => ?_⟩
        simp only [List.foldl_cons]
        exact hkeep' (hkeep hto)
      · exact Or.inr ⟨by rw [List.foldl_cons, he, he'], hmove'⟩
    · exact Or.inr ⟨by rw [List.foldl_cons, he, foldl_walkIns_none],
        hmove (hl b (List.mem_cons_self ..))⟩

/-- A surviving walk absorb has computed the climb absorb, and has not admitted `to_`. -/
theorem walkAbsorb_some {solid : Std.HashSet C3} {to_ a : C3}
    {st st' : Std.HashSet C3 × Array C3}
    (h : Conformance.walkAbsorb solid to_ a st = some st') :
    st' = Conformance.climbAbsorb solid a st ∧
      (st.1.contains to_ = false → st'.1.contains to_ = false) := by
  rcases foldl_walkIns_cases solid to_ a Conformance.walkMoves (fun _ hm => hm) st with
    ⟨he, hkeep⟩ | ⟨he, _⟩
  · rw [walkAbsorb_eq, he] at h
    have hst : st' = Conformance.walkMoves.foldl (climbIns solid a) st := (Option.some.inj h).symm
    exact ⟨by rw [hst, climbAbsorb_eq], fun hto => by rw [hst]; exact hkeep hto⟩
  · rw [walkAbsorb_eq, he] at h
    exact absurd h (by simp)

/-- An exiting walk absorb has found a legal move onto `to_`. -/
theorem walkAbsorb_none {solid : Std.HashSet C3} {to_ a : C3}
    {st : Std.HashSet C3 × Array C3} (h : Conformance.walkAbsorb solid to_ a st = none) :
    MoveOK solid a to_ := by
  rcases foldl_walkIns_cases solid to_ a Conformance.walkMoves (fun _ hm => hm) st with
    ⟨he, _⟩ | ⟨_, hmove⟩
  · rw [walkAbsorb_eq, he] at h
    exact absurd h (by simp)
  · exact hmove

/-- **The completeness half.** Once the scan has absorbed every queued stance, `seen` is
closed under one legal move; it holds the seed and not the target, so `climb_closed`
refutes the climb. -/
theorem walkScan_leaf {solid : Std.HashSet C3} {σ : State} {from_ to_ : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    {seen : Std.HashSet C3} {queue : Array C3} {i : ℕ}
    (hfix : ClimbFix solid σ from_ (seen, queue))
    (hseed : seen.contains from_ = true) (hto : seen.contains to_ = false)
    (hproc : ∀ (k : ℕ) (hk : k < queue.size), k < i → ∀ b, MoveOK solid (queue[k]'hk) b →
      seen.contains b = true)
    (hdone : queue.size ≤ i) :
    ¬ Climb σ (toPos from_) (toPos to_) := by
  intro h
  have hclosed : ∀ q, seen.contains q = true → ∀ b, MoveOK solid q b →
      seen.contains b = true := by
    intro q hq b hmove
    obtain ⟨k, hk, rfl⟩ := Array.mem_iff_getElem.mp ((hfix.seenEq q).mp hq)
    have hk2 : k < queue.size := hk
    exact hproc k hk2 (by omega) b hmove
  have hs : seen.contains (ofPos (toPos from_)) = true := by rw [ofPos_toPos]; exact hseed
  have hcon := climb_closed hclosed hsolid h hs
  rw [ofPos_toPos, hto] at hcon
  exact absurd hcon (by simp)

theorem walkScan_spec {solid : Std.HashSet C3} {σ : State} {from_ to_ : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c)) :
    ∀ (fuel : ℕ) (seen : Std.HashSet C3) (queue : Array C3) (i : ℕ),
      ClimbFix solid σ from_ (seen, queue) →
      seen.contains from_ = true →
      seen.contains to_ = false →
      (∀ (k : ℕ) (hk : k < queue.size), k < i → ∀ b, MoveOK solid (queue[k]'hk) b →
        seen.contains b = true) →
      solid.size ≤ i + fuel →
      (Conformance.walkScan solid to_ fuel seen queue i = true ↔
        Climb σ (toPos from_) (toPos to_)) := by
  intro fuel
  induction fuel with
  | zero =>
    intro seen queue i hfix hseed hto hproc hfuel
    have hq := climbFix_queue_le hfix
    rw [show Conformance.walkScan solid to_ 0 seen queue i = false from rfl]
    exact ⟨fun h => absurd h (by simp),
      fun h => absurd h (walkScan_leaf hsolid hfix hseed hto hproc (by omega))⟩
  | succ f ih =>
    intro seen queue i hfix hseed hto hproc hfuel
    rw [Conformance.walkScan]
    by_cases hlt : i < queue.size
    · rw [dif_pos hlt]
      have hmem : queue[i]'hlt ∈ queue := Array.getElem_mem hlt
      rcases hab : Conformance.walkAbsorb solid to_ (queue[i]'hlt) (seen, queue) with
        _ | ⟨seen', queue'⟩
      · refine ⟨fun _ => ?_, fun _ => rfl⟩
        exact climb_of_step (hfix.conn _ hmem)
          ((moveOK_iff hsolid _ _).mp (walkAbsorb_none hab))
      · obtain ⟨heq, hkeep⟩ := walkAbsorb_some hab
        have hfix' : ClimbFix solid σ from_ (seen', queue') := by
          rw [heq]; exact climbAbsorb_fix hsolid hmem hfix
        obtain ⟨t, hpre0⟩ := foldl_climbIns_prefix (solid := solid) (a := queue[i]'hlt)
          Conformance.walkMoves (seen, queue)
        have hpre : queue'.toList = queue.toList ++ t := by
          rw [show queue' = (Conformance.climbAbsorb solid (queue[i]'hlt) (seen, queue)).2 from
            congrArg Prod.snd heq, climbAbsorb_eq]
          exact hpre0
        have hmono : ∀ m : C3, seen.contains m = true → seen'.contains m = true := by
          intro m hm
          rw [show seen' = (Conformance.climbAbsorb solid (queue[i]'hlt) (seen, queue)).1 from
            congrArg Prod.fst heq, climbAbsorb_eq]
          exact foldl_climbIns_mono _ (seen, queue) m hm
        have hhit : ∀ b, MoveOK solid (queue[i]'hlt) b → seen'.contains b = true := by
          intro b hb
          rw [show seen' = (Conformance.climbAbsorb solid (queue[i]'hlt) (seen, queue)).1 from
            congrArg Prod.fst heq]
          exact climbAbsorb_hit hb
        have hproc' : ∀ (k : ℕ) (hk : k < queue'.size), k < i + 1 → ∀ b,
            MoveOK solid (queue'[k]'hk) b → seen'.contains b = true := by
          intro k hk hki b hmove
          have hkc : k < queue.size := by
            have : queue.toList.length ≤ queue'.toList.length := by rw [hpre]; simp
            simp only [Array.length_toList] at this
            omega
          have heqg : queue'[k]'hk = queue[k]'hkc := prefix_getElem hpre k hkc hk
          rw [heqg] at hmove
          by_cases hki2 : k < i
          · exact hmono b (hproc k hkc hki2 b hmove)
          · have hke : k = i := by omega
            subst hke
            exact hhit b hmove
        exact ih seen' queue' (i + 1) hfix' (hmono from_ hseed) (hkeep hto) hproc' (by omega)
    · rw [dif_neg hlt]
      exact ⟨fun h => absurd h (by simp),
        fun h => absurd h (walkScan_leaf hsolid hfix hseed hto hproc (by omega))⟩

/-- **`walkConnected ↔ Climb`.** The target-hunting BFS answers `true` exactly when the
model's navmesh connects the two stances. Same graph as `climbSet`, same fuel, one extra
branch. -/
theorem walkConnected_iff {solid : Std.HashSet C3} {σ : State} {from_ to_ : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hfrom : Conformance.canStand solid from_ = true) :
    Conformance.walkConnected solid from_ to_ = true ↔ Climb σ (toPos from_) (toPos to_) := by
  unfold Conformance.walkConnected
  rw [if_neg (show ¬((!Conformance.canStand solid from_) = true) by simp [hfrom])]
  by_cases heq : from_ = to_
  · subst heq
    rw [if_pos (show (from_ == from_) = true by simp)]
    exact ⟨fun _ => Climb.refl, fun _ => rfl⟩
  · rw [if_neg (show ¬((from_ == to_) = true) by simpa using heq)]
    refine walkScan_spec hsolid (solid.size + 1) ((∅ : Std.HashSet C3).insert from_)
      #[from_] 0 (climbFix_seed hfrom) (by simp [Std.HashSet.contains_insert]) ?_
      (fun k _ hk0 => absurd hk0 (Nat.not_lt_zero k)) (by omega)
    simp only [Std.HashSet.contains_insert, Std.HashSet.contains_empty, Bool.or_false]
    exact bool_of_not (by simpa using heq)

/-- Out of stance the hunt is `false`, and the model disagrees only at the seed itself:
`Climb.refl` holds at any position, standable or not — the same seed-side gap
`climbSet_empty` records. -/
theorem walkConnected_of_notStand {solid : Std.HashSet C3} {from_ to_ : C3}
    (hfrom : Conformance.canStand solid from_ = false) :
    Conformance.walkConnected solid from_ to_ = false := by
  unfold Conformance.walkConnected
  rw [if_pos (show (!Conformance.canStand solid from_) = true by simp [hfrom])]

/-! ## The corridor: `flatEscapes` against `Escape`

The fifth flood, and the first that is not `floodBy`. Three things are structurally new.

**It is seeded at one column and exits by leaving.** `floodBy` seeds the exterior ring and
asks whether a column was reached; `flatScan` seeds the *query* column and answers `true`
the moment it dequeues an unsealed column outside the extents. So the direction of travel
is reversed relative to `Escape`, whose chains are rooted at `Ext`. The reversal costs no
symmetry lemma, because the invariant is carried in implication form: `hback` says every
queued column `m` satisfies `Escape Ext σ y m → Escape Ext σ y seed`, which is the reversed
chain packaged as a function. At the exit the dequeued column is `Ext` and open, so
`Escape.ext` supplies its antecedent and `hback` walks the chain home. The completeness
half reverses the same way — the induction on the `Escape` derivation carries
`R.contains c = true → False` as its motive and steps *backwards* along `colAdj.symm`.

**The exit test is `extOf`, spelled in extents.** `c.1 < minX || c.1 > maxX || ...` is
`extOf`'s four-way disjunction whenever the four extents are attained by schematic cells,
which is `extOf_iff_outOfBounds`. The row itself is stated over an abstract `Ext` with that
equivalence as a hypothesis, so a consumer may instantiate at `extOf (SchemOf cells)` or at
the raw test, whichever it holds. No ray argument is needed here: unlike `floodBy`, this
flood *does* leave the box, so the two exteriors coincide on the nose rather than up to
`floodReach_of_extOf`.

**Scaffold-blindness is a hypothesis, not a claim.** `Escape`'s `openCol` reads `σ.built`
and nothing else — deliberately, since the scaffold fiat makes scaffolds passable — and the
checker's `sealing` is filled by the terrain pass and by `.place`, never by `.scaffold`. The
two therefore agree, and the agreement enters as `hseal`, asked for only at the two rows the
corridor reads. That restriction is what makes the terrain harmless: `hseal` is a claim about
rows `y` and `y + 1` under `0 ≤ y`, and the movement pass runs in raw trace coordinates where
the shift has not yet been applied, so where the shift enters is exactly here — a consumer
discharging `hseal` post-shift finds terrain at `y ≤ -1` and invisible. Nothing in this row
knows that; it knows only what `hseal` says.

The fuel is the geometric kind. Only an in-extent column expands, so every queued column is
the seed or a cardinal neighbour of an in-extent one, hence in the extents grown by one; a
duplicate-free list of those injects into `Icc ×ˢ Icc` plus the seed, and `flatFuel`'s two of
slack covers the degenerate boxes no caller can produce. -/

/-- `flatScan`'s exit test as arithmetic: outside the schematic's raw x/z extents. -/
def OutOfBounds (minX maxX minZ maxZ : ℤ) (c : Col) : Prop :=
  c.1 < minX ∨ maxX < c.1 ∨ c.2 < minZ ∨ maxZ < c.2

theorem out_test_iff {minX maxX minZ maxZ : ℤ} (c : Col) :
    ((decide (c.1 < minX) || decide (c.1 > maxX) || decide (c.2 < minZ) ||
        decide (c.2 > maxZ)) = true) ↔ OutOfBounds minX maxX minZ maxZ c := by
  simp only [Bool.or_eq_true, decide_eq_true_eq, gt_iff_lt, OutOfBounds, or_assoc]

/-- The extents name `extOf`. Each of the four disjuncts of `extOf` is a `∀` over the
schematic, and it collapses to a comparison against the extent exactly when that extent is
attained — which is what `min`/`max` over a nonempty block list delivers. -/
theorem extOf_iff_outOfBounds {S : Finset Pos} {minX maxX minZ maxZ : ℤ}
    (hx0 : ∃ q ∈ S, q.x = minX) (hx1 : ∃ q ∈ S, q.x = maxX)
    (hz0 : ∃ q ∈ S, q.z = minZ) (hz1 : ∃ q ∈ S, q.z = maxZ)
    (hb : ∀ q ∈ S, minX ≤ q.x ∧ q.x ≤ maxX ∧ minZ ≤ q.z ∧ q.z ≤ maxZ) (c : Col) :
    extOf S c ↔ OutOfBounds minX maxX minZ maxZ c := by
  obtain ⟨q0, hq0, hq0e⟩ := hx0
  obtain ⟨q1, hq1, hq1e⟩ := hx1
  obtain ⟨q2, hq2, hq2e⟩ := hz0
  obtain ⟨q3, hq3, hq3e⟩ := hz1
  unfold extOf OutOfBounds
  constructor
  · rintro (h | h | h | h)
    · exact Or.inl (by have := h q0 hq0; omega)
    · exact Or.inr (Or.inl (by have := h q1 hq1; omega))
    · exact Or.inr (Or.inr (Or.inl (by have := h q2 hq2; omega)))
    · exact Or.inr (Or.inr (Or.inr (by have := h q3 hq3; omega)))
  · rintro (h | h | h | h)
    · exact Or.inl fun q hq => by have := (hb q hq).1; omega
    · exact Or.inr (Or.inl fun q hq => by have := (hb q hq).2.1; omega)
    · exact Or.inr (Or.inr (Or.inl fun q hq => by have := (hb q hq).2.2.1; omega))
    · exact Or.inr (Or.inr (Or.inr fun q hq => by have := (hb q hq).2.2.2; omega))

/-- The corridor blocker: `sealing`'s two body rows are the negation of `openCol`. -/
theorem flat_sealed_iff {sealing : Std.HashSet C3} {σ : State} {y : ℤ} (hy : 0 ≤ y)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = y ∨ yy = y + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (c : Col) :
    (sealing.contains ⟨c.1, y, c.2⟩ || sealing.contains ⟨c.1, y + 1, c.2⟩) = true ↔
      ¬ openCol σ y c := by
  rw [Bool.or_eq_true, hseal c y (Or.inl rfl), hseal c (y + 1) (Or.inr rfl)]
  constructor
  · rintro (h | h) ⟨-, hn1, hn2⟩
    · exact hn1 h
    · exact hn2 h
  · intro h
    by_contra hcon
    exact h ⟨hy, fun hA => hcon (Or.inl hA), fun hB => hcon (Or.inr hB)⟩

theorem flat_open_iff {sealing : Std.HashSet C3} {σ : State} {y : ℤ} (hy : 0 ≤ y)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = y ∨ yy = y + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (c : Col) :
    (sealing.contains ⟨c.1, y, c.2⟩ || sealing.contains ⟨c.1, y + 1, c.2⟩) = false ↔
      openCol σ y c := by
  rw [Bool.eq_false_iff, ne_eq, flat_sealed_iff hy hseal c, not_not]

/-! ### The flat absorb

`flatAbsorb` is the plainest of the four: no bounds guard and no blocker, just the four
neighbours behind a `seen` check. The spec is `floodAbsorb_spec`'s with both guards
deleted. -/

def flatIns (c : Col) (s : Std.HashSet Col × Array Col) (d : ℤ × ℤ) :
    Std.HashSet Col × Array Col :=
  if !s.1.contains (c.1 + d.1, c.2 + d.2) then
    (s.1.insert (c.1 + d.1, c.2 + d.2), s.2.push (c.1 + d.1, c.2 + d.2))
  else s

theorem flatAbsorb_eq (st : Std.HashSet Col × Array Col) (c : Col) :
    Conformance.flatAbsorb st c = Conformance.dirs.foldl (flatIns c) st := rfl

theorem flat_absorb_fold_spec (c : Col) :
    ∀ (ds : List (ℤ × ℤ)) (R : Std.HashSet Col) (Q : Array Col),
      ∃ t : List Col,
        (ds.foldl (flatIns c) (R, Q)).2.toList = Q.toList ++ t ∧
        (∀ m, (ds.foldl (flatIns c) (R, Q)).1.contains m = true ↔
            R.contains m = true ∨ m ∈ t) ∧
        (∀ m ∈ t, (∃ d ∈ ds, m = (c.1 + d.1, c.2 + d.2)) ∧ R.contains m = false) ∧
        t.Nodup ∧
        (∀ d ∈ ds, (ds.foldl (flatIns c) (R, Q)).1.contains (c.1 + d.1, c.2 + d.2) = true) := by
  intro ds
  induction ds with
  | nil =>
    intro R Q
    exact ⟨[], by simp, by simp, by simp, by simp, by simp⟩
  | cons d ds ih =>
    intro R Q
    rw [List.foldl_cons]
    by_cases hg : (!R.contains (c.1 + d.1, c.2 + d.2)) = true
    · have habs : flatIns c (R, Q) d =
          (R.insert (c.1 + d.1, c.2 + d.2), Q.push (c.1 + d.1, c.2 + d.2)) := if_pos hg
      rw [habs]
      obtain ⟨t1, hq1, hc1, hp1, hnd1, hh1⟩ :=
        ih (R.insert (c.1 + d.1, c.2 + d.2)) (Q.push (c.1 + d.1, c.2 + d.2))
      simp only [Bool.not_eq_true'] at hg
      have hins : ∀ m, (R.insert (c.1 + d.1, c.2 + d.2)).contains m = true ↔
          m = (c.1 + d.1, c.2 + d.2) ∨ R.contains m = true := by
        intro m
        simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]
        exact ⟨fun h => h.imp Eq.symm id, fun h => h.imp Eq.symm id⟩
      have hnotmem : (c.1 + d.1, c.2 + d.2) ∉ t1 := by
        intro hm
        have := (hp1 _ hm).2
        rw [(hins _).mpr (Or.inl rfl)] at this
        exact absurd this (by decide)
      refine ⟨(c.1 + d.1, c.2 + d.2) :: t1, ?_, ?_, ?_, ?_, ?_⟩
      · rw [hq1, Array.toList_push, List.append_assoc, List.cons_append, List.nil_append]
      · intro m
        rw [hc1 m, hins m]
        constructor
        · rintro ((rfl | h) | h)
          · exact Or.inr (by simp)
          · exact Or.inl h
          · exact Or.inr (List.mem_cons_of_mem _ h)
        · rintro (h | h)
          · exact Or.inl (Or.inr h)
          · rcases List.mem_cons.mp h with rfl | h
            · exact Or.inl (Or.inl rfl)
            · exact Or.inr h
      · intro m hm
        rcases List.mem_cons.mp hm with rfl | hm
        · exact ⟨⟨d, by simp, rfl⟩, hg⟩
        · obtain ⟨⟨d', hd', p3⟩, p4⟩ := hp1 m hm
          refine ⟨⟨d', List.mem_cons_of_mem _ hd', p3⟩, ?_⟩
          by_contra hcon
          rw [Bool.not_eq_false] at hcon
          rw [(hins m).mpr (Or.inr hcon)] at p4
          exact absurd p4 (by decide)
      · exact List.nodup_cons.mpr ⟨hnotmem, hnd1⟩
      · intro d' hd'
        rcases List.mem_cons.mp hd' with rfl | hd'
        · exact (hc1 _).mpr (Or.inl ((hins _).mpr (Or.inl rfl)))
        · exact hh1 d' hd'
    · have habs : flatIns c (R, Q) d = (R, Q) := if_neg hg
      rw [habs]
      obtain ⟨t1, hq1, hc1, hp1, hnd1, hh1⟩ := ih R Q
      refine ⟨t1, hq1, hc1, ?_, hnd1, ?_⟩
      · intro m hm
        obtain ⟨⟨d', hd', p3⟩, p4⟩ := hp1 m hm
        exact ⟨⟨d', List.mem_cons_of_mem _ hd', p3⟩, p4⟩
      · intro d' hd'
        rcases List.mem_cons.mp hd' with rfl | hd'
        · have hR : R.contains (c.1 + d'.1, c.2 + d'.2) = true := by
            by_contra hcon
            rw [Bool.not_eq_true] at hcon
            exact hg (by simp [hcon])
          exact (hc1 _).mpr (Or.inl hR)
        · exact hh1 d' hd'

theorem flatAbsorb_spec (c : Col) (R : Std.HashSet Col) (Q : Array Col) :
    ∃ t : List Col,
      (Conformance.flatAbsorb (R, Q) c).2.toList = Q.toList ++ t ∧
      (∀ m, (Conformance.flatAbsorb (R, Q) c).1.contains m = true ↔
          R.contains m = true ∨ m ∈ t) ∧
      (∀ m ∈ t, colAdj c m ∧ R.contains m = false) ∧
      t.Nodup ∧
      (∀ n, colAdj c n → (Conformance.flatAbsorb (R, Q) c).1.contains n = true) := by
  rw [flatAbsorb_eq]
  obtain ⟨t, h1, h2, h3, h4, h5⟩ := flat_absorb_fold_spec c Conformance.dirs R Q
  refine ⟨t, h1, h2, ?_, h4, ?_⟩
  · intro m hm
    obtain ⟨⟨d, hd, p3⟩, p4⟩ := h3 m hm
    exact ⟨⟨d, hd, p3⟩, p4⟩
  · rintro n ⟨d, hd, rfl⟩
    exact h5 d hd

/-! ### The geometric fuel

Every queued column is the seed or a neighbour of an in-extent one, so it lives in the
extents grown by one; a duplicate-free list of those injects into a product of `Icc`s. -/

theorem flat_queue_le {seed : Col} {minX maxX minZ maxZ : ℤ} {Q : Array Col}
    (hnd : Q.toList.Nodup)
    (hbox : ∀ m ∈ Q.toList, m = seed ∨
      (minX - 1 ≤ m.1 ∧ m.1 ≤ maxX + 1 ∧ minZ - 1 ≤ m.2 ∧ m.2 ≤ maxZ + 1)) :
    Q.toList.length ≤ (maxX - minX + 3).toNat * (maxZ - minZ + 3).toNat + 1 := by
  have hsub : Q.toList.toFinset ⊆
      insert seed ((Finset.Icc (minX - 1) (maxX + 1)) ×ˢ (Finset.Icc (minZ - 1) (maxZ + 1))) := by
    intro m hm
    rw [List.mem_toFinset] at hm
    rcases hbox m hm with rfl | hb
    · exact Finset.mem_insert_self _ _
    · refine Finset.mem_insert_of_mem ?_
      simp only [Finset.mem_product, Finset.mem_Icc]
      exact ⟨⟨hb.1, hb.2.1⟩, hb.2.2.1, hb.2.2.2⟩
  have hcard := Finset.card_le_card hsub
  rw [List.toFinset_card_of_nodup hnd] at hcard
  refine le_trans hcard (le_trans (Finset.card_insert_le _ _) ?_)
  rw [Finset.card_product, Int.card_Icc, Int.card_Icc]
  have e1 : maxX + 1 + 1 - (minX - 1) = maxX - minX + 3 := by ring
  have e2 : maxZ + 1 + 1 - (minZ - 1) = maxZ - minZ + 3 := by ring
  rw [e1, e2]

/-! ### The scan

The hypothesis roster is `floodScan_spec`'s, re-aimed. `hexp` is the same "pending or
expanded" disjunction, but what "expanded" means has absorbed the exit test: an expanded
column that is open is *not* `Ext` — that is the fact the `false` verdict is made of — and
all four of its neighbours are reached. `hback` is the reversal, and `hbox`/`hnd` are the
fuel. -/

theorem flatScan_leaf {σ : State} {Ext : ℤ × ℤ → Prop}
    {y : ℤ} {seed : Col} {R : Std.HashSet Col} {Q : Array Col} {i : ℕ}
    (hseedR : R.contains seed = true)
    (hexp : ∀ m, R.contains m = true → m ∈ Q.toList.drop i ∨
      (openCol σ y m → ¬ Ext m ∧ ∀ n, colAdj m n → R.contains n = true))
    (hdrop : Q.toList.drop i = []) :
    ¬ Escape Ext σ y seed := by
  have hclosed : ∀ m, R.contains m = true → openCol σ y m →
      ¬ Ext m ∧ ∀ n, colAdj m n → R.contains n = true := by
    intro m hm
    rcases hexp m hm with h | h
    · rw [hdrop] at h; exact absurd h (by simp)
    · exact h
  have key : ∀ c, Escape Ext σ y c → R.contains c = true → False := by
    intro c h
    induction h with
    | ext hExt hopen => exact fun hc => (hclosed _ hc hopen).1 hExt
    | @step a b _ hadj hopen ih =>
      intro hb
      exact ih ((hclosed b hb hopen).2 a hadj.symm)
  exact fun h => key seed h hseedR

theorem flatScan_spec {sealing : Std.HashSet C3} {σ : State} {Ext : ℤ × ℤ → Prop}
    {y : ℤ} {minX maxX minZ maxZ : ℤ} {seed : Col} (hy : 0 ≤ y)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = y ∨ yy = y + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (hext : ∀ c : Col, Ext c ↔ OutOfBounds minX maxX minZ maxZ c) :
    ∀ (fuel : ℕ) (R : Std.HashSet Col) (Q : Array Col) (i : ℕ),
      (∀ m ∈ Q.toList, R.contains m = true) →
      Q.toList.Nodup →
      (∀ m ∈ Q.toList, m = seed ∨
        (minX - 1 ≤ m.1 ∧ m.1 ≤ maxX + 1 ∧ minZ - 1 ≤ m.2 ∧ m.2 ≤ maxZ + 1)) →
      (∀ m ∈ Q.toList, Escape Ext σ y m → Escape Ext σ y seed) →
      R.contains seed = true →
      (∀ m, R.contains m = true → m ∈ Q.toList.drop i ∨
        (openCol σ y m → ¬ Ext m ∧ ∀ n, colAdj m n → R.contains n = true)) →
      Conformance.flatFuel minX maxX minZ maxZ ≤ fuel + i →
      (Conformance.flatScan sealing y minX maxX minZ maxZ fuel R Q i = true ↔
        Escape Ext σ y seed) := by
  intro fuel
  induction fuel with
  | zero =>
    intro R Q i hqsub hnd hbox hback hseedR hexp hfuel
    have hlen := flat_queue_le (seed := seed) hnd hbox
    have hdrop : Q.toList.drop i = [] := by
      refine List.drop_eq_nil_iff.mpr ?_
      simp only [Conformance.flatFuel] at hfuel
      omega
    rw [show Conformance.flatScan sealing y minX maxX minZ maxZ 0 R Q i = false from rfl]
    exact ⟨fun h => absurd h (by simp),
      fun h => absurd h (flatScan_leaf (Ext := Ext) hseedR hexp hdrop)⟩
  | succ fuel ih =>
    intro R Q i hqsub hnd hbox hback hseedR hexp hfuel
    rw [Conformance.flatScan]
    by_cases hlt : i < Q.size
    · rw [dif_pos hlt]
      dsimp only
      have hbq : Q[i]'hlt ∈ Q.toList := by
        rw [← Array.getElem_toList hlt]
        exact List.getElem_mem _
      have hilen : i + 1 ≤ Q.toList.length := by rw [Array.length_toList]; omega
      by_cases hsealed : (sealing.contains ⟨(Q[i]'hlt).1, y, (Q[i]'hlt).2⟩ ||
          sealing.contains ⟨(Q[i]'hlt).1, y + 1, (Q[i]'hlt).2⟩) = true
      · rw [if_pos hsealed]
        have hnotopen : ¬ openCol σ y (Q[i]'hlt) := (flat_sealed_iff hy hseal _).mp hsealed
        refine ih R Q (i + 1) hqsub hnd hbox hback hseedR ?_ (by omega)
        intro m hm
        rcases hexp m hm with h | h
        · rw [List.drop_eq_getElem_cons (by omega : i < Q.toList.length)] at h
          rcases List.mem_cons.mp h with h | h
          · refine Or.inr ?_
            rw [Array.getElem_toList hlt] at h
            subst h
            exact fun hop => absurd hop hnotopen
          · exact Or.inl h
        · exact Or.inr h
      · rw [if_neg hsealed]
        have hopen : openCol σ y (Q[i]'hlt) :=
          (flat_open_iff hy hseal _).mp (bool_of_not hsealed)
        by_cases hout : OutOfBounds minX maxX minZ maxZ (Q[i]'hlt)
        · rw [if_pos ((out_test_iff _).mpr hout)]
          refine ⟨fun _ => ?_, fun _ => rfl⟩
          exact hback _ hbq (Escape.ext ((hext _).mpr hout) hopen)
        · rw [if_neg (fun hc => hout ((out_test_iff _).mp hc))]
          have hin : minX ≤ (Q[i]'hlt).1 ∧ (Q[i]'hlt).1 ≤ maxX ∧
              minZ ≤ (Q[i]'hlt).2 ∧ (Q[i]'hlt).2 ≤ maxZ := by
            unfold OutOfBounds at hout
            omega
          obtain ⟨t, hq1, hc1, hp1, hnd1, hh1⟩ := flatAbsorb_spec (Q[i]'hlt) R Q
          rcases hab : Conformance.flatAbsorb (R, Q) (Q[i]'hlt) with ⟨R', Q'⟩
          simp only [hab] at hq1 hc1 hh1
          dsimp only
          have hRR' : ∀ n, R.contains n = true → R'.contains n = true :=
            fun n h => (hc1 n).mpr (Or.inl h)
          have hqsub' : ∀ m ∈ Q'.toList, R'.contains m = true := by
            intro m hm
            rw [hq1, List.mem_append] at hm
            rcases hm with hm | hm
            · exact hRR' m (hqsub m hm)
            · exact (hc1 m).mpr (Or.inr hm)
          have hdisj : ∀ m ∈ Q.toList, m ∉ t := by
            intro m hm hmt
            have := (hp1 m hmt).2
            rw [hqsub m hm] at this
            exact absurd this (by decide)
          have hnd' : Q'.toList.Nodup := by
            rw [hq1]
            refine List.nodup_append.mpr ⟨hnd, hnd1, ?_⟩
            rintro a ha b hb rfl
            exact hdisj a ha hb
          have hbox' : ∀ m ∈ Q'.toList, m = seed ∨
              (minX - 1 ≤ m.1 ∧ m.1 ≤ maxX + 1 ∧ minZ - 1 ≤ m.2 ∧ m.2 ≤ maxZ + 1) := by
            intro m hm
            rw [hq1, List.mem_append] at hm
            rcases hm with hm | hm
            · exact hbox m hm
            · obtain ⟨⟨d, hd, rfl⟩, -⟩ := hp1 m hm
              refine Or.inr ?_
              simp only [Builder.dirs, List.mem_cons, List.not_mem_nil, or_false] at hd
              rcases hd with rfl | rfl | rfl | rfl <;> dsimp only <;> omega
          have hback' : ∀ m ∈ Q'.toList, Escape Ext σ y m → Escape Ext σ y seed := by
            intro m hm hesc
            rw [hq1, List.mem_append] at hm
            rcases hm with hm | hm
            · exact hback m hm hesc
            · obtain ⟨hadj, -⟩ := hp1 m hm
              exact hback _ hbq (hesc.step hadj.symm hopen)
          have hdropQ' : Q'.toList.drop (i + 1) = Q.toList.drop (i + 1) ++ t := by
            rw [hq1, List.drop_append_of_le_length hilen]
          have hexp' : ∀ m, R'.contains m = true → m ∈ Q'.toList.drop (i + 1) ∨
              (openCol σ y m → ¬ Ext m ∧ ∀ n, colAdj m n → R'.contains n = true) := by
            intro m hm
            rcases (hc1 m).mp hm with h | h
            · rcases hexp m h with hd | hd
              · rw [List.drop_eq_getElem_cons (by omega : i < Q.toList.length)] at hd
                rcases List.mem_cons.mp hd with hd | hd
                · refine Or.inr fun _ => ?_
                  rw [Array.getElem_toList hlt] at hd
                  subst hd
                  exact ⟨fun hE => hout ((hext _).mp hE), fun n hadj => hh1 n hadj⟩
                · exact Or.inl (by rw [hdropQ']; exact List.mem_append_left _ hd)
              · exact Or.inr fun hop =>
                  ⟨(hd hop).1, fun n hadj => hRR' n ((hd hop).2 n hadj)⟩
            · exact Or.inl (by rw [hdropQ']; exact List.mem_append_right _ h)
          exact ih R' Q' (i + 1) hqsub' hnd' hbox' hback' (hRR' seed hseedR) hexp' (by omega)
    · rw [dif_neg hlt]
      have hdrop : Q.toList.drop i = [] := by
        refine List.drop_eq_nil_iff.mpr ?_
        rw [Array.length_toList]
        omega
      exact ⟨fun h => absurd h (by simp),
        fun h => absurd h (flatScan_leaf (Ext := Ext) hseedR hexp hdrop)⟩

/-- **`flatEscapes ↔ Escape`.** The validator's two-row corridor flood answers `true`
exactly when the model's player, feet at `feet.y`, can level-walk between `feet`'s column
and the exterior. `Ext` is abstract and pinned by `hext`; instantiate it at
`extOf (SchemOf cells)` through `extOf_iff_outOfBounds`. -/
theorem flatEscapes_iff {sealing : Std.HashSet C3} {σ : State} {Ext : ℤ × ℤ → Prop}
    {minX maxX minZ maxZ : ℤ} (feet : C3) (hy : 0 ≤ feet.y)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = feet.y ∨ yy = feet.y + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (hext : ∀ c : Col, Ext c ↔ OutOfBounds minX maxX minZ maxZ c) :
    Conformance.flatEscapes sealing minX maxX minZ maxZ feet = true ↔
      Escape Ext σ feet.y (feet.x, feet.z) := by
  unfold Conformance.flatEscapes
  refine flatScan_spec (seed := (feet.x, feet.z)) hy hseal hext
    (Conformance.flatFuel minX maxX minZ maxZ) _ _ 0 ?_ ?_ ?_ ?_ ?_ ?_ (by omega)
  · intro m hm
    simp at hm
    subst hm
    simp [Std.HashSet.contains_insert]
  · simp
  · intro m hm
    simp at hm
    exact Or.inl hm
  · intro m hm
    simp at hm
    subst hm
    exact fun h => h
  · simp [Std.HashSet.contains_insert]
  · intro m hm
    refine Or.inl ?_
    simp only [Std.HashSet.contains_insert, Std.HashSet.contains_empty, Bool.or_false,
      beq_iff_eq] at hm
    simp [hm.symm]

/-! ## The other corridor: `openRegion`, and what the "same thing" claim is worth

`Conformance.lean` documents `openRegion` as a memoised `flatEscapes` — "a cell at plane
`p` `flatEscapes` iff its column is here" — and `strandReason` spends the claim, reading
`openAt` where the certificate checks read `flatEscapes`. **One direction of that claim is
a theorem and the other is false.**

`openRegion` seeds the boundary ring of the extents padded by *three* and floods inward,
clipped to that padded box; `flatEscapes` seeds the query column and escapes the moment it
leaves the *unpadded* extents. So a column in `openRegion` carries an open chain whose root
is on or beyond the padded ring — and the padded ring is already outside the unpadded
extents, so that chain is a fortiori an `Escape` at `flatEscapes`' own exterior.
`escape_extMono` widens the exterior and `flatEscapes_iff` converts; the crossing argument
the checker would make by hand happens inside the latter's completeness half. That is
`openRegion_flatEscapes`, and it is unconditional.

The converse asks the annulus between the two boxes to be passable, and nothing makes it
so. Seal every column at `x = minX - 2` (and the three mirrors) at rows `p` and `p + 1` —
a fence two outside the extents, entirely legal `sealing` since terrain is unconstrained in
`x`/`z` — and an interior open column still `flatEscapes` (it exits at `minX - 1`, unsealed
and out of bounds) while `openRegion` is the annulus outside the fence alone (the ring at
`minX - 3` floods inward and stops at the fence), so the column is not in it. The two
predicates coincide exactly when no `sealing` cell at the plane's two rows sits outside the
raw extents; the corpus satisfies that because terrain sits below the schematic, but the
checker does not check it and the doc comment does not say it.

The direction that is a theorem is also the load-bearing one: `strandReason` uses `openAt`
as a *positive* witness (`corridorOpen` and the exit-plane search both require it), so a
`none` verdict is read through `openRegion → Escape`, which is what `openRegion_sound`
supplies. The other direction would only ever make the guard *stricter* than the model.

Soundness needs neither the seeding-completeness pass nor the fuel bound — it holds at
every fuel, including exhaustion — so what follows is the whole of the load-bearing half at
a fraction of `floodBy`'s cost. The reversal is `flatEscapes`' again, in the same
implication form. -/

/-- On or beyond the padded box's boundary ring — the exterior `openRegion` floods from,
`ExtOf`'s shape at an explicit box. -/
def RingExt (lox hix loz hiz : ℤ) : ℤ × ℤ → Prop :=
  fun c => ¬ (lox < c.1 ∧ c.1 < hix ∧ loz < c.2 ∧ c.2 < hiz)

/-- A column the seeding pass walks: one of its coordinates is at a box edge. -/
def OnRing (lox hix loz hiz : ℤ) (c : Col) : Prop :=
  c.1 = lox ∨ c.1 = hix ∨ c.2 = loz ∨ c.2 = hiz

theorem ringExt_of_onRing {lox hix loz hiz : ℤ} {c : Col} (h : OnRing lox hix loz hiz c) :
    RingExt lox hix loz hiz c := by
  rcases h with h | h | h | h <;> intro hcon <;> omega

def openIns (lox hix loz hiz : ℤ) (c : Col) (s : Std.HashSet Col × Array Col) (d : ℤ × ℤ) :
    Std.HashSet Col × Array Col :=
  if (c.1 + d.1) ≥ lox && (c.1 + d.1) ≤ hix && (c.2 + d.2) ≥ loz && (c.2 + d.2) ≤ hiz &&
      !s.1.contains (c.1 + d.1, c.2 + d.2) then
    (s.1.insert (c.1 + d.1, c.2 + d.2), s.2.push (c.1 + d.1, c.2 + d.2))
  else s

theorem openAbsorb_eq (lox hix loz hiz : ℤ) (st : Std.HashSet Col × Array Col) (c : Col) :
    Conformance.openAbsorb lox hix loz hiz st c
      = Conformance.dirs.foldl (openIns lox hix loz hiz c) st := rfl

theorem open_absorb_fold_prefix (lox hix loz hiz : ℤ) (c : Col) :
    ∀ (ds : List (ℤ × ℤ)) (st : Std.HashSet Col × Array Col),
      ∃ t : List Col,
        (ds.foldl (openIns lox hix loz hiz c) st).2.toList = st.2.toList ++ t ∧
        ∀ m ∈ t, ∃ d ∈ ds, m = (c.1 + d.1, c.2 + d.2) := by
  intro ds
  induction ds with
  | nil => intro st; exact ⟨[], by simp, by simp⟩
  | cons d ds ih =>
    intro st
    rw [List.foldl_cons]
    obtain ⟨t, ht, hmem⟩ := ih (openIns lox hix loz hiz c st d)
    have hstep : ∃ t0 : List Col,
        (openIns lox hix loz hiz c st d).2.toList = st.2.toList ++ t0 ∧
          ∀ m ∈ t0, m = (c.1 + d.1, c.2 + d.2) := by
      unfold openIns
      split
      · exact ⟨[(c.1 + d.1, c.2 + d.2)], by simp, by simp⟩
      · exact ⟨[], by simp, by simp⟩
    obtain ⟨t0, ht0, hmem0⟩ := hstep
    refine ⟨t0 ++ t, by rw [ht, ht0, List.append_assoc], ?_⟩
    intro m hm
    rcases List.mem_append.mp hm with hm | hm
    · exact ⟨d, by simp, hmem0 m hm⟩
    · obtain ⟨d', hd', he⟩ := hmem m hm
      exact ⟨d', List.mem_cons_of_mem _ hd', he⟩

theorem openAbsorb_prefix (lox hix loz hiz : ℤ) (c : Col) (st : Std.HashSet Col × Array Col) :
    ∃ t : List Col,
      (Conformance.openAbsorb lox hix loz hiz st c).2.toList = st.2.toList ++ t ∧
      ∀ m ∈ t, colAdj c m := by
  rw [openAbsorb_eq]
  obtain ⟨t, ht, hmem⟩ := open_absorb_fold_prefix lox hix loz hiz c Conformance.dirs st
  exact ⟨t, ht, fun m hm => hmem m hm⟩

/-! ### The seeded ring, soundness only

`openRegion` needs no completeness statement about its seeding — the load-bearing half only
has to know that everything the two `while`s put on the queue really is on the ring. -/

def ringIns (s : Std.HashSet Col × Array Col) (c : Col) : Std.HashSet Col × Array Col :=
  if !s.1.contains c then (s.1.insert c, s.2.push c) else s

theorem openSeed_eq (lox hix loz hiz : ℤ) :
    Conformance.openSeed lox hix loz hiz =
      (Conformance.intRange loz hiz).foldl
        (fun s z => ringIns (ringIns s (lox, z)) (hix, z))
        ((Conformance.intRange lox hix).foldl
          (fun s x => ringIns (ringIns s (x, loz)) (x, hiz))
          ((∅ : Std.HashSet Col), (#[] : Array Col))) := rfl

theorem ringIns_all {P : Col → Prop} {s : Std.HashSet Col × Array Col} {c : Col} (hP : P c)
    (h : ∀ m ∈ s.2.toList, P m) : ∀ m ∈ (ringIns s c).2.toList, P m := by
  unfold ringIns
  split
  · intro m hm
    rw [Array.toList_push, List.mem_append] at hm
    rcases hm with hm | hm
    · exact h m hm
    · simp only [List.mem_singleton] at hm
      exact hm ▸ hP
  · exact h

theorem foldl_ring_all {α : Type} {P : Col → Prop}
    (f : Std.HashSet Col × Array Col → α → Std.HashSet Col × Array Col)
    (hf : ∀ s a, (∀ m ∈ s.2.toList, P m) → ∀ m ∈ (f s a).2.toList, P m) :
    ∀ (l : List α) (s : Std.HashSet Col × Array Col), (∀ m ∈ s.2.toList, P m) →
      ∀ m ∈ (l.foldl f s).2.toList, P m := by
  intro l
  induction l with
  | nil => intro s h; exact h
  | cons a t ih => intro s h; exact ih _ (hf s a h)

theorem openSeed_onRing (lox hix loz hiz : ℤ) :
    ∀ m ∈ (Conformance.openSeed lox hix loz hiz).2.toList, OnRing lox hix loz hiz m := by
  rw [openSeed_eq]
  refine foldl_ring_all (P := OnRing lox hix loz hiz) _
    (fun s z h => ringIns_all (Or.inr (Or.inl rfl)) (ringIns_all (Or.inl rfl) h)) _ _ ?_
  refine foldl_ring_all (P := OnRing lox hix loz hiz) _
    (fun s x h => ringIns_all (Or.inr (Or.inr (Or.inr rfl)))
      (ringIns_all (Or.inr (Or.inr (Or.inl rfl))) h)) _ _ ?_
  simp

/-! ### The scan, soundness only -/

theorem openScan_sound {sealing : Std.HashSet C3} {σ : State} {Ext : ℤ × ℤ → Prop}
    {p : ℤ} {lox hix loz hiz : ℤ} (hp : 0 ≤ p)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = p ∨ yy = p + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built)) :
    ∀ (fuel : ℕ) (seen : Std.HashSet Col) (queue : Array Col) (region : Std.HashSet Col)
      (i : ℕ),
      (∀ m ∈ queue.toList, openCol σ p m → Escape Ext σ p m) →
      (∀ m, region.contains m = true → Escape Ext σ p m) →
      ∀ m, (Conformance.openScan sealing p lox hix loz hiz fuel seen queue region i).contains m
          = true → Escape Ext σ p m := by
  intro fuel
  induction fuel with
  | zero => intro seen queue region i _ hreg m hm; exact hreg m hm
  | succ fuel ih =>
    intro seen queue region i hq hreg
    rw [Conformance.openScan]
    by_cases hlt : i < queue.size
    · rw [dif_pos hlt]
      dsimp only
      have hbq : queue[i]'hlt ∈ queue.toList := by
        rw [← Array.getElem_toList hlt]
        exact List.getElem_mem _
      by_cases hsealed : (sealing.contains ⟨(queue[i]'hlt).1, p, (queue[i]'hlt).2⟩ ||
          sealing.contains ⟨(queue[i]'hlt).1, p + 1, (queue[i]'hlt).2⟩) = true
      · rw [if_pos hsealed]
        exact ih seen queue region (i + 1) hq hreg
      · rw [if_neg hsealed]
        have hopen : openCol σ p (queue[i]'hlt) :=
          (flat_open_iff hp hseal _).mp (bool_of_not hsealed)
        have hesc : Escape Ext σ p (queue[i]'hlt) := hq _ hbq hopen
        obtain ⟨t, ht, hadj⟩ :=
          openAbsorb_prefix lox hix loz hiz (queue[i]'hlt) (seen, queue)
        rcases hab : Conformance.openAbsorb lox hix loz hiz (seen, queue) (queue[i]'hlt) with
          ⟨seen', queue'⟩
        simp only [hab] at ht
        dsimp only
        refine ih seen' queue' (region.insert (queue[i]'hlt)) (i + 1) ?_ ?_
        · intro m hm hopm
          rw [ht, List.mem_append] at hm
          rcases hm with hm | hm
          · exact hq m hm hopm
          · exact hesc.step (hadj m hm) hopm
        · intro m hm
          simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq] at hm
          rcases hm with rfl | hm
          · exact hesc
          · exact hreg m hm
    · rw [dif_neg hlt]
      exact hreg

/-- **`openRegion` is sound for `Escape`.** Every column the ring flood collects at plane
`p` really is level-walkable to the padded box's boundary. -/
theorem openRegion_sound {sealing : Std.HashSet C3} {σ : State} {minX maxX minZ maxZ p : ℤ}
    (hp : 0 ≤ p)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = p ∨ yy = p + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (c : Col) (h : (Conformance.openRegion sealing minX maxX minZ maxZ p).contains c = true) :
    Escape (RingExt (minX - 3) (maxX + 3) (minZ - 3) (maxZ + 3)) σ p c := by
  unfold Conformance.openRegion at h
  dsimp only at h
  refine openScan_sound (Ext := RingExt (minX - 3) (maxX + 3) (minZ - 3) (maxZ + 3)) hp hseal
    _ _ _ ∅ 0 (fun m hm hop => ?_) (fun m hm => absurd hm (by simp)) c h
  exact Escape.ext (ringExt_of_onRing (openSeed_onRing _ _ _ _ m hm)) hop

/-- **Half the documented claim, and the half that is spent.** A column in `openRegion`
does `flatEscapes`: its chain is rooted on or beyond the padded ring, which is already
outside the unpadded extents. The converse is false — see the section note. -/
theorem openRegion_flatEscapes {sealing : Std.HashSet C3} {σ : State}
    {minX maxX minZ maxZ : ℤ} (feet : C3) (hp : 0 ≤ feet.y)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = feet.y ∨ yy = feet.y + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (h : (Conformance.openRegion sealing minX maxX minZ maxZ feet.y).contains
        (feet.x, feet.z) = true) :
    Conformance.flatEscapes sealing minX maxX minZ maxZ feet = true := by
  refine (flatEscapes_iff (Ext := OutOfBounds minX maxX minZ maxZ) feet hp hseal
    (fun _ => Iff.rfl)).mpr ?_
  refine escape_extMono (fun c hc => ?_) (openRegion_sound hp hseal _ h)
  unfold RingExt at hc
  unfold OutOfBounds
  omega

/-! ## The movement pass's two invariants

The handler rows below all want facts the handlers do not test locally, and the first job
is to find out where those facts actually come from. Two answers, and neither is quite the
one the scouting note guessed.

**The standing invariant is not a loop invariant.** Round 14's scout said standability at
the feet is maintained by `movementReplay`'s loop. Reading the arms, it very nearly is —
`.walk` tests `canStand solid c` before moving, `.place` and `.scaffold` both close with
`canStand solid player` at the new perch, `.ret` tests `canStand solid c` — but there are
two holes. The loop never tests it at `t.start`, and **`.unscaffold` can break it**: the
erase removes `c` from `solid`, and if `c` was the block under the player's feet the first
`canStand` conjunct dies with it. The other two conjuncts only get easier, so the exact
repair is a side condition and not a new test: `canStand_erase` below asks only
`c ≠ player.down`.

That hole is reachable — `scaffold b` (the player ends at `b.up`), `unscaffold b`, and the
player is standing on nothing — but it is not exploitable in the direction that matters,
and the reason is worth recording. Every arm that *consumes* standability re-derives it:
`.walk` through `walkConnected`, whose first act is `canStand solid from_`; `.place` and
`.scaffold` through their certificate, since both `Cert` arms open with
`walkConnected vSolid vPlayer …` and so force `canStand vSolid vPlayer`. Only `.ret`
accepts a floorless player — and the model agrees with it, because `Maneuver` is a `Walk`
and `Walk` is floorless by the scaffold fiat. So the honest statement is not "the loop
maintains it" but **"every handler that needs it is handed it by its own certificate"**,
and the rows below take it as a hypothesis with that provenance named.

**The set discipline is a real invariant, and it is three-part.** `Live` records what the
writes actually maintain: `sealing ⊆ solid` (every `sealing` write is paired with a `solid`
write — terrain to both, `.place` to both, `.scaffold` to `solid` alone), `scafStanding ⊆
solid`, and `scafStanding ∩ sealing = ∅`. The three are not separable: `.place`'s
preservation of the first needs the second, and `.unscaffold`'s needs the third. Together
they are exactly the bridge the `.ret` drop and the corridor rows want —
`openCol_of_canStand` turns a checker `canStand` into a model `openCol`, which is
`flat_open_iff`'s `hseal` read in the other direction and is the one fact that connects the
`solid` world to the `built` world. -/

/-- The movement pass's set discipline, as the writes actually maintain it. -/
structure Live (solid sealing scafStanding : Std.HashSet C3) : Prop where
  sealSub : ∀ q : C3, sealing.contains q = true → solid.contains q = true
  scafSub : ∀ q : C3, scafStanding.contains q = true → solid.contains q = true
  scafClean : ∀ q : C3, scafStanding.contains q = true → sealing.contains q = false

theorem contains_insert_iff {s : Std.HashSet C3} (b q : C3) :
    (s.insert b).contains q = true ↔ b = q ∨ s.contains q = true := by
  simp only [Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq]

theorem contains_erase_iff {s : Std.HashSet C3} (c q : C3) :
    (s.erase c).contains q = true ↔ c ≠ q ∧ s.contains q = true := by
  simp only [Std.HashSet.contains_erase, Bool.and_eq_true, Bool.not_eq_true', beq_eq_false_iff_ne,
    ne_eq]

/-- `.place` writes both sets; the cell is fresh in `solid`, hence fresh in `scafStanding`. -/
theorem live_place {solid sealing scafStanding : Std.HashSet C3} {b : C3}
    (h : Live solid sealing scafStanding) (hair : solid.contains b = false) :
    Live (solid.insert b) (sealing.insert b) scafStanding := by
  have hnb : scafStanding.contains b = false := by
    by_contra hcon
    rw [Bool.not_eq_false] at hcon
    rw [h.scafSub b hcon] at hair
    exact absurd hair (by decide)
  refine ⟨fun q hq => ?_, fun q hq => ?_, fun q hq => ?_⟩
  · rcases (contains_insert_iff b q).mp hq with heq | hq
    · exact (contains_insert_iff b q).mpr (Or.inl heq)
    · exact (contains_insert_iff b q).mpr (Or.inr (h.sealSub q hq))
  · exact (contains_insert_iff b q).mpr (Or.inr (h.scafSub q hq))
  · have hqb : b ≠ q := by
      intro he
      rw [he, hq] at hnb
      exact absurd hnb (by decide)
    rw [Bool.eq_false_iff, ne_eq, contains_insert_iff]
    rintro (he | hc)
    · exact hqb he
    · rw [h.scafClean q hq] at hc
      exact absurd hc (by decide)

/-- `.scaffold` writes `solid` and `scafStanding` only; the cell is fresh in `solid`, hence
absent from `sealing`, which is what keeps the two disjoint. -/
theorem live_scaffold {solid sealing scafStanding : Std.HashSet C3} {b : C3}
    (h : Live solid sealing scafStanding) (hair : solid.contains b = false) :
    Live (solid.insert b) sealing (scafStanding.insert b) := by
  have hsb : sealing.contains b = false := by
    by_contra hcon
    rw [Bool.not_eq_false] at hcon
    rw [h.sealSub b hcon] at hair
    exact absurd hair (by decide)
  refine ⟨fun q hq => ?_, fun q hq => ?_, fun q hq => ?_⟩
  · exact (contains_insert_iff b q).mpr (Or.inr (h.sealSub q hq))
  · rcases (contains_insert_iff b q).mp hq with heq | hq
    · exact (contains_insert_iff b q).mpr (Or.inl heq)
    · exact (contains_insert_iff b q).mpr (Or.inr (h.scafSub q hq))
  · rcases (contains_insert_iff b q).mp hq with heq | hq
    · rw [← heq]; exact hsb
    · exact h.scafClean q hq

/-- `.unscaffold` erases from `solid` and `scafStanding`; disjointness is what says the
erase cannot drop a cell `sealing` still claims. -/
theorem live_unscaffold {solid sealing scafStanding : Std.HashSet C3} {c : C3}
    (h : Live solid sealing scafStanding) (hc : scafStanding.contains c = true) :
    Live (solid.erase c) sealing (scafStanding.erase c) := by
  refine ⟨fun q hq => ?_, fun q hq => ?_,
    fun q hq => h.scafClean q ((contains_erase_iff c q).mp hq).2⟩
  · refine (contains_erase_iff c q).mpr ⟨?_, h.sealSub q hq⟩
    intro he
    rw [he] at hc
    rw [h.scafClean q hc] at hq
    exact absurd hq (by decide)
  · obtain ⟨hne, hq⟩ := (contains_erase_iff c q).mp hq
    exact (contains_erase_iff c q).mpr ⟨hne, h.scafSub q hq⟩

/-! ### The bridge the drop obligation wants

`canStand` is about `solid` — terrain, placements and live scaffolds together — and
`openCol` is about `σ.built` alone. `Live.sealSub` plus `hseal` is exactly the passage
between them, and `0 ≤ y` is the clause `openCol` adds on its own account. -/

theorem openCol_of_canStand {solid sealing : Std.HashSet C3} {σ : State} {c : C3}
    (hsub : ∀ q : C3, sealing.contains q = true → solid.contains q = true)
    (hseal : ∀ (col : Col) (yy : ℤ), (yy = c.y ∨ yy = c.y + 1) →
      (sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built))
    (hy : 0 ≤ c.y) (h : Conformance.canStand solid c = true) :
    openCol σ c.y (c.x, c.z) := by
  simp only [Conformance.canStand, Bool.and_eq_true, Bool.not_eq_true'] at h
  obtain ⟨⟨-, hcell⟩, hhead⟩ := h
  refine ⟨hy, ?_, ?_⟩
  · intro hmem
    have hs := (hseal (c.x, c.z) c.y (Or.inl rfl)).mpr hmem
    rw [hsub _ hs] at hcell
    exact absurd hcell (by decide)
  · intro hmem
    have hs := (hseal (c.x, c.z) (c.y + 1) (Or.inr rfl)).mpr hmem
    have hup : Conformance.MC3 c 0 1 0 = (⟨(c.x, c.z).1, c.y + 1, (c.x, c.z).2⟩ : C3) := by
      simp [Conformance.MC3]
    rw [hup, hsub _ hs] at hhead
    exact absurd hhead (by decide)

/-! ### Standability under the two set updates -/

/-- The one side condition `.unscaffold` needs, and the whole of it: the erased cell is not
the block under the player's feet. The two clearance conjuncts only get easier. -/
theorem canStand_erase {solid : Std.HashSet C3} {c p : C3}
    (hne : c ≠ Conformance.MC3 p 0 (-1) 0) (h : Conformance.canStand solid p = true) :
    Conformance.canStand (solid.erase c) p = true := by
  simp only [Conformance.canStand, Bool.and_eq_true, Bool.not_eq_true'] at h ⊢
  obtain ⟨⟨hd, hcell⟩, hhead⟩ := h
  refine ⟨⟨(contains_erase_iff c _).mpr ⟨hne, hd⟩, ?_⟩, ?_⟩
  · rw [Bool.eq_false_iff, ne_eq, contains_erase_iff]
    rintro ⟨-, hc⟩
    rw [hcell] at hc
    exact absurd hc (by decide)
  · rw [Bool.eq_false_iff, ne_eq, contains_erase_iff]
    rintro ⟨-, hc⟩
    rw [hhead] at hc
    exact absurd hc (by decide)

/-- A distant stance survives an insert. -/
theorem canStand_insert {solid : Std.HashSet C3} {b p : C3} (h1 : b ≠ p)
    (h2 : b ≠ Conformance.MC3 p 0 1 0) (h : Conformance.canStand solid p = true) :
    Conformance.canStand (solid.insert b) p = true := by
  simp only [Conformance.canStand, Bool.and_eq_true, Bool.not_eq_true'] at h ⊢
  obtain ⟨⟨hd, hcell⟩, hhead⟩ := h
  refine ⟨⟨(contains_insert_iff b _).mpr (Or.inr hd), ?_⟩, ?_⟩
  · rw [Bool.eq_false_iff, ne_eq, contains_insert_iff]
    rintro (rfl | hc)
    · exact h1 rfl
    · rw [hcell] at hc; exact absurd hc (by decide)
  · rw [Bool.eq_false_iff, ne_eq, contains_insert_iff]
    rintro (rfl | hc)
    · exact h2 rfl
    · rw [hhead] at hc; exact absurd hc (by decide)

/-- **What the post-placement `canStand` gives back about the pre-placement world.** The
`.scaffold` arm never tests the two cells above the player's feet; its closing
`canStand (solid.insert b) b.up` does, and the insert cannot reach them. -/
theorem canStand_insert_head {solid : Std.HashSet C3} {b : C3}
    (h : Conformance.canStand (solid.insert b) (Conformance.MC3 b 0 1 0) = true) :
    solid.contains (Conformance.MC3 b 0 1 0) = false ∧
      solid.contains (Conformance.MC3 b 0 2 0) = false := by
  simp only [Conformance.canStand, Bool.and_eq_true, Bool.not_eq_true'] at h
  obtain ⟨⟨-, hcell⟩, hhead⟩ := h
  constructor
  · rw [Bool.eq_false_iff, ne_eq]
    intro hc
    rw [(contains_insert_iff b _).mpr (Or.inr hc)] at hcell
    exact absurd hcell (by decide)
  · rw [Bool.eq_false_iff, ne_eq]
    intro hc
    have he : Conformance.MC3 (Conformance.MC3 b 0 1 0) 0 1 0 = Conformance.MC3 b 0 2 0 := by
      simp only [Conformance.MC3, Conformance.C3.mk.injEq]
      exact ⟨by ring, by ring, by ring⟩
    rw [he, (contains_insert_iff b _).mpr (Or.inr hc)] at hhead
    exact absurd hhead (by decide)

/-- An air cell is above the ground plane: the model's ground is the whole `y < 0`
half-space, so anything the checker finds free of `solid` sits at `0 ≤ y`. This is what
says a scaffold cell is never a ground cell, without a word about the shift. -/
theorem nonneg_of_air {solid : Std.HashSet C3} {σ : State} {b : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hair : solid.contains b = false) : 0 ≤ b.y := by
  by_contra hcon
  rw [(hsolid b).mpr (Or.inl (by simp only [toPos_y]; omega))] at hair
  exact absurd hair (by decide)

/-! ## The step handlers

Each row is stated the way the briefing asks: **the handler's own tests, plus the standing
fact its certificate hands it, imply the model constructor's premises — minus the ones the
order pass owns.** Nothing is smuggled: every hypothesis is either a literal test of the
arm, a set-correspondence, or a named order-pass obligation.

The premise split, by constructor:

| `Step` premise | supplied by |
| --- | --- |
| `placeBlock.hair` | movement `if solid.contains b` |
| `placeBlock.hstance` | movement's two-armed stance test |
| `placeBlock.hstand`/`hhead` | the certificate's `walkConnected … player …` |
| `placeBlock.hb` | ingestion (the trace's block list) |
| `placeBlock.hgate` | **order pass** (`gatesOk`, per slice) |
| `scaffold.hcell` | movement `if solid.contains b` |
| `scaffold.hstand` | the certificate (`burstSolid ⊆ solid` carries this conjunct) |
| `scaffold.hhead1`/`hhead2` | the arm's **closing** `canStand` at `b.up` |
| `scaffold.hschem` | **order pass**, `Conformance.lean:1387` |
| `scaffold.hgate` | **order pass**, `Conformance.lean:1389` |
| `unscaffold.hc` | movement `if !scafStanding.contains c` |

Two entries deserve their own note. `placeBlock`'s support-face test — the checker's
`faces.any solid.contains` — has **no premise to discharge**: `Rules.lean` derives it from
the stance rather than assuming it, so the row simply does not consume it, and calling it
a missing premise would be a misreading. And `scaffold.hstand` is asked for as the bare
`solid.contains b.down` rather than a whole `canStand`, because that is the one conjunct
that survives the burst world: mid-burst the certificate is checked against `burstSolid`,
which is a subset of `solid`, so the footing conjunct transfers and the clearance conjuncts
do not — and the clearance conjuncts are exactly the ones the arm re-tests itself. -/

theorem place_step {solid : Std.HashSet C3} {σ : State} {schematic : Finset Pos}
    {player b : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hfeet : σ.feet = toPos player)
    (hair : solid.contains b = false)
    (hstance : (player == b ||
      (player.y == b.y + 1 &&
        Conformance.dirs.any fun d => player == Conformance.MC3 b d.1 1 d.2)) = true)
    (hstand : Conformance.canStand solid player = true)
    (hb : toPos b ∈ schematic)
    (hgate : ∀ q ∈ schematic, gateBox (toPos b) q → q ∈ σ.built) :
    Step schematic σ (.placeBlock (toPos b))
      ⟨insert (toPos b) σ.built, σ.scaf, (toPos b).up⟩ := by
  have hst := (canStand_iff player hsolid).mp hstand
  rw [← hfeet] at hst
  refine Step.placeBlock hb ?_ ?_ hst.1 hst.2.2 hgate
  · intro hcon
    rw [(hsolid b).mpr hcon] at hair
    exact absurd hair (by decide)
  · rw [hfeet]
    simp only [Bool.or_eq_true, Bool.and_eq_true, beq_iff_eq, List.any_eq_true] at hstance
    rcases hstance with h | ⟨-, d, hd, hpb⟩
    · exact Or.inl (by rw [h])
    · refine Or.inr ⟨d, by rw [← dirs_eq]; exact hd, ?_⟩
      rw [hpb]
      apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.side, Pos.up]

theorem scaffold_step {solid : Std.HashSet C3} {σ : State} {schematic : Finset Pos} {b : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hfeet : σ.feet = toPos b)
    (hair : solid.contains b = false)
    (hstand : solid.contains (Conformance.MC3 b 0 (-1) 0) = true)
    (hpost : Conformance.canStand (solid.insert b) (Conformance.MC3 b 0 1 0) = true)
    (hschem : toPos b ∉ schematic)
    (hgate : ∀ q ∈ schematic, gateBox (toPos b) q → q ∈ σ.built) :
    Step schematic σ .scaffold ⟨σ.built, insert (toPos b) σ.scaf, (toPos b).up⟩ := by
  obtain ⟨h1, h2⟩ := canStand_insert_head hpost
  have hfree : ∀ c : C3, solid.contains c = false → ¬ σ.solid (toPos c) := by
    intro c hc hcon
    rw [(hsolid c).mpr hcon] at hc
    exact absurd hc (by decide)
  have hcell : ¬ σ.solid σ.feet := by rw [hfeet]; exact hfree b hair
  have hdown : σ.solid σ.feet.down := by
    rw [hfeet, ← toPos_MC3_down]
    exact (hsolid _).mp hstand
  have hh1 : ¬ σ.solid σ.feet.up := by
    rw [hfeet, ← toPos_MC3_up]
    exact hfree _ h1
  have hh2 : ¬ σ.solid σ.feet.up.up := by
    rw [hfeet, ← toPos_MC3_upup]
    exact hfree _ h2
  have hsch : σ.feet ∉ schematic := by rw [hfeet]; exact hschem
  have hg : ∀ q ∈ schematic, gateBox σ.feet q → q ∈ σ.built := by rw [hfeet]; exact hgate
  have := Step.scaffold (schematic := schematic) (σ := σ) hcell hsch hdown hh1 hh2 hg
  rwa [hfeet] at this

theorem unscaffold_step {σ : State} {schematic : Finset Pos} {scafStanding : Std.HashSet C3}
    {c : C3} (hscaf : ∀ q : C3, scafStanding.contains q = true ↔ toPos q ∈ σ.scaf)
    (hc : scafStanding.contains c = true) :
    Step schematic σ (.unscaffold (toPos c)) ⟨σ.built, σ.scaf.erase (toPos c), σ.feet⟩ :=
  Step.unscaffold ((hscaf c).mp hc)

/-! ### The set updates, carried across the handlers

Each arm's writes have to leave the correspondences standing, or the next arm's row has
nothing to consume. `.place` and `.scaffold` are inserts and go through unconditionally;
`.unscaffold` is the erase the scouting note flagged, and it needs exactly two facts about
the erased cell — it is not built, and it is not ground — both of which the invariants
above supply (`Live.scafClean` with `hseal` for the first, `nonneg_of_air` at the moment
the scaffold went in for the second). -/

theorem hsolid_place {solid : Std.HashSet C3} {σ : State} {b : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c)) (c : C3) :
    (solid.insert b).contains c = true ↔
      (⟨insert (toPos b) σ.built, σ.scaf, (toPos b).up⟩ : State).solid (toPos c) := by
  rw [contains_insert_iff, hsolid c]
  simp only [State.solid, Finset.mem_insert]
  constructor
  · rintro (rfl | h | h | h)
    · exact Or.inr (Or.inl (Or.inl rfl))
    · exact Or.inl h
    · exact Or.inr (Or.inl (Or.inr h))
    · exact Or.inr (Or.inr h)
  · rintro (h | (h | h) | h)
    · exact Or.inr (Or.inl h)
    · exact Or.inl (toPos_injective h.symm)
    · exact Or.inr (Or.inr (Or.inl h))
    · exact Or.inr (Or.inr (Or.inr h))

theorem hseal_place {sealing : Std.HashSet C3} {σ : State} {b : C3} {y : ℤ}
    (hseal : ∀ (col : Col) (yy : ℤ), (yy = y ∨ yy = y + 1) →
      (sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built))
    (col : Col) (yy : ℤ) (h : yy = y ∨ yy = y + 1) :
    (sealing.insert b).contains ⟨col.1, yy, col.2⟩ = true ↔
      colPos col yy ∈ insert (toPos b) σ.built := by
  rw [contains_insert_iff, hseal col yy h, Finset.mem_insert]
  constructor
  · rintro (rfl | h1)
    · exact Or.inl rfl
    · exact Or.inr h1
  · rintro (h1 | h1)
    · exact Or.inl (toPos_injective h1.symm)
    · exact Or.inr h1

theorem hsolid_scaffold {solid : Std.HashSet C3} {σ : State} {b : C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c)) (c : C3) :
    (solid.insert b).contains c = true ↔
      (⟨σ.built, insert (toPos b) σ.scaf, (toPos b).up⟩ : State).solid (toPos c) := by
  rw [contains_insert_iff, hsolid c]
  simp only [State.solid, Finset.mem_insert]
  constructor
  · rintro (rfl | h | h | h)
    · exact Or.inr (Or.inr (Or.inl rfl))
    · exact Or.inl h
    · exact Or.inr (Or.inl h)
    · exact Or.inr (Or.inr (Or.inr h))
  · rintro (h | h | h | h)
    · exact Or.inr (Or.inl h)
    · exact Or.inr (Or.inr (Or.inl h))
    · exact Or.inl (toPos_injective h.symm)
    · exact Or.inr (Or.inr (Or.inr h))

/-- The `.unscaffold` correspondence, with its two side conditions named. -/
theorem hsolid_unscaffold {solid : Std.HashSet C3} {σ : State} {c : C3}
    (hsolid : ∀ q : C3, solid.contains q = true ↔ σ.solid (toPos q))
    (hbuilt : toPos c ∉ σ.built) (hy : 0 ≤ c.y) (q : C3) :
    (solid.erase c).contains q = true ↔
      (⟨σ.built, σ.scaf.erase (toPos c), σ.feet⟩ : State).solid (toPos q) := by
  rw [contains_erase_iff, hsolid q]
  simp only [State.solid, Finset.mem_erase]
  constructor
  · rintro ⟨hne, h | h | h⟩
    · exact Or.inl h
    · exact Or.inr (Or.inl h)
    · exact Or.inr (Or.inr ⟨fun he => hne (toPos_injective he.symm), h⟩)
  · rintro (h | h | ⟨hne, h⟩)
    · refine ⟨?_, Or.inl h⟩
      rintro rfl
      simp only [toPos_y] at h
      omega
    · exact ⟨fun he => hbuilt (he ▸ h), Or.inr (Or.inl h)⟩
    · exact ⟨fun he => hne (by rw [he]), Or.inr (Or.inr h)⟩

theorem hscaf_unscaffold {scafStanding : Std.HashSet C3} {σ : State} {c : C3}
    (hscaf : ∀ q : C3, scafStanding.contains q = true ↔ toPos q ∈ σ.scaf) (q : C3) :
    (scafStanding.erase c).contains q = true ↔ toPos q ∈ σ.scaf.erase (toPos c) := by
  rw [contains_erase_iff, hscaf q, Finset.mem_erase]
  exact ⟨fun h => ⟨fun he => h.1 (toPos_injective he.symm), h.2⟩,
    fun h => ⟨fun he => h.1 (by rw [he]), h.2⟩⟩

/-! ## The escape certificate, and where it actually comes from

Round 14's scout suspected `movementReplay` never establishes `EscapeCert`
(`Interleave.lean:84`) — that the `es`/`ey` block tests neither `Climb σ σ.feet es` nor
`σ.feet.y ≤ ey`, and that nothing ties the cert's witness to it. Both observations are
correct and the conclusion drawn from them was wrong, in a way the Java settles.

`Planner.claimNow` builds two *different* objects and emits both. `escapeStanceAt`/
`escapeYAt` is the **maintained escape guarantee**, emitted (its own comment says so) "so
the conformance checker's anchored no-strand guard can judge COUNTERFACTUAL placements with
Java's own escapeAfter rule" — it feeds `strandReason`, not `EscapeCert`. `feetHint` plus
`escapeCert` is the **superposition claim**, `max(escape guarantee, approach of the highest
owed work)`, and in the branch where an owed work wins, the cert deliberately names *that
work's* stance and not the escape stance. Expecting the two to be the same witness was the
error; they are two different facts about the same instant.

`EscapeCert Ext σ` at the post-placement state is supplied somewhere else entirely, and
trivially: the `.place` arm's closing "ambiently stuck" test is `flatEscapes sealing …
player` with `player` already advanced to `b.up`, i.e. the corridor at the *new feet's own
column and plane*. Take `e := σ.feet` and all three conjuncts are immediate — `Climb.refl`,
`le_refl`, and the corridor. That is `escapeCert_of_feetEscape`, and with the corridor row
it is `escapeCert_of_flatEscapes`: **the invariant is established, by the one test that
looked like a diagnostic.** It also explains why `EscapeCert` was narrowed to the flat form:
the ambient assert *is* the invariant, at the feet plane, with no raised arm anywhere near
it.

One residue, recorded rather than chased. The `.scaffold` arm carries no ambient test, so
no `EscapeCert` is available at a post-scaffold state — which is consistent, because
`BlockSched.scafEmpty` says the states the schedule judges are scaffold-free and a
mid-burst state is not one of them. And `.ret` with `descend` verifies its landing corridor
at `c.up`'s plane rather than `c`'s, so it does not itself re-establish the flat form at the
new feet; the next placement's ambient assert does. -/

theorem escapeCert_of_feetEscape {Ext : ℤ × ℤ → Prop} {σ : State}
    (h : Escape Ext σ σ.feet.y σ.feet.col) : EscapeCert Ext σ :=
  ⟨σ.feet, Climb.refl, le_refl _, h⟩

/-- **The ambient assert is the invariant.** The `.place` arm's closing `flatEscapes` at
the post-placement player is exactly `EscapeCert` at the post-placement state. -/
theorem escapeCert_of_flatEscapes {sealing : Std.HashSet C3} {σ : State}
    {minX maxX minZ maxZ : ℤ} {player : C3} (hfeet : σ.feet = toPos player)
    (hy : 0 ≤ player.y)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = player.y ∨ yy = player.y + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (h : Conformance.flatEscapes sealing minX maxX minZ maxZ player = true) :
    EscapeCert (OutOfBounds minX maxX minZ maxZ) σ := by
  refine escapeCert_of_feetEscape ?_
  have hesc := (flatEscapes_iff (σ := σ) (Ext := OutOfBounds minX maxX minZ maxZ)
    player hy hseal (fun _ => Iff.rfl)).mp h
  rw [hfeet]
  exact hesc

/-! ## The fold: what the loop's invariant has to say

The arm rows are stated one arm at a time; composing them is the assembly job, and the
part of it that is *mathematics* rather than `do`-notation plumbing is the invariant. Two
things about it are not obvious from the arms, and both are recorded here as statements
even though the `forIn` unrolling itself is deferred.

**The invariant is two-state, not one.** The briefing's snapshot condition —
`burstSolid ⊆ solid`, and the two agreeing when the scaffold set is empty — is true of the
`solid` component and false of the `sealing` one, and the difference matters. `sealing` is
written by `.place`, and a burst may contain a `.place` (the served block, placed from atop
the pillar), so `burstSealing ⊊ sealing` is reachable. `Escape` is *anti*-monotone in the
blocker: a corridor verified against the smaller `burstSealing` is a claim about a MORE
permissive world and does not transfer forward. So a mid-burst certificate is not a fact
about the live state at all — it is a fact about the state that *chose* the burst, exactly
as `movementReplay`'s own comment says ("the claim taken THERE"), and exactly as the model
arranges: `BlockSched.scafEmpty` means the schedule judges only scaffold-free states, and
the no-strand guard is held across the burst and discharged at its closing state. The fold's
induction therefore carries a **pair** of model states — the live `σ` and the burst-start
`σb`, with `σb = σ` outside a burst — and every cert-derived fact is attached to `σb`.

**What does transfer is one conjunct.** `canStand` at the burst world gives three facts and
only the footing one survives to the live world, because `burstSolid ⊆ solid` is a
one-directional containment: `solid.contains p.down` follows, `¬ solid.contains p` and
`¬ solid.contains p.up` do not. That is `burst_footing`, and it is precisely why
`scaffold_step` asks for the bare footing rather than a whole `canStand` — the clearance
conjuncts are re-tested by the arm itself. -/

/-- The movement pass's live-state correspondence, as the fold carries it. `burstSolid`
is related only by containment: it is a snapshot, and only its footing conjunct is usable
at the live world. The last two fields are about the scaffold set rather than the
correspondence — `hfresh` is what keeps the snapshot alive across a vanishing
(`burstSub_erase`), and `scafPos` is the one side condition `hsolid_unscaffold` cannot
recover at the erase, since the erased cell IS solid there and `nonneg_of_air` has nothing
to bite on: it is established at the `.scaffold` that placed the cell and carried. -/
structure ReplayInv (σ : State) (solid sealing scafStanding burstSolid : Std.HashSet C3)
    (player : C3) : Prop where
  live : Live solid sealing scafStanding
  hsolid : ∀ q : C3, solid.contains q = true ↔ σ.solid (toPos q)
  hscaf : ∀ q : C3, scafStanding.contains q = true ↔ toPos q ∈ σ.scaf
  hseal : ∀ (col : Col) (yy : ℤ), 0 ≤ yy →
    (sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built)
  hfeet : σ.feet = toPos player
  burstSub : ∀ q : C3, burstSolid.contains q = true → solid.contains q = true
  hfresh : ∀ q : C3, scafStanding.contains q = true → burstSolid.contains q = false
  scafPos : ∀ q : C3, scafStanding.contains q = true → 0 ≤ q.y

/-- **The snapshot's one usable conjunct.** Whichever world the burst switch picks, a
`canStand` there puts a solid cell under the stance in the LIVE world. -/
theorem burst_footing {solid burstSolid scafStanding : Std.HashSet C3} {p : C3}
    (hsub : ∀ q : C3, burstSolid.contains q = true → solid.contains q = true)
    (h : Conformance.canStand (if scafStanding.isEmpty then solid else burstSolid) p = true) :
    solid.contains (Conformance.MC3 p 0 (-1) 0) = true := by
  by_cases he : scafStanding.isEmpty = true
  · rw [if_pos he] at h
    simp only [Conformance.canStand, Bool.and_eq_true] at h
    exact h.1.1
  · rw [if_neg he] at h
    simp only [Conformance.canStand, Bool.and_eq_true] at h
    exact hsub _ h.1.1

/-- The `hseal` the corridor rows want, from the uniform above-ground form the fold
carries. Every row below takes the two-row shape; this is the one adapter. -/
theorem hseal_rows {sealing : Std.HashSet C3} {σ : State}
    (hseal : ∀ (col : Col) (yy : ℤ), 0 ≤ yy →
      (sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built))
    {y : ℤ} (hy : 0 ≤ y) (col : Col) (yy : ℤ) (h : yy = y ∨ yy = y + 1) :
    sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built :=
  hseal col yy (by rcases h with rfl | rfl <;> omega)

/-! ## `.ret` against `Maneuver`/`Justified`

The derivation the scout scheduled, and it needs nothing the file does not already have.
`flatEscapes_iff` turns the arm's two corridor tests into two `Escape`s; `Escape.walk_out`
(`Progress.lean:1852`) walks the launch corridor out to an exterior column;
`Escape.walk_in` (`:1864`) walks the landing corridor back in **and folds the descent into
its own base case** — its `.ext` arm is `Walk.free .refl hp hc hy`, so the "descend outside"
leg costs nothing extra and the arm's `corridor.y ≤ player.y` test is exactly that `hy`.
`Walk.trans` joins the two. `openCol_of_canStand` discharges the terminal drop's `openCol`
from the arm's `canStand solid c` — the obligation round 15 opened and closed.

**What the row concludes, and what it defers at a `descend` arrival.** The landing corridor
the arm verifies is at `c.up`'s plane, not `c`'s, so the walk cannot simply end at the
target; it ends one column over and drops. The case split is on the landing `Escape`'s own
derivation: if the target's column is itself exterior the maneuver is a plain `Walk.free`
down onto it, and otherwise the derivation hands back the adjacent column the chain came
through, which is open at `c.y + 1` and cardinally adjacent — precisely `Maneuver.drop`'s
shape. Either way the conclusion is the full `Maneuver Ext σ σ.feet (toPos c)`, i.e. exactly
`Justified Ext σ (.teleport (toPos c))`, with nothing deferred about the movement itself.
What *is* deferred is downstream: at a `descend` arrival the row establishes no `EscapeCert`
at the new feet, because the corridor verified sits one plane above them. The next
placement's ambient assert re-establishes the flat form (`escapeCert_of_flatEscapes`), and
an end theorem holding a `BlockSched` across a `.ret` must therefore either re-derive
`escape` at the next placement or carry it as an obligation over the arrival.

**Two checker tests are unmatched, and neither is a missing premise.** `!walkConnected solid
player c` — the "this is a real return" test — has no model counterpart at all: nothing in
`Justified` asks a teleport to be genuine. And `scafStanding.isEmpty` is `BlockSched.scafEmpty`,
a field of the schedule rather than a premise of `Step`. Both only narrow the checker. -/

theorem ret_maneuver {solid sealing : Std.HashSet C3} {σ : State}
    {minX maxX minZ maxZ : ℤ} {player c corridor : C3}
    (hsub : ∀ q : C3, sealing.contains q = true → solid.contains q = true)
    (hseal : ∀ (col : Col) (yy : ℤ), 0 ≤ yy →
      (sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built))
    (hfeet : σ.feet = toPos player) (hpy : 0 ≤ player.y) (hcy : 0 ≤ c.y)
    (hcorr : corridor = c ∨ corridor = Conformance.MC3 c 0 1 0)
    (hstand : Conformance.canStand solid c = true)
    (hle : corridor.y ≤ player.y)
    (hlaunch : Conformance.flatEscapes sealing minX maxX minZ maxZ player = true)
    (hland : Conformance.flatEscapes sealing minX maxX minZ maxZ corridor = true) :
    Maneuver (OutOfBounds minX maxX minZ maxZ) σ σ.feet (toPos c) := by
  have hcry : 0 ≤ corridor.y := by
    rcases hcorr with rfl | rfl
    · exact hcy
    · simp only [Conformance.MC3]; omega
  have hcx : corridor.x = c.x := by rcases hcorr with rfl | rfl <;> simp [Conformance.MC3]
  have hcz : corridor.z = c.z := by rcases hcorr with rfl | rfl <;> simp [Conformance.MC3]
  have hopenc : openCol σ c.y (c.x, c.z) :=
    openCol_of_canStand hsub (hseal_rows hseal hcy) hcy hstand
  have hout := (flatEscapes_iff (σ := σ) (Ext := OutOfBounds minX maxX minZ maxZ)
    player hpy (hseal_rows hseal hpy) (fun _ => Iff.rfl)).mp hlaunch
  obtain ⟨e, he, hw1⟩ := hout.walk_out
  have hw1' : Walk (OutOfBounds minX maxX minZ maxZ) σ σ.feet (colPos e player.y) := by
    rw [hfeet]; exact hw1
  have hin := (flatEscapes_iff (σ := σ) (Ext := OutOfBounds minX maxX minZ maxZ)
    corridor hcry (hseal_rows hseal hcry) (fun _ => Iff.rfl)).mp hland
  rw [hcx, hcz] at hin
  rcases hcorr with rfl | rfl
  · refine Maneuver.walk (Walk.trans hw1' ?_)
    exact hin.walk_in (p := colPos e player.y) he (by simpa using hle)
  · -- the corridor sits one plane above the target: end one column over and drop
    have hy1 : (Conformance.MC3 c 0 1 0).y = c.y + 1 := by simp [Conformance.MC3]
    rw [hy1] at hin hle
    cases hin with
    | ext hExt _ =>
      refine Maneuver.walk (Walk.free hw1' he ?_ ?_)
      · exact hExt
      · simp only [toPos_y]; omega
    | @step prev _ hprev hadj _ =>
      refine Maneuver.drop (Walk.trans hw1' (hprev.walk_in (p := colPos e player.y) he ?_))
        ?_ ?_ ?_
      · omega
      · exact hadj
      · simp only [toPos_y]; omega
      · exact hopenc

/-- The `.ret` arm's *physics* half: a teleport's own four premises, all four of them the
arm's `canStand solid c` plus its no-ascent test. `Step.teleport` and `Justified` together
are the whole of a `.ret`. -/
theorem ret_step {solid : Std.HashSet C3} {σ : State} {schematic : Finset Pos} {c : C3}
    (hsolid : ∀ q : C3, solid.contains q = true ↔ σ.solid (toPos q))
    (hdesc : (toPos c).y ≤ σ.feet.y) (hstand : Conformance.canStand solid c = true) :
    Step schematic σ (.teleport (toPos c)) ⟨σ.built, σ.scaf, toPos c⟩ := by
  have h := (canStand_iff c hsolid).mp hstand
  exact Step.teleport hdesc h.2.1 h.2.2 h.1

/-- `Justified` at a teleport IS `Maneuver` from the feet, so the row above is literally the
`.ret` arm's obligation. -/
theorem ret_justified {solid sealing : Std.HashSet C3} {σ : State}
    {minX maxX minZ maxZ : ℤ} {player c corridor : C3}
    (hsub : ∀ q : C3, sealing.contains q = true → solid.contains q = true)
    (hseal : ∀ (col : Col) (yy : ℤ), 0 ≤ yy →
      (sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built))
    (hfeet : σ.feet = toPos player) (hpy : 0 ≤ player.y) (hcy : 0 ≤ c.y)
    (hcorr : corridor = c ∨ corridor = Conformance.MC3 c 0 1 0)
    (hstand : Conformance.canStand solid c = true) (hle : corridor.y ≤ player.y)
    (hlaunch : Conformance.flatEscapes sealing minX maxX minZ maxZ player = true)
    (hland : Conformance.flatEscapes sealing minX maxX minZ maxZ corridor = true) :
    Justified (OutOfBounds minX maxX minZ maxZ) σ (.teleport (toPos c)) :=
  ret_maneuver hsub hseal hfeet hpy hcy hcorr hstand hle hlaunch hland

/-! ## The shift, in one place

`replay` maps the trace through `sh c = ⟨c.x, c.y - shift, c.z⟩` before the order pass and
leaves the movement pass raw, so the two passes' halves of a `Step`'s premises arrive in
different frames. This section is the transport between them, and it is **the only place in
this file where the shift is reasoned about at all**: every other row is stated at whatever
coordinates its own hypotheses are stated at, which is what let the whole movement pass be
proved without the shift ever appearing.

The transport is cheap for a structural reason worth naming. `sh` is a translation in `y`,
and every geometric predicate the two passes share — `inPlus`, `gateBox`, `skyBox` — is
defined by *offsets* from its argument (`.side d`, `.down`, `.up`), never by an absolute
level. So each commutes with translation on the nose, and the transport is one bijection
argument rather than a case analysis. The `0 ≤ y` clauses are the exception: `openCol` names
an absolute plane, which is exactly why the corridor rows carry `hy` as a hypothesis instead
of deriving it, and why discharging that hypothesis is the *consumer's* job. -/

def shiftPos (k : ℤ) (p : Pos) : Pos := ⟨p.x, p.y - k, p.z⟩

def unshiftPos (k : ℤ) (p : Pos) : Pos := ⟨p.x, p.y + k, p.z⟩

@[simp] theorem shiftPos_unshift (k : ℤ) (p : Pos) : shiftPos k (unshiftPos k p) = p := by
  apply Pos.ext <;> simp [shiftPos, unshiftPos]

@[simp] theorem unshift_shiftPos (k : ℤ) (p : Pos) : unshiftPos k (shiftPos k p) = p := by
  apply Pos.ext <;> simp [shiftPos, unshiftPos]

theorem shiftPos_injective (k : ℤ) : Function.Injective (shiftPos k) := by
  intro a b h
  have := congrArg (unshiftPos k) h
  simpa using this

@[simp] theorem shiftPos_down (k : ℤ) (p : Pos) : shiftPos k p.down = (shiftPos k p).down := by
  refine Pos.ext rfl ?_ rfl
  change p.y - 1 - k = p.y - k - 1
  omega

@[simp] theorem shiftPos_up (k : ℤ) (p : Pos) : shiftPos k p.up = (shiftPos k p).up := by
  refine Pos.ext rfl ?_ rfl
  change p.y + 1 - k = p.y - k + 1
  omega

@[simp] theorem shiftPos_side (k : ℤ) (p : Pos) (d : ℤ × ℤ) :
    shiftPos k (p.side d) = (shiftPos k p).side d := by
  apply Pos.ext <;> simp [shiftPos, Pos.side]

theorem inPlus_shift (k : ℤ) (b c : Pos) : inPlus (shiftPos k b) (shiftPos k c) ↔ inPlus b c := by
  unfold inPlus
  constructor
  · rintro (h | ⟨d, hd, h⟩)
    · exact Or.inl (shiftPos_injective k h)
    · exact Or.inr ⟨d, hd, shiftPos_injective k (by rw [h, shiftPos_side])⟩
  · rintro (rfl | ⟨d, hd, rfl⟩)
    · exact Or.inl rfl
    · exact Or.inr ⟨d, hd, by rw [shiftPos_side]⟩

theorem gateBox_shift (k : ℤ) (b q : Pos) :
    gateBox (shiftPos k b) (shiftPos k q) ↔ gateBox b q := by
  unfold gateBox
  constructor
  · rintro ⟨c, hc, h⟩
    refine ⟨unshiftPos k c, (inPlus_shift k b (unshiftPos k c)).mp (by rwa [shiftPos_unshift]), ?_⟩
    rcases h with h | h
    · exact Or.inl (shiftPos_injective k (by rw [h, shiftPos_down, shiftPos_unshift]))
    · exact Or.inr (shiftPos_injective k
        (by rw [h, shiftPos_down, shiftPos_down, shiftPos_unshift]))
  · rintro ⟨c, hc, h⟩
    refine ⟨shiftPos k c, (inPlus_shift k b c).mpr hc, ?_⟩
    rcases h with rfl | rfl
    · exact Or.inl (by rw [shiftPos_down])
    · exact Or.inr (by rw [shiftPos_down, shiftPos_down])

theorem mem_image_shift {S : Finset Pos} {k : ℤ} {p : Pos} :
    shiftPos k p ∈ S.image (shiftPos k) ↔ p ∈ S := by
  simp only [Finset.mem_image]
  exact ⟨fun ⟨a, ha, he⟩ => (shiftPos_injective k he) ▸ ha, fun h => ⟨p, h, rfl⟩⟩

/-- **The transport the end theorem invokes.** A shifted-frame gate obligation is the raw
one, on the nose. This is where the order pass's half of `Step.placeBlock`/`Step.scaffold`
meets the movement pass's half. -/
theorem gate_transport {S built : Finset Pos} {b : Pos} (k : ℤ) :
    (∀ q ∈ S.image (shiftPos k), gateBox (shiftPos k b) q → q ∈ built.image (shiftPos k)) ↔
      (∀ q ∈ S, gateBox b q → q ∈ built) := by
  constructor
  · intro h q hq hg
    have := h (shiftPos k q) (mem_image_shift.mpr hq) ((gateBox_shift k b q).mpr hg)
    exact mem_image_shift.mp this
  · intro h q hq hg
    obtain ⟨r, hr, rfl⟩ := Finset.mem_image.mp hq
    exact mem_image_shift.mpr (h r hr ((gateBox_shift k b r).mp hg))

/-- The `hschem` half of the same meeting point. -/
theorem schem_transport {S : Finset Pos} {b : Pos} (k : ℤ) :
    shiftPos k b ∉ S.image (shiftPos k) ↔ b ∉ S :=
  not_congr mem_image_shift

/-- The shifted schematic IS the image of the raw one, so the two frames name the same
`Finset` up to the translation and nothing else has to be re-derived. -/
theorem SchemOf_map_shift (cells : Array C3) (k : ℤ) :
    SchemOf (cells.map fun c => (⟨c.x, c.y - k, c.z⟩ : C3))
      = (SchemOf cells).image (shiftPos k) := by
  ext p
  simp only [SchemOf, Array.toList_map, List.map_map, List.mem_toFinset, List.mem_map,
    Finset.mem_image, Function.comp_apply]
  constructor
  · rintro ⟨q, hq, rfl⟩
    exact ⟨toPos q, ⟨q, hq, rfl⟩, rfl⟩
  · rintro ⟨r, ⟨q, hq, rfl⟩, rfl⟩
    exact ⟨q, hq, rfl⟩

/-! ## `solidLive` against the model, per y-sign

The order pass's live-solid set is built in exactly three moves: a ground part written once
at initialisation (the shifted terrain, or — when the trace has none — a synthesized slab at
`y = -1` over the padded bounds), then `.place` and `.scaffold` inserts and `.unscaffold`
erasures. So it decomposes as `ground ∪ built ∪ scaf`, which is `SolidLiveOf` below, and the
model's `σ.solid p := p.y < 0 ∨ p ∈ σ.built ∨ p ∈ σ.scaf` differs from it in exactly one
place: **the model is solid on the whole half-space and the checker only where its ground
part is**. That single asymmetry decides every reader.

* **At `0 ≤ y`: equality.** The model's `y < 0` disjunct is vacuous there and so is the
  checker's ground part (`SolidLiveOf.low`), so both sides reduce to `built ∨ scaf` and agree
  on the nose. `solidLive_iff_of_nonneg`.
* **At `y < 0`: inclusion only, and it needs no hypothesis at all.** `solid_of_neg` is one
  `Or.inl`. The converse is false and not repairable: below ground the model is solid
  everywhere and the checker is solid only on the terrain it was given.

**The per-reader table**, by the direction each reader's *acceptance* needs:

| reader | test | needs | valid where |
| --- | --- | --- | --- |
| `checkPillarChoice:616` (support) | `solidLive.contains sh.supp` | inclusion | **all `y`** |
| `checkPillarChoice:618` (cells air) | `!solidLive.contains c` | equality | **only `0 ≤ c.y`** |
| `strandReason`'s `canStand` | mixed | inclusion below, equality above | `0 ≤ stance.y` |
| `strandReason`'s `climbSet` | the BFS | equality at every cell touched | `0 ≤ y` throughout |
| `menuAt:1593` | counterfactual | — | diagnostic only |

The good news first: the reader this program most recently came to depend on — `:616`, the
support test that supplies `Step.scaffold`'s `hstand` — wants only the **inclusion**
direction, which holds at every `y` with no side condition whatsoever. The `hstand` route is
therefore safe, and `stanceOK_of_canStand` packages the mixed case that `strandReason`'s
stances want: footing by inclusion (the cell below a stance may legitimately be ground),
clearance by equality (the stance and its head are above ground).

**And the finding, which is where the quiet risk actually lives.** `:618` and the `climbSet`
BFS both need the direction that fails below ground, and neither carries a `y` bound.
Pillar cells sit at `y ≥ b.y - 1` for a schematic target `b` with `b.y ≥ 0`, so the exposed
case is exactly `y = -1` under a bottom-level block. With a synthesized slab that case is
closed — the slab is at `y = -1` and the support one lower is then absent, so `:616` rejects
first — but with *real* terrain it is open: a trace whose terrain has a cave or an uneven
top leaves a below-ground cell that the checker reads as air and the model reads as rock.
The same asymmetry lets `climbSet` over `solidLive` walk a stance the model's `Climb` cannot
occupy, and `strandReason` reads that BFS *positively*, so the over-approximation is in the
permissive direction.

None of this is a checker bug so much as an unverified **ingestion assumption**: the model's
`p.y < 0` disjunct says the world below the shift is filled rock, and `replay`'s SKIP filter
checks only that terrain is strictly below the schematic (`tmax < smin`), never that it
*fills* the half-space. So the assumption to state at the end theorem is "the trace's terrain
is a filled half-space below the shift", and it is a hypothesis about the corpus, not a
theorem about the checker. The corpus's traces are flat-ground worlds, which satisfy it; the
statement should say so rather than leave the `y < 0` disjunct looking discharged.

One part of the assumption *is* provable and is proved here: the ground part really does sit
below zero. `shift_terrain_neg` is the fold-max argument — `shift = tmax + 1` and every
terrain cell is at or below `tmax`, so every shifted terrain cell is at `y ≤ -1`
unconditionally, with no help from the SKIP filter. -/

theorem foldl_maxY_eq : ∀ (l : List C3) (init : ℤ),
    l.foldl (fun a q => max a q.y) init = (l.map Conformance.C3.y).foldl max init := by
  intro l
  induction l with
  | nil => intro init; rfl
  | cons b t ih => intro init; simp only [List.foldl_cons, List.map_cons]; exact ih _

/-- Every shifted terrain cell is below the model's ground plane, with no appeal to the
SKIP filter: the shift is one above the terrain's own maximum. -/
theorem shift_terrain_neg {terrain : List C3} {c : C3} (hc : c ∈ terrain) :
    c.y - (terrain.foldl (fun a q => max a q.y) (-1000000) + 1) < 0 := by
  rw [foldl_maxY_eq]
  have := le_foldl_max_of_mem (terrain.map Conformance.C3.y) (-1000000) c.y
    (List.mem_map.mpr ⟨c, hc, rfl⟩)
  omega

/-- The order pass's live-solid set, decomposed the way its loop builds it: a ground part
written once at initialisation, plus exactly the model's built and live-scaffold cells. -/
structure SolidLiveOf (solidLive ground : Std.HashSet C3) (σ : State) : Prop where
  split : ∀ q : C3, solidLive.contains q = true ↔
    ground.contains q = true ∨ toPos q ∈ σ.built ∨ toPos q ∈ σ.scaf
  low : ∀ q : C3, ground.contains q = true → q.y < 0

/-- Below the ground plane the model is solid outright. No hypothesis, no ingestion. -/
theorem solid_of_neg {σ : State} {c : C3} (h : c.y < 0) : σ.solid (toPos c) := Or.inl h

/-- **The inclusion direction, valid at every `y`.** This is the one `:616` needs. -/
theorem solidLive_sound {solidLive ground : Std.HashSet C3} {σ : State}
    (h : SolidLiveOf solidLive ground σ) {q : C3} (hq : solidLive.contains q = true) :
    σ.solid (toPos q) := by
  rcases (h.split q).mp hq with hg | hb | hs
  · exact Or.inl (h.low q hg)
  · exact Or.inr (Or.inl hb)
  · exact Or.inr (Or.inr hs)

/-- **Above the ground plane the two agree exactly.** -/
theorem solidLive_iff_of_nonneg {solidLive ground : Std.HashSet C3} {σ : State}
    (h : SolidLiveOf solidLive ground σ) {q : C3} (hy : 0 ≤ q.y) :
    solidLive.contains q = true ↔ σ.solid (toPos q) := by
  rw [h.split q]
  constructor
  · rintro (hg | hrest)
    · exact absurd (h.low q hg) (by omega)
    · exact Or.inr hrest
  · rintro (hlow | hrest)
    · exact absurd (by simpa using hlow : q.y < 0) (by omega)
    · exact Or.inr hrest

/-- The air half of the same equality — what `:618` would need, and cannot have below zero. -/
theorem solidLive_air_of_nonneg {solidLive ground : Std.HashSet C3} {σ : State}
    (h : SolidLiveOf solidLive ground σ) {q : C3} (hy : 0 ≤ q.y)
    (hq : solidLive.contains q = false) : ¬ σ.solid (toPos q) := by
  intro hcon
  rw [(solidLive_iff_of_nonneg h hy).mpr hcon] at hq
  exact absurd hq (by decide)

/-- The order pass's sealing set, decomposed the way its loop builds it: a ground part
written once at initialisation, plus exactly the model's built cells — `.place` inserts
into it and nothing else touches it (a scaffold enters `oSolid`, never `oSealing`, and
`.unscaffold` erases only `oSolid` and `oScaf`). The flat floods it feeds are
scaffold-blind, exactly as the model's `openCol` reads `σ.built` alone. -/
structure SealingLiveOf (sealing ground : Std.HashSet C3) (σ : State) : Prop where
  split : ∀ q : C3, sealing.contains q = true ↔
    ground.contains q = true ∨ toPos q ∈ σ.built
  low : ∀ q : C3, ground.contains q = true → q.y < 0

/-- **Above the ground plane the sealing set is the built set exactly** — `hseal`'s
shape at the planes the flat floods run: `openRegion_sound` guards every query by a
plane at or above zero, so this is the whole of what `strandReason_sound` consumes. -/
theorem sealingLive_iff_of_nonneg {sealing ground : Std.HashSet C3} {σ : State}
    (h : SealingLiveOf sealing ground σ) {q : C3} (hy : 0 ≤ q.y) :
    sealing.contains q = true ↔ toPos q ∈ σ.built := by
  rw [h.split q]
  constructor
  · rintro (hg | hb)
    · exact absurd (h.low q hg) (by omega)
    · exact hb
  · exact Or.inr

/-- **The mixed reading a stance wants.** A `canStand` over a set that is only *included* in
the model below ground still gives the model's full `stanceOK`, because the one conjunct
that reads below the stance is the one that needs mere inclusion. One-directional by
design: the converse would ask the checker to be solid on the whole half-space. -/
theorem stanceOK_of_canStand {solidSet : Std.HashSet C3} {σ : State} {s : C3} (hy : 0 ≤ s.y)
    (hsound : ∀ q : C3, solidSet.contains q = true → σ.solid (toPos q))
    (hair : ∀ q : C3, 0 ≤ q.y → solidSet.contains q = false → ¬ σ.solid (toPos q))
    (h : Conformance.canStand solidSet s = true) : stanceOK σ (toPos s) := by
  simp only [Conformance.canStand, Bool.and_eq_true, Bool.not_eq_true'] at h
  obtain ⟨⟨hd, hcell⟩, hhead⟩ := h
  refine ⟨?_, ?_, ?_⟩
  · rw [← toPos_MC3_down]; exact hsound _ hd
  · exact hair s hy hcell
  · rw [← toPos_MC3_up]
    exact hair _ (by simp only [Conformance.MC3]; omega) hhead

/-! ## The loop helper the fold needs

The probe's verdict, and it is a *new-helper* verdict. `forIn_id_foldl` and
`forIn_id_early` both state the loop body as `fun a b => pure (g a b)`, which asks the
elaborator to solve `?g` by higher-order unification. That succeeds exactly when the body
has no `match` at its head — which is why it worked for the flood seeding and for
`leaveRankOf`'s search, and why it cannot work for `movementReplay`, whose body is a
seven-arm `match` on `TStep`. Assigning `?g` there would require inverting a matcher, and
the two matchers involved (the loop's own and any replacement function's) are distinct
constants that `rfl` will not identify.

`forIn_id_step` sidesteps the problem instead of fighting it: the body stays an **opaque**
function `f`, so `forIn l s ?f` matches any loop syntactically, and the connection to the
readable step function `g` is a *pointwise* side condition, discharged by
`intro a b; cases a <;> rfl` — one case per arm, each closing by reduction. Two further
facts the probe pinned down, both needed and both cheap:

* `simp only [Id.run, id_bind_eq]` is exactly the normalisation required first. The `do`
  elaborator leaves a `bind (pure PUnit.unit)` between consecutive statements of an arm and
  `id_bind_eq` erases all of them; nothing else is in the way. In particular no
  `ite_pure`-style lemma is needed, because the `ite`s stay inside `f`.
* A trailing `rfl` finishes: the tail block after the loop is written with `pure`s that are
  the identity in `Id`.

The state shape the elaborator produces, verified on a two-variable toy with early returns
in two different arms, is `MProd (Option ρ) S` — an early-return slot in `fst`, the tuple of
mutable variables nested in `snd` — with `ForInStep.done` carrying the returning state and
`ForInStep.yield` carrying `fst := none`. For `movementReplay`'s six variables that is
`MProd (Option (Option String)) (MProd _ (MProd _ (MProd _ (MProd _ (MProd _ _)))))`, and the
preceding terrain loop is an ordinary `forIn_id_foldl` (no `match`, so HOU is fine there). -/

def stepRun {α β : Type} (g : α → β → ForInStep β) : List α → β → β
  | [], s => s
  | a :: t, s =>
    match g a s with
    | .done r => r
    | .yield r => stepRun g t r

/-- **A `for` loop with early `return`, as a structural recursion.** The body is opaque and
matched against `g` pointwise, which is what lets this apply to a loop whose body is a
`match` on the event type. -/
theorem forIn_id_step {α β : Type} (g : α → β → ForInStep β) (f : α → β → Id (ForInStep β))
    (hf : ∀ a b, f a b = g a b) :
    ∀ (l : List α) (s : β), (forIn (m := Id) l s f) = stepRun g l s := by
  intro l
  induction l with
  | nil => intro s; rfl
  | cons a t ih =>
    intro s
    simp only [List.forIn_cons, stepRun, hf]
    cases g a s with
    | done r => rfl
    | yield r => exact ih r

/-! ## The per-arm assembly, and what `.unscaffold` still needed

`ReplayInv` has six fields and the arms preserve them from pieces already proved — with
three exceptions, which are what this section adds. Two are shape mismatches: `hseal_place`
was stated in the two-row form the corridor rows consume, while `ReplayInv.hseal` carries
the uniform `0 ≤ yy` form, and `hscaf` had an erase companion but no insert one. The third
is not a mismatch but a genuinely new invariant.

**`burstSub` is not preserved by `.unscaffold` for free.** Every other arm either grows
`solid` or leaves it alone, so `burstSolid ⊆ solid` rides along; `.unscaffold` *shrinks*
`solid`, and if the erased cell were in the snapshot the containment would break. It cannot
be, and the reason is a fact about bursts rather than about sets: `burstSolid` is assigned
only at a `.scaffold` taken while `scafStanding` is empty, so every cell standing during a
burst was placed during that burst and is absent from the snapshot. That is `hfresh` below —
`scafStanding ∩ burstSolid = ∅` — and `burstSub_erase` is the preservation it buys. The
successor must carry `hfresh` as a seventh `ReplayInv` field; it is preserved by
`.scaffold` (the cell is fresh in `solid`, hence in `burstSolid` by `burstSub`; and when the
burst *starts* there the snapshot is taken before the insert), trivially by `.place` and
`.walk`, and by `.unscaffold` (both sides shrink).

One more field turned up when the table was actually run, and it is the same kind of fact
as `hfresh`. `hsolid_unscaffold` carries two side conditions, and `0 ≤ c.y` is not
available at the erase: `nonneg_of_air` reads a cell's absence from `solid`, and a standing
scaffold is exactly a cell that IS in `solid`. The level is a fact about the moment the
cell went in — the `.scaffold` arm's `if solid.contains b` — so it rides as `scafPos`, the
eighth field. Its other side condition, `toPos c ∉ σ.built`, needs no new invariant:
`Live.scafClean` says a standing scaffold is absent from `sealing`, and `hseal` reads that
across at the cell's own level, which `scafPos` now supplies.

**Per-arm preservation status**, for the successor:

| field | `.walk` | `.place` | `.scaffold` | `.unscaffold` | `.ret` |
| --- | --- | --- | --- | --- | --- |
| `live` | id | `live_place` | `live_scaffold` | `live_unscaffold` | id |
| `hsolid` | id | `hsolid_place` | `hsolid_scaffold` | `hsolid_unscaffold` | id |
| `hscaf` | id | id | `hscaf_scaffold` | `hscaf_unscaffold` | id |
| `hseal` | id | `hseal_place_uniform` | id | id | id |
| `hfeet` | arm's `player := c` | `player := b.up` | `player := b.up` | id | `player := c` |
| `burstSub` | id | grows | grows / re-snapshot | **`burstSub_erase`** | id |
| `hfresh` | id | trivial | see above | both shrink | id |
| `scafPos` | id | id | `nonneg_of_air` | shrinks | id |

Everything in that table is either `id`, a one-line state rewrite, or a named theorem, and
`replayInv_yield` below is the table run: one `exact` per arm over the eight fields. -/

theorem hseal_place_uniform {sealing : Std.HashSet C3} {σ : State} {b : C3}
    (hseal : ∀ (col : Col) (yy : ℤ), 0 ≤ yy →
      (sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built))
    (col : Col) (yy : ℤ) (hy : 0 ≤ yy) :
    (sealing.insert b).contains ⟨col.1, yy, col.2⟩ = true ↔
      colPos col yy ∈ insert (toPos b) σ.built := by
  rw [contains_insert_iff, hseal col yy hy, Finset.mem_insert]
  constructor
  · rintro (rfl | h1)
    · exact Or.inl rfl
    · exact Or.inr h1
  · rintro (h1 | h1)
    · exact Or.inl (toPos_injective h1.symm)
    · exact Or.inr h1

theorem hscaf_scaffold {scafStanding : Std.HashSet C3} {σ : State} {b : C3}
    (hscaf : ∀ q : C3, scafStanding.contains q = true ↔ toPos q ∈ σ.scaf) (q : C3) :
    (scafStanding.insert b).contains q = true ↔ toPos q ∈ insert (toPos b) σ.scaf := by
  rw [contains_insert_iff, hscaf q, Finset.mem_insert]
  constructor
  · rintro (h1 | h1)
    · exact Or.inl (by rw [h1])
    · exact Or.inr h1
  · rintro (h1 | h1)
    · exact Or.inl (toPos_injective h1.symm)
    · exact Or.inr h1

/-- **The snapshot survives a vanishing.** Nothing standing is in the burst's snapshot, so
erasing a standing scaffold cannot break `burstSolid ⊆ solid` — the one field of
`ReplayInv` that `.unscaffold` does not preserve for free. -/
theorem burstSub_erase {solid burstSolid scafStanding : Std.HashSet C3} {c : C3}
    (hsub : ∀ q : C3, burstSolid.contains q = true → solid.contains q = true)
    (hfresh : ∀ q : C3, scafStanding.contains q = true → burstSolid.contains q = false)
    (hc : scafStanding.contains c = true) :
    ∀ q : C3, burstSolid.contains q = true → (solid.erase c).contains q = true := by
  intro q hq
  refine (contains_erase_iff c q).mpr ⟨?_, hsub q hq⟩
  intro he
  rw [he] at hc
  rw [hfresh q hc] at hq
  exact absurd hq (by decide)

/-! ## `movementReplay`, as a structural recursion

The unfolding the fold has been waiting for, and it is entirely transcription: `mbody`
below is `movementReplay`'s seven-arm loop body written out as an ordinary function, and
`movementReplay_eq` says the two are the same. Nothing here is mathematics — the theorem
is proved arm by arm by `rfl` — but four facts about the elaborated term cost real time to
find, and none of them is guessable from the source.

**The threaded state's field order is not the declaration order.** `movementReplay`
declares its mutable variables `solid, sealing, player, scafStanding, burstSolid,
burstSealing, burstPlayer`; the `do` elaborator threads them as
`⟨earlyReturn, burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing,
solid⟩` — near-reverse, but with `player` and `scafStanding` swapped relative to a plain
reversal, so it has to be read off the elaborated term rather than derived. `MSt` records
it. The `fst` slot is the early-`return` value (`Option (Option String)`: outer `none`
means the loop has not returned), and every `ForInStep.done` carries `some (some msg)`,
which is what makes "the run accepted" the same statement as "no arm exited".

**`if let some x := e then …` does not transcribe as `| none =>`.** The `.place` and
`.scaffold` arms open with `if let some e := checkCert … then return e`, which desugars to
a `match` whose second alternative is a *catch-all* binding the whole scrutinee, not the
`none` constructor. The two matchers are propositionally equal and reduce to the same
`Option.casesOn`, but `rfl` will not identify them: with the scrutinee stuck (it is a
`checkCert` call, not a constructor) neither matcher reduces, and the defeq check does not
reconcile two distinct matcher constants. Writing `| _ =>` in the transcription is the
whole fix, and it was the *only* error in the first transcription — the other five arms,
including the `.ret` arm's six nested tests, were `rfl` on the first attempt.

**Two `forIn`s, two lemmas, and the order matters.** The terrain prefix loop is an
ordinary always-yielding fold and the movement loop is not, so the first `simp only` must
convert the terrain loop with `forIn_id_foldl` *before* the second turns whatever `forIn`
remains into a `stepRun`. `forIn_id_step'` is the unconditional form of `forIn_id_step`
(the step function is the body itself, eta-expanded) and exists for exactly that second
pass: it needs no side condition, so `simp` can fire it under the binders the `do` block's
`have`s leave behind. The readable `mbody` then enters through `stepRun_congr` instead.

**Localise before transcribing.** A single closing `rfl` over a 200-line body reports
"not definitionally equal" and prints both sides in full, which is useless. Finishing with
`refine congrArg mtail (stepRun_congr ?_ …)` and then `intro a b; cases a` splits the
obligation into one goal per arm, each closed by its own `rfl`, so a failure names the arm.
That is the shape below, and it is the shape any future `do`-elaboration fight should take. -/

/-- The movement loop's threaded state. -/
abbrev MSt := MProd (Option (Option String))
  (MProd C3 (MProd (Std.HashSet C3) (MProd (Std.HashSet C3)
    (MProd C3 (MProd (Std.HashSet C3) (MProd (Std.HashSet C3) (Std.HashSet C3)))))))

/-! The projections that name the seven threaded variables. `mbody` is written through
them, so unfolding an arm leaves readable sets rather than a wall of `.snd`. -/

def mBurstPlayer (r : MSt) : C3 := r.snd.fst
def mBurstSealing (r : MSt) : Std.HashSet C3 := r.snd.snd.fst
def mBurstSolid (r : MSt) : Std.HashSet C3 := r.snd.snd.snd.fst
def mPlayer (r : MSt) : C3 := r.snd.snd.snd.snd.fst
def mScaf (r : MSt) : Std.HashSet C3 := r.snd.snd.snd.snd.snd.fst
def mSealing (r : MSt) : Std.HashSet C3 := r.snd.snd.snd.snd.snd.snd.fst
def mSolid (r : MSt) : Std.HashSet C3 := r.snd.snd.snd.snd.snd.snd.snd

/-- The movement loop's body, transcribed. Each arm is the source arm read top to bottom:
the tests in their emitted order, every failure string character-exact, and the writes as
they land. `.done` is the arm's `return`; `.yield` is falling off its end. -/
def mbody (minX maxX minZ maxZ : Int) (step : Conformance.TStep) (r : MSt) : ForInStep MSt :=
  let burstPlayer := mBurstPlayer r
  let burstSealing := mBurstSealing r
  let burstSolid := mBurstSolid r
  let player := mPlayer r
  let scafStanding := mScaf r
  let sealing := mSealing r
  let solid := mSolid r
  match step with
  | .walk c =>
    if !Conformance.canStand solid c then
      .done ⟨some (some s!"walk target {c.str} not standable"),
        burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
    else if !Conformance.walkConnected solid player c then
      .done ⟨some (some s!"walk target {c.str} not reachable from {player.str}"),
        burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
    else
      .yield ⟨none, burstPlayer, burstSealing, burstSolid, c, scafStanding, sealing, solid⟩
  | .place b f es ey cert =>
    let vSolid := if scafStanding.isEmpty then solid else burstSolid
    let vSealing := if scafStanding.isEmpty then sealing else burstSealing
    let vPlayer := if scafStanding.isEmpty then player else burstPlayer
    match Conformance.checkCert vSolid vSealing minX maxX minZ maxZ vPlayer f cert with
    | some e =>
      .done ⟨some (some e),
        burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
    | _ =>
      if !Conformance.canStand vSolid es then
        .done ⟨some (some s!"escape stance {es.str} not standable"),
          burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
      else if ey != es.y && ey != es.y + 1 then
        .done ⟨some (some
            s!"escape plane {ey} is not the stance's level or one above at {es.str}"),
          burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
      else if !Conformance.flatEscapes vSealing minX maxX minZ maxZ ⟨es.x, ey, es.z⟩ then
        .done ⟨some (some
            s!"escape corridor at plane {ey} over {es.str} does not reach the exterior"),
          burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
      else if solid.contains b then
        .done ⟨some (some s!"placing into solid {b.str}"),
          burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
      else
        let sideStance := player.y == b.y + 1 &&
          Conformance.dirs.any fun d => player == Conformance.MC3 b d.1 1 d.2
        if !(player == b || sideStance) then
          .done ⟨some (some s!"player at {player.str} is not a stance of {b.str}"),
            burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
        else
          let faces := (Conformance.dirs.map fun d => Conformance.MC3 b d.1 0 d.2) ++
            [Conformance.MC3 b 0 1 0, Conformance.MC3 b 0 (-1) 0]
          if !faces.any solid.contains then
            .done ⟨some (some s!"no support face at {b.str}"),
              burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
          else
            let solid := solid.insert b
            let sealing := sealing.insert b
            let player := Conformance.MC3 b 0 1 0
            if !Conformance.canStand solid player then
              .done ⟨some (some s!"player stranded unstandable atop {b.str}"),
                burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
            else if !Conformance.flatEscapes sealing minX maxX minZ maxZ player then
              .done ⟨some (some
                  s!"ambiently stuck: {player.str} cannot walk flat out of the schematic bounds"),
                burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
            else
              .yield ⟨none,
                burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
  | .scaffold b f es ey cert =>
    let k := fun (burstPlayer : C3) (burstSealing burstSolid : Std.HashSet C3) =>
      match Conformance.checkCert burstSolid burstSealing minX maxX minZ maxZ burstPlayer f cert
        with
      | some e =>
        .done ⟨some (some e),
          burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
      | _ =>
        if !Conformance.canStand burstSolid es then
          .done ⟨some (some s!"escape stance {es.str} not standable"),
            burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
        else if ey != es.y && ey != es.y + 1 then
          .done ⟨some (some
              s!"escape plane {ey} is not the stance's level or one above at {es.str}"),
            burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
        else if !Conformance.flatEscapes burstSealing minX maxX minZ maxZ ⟨es.x, ey, es.z⟩ then
          .done ⟨some (some
              s!"escape corridor at plane {ey} over {es.str} does not reach the exterior"),
            burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
        else if solid.contains b then
          .done ⟨some (some s!"scaffold into solid {b.str}"),
            burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
        else if player != b then
          .done ⟨some (some
              s!"scaffold not at the player's own feet: {player.str} vs {b.str}"),
            burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
        else
          let solid := solid.insert b
          let scafStanding := scafStanding.insert b
          let player := Conformance.MC3 b 0 1 0
          if !Conformance.canStand solid player then
            .done ⟨some (some s!"player stranded unstandable atop scaffold {b.str}"),
              burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
          else
            .yield ⟨none,
              burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
    if scafStanding.isEmpty then k player sealing solid else k burstPlayer burstSealing burstSolid
  | .unscaffold c =>
    if !scafStanding.contains c then
      .done ⟨some (some s!"unscaffolding {c.str} which is no standing scaffold of ours"),
        burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
    else if c == Conformance.MC3 player 0 (-1) 0 then
      .done ⟨some (some s!"unscaffolding {c.str} out from under the player at {player.str}"),
        burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
    else
      .yield ⟨none, burstPlayer, burstSealing, burstSolid, player, scafStanding.erase c, sealing,
        solid.erase c⟩
  | .pillarChoice _ _ _ _ =>
    .yield ⟨none, burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
  | .pillarAbandon _ _ =>
    .yield ⟨none, burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
  | .ret c descend =>
    if !scafStanding.isEmpty then
      .done ⟨some (some s!"return to {c.str} launches with scaffolding still standing"),
        burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
    else if !Conformance.canStand solid c then
      .done ⟨some (some s!"reunion cell {c.str} not standable"),
        burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
    else if Conformance.walkConnected solid player c then
      .done ⟨some (some
          s!"return to {c.str} is not a real return: still connected to {player.str}"),
        burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
    else
      let corridor := if descend then Conformance.MC3 c 0 1 0 else c
      if corridor.y > player.y then
        .done ⟨some (some s!"return to {c.str} would be an ascent from {player.str}"),
          burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
      else if !Conformance.flatEscapes sealing minX maxX minZ maxZ player then
        .done ⟨some (some
            s!"launch {player.str} cannot walk flat out of the schematic bounds"),
          burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
      else if !Conformance.flatEscapes sealing minX maxX minZ maxZ corridor then
        .done ⟨some (some
            s!"reunion corridor {corridor.str} cannot walk flat out of the schematic bounds"),
          burstPlayer, burstSealing, burstSolid, player, scafStanding, sealing, solid⟩
      else
        .yield ⟨none, burstPlayer, burstSealing, burstSolid, c, scafStanding, sealing, solid⟩

/-- What `movementReplay` answers once the loop is over: the early return if there was
one, otherwise the closing no-scaffolding-left check. -/
def mtail (r : MSt) : Option String :=
  match r.fst with
  | none =>
    if !(mScaf r).isEmpty then
      some "the finished plan leaves scaffolding standing"
    else none
  | some a => a

/-- The terrain prefix loop, as the fold it is: `sealing` and `solid` are written by the
same insert from the same empty start, so the pair is built by one traversal. -/
def mterr (t : Conformance.Trace) : MProd (Std.HashSet C3) (Std.HashSet C3) :=
  t.terrain.foldl (fun r c => ⟨r.fst.insert c, r.snd.insert c⟩) ⟨∅, ∅⟩

/-- The movement loop's initial state. The burst snapshot starts EMPTY rather than at the
terrain — it is a snapshot, and no burst has begun. -/
def minit (t : Conformance.Trace) : MSt :=
  ⟨none, t.start, ∅, ∅, t.start, ∅, (mterr t).fst, (mterr t).snd⟩

/-- The schematic's horizontal extents, the four `let`s the loop body reads as constants. -/
def minXOf (t : Conformance.Trace) : Int := t.blocks.foldl (fun a c => min a c.x) 1000000
def maxXOf (t : Conformance.Trace) : Int := t.blocks.foldl (fun a c => max a c.x) (-1000000)
def minZOf (t : Conformance.Trace) : Int := t.blocks.foldl (fun a c => min a c.z) 1000000
def maxZOf (t : Conformance.Trace) : Int := t.blocks.foldl (fun a c => max a c.z) (-1000000)

/-- `forIn_id_step` with the body as its own step function: unconditional, so `simp` can
fire it under binders. -/
theorem forIn_id_step' {α β : Type} (l : List α) (s : β) (f : α → β → Id (ForInStep β)) :
    (forIn (m := Id) l s f) = stepRun (fun a b => f a b) l s :=
  forIn_id_step _ f (fun _ _ => rfl) l s

/-- A `stepRun` reads its step function pointwise. This is what lets the closing defeq
check be taken one arm at a time instead of as one opaque `rfl`. -/
theorem stepRun_congr {α β : Type} {f g : α → β → ForInStep β} (h : ∀ a b, f a b = g a b) :
    ∀ (l : List α) (s : β), stepRun f l s = stepRun g l s := by
  intro l
  induction l with
  | nil => intro s; rfl
  | cons a t ih =>
    intro s
    simp only [stepRun, h]
    cases g a s with
    | done r => rfl
    | yield r => exact ih r

/-- **The movement pass is a structural recursion over its step list.** The whole `do`
block — terrain prefix, seven-arm loop with early returns, closing check — is
`mtail (stepRun mbody …)`, with nothing left of the elaborator's join points. -/
theorem movementReplay_eq (t : Conformance.Trace) :
    Conformance.movementReplay t =
      mtail (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) t.steps.toList
        (minit t)) := by
  unfold Conformance.movementReplay
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl, Array.foldl_toList]
  simp only [forIn_id_step']
  refine congrArg mtail (stepRun_congr ?_ t.steps.toList (minit t))
  intro a b
  cases a
  · rfl
  · rfl
  · rfl
  · rfl
  · rfl
  · rfl
  · rfl

/-! ## The loop state, read as a model state

The projections above name the loop's seven variables; `mstep` names the model state each
accepted arm lands in — read off the arm's writes, not off the model. -/

/-- The model state an accepted arm lands in. `.pillarChoice` and `.pillarAbandon` are
bookkeeping the movement pass does not act on, so they stand still. -/
def mstep (σ : State) : Conformance.TStep → State
  | .walk c => ⟨σ.built, σ.scaf, toPos c⟩
  | .place b _ _ _ _ => ⟨insert (toPos b) σ.built, σ.scaf, (toPos b).up⟩
  | .scaffold b _ _ _ _ => ⟨σ.built, insert (toPos b) σ.scaf, (toPos b).up⟩
  | .unscaffold c => ⟨σ.built, σ.scaf.erase (toPos c), σ.feet⟩
  | .pillarChoice _ _ _ _ => σ
  | .pillarAbandon _ _ => σ
  | .ret c _ => ⟨σ.built, σ.scaf, toPos c⟩

/-- `ReplayInv` at a loop state. -/
def MReplay (σ : State) (r : MSt) : Prop :=
  ReplayInv σ (mSolid r) (mSealing r) (mScaf r) (mBurstSolid r) (mPlayer r)

/-! ## Every accepted arm preserves the correspondence

The per-arm table, run. Each row below is one field of `ReplayInv` at one arm, factored
out so that the arm proofs themselves are flat applications rather than nested tactic
blocks — the shape that made the eight-field conclusion legible. Two of them are the
snapshot fields the table warned about, and one is the eighth field the table did not have.

`hfresh_snapshot` and `hfresh_scaffold` are the two halves of the `.scaffold` arm: when the
burst *starts* there the snapshot is `solid` itself and the freshness of the new cell is
the arm's own `if solid.contains b`, and every other standing scaffold is vacuous because
the burst starting is exactly `scafStanding.isEmpty`; mid-burst the snapshot is older than
the cell, so freshness comes from `burstSub` composed with that same test. -/

theorem contains_false_of_isEmpty {s : Std.HashSet C3} (h : s.isEmpty = true) (q : C3) :
    s.contains q = false := by
  have hq : q ∉ s := Std.HashSet.not_mem_of_isEmpty h
  simpa using hq

theorem burstSub_insert {solid burstSolid : Std.HashSet C3} {b : C3}
    (hsub : ∀ q : C3, burstSolid.contains q = true → solid.contains q = true) :
    ∀ q : C3, burstSolid.contains q = true → (solid.insert b).contains q = true :=
  fun q hq => (contains_insert_iff b q).mpr (Or.inr (hsub q hq))

theorem hfresh_snapshot {solid scafStanding : Std.HashSet C3} {b : C3}
    (hemp : scafStanding.isEmpty = true) (hair : solid.contains b = false) :
    ∀ q : C3, (scafStanding.insert b).contains q = true → solid.contains q = false := by
  intro q hq
  rcases (contains_insert_iff b q).mp hq with rfl | hq'
  · exact hair
  · rw [contains_false_of_isEmpty hemp q] at hq'
    exact absurd hq' (by decide)

theorem hfresh_scaffold {solid burstSolid scafStanding : Std.HashSet C3} {b : C3}
    (hsub : ∀ q : C3, burstSolid.contains q = true → solid.contains q = true)
    (hfresh : ∀ q : C3, scafStanding.contains q = true → burstSolid.contains q = false)
    (hair : solid.contains b = false) :
    ∀ q : C3, (scafStanding.insert b).contains q = true → burstSolid.contains q = false := by
  intro q hq
  rcases (contains_insert_iff b q).mp hq with rfl | hq'
  · by_contra hcon
    rw [Bool.not_eq_false] at hcon
    rw [hsub _ hcon] at hair
    exact absurd hair (by decide)
  · exact hfresh q hq'

theorem scafPos_scaffold {solid scafStanding : Std.HashSet C3} {σ : State} {b : C3}
    (hsolid : ∀ q : C3, solid.contains q = true ↔ σ.solid (toPos q))
    (hpos : ∀ q : C3, scafStanding.contains q = true → 0 ≤ q.y)
    (hair : solid.contains b = false) :
    ∀ q : C3, (scafStanding.insert b).contains q = true → 0 ≤ q.y := by
  intro q hq
  rcases (contains_insert_iff b q).mp hq with rfl | hq'
  · exact nonneg_of_air hsolid hair
  · exact hpos q hq'

theorem hfresh_erase {burstSolid scafStanding : Std.HashSet C3} {c : C3}
    (hfresh : ∀ q : C3, scafStanding.contains q = true → burstSolid.contains q = false) :
    ∀ q : C3, (scafStanding.erase c).contains q = true → burstSolid.contains q = false :=
  fun q hq => hfresh q ((contains_erase_iff c q).mp hq).2

theorem scafPos_erase {scafStanding : Std.HashSet C3} {c : C3}
    (hpos : ∀ q : C3, scafStanding.contains q = true → 0 ≤ q.y) :
    ∀ q : C3, (scafStanding.erase c).contains q = true → 0 ≤ q.y :=
  fun q hq => hpos q ((contains_erase_iff c q).mp hq).2

theorem unscaffold_unbuilt {solid sealing scafStanding : Std.HashSet C3} {σ : State} {c : C3}
    (hlive : Live solid sealing scafStanding)
    (hseal : ∀ (col : Col) (yy : ℤ), 0 ≤ yy →
      (sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built))
    (hy : 0 ≤ c.y) (hc : scafStanding.contains c = true) : toPos c ∉ σ.built := by
  intro hm
  have h1 : sealing.contains c = true := (hseal (c.x, c.z) c.y hy).mpr hm
  rw [hlive.scafClean c hc] at h1
  exact absurd h1 (by decide)

theorem replayInv_yield {minX maxX minZ maxZ : Int} {σ : State} {step : Conformance.TStep}
    {r r' : MSt} (hinv : MReplay σ r) (h : mbody minX maxX minZ maxZ step r = .yield r') :
    MReplay (mstep σ step) r' := by
  obtain ⟨hlive, hsol, hsc, hse, hft, hsub, hfr, hpos⟩ := hinv
  cases step with
  | walk c =>
    simp only [mbody] at h
    (repeat' split at h) <;>
      first
        | (injection h with h; subst h; exact ⟨hlive, hsol, hsc, hse, rfl, hsub, hfr, hpos⟩)
        | simp at h
  | place b f es ey cert =>
    simp only [mbody] at h
    (repeat' split at h) <;>
      first
        | (injection h with h; subst h
           have hair : (mSolid r).contains b = false := bool_of_not (by assumption)
           exact ⟨live_place hlive hair, hsolid_place hsol, hsc, hseal_place_uniform hse,
             (toPos_MC3_up b).symm, burstSub_insert hsub, hfr, hpos⟩)
        | simp at h
  | scaffold b f es ey cert =>
    simp only [mbody] at h
    split at h
    · rename_i hemp
      (repeat' split at h) <;>
        first
          | (injection h with h; subst h
             have hair : (mSolid r).contains b = false := bool_of_not (by assumption)
             exact ⟨live_scaffold hlive hair, hsolid_scaffold hsol, hscaf_scaffold hsc, hse,
               (toPos_MC3_up b).symm, burstSub_insert (fun _ hq => hq),
               hfresh_snapshot hemp hair, scafPos_scaffold hsol hpos hair⟩)
          | simp at h
    · (repeat' split at h) <;>
        first
          | (injection h with h; subst h
             have hair : (mSolid r).contains b = false := bool_of_not (by assumption)
             exact ⟨live_scaffold hlive hair, hsolid_scaffold hsol, hscaf_scaffold hsc, hse,
               (toPos_MC3_up b).symm, burstSub_insert hsub,
               hfresh_scaffold hsub hfr hair, scafPos_scaffold hsol hpos hair⟩)
          | simp at h
  | unscaffold c =>
    simp only [mbody] at h
    (repeat' split at h) <;>
      first
        | (injection h with h; subst h
           have hx : ¬ ((!(mScaf r).contains c) = true) := by assumption
           have hc : (mScaf r).contains c = true := by simpa using hx
           exact ⟨live_unscaffold hlive hc,
             hsolid_unscaffold hsol (unscaffold_unbuilt hlive hse (hpos c hc) hc) (hpos c hc),
             hscaf_unscaffold hsc, hse, hft, burstSub_erase hsub hfr hc,
             hfresh_erase hfr, scafPos_erase hpos⟩)
        | simp at h
  | pillarChoice tg shp fo ce =>
    simp only [mbody] at h
    injection h with h
    subst h
    exact ⟨hlive, hsol, hsc, hse, hft, hsub, hfr, hpos⟩
  | pillarAbandon tg ce =>
    simp only [mbody] at h
    injection h with h
    subst h
    exact ⟨hlive, hsol, hsc, hse, hft, hsub, hfr, hpos⟩
  | ret c descend =>
    simp only [mbody] at h
    (repeat' split at h) <;>
      first
        | (injection h with h; subst h; exact ⟨hlive, hsol, hsc, hse, rfl, hsub, hfr, hpos⟩)
        | simp at h
/-! ## The run

`movementReplay_eq` turned the pass into a `stepRun`; this is the induction over it. It is
stated as a general accepted-run recursion rather than as one theorem about `ReplayInv`,
because the *content* the successor will want to carry is not the correspondence alone but
the correspondence together with a `WalkRun` built so far, and that is a different `P` over
the same induction.

**What makes "accepted" a usable hypothesis.** `movementReplay` answers `none` only through
`mtail`, and `mtail` reads the early-return slot. Every `ForInStep.done` an arm emits
carries `some (some msg)` — that is `mbody_done_msg`, and it is the fact that turns a `none`
verdict into "no arm exited", i.e. into a chain of yields covering the whole step list.
`stepRun_accept` is that argument with the arm content abstracted: an accepting final state
forces every step to have yielded, so a predicate closed under the yields rides the run.

**Where the `Step` sequence is not.** `movementReplay_replayInv` carries the state
correspondence and nothing else, and that is deliberate. Producing the `Step` events needs
the order pass's half of each constructor's premises (`hb`/`hgate` for a placement,
`hschem`/`hgate` for a scaffold) *and* one fact the movement arms do not test locally:
`place_step`'s `hstand`, whose provenance is the certificate. Mid-burst the certificate is
checked against `burstSolid`, of which only the footing conjunct transfers
(`burst_footing`), so a mid-burst `.place` does not yet have a whole `canStand` at the live
world. That is the next round's first obstacle, and it is a real one rather than plumbing:
`checkCert`'s own reflection row does not exist yet. -/

/-- **Every `.done` an arm emits carries a message.** The slot discipline that makes
"the pass answered `none`" the same statement as "no arm exited". -/
theorem mbody_done_msg {minX maxX minZ maxZ : Int} {step : Conformance.TStep} {r r' : MSt}
    (h : mbody minX maxX minZ maxZ step r = .done r') : ∃ m, r'.fst = some (some m) := by
  cases step <;> simp only [mbody] at h <;> (repeat' split at h) <;>
    first
      | (injection h with h; subst h; exact ⟨_, rfl⟩)
      | simp at h

/-- And every yield leaves the slot empty, so the accept condition is the loop's own. -/
theorem mbody_yield_slot {minX maxX minZ maxZ : Int} {step : Conformance.TStep} {r r' : MSt}
    (h : mbody minX maxX minZ maxZ step r = .yield r') : r'.fst = none := by
  cases step <;> simp only [mbody] at h <;> (repeat' split at h) <;>
    first
      | (injection h with h; subst h; rfl)
      | simp at h

/-- **The accepted-run recursion.** If no `.done` result can satisfy the acceptance
predicate, then an accepting run yielded at every step, and any `P` closed under the yields
holds at the end. -/
theorem stepRun_accept {α β : Type} {g : α → β → ForInStep β} {P Q : β → Prop}
    (hdone : ∀ a s r, g a s = .done r → ¬ Q r)
    (hyield : ∀ a s r, P s → g a s = .yield r → P r) :
    ∀ (l : List α) (s : β), P s → Q (stepRun g l s) → P (stepRun g l s) := by
  intro l
  induction l with
  | nil => intro s hp _; exact hp
  | cons a t ih =>
    intro s hp hq
    simp only [stepRun] at hq ⊢
    cases hg : g a s with
    | done r =>
      simp only [hg] at hq
      exact absurd hq (hdone a s r hg)
    | yield r =>
      simp only [hg] at hq ⊢
      exact ih r (hyield a s r hp hg) hq

/-- **The movement pass's induction principle.** An accepting `movementReplay` is a chain
of yields over the whole step list, so any predicate the arms preserve holds at the end.
This is the general form; `movementReplay_replayInv` is the instance this round can fill,
and a successor that has the `Step` rows instantiates the same `P` with a `WalkRun`. -/
theorem movementReplay_induct {P : MSt → Prop} {t : Conformance.Trace}
    (hyield : ∀ (step : Conformance.TStep) (r r' : MSt), P r →
      mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t) step r = .yield r' → P r')
    (hstart : P (minit t)) (h : Conformance.movementReplay t = none) :
    P (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) t.steps.toList
      (minit t)) := by
  rw [movementReplay_eq] at h
  refine stepRun_accept (Q := fun r => mtail r = none) (fun a s r hd => ?_) hyield _ _ hstart h
  obtain ⟨m, hm⟩ := mbody_done_msg hd
  simp [mtail, hm]

/-- **The correspondence survives the whole accepted run.** The movement half of the
end theorem's run-level composition: from a correspondence at the start, an accepting pass
leaves one at the end — `Live` maintained, the feet tracked, the burst snapshot still a
subset and still fresh. -/
theorem movementReplay_replayInv {t : Conformance.Trace} {σ₀ : State}
    (h0 : MReplay σ₀ (minit t)) (h : Conformance.movementReplay t = none) :
    ∃ σ : State, MReplay σ (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
      t.steps.toList (minit t)) := by
  refine movementReplay_induct (P := fun r => ∃ σ : State, MReplay σ r) ?_ ⟨σ₀, h0⟩ h
  rintro step r r' ⟨σ, hσ⟩ hy
  exact ⟨mstep σ step, replayInv_yield hσ hy⟩

/-! ## The certificate, and the standing fact it hands over

`movementReplay`'s `.place` and `.scaffold` arms never test that the player is standing; the
premise split above says the certificate does it for them, and this section makes that a
theorem rather than a reading. Both `Cert` arms open by walking *from the player* —
`.direct` to the claimed stance, `.maneuver` to the exit stance — and `walkConnected`'s own
first act is `canStand solid from_`. So a certificate that returns `none` cannot have been
checked at a floorless player: that is `checkCert_stance`, through `checkCert_walk` and the
contrapositive of `walkConnected_of_notStand`.

The rest is the certificate's content, read out arm by arm. `.direct` is the feet-hint claim
in its simplest form, and `checkCert_direct_climb` states it in the model's own words: the
claimed stance is `stanceOK`, it is `Climb`-reachable from the feet, and the hinted plane is
that stance's own level plus the one-block jump bonus. That is the superposition plane the
menu row will eventually be read against.

**Two `do`-elaboration facts, each of which cost a build.** `checkCert` has no loop, so
`simp only [Id.run, id_bind_eq]` leaves every exit as `pure (some msg)` — and simp does not
see through `Id`'s `pure`, so the contradiction branches look like `pure (some msg) = none`
and `simp at h` reports no progress. `id_pure_eq` is the missing companion. And `split` does
**not** always take the outermost `if`: for an `ite` whose condition itself contains an
`ite`, it takes the inner one first, so the `if j then 1 else 0` bonus inside
`feet != w.y + …` becomes its own case split. Casing the `Bool` up front does not help — it
clears the variable the surrounding `exact` term still names — so the bonus components are
discharged by `simp_all` inside the branch instead. -/

theorem checkCert_walk {solid sealing : Std.HashSet C3} {minX maxX minZ maxZ : Int}
    {player : C3} {feet : Int} {cert : Conformance.Cert}
    (h : Conformance.checkCert solid sealing minX maxX minZ maxZ player feet cert = none) :
    ∃ w : C3, Conformance.walkConnected solid player w = true := by
  cases cert with
  | direct w j =>
    refine ⟨w, ?_⟩
    simp only [Conformance.checkCert, Id.run, id_bind_eq, id_pure_eq] at h
    (repeat' split at h) <;>
      first
        | (have hx : ¬ ((!Conformance.walkConnected solid player w) = true) := by assumption
           simpa using hx)
        | simp at h
  | maneuver b bj c cf w j =>
    refine ⟨b, ?_⟩
    simp only [Conformance.checkCert, Id.run, id_bind_eq, id_pure_eq] at h
    (repeat' split at h) <;>
      first
        | (have hx : ¬ ((!Conformance.walkConnected solid player b) = true) := by assumption
           simpa using hx)
        | simp at h

theorem checkCert_stance {solid sealing : Std.HashSet C3} {minX maxX minZ maxZ : Int}
    {player : C3} {feet : Int} {cert : Conformance.Cert}
    (h : Conformance.checkCert solid sealing minX maxX minZ maxZ player feet cert = none) :
    Conformance.canStand solid player = true := by
  by_contra hcon
  obtain ⟨w, hw⟩ := checkCert_walk h
  rw [walkConnected_of_notStand (bool_of_not hcon)] at hw
  exact absurd hw (by decide)

theorem checkCert_direct {solid sealing : Std.HashSet C3} {minX maxX minZ maxZ : Int}
    {player w : C3} {feet : Int} {j : Bool}
    (h : Conformance.checkCert solid sealing minX maxX minZ maxZ player feet
      (.direct w j) = none) :
    Conformance.canStand solid w = true ∧
      Conformance.walkConnected solid player w = true ∧
      feet = w.y + (if j then 1 else 0) := by
  simp only [Conformance.checkCert, Id.run, id_bind_eq, id_pure_eq] at h
  (repeat' split at h) <;>
    first
      | exact ⟨by simpa using (by assumption : ¬ ((!Conformance.canStand solid w) = true)),
          by simpa using
            (by assumption : ¬ ((!Conformance.walkConnected solid player w) = true)),
          by simp_all⟩
      | simp at h

theorem checkCert_maneuver {solid sealing : Std.HashSet C3} {minX maxX minZ maxZ : Int}
    {player b c w : C3} {feet : Int} {bj cf j : Bool}
    (h : Conformance.checkCert solid sealing minX maxX minZ maxZ player feet
      (.maneuver b bj c cf w j) = none) :
    Conformance.canStand solid b = true ∧
      Conformance.walkConnected solid player b = true ∧
      Conformance.flatEscapes sealing minX maxX minZ maxZ
        (if bj then Conformance.MC3 b 0 1 0 else b) = true ∧
      Conformance.canStand solid c = true ∧
      (if cf then Conformance.MC3 c 0 1 0 else c).y ≤
        (if bj then Conformance.MC3 b 0 1 0 else b).y ∧
      Conformance.flatEscapes sealing minX maxX minZ maxZ
        (if cf then Conformance.MC3 c 0 1 0 else c) = true ∧
      Conformance.walkConnected solid c w = true ∧
      feet = w.y + (if j then 1 else 0) := by
  simp only [Conformance.checkCert, Id.run, id_bind_eq, id_pure_eq] at h
  (repeat' split at h) <;>
    first
      | exact ⟨by simpa using (by assumption : ¬ ((!Conformance.canStand solid b) = true)),
          by simpa using
            (by assumption : ¬ ((!Conformance.walkConnected solid player b) = true)),
          by simp_all,
          by simpa using (by assumption : ¬ ((!Conformance.canStand solid c) = true)),
          by simp_all, by simp_all,
          by simpa using
            (by assumption : ¬ ((!Conformance.walkConnected solid c w) = true)),
          by simp_all⟩
      | simp at h

/-- **The `.direct` certificate in the model's words.** The claimed stance is standable and
navmesh-reachable from the feet, and the hinted plane is that stance's own level plus the
one-block jump bonus — the superposition claim, verified rather than declared. -/
theorem checkCert_direct_climb {solid sealing : Std.HashSet C3} {σ : State}
    {minX maxX minZ maxZ : Int} {player w : C3} {feet : Int} {j : Bool}
    (hsolid : ∀ q : C3, solid.contains q = true ↔ σ.solid (toPos q))
    (hfeet : σ.feet = toPos player)
    (h : Conformance.checkCert solid sealing minX maxX minZ maxZ player feet
      (.direct w j) = none) :
    stanceOK σ (toPos w) ∧ Climb σ σ.feet (toPos w) ∧ feet = w.y + (if j then 1 else 0) := by
  obtain ⟨hst, hwc, hf⟩ := checkCert_direct h
  refine ⟨(canStand_iff w hsolid).mp hst, ?_, hf⟩
  rw [hfeet]
  exact (walkConnected_iff hsolid (checkCert_stance h)).mp hwc

/-! ## Standability at the live feet: the movement pass's one unmaintained fact

**The verdict on the mid-burst `.place`, and it corrects this file's own prose.** The
handler-row section says every arm that consumes standability is handed it by its own
certificate, and names `.place` and `.scaffold` for it. That holds only at a scaffold-free
state. Mid-burst the `.place` arm checks its certificate against `vPlayer = burstPlayer` —
the player as the state that *chose* the burst had them, at the pillar's base — while the
stance test, the writes and `Step.placeBlock`'s premises are all about the *live* player,
atop the pillar. `checkCert_stance` therefore delivers `canStand burstSolid burstPlayer`,
which says nothing about the live feet, and `burst_footing` transfers one conjunct and only
under `burstPlayer`.

**The arm's own tests do not close it either.** `place_step` consumes exactly two of the
three `canStand` conjuncts: `σ.solid σ.feet.down` and `¬ σ.solid σ.feet.up`. At a jump
stance (`player == b`) the head cell IS recovered — the arm's closing
`canStand (solid.insert b) b.up` gives `¬ solid.contains b.up` through
`canStand_insert_head`, and `feet.up` is `b.up` there. Nothing recovers the footing:
`faces.any solid.contains` is an existential over six faces, not a test of `b.down`. At a
side stance neither conjunct is recovered. So standability is a carried fact, not a derived
one, and the arm's-own-tests route is refuted rather than merely unattempted.

**And the loop maintains it only because the `.unscaffold` arm is asked to.** `MStand` is
established by every arm that moves the player — `.walk` and `.ret` test `canStand` at the
destination, `.place` and `.scaffold` close with `canStand` at the new perch — and can be
broken by exactly one: `.unscaffold` erases a cell that may be the floor. `NoSelfFloor`
names the side condition, `canStand_erase` discharges it, and `mstand_yield` is the
preservation it buys.

That side condition is now the arm's own second test (`c == MC3 player 0 (-1) 0` ⇒ reject),
so `mbody_noSelfFloor` reads it off any accepted arm and `along_noSelfFloor` lifts it to the
run under the loop's acceptance — a `.done` anywhere carries a message and `mtail` returns
it, so an accepting run yielded throughout and every state on it satisfies `NoSelfFloor`.
The end theorems therefore take no `hfloor`. The test is exactly the missing conjunct and
nothing more: it does NOT re-derive standability in general, and it must not be strengthened
into one, because at a side stance neither `canStand` conjunct is recoverable from the arm's
own tests (that is the refutation two paragraphs up, and it still stands).

**What the corpus says, and why the guard still had to exist.** The test changes no verdict:
the 91,004-trace sweep is byte-identical across it. Nor is that corpus luck — the player
stands on a scaffold only in order to place from it, and the stance repertoire makes that
scaffold a FACE of the block being placed (a side stance is `(b.side d).up`, so the floor is
`b.side d`; a jump stance is `b`, so the floor is `b.down`; both are in the arm's `faces`).
So every trace that unscaffolds its own floor was already refused before the test existed —
but downstream, and by whichever of `walk target not standable` / `cert: claimed stance not
reachable` / `no support face` the geometry happened to trip first. Three accidents are not
a premise. The test is what makes the refusal the premise, and `tamper/floorless` is the
trace that shows the swap: `no support face at (9,3,8)` becomes `unscaffolding (9,3,7) out
from under the player at (9,4,7)`. -/

/-- Standability at the LIVE feet: what `place_step`, `scaffold_step` and the `.ret` rows all
consume, and the one thing no arm's own certificate delivers. It is CARRIED across the loop
rather than re-derived at each arm, and `mstand_yield` is what carries it. -/
def MStand (r : MSt) : Prop := Conformance.canStand (mSolid r) (mPlayer r) = true

def NoSelfFloor (step : Conformance.TStep) (r : MSt) : Prop :=
  ∀ c : C3, step = .unscaffold c → c ≠ Conformance.MC3 (mPlayer r) 0 (-1) 0

/-- **The gap, read off the arm.** The `.unscaffold` arm's second test IS `NoSelfFloor`, so
an accepted arm supplies it; every other arm supplies it vacuously. -/
theorem mbody_noSelfFloor {minX maxX minZ maxZ : Int} {step : Conformance.TStep} {r r' : MSt}
    (h : mbody minX maxX minZ maxZ step r = .yield r') : NoSelfFloor step r := by
  intro c hc
  subst hc
  simp only [mbody] at h
  (repeat' split at h) <;>
    first
      | (simpa using (by assumption :
          ¬ ((c == Conformance.MC3 (mPlayer r) 0 (-1) 0) = true)))
      | injection h

theorem mstand_yield {minX maxX minZ maxZ : Int} {step : Conformance.TStep} {r r' : MSt}
    (hst : MStand r) (hfloor : NoSelfFloor step r)
    (h : mbody minX maxX minZ maxZ step r = .yield r') : MStand r' := by
  cases step with
  | walk c =>
    simp only [mbody] at h
    (repeat' split at h) <;>
      first
        | (injection h with h; subst h
           simpa [MStand, mSolid, mPlayer] using
             (by assumption : ¬ ((!Conformance.canStand (mSolid r) c) = true)))
        | simp at h
  | place b f es ey cert =>
    simp only [mbody] at h
    (repeat' split at h) <;>
      first
        | (injection h with h; subst h
           simpa [MStand, mSolid, mPlayer] using
             (by assumption : ¬ ((!Conformance.canStand ((mSolid r).insert b)
               (Conformance.MC3 b 0 1 0)) = true)))
        | simp at h
  | scaffold b f es ey cert =>
    simp only [mbody] at h
    (repeat' split at h) <;>
      first
        | (injection h with h; subst h
           simpa [MStand, mSolid, mPlayer] using
             (by assumption : ¬ ((!Conformance.canStand ((mSolid r).insert b)
               (Conformance.MC3 b 0 1 0)) = true)))
        | simp at h
  | unscaffold c =>
    simp only [mbody] at h
    (repeat' split at h) <;>
      first
        | (injection h with h; subst h
           exact canStand_erase (hfloor c rfl) hst)
        | simp at h
  | pillarChoice tg shp fo ce =>
    simp only [mbody] at h; injection h with h; subst h; exact hst
  | pillarAbandon tg ce =>
    simp only [mbody] at h; injection h with h; subst h; exact hst
  | ret c descend =>
    simp only [mbody] at h
    (repeat' split at h) <;>
      first
        | (injection h with h; subst h
           simpa [MStand, mSolid, mPlayer] using
             (by assumption : ¬ ((!Conformance.canStand (mSolid r) c) = true)))
        | simp at h

/-! ## Carrying a side condition along the run, and climbs under an abstract invariant

`Along S g l s` is `S` holding at every state the run actually visits — the shape a
hypothesis like `NoSelfFloor` has to take, since quantifying it over all states asserts
something false and quantifying it over the list alone cannot see the states.
`stepRun_accept'` is `stepRun_accept` with that side condition threaded.

`climb_run_gen` is `Progress.climb_run` with the run invariant abstracted. The original is
stated at `Inv schematic`, which the composition cannot yet supply (`Inv.gateSound` is the
owed cumulative induction); the general form asks only that `I` be closed under `Step`, and
recovers `I` at each intermediate perch from the partial run's own `last_inv`. -/

def Along {α β : Type} (S : α → β → Prop) (g : α → β → ForInStep β) : List α → β → Prop
  | [], _ => True
  | a :: t, s => S a s ∧ (match g a s with
      | .done _ => True
      | .yield r => Along S g t r)

/-- **And lifted to the run.** `Along` asks for the property at every state the loop visits
INCLUDING one it rejects from, so this needs the run's acceptance: a `.done` carries a
message, `mtail` returns it, and `none` says no arm ever took one. -/
theorem along_noSelfFloor {minX maxX minZ maxZ : Int} :
    ∀ (l : List Conformance.TStep) (s : MSt),
      mtail (stepRun (mbody minX maxX minZ maxZ) l s) = none →
        Along NoSelfFloor (mbody minX maxX minZ maxZ) l s := by
  intro l
  induction l with
  | nil => intro s _; trivial
  | cons a tl ih =>
    intro s hq
    simp only [stepRun] at hq
    rw [Along]
    cases hg : mbody minX maxX minZ maxZ a s with
    | done r =>
      obtain ⟨m, hm⟩ := mbody_done_msg hg
      rw [hg] at hq
      simp [mtail, hm] at hq
    | yield r =>
      rw [hg] at hq
      exact ⟨mbody_noSelfFloor hg, ih r hq⟩

theorem stepRun_accept' {α β : Type} {g : α → β → ForInStep β} {P Q : β → Prop}
    {S : α → β → Prop}
    (hdone : ∀ a s r, g a s = .done r → ¬ Q r)
    (hyield : ∀ a s r, P s → S a s → g a s = .yield r → P r) :
    ∀ (l : List α) (s : β), P s → Along S g l s → Q (stepRun g l s) → P (stepRun g l s) := by
  intro l
  induction l with
  | nil => intro s hp _ _; exact hp
  | cons a t ih =>
    intro s hp hal hq
    rw [Along] at hal
    obtain ⟨hS, hrest⟩ := hal
    simp only [stepRun] at hq ⊢
    cases hg : g a s with
    | done r =>
      simp only [hg] at hq
      exact absurd hq (hdone a s r hg)
    | yield r =>
      simp only [hg] at hq ⊢ hrest
      exact ih r (hyield a s r hp hS hg) hrest hq

theorem climb_run_gen {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ : State} {p t : Pos}
    (hpres : ∀ (s : State) (e : Event) (s' : State), I s → Step schematic s e s' → I s')
    (hI : I ⟨σ.built, σ.scaf, p⟩) (h : Climb σ p t) :
    ∃ es, WalkRun Ext schematic I ⟨σ.built, σ.scaf, p⟩ es ⟨σ.built, σ.scaf, t⟩ ∧ blocky es := by
  induction h with
  | refl => exact ⟨[], .nil hI, blocky_nil⟩
  | @step q r _ hadj hy hstand hcell hhead hdesc hasc ih =>
    obtain ⟨es, hrun, hbl⟩ := ih
    have hIq : I (⟨σ.built, σ.scaf, q⟩ : State) := hrun.last_inv
    have hstep : Step schematic ⟨σ.built, σ.scaf, q⟩ (.climb r) ⟨σ.built, σ.scaf, r⟩ :=
      .climb hadj hy hstand hcell hhead hdesc hasc
    have hone : WalkRun Ext schematic I ⟨σ.built, σ.scaf, q⟩ [.climb r]
        ⟨σ.built, σ.scaf, r⟩ :=
      .cons hIq hstep trivial (.nil (hpres _ _ _ hIq hstep))
    exact ⟨es ++ [.climb r], hrun.append hone,
      blocky_append hbl (blocky_cons (fun _ _ => by simp) blocky_nil)⟩

/-! ## The run-level composition: the movement pass as a `WalkRun`

The physics end theorem's composition row, assembled. `replay_events` is the per-event
lemma — every accepted arm is a legal, walk-justified fragment of a `WalkRun` from the model
state the correspondence names to `mstep`'s successor — and `movementReplay_walkRun` runs it
over `stepRun` through `stepRun_accept'`, gluing with `WalkRun.append`.

**What each arm contributes.** `.walk` is a whole chain: `walkConnected_iff` turns the
checker's BFS into a `Climb` and `climb_run_gen` realizes it as `Step.climb` events, one per
navmesh move. `.place`, `.scaffold` and `.unscaffold` are single events through the handler
rows. `.ret` is one walk-justified teleport, `ret_step` for the physics and `ret_justified`
for the `Maneuver`; `ret_events` packages the two with the level bookkeeping the arm's
`corridor.y ≤ player.y` test supplies in both the `descend` and the flat case.
`.pillarChoice` and `.pillarAbandon` contribute no events at all.

**Three things are parameters rather than theorems, and each is honest about what it owes.**
`I` is any predicate closed under `Step` — the composition never inspects it, so
`Inv.gateSound`'s cumulative induction stays owed instead of being forced, and a consumer
who wants `Inv schematic` supplies exactly that closure. `OrderSide` is the order pass's half
of a placement's premises, and `OrderAlong` asks for it at the states the run reaches, read
off the checker state (which is what the order pass itself reads). `NoSelfFloor` is the
checker gap of the previous section, carried by `Along` for exactly the states that need it.

**A `do`-elaboration lesson worth the paragraph.** Every arm here has the same shape —
split the body, kill the early-exit branches, prove the survivor — and the tempting
`first | ⟨proof⟩ | simp at h` spelling is a trap: when the proof fails, `simp at h` succeeds
on the *surviving* branch too (it rewrites the yield equation), so the failure is reported
as an unsolved goal at the top of a 200-line block with no indication of which step broke.
`all_goals (first | (injection h with h; subst h) | injection h)` kills the exit branches
first — `injection` closes a constructor clash by itself and fails to `subst` when there is
none — and leaves the survivors to a plain `all_goals`, where every error points at its own
line. The other trap is `simpa using (h : ¬(!x = true))` for a Boolean disjunction: simp
normalizes `A ∨ B` to `¬A → B` in the hypothesis and not in the goal. `bool_of_not_not` does
the same job by `cases` and never enters the disjunction. -/

theorem bool_of_not_not {x : Bool} (h : ¬ ((!x) = true)) : x = true := by
  cases x <;> simp_all

theorem walkRun_single {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ σ' : State} {e : Event}
    (hpres : ∀ (s : State) (ev : Event) (s' : State), I s → Step schematic s ev s' → I s')
    (hI : I σ) (hstep : Step schematic σ e σ') (hj : Justified Ext σ e) :
    WalkRun Ext schematic I σ [e] σ' :=
  .cons hI hstep hj (.nil (hpres _ _ _ hI hstep))

theorem blocky_single {e : Event} (he : ∀ S b, e ≠ Event.place S b) : blocky [e] :=
  blocky_cons he blocky_nil

def OrderSide (schematic : Finset Pos) (σ : State) : Conformance.TStep → Prop
  | .place b _ _ _ _ =>
      toPos b ∈ schematic ∧ ∀ q ∈ schematic, gateBox (toPos b) q → q ∈ σ.built
  | .scaffold b _ _ _ _ =>
      toPos b ∉ schematic ∧ ∀ q ∈ schematic, gateBox (toPos b) q → q ∈ σ.built
  | _ => True

theorem ret_events {schematic : Finset Pos} {I : State → Prop} {minX maxX minZ maxZ : Int}
    {σ : State} {solid sealing : Std.HashSet C3} {player c corridor : C3}
    (hpres : ∀ (s : State) (e : Event) (s' : State), I s → Step schematic s e s' → I s')
    (hI : I σ)
    (hsub : ∀ q : C3, sealing.contains q = true → solid.contains q = true)
    (hsolid : ∀ q : C3, solid.contains q = true ↔ σ.solid (toPos q))
    (hseal : ∀ (col : Col) (yy : ℤ), 0 ≤ yy →
      (sealing.contains ⟨col.1, yy, col.2⟩ = true ↔ colPos col yy ∈ σ.built))
    (hfeet : σ.feet = toPos player) (hpy : 0 ≤ player.y)
    (hcorr : corridor = c ∨ corridor = Conformance.MC3 c 0 1 0)
    (hstand : Conformance.canStand solid c = true) (hle : corridor.y ≤ player.y)
    (hlaunch : Conformance.flatEscapes sealing minX maxX minZ maxZ player = true)
    (hland : Conformance.flatEscapes sealing minX maxX minZ maxZ corridor = true) :
    ∃ es, WalkRun (OutOfBounds minX maxX minZ maxZ) schematic I σ es
      ⟨σ.built, σ.scaf, toPos c⟩ ∧ blocky es := by
  have hair : solid.contains c = false := by
    simp only [Conformance.canStand, Bool.and_eq_true, Bool.not_eq_true'] at hstand
    exact hstand.1.2
  have hcy : 0 ≤ c.y := nonneg_of_air hsolid hair
  have hdesc : (toPos c).y ≤ σ.feet.y := by
    rw [hfeet]
    simp only [toPos_y]
    rcases hcorr with rfl | rfl
    · exact hle
    · simp only [Conformance.MC3] at hle; omega
  have hstep := ret_step (schematic := schematic) hsolid hdesc hstand
  have hj := ret_justified hsub hseal hfeet hpy hcy hcorr hstand hle hlaunch hland
  exact ⟨[.teleport (toPos c)], walkRun_single hpres hI hstep hj,
    blocky_single (fun _ _ => by simp)⟩

set_option maxHeartbeats 1000000 in
-- Seven arms, each split into every branch of its early-return chain and each survivor
-- discharged against a handler row: the default budget covers about half the `split`s.
theorem replay_events {schematic : Finset Pos} {I : State → Prop}
    {minX maxX minZ maxZ : Int} {σ : State} {step : Conformance.TStep} {r r' : MSt}
    (hpres : ∀ (s : State) (e : Event) (s' : State), I s → Step schematic s e s' → I s')
    (hI : I σ) (hinv : MReplay σ r) (hst : MStand r) (hord : OrderSide schematic σ step)
    (h : mbody minX maxX minZ maxZ step r = .yield r') :
    ∃ es, WalkRun (OutOfBounds minX maxX minZ maxZ) schematic I σ es (mstep σ step) ∧
      blocky es := by
  obtain ⟨hlive, hsol, hsc, hse, hft, hsub, hfr, hpos⟩ := hinv
  cases step with
  | walk c =>
    simp only [mbody] at h
    (repeat' split at h)
    all_goals (first | (injection h with h; subst h) | injection h)
    all_goals
        (
           have hwc : Conformance.walkConnected (mSolid r) (mPlayer r) c = true := by
             exact bool_of_not_not (by assumption)
           have hcl : Climb σ σ.feet (toPos c) := by
             rw [hft]; exact (walkConnected_iff hsol hst).mp hwc
           exact climb_run_gen hpres hI hcl)
  | place b f es ey cert =>
    obtain ⟨hb, hgate⟩ := hord
    simp only [mbody] at h
    (repeat' split at h)
    all_goals (first | (injection h with h; subst h) | injection h)
    all_goals
        (
           have hair : (mSolid r).contains b = false := bool_of_not (by assumption)
           have hstance : ((mPlayer r == b) || ((mPlayer r).y == b.y + 1 &&
               Conformance.dirs.any fun d => mPlayer r == Conformance.MC3 b d.1 1 d.2))
               = true := bool_of_not_not (by assumption)
           have hstep := place_step hsol hft hair hstance hst hb hgate
           exact ⟨[.placeBlock (toPos b)], walkRun_single hpres hI hstep trivial,
             blocky_single (fun _ _ => by simp)⟩)
  | scaffold b f es ey cert =>
    obtain ⟨hschem, hgate⟩ := hord
    simp only [mbody] at h
    (repeat' split at h)
    all_goals (first | (injection h with h; subst h) | injection h)
    all_goals
        (
           have hpb : mPlayer r = b := by
             simpa using (by assumption : ¬ ((mPlayer r != b) = true))
           have hair : (mSolid r).contains b = false := bool_of_not (by assumption)
           have hpost : Conformance.canStand ((mSolid r).insert b) (Conformance.MC3 b 0 1 0)
               = true := bool_of_not_not (by assumption)
           have hcs : Conformance.canStand (mSolid r) (mPlayer r) = true := hst
           rw [hpb] at hcs
           simp only [Conformance.canStand, Bool.and_eq_true] at hcs
           have hftb : σ.feet = toPos b := by rw [hft, hpb]
           have hstep := scaffold_step hsol hftb hair hcs.1.1 hpost hschem hgate
           exact ⟨[.scaffold], walkRun_single hpres hI hstep trivial,
             blocky_single (fun _ _ => by simp)⟩)
  | unscaffold c =>
    simp only [mbody] at h
    (repeat' split at h)
    all_goals (first | (injection h with h; subst h) | injection h)
    all_goals
        (
           have hc : (mScaf r).contains c = true := bool_of_not_not (by assumption)
           have hstep := unscaffold_step (schematic := schematic) hsc hc
           exact ⟨[.unscaffold (toPos c)], walkRun_single hpres hI hstep trivial,
             blocky_single (fun _ _ => by simp)⟩)
  | pillarChoice tg shp fo ce => exact ⟨[], .nil hI, blocky_nil⟩
  | pillarAbandon tg ce => exact ⟨[], .nil hI, blocky_nil⟩
  | ret c descend =>
    have hpy : 0 ≤ (mPlayer r).y := by
      have hcs : Conformance.canStand (mSolid r) (mPlayer r) = true := hst
      simp only [Conformance.canStand, Bool.and_eq_true, Bool.not_eq_true'] at hcs
      exact nonneg_of_air hsol hcs.1.2
    simp only [mbody] at h
    (repeat' split at h)
    all_goals (first | (injection h with h; subst h) | injection h)
    all_goals
      first
        | exact ret_events hpres hI hlive.sealSub hsol hse hft hpy (Or.inr rfl)
            (bool_of_not_not (by assumption))
            (by simpa using
              (by assumption : ¬ ((Conformance.MC3 c 0 1 0).y > (mPlayer r).y)))
            (bool_of_not_not (by assumption)) (bool_of_not_not (by assumption))
        | exact ret_events hpres hI hlive.sealSub hsol hse hft hpy (Or.inl rfl)
            (bool_of_not_not (by assumption))
            (by simpa using (by assumption : ¬ (c.y > (mPlayer r).y)))
            (bool_of_not_not (by assumption)) (bool_of_not_not (by assumption))

def OrderAlong (schematic : Finset Pos) (step : Conformance.TStep) (r : MSt) : Prop :=
  ∀ σ : State, MReplay σ r → OrderSide schematic σ step

theorem movementReplay_walkRun {t : Conformance.Trace} {schematic : Finset Pos}
    {I : State → Prop} {σ₀ : State}
    (hpres : ∀ (s : State) (e : Event) (s' : State), I s → Step schematic s e s' → I s')
    (hI0 : I σ₀) (h0 : MReplay σ₀ (minit t)) (hs0 : MStand (minit t))
    (hside : Along (fun step r => NoSelfFloor step r ∧ OrderAlong schematic step r)
      (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) t.steps.toList (minit t))
    (h : Conformance.movementReplay t = none) :
    ∃ (es : List Event) (σ : State),
      WalkRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) schematic I σ₀ es σ ∧
      blocky es ∧ I σ ∧
      MReplay σ (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        t.steps.toList (minit t)) := by
  rw [movementReplay_eq] at h
  have key := stepRun_accept'
    (g := mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
    (P := fun r => ∃ (es : List Event) (σ : State),
      WalkRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) schematic I σ₀ es σ ∧
        blocky es ∧ I σ ∧ MReplay σ r ∧ MStand r)
    (Q := fun r => mtail r = none)
    (S := fun step r => NoSelfFloor step r ∧ OrderAlong schematic step r)
    (fun a s r hd => by obtain ⟨m, hm⟩ := mbody_done_msg hd; simp [mtail, hm])
    (fun a s r hp hS hy => by
      obtain ⟨es, σ, hrun, hbl, hIσ, hmr, hms⟩ := hp
      obtain ⟨hfloor, hordA⟩ := hS
      obtain ⟨es', hrun', hbl'⟩ := replay_events hpres hIσ hmr hms (hordA σ hmr) hy
      exact ⟨es ++ es', mstep σ a, hrun.append hrun', blocky_append hbl hbl',
        hrun'.last_inv, replayInv_yield hmr hy, mstand_yield hms hfloor hy⟩)
    t.steps.toList (minit t) ⟨[], σ₀, .nil hI0, blocky_nil, hI0, h0, hs0⟩ hside h
  obtain ⟨es, σ, hrun, hbl, hIσ, hmr, -⟩ := key
  exact ⟨es, σ, hrun, hbl, hIσ, hmr⟩

/-- **The physics end theorem at the model's real invariant.** The run invariant the
composition abstracted over can simply be `Inv schematic`: `Progress.Inv.step` is the
per-step preservation — every `Step` constructor carries its own `hgate`, and `built` only
grows, so `GateSound`'s conclusion is monotone in the right direction — and `WalkRun`'s own
`cons` is the induction. What the previous round's skeleton listed as an owed cumulative
induction was already a theorem. -/
theorem movementReplay_physics {t : Conformance.Trace} {schematic : Finset Pos} {σ₀ : State}
    (hI0 : Inv schematic σ₀) (h0 : MReplay σ₀ (minit t)) (hs0 : MStand (minit t))
    (hside : Along (fun step r => NoSelfFloor step r ∧ OrderAlong schematic step r)
      (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) t.steps.toList (minit t))
    (h : Conformance.movementReplay t = none) :
    ∃ (es : List Event) (σ : State),
      WalkRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) schematic
        (Inv schematic) σ₀ es σ ∧ blocky es ∧ Inv schematic σ ∧
      MReplay σ (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        t.steps.toList (minit t)) :=
  movementReplay_walkRun (fun _ _ _ hI hs => Inv.step hI hs) hI0 h0 hs0 hside h

/-! ## The physics end theorem: the map, and where it is

`replay_physics` at the end of this file is the theorem — a trace the checker passes is a
legal, walk-justified, blocky run of the model from the correspondence's start state, under
`Inv`. This block is the map of what goes into it; the statement it was drawn for is

    theorem physics (t : Trace)
        (hpass : Conformance.replay t = .pass x k n)
        (…ingestion, the checker gap…)
        : ∃ es σ, WalkRun (OutOfBounds …) S (Inv S) σ₀ es σ ∧ blocky es ∧ Inv S σ
      where S := SchemOf t.blocks

— stated at the RAW frame, which is the movement pass's own and the only one consistent
with `MReplay σ₀ (minit t)`; the shift lives inside the transports (see "The two-pass
synchronization"). `replay_physics` says the run is legal; it says nothing about what the
run BUILT. That half is the order pass's TAIL (`pending = []` in `otail`) and it is
`replay_physics_complete`, in the completeness section below — same hypotheses, and two
extra conclusions that sandwich `σ.built` between `SchemOf t.blocks` and
`σ₀.built ∪ SchemOf t.blocks`.

| obligation | discharged by |
| --- | --- |
| the loop as structural recursion | `forIn_id_step`, `movementReplay_eq` |
| the terrain prefix loop | `forIn_id_foldl` |
| `.walk` ⇒ `Step.climb`* | `walkConnected_iff` + `climb_run_gen` |
| `.place` ⇒ `Step.placeBlock` | `place_step`, in `replay_events` |
| `.scaffold` ⇒ `Step.scaffold` | `scaffold_step`, in `replay_events` |
| `.unscaffold` ⇒ `Step.unscaffold` | `unscaffold_step`, in `replay_events` |
| `.ret` ⇒ `Step.teleport` + `Justified` | `ret_events` |
| gate premises, shifted → raw | `gate_transport`, `schem_transport`, `SchemOf_map_shift` |
| `hgate` from the order pass | `gatesOk` + `mem_gateCells_iff` |
| `hschem` from the order pass | `Conformance.lean:1387` |
| `Step.scaffold.hstand` | `MStand`'s footing conjunct, at the arm's `player == b` |
| state correspondences across each write | `replayInv_yield`, per arm |
| the snapshot across a vanishing | `burstSub_erase` |
| `Inv.scafFree` | `Conformance.lean:1387` again |
| standability at the live feet | `MStand` + `NoSelfFloor`, the latter off the arm |
| the order pass's premises | `OrderSide`/`OrderAlong` — *owed* as a supply |
| `Inv.gateSound` | `Progress.Inv.step` — see `movementReplay_physics` |
| the run-level composition | `movementReplay_walkRun`, `movementReplay_physics` |
| the order pass's premises, supplied | `orderAlong_of_pass`, via `along_of_sync`/`OSync` |
| the whole thing, at `.pass` | `replay_physics` |
| every schematic cell is built | `schemOf_sub_built`, via `OFull`/`otail_pass_pending` |
| nothing else is built | `walkRun_built_sub`, off `Step`'s two writing constructors |
| both, at `.pass` | `replay_physics_complete`, `replay_physics_exact` |

**★ The ingestion hypothesis, in the form its two readers consume.** The model's ground is
the whole half-space `p.y < 0`; the checker's is whatever `solidLive`'s ground part holds.
`solidLive_sound` needs nothing, but `solidLive_air_of_nonneg` and the `climbSet` BFS need
the converse, which is false unless the ground part is total below zero. So the hypothesis
is exactly `SolidLiveOf`'s ground part being *complete*:

    hfill : ∀ q : C3, q.y < 0 → ground.contains q = true

stated post-shift, over the same `ground` `SolidLiveOf` names. That is the cleaner global
form and it does state well: with it, `solidLive_iff_of_nonneg` extends to all `y` and both
exposed readers close. It is false for a trace whose terrain has caves and true by
construction for the superflat worlds the corpus and the owner's scope use — which is why it
belongs in the statement rather than in a checker guard.
**The owed list, exactly.** `movementReplay_walkRun` is the physics half as a theorem, and
what it still asks for as hypotheses is the whole of what is left: (1) `hpres`, the run
invariant's closure under `Step` — **discharged**: `Progress.Inv.step` has been in the tree
since the order-free-invariants layer, every `Step` constructor carries its own `hgate`, and
`built` only grows, so `movementReplay_physics` states the theorem at `Inv schematic`
outright and no cumulative induction was ever owed; (2) `OrderAlong`, the
order pass's `hb`/`hschem`/`hgate` supply — **discharged** by `orderAlong_of_pass`, the joint
induction over the two loops; (3) `NoSelfFloor` — **discharged** by the `.unscaffold`
arm's second test (`c == MC3 player 0 (-1) 0` ⇒ reject), read off an accepted arm by
`mbody_noSelfFloor` and lifted to the run by `along_noSelfFloor`, so no end theorem asks
for it; (4) `hfill` above, ingestion; and (5)
`MReplay σ₀ (minit t)` with `MStand (minit t)`, which is ingestion again — the terrain fold
against `σ₀.solid`, and the start position being standable, neither of which the loop tests.
Nothing else is owed on the movement side. -/

/-! ## Scouting the order pass: what its loop is made of

`movementReplay_eq`'s recipe is banked and `replay`'s order phase is the next loop, so this
is the reconnaissance a successor should not have to repeat. Four findings, two of which
change the plan.

**It is one loop, and its body is the largest in the checker.** The order phase is a single
`for step in t.steps.push (.walk t.start)` — the pushed sentinel exists only to discharge a
guard held by a trace's last placement — with a prologue and a seven-arm match. The prologue
is the held no-strand guard's discharge; the arms are `.walk` and `.ret` (no-ops),
`.unscaffold`, `.pillarAbandon`, `.pillarChoice`, `.scaffold`, `.place`. Only the last two
carry menu content. A tail of five sequential checks follows the loop, one of them another
`for` with an early return.

**The arms contain their own loops, and those inner loops can return.** This is what the
movement pass did not have. The prologue's owed-work sweep is a `for j in pending` with a
nested `for q in w.slices[j]!`; `.scaffold` and `.place` each run a `for j in pending` unlock
sweep; and every failure path builds its diagnostic with another `for j in pending`. A
`return .fail` inside any of them exits the whole function, so those inner `forIn`s live in
the same early-return monad as the outer one and are themselves `stepRun`-shaped: an outer
`stepRun` whose body contains inner ones. The unlock sweeps do not return and are ordinary
folds. The diagnostic sweeps only shape a rejection message, so a soundness-only reflection
— accepted ⇒ model proposition, which is all any of this needs — can ignore them entirely.

**`while` is not in the fold machinery, and the way past it is a hypothesis, not a lemma.**
The implicit-ground branch — the synthesized floor slab for a trace with no terrain — is a
nested `while x ≤ maxX + 2 do while z ≤ maxZ + 2 do`. Lean elaborates `while` to a `forIn`
over `Lean.Loop`, whose instance reduces to `whileM`: neither a list nor an array fold, so
`forIn_id_foldl`, `forIn_id_step'` and `stepRun` have nothing to say about it and a fixpoint
argument would be needed. It sits under `if t.terrain.isEmpty`, so the cheap and honest move
is to scope the order-pass reflection at `t.terrain ≠ #[]` — the branch the SKIP filter's
`tmax < smin` test already assumes, and the one every corpus trace with terrain takes.
Reflecting the synthesized slab is a separate and separable job.

**Where `OrderAlong`'s three obligations actually sit** — all in the `.place` and `.scaffold`
arms, all ahead of the arm's writes:

| obligation | the checker's test | arm |
| --- | --- | --- |
| `hb` (`toPos b ∈ schematic`) | `w.sliceOf.get? c` answering `some i` | `.place` |
| `hschem` (`toPos b ∉ schematic`) | `if w.schem.contains c then fail` | `.scaffold` |
| `hgate` (gate box built) | `gatesOk D.w built i` | `.place` |
| `hgate` (gate box built) | `c.gateCells.all` over unbuilt schematic cells | `.scaffold` |

`mem_gateCells_iff` and `gatesOk_iff` already render both gate tests, `mkWld_schem` renders
the schematic test, and `gate_transport`/`schem_transport` carry them from the shifted frame
to the movement pass's raw one. `OrderAlong` is therefore assembly rather than new
mathematics — once the loop is decomposed.

**And where the menu facts sit, for the menu theorem after it.** The same two arms: `.place`
runs `D.checkStep` (the positional serve check, once per slice at its first block) and then
`gatesOk`, `D.eligible` and `D.reserveOk` at *every* block; `.scaffold` runs
`D.checkPillarChoice` against the recorded choice, and `.pillarChoice` runs it again at the
commitment. `eligible_iff_end` and the charge row render the ledger half already;
`checkStep`, `enterable`, `preemptOk` and `strandReason` are the unreflected remainder. The
menu theorem is a different end theorem over the same loop, so decomposing the loop once
serves both — which is the argument for doing that decomposition as its own round. -/

/-! ## The hypothesis roster, spent

Every `h*` the charge row once assumed, and where it went. Three entries were never
obligations — they were artefacts of quantifying over the slice family instead of naming
it — and the rest are now theorems about `mkWld`/`mkData`/`components`.

| hypothesis | shape | status |
| --- | --- | --- |
| `BandCorr.tof` | `c ∈ w.slices[j]! ↔ toPos c ∈ Tof j` | **DEAD** — `rfl` at `TofOf` |
| `BandCorr.list` | `slices = (range w.slices.size).map Tof` | **DEAD** — `rfl` at `TofOf` |
| `BandCorr.emp` | `w.slices.size ≤ j → Tof j = ∅` | **DEAD** — `TofOf_empty` |
| `BandCorr.schem` | `w.schem.contains q ↔ toPos q ∈ schematic` | **DEAD** — `mkWld_schem` |
| `BandCorr.pad` | schematic strictly inside the box by 2 | **DEAD** — `mkWld_pad` |
| `BandCorr.subT` | `Tof j ⊆ schematic` | **DEAD** — `mkWld_subT` |
| `BandCorr.lvl` | `∀ q ∈ Tof j, q.y = w.lvl[j]!` | **DEAD** — `mkWld_lvl_of` |
| `hbands` | `D.bands.get? y = some (mkBand w y)` | **DEAD** — `mkData_bands` |
| `hleaves` | `D.leaves.get? (y, i) = leaveRankOf …` | **DEAD** — `mkData_leaves_in`/`_out` |
| `hne` | `(Tof j).Nonempty` | **DEAD** — not needed; `charges_empty` |
| `hinj` | distinct indices name distinct slices | **DEAD** — `mkWld_TofOf_disj` |

`bandCorr_mkWld` assembles the first seven, and `eligible_iff_mkWld` the whole row.

Three of the entries changed shape on the way out, and the shapes are the finding.

`hbands` is not available at every `y`: the registry carries the levels some slice put
there and nothing else. The row only ever reads the two bands `[lvl i, lvl i - 1]`, which
`mkData`'s `ys` set does cover for an existing slice, so `eligible_iff` now asks for the
registry at those two bands and gets them from `mkData_bands`. `hleaves` is likewise
conditional — the leaf loop writes the single key `(lvl k + 1, k)` per index, and that is
exactly the key `chargeOf`'s leave arm reads, so the hypothesis is asked for only under
`w.lvl[k]! = y - 1`.

`hne` is gone rather than proved. A component does always hold its seed
(`mkWld_TofOf_nonempty`), but only in range, and the row quantifies over `pending` without
one — so instead of a guard, the empty slice is *handled*: `charges_empty` says an empty
`U` charges nothing, and the checker's registries answer `none` there for reasons the
correspondence already delivers. The empty-`U` gap the band round recorded was not a gap.

`hinj` weakened to disjointness for the same reason. `Tof a ≠ Tof b` is false out of range
(both are `∅`); `Tof a ∩ Tof b = ∅` is true everywhere, and it is what `components`
actually proves. The row recovers the inequality it needs from disjointness *plus*
nonemptiness, and takes the empty branch when nonemptiness fails.

**The honest limit, lifted.** The rows above are stated over the family the slicer
names and touch it only through membership, so they hold of whatever that family is —
`eligible_iff_mkWld` says the checker's Boolean is the model's proposition at the
checker's own slice family, which is what a conformance sweep needs and is strictly
weaker than saying the family is the right one. "Ingestion 4" then proves the family *is*
the right one: `TofOf_eq_component` identifies each emitted slice with the model's
component through its seed, and `theSlices_perm` identifies the emitted list with
`theSlices (SchemOf cells)` up to order. The completeness statement that limit named —
`compScan`'s fixed point reaching every connected schematic cell — is `compScan_fix`.

The one surviving side condition is `i < w.slices.size` in the `_mkWld` row: the placed
slice exists. It is a fact about the trace, not about the bridge. -/

/-! ## Scouting: past the charge row

The charge row is closed and unconditional: `eras_iff`, `peel_mkBand_iff`, `hasPeel_iff`,
`chargeOf_iff`, `chargeBlocks_iff` and `eligible_iff` render the whole ledger the order
pass gates on, `leaveRankOf_mkBand_iff` carries no band hypothesis, and
`eligible_iff_mkWld` states the row against the data `mkWld`/`mkData` actually build —
at the family "Ingestion 4" identifies with `theSlices`.

The exterior is closed too: `eligible_iff_end` and its neighbours read at
`extOf (SchemOf cells)` over `theSlices (SchemOf cells)`, which is verbatim what
`BraidSched.init` and `braid_buildable_on_foot` are stated at.

`Data.frozen ↔ Frozen` (`Strategy.lean:487`), `Data.gapSeeded ↔ GapSeeded` (`:461`) and
`Data.drains ↔ Drains` (`:428`) are the next rows. What is known from here: all three are
stated over the same slice family and the same ledger the roster covered, so they should
need no new *ingestion* hypotheses — `bandCorr_mkWld` and the two registry lemmas are
reusable verbatim; whether they need new *machinery* depends on which BFS each reaches
for, and `Data.drains` is the one to look at first because `Drains` is the reservation's
leave-charge notion and so runs through `leaveRankOf`, which is already rendered.

## Scouting: the end theorem

Every arm of the movement pass is now a row, so it is worth writing down what the end
theorem would say and what still stands between here and it. The statement:

    replay t = .pass … → ∃ es σ', WalkRun (extOf S) S (Inv S) σ₀ es σ' ∧ blocky es ∧
      σ'.built = S            (S := SchemOf (t.blocks.map sh))

**Who supplies each event.** `.walk` → a chain of `Step.climb`, from `walkConnected_iff`
through `Interleave`'s `climb_run`; `Justified` is `True` at a climb. `.place` →
`place_step`, with `hb` from ingestion (`SchemOf_map_shift`) and `hgate` from the order
pass's `gatesOk` through `mem_gateCells_iff` and `gate_transport`. `.scaffold` →
`scaffold_step`, with `hschem`/`hgate` from `Conformance.lean:1387`/`:1389` and — this is
the round's second no-gap verdict — `hstand` from `checkPillarChoice`'s
`solidLive.contains sh.supp` (`:616`): for every pillar shape the support is the first
cell's own `down`, and for a column's later cell the arm re-checks as `diag1` at that cell,
whose support is again its `down`. So the footing premise the arms never test locally is
the order pass's, exactly like the other two. `.unscaffold` → `unscaffold_step` plus the
two erase correspondences. `.ret` → `ret_step` and `ret_justified`.

**Where the schedule enters, and where it does not.** The theorem above is *physics only*:
it says the trace is a legal walk-justified run that finishes the schematic, and it needs
no menu row at all. That is worth being explicit about, because it is the half a
conformance sweep most directly evidences. The menu half — every step the trace took was
on the proven menu, which is what makes the corpus evidence about `BlockSched`/`BraidSched`
rather than about physics — is a *separate* end theorem over the order pass, and it is
where `BraidSched.step` and `complete_flat` enter. Do not fuse them: the physics theorem is
reachable now and the menu theorem is not.

**What is genuinely unproven, ranked by risk.**

1. **The order pass's `forIn` fold.** `movementReplay`'s is done — `movementReplay_eq`,
   and the induction over it — which also settles the *method* for the remaining one:
   transcribe the body, relate it pointwise, and split the closing defeq check arm by arm.
   `replay`'s order loop is the same shape over different variables, so what is left there
   is length rather than risk.
2. **`solidLive` versus `solid`.** The order pass *synthesizes* a ground slab where the
   movement pass carries the trace's actual terrain. Both are meant to render `σ.solid`'s
   `y < 0` disjunct, but they are different sets and no row relates them — and
   `checkPillarChoice`'s support test, the thing that now supplies `Step.scaffold.hstand`,
   is read against the synthesized one while the handler row wants the live one. This is
   the only place the two passes' worlds can disagree. High risk *because* it is quiet.
3. **The two-state burst invariant** (this round's finding): mid-burst certificate facts
   attach to the burst-start state, not the live one, because `Escape` is anti-monotone in
   the blocker and `burstSealing ⊊ sealing` is reachable. New content, medium risk.
4. **`Inv`'s two fields across the run.** `scafFree` is `:1387` again; `gateSound` is
   cumulative and needs an induction saying every placement respected its gate box. Both
   available, neither assembled. Medium.
5. **`strandReason`**, soundness only. Every ingredient is now reflected except
   `owedReady`; the assembly is large but each piece is known. Medium.
6. **`checkStep` / `enterable` / `preemptOk`**, soundness only. The ledger half is
   `eligible_iff_end` and the corridor half is `liveReach_iff_escape_end`; what is new is
   `enterable`'s three arms and `preemptOk`'s `walkReach`. Medium.
7. **`checkPillarChoice`**, soundness only — mostly `gatesOk`/`eligible`/`frozen`, already
   done, plus `shapes`, a finite table. Low.
8. **The `.skip` paths.** `replay` can answer `.skip` before the order pass ever runs, so
   the end theorem must be stated at `.pass` and say so. Low, but it must be said.

Only the SOUND direction (checker accepts ⇒ model proposition) is needed for any of 5–7:
a checker stricter than the model costs nothing.

`compScan`'s own fuel is spent in exactly one place, `compScan_fix`: every *soundness*
fact the slicer contributes is preserved at every fuel including exhaustion, and only the
closure half — the scan reached everything connected — needs to know the scan finished by
exhausting its index. The bound is `array_size_le_card`, and the pattern is the one the
remaining floods will want. -/

/-! ## The order pass, as a structural recursion

`movementReplay_eq`'s recipe, run on the bigger loop — and the scouting block above is its
plan, with four corrections the transcription forced.

**The threaded state's field order is ALPHABETICAL.** The movement round read its order off
the elaborated term and recorded it as "near-reverse, but with `player` and `scafStanding`
swapped"; the rule is simpler than that and holds here too, across fifteen variables and
every inner loop: the `do` elaborator threads the mutated variables sorted by NAME, with
the early-`return` slot in `fst`. `abandonedLocks, begun, bornAbove, built, heldGuard,
last, pending, pillarChoices, prevSlice, remCount, scafLive, sealingLive, solidLive,
switches, unlockSeen` — and `⟨bornAbove, unlockSeen⟩` in the unlock sweep, `⟨sealingLive,
solidLive⟩` in the terrain fold. Reading it off the initial-state literal is still the
fastest way to confirm it, but it no longer has to be guessed.

**Every `if` that is followed by more statements duplicates them.** The scout counted one
loop and seven arms; the elaborated term holds THREE copies of the arm match (the prologue's
held-guard discharge is `if`/`match`/`match`, and each non-returning path carries the whole
match) and EIGHT copies of `.place`'s writing tail (`switches`, `begun` and the
slice-completion test are three nested join points). `ite c (k a) (k b)` is not defeq to
`k (ite c a b)`, so the transcription has to duplicate too — via a local `fun` per join
point, which zeta-beta-reduces to the elaborator's own copies. `oarms` and the `.place`
layers below are that discipline made into named definitions.

**Naming those layers is not cosmetic — it is what makes the arm provable about.** With the
tail inlined, `split at h` on the `.place` arm dies inside its own `simp` (`maximum number
of steps exceeded`, `Simp.Config.maxSteps`, which no `set_option` reaches from a `split`
call). Behind `oPlaceLock`/`oPlaceServe`/`oPlaceLedger`/`oPlaceCommit` each layer is a
small term and every proof about the arm is four one-line steps. Any future round that has
to case-split a large `do` arm should factor first and split second.

**The `while` nest stays out, as scouted.** `oprologue` is the pre-loop verdict chain in
its post-`hterr` shape, so `orderReplay_eq` is unconditional except for
`t.terrain.isEmpty = false`; the implicit-ground slab is the branch it does not enter. The
skip test has to be written `if decide (oTop t ≥ oBot t)` rather than `if oTop t ≥ oBot t`:
the source's `!t.terrain.isEmpty && tmax ≥ smin` is a BOOLEAN conjunction, so the `ite`'s
condition is `… = true` with `instDecidableEqBool`, and the `Prop`-instance spelling is not
defeq to it. -/

/-! ## The order pass, as a structural recursion -/

abbrev OSt := MProd (Option Conformance.Verdict)
  (MProd (List (Conformance.RecordedPillarChoice × Nat))
  (MProd (Std.HashSet Nat)
  (MProd (Std.HashSet Nat)
  (MProd (Std.HashSet C3)
  (MProd (Option (C3 × Bool))
  (MProd (Option (C3 × C3 × Int × Option Nat × String))
  (MProd (Option Nat)
  (MProd (List Nat)
  (MProd (List (Conformance.RecordedPillarChoice × Nat))
  (MProd (Option Nat)
  (MProd (Array Nat)
  (MProd (Std.HashSet C3)
  (MProd (Std.HashSet C3)
  (MProd (Std.HashSet C3)
  (MProd Nat
  (MProd (Std.HashSet Nat)
  (MProd Int
  (MProd (List C3)
  (MProd (Option ((List (Nat × Bool) × List Nat) × Int × String))
         Nat)))))))))))))))))))

def oAband (r : OSt) : List (Conformance.RecordedPillarChoice × Nat) := r.snd.fst
def oBegun (r : OSt) : Std.HashSet Nat := r.snd.snd.fst
def oBorn (r : OSt) : Std.HashSet Nat := r.snd.snd.snd.fst
def oBuilt (r : OSt) : Std.HashSet C3 := r.snd.snd.snd.snd.fst
def oBurst (r : OSt) : Option (C3 × Bool) := r.snd.snd.snd.snd.snd.fst
def oHeld (r : OSt) : Option (C3 × C3 × Int × Option Nat × String) :=
  r.snd.snd.snd.snd.snd.snd.fst
def oLast (r : OSt) : Option Nat := r.snd.snd.snd.snd.snd.snd.snd.fst
def oPending (r : OSt) : List Nat := r.snd.snd.snd.snd.snd.snd.snd.snd.fst
def oChoices (r : OSt) : List (Conformance.RecordedPillarChoice × Nat) :=
  r.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
def oPrev (r : OSt) : Option Nat := r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
def oRem (r : OSt) : Array Nat := r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
def oScaf (r : OSt) : Std.HashSet C3 := r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
def oSealing (r : OSt) : Std.HashSet C3 :=
  r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
def oSolid (r : OSt) : Std.HashSet C3 :=
  r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
def oSwitches (r : OSt) : Nat :=
  r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
def oUnlock (r : OSt) : Std.HashSet Nat :=
  r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
/-- The tracked anchor plane — the trace-side rendering of the model's `atop`,
braidOk-keyed (an ordinary serve re-bases to its own landing, a retained serve keeps
it, the burst's served target applies the rule at the closing vanish). -/
def oAnchor (r : OSt) : Int :=
  r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
/-- The tracked window — the model's `W`, the rider prefix at the anchor's level. -/
def oWindow (r : OSt) : List C3 :=
  r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
/-- The held delivery-window obligations — the G/W (pre-domain, G-marked) and U
(pre-sealed) lists of the last placement (`Data.deliveryDomains`) together with that
placement's own movement-verified feet hint, discharged with the no-strand guard at
the next scaffold-free instant, at THAT state's tracked window and the resolved plane
(`Conformance.deliveryPlane` — the tracked anchor raised to the held hint,
`Data.deliveryViolation`). -/
def oDeliv (r : OSt) : Option ((List (Nat × Bool) × List Nat) × Int × String) :=
  r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.fst
/-- The retained-serve count — the `PASS-RETAINED` bucket's payload. -/
def oWoken (r : OSt) : Nat :=
  r.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd.snd

def oTop (t : Conformance.Trace) : Int := t.terrain.foldl (fun a c => max a c.y) (-1000000)
def oBot (t : Conformance.Trace) : Int := t.blocks.foldl (fun a c => min a c.y) 1000000
def oShift (t : Conformance.Trace) : Int := oTop t + 1
def oSh (t : Conformance.Trace) (c : C3) : C3 := ⟨c.x, c.y - oShift t, c.z⟩
def oW (t : Conformance.Trace) : Wld := Conformance.mkWld (t.blocks.map (oSh t))
def oD (t : Conformance.Trace) : Data := Conformance.mkData (oW t)

def oGo (r : OSt) : ForInStep OSt :=
  .yield ⟨none, oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, oHeld r, oLast r, oPending r,
    oChoices r, oPrev r, oRem r, oScaf r, oSealing r, oSolid r, oSwitches r, oUnlock r,
    oAnchor r, oWindow r, oDeliv r, oWoken r⟩

def oFail (r : OSt) (v : Conformance.Verdict) : ForInStep OSt :=
  .done ⟨some v, oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, oHeld r, oLast r, oPending r,
    oChoices r, oPrev r, oRem r, oScaf r, oSealing r, oSolid r, oSwitches r, oUnlock r,
    oAnchor r, oWindow r, oDeliv r, oWoken r⟩

def oStatusLines (t : Conformance.Trace) (built : Std.HashSet C3) (pending : List Nat)
    (head : List String) : List String :=
  stepRun (fun j lines => .yield (lines ++ [(oD t).statusLine built pending j])) pending head

def oRecordsPillar (step : Conformance.TStep) : Bool :=
  match step with
  | .pillarChoice _ _ _ _ => true
  | .pillarAbandon _ _ => true
  | _ => false

def oSweepPlace (t : Conformance.Trace) (built : Std.HashSet C3) (fy : Int) (pending : List Nat)
    (s : MProd (Std.HashSet Nat) (Std.HashSet Nat)) : MProd (Std.HashSet Nat) (Std.HashSet Nat) :=
  stepRun (fun j u =>
    if !u.snd.contains j && Conformance.gatesOk (oD t).w built j then
      if (oW t).lvl[j]! + 1 > fy then .yield ⟨u.fst.insert j, u.snd.insert j⟩
      else .yield ⟨u.fst, u.snd.insert j⟩
    else .yield ⟨u.fst, u.snd⟩) pending s

def oSweepScaf (t : Conformance.Trace) (built : Std.HashSet C3) (held : Nat → Bool) (fy : Int)
    (pending : List Nat) (s : MProd (Std.HashSet Nat) (Std.HashSet Nat)) :
    MProd (Std.HashSet Nat) (Std.HashSet Nat) :=
  stepRun (fun j u =>
    if !u.snd.contains j && Conformance.gatesOk (oD t).w built j && !held j then
      if (oW t).lvl[j]! + 1 > fy then .yield ⟨u.fst.insert j, u.snd.insert j⟩
      else .yield ⟨u.fst, u.snd.insert j⟩
    else .yield ⟨u.fst, u.snd⟩) pending s

/-! ### The `.place` arm's six layers

The arm's own `if`s each duplicate everything after them — `switches`, `begun` and the
slice-completion test are three nested join points, so the elaborated arm holds EIGHT
copies of its writing tail. Naming the layers keeps every one of them a small term: it is
what makes `split` usable on the arm at all (see the slot discipline below), and it is the
inventory, since each layer is exactly one of the arm's checks.

The two outermost layers are the burst's shape (`oPlaceBurst`) and everything the arm does
once the shape is settled (`oPlaceRest`). They are split for the same reason as the four
below: the burst test writes `burst` on the way through, so the source's `match` duplicates
the whole rest of the arm, and naming the duplicate is what keeps a `split` tractable. -/

/-- `.place`, layer 6 — **the writes.** The block lands, the slice's remaining count drops,
a slice that just finished leaves `pending` and becomes `last`, the untouched reserve is
judged at the post state (scaffold-free instants only), the unlock sweep runs at this
placement's verified plane, and the no-strand guard is HELD — together with the G/W/U
delivery-window domains, keyed at the PRE-placement state (`begunPre` recovers the
pre-serve begun set; the fail path keeps the incoming slot, exactly as the source
returns before the assignment). -/
def oPlaceCommit (t : Conformance.Trace) (p pes : C3) (f pey : Int) (i switches : Nat)
    (begun : Std.HashSet Nat) (r : OSt) : ForInStep OSt :=
  let c := oSh t p
  let dd := (oD t).deliveryDomains (oBuilt r) begun (oPending r) i (oChoices r ++ oAband r)
  -- the braidOk-keyed routing slot: an ordinary serve re-bases the tracked pair to its
  -- own landing, a retained serve keeps it and counts (the PASS-RETAINED payload)
  let k0 : Int → List C3 → Nat → ForInStep OSt := fun anchor window woken =>
    let built := (oBuilt r).insert c
    let rem := (oRem r).set! i ((oRem r)[i]! - 1)
    let k3 : List Nat → Option Nat → ForInStep OSt := fun pending last =>
      if (oScaf r).isEmpty && !(oD t).reserveUntouchedOk built begun pending then
        oFail ⟨r.fst, oAband r, begun, oBorn r, built, oBurst r, oHeld r, last, pending,
            oChoices r, some i, rem, oScaf r, (oSealing r).insert c, (oSolid r).insert c,
            switches, oUnlock r, anchor, window, oDeliv r, woken⟩
          (.fail (oStatusLines t built pending
            [s!"block {p.str} of slice {i} (lvl {(oW t).lvl[i]!}) traps a " ++
              "dangered ring: no unbuilt direct support left in an untouched pending " ++
              "slice (reserve must survive in unbegun work)"]))
      else
        let u := oSweepPlace t built (f - oShift t) pending ⟨oBorn r, oUnlock r⟩
        .yield ⟨none, oAband r, begun, u.fst, built, oBurst r,
          some (Conformance.MC3 c 0 1 0, oSh t pes, pey - oShift t, some i, p.str),
          last, pending, oChoices r, some i, rem, oScaf r, (oSealing r).insert c,
          (oSolid r).insert c, switches, u.snd, anchor, window,
          some (dd, f - oShift t, p.str), woken⟩
    if rem[i]! == 0 then k3 ((oPending r).filter (· != i)) (some i)
    else k3 (oPending r) (oLast r)
  if (oScaf r).isEmpty then
    if (oD t).braidOk begun i (oPending r) c.y then
      k0 (c.y + 1) (c :: (oWindow r).filter (fun q => q.y == c.y)) (oWoken r)
    else k0 (oAnchor r) (oWindow r) ((oWoken r) + 1)
  else k0 (oAnchor r) (oWindow r) (oWoken r)

/-- `.place`, layer 5 — **the ledger, rechecked at EVERY block.** `gatesOk` is the `hgate`
obligation; `eligible` is the peel charge row; `reserveOk` is the direct-support
reservation. -/
def oPlaceLedger (t : Conformance.Trace) (p pes : C3) (f pey : Int) (i switches : Nat)
    (begun : Std.HashSet Nat) (r : OSt) : ForInStep OSt :=
  let b1 : OSt := ⟨r.fst, oAband r, begun, oBorn r, oBuilt r, oBurst r, oHeld r, oLast r,
    oPending r, oChoices r, some i, oRem r, oScaf r, oSealing r, oSolid r, switches, oUnlock r,
    oAnchor r, oWindow r, oDeliv r, oWoken r⟩
  if !Conformance.gatesOk (oD t).w (oBuilt r) i then
    oFail b1 (.fail [s!"block {p.str} of slice {i}: gates incomplete at the built world"])
  else if !(oD t).eligible i (oPending r) then
    oFail b1 (.fail
      [s!"block {p.str} of slice {i}: not peel-eligible (deeper pending charge)"])
  else if !(oD t).reserveOk (oBuilt r) i (oPending r) then
    oFail b1 (.fail (oStatusLines t (oBuilt r) (oPending r)
      [s!"block {p.str} of slice {i} (lvl {(oW t).lvl[i]!}): reserve broken " ++
        "mid-slice (a prior placement took the last direct support of a dangerous " ++
        "unseeded ring)"]))
  else oPlaceCommit t p pes f pey i switches begun r

/-- `.place`, layer 4 — **the positional serve check, once per slice.** `checkStep` is the
menu's own membership test and runs only at the slice's first block; `begun` is stamped
past it. -/
def oPlaceServe (t : Conformance.Trace) (p pes : C3) (f pey : Int) (i switches : Nat)
    (r : OSt) : ForInStep OSt :=
  let b0 : OSt := ⟨r.fst, oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, oHeld r, oLast r,
    oPending r, oChoices r, some i, oRem r, oScaf r, oSealing r, oSolid r, switches, oUnlock r,
    oAnchor r, oWindow r, oDeliv r, oWoken r⟩
  if !(oBegun r).contains i then
    match (oD t).checkStep (oBuilt r) (oPending r) (oLast r) (f - oShift t) i with
    | some reason =>
      let head :=
        s!"serve {i} (lvl {(oW t).lvl[i]!}, {((oW t).slices[i]!).size} blocks) at {p.str}"
      oFail b0 (.fail (oStatusLines t (oBuilt r) (oPending r)
        [s!"{head} OFF-MENU at first block: {reason}"]))
    | none =>
      if (oScaf r).isEmpty && !(oD t).entrySealOk (oBegun r) i (oPending r) then
        oFail b0 (.fail (oStatusLines t (oBuilt r) (oPending r)
          [s!"serve {i} (lvl {(oW t).lvl[i]!}) at {p.str} ENTRY-SEALED: a begun " ++
            "pending slice owns a schematic gate cell of it, or it begins directly under " ++
            "a begun slice's cells (own-column mirror)"]))
      else oPlaceLedger t p pes f pey i switches ((oBegun r).insert i) r
  else oPlaceLedger t p pes f pey i switches (oBegun r) r

/-- `.place`, layer 3 — **the load-bearing pillar prohibition**, judged against the LIVE
commitments: no block of a slice a committed column still owes cells to may be placed. -/
def oPlaceLock (t : Conformance.Trace) (p pes : C3) (f pey : Int) (i switches : Nat)
    (r : OSt) : ForInStep OSt :=
  let b0 : OSt := ⟨r.fst, oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, oHeld r, oLast r,
    oPending r, oChoices r, some i, oRem r, oScaf r, oSealing r, oSolid r, switches, oUnlock r,
    oAnchor r, oWindow r, oDeliv r, oWoken r⟩
  let pillarLocked := (oChoices r).any fun active =>
    match (oW t).sliceOf.get? active.1.target with
    | none => false
    | some k => k == i && (Conformance.pillarNext active).isSome
  if pillarLocked then
    oFail b0 (.fail [s!"block {p.str} of slice {i} is still locked behind a " ++
      "recorded pillar residual"])
  else oPlaceServe t p pes f pey i switches r

/-- `.place`, layer 2 — **the slice the block belongs to**, and the span bookkeeping the
index drives: a placement outside the schematic is rejected here, and a placement that
changes the slice bumps `switches`. -/
def oPlaceRest (t : Conformance.Trace) (p pes : C3) (f pey : Int) (r : OSt) : ForInStep OSt :=
  match (oW t).sliceOf.get? (oSh t p) with
  | none => oFail r (.fail [s!"placement {p.str} not in schematic"])
  | some i =>
    if oPrev r != some i then oPlaceLock t p pes f pey i (oSwitches r + 1) r
    else oPlaceLock t p pes f pey i (oSwitches r) r

/-- `.place`, layer 1 — **the burst's shape.** Outside a burst this is the identity. Inside
one it is the whole of the owner's ruling on the executable side: the act may serve the
target its own column was committed for, and may serve it once. The write it makes is the
other half of the ruling — the flag `.unscaffold` reads at the closing state to know that
the burst it is dismantling did serve. -/
def oPlaceBurst (t : Conformance.Trace) (p pes : C3) (f pey : Int) (r : OSt) : ForInStep OSt :=
  match oBurst r with
  | some (btarget, bserved) =>
    if bserved then
      oFail r (.fail [s!"block {p.str} is a SECOND schematic placement inside the burst on " ++
        s!"the column serving {btarget.str}: a bundle grows the build by exactly one block"])
    else if oSh t p != btarget then
      oFail r (.fail [s!"block {p.str} is placed mid-burst but is not {btarget.str}, the " ++
        "target the burst's own pillar column was committed for"])
    else
      oPlaceRest t p pes f pey ⟨r.fst, oAband r, oBegun r, oBorn r, oBuilt r,
        some (btarget, true), oHeld r, oLast r, oPending r, oChoices r, oPrev r, oRem r,
        oScaf r, oSealing r, oSolid r, oSwitches r, oUnlock r, oAnchor r, oWindow r,
        oDeliv r, oWoken r⟩
  | none => oPlaceRest t p pes f pey r

def oarms (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) : ForInStep OSt :=
  match step with
  | .walk _ => oGo r
  | .ret _ _ => oGo r
  | .unscaffold c =>
    let k : Option (C3 × Bool) → Int → List C3 → OSt := fun burst anchor window =>
      ⟨none, [], oBegun r, oBorn r, oBuilt r, burst, oHeld r, oLast r, oPending r,
        oChoices r, oPrev r, oRem r, (oScaf r).erase (oSh t c), oSealing r,
        (oSolid r).erase (oSh t c), oSwitches r, oUnlock r, anchor, window, oDeliv r,
        oWoken r⟩
    if ((oScaf r).erase (oSh t c)).isEmpty then
      match oBurst r with
      | some (btarget, false) =>
        oFail (k (oBurst r) (oAnchor r) (oWindow r))
          (.fail [s!"the burst on the column serving {btarget.str} broke its cells " ++
            "without ever placing that block: a bundle raises a column, serves the ONE block " ++
            "the column was committed for, and only then vanishes"])
      | some (btarget, true) =>
        -- the burst's served target applies the braidOk-keyed anchor rule at the act's
        -- closing state (`stepPillar` re-bases, `stepPillarRetained` retains)
        match (oW t).sliceOf.get? btarget with
        | some ib =>
          if (oD t).braidOk (oBegun r) ib (oPending r) btarget.y then
            .yield (k none (btarget.y + 1)
              (btarget :: (oWindow r).filter (fun q => q.y == btarget.y)))
          else .yield (k none (oAnchor r) (oWindow r))
        | none => .yield (k none (oAnchor r) (oWindow r))
      | none => .yield (k none (oAnchor r) (oWindow r))
    else .yield (k (oBurst r) (oAnchor r) (oWindow r))
  | .pillarAbandon target cells =>
    match Conformance.findPillar (oChoices r) (oSh t target) (cells.map (oSh t)) with
    | some cp =>
      .yield ⟨none, cp :: oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, oHeld r, oLast r,
        oPending r, Conformance.dropPillar (oChoices r) (oSh t target) (cells.map (oSh t)),
        oPrev r, oRem r, oScaf r, oSealing r, oSolid r, oSwitches r, oUnlock r,
        oAnchor r, oWindow r, oDeliv r, oWoken r⟩
    | none =>
      .yield ⟨none, oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, oHeld r, oLast r,
        oPending r, Conformance.dropPillar (oChoices r) (oSh t target) (cells.map (oSh t)),
        oPrev r, oRem r, oScaf r, oSealing r, oSolid r, oSwitches r, oUnlock r,
        oAnchor r, oWindow r, oDeliv r, oWoken r⟩
  | .pillarChoice target name forced cells =>
    let target' := oSh t target
    let cells' := cells.map (oSh t)
    match (oD t).checkPillarChoice (oBuilt r) (oSolid r) (oPending r) (oBegun r)
        target' name cells' false with
    | some reason =>
      let mode := if forced then "forced" else "scored"
      oFail r (.fail [s!"PILLAR CHOICE {mode} {name}@{target.str} OFF-MENU: {reason}"])
    | none =>
      .yield ⟨none, oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, oHeld r, oLast r,
        oPending r, (⟨target', name, forced, cells'⟩, 0) :: oChoices r,
        oPrev r, oRem r, oScaf r, oSealing r, oSolid r, oSwitches r, oUnlock r,
        oAnchor r, oWindow r, oDeliv r, oWoken r⟩
  | .scaffold b f pes pey _ =>
    let c := oSh t b
    if (oW t).schem.contains c then
      oFail r (.fail [s!"scaffold {b.str} placed in a schematic cell"])
    else if !(c.gateCells.all fun q => !(oW t).schem.contains q || (oBuilt r).contains q) then
      oFail r (.fail [s!"scaffold {b.str} violates the addScaffold gate (a schematic " ++
        "cell in its gate box is unbuilt)"])
    else
      match (oChoices r).find? fun choice => Conformance.pillarNext choice == some c with
      | some pair =>
        let choice := pair.1
        let sc := if pair.2 > 0 then ("diag1", [c]) else (choice.shape, choice.cells)
        let stagedDirty :=
          choice.shape == "diag2" && pair.2 == 0 &&
            match choice.cells with
            | lower :: upper :: [] =>
              lower == c &&
                upper.gateCells.any fun q => (oW t).schem.contains q && !(oBuilt r).contains q
            | _ => false
        match (oD t).checkPillarChoice (oBuilt r) (oSolid r) (oPending r) (oBegun r)
            choice.target sc.1 sc.2 (!stagedDirty) with
        | some reason =>
          oFail r (.fail [
            s!"SCAFFOLD {b.str} PASSES THE STAGED JAVA CHOICE PROTOCOL BUT IS OFF THE " ++
              s!"PROVED HISTORICAL PILLAR MENU for {choice.shape}@{choice.target.str}: {reason}"])
        | none =>
          let held : Nat → Bool := fun j =>
            (Conformance.advancePillar (oChoices r) c ++
                Conformance.advanceAllPillars (oAband r) c).any fun active =>
              match (oW t).sliceOf.get? active.1.target with
              | none => false
              | some i => i == j && (Conformance.pillarNext active).isSome
          let u := oSweepScaf t (oBuilt r) held (f - oShift t) (oPending r) ⟨oBorn r, oUnlock r⟩
          -- the burst-open `if` comes BEFORE every write below it in the source, so it holds two
          -- copies of them; `ite c (k a) (k b)` is not the same term as `k (ite c a b)`
          let k : Option (C3 × Bool) → ForInStep OSt := fun burst =>
            .yield ⟨none, Conformance.advanceAllPillars (oAband r) c, oBegun r, u.fst, oBuilt r,
              burst, some (Conformance.MC3 c 0 1 0, oSh t pes, pey - oShift t, none, b.str),
              oLast r, oPending r, Conformance.advancePillar (oChoices r) c,
              oPrev r, oRem r, (oScaf r).insert c, oSealing r, (oSolid r).insert c,
              oSwitches r, u.snd, oAnchor r, oWindow r, oDeliv r, oWoken r⟩
          if (oScaf r).isEmpty then k (some (choice.target, false)) else k (oBurst r)
      | _ =>
        oFail r (.fail [
          s!"scaffold {b.str} is not the next residual cell of any recorded pillar choice"])
  | .place p f pes pey _ => oPlaceBurst t p pes f pey r

/-! ### P2's owed sweep, both polarities

The sweep is two nested always-`yield` folds: over `pending`, and over an admitted
slice's cells. Soundness — everything in the result is an unbuilt cell of an admitted
pending slice — feeds `strandReason_sound`'s `howed`. INCLUSION — every unbuilt cell of
every admitted slice is in the result — is the polarity the `AccessAll` threading
consumes: `owedReady` decides which slices are covered, so its completeness over the
model guard's domain (`owedReady_complete`, in the adjudication section, where its
`not_sealedOn_iff_checker` input lives) makes P3's verdict speak for every unbuilt
block of every domain slice (`owedSweep_covers`). -/

/-- The inner fold only ever grows the accumulator. -/
theorem stepRun_owedCells_acc (built : Std.HashSet C3) :
    ∀ (l : List C3) (owed : List C3) {x : C3}, x ∈ owed →
      x ∈ stepRun (fun q owed =>
        if !built.contains q then .yield (q :: owed) else .yield owed) l owed := by
  intro l
  induction l with
  | nil => intro owed x hx; exact hx
  | cons a tl ih =>
    intro owed x hx
    by_cases hb : built.contains a
    · simpa [stepRun, hb] using ih owed hx
    · simpa [stepRun, hb] using ih (a :: owed) (List.mem_cons_of_mem _ hx)

/-- The inner fold visits every unbuilt cell of its list. -/
theorem stepRun_owedCells_mem (built : Std.HashSet C3) :
    ∀ (l : List C3) (owed : List C3) {q : C3}, q ∈ l → built.contains q = false →
      q ∈ stepRun (fun q owed =>
        if !built.contains q then .yield (q :: owed) else .yield owed) l owed := by
  intro l
  induction l with
  | nil => intro owed q hq _; exact absurd hq List.not_mem_nil
  | cons a tl ih =>
    intro owed q hq hnb
    rcases List.mem_cons.mp hq with rfl | hqt
    · simpa [stepRun, hnb]
        using stepRun_owedCells_acc built tl (q :: owed) List.mem_cons_self
    · by_cases hb : built.contains a
      · simpa [stepRun, hb] using ih owed hqt hnb
      · simpa [stepRun, hb] using ih (a :: owed) hqt hnb

/-- What the inner fold adds: unbuilt cells of its list, and nothing else. -/
theorem stepRun_owedCells_sound (built : Std.HashSet C3) :
    ∀ (l : List C3) (owed : List C3) {x : C3},
      x ∈ stepRun (fun q owed =>
        if !built.contains q then .yield (q :: owed) else .yield owed) l owed →
      x ∈ owed ∨ (x ∈ l ∧ built.contains x = false) := by
  intro l
  induction l with
  | nil => intro owed x hx; exact Or.inl hx
  | cons a tl ih =>
    intro owed x hx
    by_cases hb : built.contains a
    · rcases ih owed (by simpa [stepRun, hb] using hx) with h | ⟨h1, h2⟩
      · exact Or.inl h
      · exact Or.inr ⟨List.mem_cons_of_mem _ h1, h2⟩
    · rcases ih (a :: owed) (by simpa [stepRun, hb] using hx) with h | ⟨h1, h2⟩
      · rcases List.mem_cons.mp h with rfl | h
        · exact Or.inr ⟨List.mem_cons_self, Bool.eq_false_iff.mpr hb⟩
        · exact Or.inl h
      · exact Or.inr ⟨List.mem_cons_of_mem _ h1, h2⟩

/-- The outer fold only ever grows the accumulator. -/
theorem stepRun_owedSweep_acc (ready : Nat → Bool) (cellsOf : Nat → List C3)
    (built : Std.HashSet C3) :
    ∀ (pending : List Nat) (owed : List C3) {x : C3}, x ∈ owed →
      x ∈ stepRun (fun j owed =>
        if ready j then
          .yield (stepRun (fun q owed =>
            if !built.contains q then .yield (q :: owed) else .yield owed)
            (cellsOf j) owed)
        else .yield owed) pending owed := by
  intro pending
  induction pending with
  | nil => intro owed x hx; exact hx
  | cons a tl ih =>
    intro owed x hx
    by_cases hr : ready a
    · simpa [stepRun, hr]
        using ih _ (stepRun_owedCells_acc built (cellsOf a) owed hx)
    · simpa [stepRun, hr] using ih owed hx

/-- **P2's owed sweep, read inclusively.** Every unbuilt cell of every admitted pending
slice is in the sweep's result. -/
theorem stepRun_owedSweep_mem (ready : Nat → Bool) (cellsOf : Nat → List C3)
    (built : Std.HashSet C3) :
    ∀ (pending : List Nat) (owed : List C3) {j : Nat} {q : C3}, j ∈ pending →
      ready j = true → q ∈ cellsOf j → built.contains q = false →
      q ∈ stepRun (fun j owed =>
        if ready j then
          .yield (stepRun (fun q owed =>
            if !built.contains q then .yield (q :: owed) else .yield owed)
            (cellsOf j) owed)
        else .yield owed) pending owed := by
  intro pending
  induction pending with
  | nil => intro owed j q hj _ _ _; exact absurd hj List.not_mem_nil
  | cons a tl ih =>
    intro owed j q hj hr hq hnb
    rcases List.mem_cons.mp hj with rfl | hjt
    · simpa [stepRun, hr]
        using stepRun_owedSweep_acc ready cellsOf built tl _
          (stepRun_owedCells_mem built (cellsOf j) owed hq hnb)
    · by_cases hra : ready a
      · simpa [stepRun, hra] using ih _ hjt hr hq hnb
      · simpa [stepRun, hra] using ih owed hjt hr hq hnb

/-- **P2's owed sweep, read soundly.** Everything in the result is an unbuilt cell of an
admitted pending slice — `strandReason_sound`'s `howed`, once slice membership is sent
to the schematic. -/
theorem stepRun_owedSweep_sound (ready : Nat → Bool) (cellsOf : Nat → List C3)
    (built : Std.HashSet C3) :
    ∀ (pending : List Nat) (owed : List C3) {x : C3},
      x ∈ stepRun (fun j owed =>
        if ready j then
          .yield (stepRun (fun q owed =>
            if !built.contains q then .yield (q :: owed) else .yield owed)
            (cellsOf j) owed)
        else .yield owed) pending owed →
      x ∈ owed ∨ ∃ j ∈ pending, ready j = true ∧ x ∈ cellsOf j ∧
        built.contains x = false := by
  intro pending
  induction pending with
  | nil => intro owed x hx; exact Or.inl hx
  | cons a tl ih =>
    intro owed x hx
    by_cases hr : ready a
    · rcases ih (stepRun (fun q owed =>
          if !built.contains q then .yield (q :: owed) else .yield owed)
          (cellsOf a) owed) (by simpa [stepRun, hr] using hx) with
        h | ⟨j, hj, h1, h2, h3⟩
      · rcases stepRun_owedCells_sound built (cellsOf a) owed h with h' | ⟨h1, h2⟩
        · exact Or.inl h'
        · exact Or.inr ⟨a, List.mem_cons_self, hr, h1, h2⟩
      · exact Or.inr ⟨j, List.mem_cons_of_mem _ hj, h1, h2, h3⟩
    · rcases ih owed (by simpa [stepRun, hr] using hx) with h | ⟨j, hj, h1, h2, h3⟩
      · exact Or.inl h
      · exact Or.inr ⟨j, List.mem_cons_of_mem _ hj, h1, h2, h3⟩

/-- The prologue's second discharge — the delivery-window tests. G members are tested
outright; a W member only if its eligible/frozen pair is released at THIS state; a U
member only if it is genuinely unsealed, gated and unwaiting here. The test window is
the tracked one of the discharge state — post-placement for a scaffold-free serve, the
closing state's for a burst — and the test plane is the RESOLVED
`Conformance.deliveryPlane`: the tracked anchor raised to the held placement's own
movement-verified feet hint. -/
def obodyDeliv (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) :
    ForInStep OSt :=
  match oDeliv r with
  | some (dd, dfeet, dname) =>
    let r' : OSt := ⟨r.fst, oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, oHeld r,
      oLast r, oPending r, oChoices r, oPrev r, oRem r, oScaf r, oSealing r, oSolid r,
      oSwitches r, oUnlock r, oAnchor r, oWindow r, none, oWoken r⟩
    match (oD t).deliveryViolation (oBuilt r) (oBegun r) (oPending r) (oWindow r)
        (Conformance.deliveryPlane (oAnchor r) dfeet) dd with
    | some (jv, fam) =>
      oFail r' (.fail (oStatusLines t (oBuilt r) (oPending r)
        [s!"block {dname} DELIVERY-{fam}: pending slice {jv} " ++
          s!"(lvl {(oW t).lvl[jv]!}) has no delivery arm at the discharge plane " ++
          s!"{Conformance.deliveryPlane (oAnchor r) dfeet} (tracked anchor {oAnchor r}, " ++
          s!"held feet {dfeet})"]))
    | none => oarms t step r'
  | _ => oarms t step r

def obody (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) : ForInStep OSt :=
  if !oRecordsPillar step && (oScaf r).isEmpty then
    match oHeld r with
    | some (gperch, gpes, gpey, gslice, gname) =>
      let pillarHeld : Nat → Bool := fun j =>
        (oChoices r ++ oAband r).any fun active =>
          match (oW t).sliceOf.get? active.1.target with
          | none => false
          | some k => k == j && (Conformance.pillarNext active).isSome
      let owed : List C3 :=
        stepRun (fun j owed =>
          if (oD t).owedReady (oBuilt r) (oPending r) (oBegun r) (oBorn r) pillarHeld j then
            .yield (stepRun (fun q owed =>
              if !(oBuilt r).contains q then .yield (q :: owed) else .yield owed)
              ((oW t).slices[j]!).toList owed)
          else .yield owed) (oPending r) []
      let r' : OSt := ⟨r.fst, oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, none, oLast r,
        oPending r, oChoices r, oPrev r, oRem r, oScaf r, oSealing r, oSolid r, oSwitches r,
        oUnlock r, oAnchor r, oWindow r, oDeliv r, oWoken r⟩
      match Conformance.strandReason (oSolid r) (oSealing r) (oW t).schem
          (minXOf t) (maxXOf t) (minZOf t) (maxZOf t) gperch gpes gpey owed with
      | some ws =>
        match gslice with
        | some i =>
          oFail r' (.fail (oStatusLines t (oBuilt r) (oPending r)
            [s!"block {gname} of slice {i} STRANDS the player: owed block " ++
              s!"{ws.str} is unreachable from the forced perch (no climb, no descending " ++
              "return whose landing covers it)"]))
        | none =>
          oFail r' (.fail [s!"scaffold {gname} STRANDS the player: owed block {ws.str} " ++
            "is unreachable from the forced perch and verified descending reunion"])
      | none => obodyDeliv t step r'
    | _ => obodyDeliv t step r
  else oarms t step r

def otail (t : Conformance.Trace) (r : OSt) : Conformance.Verdict :=
  match r.fst with
  | none =>
    match oHeld r with
    | some (_, _, _, _, gname) =>
      .fail [s!"the no-strand guard for {gname} was never discharged: the burst it belongs " ++
        "to never returned to a scaffold-free state"]
    | _ =>
      if !(oScaf r).isEmpty then
        .fail [s!"the finished plan leaves scaffolding standing at " ++
          s!"{(oScaf r).toList.map (·.str)}"]
      else
        match (stepRun (β := MProd (Option Conformance.Verdict) PUnit) (fun choice _s =>
            if (Conformance.pillarNext choice).isSome then
              .done ⟨some (.fail
                [s!"pillar choice for {choice.1.target.str} was not fully placed: " ++
                  s!"{(choice.1.cells.drop choice.2).map (·.str)}"]), PUnit.unit⟩
            else .yield ⟨none, PUnit.unit⟩) (oChoices r) ⟨none, PUnit.unit⟩).fst with
        | none =>
          if !(oPending r).isEmpty then
            .fail [s!"{(oPending r).length} slices left unplaced"]
          else if (oBegun r).size != (oW t).slices.size then
            .fail [s!"placed {(oBegun r).size} slices but schematic has {(oW t).slices.size}"]
          else .pass ((oSwitches r) > (oW t).slices.size) (oWoken r) (oW t).slices.size
        | some a => a
  | some a => a

def oterr (t : Conformance.Trace) : MProd (Std.HashSet C3) (Std.HashSet C3) :=
  stepRun (fun tc s => .yield ⟨s.fst.insert (oSh t tc), s.snd.insert (oSh t tc)⟩)
    t.terrain.toList ⟨∅, ∅⟩

def oinit (t : Conformance.Trace) : OSt :=
  ⟨none, [], ∅, ∅, ∅, none, none, none, List.range (oW t).slices.size, [], none,
    (Array.range (oW t).slices.size).map (fun i => ((oW t).slices[i]!).size), ∅,
    (oterr t).fst, (oterr t).snd, 0, ∅, t.start.y - oShift t, [], none, 0⟩

def oprologue (t : Conformance.Trace) (v : Conformance.Verdict) : Conformance.Verdict :=
  if t.blocks.isEmpty then
    .skip "empty schematic"
  else
    match Conformance.movementReplay t with
    | some reason => .fail [s!"MOVEMENT: {reason}"]
    | _ =>
      if decide (oTop t ≥ oBot t) then
        .skip s!"terrain (top {oTop t}) not strictly below schematic (bottom {oBot t})"
      else if !(oW t).oneBottom then
        .fail ["INPUT: executable slicer does not find exactly one schematic-gateless slice"]
      else if !(oW t).bottomSupported then
        .fail ["INPUT: the schematic-gateless slice is not on the modeled floor"]
      else v

set_option maxHeartbeats 1000000 in
-- The delivery domains' lets ride the `.place` arm's term, so the initial simp's defeq
-- work grew past the default budget with the rest of the bridge unchanged.
theorem orderReplay_eq (t : Conformance.Trace) (hterr : t.terrain.isEmpty = false) :
    Conformance.replay t =
      oprologue t (otail t (stepRun (obody t) (t.steps.push (.walk t.start)).toList
        (oinit t))) := by
  unfold Conformance.replay
  simp only [hterr, Bool.false_eq_true, if_false, Bool.not_false, Bool.true_and,
    Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_step', id_pure_eq]
  refine congrArg (oprologue t) (congrArg (otail t) (stepRun_congr ?_ _ _))
  intro a b
  cases a
  · rfl
  · rfl
  · rfl
  · rfl
  · rfl
  · rfl
  · rfl

/-- The shape `split` leaves behind at a `match … with | some a => … | _ => …` whose
scrutinee is an `Option`: not `= none`, but "never `some`". -/
theorem option_eq_none_of_forall {α : Type} {o : Option α} (h : ∀ a, o = some a → False) :
    o = none := by
  cases o with
  | none => rfl
  | some a => exact absurd rfl (h a)

/-- **The entry point a consumer wants.** `oprologue` is a small explicit chain, so a
`.pass` verdict forces every one of its branches: the schematic is non-empty, the movement
pass accepted, the SKIP filter did not fire, the two ingestion checks passed, and the loop
itself answered `.pass`. This is where the physics end theorem gets its
`movementReplay t = none` and where the menu theorem will start its induction. -/
theorem orderReplay_pass {t : Conformance.Trace} {b : Bool} {k n : ℕ}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass b k n) :
    Conformance.movementReplay t = none ∧
      otail t (stepRun (obody t) (t.steps.push (.walk t.start)).toList (oinit t))
        = .pass b k n := by
  rw [orderReplay_eq t hterr] at h
  simp only [oprologue] at h
  repeat' split at h
  all_goals first | injection h | exact ⟨option_eq_none_of_forall (by assumption), h⟩

/-! ## The order loop's arm inventory

Every test the loop runs, in the order it runs it. Read with `obody` (the prologue) and
`oarms` (the seven-arm match) beside it; the tests are named by the definition that owns
each one, so "which arm ran this" is a name lookup rather than a scroll.

**Prologue — the held no-strand guard's discharge** (`obody`). Runs before the match, and
only when the step is not pillar bookkeeping AND the scaffold set is empty
(`!oRecordsPillar step && (oScaf r).isEmpty`): the guard is held across a burst and asked
at the burst's closing state. Then, if a guard is held:

* **P1** `oHeld r` is `some (perch, es, ey, slice, name)` — a catch-all match, and the
  guard is cleared on the way through.
* **P2** the owed sweep: `stepRun` over `pending` with `stepRun` over `slices[j]!` inside.
  A pure fold at BOTH levels — the scout expected early returns here; there are none.
* **P3** `strandReason solidLive sealingLive schem … perch es ey owed`. `some ws` ⇒ `.fail`,
  in two spellings by whether the guard came from a placement or from a scaffold.

**`.walk` / `.ret`** — no-ops (`oGo`). The pushed `.walk t.start` sentinel exists only to
give a trace's last placement a P1–P3 instant.

**`.unscaffold c`** — one test, and only at the burst's closing cell. Erases `sh c` from
`solidLive` and `scafLive` and drops every abandoned lock (`abandonedLocks := []`); then, if
that erase emptied `scafLive`, **U1**: the burst being dismantled must have served its
target (`burst` is `some (_, true)`), and `burst` is cleared. Away from a burst's last cell
the arm still runs no test.

**`.pillarAbandon target cells`** — no tests. `findPillar` decides whether the dropped
commitment is remembered as an abandoned lock; `dropPillar` runs on BOTH paths (the source's
`| none => pure ()` is a join point, so the elaborated arm holds two copies of it).

**`.pillarChoice target name forced cells`** — one test: `checkPillarChoice … false` at the
commitment, against the pre-burst world. Menu fact.

**`.scaffold b f pes pey _`** — four tests, in this order:

* **S1** `w.schem.contains (sh b)` — supplies **`hschem`**. `mkWld_schem` renders it and
  `schem_transport` carries it to the raw frame (`obody_scaffold_hschem`).
* **S2** `(sh b).gateCells.all (¬schem ∨ built)` — supplies **`hgate`**.
  `mem_gateCells_iff` renders it, `gate_transport` carries it (`obody_scaffold_hgate`).
* **S3** `pillarChoices.find? (pillarNext · == some (sh b))` — the cell is some live
  column's next residual.
* **S4** `checkPillarChoice … (!stagedDirty)` at the staged shape. Menu fact, and also the
  source of `Step.scaffold`'s `hstand` (`solidLive.contains sh.supp`).

then: if `scafLive` was empty this cell OPENS a burst, and `burst` records the target of the
very column S3 found; `solidLive`/`scafLive` gain the cell, the two pillar lists advance, the
unlock sweep runs (`oSweepScaf`, which unlike `.place`'s carries the extra `!pillarHeld j`
conjunct), and the no-strand guard is held with `gslice = none`.

**`.place p f pes pey _`** — eight tests across six layers:

* **L1** (`oPlaceBurst`) mid-burst, `burst` is `some (target, false)` — not `true`, so the
  act has not already served, and the block is `target`, so it is the block the burst's own
  column was committed for. Outside a burst the layer is the identity and tests nothing.
* **L2** (`oPlaceRest`) `w.sliceOf.get? (sh p)` answers `some i` — supplies **`hb`**, through
  `mkWld_sliceOf_mem` then `mkWld_slices_sub` then `mkWld_schem` (`obody_place_hb`).
* **L3** (`oPlaceLock`) no live column still owes slice `i` — the load-bearing pillar
  prohibition.
* **L4** (`oPlaceServe`) `checkStep built pending last feetY i`, ONLY at
  `¬begun.contains i`. Menu fact — the positional serve check.
* **L5** (`oPlaceLedger`) `gatesOk w built i` — supplies **`hgate`**, through `gatesOk_iff`
  at `TofOf w i` and `gate_transport` (`obody_place_hgate`).
* **L5** (`oPlaceLedger`) `eligible i pending` — menu fact, the peel charge row
  (`eligible_iff_end`).
* **L5** (`oPlaceLedger`) `reserveOk built i pending` — menu fact, the direct-support
  reservation.
* **L6** (`oPlaceCommit`) no tests: the writes, the unlock sweep, the held guard.

L1 is asked FIRST because it is a question about the SHAPE of the act rather than about the
menu: a burst that lays two blocks is neither one scheduler step nor two, and its second
block has no model state to be judged at. `switches`/`prevSlice` is bookkeeping for the
`interleaved` flag and is updated ahead of L3; it is the outermost of the arm's three join
points below L2.

**Tail** (`otail`), five checks in order: an undischarged held guard, scaffolding still
standing, an unfinished pillar column (a `stepRun` over `pillarChoices` with an early
return — state `MProd (Option Verdict) PUnit`), `pending` non-empty, and
`begun.size ≠ slices.size`; then `.pass (switches > slices.size) wokenServes slices.size`.

**Diagnostic sweeps.** Three failure paths (`P3`'s placement spelling, L2, L3's `reserveOk`)
append one `statusLine` per pending slice before returning. They are ordinary folds
(`oStatusLines`) and a soundness-only reflection never reads them — they shape a rejection
message and nothing else.

**Where the menu theorem will start.** `checkStep` (L4), `eligible` and `reserveOk` (L5),
`checkPillarChoice` (S4 and the `.pillarChoice` arm). The charge row already renders
`eligible`; `checkStep`, `enterable`, `preemptOk` and `strandReason` are the unreflected
remainder, and they are all reachable from the same decomposition — which is the argument
for having done it once. -/

/-- **The loop's slot discipline.** Every `.done` an arm emits carries a rejection and
every `.yield` leaves the early-return slot empty — which is what makes "the pass answered
`.pass`" the same statement as "no arm exited". -/
def OSlotOk (s : ForInStep OSt) : Prop :=
  match s with
  | .done r => ∃ d, r.fst = some (Conformance.Verdict.fail d)
  | .yield r => r.fst = none

theorem oFail_slot (r : OSt) (d : List String) : OSlotOk (oFail r (.fail d)) := ⟨d, rfl⟩

theorem oGo_slot (r : OSt) : OSlotOk (oGo r) := rfl

theorem oPlaceCommit_slot (t : Conformance.Trace) (p pes : C3) (f pey : Int) (i switches : Nat)
    (begun : Std.HashSet Nat) (r : OSt) :
    OSlotOk (oPlaceCommit t p pes f pey i switches begun r) := by
  simp only [oPlaceCommit]
  repeat' split
  all_goals first | exact oFail_slot _ _ | rfl

theorem oPlaceLedger_slot (t : Conformance.Trace) (p pes : C3) (f pey : Int) (i switches : Nat)
    (begun : Std.HashSet Nat) (r : OSt) :
    OSlotOk (oPlaceLedger t p pes f pey i switches begun r) := by
  simp only [oPlaceLedger]
  repeat' split
  all_goals first | exact oFail_slot _ _ | apply oPlaceCommit_slot

theorem oPlaceServe_slot (t : Conformance.Trace) (p pes : C3) (f pey : Int) (i switches : Nat)
    (r : OSt) : OSlotOk (oPlaceServe t p pes f pey i switches r) := by
  simp only [oPlaceServe]
  repeat' split
  all_goals first | exact oFail_slot _ _ | apply oPlaceLedger_slot

theorem oPlaceLock_slot (t : Conformance.Trace) (p pes : C3) (f pey : Int) (i switches : Nat)
    (r : OSt) : OSlotOk (oPlaceLock t p pes f pey i switches r) := by
  simp only [oPlaceLock]
  repeat' split
  all_goals first | exact oFail_slot _ _ | apply oPlaceServe_slot

theorem oPlaceRest_slot (t : Conformance.Trace) (p pes : C3) (f pey : Int) (r : OSt) :
    OSlotOk (oPlaceRest t p pes f pey r) := by
  simp only [oPlaceRest]
  repeat' split
  all_goals first | exact oFail_slot _ _ | apply oPlaceLock_slot

theorem oPlaceBurst_slot (t : Conformance.Trace) (p pes : C3) (f pey : Int) (r : OSt) :
    OSlotOk (oPlaceBurst t p pes f pey r) := by
  simp only [oPlaceBurst]
  repeat' split
  all_goals first | exact oFail_slot _ _ | apply oPlaceRest_slot

theorem oarms_slot (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) :
    OSlotOk (oarms t step r) := by
  cases step <;> simp only [oarms] <;> (repeat' split) <;>
    first
      | exact oGo_slot _
      | exact oFail_slot _ _
      | apply oPlaceBurst_slot
      | rfl

theorem obodyDeliv_slot (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) :
    OSlotOk (obodyDeliv t step r) := by
  simp only [obodyDeliv]
  repeat' split
  all_goals first | exact oFail_slot _ _ | apply oarms_slot

theorem obody_slot (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) :
    OSlotOk (obody t step r) := by
  simp only [obody]
  repeat' split
  all_goals first | exact oFail_slot _ _ | apply oarms_slot | apply obodyDeliv_slot

theorem obody_done_fail {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (h : obody t step r = .done r') : ∃ d, r'.fst = some (.fail d) := by
  have hs := obody_slot t step r
  rw [h] at hs
  exact hs

theorem obody_yield_slot {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (h : obody t step r = .yield r') : r'.fst = none := by
  have hs := obody_slot t step r
  rw [h] at hs
  exact hs

theorem otail_of_fail {t : Conformance.Trace} {r : OSt} {d : List String}
    (h : r.fst = some (.fail d)) : otail t r = .fail d := by
  simp only [otail, h]

/-! ## The `sliceOf` registry, and the three `OrderAlong` obligations

`mkWld`'s last loop is the one nothing had needed: a `Std.Range` loop over slice indices
with an `Array` loop inside it, filling the cell → slice map. `forIn_range_id_foldl` (the
`mkData` round's helper) and the usual array recipe turn it into a nested fold, and the
only fact the order pass reads off it is SOUNDNESS — a key answers the index of a slice
that really contains it. That single fact is what carries `.place`'s `hb` and `hgate`,
because `mkWld_slices_sub` sends slice membership to the schematic and `gatesOk_iff` reads
the gate box off the slice. -/

/-- `mkWld`'s slice registry, as the fold that builds it: index by index, cell by cell. -/
def sliceOfFold (S : Array (Array C3)) : Std.HashMap C3 ℕ :=
  (List.range S.size).foldl
    (fun m i => (S[i]!).toList.foldl (fun m q => m.insert q i) m) ∅

theorem mkWld_sliceOf (cells : Array C3) :
    (Conformance.mkWld cells).sliceOf = sliceOfFold (Conformance.mkWld cells).slices := by
  rw [mkWld_slices, mkWld_schem_eq]
  unfold Conformance.mkWld sliceOfFold
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_foldl, Array.foldl_toList]
  exact forIn_range_id_foldl (fun _ _ => rfl)

theorem foldl_insert_sliceOf_sound (S : Array (Array C3)) (j : ℕ) :
    ∀ (l : List C3) (m : Std.HashMap C3 ℕ), (∀ q ∈ l, q ∈ S[j]!) →
      (∀ c i, m.get? c = some i → c ∈ S[i]!) →
      ∀ c i, (l.foldl (fun m q => m.insert q j) m).get? c = some i → c ∈ S[i]! := by
  intro l
  induction l with
  | nil => intro m _ hm c i h; exact hm c i h
  | cons a tl ih =>
    intro m hl hm c i h
    refine ih (m.insert a j) (fun q hq => hl q (List.mem_cons_of_mem _ hq)) ?_ c i h
    intro c' i' h'
    rw [Std.HashMap.get?_insert] at h'
    split at h'
    · have hij : i' = j := by injection h' with h'; exact h'.symm
      have hca : a = c' := by simpa using (by assumption : (a == c') = true)
      subst hij; subst hca
      exact hl _ List.mem_cons_self
    · exact hm c' i' h'

theorem sliceOfFold_sound (S : Array (Array C3)) (c : C3) (i : ℕ)
    (h : (sliceOfFold S).get? c = some i) : c ∈ S[i]! := by
  have key : ∀ (l : List ℕ) (m : Std.HashMap C3 ℕ),
      (∀ c i, m.get? c = some i → c ∈ S[i]!) →
      ∀ c i, (l.foldl (fun m j => (S[j]!).toList.foldl (fun m q => m.insert q j) m) m).get? c
        = some i → c ∈ S[i]! := by
    intro l
    induction l with
    | nil => intro m hm c i h; exact hm c i h
    | cons a tl ih =>
      intro m hm c i h
      refine ih _ ?_ c i h
      exact foldl_insert_sliceOf_sound S a _ m (fun q hq => Array.mem_toList_iff.mp hq) hm
  exact key _ ∅ (fun c i h => by simp at h) c i h

/-- **`hb`'s source, reflected.** A key of the slice registry names a slice that really
contains it — the one soundness fact the order pass's `.place` arm reads off `sliceOf`. -/
theorem mkWld_sliceOf_mem (cells : Array C3) {c : C3} {i : ℕ}
    (h : (Conformance.mkWld cells).sliceOf.get? c = some i) :
    c ∈ (Conformance.mkWld cells).slices[i]! := by
  rw [mkWld_sliceOf] at h
  exact sliceOfFold_sound _ c i h

/-- The registry's index is in range, and it costs nothing beyond the membership above:
`getElem!` off the end of an array answers `default`, which for `Array C3` is `#[]`, and
nothing is a member of that. The counting invariant needs this to write `remCount` at the
index the arm named. -/
theorem mkWld_sliceOf_lt (cells : Array C3) {c : C3} {i : ℕ}
    (h : (Conformance.mkWld cells).sliceOf.get? c = some i) :
    i < (Conformance.mkWld cells).slices.size := by
  by_contra hi
  have hm := mkWld_sliceOf_mem cells h
  rw [show (Conformance.mkWld cells).slices[i]! = (#[] : Array C3) from
    getElem!_neg (Conformance.mkWld cells).slices i hi] at hm
  simp at hm

/-- The inner fold PRESERVES a key it never writes. -/
theorem foldl_insert_sliceOf_preserve (j : ℕ) :
    ∀ (l : List C3) (m : Std.HashMap C3 ℕ) (c : C3), c ∉ l →
      (l.foldl (fun m q => m.insert q j) m).get? c = m.get? c := by
  intro l
  induction l with
  | nil => intro m c _; rfl
  | cons a tl ih =>
    intro m c hc
    rw [List.foldl_cons, ih (m.insert a j) c (fun h => hc (List.mem_cons_of_mem _ h)),
      Std.HashMap.get?_insert]
    split
    · rename_i hbeq
      have hac : a = c := by simpa using hbeq
      exact absurd (by rw [← hac]; exact List.mem_cons_self) hc
    · rfl

/-- The inner fold WRITES its own index at every key it visits. -/
theorem foldl_insert_sliceOf_write (j : ℕ) :
    ∀ (l : List C3) (m : Std.HashMap C3 ℕ) (c : C3), c ∈ l →
      (l.foldl (fun m q => m.insert q j) m).get? c = some j := by
  intro l
  induction l with
  | nil => intro m c hc; exact absurd hc List.not_mem_nil
  | cons a tl ih =>
    intro m c hc
    rw [List.foldl_cons]
    by_cases hct : c ∈ tl
    · exact ih (m.insert a j) c hct
    · have hac : a = c := by
        rcases List.mem_cons.mp hc with h | h
        · exact h.symm
        · exact absurd h hct
      rw [foldl_insert_sliceOf_preserve j tl (m.insert a j) c hct,
        Std.HashMap.get?_insert]
      simp [hac]

/-- **The registry is COMPLETE on disjoint slices**: a cell of `S[j]` answers `some j` —
the counterpart of `sliceOfFold_sound`, and the fact the `javaGatesOk` rendering needs
in the direction the model's wide seal supplies a witness. Disjointness is what makes
the last write the only write. -/
theorem sliceOfFold_complete (S : Array (Array C3))
    (hdisj : ∀ a b : ℕ, a ≠ b → ∀ q ∈ S[a]!, q ∉ S[b]!)
    {c : C3} {j : ℕ} (hj : j < S.size) (hc : c ∈ S[j]!) :
    (sliceOfFold S).get? c = some j := by
  have key : ∀ (l : List ℕ) (m : Std.HashMap C3 ℕ),
      (∀ i ∈ l, i ≠ j → c ∉ S[i]!) →
      (j ∈ l ∨ m.get? c = some j) →
      (l.foldl (fun m i => (S[i]!).toList.foldl (fun m q => m.insert q i) m) m).get? c
        = some j := by
    intro l
    induction l with
    | nil =>
      rintro m _ (h | h)
      · exact absurd h List.not_mem_nil
      · exact h
    | cons a tl ih =>
      intro m hside hjm
      rw [List.foldl_cons]
      rcases hjm with hjl | hm
      · rcases List.mem_cons.mp hjl with rfl | hjt
        · exact ih _ (fun i hi hne => hside i (List.mem_cons_of_mem _ hi) hne)
            (Or.inr (foldl_insert_sliceOf_write j _ _ c (Array.mem_toList_iff.mpr hc)))
        · exact ih _ (fun i hi hne => hside i (List.mem_cons_of_mem _ hi) hne)
            (Or.inl hjt)
      · by_cases haj : a = j
        · subst haj
          exact ih _ (fun i hi hne => hside i (List.mem_cons_of_mem _ hi) hne)
            (Or.inr (foldl_insert_sliceOf_write a _ _ c (Array.mem_toList_iff.mpr hc)))
        · have hpres := foldl_insert_sliceOf_preserve a (S[a]!).toList m c
            (fun hmem => hside a List.mem_cons_self haj (Array.mem_toList_iff.mp hmem))
          exact ih _ (fun i hi hne => hside i (List.mem_cons_of_mem _ hi) hne)
            (Or.inr (hpres.trans hm))
  exact key (List.range S.size) ∅
    (fun i _ hne => hdisj j i (fun h => hne h.symm) c hc)
    (Or.inl (List.mem_range.mpr hj))

/-- `mkWld`'s registry, complete: every cell of every slice is a key answering its own
slice — the slicer's components are disjoint, so the fold's last write is its only one. -/
theorem mkWld_sliceOf_complete (cells : Array C3) {c : C3} {j : ℕ}
    (hj : j < (Conformance.mkWld cells).slices.size)
    (hc : c ∈ (Conformance.mkWld cells).slices[j]!) :
    (Conformance.mkWld cells).sliceOf.get? c = some j := by
  rw [mkWld_sliceOf]
  exact sliceOfFold_complete _ (fun a b hab q hq => mkWld_slices_disj cells hab q hq)
    hj hc

/-! ### Reading the tests off an accepted arm

The layers again: each one contributes the test it owns, and a `.yield` out of the layer
above forces the layer below. Every step is the same two lines — kill the `.done` exits by
`injection`, read the survivor's Boolean by `bool_of_not_not`. -/

theorem oPlaceLedger_gates {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {begun : Std.HashSet ℕ} {r r' : OSt}
    (h : oPlaceLedger t p pes f pey i switches begun r = .yield r') :
    Conformance.gatesOk (oW t) (oBuilt r) i = true := by
  simp only [oPlaceLedger, oFail] at h
  split at h
  · injection h
  · exact bool_of_not_not (by assumption)

theorem oPlaceServe_gates {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {r r' : OSt}
    (h : oPlaceServe t p pes f pey i switches r = .yield r') :
    Conformance.gatesOk (oW t) (oBuilt r) i = true := by
  simp only [oPlaceServe, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceLedger_gates h

theorem oPlaceLock_gates {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {r r' : OSt}
    (h : oPlaceLock t p pes f pey i switches r = .yield r') :
    Conformance.gatesOk (oW t) (oBuilt r) i = true := by
  simp only [oPlaceLock, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceServe_gates h

theorem oPlaceRest_tests {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceRest t p pes f pey r = .yield r') :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧
      Conformance.gatesOk (oW t) (oBuilt r) i = true := by
  simp only [oPlaceRest, oFail] at h
  split at h
  · injection h
  · rename_i i heq
    exact ⟨i, heq, by (repeat' split at h); all_goals exact oPlaceLock_gates h⟩

/-- The burst layer writes only `burst`, so every field the tests below name is defeq across
it and the layer reduces away by `exact`. That is the pattern for all four `oarms_place_*`
readings. -/
theorem oarms_place_tests {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : oarms t (.place p f pes pey cert) r = .yield r') :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧
      Conformance.gatesOk (oW t) (oBuilt r) i = true := by
  simp only [oarms, oPlaceBurst, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oPlaceRest_tests h; exact hh)

theorem oarms_scaffold_tests {t : Conformance.Trace} {b pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : oarms t (.scaffold b f pes pey cert) r = .yield r') :
    (oW t).schem.contains (oSh t b) = false ∧
      ((oSh t b).gateCells.all fun q =>
        !(oW t).schem.contains q || (oBuilt r).contains q) = true := by
  simp only [oarms, oFail] at h
  split at h
  · injection h
  · refine ⟨by simpa using (by assumption : ¬ ((oW t).schem.contains (oSh t b) = true)), ?_⟩
    split at h
    · injection h
    · exact bool_of_not_not (by assumption)

/-! ### The obligations, at the whole loop body

The prologue only clears the held guard, so the arm below it reads the same `built` — which
is why these are the arm lemmas verbatim, with `oBuilt` of the cleared state reducing to
`oBuilt r`. -/

theorem obody_place_tests {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.place p f pes pey cert) r = .yield r') :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧
      Conformance.gatesOk (oW t) (oBuilt r) i = true := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_place_tests h; exact hh)

theorem obody_scaffold_tests {t : Conformance.Trace} {b pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.scaffold b f pes pey cert) r = .yield r') :
    (oW t).schem.contains (oSh t b) = false ∧
      ((oSh t b).gateCells.all fun q =>
        !(oW t).schem.contains q || (oBuilt r).contains q) = true := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_scaffold_tests h; exact hh)

/-! ### The three obligations, in model shape

`hb`, `hschem` and `hgate` — `OrderSide`'s whole content — read off an accepted step at the
order pass's own (shifted) frame. `schem_transport`/`gate_transport` carry each to the raw
frame the movement pass works in; what is NOT here is the index-level synchronization of
the two passes' states, which is a joint induction over two different loops and a job of
its own. -/

/-- **`hb`.** An accepted `.place` names a schematic cell. -/
theorem obody_place_hb {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.place p f pes pey cert) r = .yield r') :
    toPos (oSh t p) ∈ SchemOf (t.blocks.map (oSh t)) := by
  obtain ⟨i, hi, -⟩ := obody_place_tests h
  exact (mkWld_schem _ _).mp (mkWld_slices_sub _ i _ (mkWld_sliceOf_mem _ hi))

/-- **`hgate` for `.place`.** Every schematic cell of the placement's gate box is built. -/
theorem obody_place_hgate {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt} {σ : State}
    (hbuilt : ∀ c : C3, (oBuilt r).contains c = true ↔ toPos c ∈ σ.built)
    (h : obody t (.place p f pes pey cert) r = .yield r') :
    ∀ q ∈ SchemOf (t.blocks.map (oSh t)), gateBox (toPos (oSh t p)) q → q ∈ σ.built := by
  obtain ⟨i, hi, hg⟩ := obody_place_tests h
  have hrow := (gatesOk_iff (w := oW t) (built := oBuilt r) (σ := σ)
    (schematic := SchemOf (t.blocks.map (oSh t))) (i := i) (T := TofOf (oW t) i)
    (fun c => mkWld_schem _ c) hbuilt (fun c => mem_TofOf.symm)).mp hg
  exact hrow _ (mem_TofOf.mpr (mkWld_sliceOf_mem _ hi))

/-- **`hschem`.** An accepted `.scaffold` never lands in the schematic. -/
theorem obody_scaffold_hschem {t : Conformance.Trace} {b pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.scaffold b f pes pey cert) r = .yield r') :
    toPos (oSh t b) ∉ SchemOf (t.blocks.map (oSh t)) := by
  obtain ⟨hs, -⟩ := obody_scaffold_tests h
  intro hmem
  have hyes : (oW t).schem.contains (oSh t b) = true := (mkWld_schem _ _).mpr hmem
  rw [hyes] at hs
  exact absurd hs (by decide)

/-- **`hgate` for `.scaffold`** — the `addScaffold` gate, read cell by cell rather than
slice by slice, since a scaffold cell belongs to no slice. -/
theorem obody_scaffold_hgate {t : Conformance.Trace} {b pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt} {σ : State}
    (hbuilt : ∀ c : C3, (oBuilt r).contains c = true ↔ toPos c ∈ σ.built)
    (h : obody t (.scaffold b f pes pey cert) r = .yield r') :
    ∀ q ∈ SchemOf (t.blocks.map (oSh t)), gateBox (toPos (oSh t b)) q → q ∈ σ.built := by
  obtain ⟨-, hall⟩ := obody_scaffold_tests h
  intro q hq hgb
  have hmem : ofPos q ∈ (oSh t b).gateCells :=
    (mem_gateCells_iff (oSh t b) (ofPos q)).mpr (by simpa using hgb)
  have hx := List.all_eq_true.mp hall _ hmem
  rcases Bool.or_eq_true .. |>.mp hx with hn | hy
  · have hno : (oW t).schem.contains (ofPos q) = false := by
      cases hc : (oW t).schem.contains (ofPos q)
      · rfl
      · rw [hc] at hn; exact absurd hn (by decide)
    have hyes : (oW t).schem.contains (ofPos q) = true :=
      (mkWld_schem _ (ofPos q)).mpr (by simpa using hq)
    rw [hyes] at hno
    exact absurd hno (by decide)
  · simpa using (hbuilt (ofPos q)).mp hy

/-! ## The two-pass synchronization, and the physics end theorem

The movement pass and the order pass are two loops over the same step list — the order
pass's list is the movement pass's plus one sentinel — and until this section nothing
related their states. `OrderAlong` was the last supply `movementReplay_physics` asked for
and could not get: it is a statement about the MOVEMENT state, and its content
(`hb`/`hschem`/`hgate`) is produced by the ORDER pass. This section is the joint induction
that carries one to the other, and the corollary it makes possible.

**The generic step is `along_of_sync`, and it is small.** Given a relation `R` between the
two loops' states, a per-index obligation `hP` read off the order body's `.yield`, and a
preservation `hR` for the two bodies together, an accepting order run gives
`Along P f l s` for the movement loop. The sentinel is handled by stating the order loop's
list as `l ++ sfx`: a `.done` anywhere in `l` would return that `.done`'s payload as the
whole run's answer, which `hdone` rules out, so acceptance of the longer run forces the
shorter prefix to have yielded throughout.

**The invariant is one-directional and the seed is free.** `OSync t b c` says only that
every cell the ORDER pass has built is in the MOVEMENT pass's `sealing`, at non-negative
raw height. Not an iff — and that is the point: the two passes' built sets are NOT equal
(`mSealing` also holds the terrain, `oBuilt` never does), but `gatesOk`'s SOUND direction
(`gatesOk_sound`, `gateCells_sound` — `gatesOk_iff`'s forward half with `hbuilt` weakened
to an implication) only ever reads `built.contains q → q ∈ σ.built`. Because the invariant
is an inclusion out of `oBuilt`, it holds vacuously at `oinit t`, where `oBuilt = ∅`: no
seed hypothesis, no appeal to the SKIP filter's `tmax < smin`.

**Preservation is a two-line arm table.** Only `.place` writes either side — `oBuilt` gains
`oSh t p`, `mSealing` gains `p` — and `oUn t (oSh t p) = p` matches them; every other arm
leaves `oBuilt` alone and can only grow `mSealing` (`mbody_sealing_mono`). The order side's
`.place` write needs the layer chain from round 22 (`oPlaceCommit_built` up through
`obody_built_place`), which is again what makes the arm tractable.

**One ingestion hypothesis is new, and it is small.** `hpos : ∀ p ∈ t.blocks, 0 ≤ p.y` — the
raw schematic sits at non-negative height. It is needed exactly once, for the freshly placed
cell, because `ReplayInv.hseal` reads `σ.built` only at `0 ≤ y`; the cell is known to be
schematic because the arm's `sliceOf` test says so (`obody_place_hb`, then `oSh` injective).

**The frames.** The movement pass is RAW throughout (`minit t` folds `t.terrain` unshifted)
and the order pass is SHIFTED, so the end theorem is stated at the raw schematic
`SchemOf t.blocks` and the order pass's facts cross by `SchemOf_oSh` +
`schem_transport`/`gate_transport`. This CORRECTS the skeleton's `where` clause, which named
the shifted `S := SchemOf (t.blocks.map (sh k))` and the shifted `σ₀`: those cannot be the
frame of a theorem whose hypothesis is `MReplay σ₀ (minit t)`, since `ReplayInv.hfeet` pins
`σ₀.feet = toPos t.start` at the RAW start. Raw is the only self-consistent reading, and the
shift lives entirely inside the transports. -/

theorem along_and {α β : Type} {P Q : α → β → Prop} {g : α → β → ForInStep β} :
    ∀ (l : List α) (s : β), Along P g l s → Along Q g l s →
      Along (fun a b => P a b ∧ Q a b) g l s := by
  intro l
  induction l with
  | nil => intro s _ _; trivial
  | cons a t ih =>
    intro s hp hq
    rw [Along] at hp hq ⊢
    refine ⟨⟨hp.1, hq.1⟩, ?_⟩
    have hp2 := hp.2; have hq2 := hq.2
    cases hg : g a s with
    | done r => trivial
    | yield r => rw [hg] at hp2 hq2; exact ih r hp2 hq2

theorem along_of_sync {α β γ : Type} {f : α → β → ForInStep β} {g : α → γ → ForInStep γ}
    {R : β → γ → Prop} {P : α → β → Prop} {Q : γ → Prop} {sfx : List α}
    (hdone : ∀ a c c', g a c = .done c' → ¬ Q c')
    (hP : ∀ a b c c', R b c → g a c = .yield c' → P a b)
    (hR : ∀ a b b' c c', R b c → f a b = .yield b' → g a c = .yield c' → R b' c') :
    ∀ (l : List α) (b : β) (c : γ), R b c → Q (stepRun g (l ++ sfx) c) → Along P f l b := by
  intro l
  induction l with
  | nil => intro b c _ _; trivial
  | cons a t ih =>
    intro b c hRbc hQ
    simp only [List.cons_append, stepRun] at hQ
    cases hg : g a c with
    | done c' => rw [hg] at hQ; exact absurd hQ (hdone a c c' hg)
    | yield c' =>
      rw [hg] at hQ
      refine ⟨hP a b c c' hRbc hg, ?_⟩
      cases hf : f a b with
      | done b' => trivial
      | yield b' => exact ih b' c' (hR a b b' c c' hRbc hf hg) hQ

/-! ### The movement side's writes: `sealing` only grows, and `.place` puts its block in -/

theorem contains_insert_of_contains {s : Std.HashSet C3} {q : C3} (a : C3)
    (h : s.contains q = true) : (s.insert a).contains q = true := by
  rw [Std.HashSet.contains_insert, h, Bool.or_true]

theorem contains_insert_self (s : Std.HashSet C3) (a : C3) : (s.insert a).contains a = true := by
  rw [Std.HashSet.contains_insert]; simp

theorem mbody_sealing_mono {minX maxX minZ maxZ : Int} {step : Conformance.TStep}
    {r r' : MSt} (h : mbody minX maxX minZ maxZ step r = .yield r') {q : C3}
    (hq : (mSealing r).contains q = true) : (mSealing r').contains q = true := by
  cases step <;> simp only [mbody] at h <;> (repeat' split at h) <;>
    first
      | (injection h with h; subst h;
         first | exact hq | exact contains_insert_of_contains _ hq)
      | simp at h

theorem mbody_place_sealing {minX maxX minZ maxZ : Int} {b : C3} {f : Int} {es : C3} {ey : Int}
    {cert : Conformance.Cert} {r r' : MSt}
    (h : mbody minX maxX minZ maxZ (.place b f es ey cert) r = .yield r') :
    (mSealing r').contains b = true := by
  simp only [mbody] at h
  (repeat' split at h) <;>
    first
      | (injection h with h; subst h; exact contains_insert_self _ _)
      | simp at h

/-! ### The order side's writes: only `.place` touches `built` -/

theorem oPlaceCommit_built {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceCommit t p pes f pey i switches begun r = .yield r') :
    oBuilt r' = (oBuilt r).insert (oSh t p) := by
  simp only [oPlaceCommit, oFail] at h
  repeat' split at h
  all_goals first | (injection h with h; subst h; rfl) | injection h

theorem oPlaceLedger_built {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceLedger t p pes f pey i switches begun r = .yield r') :
    oBuilt r' = (oBuilt r).insert (oSh t p) := by
  simp only [oPlaceLedger, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceCommit_built h

theorem oPlaceServe_built {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceServe t p pes f pey i switches r = .yield r') :
    oBuilt r' = (oBuilt r).insert (oSh t p) := by
  simp only [oPlaceServe, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceLedger_built h

theorem oPlaceLock_built {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceLock t p pes f pey i switches r = .yield r') :
    oBuilt r' = (oBuilt r).insert (oSh t p) := by
  simp only [oPlaceLock, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceServe_built h

theorem oPlaceRest_built {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceRest t p pes f pey r = .yield r') :
    oBuilt r' = (oBuilt r).insert (oSh t p) := by
  simp only [oPlaceRest, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceLock_built h

theorem oarms_built_place {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : oarms t (.place p f pes pey cert) r = .yield r') :
    oBuilt r' = (oBuilt r).insert (oSh t p) := by
  simp only [oarms, oPlaceBurst, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oPlaceRest_built h; exact hh)

theorem oarms_built_other {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hne : ∀ p f pes pey cert, step ≠ .place p f pes pey cert)
    (h : oarms t step r = .yield r') : oBuilt r' = oBuilt r := by
  cases step
  case place p f pes pey cert => exact absurd rfl (hne p f pes pey cert)
  all_goals
    (simp only [oarms, oFail] at h
     repeat' split at h
     all_goals first | (injection h with h; subst h; rfl) | injection h)

theorem obody_built_place {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.place p f pes pey cert) r = .yield r') :
    oBuilt r' = (oBuilt r).insert (oSh t p) := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_built_place h; exact hh)

theorem obody_built_other {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hne : ∀ p f pes pey cert, step ≠ .place p f pes pey cert)
    (h : obody t step r = .yield r') : oBuilt r' = oBuilt r := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_built_other hne h; exact hh)

/-! ### The sync invariant -/

def oUn (t : Conformance.Trace) (q : C3) : C3 := ⟨q.x, q.y + oShift t, q.z⟩

theorem oUn_oSh (t : Conformance.Trace) (p : C3) : oUn t (oSh t p) = p := by
  cases p; simp [oUn, oSh]

theorem SchemOf_oSh (t : Conformance.Trace) :
    SchemOf (t.blocks.map (oSh t)) = (SchemOf t.blocks).image (shiftPos (oShift t)) :=
  SchemOf_map_shift t.blocks (oShift t)

theorem toPos_oSh (t : Conformance.Trace) (p : C3) :
    toPos (oSh t p) = shiftPos (oShift t) (toPos p) := rfl

theorem oSh_inj {t : Conformance.Trace} {a b : C3} (h : oSh t a = oSh t b) : a = b := by
  have := congrArg (oUn t) h
  rwa [oUn_oSh, oUn_oSh] at this

def OSync (t : Conformance.Trace) (b : MSt) (c : OSt) : Prop :=
  ∀ q : C3, (oBuilt c).contains q = true →
    0 ≤ (oUn t q).y ∧ (mSealing b).contains (oUn t q) = true

theorem osync_init (t : Conformance.Trace) (b : MSt) : OSync t b (oinit t) := by
  intro q hq
  simp [oinit, oBuilt] at hq

theorem osync_yield {t : Conformance.Trace} {step : Conformance.TStep}
    {minX maxX minZ maxZ : Int} {b b' : MSt} {c c' : OSt}
    (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y) (hs : OSync t b c)
    (hm : mbody minX maxX minZ maxZ step b = .yield b')
    (ho : obody t step c = .yield c') : OSync t b' c' := by
  cases step
  case place p f pes pey cert =>
    intro q hq
    rw [obody_built_place ho, Std.HashSet.contains_insert] at hq
    rcases Bool.or_eq_true .. |>.mp hq with he | hold
    · have hqp : oSh t p = q := by simpa using he
      subst hqp
      rw [oUn_oSh]
      refine ⟨?_, mbody_place_sealing hm⟩
      have hb := mem_SchemOf.mp (obody_place_hb ho)
      obtain ⟨a, ha, hae⟩ := Array.mem_map.mp hb
      have : a = p := oSh_inj hae
      subst this
      exact hpos a ha
    · exact ⟨(hs q hold).1, mbody_sealing_mono hm (hs q hold).2⟩
  all_goals
    (intro q hq
     rw [obody_built_other (by simp) ho] at hq
     exact ⟨(hs q hq).1, mbody_sealing_mono hm (hs q hq).2⟩)

/-! ### One-directional gate readings -/

theorem gatesOk_sound {w : Wld} {built : Std.HashSet C3} {σ : State} {schematic : Finset Pos}
    {i : Nat} {T : Finset Pos}
    (hschem : ∀ c : C3, w.schem.contains c = true ↔ toPos c ∈ schematic)
    (hbuilt : ∀ c : C3, built.contains c = true → toPos c ∈ σ.built)
    (hslice : ∀ c : C3, c ∈ w.slices[i]! ↔ toPos c ∈ T)
    (h : Conformance.gatesOk w built i = true) :
    ∀ b ∈ T, ∀ q ∈ schematic, gateBox b q → q ∈ σ.built := by
  simp only [Conformance.gatesOk, Array.all_eq_true', List.all_eq_true, Bool.or_eq_true,
    Bool.not_eq_true', Bool.eq_false_iff, ne_eq] at h
  intro b hb q hq hgb
  have hb' : ofPos b ∈ w.slices[i]! := (hslice (ofPos b)).mpr (by simpa using hb)
  have hx := h _ hb' (ofPos q) ((mem_gateCells_iff (ofPos b) (ofPos q)).mpr (by simpa using hgb))
  rcases hx with hn | hy
  · exact absurd ((hschem (ofPos q)).mpr (by simpa using hq)) hn
  · simpa using hbuilt (ofPos q) hy

theorem gateCells_sound {w : Wld} {built : Std.HashSet C3} {σ : State} {schematic : Finset Pos}
    {bb : C3}
    (hschem : ∀ c : C3, w.schem.contains c = true ↔ toPos c ∈ schematic)
    (hbuilt : ∀ c : C3, built.contains c = true → toPos c ∈ σ.built)
    (h : (bb.gateCells.all fun q => !w.schem.contains q || built.contains q) = true) :
    ∀ q ∈ schematic, gateBox (toPos bb) q → q ∈ σ.built := by
  intro q hq hgb
  have hmem : ofPos q ∈ bb.gateCells := (mem_gateCells_iff bb (ofPos q)).mpr (by simpa using hgb)
  have hx := List.all_eq_true.mp h _ hmem
  rcases Bool.or_eq_true .. |>.mp hx with hn | hy
  · have hno : w.schem.contains (ofPos q) = false := by
      cases hc : w.schem.contains (ofPos q)
      · rfl
      · rw [hc] at hn; exact absurd hn (by decide)
    have hyes : w.schem.contains (ofPos q) = true := (hschem (ofPos q)).mpr (by simpa using hq)
    rw [hyes] at hno
    exact absurd hno (by decide)
  · simpa using hbuilt (ofPos q) hy

/-! ### `OrderSide` at the movement state -/

theorem orderSide_of_sync {t : Conformance.Trace} {step : Conformance.TStep}
    {b : MSt} {c c' : OSt} {σ : State}
    (hs : OSync t b c) (hmr : MReplay σ b) (ho : obody t step c = .yield c') :
    OrderSide (SchemOf t.blocks) σ step := by
  have hbuilt : ∀ cc : C3, (oBuilt c).contains cc = true →
      toPos cc ∈ (⟨(σ.built).image (shiftPos (oShift t)), σ.scaf, σ.feet⟩ : State).built := by
    intro cc hcc
    obtain ⟨hy, hsl⟩ := hs cc hcc
    have hin := (hmr.hseal (cc.x, cc.z) (cc.y + oShift t) hy).mp hsl
    refine Finset.mem_image.mpr ⟨_, hin, ?_⟩
    simp [shiftPos, toPos]
  cases step
  case place p f pes pey cert =>
    obtain ⟨i, hi, hg⟩ := obody_place_tests ho
    refine ⟨?_, ?_⟩
    · have hb := obody_place_hb ho
      rw [SchemOf_oSh, toPos_oSh] at hb
      exact mem_image_shift.mp hb
    · have hrow := gatesOk_sound (w := oW t) (built := oBuilt c)
        (σ := (⟨(σ.built).image (shiftPos (oShift t)), σ.scaf, σ.feet⟩ : State))
        (schematic := SchemOf (t.blocks.map (oSh t))) (i := i) (T := TofOf (oW t) i)
        (fun cc => mkWld_schem _ cc) hbuilt (fun cc => mem_TofOf.symm) hg
      have hx := hrow _ (mem_TofOf.mpr (mkWld_sliceOf_mem _ hi))
      rw [SchemOf_oSh, toPos_oSh] at hx
      exact (gate_transport (oShift t)).mp hx
  case scaffold bb f pes pey cert =>
    obtain ⟨hsc, hall⟩ := obody_scaffold_tests ho
    refine ⟨?_, ?_⟩
    · have hb := obody_scaffold_hschem ho
      rw [SchemOf_oSh, toPos_oSh] at hb
      exact (schem_transport (oShift t)).mp hb
    · have hx := gateCells_sound (w := oW t) (built := oBuilt c)
        (σ := (⟨(σ.built).image (shiftPos (oShift t)), σ.scaf, σ.feet⟩ : State))
        (schematic := SchemOf (t.blocks.map (oSh t))) (bb := oSh t bb)
        (fun cc => mkWld_schem _ cc) hbuilt hall
      rw [SchemOf_oSh, toPos_oSh] at hx
      exact (gate_transport (oShift t)).mp hx
  all_goals trivial

/-! ### The two-pass synchronization, and the physics end theorem -/

theorem orderAlong_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y)
    (h : Conformance.replay t = .pass x k n) :
    Along (OrderAlong (SchemOf t.blocks))
      (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) t.steps.toList (minit t) := by
  obtain ⟨hmove, htail⟩ := orderReplay_pass hterr h
  refine along_of_sync (f := mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
    (g := obody t) (R := OSync t) (P := OrderAlong (SchemOf t.blocks))
    (Q := fun cc => ∃ y k m, otail t cc = .pass y k m)
    (sfx := [Conformance.TStep.walk t.start])
    (fun a cc cc' hd => ?_) (fun a bb cc cc' hR hy σ hmr => orderSide_of_sync hR hmr hy)
    (fun a bb bb' cc cc' hR hf hg => osync_yield hpos hR hf hg)
    t.steps.toList (minit t) (oinit t) (osync_init t (minit t)) ?_
  · obtain ⟨d, hd'⟩ := obody_done_fail hd
    rintro ⟨y, k, m, hx⟩
    rw [otail_of_fail hd'] at hx
    exact absurd hx (by simp)
  · rw [← Array.toList_push]
    exact ⟨x, k, n, htail⟩

theorem replay_physics {t : Conformance.Trace} {x : Bool} {k n : Nat} {σ₀ : State}
    (hterr : t.terrain.isEmpty = false) (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y)
    (hI0 : Inv (SchemOf t.blocks) σ₀)
    (h0 : MReplay σ₀ (minit t)) (hs0 : MStand (minit t))
    (h : Conformance.replay t = .pass x k n) :
    ∃ (es : List Event) (σ : State),
      WalkRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) (SchemOf t.blocks)
        (Inv (SchemOf t.blocks)) σ₀ es σ ∧ blocky es ∧ Inv (SchemOf t.blocks) σ ∧
      MReplay σ (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        t.steps.toList (minit t)) :=
  movementReplay_physics hI0 h0 hs0
    (along_and _ _
      (along_noSelfFloor _ _
        (by rw [← movementReplay_eq]; exact (orderReplay_pass hterr h).1))
      (orderAlong_of_pass hterr hpos h))
    (orderReplay_pass hterr h).1

/-! ## The completeness tail: a passing trace builds the whole schematic

`replay_physics` says a passing trace is a legal run; the other half of the charter is that
the run builds EXACTLY the schematic. This section is that argument, from the counting
invariant to the two end theorems.

**The shape of the argument.** `otail` accepts only at `pending = []`, and a slice leaves
`pending` when its `remCount` hits zero. `remCount` counts DOWN once per placed block, so
"count reached zero" is only "every cell built" if no cell is placed twice — and the order
pass never tests that. The MOVEMENT pass does: `.place b` rejects when `solid.contains b`
(`mbody_place_fresh`). So distinctness is a third thing the two passes have to be
synchronized about, and `OSync` already carries exactly what it needs — a cell the order
pass has built is in the movement pass's `sealing`, hence (by `Live.sealSub`, carried as
`MLiveEx`) in its `solid`, which the arm has just refused. That is `oplace_fresh`, and it
is the only place in the file where the two passes' agreement is used in this direction.

**The counting invariant is an INEQUALITY, and that is what makes it cheap.** `OCnt` says
`countP unbuilt (slices[i]!) ≤ remCount[i]!`. At a fresh placement the left side strictly
drops (`countP_lt_of_mem`) and the right side drops by one, so `≤` survives; no `Nodup` on
the slice list is needed, because a duplicate cell would only make the left side drop
faster. `ODone` then converts a zeroed count into "every cell of that slice is built", and
it reads `OCnt` at the SUCCESSOR state — which is why `ofull_yield` proves `OCnt` first and
feeds it in. Neither invariant carries an index bound: off the end of `slices`, `getElem!`
answers `#[]` and both are vacuous, so `oinit`'s `pending = List.range n` seeds `ODone` for
free and `mkWld_sliceOf_lt` is needed only to write `remCount` in bounds.

**The machinery reused.** `sync_final` is `along_of_sync`'s sibling — same joint induction,
but concluding the RELATION at the two final states instead of `Along` along the way — and
`stepRun_append_of_accept` splits the order pass's sentinel off the end so that
`ODone`/`oPending` cross it by `obody_fields_other` (the sentinel is a `.walk`).
`getElem!_set!_self`/`_ne` are the two `Array.set!` facts `remCount` needs, and `OStep`'s
chain (`oPlaceCommit_step` up through `obody_place_step`) is the order pass's
`built`/`remCount`/`pending` write table — the round-22 layers paying off a third time.

**The tail loop's `.done` is read generically, and no definition moved.** `otail`'s
pillar-residual loop is an anonymous lambda, and `otail_pass_pending` has to know that its
`| some a => a` exit cannot be a `.pass`. Rather than transcribe the lambda (strings
included) or name it — which would put `orderReplay_eq`'s seven `rfl`s at risk for no gain —
`stepRun_inv` states the invariant generically and `split`'s own equation hypothesis
supplies the lambda by unification: `refine absurd hkey ?_` fixes `g` before the step
obligation is elaborated, so the lambda is never written down. Any future reading of an
inner loop the source does not name should take this route.

**The target's honest form.** `σ.built = SchemOf t.blocks` is not what comes out in general.
`Inv` does not contain `σ.built ⊆ schematic` (it is `gateSound` and `scafFree` only), and
`MReplay σ₀ (minit t)` forces every raw terrain cell at `0 ≤ y` into `σ₀.built` through
`hseal`. So `replay_physics_complete` concludes the SANDWICH —
`SchemOf t.blocks ⊆ σ.built ⊆ σ₀.built ∪ SchemOf t.blocks` — whose upper half is
`walkRun_built_sub`, a five-line induction over `WalkRun` off the fact that only
`Step.place` and `Step.placeBlock` write `built` and both write into the schematic. The
equality is then `replay_physics_exact`, under `σ₀.built = ∅`, which at the raw frame is
precisely "the trace's terrain sits below `y = 0`". Stating the upper bound rather than
hiding it in the corollary is deliberate: it is a fact about the run, true whatever `σ₀`
holds, and the corollary is one `Finset.Subset.antisymm`. -/

theorem countP_lt_of_mem {α : Type} {p q : α → Bool} :
    ∀ (l : List α), (∀ x ∈ l, p x = true → q x = true) →
      ∀ a ∈ l, q a = true → p a = false → l.countP p < l.countP q := by
  intro l
  induction l with
  | nil => intro _ a ha; exact absurd ha (by simp)
  | cons x tl ih =>
    intro hmono a ha hqa hpa
    have hle : tl.countP p ≤ tl.countP q :=
      List.countP_mono_left (fun y hy hpy => hmono y (List.mem_cons_of_mem _ hy) hpy)
    rw [List.countP_cons, List.countP_cons]
    rcases List.mem_cons.mp ha with rfl | ha'
    · have e1 : (if p a = true then 1 else 0) = 0 := by simp [hpa]
      have e2 : (if q a = true then 1 else 0) = 1 := by simp [hqa]
      rw [e1, e2]; omega
    · have hlt := ih (fun y hy => hmono y (List.mem_cons_of_mem _ hy)) a ha' hqa hpa
      have e3 : (if p x = true then 1 else 0) ≤ (if q x = true then 1 else 0) := by
        by_cases hx : p x = true
        · simp [hx, hmono x List.mem_cons_self hx]
        · simp [hx]
      omega

/-- `countP_lt_of_mem`, sharpened to the exact drop: two predicates that differ at exactly
one cell of a duplicate-free list count exactly one apart. The `Nodup` is what pins the
drop to one — the cell sits at a single position. -/
theorem countP_pred_of_nodup {α : Type} {p q : α → Bool} :
    ∀ (l : List α), l.Nodup → ∀ a ∈ l, q a = true → p a = false →
      (∀ x ∈ l, x ≠ a → p x = q x) → l.countP p = l.countP q - 1 := by
  intro l
  induction l with
  | nil => intro _ a ha; exact absurd ha (by simp)
  | cons x tl ih =>
    intro hnd a ha hqa hpa hagree
    obtain ⟨hxm, hndt⟩ := List.nodup_cons.mp hnd
    rw [List.countP_cons, List.countP_cons]
    rcases List.mem_cons.mp ha with rfl | ha'
    · have hsame : tl.countP p = tl.countP q :=
        List.countP_congr (fun y hy => by
          rw [hagree y (List.mem_cons_of_mem _ hy) (fun h => hxm (h ▸ hy))])
      have e1 : (if p a = true then 1 else 0) = 0 := by simp [hpa]
      have e2 : (if q a = true then 1 else 0) = 1 := by simp [hqa]
      rw [e1, e2, hsame]
      omega
    · have hxa : x ≠ a := fun h => hxm (h ▸ ha')
      have hrec := ih hndt a ha' hqa hpa
        (fun y hy hya => hagree y (List.mem_cons_of_mem _ hy) hya)
      have hone : tl.countP q ≠ 0 := fun h0 => List.countP_eq_zero.mp h0 a ha' hqa
      rw [hagree x List.mem_cons_self hxa]
      omega

theorem stepRun_append_of_accept {α β : Type} {g : α → β → ForInStep β} {Q : β → Prop}
    (hdone : ∀ a c c', g a c = .done c' → ¬ Q c') :
    ∀ (l₁ l₂ : List α) (c : β), Q (stepRun g (l₁ ++ l₂) c) →
      stepRun g (l₁ ++ l₂) c = stepRun g l₂ (stepRun g l₁ c) := by
  intro l₁
  induction l₁ with
  | nil => intro l₂ c _; rfl
  | cons a t ih =>
    intro l₂ c hQ
    simp only [List.cons_append, stepRun] at hQ ⊢
    cases hg : g a c with
    | done c' => rw [hg] at hQ; exact absurd hQ (hdone a c c' hg)
    | yield c' => rw [hg] at hQ; exact ih l₂ c' hQ

theorem sync_final {α β γ : Type} {f : α → β → ForInStep β} {g : α → γ → ForInStep γ}
    {R : β → γ → Prop} {Qm : β → Prop} {Q : γ → Prop} {sfx : List α}
    (hdm : ∀ a b b', f a b = .done b' → ¬ Qm b')
    (hdo : ∀ a c c', g a c = .done c' → ¬ Q c')
    (hR : ∀ a b b' c c', R b c → f a b = .yield b' → g a c = .yield c' → R b' c') :
    ∀ (l : List α) (b : β) (c : γ), R b c → Qm (stepRun f l b) →
      Q (stepRun g (l ++ sfx) c) → R (stepRun f l b) (stepRun g l c) := by
  intro l
  induction l with
  | nil => intro b c hR0 _ _; exact hR0
  | cons a t ih =>
    intro b c hR0 hQm hQ
    simp only [List.cons_append, stepRun] at hQm hQ ⊢
    cases hf : f a b with
    | done b' => rw [hf] at hQm; exact absurd hQm (hdm a b b' hf)
    | yield b' =>
      cases hg : g a c with
      | done c' => rw [hg] at hQ; exact absurd hQ (hdo a c c' hg)
      | yield c' =>
        rw [hf] at hQm; rw [hg] at hQ
        exact ih b' c' (hR a b b' c c' hR0 hf hg) hQm hQ

/-- **A `stepRun` invariant, stated so the step function never has to be written down.**
`ForInStep.value` collapses the two exits into one obligation, which is what lets the
hypothesis be a plain `P s → P (g a s).value`; and because `g` is implicit and recovered by
unification against the goal, this closes facts about loops whose body the source leaves
anonymous. `otail`'s pillar-residual loop is the case in hand. -/
theorem stepRun_inv {α β : Type} {g : α → β → ForInStep β} {P : β → Prop}
    (hg : ∀ a s, P s → P (g a s).value) :
    ∀ (l : List α) (s : β), P s → P (stepRun g l s) := by
  intro l
  induction l with
  | nil => intro s hs; exact hs
  | cons a tl ih =>
    intro s hs
    have hstep := hg a s hs
    simp only [stepRun]
    cases hga : g a s with
    | done s' => rw [hga] at hstep; exact hstep
    | yield s' => rw [hga] at hstep; exact ih s' hstep

/-! ### The movement pass's freshness test, and the live-world correspondence carried -/

theorem mbody_place_fresh {minX maxX minZ maxZ : Int} {b : C3} {f : Int} {es : C3} {ey : Int}
    {cert : Conformance.Cert} {r r' : MSt}
    (h : mbody minX maxX minZ maxZ (.place b f es ey cert) r = .yield r') :
    (mSolid r).contains b = false := by
  simp only [mbody] at h
  (repeat' split at h) <;>
    first
      | exact bool_of_not (by assumption)
      | injection h

def MLiveEx (b : MSt) : Prop := ∃ σ : State, MReplay σ b

theorem mliveEx_yield {minX maxX minZ maxZ : Int} {step : Conformance.TStep} {b b' : MSt}
    (hx : MLiveEx b) (h : mbody minX maxX minZ maxZ step b = .yield b') : MLiveEx b' :=
  let ⟨σ, hσ⟩ := hx; ⟨mstep σ step, replayInv_yield hσ h⟩

/-! ### `Array.set!` at `getElem!` -/

theorem getElem!_set!_self {α : Type} [Inhabited α] (a : Array α) (i : ℕ) (v : α)
    (h : i < a.size) : (a.set! i v)[i]! = v := by
  simp [Array.set!, h]

theorem getElem!_set!_ne {α : Type} [Inhabited α] (a : Array α) (i j : ℕ) (v : α)
    (hne : j ≠ i) : (a.set! i v)[j]! = a[j]! := by
  by_cases hj : j < a.size
  · have hj' : j < (a.set! i v).size := by simp [Array.set!, hj]
    rw [getElem!_pos (a.set! i v) j hj', getElem!_pos a j hj]
    exact Array.getElem_setIfInBounds_ne hj (Ne.symm hne)
  · have hj' : ¬ j < (a.set! i v).size := by simp [Array.set!]; omega
    rw [getElem!_neg (a.set! i v) j hj', getElem!_neg a j hj]

/-! ### The order pass's `remCount`/`pending` writes -/

abbrev OStep (t : Conformance.Trace) (p : C3) (i : Nat) (r r' : OSt) : Prop :=
  oBuilt r' = (oBuilt r).insert (oSh t p) ∧
    oRem r' = (oRem r).set! i ((oRem r)[i]! - 1) ∧
    (((oRem r')[i]! = 0 ∧ oPending r' = (oPending r).filter (fun x => x != i)) ∨
      ((oRem r')[i]! ≠ 0 ∧ oPending r' = oPending r))

theorem oPlaceCommit_step {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceCommit t p pes f pey i switches begun r = .yield r') : OStep t p i r r' := by
  simp only [oPlaceCommit, oFail] at h
  -- the braid routing wraps the write tail in three (scaf-empty × braidOk) copies; the
  -- write facts are identical in each, so the leaves discriminate by `rfl` alone (the
  -- delivery domains' `begunPre` ite adds a fourth split axis, position-shifting the
  -- completion hypothesis — recovered by `simp_all` instead of a positional rename)
  repeat' split at h
  all_goals first
    | (injection h; done)
    | (injection h with h
       subst h
       first
        | (refine ⟨rfl, rfl, Or.inr
             ⟨show ((oRem r).set! i ((oRem r)[i]! - 1))[i]! ≠ 0 from ?_, rfl⟩⟩
           intro hz
           simp_all only [beq_iff_eq, Array.set!])
        | (refine ⟨rfl, rfl, Or.inl
             ⟨show ((oRem r).set! i ((oRem r)[i]! - 1))[i]! = 0 from ?_, rfl⟩⟩
           simp_all only [beq_iff_eq, Array.set!]))

theorem oPlaceLedger_step {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceLedger t p pes f pey i switches begun r = .yield r') : OStep t p i r r' := by
  simp only [oPlaceLedger, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceCommit_step h

theorem oPlaceServe_step {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceServe t p pes f pey i switches r = .yield r') : OStep t p i r r' := by
  simp only [oPlaceServe, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceLedger_step h

theorem oPlaceLock_step {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceLock t p pes f pey i switches r = .yield r') : OStep t p i r r' := by
  simp only [oPlaceLock, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceServe_step h

theorem oPlaceRest_step {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceRest t p pes f pey r = .yield r') :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧ OStep t p i r r' := by
  simp only [oPlaceRest, oFail] at h
  split at h
  · injection h
  · rename_i i heq
    refine ⟨i, heq, ?_⟩
    repeat' split at h
    all_goals exact oPlaceLock_step h

theorem oarms_place_step {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : oarms t (.place p f pes pey cert) r = .yield r') :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧ OStep t p i r r' := by
  simp only [oarms, oPlaceBurst, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oPlaceRest_step h; exact hh)

theorem obody_place_step {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.place p f pes pey cert) r = .yield r') :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧ OStep t p i r r' := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_place_step h; exact hh)

theorem oarms_fields_other {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hne : ∀ p f pes pey cert, step ≠ .place p f pes pey cert)
    (h : oarms t step r = .yield r') :
    oBuilt r' = oBuilt r ∧ oRem r' = oRem r ∧ oPending r' = oPending r := by
  cases step
  case place p f pes pey cert => exact absurd rfl (hne p f pes pey cert)
  all_goals
    (simp only [oarms, oFail] at h
     repeat' split at h
     all_goals first | (injection h with h; subst h; exact ⟨rfl, rfl, rfl⟩) | injection h)

theorem obody_fields_other {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hne : ∀ p f pes pey cert, step ≠ .place p f pes pey cert)
    (h : obody t step r = .yield r') :
    oBuilt r' = oBuilt r ∧ oRem r' = oRem r ∧ oPending r' = oPending r := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_fields_other hne h; exact hh)

/-! ### What acceptance says about `pending`

The tail's five sequential checks, read for the one fact the completeness argument needs.
Four of the five answer `.fail` outright and die by `injection`; the fifth is the
pillar-residual loop, whose `| some a => a` exit is a verdict the loop itself produced, and
that loop's only `.done` carries a `.fail`. `stepRun_inv` at
`P s := ∀ y k m, s.fst ≠ some (.pass y k m)` is that reading, with the loop's anonymous body
supplied by `split`'s own equation hypothesis rather than transcribed.

`r.fst = none` is a hypothesis rather than a conclusion because `otail` returns an early
return verbatim: a state carrying `some v` answers `v`, and nothing in `otail` constrains
what `v` is. Callers get it from `obody_yield_slot`. -/

theorem otail_pass_pending {t : Conformance.Trace} {r : OSt} {y : Bool} {mk m : ℕ}
    (hr : r.fst = none) (h : otail t r = .pass y mk m) : oPending r = [] := by
  simp only [otail, hr] at h
  repeat' split at h
  · injection h
  · injection h
  · injection h
  · injection h
  · rename_i hpe _
    simpa using hpe
  · rename_i a hkey
    subst h
    refine absurd hkey ?_
    refine stepRun_inv (P := fun s : MProd (Option Conformance.Verdict) PUnit =>
      ∀ yy kk mm, s.fst ≠ some (.pass yy kk mm)) ?_ _ _ ?_ y mk m
    · intro aa s _
      split <;> (intro yy kk mm; simp)
    · intro yy kk mm; simp

/-! ### The joint invariant

`OFull` is `OSync` plus the three counting facts plus `MLiveEx`, and it is one relation
rather than four because the `.place` arm needs all of them at once: distinctness comes from
the movement side (`MLiveEx` + `OSync`), the count drops on the order side, and the
completion test reads the count. `ORemSz` exists only so that `Array.set!` writes in bounds;
`OCnt` and `ODone` are stated for every index, out-of-range ones being vacuous. -/

/-- `remCount`'s array is the slice family's length — the one size fact `Array.set!` needs. -/
def ORemSz (t : Conformance.Trace) (r : OSt) : Prop := (oRem r).size = (oW t).slices.size

/-- **The counting invariant.** Never an equality: a duplicate cell in a slice's list would
break equality and is harmless to `≤`, and no `Nodup` is proved anywhere. -/
def OCnt (t : Conformance.Trace) (r : OSt) : Prop :=
  ∀ i : ℕ, ((oW t).slices[i]! : Array C3).toList.countP (fun c => !(oBuilt r).contains c)
    ≤ ((oRem r)[i]! : ℕ)

/-- **What leaving `pending` means.** A slice off the pending list is fully built, and stays
so because `built` only grows and `pending` only shrinks. -/
def ODone (t : Conformance.Trace) (r : OSt) : Prop :=
  ∀ i : ℕ, i ∉ oPending r → ∀ c ∈ ((oW t).slices[i]! : Array C3), (oBuilt r).contains c = true

/-- The relation `sync_final` is run at. -/
def OFull (t : Conformance.Trace) (b : MSt) (c : OSt) : Prop :=
  MLiveEx b ∧ OSync t b c ∧ ORemSz t c ∧ OCnt t c ∧ ODone t c

theorem oremSz_init (t : Conformance.Trace) : ORemSz t (oinit t) := by
  change (oRem (oinit t)).size = (oW t).slices.size
  simp [oinit, oRem]

theorem ocnt_init (t : Conformance.Trace) : OCnt t (oinit t) := by
  intro i
  by_cases hi : i < (oW t).slices.size
  · have hr : (oRem (oinit t))[i]! = ((oW t).slices[i]!).size := by
      simp only [oinit, oRem]
      rw [getElem!_pos _ i (by simpa using hi), Array.getElem_map, Array.getElem_range]
    rw [hr, ← Array.length_toList]
    exact List.countP_le_length
  · rw [show (oW t).slices[i]! = (#[] : Array C3) from getElem!_neg (oW t).slices i hi]
    simp

theorem odone_init (t : Conformance.Trace) : ODone t (oinit t) := by
  intro i hi c hc
  have hlt : ¬ i < (oW t).slices.size := by
    intro hlt
    exact hi (by simp only [oinit, oPending]; exact List.mem_range.mpr hlt)
  rw [show (oW t).slices[i]! = (#[] : Array C3) from getElem!_neg (oW t).slices i hlt] at hc
  simp at hc

theorem ofull_init (t : Conformance.Trace) {b : MSt} (hb : MLiveEx b) : OFull t b (oinit t) :=
  ⟨hb, osync_init t b, oremSz_init t, ocnt_init t, odone_init t⟩

/-- **Distinctness, and the one direction the two passes need it in.** The order pass never
tests that a cell is placed only once; the movement pass's `.place` arm refuses a cell
already in `solid`. `OSync` sends the order pass's `built` into the movement pass's
`sealing` and `Live.sealSub` sends that into `solid`, so an already-built cell would be
exactly what the arm just rejected. -/
theorem oplace_fresh {t : Conformance.Trace} {minX maxX minZ maxZ : Int}
    {p pes : C3} {f pey : Int} {cert : Conformance.Cert} {b b' : MSt} {c : OSt}
    (hlive : MLiveEx b) (hsync : OSync t b c)
    (hm : mbody minX maxX minZ maxZ (.place p f pes pey cert) b = .yield b') :
    (oBuilt c).contains (oSh t p) = false := by
  cases hx : (oBuilt c).contains (oSh t p)
  · rfl
  · exfalso
    obtain ⟨σ, hσ⟩ := hlive
    have hseal := (hsync _ hx).2
    rw [oUn_oSh] at hseal
    have hsol := hσ.live.sealSub _ hseal
    rw [mbody_place_fresh hm] at hsol
    exact absurd hsol (by decide)

/-- **Preservation.** `.place` is the only arm that writes either side, and it is the only
one that has to work: the count at the placed slice strictly drops on the left and by one on
the right, the count at every other slice can only improve, and a slice that leaves
`pending` does so with its successor count at zero — which is `OCnt` at the SUCCESSOR, so
that is proved first and fed to `ODone`. Every other arm is `obody_fields_other` plus
`mbody_sealing_mono`, one line for all six. -/
theorem ofull_yield {t : Conformance.Trace} {step : Conformance.TStep}
    {minX maxX minZ maxZ : Int} {b b' : MSt} {c c' : OSt}
    (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y) (hfull : OFull t b c)
    (hm : mbody minX maxX minZ maxZ step b = .yield b')
    (ho : obody t step c = .yield c') : OFull t b' c' := by
  obtain ⟨hlive, hsync, hsz, hcnt, hdone⟩ := hfull
  replace hsz : (oRem c).size = (oW t).slices.size := hsz
  refine ⟨mliveEx_yield hlive hm, osync_yield hpos hsync hm ho, ?_⟩
  cases step
  case place p f pes pey cert =>
    obtain ⟨i, hi, hbuilt, hrem, hpend⟩ := obody_place_step ho
    have hfresh := oplace_fresh hlive hsync hm
    have hmem : oSh t p ∈ (oW t).slices[i]! := mkWld_sliceOf_mem _ hi
    have hisz : i < (oRem c).size := by rw [hsz]; exact mkWld_sliceOf_lt _ hi
    have hsz' : ORemSz t c' := by
      change (oRem c').size = (oW t).slices.size
      rw [hrem]; simpa [Array.set!] using hsz
    have hmono : ∀ x : C3, (!(oBuilt c').contains x) = true →
        (!(oBuilt c).contains x) = true := by
      intro x hx
      rw [hbuilt, Std.HashSet.contains_insert] at hx
      simp only [Bool.not_eq_true', Bool.or_eq_false_iff] at hx
      simp [hx.2]
    have hcnt' : OCnt t c' := by
      intro j
      by_cases hj : j = i
      · rw [hj, hrem, getElem!_set!_self (oRem c) i ((oRem c)[i]! - 1) hisz]
        have hlt := countP_lt_of_mem (p := fun x => !(oBuilt c').contains x)
          (q := fun x => !(oBuilt c).contains x) (((oW t).slices[i]! : Array C3).toList)
          (fun x _ hx => hmono x hx) (oSh t p) (Array.mem_toList_iff.mpr hmem)
          (by simp [hfresh]) (by rw [hbuilt]; simp)
        have hle := hcnt i
        omega
      · rw [hrem, getElem!_set!_ne (oRem c) i j ((oRem c)[i]! - 1) hj]
        exact le_trans (List.countP_mono_left (fun x _ hx => hmono x hx)) (hcnt j)
    refine ⟨hsz', hcnt', ?_⟩
    intro j hj cc hcc
    rcases hpend with ⟨hz, hfil⟩ | ⟨-, heq⟩
    · by_cases hji : j = i
      · rw [hji] at hcc
        have h0 := hcnt' i
        rw [hz] at h0
        have hzero := List.countP_eq_zero.mp (Nat.le_zero.mp h0) cc
          (Array.mem_toList_iff.mpr hcc)
        simpa using hzero
      · rw [hfil] at hj
        have hjp : j ∉ oPending c := fun hin =>
          hj (List.mem_filter.mpr ⟨hin, by simpa using hji⟩)
        rw [hbuilt]
        exact contains_insert_of_contains _ (hdone j hjp cc hcc)
    · rw [heq] at hj
      rw [hbuilt]
      exact contains_insert_of_contains _ (hdone j hj cc hcc)
  all_goals
    (obtain ⟨hbuilt, hrem, hpend⟩ := obody_fields_other (by simp) ho
     exact ⟨by change (oRem c').size = (oW t).slices.size; rw [hrem]; exact hsz,
       fun j => by rw [hbuilt, hrem]; exact hcnt j,
       fun j hj cc hcc => by rw [hbuilt]; exact hdone j (hpend ▸ hj) cc hcc⟩)

/-! ### Count exactness: `remCount` IS the unbuilt count

`OCnt`'s inequality is all `ODone` needs, and `ofull_yield` is left exactly as it is. The
`post` field's continuation arm needs strictly more: at `rem[i]! ≠ 0` a cell of slice `i`
must still be UNBUILT, and only equality names one. `mkWld_slices_nodup` supplies the
missing distinctness — a slice's array holds no cell twice — so the exact count threads
alongside `OFull` as its own relation: at a `.place` the served slice's count drops by
exactly one (the placed cell is the slice's, fresh by `oplace_fresh`, at a single
position by `Nodup`, and the predicate moves at it alone — `countP_pred_of_nodup`),
every other slice's count is untouched (`mkWld_slices_disj` keeps the placed cell out),
and every other arm writes neither side. -/

def OCntE (t : Conformance.Trace) (r : OSt) : Prop :=
  ∀ i : ℕ, ((oW t).slices[i]! : Array C3).toList.countP (fun c => !(oBuilt r).contains c)
    = ((oRem r)[i]! : ℕ)

theorem ocntE_init (t : Conformance.Trace) : OCntE t (oinit t) := by
  intro i
  by_cases hi : i < (oW t).slices.size
  · have hr : (oRem (oinit t))[i]! = ((oW t).slices[i]!).size := by
      simp only [oinit, oRem]
      rw [getElem!_pos _ i (by simpa using hi), Array.getElem_map, Array.getElem_range]
    rw [hr, ← Array.length_toList]
    refine List.countP_eq_length.mpr (fun q _ => ?_)
    simp [oinit, oBuilt]
  · have hsz : (oRem (oinit t)).size = (oW t).slices.size := oremSz_init t
    rw [show (oW t).slices[i]! = (#[] : Array C3) from getElem!_neg (oW t).slices i hi,
      show (oRem (oinit t))[i]! = (0 : ℕ) from getElem!_neg (oRem (oinit t)) i
        (by rw [hsz]; exact hi)]
    simp

/-- **Preservation** — `ofull_yield`'s counting case with `≤` sharpened to `=`: freshness
off the movement pass, single occurrence off the slicer, the moved-at-one-cell arithmetic
off `countP_pred_of_nodup`, and the other slices' counts verbatim because the placed cell
is not theirs. -/
theorem ocntE_yield {t : Conformance.Trace} {step : Conformance.TStep}
    {minX maxX minZ maxZ : Int} {b b' : MSt} {c c' : OSt}
    (hfull : OFull t b c) (hE : OCntE t c)
    (hm : mbody minX maxX minZ maxZ step b = .yield b')
    (ho : obody t step c = .yield c') : OCntE t c' := by
  obtain ⟨hlive, hsync, hsz, -, -⟩ := hfull
  replace hsz : (oRem c).size = (oW t).slices.size := hsz
  cases step
  case place p f pes pey cert =>
    obtain ⟨i, hi, hbuilt, hrem, -⟩ := obody_place_step ho
    have hfresh := oplace_fresh hlive hsync hm
    have hmem : oSh t p ∈ (oW t).slices[i]! := mkWld_sliceOf_mem _ hi
    have hisz : i < (oRem c).size := by rw [hsz]; exact mkWld_sliceOf_lt _ hi
    have hpred : ∀ x : C3, x ≠ oSh t p →
        (!(oBuilt c').contains x) = (!(oBuilt c).contains x) := by
      intro x hxne
      have hcx : (oSh t p == x) = false := by
        cases hbeq : (oSh t p == x) with
        | false => rfl
        | true => exact absurd (beq_iff_eq.mp hbeq) (Ne.symm hxne)
      rw [hbuilt]
      simp only [Std.HashSet.contains_insert, hcx, Bool.false_or]
    intro j
    by_cases hj : j = i
    · rw [hj, hrem, getElem!_set!_self (oRem c) i ((oRem c)[i]! - 1) hisz, ← hE i]
      exact countP_pred_of_nodup _ (mkWld_slices_nodup _ i) (oSh t p)
        (Array.mem_toList_iff.mpr hmem) (by simp [hfresh]) (by rw [hbuilt]; simp)
        (fun x _ hx => hpred x hx)
    · rw [hrem, getElem!_set!_ne (oRem c) i j ((oRem c)[i]! - 1) hj, ← hE j]
      refine List.countP_congr (fun x hx => ?_)
      have hxne : x ≠ oSh t p := fun hx' =>
        mkWld_slices_disj _ (fun hij : i = j => hj hij.symm) _ hmem
          (hx' ▸ Array.mem_toList_iff.mp hx)
      simp only [hpred x hxne]
  all_goals
    (obtain ⟨hbuilt, hrem, -⟩ := obody_fields_other (by simp) ho
     intro j
     rw [hbuilt, hrem]
     exact hE j)

/-! ### The two loops at their ends, and the sentinel

`ofull_final` is `sync_final` run at `OFull`, and it lands at `t.steps.toList` on BOTH sides
— the movement pass's own final state, and the order pass's state one step short of the
sentinel. `opending_final` walks the remaining `.walk` by hand, because that is where the
`.done` branch has to be killed (`obody_done_fail` makes it a `.fail`, and the trace passed)
and where `obody_yield_slot` supplies `otail_pass_pending`'s `r.fst = none`. -/

theorem ofull_final {t : Conformance.Trace} {x : Bool} {k n : ℕ} {σ₀ : State}
    (hterr : t.terrain.isEmpty = false) (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y)
    (h0 : MReplay σ₀ (minit t)) (h : Conformance.replay t = .pass x k n) :
    OFull t
      (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) t.steps.toList (minit t))
      (stepRun (obody t) t.steps.toList (oinit t)) := by
  obtain ⟨hmove, htail⟩ := orderReplay_pass hterr h
  refine sync_final (f := mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) (g := obody t)
    (R := OFull t) (Qm := fun r => mtail r = none)
    (Q := fun r => ∃ y k m, otail t r = .pass y k m)
    (sfx := [Conformance.TStep.walk t.start])
    (fun a bb bb' hd => ?_) (fun a cc cc' hd => ?_)
    (fun a bb bb' cc cc' hR hf hg => ofull_yield hpos hR hf hg)
    t.steps.toList (minit t) (oinit t) (ofull_init t ⟨σ₀, h0⟩) ?_ ?_
  · obtain ⟨m, hm⟩ := mbody_done_msg hd
    simp [mtail, hm]
  · obtain ⟨d, hd'⟩ := obody_done_fail hd
    rintro ⟨y, k, m, hx⟩
    rw [otail_of_fail hd'] at hx
    exact absurd hx (by simp)
  · rw [← movementReplay_eq]
    exact hmove
  · rw [← Array.toList_push]
    exact ⟨x, k, n, htail⟩

theorem opending_final {t : Conformance.Trace} {x : Bool} {k n : ℕ}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    oPending (stepRun (obody t) t.steps.toList (oinit t)) = [] := by
  obtain ⟨-, htail⟩ := orderReplay_pass hterr h
  rw [Array.toList_push] at htail
  have hsplit := stepRun_append_of_accept
    (g := obody t) (Q := fun r => ∃ y k m, otail t r = .pass y k m)
    (fun a cc cc' hd => by
      obtain ⟨d, hd'⟩ := obody_done_fail hd
      rintro ⟨y, k, m, hx⟩
      rw [otail_of_fail hd'] at hx
      exact absurd hx (by simp))
    t.steps.toList [Conformance.TStep.walk t.start] (oinit t) ⟨x, k, n, htail⟩
  rw [hsplit] at htail
  simp only [stepRun] at htail
  cases hw : obody t (Conformance.TStep.walk t.start)
      (stepRun (obody t) t.steps.toList (oinit t)) with
  | done cc =>
    rw [hw] at htail
    obtain ⟨d, hd'⟩ := obody_done_fail hw
    rw [otail_of_fail hd'] at htail
    exact absurd htail (by simp)
  | yield cc =>
    rw [hw] at htail
    exact (obody_fields_other (by simp) hw).2.2 ▸
      otail_pass_pending (obody_yield_slot hw) htail

/-! ### The two end theorems

`schemOf_sub_built` is the completeness half proper: `pending = []` plus `ODone` says every
slice is fully built, `mkWld_slices_covered` says every schematic cell is in some slice, and
`OSync` plus `ReplayInv.hseal` carries the checker's `built` into the model's. The shift
cancels on the way — `oUn_oSh` — so nothing here needs a transport.

`walkRun_built_sub` is the other half and it belongs to the MODEL, not to the checker: of
`Step`'s six constructors only `place` and `placeBlock` touch `built`, and both write into
the schematic. That is the whole proof, and it is why the sandwich costs five lines rather
than a second joint induction. -/

theorem walkRun_built_sub {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {I : State → Prop}
    {σ σ' : State} {es : List Event} (h : WalkRun Ext schematic I σ es σ') :
    σ'.built ⊆ σ.built ∪ schematic := by
  induction h with
  | nil => exact Finset.subset_union_left
  | @cons σ σa σb e es hI hstep hj hrest ih =>
    refine ih.trans (Finset.union_subset ?_ Finset.subset_union_right)
    cases hstep with
    | place hS hb hlevel hair hstance hstand hhead hgate =>
      exact Finset.union_subset Finset.subset_union_left (hS.trans Finset.subset_union_right)
    | placeBlock hb hair hstance hstand hhead hgate =>
      exact Finset.insert_subset (Finset.mem_union_right _ hb) Finset.subset_union_left
    | _ => exact Finset.subset_union_left

theorem schemOf_sub_built {t : Conformance.Trace} {x : Bool} {k n : ℕ} {σ₀ σ : State}
    (hterr : t.terrain.isEmpty = false) (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y)
    (h0 : MReplay σ₀ (minit t))
    (hmr : MReplay σ (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
      t.steps.toList (minit t)))
    (h : Conformance.replay t = .pass x k n) :
    SchemOf t.blocks ⊆ σ.built := by
  obtain ⟨-, hsync, -, -, hdone⟩ := ofull_final hterr hpos h0 h
  have hpend := opending_final hterr h
  intro q hq
  obtain ⟨p, hp, rfl⟩ := exists_of_mem_SchemOf hq
  obtain ⟨j, -, hcj⟩ :=
    mkWld_slices_covered (t.blocks.map (oSh t)) (Array.mem_map.mpr ⟨p, hp, rfl⟩)
  have hb : (oBuilt (stepRun (obody t) t.steps.toList (oinit t))).contains (oSh t p) = true :=
    hdone j (by rw [hpend]; simp) (oSh t p) hcj
  have hseal := (hsync _ hb).2
  rw [oUn_oSh] at hseal
  exact (hmr.hseal (p.x, p.z) p.y (hpos p hp)).mp hseal

/-- **The end theorem, both halves.** Same hypotheses as `replay_physics`, and two more
conclusions: the run builds every schematic cell, and it builds nothing that was not already
there or in the schematic. -/
theorem replay_physics_complete {t : Conformance.Trace} {x : Bool} {k n : Nat} {σ₀ : State}
    (hterr : t.terrain.isEmpty = false) (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y)
    (hI0 : Inv (SchemOf t.blocks) σ₀)
    (h0 : MReplay σ₀ (minit t)) (hs0 : MStand (minit t))
    (h : Conformance.replay t = .pass x k n) :
    ∃ (es : List Event) (σ : State),
      WalkRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) (SchemOf t.blocks)
        (Inv (SchemOf t.blocks)) σ₀ es σ ∧ blocky es ∧ Inv (SchemOf t.blocks) σ ∧
      MReplay σ (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        t.steps.toList (minit t)) ∧
      SchemOf t.blocks ⊆ σ.built ∧ σ.built ⊆ σ₀.built ∪ SchemOf t.blocks := by
  obtain ⟨es, σ, hrun, hbl, hIσ, hmr⟩ := replay_physics hterr hpos hI0 h0 hs0 h
  exact ⟨es, σ, hrun, hbl, hIσ, hmr, schemOf_sub_built hterr hpos h0 hmr h,
    walkRun_built_sub hrun⟩

/-- **The equality, at an empty start.** `σ₀.built = ∅` is not decoration: `MReplay σ₀
(minit t)` reads the terrain fold through `hseal`, so at the raw frame this hypothesis says
exactly that the trace's terrain lies below `y = 0`. With it the sandwich closes. -/
theorem replay_physics_exact {t : Conformance.Trace} {x : Bool} {k n : Nat} {σ₀ : State}
    (hterr : t.terrain.isEmpty = false) (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y)
    (hI0 : Inv (SchemOf t.blocks) σ₀) (hempty : σ₀.built = ∅)
    (h0 : MReplay σ₀ (minit t)) (hs0 : MStand (minit t))
    (h : Conformance.replay t = .pass x k n) :
    ∃ (es : List Event) (σ : State),
      WalkRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)) (SchemOf t.blocks)
        (Inv (SchemOf t.blocks)) σ₀ es σ ∧ blocky es ∧ Inv (SchemOf t.blocks) σ ∧
      MReplay σ (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        t.steps.toList (minit t)) ∧
      σ.built = SchemOf t.blocks := by
  obtain ⟨es, σ, hrun, hbl, hIσ, hmr, hsub, hsup⟩ :=
    replay_physics_complete hterr hpos hI0 h0 hs0 h
  rw [hempty, Finset.empty_union] at hsup
  exact ⟨es, σ, hrun, hbl, hIσ, hmr, Finset.Subset.antisymm hsup hsub⟩

/-! ## The serve check: `Data.checkStep` against `Conforming`

The order pass's L2 test, and the first loop in this file whose body carries an
ACCUMULATOR. `checkStep` scans every block of the served slice and every shape of every
block, keeping a `bestRank`/`best` pair whose only purpose is a diagnostic message, and
`return none` — acceptance — is reached exactly when one (block, shape) pair clears all
five filters. So the reading is: reflect the loop, prove the accumulator cannot reach the
accepting exit on its own, and read the five filters off the `.done` that does.

**Factor before you split.** The round-22 lesson applies twice over here, because the four
`if bestRank < k` bumps are join points on top of the five `continue`s. The elaborated body
is a chain of nine `have __do_jp := fun best bestRank y => …`, so nothing is duplicated —
but a `split` that walks into it produces the whole chain as one term and dies. One named
definition per `continue`, innermost first, keeps every layer a three-line `if`:

    csEnter  the entry corridor        (entered with the rank already bumped to 4)
    csPre    the preemption guard      → bump 4 → csEnter
    csBelow  `sh.supp.y < feetY`       → bump 3 → csPre
    csClean  `cleanSh`                 → bump 2 → csBelow
    csFit    `fits`                    → bump 1 → csClean

with the bump belonging to the layer BEFORE the test it precedes, which is the source's own
order. `bestRank`/`best` thread as an `MProd` in ALPHABETICAL order under the early-return
slot — `MProd (Option (Option String)) (MProd String Nat)` — and the loop body ignores the
incoming slot entirely (the elaborator's `have r := r.snd` discards it), so the layers take
the two variables unpacked and only `csShape` repacks.

**The accumulator is never reflected.** Every `.yield` a layer emits carries `fst = none`
and the single `.done` carries `fst = some none`; that is `CsSlotOk`, and it is the whole
content of "the `bestRank` writes cannot reach the accepting exit". The messages are copied
verbatim because the bridge to the elaborated term is `rfl` and a `s!` string is part of the
term — nothing reads them. -/

abbrev CSt := MProd (Option (Option String)) (MProd String Nat)

/-- `checkStep`, layer 5 — **the entry corridor.** The only layer that can accept. -/
def csEnter (D : Data) (built : Std.HashSet C3) (last : Option Nat) (feetY : Int)
    (b : C3) (sh : Shp) (best : String) (bestRank : Nat) : ForInStep CSt :=
  if !D.enterable built b sh last feetY then .yield ⟨none, best, bestRank⟩
  else .done ⟨some none, best, bestRank⟩

/-- `checkStep`, layer 4 — **the preemption guard**, then the rank-4 bump. -/
def csPre (D : Data) (built : Std.HashSet C3) (pending : List Nat) (last : Option Nat)
    (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String) (bestRank : Nat) :
    ForInStep CSt :=
  if !D.preemptOk built i pending feetY then .yield ⟨none, best, bestRank⟩
  else if bestRank < 4 then
    csEnter D built last feetY b sh
      s!"shape {sh.name}@{b.str} conforming but no entry corridor (feet {feetY})" 4
  else csEnter D built last feetY b sh best bestRank

/-- `checkStep`, layer 3 — **the support strictly below the feet hint**, then the bump. -/
def csBelow (D : Data) (built : Std.HashSet C3) (pending : List Nat) (last : Option Nat)
    (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String) (bestRank : Nat) :
    ForInStep CSt :=
  if sh.supp.y ≥ feetY then .yield ⟨none, best, bestRank⟩
  else if bestRank < 3 then
    csPre D built pending last feetY i b sh
      s!"shape {sh.name}@{b.str} admissible but preemption fails" 3
  else csPre D built pending last feetY i b sh best bestRank

/-- `checkStep`, layer 2 — **the pillar cells' own gate boxes**, then the bump. -/
def csClean (D : Data) (built : Std.HashSet C3) (pending : List Nat) (last : Option Nat)
    (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String) (bestRank : Nat) :
    ForInStep CSt :=
  if !Conformance.cleanSh D.w built sh then .yield ⟨none, best, bestRank⟩
  else if bestRank < 2 then
    csBelow D built pending last feetY i b sh
      s!"shape {sh.name}@{b.str} clean but support {sh.supp.y} ≥ feet {feetY}" 2
  else csBelow D built pending last feetY i b sh best bestRank

/-- `checkStep`, layer 1 — **the shape fits**, then the bump. The inner loop's body. -/
def csFit (D : Data) (built : Std.HashSet C3) (pending : List Nat) (last : Option Nat)
    (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String) (bestRank : Nat) :
    ForInStep CSt :=
  if !Conformance.fits D.w built sh then .yield ⟨none, best, bestRank⟩
  else if bestRank < 1 then
    csClean D built pending last feetY i b sh
      s!"shape {sh.name}@{b.str} fits but dirty pillar" 1
  else csClean D built pending last feetY i b sh best bestRank

/-- The inner loop's body, with the accumulator unpacked out of the loop state. -/
def csShape (D : Data) (built : Std.HashSet C3) (pending : List Nat) (last : Option Nat)
    (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (s : CSt) : ForInStep CSt :=
  csFit D built pending last feetY i b sh s.snd.fst s.snd.snd

/-- The outer loop's body: run the shape loop from the current accumulator and propagate
its early return. -/
def csBlock (D : Data) (built : Std.HashSet C3) (pending : List Nat) (last : Option Nat)
    (feetY : Int) (i : Nat) (b : C3) (s : CSt) : ForInStep CSt :=
  let r := stepRun (csShape D built pending last feetY i b) (Conformance.shapes b)
    ⟨none, s.snd.fst, s.snd.snd⟩
  match r.fst with
  | none => .yield ⟨none, r.snd.fst, r.snd.snd⟩
  | some a => .done ⟨some a, r.snd.fst, r.snd.snd⟩

/-- **`checkStep` as a structural recursion.** The three pre-loop guards, then the block
loop over `slices[i]!` with the shape loop inside it, then the accumulator's message. -/
def csRun (D : Data) (built : Std.HashSet C3) (pending : List Nat) (last : Option Nat)
    (feetY : Int) (i : Nat) : Option String :=
  if !Conformance.gatesOk D.w built i then
    some "gates incomplete"
  else if !D.eligible i pending then
    some "not peel-eligible (deeper pending charge)"
  else if !D.reserveOk built i pending then
    some "reserve-forbidden (last direct support of a dangerous unseeded ring)"
  else
    let r := stepRun (csBlock D built pending last feetY i) (D.w.slices[i]!).toList
      ⟨none, "no fitting shape", 0⟩
    match r.fst with
    | none => some r.snd.fst
    | some a => a

/-- The rendering is the checker, on the nose. -/
theorem checkStep_eq (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) :
    D.checkStep built pending last feetY i = csRun D built pending last feetY i := by
  unfold Conformance.Data.checkStep csRun
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_step', id_pure_eq]
  rfl



/-- The five filters one accepted (block, shape) pair clears. -/
def CsTests (D : Data) (built : Std.HashSet C3) (pending : List Nat) (last : Option Nat)
    (feetY : Int) (i : Nat) (b : C3) (sh : Shp) : Prop :=
  Conformance.fits D.w built sh = true ∧ Conformance.cleanSh D.w built sh = true ∧
    sh.supp.y < feetY ∧ D.preemptOk built i pending feetY = true ∧
    D.enterable built b sh last feetY = true

theorem csEnter_done (D : Data) (built : Std.HashSet C3) (last : Option Nat) (feetY : Int)
    (b : C3) (sh : Shp) (best : String) (bestRank : Nat) {s' : CSt}
    (h : csEnter D built last feetY b sh best bestRank = .done s') :
    D.enterable built b sh last feetY = true := by
  simp only [csEnter] at h
  split at h
  · injection h
  · exact bool_of_not_not (by assumption)

theorem csPre_done (D : Data) (built : Std.HashSet C3) (pending : List Nat) (last : Option Nat)
    (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String) (bestRank : Nat) {s' : CSt}
    (h : csPre D built pending last feetY i b sh best bestRank = .done s') :
    D.preemptOk built i pending feetY = true ∧ D.enterable built b sh last feetY = true := by
  simp only [csPre] at h
  split at h
  · injection h
  · refine ⟨bool_of_not_not (by assumption), ?_⟩
    split at h
    · exact csEnter_done _ _ _ _ _ _ _ _ h
    · exact csEnter_done _ _ _ _ _ _ _ _ h

theorem csBelow_done (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String)
    (bestRank : Nat) {s' : CSt}
    (h : csBelow D built pending last feetY i b sh best bestRank = .done s') :
    sh.supp.y < feetY ∧ D.preemptOk built i pending feetY = true ∧
      D.enterable built b sh last feetY = true := by
  simp only [csBelow] at h
  split at h
  · injection h
  · refine ⟨by omega, ?_⟩
    split at h
    · exact csPre_done _ _ _ _ _ _ _ _ _ _ h
    · exact csPre_done _ _ _ _ _ _ _ _ _ _ h

theorem csClean_done (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String)
    (bestRank : Nat) {s' : CSt}
    (h : csClean D built pending last feetY i b sh best bestRank = .done s') :
    Conformance.cleanSh D.w built sh = true ∧ sh.supp.y < feetY ∧
      D.preemptOk built i pending feetY = true ∧
      D.enterable built b sh last feetY = true := by
  simp only [csClean] at h
  split at h
  · injection h
  · refine ⟨bool_of_not_not (by assumption), ?_⟩
    split at h
    · exact csBelow_done _ _ _ _ _ _ _ _ _ _ h
    · exact csBelow_done _ _ _ _ _ _ _ _ _ _ h

theorem csFit_done (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String)
    (bestRank : Nat) {s' : CSt}
    (h : csFit D built pending last feetY i b sh best bestRank = .done s') :
    CsTests D built pending last feetY i b sh := by
  simp only [csFit] at h
  split at h
  · injection h
  · refine ⟨bool_of_not_not (by assumption), ?_⟩
    split at h
    · exact csClean_done _ _ _ _ _ _ _ _ _ _ h
    · exact csClean_done _ _ _ _ _ _ _ _ _ _ h

/-- **The scan's slot discipline** — the `checkStep` analogue of `OSlotOk`. Every `.yield`
leaves the early-return slot empty and the single `.done` fills it with the accepting
`some none`, which is what makes "the run's slot is full" the same statement as "some pair
cleared every filter". -/
def CsSlotOk (s : ForInStep CSt) : Prop :=
  match s with
  | .done r => r.fst = some none
  | .yield r => r.fst = none

theorem csEnter_slot (D : Data) (built : Std.HashSet C3) (last : Option Nat) (feetY : Int)
    (b : C3) (sh : Shp) (best : String) (bestRank : Nat) :
    CsSlotOk (csEnter D built last feetY b sh best bestRank) := by
  simp only [csEnter]; split <;> rfl

theorem csPre_slot (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String)
    (bestRank : Nat) : CsSlotOk (csPre D built pending last feetY i b sh best bestRank) := by
  simp only [csPre]
  repeat' split
  all_goals first | apply csEnter_slot | rfl

theorem csBelow_slot (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String)
    (bestRank : Nat) : CsSlotOk (csBelow D built pending last feetY i b sh best bestRank) := by
  simp only [csBelow]
  repeat' split
  all_goals first | apply csPre_slot | rfl

theorem csClean_slot (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String)
    (bestRank : Nat) : CsSlotOk (csClean D built pending last feetY i b sh best bestRank) := by
  simp only [csClean]
  repeat' split
  all_goals first | apply csBelow_slot | rfl

theorem csFit_slot (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) (b : C3) (sh : Shp) (best : String)
    (bestRank : Nat) : CsSlotOk (csFit D built pending last feetY i b sh best bestRank) := by
  simp only [csFit]
  repeat' split
  all_goals first | apply csClean_slot | rfl

theorem csShape_yield (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) (b : C3) (sh : Shp) {s s' : CSt}
    (h : csShape D built pending last feetY i b sh s = .yield s') : s'.fst = none := by
  have hs := csFit_slot D built pending last feetY i b sh s.snd.fst s.snd.snd
  rw [show csFit D built pending last feetY i b sh s.snd.fst s.snd.snd
      = csShape D built pending last feetY i b sh s from rfl, h] at hs
  exact hs

theorem csShape_run (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) (b : C3) :
    ∀ (l : List Shp) (s : CSt), s.fst = none →
      (stepRun (csShape D built pending last feetY i b) l s).fst = none ∨
      ∃ sh ∈ l, CsTests D built pending last feetY i b sh := by
  intro l
  induction l with
  | nil => intro s hs; exact Or.inl hs
  | cons a t ih =>
    intro s hs
    rw [stepRun]
    cases hg : csShape D built pending last feetY i b a s with
    | done r =>
      exact Or.inr ⟨a, List.mem_cons_self, csFit_done _ _ _ _ _ _ _ _ _ _ hg⟩
    | yield r =>
      rcases ih r (csShape_yield _ _ _ _ _ _ _ _ hg) with hl | ⟨sh, hsh, ht⟩
      · exact Or.inl hl
      · exact Or.inr ⟨sh, List.mem_cons_of_mem _ hsh, ht⟩

theorem csBlock_run (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat) :
    ∀ (l : List C3) (s : CSt), s.fst = none →
      (stepRun (csBlock D built pending last feetY i) l s).fst = none ∨
      ∃ b ∈ l, ∃ sh ∈ Conformance.shapes b, CsTests D built pending last feetY i b sh := by
  intro l
  induction l with
  | nil => intro s hs; exact Or.inl hs
  | cons a t ih =>
    intro s hs
    rw [stepRun]
    rcases csShape_run D built pending last feetY i a (Conformance.shapes a)
        ⟨none, s.snd.fst, s.snd.snd⟩ rfl with hl | ⟨sh, hsh, ht⟩
    · simp only [csBlock, hl]
      rcases ih ⟨none, _, _⟩ rfl with h2 | ⟨b', hb', sh', hsh', ht'⟩
      · exact Or.inl h2
      · exact Or.inr ⟨b', List.mem_cons_of_mem _ hb', sh', hsh', ht'⟩
    · exact Or.inr ⟨a, List.mem_cons_self, sh, hsh, ht⟩

/-- **What an accepted serve check says.** The three pre-loop guards, and a block of the
slice with a shape that clears all five filters. -/
theorem checkStep_none (D : Data) (built : Std.HashSet C3) (pending : List Nat)
    (last : Option Nat) (feetY : Int) (i : Nat)
    (h : D.checkStep built pending last feetY i = none) :
    Conformance.gatesOk D.w built i = true ∧ D.eligible i pending = true ∧
      D.reserveOk built i pending = true ∧
      ∃ b ∈ (D.w.slices[i]!).toList, ∃ sh ∈ Conformance.shapes b,
        CsTests D built pending last feetY i b sh := by
  rw [checkStep_eq] at h
  simp only [csRun] at h
  split at h
  · exact absurd h (by simp)
  refine ⟨bool_of_not_not (by assumption), ?_⟩
  split at h
  · exact absurd h (by simp)
  refine ⟨bool_of_not_not (by assumption), ?_⟩
  split at h
  · exact absurd h (by simp)
  refine ⟨bool_of_not_not (by assumption), ?_⟩
  rcases csBlock_run D built pending last feetY i (D.w.slices[i]!).toList
      ⟨none, "no fitting shape", 0⟩ rfl with hl | hr
  · rw [hl] at h; exact absurd h (by simp)
  · exact hr



/-! ### The model side: `Conforming`, and the two reunions the feet hint owes

Eight of `Conforming`'s nine fields come straight off the rows already banked:
`gatesOk_iff`, `eligible_iff_end`, `fits_iff`, `cleanSh_iff` and the reservation, with the
membership and block fields read off the scan. The other two are the positional pair, and
they are where the trace's feet HINT meets the model's player.

**Why the hint does not simply reconcile.** `feetY` is `max(escape guarantee, highest owed
approach)` — the superposition plane, deliberately at or ABOVE the player's true feet, and
unrelated to the placed block's own level. `Conforming.below` wants
`(sh.support bT).y < σ.feet.y` and the checker gives `< feetY`; `Conforming.preempt` wants
`WalkReach … (bT.y + 1)` and `preemptOk_sound` gives `WalkReach … (feetY + 1)`, which is
weaker exactly when `feetY > bT.y`. Neither gap closes from `checkStep`'s own tests: a
`direct` shape at `feetY = b.y + 5` passes every filter, so `feetY ≤ bT.y` is not derivable
and stating it as a hypothesis would be stating something false of real traces.

What carries both gaps is the model's OWN second disjunct — `AccessAll`, the anchored
no-strand guard — and that is a different check of the order pass (P3, `strandReason`), not
this one. So the reconciliation is named here as `MenuReunion` and consumed as a hypothesis:
one obligation per positional field, each discharged either by the hint reconciling or by
the guard. `WalkReach`'s two monotonicities (upward in the slice, upward in the plane) are
`walkReach_up`, and `¬ Waiting` transports the other way because `Waiting` is an existential
over the slice — `Conforming` states its guard at the raw `T'` where `BraidConforming` and
the checker state theirs at `T' \ σ.built`. -/

theorem walkReach_up {schematic : Finset Pos} {σ : State} {T T' : Finset Pos} {h H : ℤ}
    (hsub : T ⊆ T') (hh : h ≤ H) (hw : WalkReach schematic σ T h) :
    WalkReach schematic σ T' H := by
  obtain ⟨b, hb, sh, hfit, hcl, hy⟩ := hw
  exact ⟨b, hsub hb, sh, hfit, hcl, le_trans hy hh⟩

theorem waiting_up {schematic : Finset Pos} {σ : State} {T T' : Finset Pos}
    (hsub : T ⊆ T') (hw : Waiting schematic σ T) : Waiting schematic σ T' := by
  obtain ⟨b, hb, sh, hfit, hrest⟩ := hw
  exact ⟨b, hsub hb, sh, hfit, hrest⟩

/-- `reserveOk` in `Conforming.reserve`'s own shape. `reserveOk_sound` packages the row at
the POST-slice state (`Reserved` at `remaining` minus `T`, `built` plus `T`); the menu's
field wants the pre-state form with the reserve cell outside `T`, which is the same content
read the other way — the index filter is discharged from `R ≠ T` alone, with no injectivity,
because a filtered index that named `T` would name `T`. -/
theorem reserveOk_reserveFor (cells : Array C3) {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B)
    {i : ℕ} {pending : List ℕ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).reserveOk built i pending = true) :
    ReserveFor (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) B
      (TofOf (Conformance.mkWld cells) i) := by
  intro R hR hRT hdanger
  obtain ⟨iR, hiRm, rfl⟩ := List.mem_map.mp hR
  obtain ⟨U, hU, hUT, hdr⟩ := hdanger
  obtain ⟨iU, hiUm, rfl⟩ := List.mem_map.mp hU
  have hiRne : iR ≠ i := fun hh => hRT (by rw [hh])
  have hiUne : iU ≠ i := fun hh => hUT (by rw [hh])
  have hkey := reserveOk_sound cells hbuilt hpr h
    (TofOf (Conformance.mkWld cells) iR)
    (List.mem_map.mpr ⟨iR, List.mem_filter.mpr ⟨hiRm, by simpa using hiRne⟩, rfl⟩)
    ⟨TofOf (Conformance.mkWld cells) iU,
      List.mem_map.mpr ⟨iU, List.mem_filter.mpr ⟨hiUm, by simpa using hiUne⟩, rfl⟩, hdr⟩
  rcases hkey with ⟨b', hb', c, hplus, hs, hnu⟩ | hgs
  · rw [Finset.mem_union, not_or] at hnu
    exact Or.inl ⟨b', hb', c, hplus, hs, hnu.1, hnu.2⟩
  · exact Or.inr hgs

/-- The reconciliation the trace's feet HINT owes the model, named once. `feetY` is
`max(escape guarantee, highest owed approach)` and may legitimately sit ABOVE the player's
true feet and above the placement's own plane; where it does, the model's positional fields
are carried by their second disjunct — the anchored no-strand guard, which the order pass
checks at P3 (`strandReason`) and not here. -/
def MenuReunion (cells : Array C3) (σ : State) (remaining : List (Finset Pos))
    (T : Finset Pos) (b : Pos) (feetY : ℤ) : Prop :=
  (feetY ≤ σ.feet.y ∨ AccessAll (extOf (SchemOf cells)) (SchemOf cells) σ T) ∧
    (feetY ≤ b.y ∨ ∀ T' ∈ remaining, T' ≠ T →
      AccessAll (extOf (SchemOf cells)) (SchemOf cells) ⟨σ.built ∪ T, σ.scaf, b.up⟩ T')

/-- **The serve check is a conforming choice**, at the block and shape the scan accepted and
under the reunion the feet hint owes. -/
theorem conforming_of_csTests (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hscaf : σ.scaf = ∅)
    {i : ℕ} {pending : List ℕ} {last : Option ℕ} {feetY : ℤ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size) (hi : i ∈ pending)
    (hgates : Conformance.gatesOk (Conformance.mkWld cells) built i = true)
    (helig : (Conformance.mkData (Conformance.mkWld cells)).eligible i pending = true)
    (hres : (Conformance.mkData (Conformance.mkWld cells)).reserveOk built i pending = true)
    {b : C3} {s : Shp} {S : Shape}
    (hb : b ∈ (Conformance.mkWld cells).slices[i]!) (hcorr : ShpOf b s S)
    (ht : CsTests (Conformance.mkData (Conformance.mkWld cells)) built pending last feetY i b s)
    (hre : MenuReunion cells σ (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) i) (toPos b) feetY) :
    Conforming (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) σ
      (TofOf (Conformance.mkWld cells) i) (toPos b) S := by
  obtain ⟨hfit, hcl, hsupp, hpre, -⟩ := ht
  obtain ⟨hbelow, hplane⟩ := hre
  have hschem := mkWld_schem cells
  refine
    { mem := List.mem_map.mpr ⟨i, hi, rfl⟩
      gates := ⟨(gatesOk_iff (w := Conformance.mkWld cells) (i := i)
        (T := TofOf (Conformance.mkWld cells) i) hschem hbuilt
        (fun c => mem_TofOf.symm)).mp hgates, by simp⟩
      elig := (eligible_iff_end cells i pending (hpr i hi)).mp helig
      block := mem_TofOf.mpr hb
      fit := (fits_iff hcorr hschem hbuilt hscaf).mp hfit
      clean := (cleanSh_iff hcorr hschem hbuilt).mp hcl
      below := ?_
      preempt := ?_
      reserve := ?_ }
  · rcases hbelow with hfe | hacc
    · exact Or.inl (by rw [← hcorr.2.1]; simpa using lt_of_lt_of_le hsupp hfe)
    · exact Or.inr hacc
  · intro T' hT' hne hg hnw hnh hnf
    obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hT'
    rcases hplane with hfe | hacc
    · refine Or.inl (walkReach_up
        (T := TofOf (Conformance.mkWld cells) j \ σ.built)
        (h := feetY + 1) (H := (toPos b).y + 1) Finset.sdiff_subset (by omega) ?_)
      exact preemptOk_sound cells hbuilt hscaf hpr hpre hj
        (fun hji => hne (by rw [hji])) hg
        (fun hcon => hnw (waiting_up Finset.sdiff_subset hcon))
        (not_held_iff_elig.mp hnh) hnf
    · exact Or.inr (hacc _ hT' hne)
  · exact reserveOk_reserveFor cells hbuilt hpr hres



/-! ## The pillar choice: `checkPillarChoice` against `PillarOperational`

The `.pillarChoice` arm's only test and the `.scaffold` arm's S4. Structurally easier than
`checkStep` — no accumulator, so every layer is a plain guard — and harder in one place: it
has THREE `Option` matches (`sliceOf.get?`, `traceShape`, `cells.head?`) and two nested
early-return loops, and both cost something.

**The match-order trap, new this round.** A `let some x := e | return m` desugars to
`match e with | some x => … | x => m`, and the match compiler emits the alternatives in the
order written. A rendering that spells the same match `| none => m | some x => …` compiles
to a DIFFERENT matcher constant, and on a stuck scrutinee neither side reduces, so the
`rfl` bridge fails with two visually identical terms on the screen. Write the alternatives
in the source's order. (`checkStep` has no `Option` match, which is why its bridge closed on
the first try and this one did not.)

**The loops are constant-bodied.** Neither guard loop has a mutable variable, so the state
is `MProd (Option (Option String)) PUnit` and the body ignores it — which is worth spelling
out in the rendering (`fun a (_ : PSt) => g a`), because it turns the two induction lemmas
into one pair over an arbitrary `g`: `constRun_pass` (the run passed ⇒ every element's body
yielded) and `constRun_res` (the run's slot is `none` or a real message). `PSlotOk` carries
`∃ m, r.fst = some (some m)` rather than `r.fst ≠ none` precisely so that `constRun_res` can
rule out the accepting `some none` that a `checkStep`-shaped loop would emit.

**And what the tests actually give.** Ten of `PillarOperational`'s sixteen fields, no more:
`mem`/`block`/`unbuilt`/`unbeg`/`gates`/`elig`/`noseal`/`fit`/`cellMem`/`cellLow`, with
`clean` conditional on the caller's `requireClean`. Four are NOT delivered and are named as
hypotheses of `PillarChoiceSide.toOperational`:

* `nf` — the checker tests `frozen = false` and the model wants `¬ Frozen`, which is the
  COMPLETENESS half of the `frozen` row. Tranche 1 proved soundness only and
  `preemptOk_sound` was careful not to need the other half; this reader does need it, and it
  is the one genuinely new proof obligation the pillar row uncovers.
* `braid` — the level order on begun slices. `checkPillarChoice` tests the seal overlap and
  not the level, so this comes from the braid invariant, not from here.
* `route`, `guard`, `esc` — deferred by construction: the recorded route is the movement
  pass's business and the post-state certificates are the no-strand pass's, which is what
  the checker's own docstring says.

`fit` reads `solidLive`, not `built`, so it takes the model's solid PREDICATE as its
correspondence (`hsolid`, the `canStand_iff` shape) — and inherits the `y < 0` ingestion
assumption the `solidLive` section records, since the cells-are-air test needs the equality
direction. -/

abbrev PSt := MProd (Option (Option String)) PUnit

/-- The seal loop's inner body: one block of the target slice against one begun slice. -/
def cpSeal (D : Data) (j : Nat) (p : C3) : ForInStep PSt :=
  if (D.w.slices[j]!).any fun q => q == p.down 1 || q == p.down 2 then
    .done ⟨some (some s!"target slice overlaps begun slice {j}'s sealed columns"), PUnit.unit⟩
  else .yield ⟨none, PUnit.unit⟩

/-- The seal loop's outer body: one begun pending slice, or a pass. -/
def cpSealJ (D : Data) (begun : Std.HashSet Nat) (i : Nat) (j : Nat) : ForInStep PSt :=
  if j != i && begun.contains j then
    match (stepRun (fun p (_ : PSt) => cpSeal D j p) (D.w.slices[i]!).toList
        ⟨none, PUnit.unit⟩).fst with
    | none => .yield ⟨none, PUnit.unit⟩
    | some a => .done ⟨some a, PUnit.unit⟩
  else .yield ⟨none, PUnit.unit⟩

/-- The full-shape clean loop's inner body: one gate cell of one pillar cell. -/
def cpClean (D : Data) (built : Std.HashSet C3) (c : C3) (q : C3) : ForInStep PSt :=
  if D.w.schem.contains q && !built.contains q then
    .done ⟨some (some
      s!"FULL-SHAPE CLEAN: pillar cell {c.str} is still gated on schematic {q.str}"), PUnit.unit⟩
  else .yield ⟨none, PUnit.unit⟩

/-- The full-shape clean loop's outer body: one pillar cell's whole gate box. -/
def cpCleanC (D : Data) (built : Std.HashSet C3) (c : C3) : ForInStep PSt :=
  match (stepRun (fun q (_ : PSt) => cpClean D built c q) c.gateCells ⟨none, PUnit.unit⟩).fst with
  | none => .yield ⟨none, PUnit.unit⟩
  | some a => .done ⟨some a, PUnit.unit⟩

def cpSealAll (D : Data) (begun : Std.HashSet Nat) (i : Nat) (pending : List Nat) :
    Option String :=
  match (stepRun (fun j (_ : PSt) => cpSealJ D begun i j) pending ⟨none, PUnit.unit⟩).fst with
  | none => none
  | some a => a

def cpHead (D : Data) (begun : Std.HashSet Nat) (i : Nat) (pending : List Nat)
    (cells : List C3) (first : C3) : Option String :=
  if !(cells.all fun c => first.y ≤ c.y) then
    some "the first committed pillar cell is not bottommost"
  else cpSealAll D begun i pending

def cpKc (D : Data) (begun : Std.HashSet Nat) (i : Nat) (pending : List Nat)
    (cells : List C3) : Option String :=
  match cells.head? with
  | some first => cpHead D begun i pending cells first
  | _ => some "a pillar commitment has no cells"

def cpCleanAll (D : Data) (built : Std.HashSet C3) (sh : Shp) (kc : Option String) :
    Option String :=
  match (stepRun (fun c (_ : PSt) => cpCleanC D built c) sh.cells ⟨none, PUnit.unit⟩).fst with
  | none => kc
  | some a => a

def cpShape (D : Data) (built solidLive : Std.HashSet C3) (pending : List Nat)
    (begun : Std.HashSet Nat) (cells : List C3) (requireClean : Bool) (i : Nat) (sh : Shp) :
    Option String :=
  if !solidLive.contains sh.supp then
    some s!"shape support {sh.supp.str} is not solid in Java's live world"
  else if !(sh.cells.all fun c => !solidLive.contains c && !D.w.schem.contains c) then
    some "a committed pillar cell is solid or schematic"
  else
    if requireClean then cpCleanAll D built sh (cpKc D begun i pending cells)
    else cpKc D begun i pending cells

def cpAt (D : Data) (built solidLive : Std.HashSet C3) (pending : List Nat)
    (begun : Std.HashSet Nat) (target : C3) (name : String) (cells : List C3)
    (requireClean : Bool) (i : Nat) : Option String :=
  if !pending.contains i then
    some s!"target slice {i} is not pending"
  else if built.contains target then
    some s!"target {target.str} is already built"
  else if begun.contains i then
    some s!"target slice {i} is already begun"
  else if !Conformance.gatesOk D.w built i then
    some s!"target slice {i} has incomplete schematic gates"
  else if !D.eligible i pending then
    some s!"target slice {i} is not peel-eligible"
  else if D.frozen built i pending then
    some s!"target slice {i} is reserve-frozen"
  else
    match Conformance.traceShape target name cells with
    | some sh => cpShape D built solidLive pending begun cells requireClean i sh
    | _ => some s!"{name}{cells.map (·.str)} is not a shape at {target.str}"

/-- **`checkPillarChoice` as a structural recursion.** -/
def cpRun (D : Data) (built solidLive : Std.HashSet C3) (pending : List Nat)
    (begun : Std.HashSet Nat) (target : C3) (name : String) (cells : List C3)
    (requireClean : Bool) : Option String :=
  match D.w.sliceOf.get? target with
  | some i => cpAt D built solidLive pending begun target name cells requireClean i
  | _ => some s!"target {target.str} is not schematic"

/-- The rendering is the checker. The `Option` matches are written in the SOURCE's
alternative order; see the trap above. -/
theorem cpRun_eq (D : Data) (built solidLive : Std.HashSet C3) (pending : List Nat)
    (begun : Std.HashSet Nat) (target : C3) (name : String) (cells : List C3)
    (requireClean : Bool) :
    D.checkPillarChoice built solidLive pending begun target name cells requireClean
      = cpRun D built solidLive pending begun target name cells requireClean := by
  unfold Conformance.Data.checkPillarChoice cpRun cpAt cpShape cpKc cpHead cpSealAll cpCleanAll
  simp only [Id.run, id_bind_eq, ← Array.forIn_toList, forIn_id_step', id_pure_eq]
  rfl

/-- The guard loops' slot discipline: a pass leaves the slot empty, a rejection fills it
with a real message — never with the accepting `some none`, which is what lets a caller
read `some a` as "a rejection happened". -/
def PSlotOk (s : ForInStep PSt) : Prop :=
  match s with
  | .yield r => r.fst = none
  | .done r => ∃ m, r.fst = some (some m)

/-- **A constant-bodied guard loop that passed passed at every element.** -/
theorem constRun_pass {α : Type} (g : α → ForInStep PSt) (hg : ∀ a, PSlotOk (g a)) :
    ∀ (l : List α) (s : PSt), s.fst = none →
      (stepRun (fun a (_ : PSt) => g a) l s).fst = none →
      ∀ a ∈ l, ∃ s', g a = .yield s' := by
  intro l
  induction l with
  | nil => intro s _ _ a ha; exact absurd ha List.not_mem_nil
  | cons x t ih =>
    intro s hs hrun a ha
    rw [stepRun] at hrun
    have hx := hg x
    cases hgx : g x with
    | done r =>
      rw [hgx] at hrun hx
      obtain ⟨m, hm⟩ := hx
      rw [hm] at hrun
      exact absurd hrun (by simp)
    | yield r =>
      rw [hgx] at hrun hx
      rcases List.mem_cons.mp ha with rfl | ha'
      · exact ⟨r, hgx⟩
      · exact ih r hx hrun a ha'

/-- …and its slot is either empty or a real message. -/
theorem constRun_res {α : Type} (g : α → ForInStep PSt) (hg : ∀ a, PSlotOk (g a)) :
    ∀ (l : List α) (s : PSt), s.fst = none →
      (stepRun (fun a (_ : PSt) => g a) l s).fst = none ∨
      ∃ m, (stepRun (fun a (_ : PSt) => g a) l s).fst = some (some m) := by
  intro l
  induction l with
  | nil => intro s hs; exact Or.inl hs
  | cons x t ih =>
    intro s hs
    rw [stepRun]
    have hx := hg x
    cases hgx : g x with
    | done r => rw [hgx] at hx; exact Or.inr hx
    | yield r => rw [hgx] at hx; exact ih r hx

theorem cpSeal_slot (D : Data) (j : Nat) (p : C3) : PSlotOk (cpSeal D j p) := by
  simp only [cpSeal]; split
  · exact ⟨_, rfl⟩
  · rfl

theorem cpClean_slot (D : Data) (built : Std.HashSet C3) (c q : C3) :
    PSlotOk (cpClean D built c q) := by
  simp only [cpClean]; split
  · exact ⟨_, rfl⟩
  · rfl

theorem cpSealJ_slot (D : Data) (begun : Std.HashSet Nat) (i j : Nat) :
    PSlotOk (cpSealJ D begun i j) := by
  simp only [cpSealJ]
  split
  · rcases constRun_res (cpSeal D j) (cpSeal_slot D j) (D.w.slices[i]!).toList
      ⟨none, PUnit.unit⟩ rfl with hn | ⟨m, hm⟩
    · rw [hn]; rfl
    · rw [hm]; exact ⟨m, rfl⟩
  · rfl

theorem cpCleanC_slot (D : Data) (built : Std.HashSet C3) (c : C3) :
    PSlotOk (cpCleanC D built c) := by
  simp only [cpCleanC]
  rcases constRun_res (cpClean D built c) (cpClean_slot D built c) c.gateCells
    ⟨none, PUnit.unit⟩ rfl with hn | ⟨m, hm⟩
  · rw [hn]; rfl
  · rw [hm]; exact ⟨m, rfl⟩

theorem cpSeal_pass {D : Data} {j : Nat} {p : C3} {s' : PSt} (h : cpSeal D j p = .yield s') :
    ((D.w.slices[j]!).any fun q => q == p.down 1 || q == p.down 2) = false := by
  simp only [cpSeal] at h
  split at h
  · injection h
  · exact bool_of_not (by assumption)

theorem cpClean_pass {D : Data} {built : Std.HashSet C3} {c q : C3} {s' : PSt}
    (h : cpClean D built c q = .yield s') :
    D.w.schem.contains q = true → built.contains q = true := by
  simp only [cpClean] at h
  split at h
  · injection h
  · rename_i hh
    intro hs
    simp only [Bool.and_eq_true, Bool.not_eq_true', hs, true_and] at hh
    exact bool_of_not_not (by simpa using hh)

theorem cpSealJ_pass {D : Data} {begun : Std.HashSet Nat} {i j : Nat} {s' : PSt}
    (h : cpSealJ D begun i j = .yield s') (hj : j ≠ i) (hb : begun.contains j = true) :
    ∀ p ∈ (D.w.slices[i]!).toList,
      ((D.w.slices[j]!).any fun q => q == p.down 1 || q == p.down 2) = false := by
  intro p hp
  simp only [cpSealJ, hb, bne_iff_ne, ne_eq, hj, Bool.and_true, if_true,
    not_false_eq_true] at h
  cases hrun : (stepRun (fun p (_ : PSt) => cpSeal D j p) (D.w.slices[i]!).toList
      ⟨none, PUnit.unit⟩).fst with
  | some a => rw [hrun] at h; injection h
  | none =>
    obtain ⟨s'', hs''⟩ := constRun_pass (cpSeal D j) (cpSeal_slot D j) _ _ rfl hrun p hp
    exact cpSeal_pass hs''

theorem cpCleanC_pass {D : Data} {built : Std.HashSet C3} {c : C3} {s' : PSt}
    (h : cpCleanC D built c = .yield s') :
    ∀ q ∈ c.gateCells, D.w.schem.contains q = true → built.contains q = true := by
  intro q hq
  simp only [cpCleanC] at h
  cases hrun : (stepRun (fun q (_ : PSt) => cpClean D built c q) c.gateCells
      ⟨none, PUnit.unit⟩).fst with
  | some a => rw [hrun] at h; injection h
  | none =>
    obtain ⟨s'', hs''⟩ :=
      constRun_pass (cpClean D built c) (cpClean_slot D built c) _ _ rfl hrun q hq
    exact cpClean_pass hs''

/-- `cases h : e` generalizes `e` in the GOAL, which is wrong when the goal is the
existential that mentions `e`; this is the case split that leaves the goal alone. -/
theorem option_eq_cases {α : Type} (o : Option α) : o = none ∨ ∃ a, o = some a := by
  cases o
  · exact Or.inl rfl
  · exact Or.inr ⟨_, rfl⟩

theorem cpSealAll_none {D : Data} {begun : Std.HashSet Nat} {i : Nat} {pending : List Nat}
    (h : cpSealAll D begun i pending = none) :
    ∀ j ∈ pending, j ≠ i → begun.contains j = true → ∀ p ∈ (D.w.slices[i]!).toList,
      ((D.w.slices[j]!).any fun q => q == p.down 1 || q == p.down 2) = false := by
  unfold cpSealAll at h
  cases hz : (stepRun (fun j (_ : PSt) => cpSealJ D begun i j) pending
      ⟨none, PUnit.unit⟩).fst with
  | none =>
    intro j hj hji hbj
    obtain ⟨s'', hs''⟩ :=
      constRun_pass (cpSealJ D begun i) (cpSealJ_slot D begun i) _ _ rfl hz j hj
    exact cpSealJ_pass hs'' hji hbj
  | some a =>
    rw [hz] at h
    rcases constRun_res (cpSealJ D begun i) (cpSealJ_slot D begun i) pending
      ⟨none, PUnit.unit⟩ rfl with hn | ⟨m, hm⟩
    · rw [hz] at hn; exact absurd hn (by simp)
    · rw [hz] at hm
      have hae : a = some m := by injection hm
      subst hae
      exact absurd h (Option.some_ne_none _)

theorem cpKc_none {D : Data} {begun : Std.HashSet Nat} {i : Nat} {pending : List Nat}
    {cells : List C3} (h : cpKc D begun i pending cells = none) :
    ∃ first, cells.head? = some first ∧ (cells.all fun c => first.y ≤ c.y) = true ∧
      ∀ j ∈ pending, j ≠ i → begun.contains j = true → ∀ p ∈ (D.w.slices[i]!).toList,
        ((D.w.slices[j]!).any fun q => q == p.down 1 || q == p.down 2) = false := by
  unfold cpKc at h
  rcases option_eq_cases cells.head? with hhd | ⟨first, hhd⟩
  · rw [hhd] at h; exact absurd h (Option.some_ne_none _)
  · rw [hhd] at h
    have h' : cpHead D begun i pending cells first = none := h
    unfold cpHead at h'
    split at h'
    · exact absurd h' (Option.some_ne_none _)
    · exact ⟨first, hhd, bool_of_not_not (by assumption), cpSealAll_none h'⟩

theorem cpCleanAll_none {D : Data} {built : Std.HashSet C3} {sh : Shp} {kc : Option String}
    (h : cpCleanAll D built sh kc = none) :
    (∀ c ∈ sh.cells, ∀ q ∈ c.gateCells,
      D.w.schem.contains q = true → built.contains q = true) ∧ kc = none := by
  unfold cpCleanAll at h
  cases hz : (stepRun (fun c (_ : PSt) => cpCleanC D built c) sh.cells
      ⟨none, PUnit.unit⟩).fst with
  | none =>
    rw [hz] at h
    refine ⟨fun c hc => ?_, h⟩
    obtain ⟨s'', hs''⟩ :=
      constRun_pass (cpCleanC D built) (cpCleanC_slot D built) _ _ rfl hz c hc
    exact cpCleanC_pass hs''
  | some a =>
    rw [hz] at h
    rcases constRun_res (cpCleanC D built) (cpCleanC_slot D built) sh.cells
      ⟨none, PUnit.unit⟩ rfl with hn | ⟨m, hm⟩
    · rw [hz] at hn; exact absurd hn (by simp)
    · rw [hz] at hm
      have hae : a = some m := by injection hm
      subst hae
      exact absurd h (Option.some_ne_none _)

theorem cpShape_none {D : Data} {built solidLive : Std.HashSet C3} {pending : List Nat}
    {begun : Std.HashSet Nat} {cells : List C3} {requireClean : Bool} {i : Nat} {sh : Shp}
    (h : cpShape D built solidLive pending begun cells requireClean i sh = none) :
    solidLive.contains sh.supp = true ∧
      (sh.cells.all fun c => !solidLive.contains c && !D.w.schem.contains c) = true ∧
      (requireClean = true → ∀ c ∈ sh.cells, ∀ q ∈ c.gateCells,
        D.w.schem.contains q = true → built.contains q = true) ∧
      cpKc D begun i pending cells = none := by
  unfold cpShape at h
  split at h
  · exact absurd h (Option.some_ne_none _)
  rename_i hs1
  split at h
  · exact absurd h (Option.some_ne_none _)
  rename_i hs2
  refine ⟨bool_of_not_not hs1, bool_of_not_not hs2, ?_, ?_⟩
  · intro hrc
    rw [if_pos hrc] at h
    exact (cpCleanAll_none h).1
  · cases hrc : requireClean with
    | true => rw [hrc, if_pos rfl] at h; exact (cpCleanAll_none h).2
    | false => rw [hrc] at h; simpa using h

theorem cpAt_none {D : Data} {built solidLive : Std.HashSet C3} {pending : List Nat}
    {begun : Std.HashSet Nat} {target : C3} {name : String} {cells : List C3}
    {requireClean : Bool} {i : Nat}
    (h : cpAt D built solidLive pending begun target name cells requireClean i = none) :
    pending.contains i = true ∧ built.contains target = false ∧ begun.contains i = false ∧
      Conformance.gatesOk D.w built i = true ∧ D.eligible i pending = true ∧
      D.frozen built i pending = false ∧
      ∃ sh, Conformance.traceShape target name cells = some sh ∧
        cpShape D built solidLive pending begun cells requireClean i sh = none := by
  unfold cpAt at h
  split at h
  · exact absurd h (Option.some_ne_none _)
  rename_i h1
  split at h
  · exact absurd h (Option.some_ne_none _)
  rename_i h2
  split at h
  · exact absurd h (Option.some_ne_none _)
  rename_i h3
  split at h
  · exact absurd h (Option.some_ne_none _)
  rename_i h4
  split at h
  · exact absurd h (Option.some_ne_none _)
  rename_i h5
  split at h
  · exact absurd h (Option.some_ne_none _)
  rename_i h6
  refine ⟨bool_of_not_not h1, bool_of_not h2, bool_of_not h3, bool_of_not_not h4,
    bool_of_not_not h5, bool_of_not h6, ?_⟩
  rcases option_eq_cases (Conformance.traceShape target name cells) with hts | ⟨sh, hts⟩
  · rw [hts] at h; exact absurd h (Option.some_ne_none _)
  · exact ⟨sh, hts, by rw [hts] at h; exact h⟩

/-- **Every Boolean an accepted pillar choice asserts.** -/
theorem checkPillarChoice_none {D : Data} {built solidLive : Std.HashSet C3}
    {pending : List Nat} {begun : Std.HashSet Nat} {target : C3} {name : String}
    {cells : List C3} {requireClean : Bool}
    (h : D.checkPillarChoice built solidLive pending begun target name cells requireClean
      = none) :
    ∃ i sh first, D.w.sliceOf.get? target = some i ∧
      Conformance.traceShape target name cells = some sh ∧ cells.head? = some first ∧
      pending.contains i = true ∧ built.contains target = false ∧
      begun.contains i = false ∧ Conformance.gatesOk D.w built i = true ∧
      D.eligible i pending = true ∧ D.frozen built i pending = false ∧
      solidLive.contains sh.supp = true ∧
      (sh.cells.all fun c => !solidLive.contains c && !D.w.schem.contains c) = true ∧
      (cells.all fun c => first.y ≤ c.y) = true ∧
      (requireClean = true → ∀ c ∈ sh.cells, ∀ q ∈ c.gateCells,
        D.w.schem.contains q = true → built.contains q = true) ∧
      (∀ j ∈ pending, j ≠ i → begun.contains j = true → ∀ p ∈ (D.w.slices[i]!).toList,
        ((D.w.slices[j]!).any fun q => q == p.down 1 || q == p.down 2) = false) := by
  rw [cpRun_eq] at h
  unfold cpRun at h
  rcases option_eq_cases (D.w.sliceOf.get? target) with hsl | ⟨i, hsl⟩
  · rw [hsl] at h; exact absurd h (Option.some_ne_none _)
  · have hat : cpAt D built solidLive pending begun target name cells requireClean i = none := by
      rw [hsl] at h; exact h
    obtain ⟨h1, h2, h3, h4, h5, h6, sh, hts, hsp⟩ := cpAt_none hat
    obtain ⟨hsupp, hfree, hclean, hkc⟩ := cpShape_none hsp
    obtain ⟨first, hhd, hbot, hseal⟩ := cpKc_none hkc
    exact ⟨i, sh, first, hsl, hts, hhd, h1, h2, h3, h4, h5, h6, hsupp, hfree, hbot,
      hclean, hseal⟩

/-- A named Java commitment is one of the five shapes, with the recorded cells. -/
theorem traceShape_sound {target : C3} {name : String} {pcells : List C3} {sh : Shp}
    (h : Conformance.traceShape target name pcells = some sh) :
    sh ∈ Conformance.shapes target ∧ sh.cells = pcells := by
  unfold Conformance.traceShape at h
  refine ⟨List.mem_of_find?_eq_some h, ?_⟩
  have hp := List.find?_some h
  simp only [Bool.and_eq_true, beq_iff_eq] at hp
  exact hp.2

/-- **What `checkPillarChoice` gives, in the model's vocabulary** — ten of
`PillarOperational`'s fields, named after them. The six it does not give are the hypotheses
of `toOperational`; see the section header for why each is missing. -/
structure PillarChoiceSide (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State)
    (T : Finset Pos) (b c : Pos) (S : Shape) : Prop where
  mem : T ∈ remaining
  block : b ∈ T
  unbuilt : b ∉ σ.built
  unbeg : ¬ Begun σ T
  gates : Gates schematic σ.built T
  elig : PeelEligibleB Ext schematic slices remaining T
  noseal : ∀ C ∈ remaining, C ≠ T → Begun σ C → ∀ p ∈ T, p.down ∉ C ∧ p.down.down ∉ C
  fit : ShapeFits schematic σ b S
  cellMem : c ∈ S.cells b
  cellLow : ∀ c' ∈ S.cells b, c.y ≤ c'.y

/-- The pillar row, sound direction. -/
theorem checkPillarChoice_side (cells : Array C3) {built solidLive : Std.HashSet C3}
    {σ : State} {begun : Std.HashSet Nat} {pending : List Nat}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hsolid : ∀ q : C3, solidLive.contains q = true ↔ σ.solid (toPos q))
    (hbegun : ∀ j : Nat, begun.contains j = true ↔ Begun σ (TofOf (Conformance.mkWld cells) j))
    {target : C3} {name : String} {pcells : List C3} {requireClean : Bool}
    (h : (Conformance.mkData (Conformance.mkWld cells)).checkPillarChoice built solidLive
      pending begun target name pcells requireClean = none) :
    ∃ i s S first, (Conformance.mkWld cells).sliceOf.get? target = some i ∧
      s ∈ Conformance.shapes target ∧ ShpOf target s S ∧ s.cells = pcells ∧
      pcells.head? = some first ∧
      PillarChoiceSide (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
        (pending.map (TofOf (Conformance.mkWld cells))) σ
        (TofOf (Conformance.mkWld cells) i) (toPos target) (toPos first) S ∧
      (requireClean = true →
        ∀ cc ∈ S.cells (toPos target), ∀ q ∈ SchemOf cells, gateBox cc q → q ∈ σ.built) := by
  obtain ⟨i, s, first, hsl, hts, hhd, hpend, hbt, hbeg, hgates, helig, -,
    hsupp, hfree, hbot, hclean, hseal⟩ := checkPillarChoice_none h
  simp only [mkData_w] at hgates hfree hclean hseal
  obtain ⟨hsm, hcells⟩ := traceShape_sound hts
  obtain ⟨S, hcorr⟩ := shapes_sound target hsm
  have hschem := mkWld_schem cells
  have hilt : i < (Conformance.mkWld cells).slices.size := mkWld_sliceOf_lt cells hsl
  have hi : i ∈ pending := by simpa using hpend
  have hfirst : first ∈ s.cells := by rw [hcells]; exact List.mem_of_mem_head? hhd
  have hfitm : ShapeFits (SchemOf cells) σ (toPos target) S := by
    refine ⟨hcorr.1, ?_, ?_⟩
    · rw [← hcorr.2.1]; exact (hsolid s.supp).mp hsupp
    · intro c hc
      rw [← hcorr.2.2.1, List.mem_map] at hc
      obtain ⟨c', hc', rfl⟩ := hc
      have hx := Bool.and_eq_true .. |>.mp (List.all_eq_true.mp hfree c' hc')
      refine ⟨fun hsol => ?_, fun hsc => ?_⟩
      · rw [(hsolid c').mpr hsol] at hx; exact absurd hx.1 (by decide)
      · rw [(hschem c').mpr hsc] at hx; exact absurd hx.2 (by decide)
  refine ⟨i, s, S, first, hsl, hsm, hcorr, hcells, hhd, ?_, ?_⟩
  · refine
      { mem := List.mem_map.mpr ⟨i, hi, rfl⟩
        block := mem_TofOf.mpr (mkWld_sliceOf_mem cells hsl)
        unbuilt := ?_
        unbeg := ?_
        gates := ⟨(gatesOk_iff (w := Conformance.mkWld cells) (i := i)
          (T := TofOf (Conformance.mkWld cells) i) hschem hbuilt
          (fun c => mem_TofOf.symm)).mp hgates, by simp⟩
        elig := (eligible_iff_end cells i pending hilt).mp helig
        noseal := ?_
        fit := hfitm
        cellMem := ?_
        cellLow := ?_ }
    · intro hc
      rw [(hbuilt target).mpr hc] at hbt
      exact absurd hbt (by decide)
    · intro hc
      rw [(hbegun i).mpr hc] at hbeg
      exact absurd hbeg (by decide)
    · intro C hC hCT hbC p hp
      obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hC
      have hji : j ≠ i := fun hh => hCT (by rw [hh])
      have hbj : begun.contains j = true := (hbegun j).mpr hbC
      have hf := hseal j hj hji hbj (ofPos p)
        (Array.mem_toList_iff.mpr (mem_TofOf.mp (by simpa using hp)))
      constructor
      · intro hc
        have hy : ((Conformance.mkWld cells).slices[j]!).any
            (fun q => q == (ofPos p).down 1 || q == (ofPos p).down 2) = true := by
          refine Array.any_eq_true'.mpr ⟨ofPos p.down, mem_TofOf.mp (by simpa using hc), ?_⟩
          simp [Conformance.C3.down, ofPos, Pos.down]
        rw [hy] at hf; exact absurd hf (by decide)
      · intro hc
        have hy : ((Conformance.mkWld cells).slices[j]!).any
            (fun q => q == (ofPos p).down 1 || q == (ofPos p).down 2) = true := by
          refine Array.any_eq_true'.mpr ⟨ofPos p.down.down, mem_TofOf.mp (by simpa using hc), ?_⟩
          simp [Conformance.C3.down, ofPos, Pos.down]
          omega
        rw [hy] at hf; exact absurd hf (by decide)
    · rw [← hcorr.2.2.1]; exact List.mem_map.mpr ⟨first, hfirst, rfl⟩
    · intro c' hc'
      rw [← hcorr.2.2.1, List.mem_map] at hc'
      obtain ⟨c'', hc'', rfl⟩ := hc'
      have := List.all_eq_true.mp hbot c'' (by rw [← hcells]; exact hc'')
      simpa using this
  · intro hrc
    have hcs : Conformance.cleanSh (Conformance.mkWld cells) built s = true := by
      simp only [Conformance.cleanSh, List.all_eq_true, Bool.or_eq_true, Bool.not_eq_true']
      intro c hc q hq
      by_cases hsq : (Conformance.mkWld cells).schem.contains q = true
      · exact Or.inr (hclean hrc c hc q hq hsq)
      · exact Or.inl (bool_of_not hsq)
    exact (cleanSh_iff hcorr hschem hbuilt).mp hcs


/-! ### Reading the two menu tests off an accepted step

The `_gates` template, three more times: kill the `.done` exits by `injection`, read the
survivor's Boolean by `bool_of_not_not`, chain upward through the four `.place` layers and
then through `obody`'s prologue. `checkStep` runs only at `¬ begun.contains i`, so its
lemma is stated under that hypothesis rather than unconditionally — the ledger row (L3) is
what every block of the slice carries. -/

theorem oPlaceLedger_elig {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {begun : Std.HashSet ℕ} {r r' : OSt}
    (h : oPlaceLedger t p pes f pey i switches begun r = .yield r') :
    (oD t).eligible i (oPending r) = true := by
  simp only [oPlaceLedger, oFail] at h
  split at h
  · injection h
  · split at h
    · injection h
    · exact bool_of_not_not (by assumption)

theorem oPlaceLedger_reserve {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {begun : Std.HashSet ℕ} {r r' : OSt}
    (h : oPlaceLedger t p pes f pey i switches begun r = .yield r') :
    (oD t).reserveOk (oBuilt r) i (oPending r) = true := by
  simp only [oPlaceLedger, oFail] at h
  split at h
  · injection h
  · split at h
    · injection h
    · split at h
      · injection h
      · exact bool_of_not_not (by assumption)

theorem oPlaceServe_ledger {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {r r' : OSt}
    (h : oPlaceServe t p pes f pey i switches r = .yield r') :
    (oD t).eligible i (oPending r) = true ∧
      (oD t).reserveOk (oBuilt r) i (oPending r) = true := by
  simp only [oPlaceServe, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact ⟨oPlaceLedger_elig h, oPlaceLedger_reserve h⟩

theorem oPlaceLock_ledger {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {r r' : OSt}
    (h : oPlaceLock t p pes f pey i switches r = .yield r') :
    (oD t).eligible i (oPending r) = true ∧
      (oD t).reserveOk (oBuilt r) i (oPending r) = true := by
  simp only [oPlaceLock, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceServe_ledger h

theorem oPlaceServe_menu {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {r r' : OSt}
    (h : oPlaceServe t p pes f pey i switches r = .yield r')
    (hb : (oBegun r).contains i = false) :
    (oD t).checkStep (oBuilt r) (oPending r) (oLast r) (f - oShift t) i = none := by
  rw [oPlaceServe, if_pos (show (!(oBegun r).contains i) = true by rw [hb]; rfl)] at h
  rcases option_eq_cases ((oD t).checkStep (oBuilt r) (oPending r) (oLast r) (f - oShift t) i)
    with hcs | ⟨reason, hcs⟩
  · exact hcs
  · rw [hcs] at h; exact absurd h (by simp [oFail])

theorem oPlaceLock_menu {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {r r' : OSt}
    (h : oPlaceLock t p pes f pey i switches r = .yield r')
    (hb : (oBegun r).contains i = false) :
    (oD t).checkStep (oBuilt r) (oPending r) (oLast r) (f - oShift t) i = none := by
  simp only [oPlaceLock, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceServe_menu h hb

theorem oPlaceRest_menu {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceRest t p pes f pey r = .yield r') :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧
      Conformance.gatesOk (oW t) (oBuilt r) i = true ∧
      (oD t).eligible i (oPending r) = true ∧
      (oD t).reserveOk (oBuilt r) i (oPending r) = true ∧
      ((oBegun r).contains i = false →
        (oD t).checkStep (oBuilt r) (oPending r) (oLast r) (f - oShift t) i = none) := by
  simp only [oPlaceRest, oFail] at h
  split at h
  · injection h
  · rename_i i heq
    refine ⟨i, heq, ?_⟩
    (repeat' split at h)
    all_goals exact ⟨oPlaceLock_gates h, (oPlaceLock_ledger h).1, (oPlaceLock_ledger h).2,
      fun hb => oPlaceLock_menu h hb⟩

theorem oarms_place_menu {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : oarms t (.place p f pes pey cert) r = .yield r') :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧
      Conformance.gatesOk (oW t) (oBuilt r) i = true ∧
      (oD t).eligible i (oPending r) = true ∧
      (oD t).reserveOk (oBuilt r) i (oPending r) = true ∧
      ((oBegun r).contains i = false →
        (oD t).checkStep (oBuilt r) (oPending r) (oLast r) (f - oShift t) i = none) := by
  simp only [oarms, oPlaceBurst, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oPlaceRest_menu h; exact hh)

theorem obody_place_menu {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.place p f pes pey cert) r = .yield r') :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧
      Conformance.gatesOk (oW t) (oBuilt r) i = true ∧
      (oD t).eligible i (oPending r) = true ∧
      (oD t).reserveOk (oBuilt r) i (oPending r) = true ∧
      ((oBegun r).contains i = false →
        (oD t).checkStep (oBuilt r) (oPending r) (oLast r) (f - oShift t) i = none) := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_place_menu h; exact hh)

theorem oarms_pillarChoice_menu {t : Conformance.Trace} {target : C3} {name : String}
    {forced : Bool} {pcells : List C3} {r r' : OSt}
    (h : oarms t (.pillarChoice target name forced pcells) r = .yield r') :
    (oD t).checkPillarChoice (oBuilt r) (oSolid r) (oPending r) (oBegun r)
      (oSh t target) name (pcells.map (oSh t)) false = none := by
  simp only [oarms, oFail] at h
  rcases option_eq_cases ((oD t).checkPillarChoice (oBuilt r) (oSolid r) (oPending r)
    (oBegun r) (oSh t target) name (pcells.map (oSh t)) false) with hcp | ⟨reason, hcp⟩
  · exact hcp
  · rw [hcp] at h; exact absurd h (by simp)

theorem obody_pillarChoice_menu {t : Conformance.Trace} {target : C3} {name : String}
    {forced : Bool} {pcells : List C3} {r r' : OSt}
    (h : obody t (.pillarChoice target name forced pcells) r = .yield r') :
    (oD t).checkPillarChoice (oBuilt r) (oSolid r) (oPending r) (oBegun r)
      (oSh t target) name (pcells.map (oSh t)) false = none := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_pillarChoice_menu h; exact hh)

/-- **The assembly, with the residue named.** `clean` is the caller's `requireClean` half;
`nf` is `frozen`'s unspent completeness; `braid` is the level order; `route`, `guard` and
`esc` are the movement and no-strand passes' business. -/
theorem PillarChoiceSide.toOperational {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {owed : Finset Pos → Finset Pos}
    {W : Finset Pos} {σ : State} {T : Finset Pos} {b c : Pos} {S : Shape}
    (hs : PillarChoiceSide Ext schematic slices remaining σ T b c S)
    (hclean : ∀ cc ∈ S.cells b, ∀ q ∈ schematic, gateBox cc q → q ∈ σ.built)
    (hnf : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hbraid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C ≤ b.y)
    (hroute : PlacedPillarRun Ext schematic σ c)
    (hguard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' (owed T') σ.scaf →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ ((⟨σ.built, insert c σ.scaf, c.up⟩ : State).scaf.Nonempty ∧
        ∃ h, StandingDep schematic ⟨σ.built, insert c σ.scaf, c.up⟩ (T' \ σ.built) h) →
      DeliveredB Ext schematic ⟨σ.built, insert c σ.scaf, c.up⟩ (b.y + 1)
        (W.filter (fun q => q.y = b.y)) (T' \ σ.built))
    (hesc : ResidentCert Ext schematic slices remaining (W.filter (fun q => q.y = b.y))
      (b.y + 1) (c.y + 2) ⟨σ.built, insert c σ.scaf, c.up⟩) :
    PillarOperational Ext schematic slices remaining owed W (b.y + 1) σ T b c S :=
  { mem := hs.mem, block := hs.block, unbuilt := hs.unbuilt, unbeg := hs.unbeg,
    gates := hs.gates, elig := hs.elig, nf := hnf, noseal := hs.noseal,
    fit := hs.fit, clean := hclean, cellMem := hs.cellMem, cellLow := hs.cellLow,
    certLe := le_refl _,
    braid := hbraid, route := hroute, guard := hguard, esc := hesc }

/-! ## `MenuSide`: the menu theorem's per-step payload

The second end theorem's payload, and the frame is the opposite choice from
`replay_physics`'s: SHIFTED, because `Conforming`'s `σ` is the ORDER pass's state and every
row above is stated at `SchemOf (t.blocks.map (oSh t))`. The transport to the raw frame is
left at the boundary for the consumer.

**`σ` is not free.** It is whatever the order state renders — `oBuilt`, `oScaf`, `oSolid`
and `oBegun` against `σ.built`, `σ.scaf`, `σ.solid` and `Begun` — so `MenuSide` universally
quantifies it under `ORender`, exactly as `OrderAlong` quantifies under `MReplay`. The one
non-state conjunct `ORender` carries is the pending-range fact, which is a fact of `r`
alone and is what every `TofOf` row needs to know that an index names a real slice.

**Three obligations are named rather than discharged**, and each is a fact of the loop or
of the guard, not of the tests this row reflects:

* `i ∈ oPending r` — the served slice is still pending. The `.place` arm never tests it;
  it is the `remCount`/`pending` invariant of the completeness tail.
* `(oScaf r).isEmpty` — `Conforming` is `Strategy.lean`'s scaffold-FREE menu, and the
  checker's `solid built p` has no scaffold disjunct, so the correspondence needs
  `σ.scaf = ∅`. The braid form (`BraidConforming`) is what lifts this, and it is a much
  larger row.
* `MenuReunion` — the feet hint's two reunions, above.

Everything else is proved: the ledger half of the menu at EVERY block of the slice, and the
positional half at the slice's first block, along the whole accepted run. `.scaffold` carries
nothing HERE — its S4 is a fact about a target read out of `oChoices r` rather than out of the
step, and it belongs to the burst payload, where the choice `find?` names is also the column
the burst runs (`BurstSide`, `scaffold_opens_burst_item`). -/

/-- The order state, read as a model state — plus the one structural fact about the state
that is not about `σ` at all: every pending index names a real slice. The sealing
conjunct is guarded at the ground plane: below it the set holds the ingested terrain,
which no model built set contains, and no flat flood ever queries there
(`sealingLive_iff_of_nonneg`). -/
def ORender (t : Conformance.Trace) (r : OSt) (σ : State) : Prop :=
  (∀ c : C3, (oBuilt r).contains c = true ↔ toPos c ∈ σ.built) ∧
    (∀ c : C3, (oScaf r).contains c = true ↔ toPos c ∈ σ.scaf) ∧
    (∀ c : C3, (oSolid r).contains c = true ↔ σ.solid (toPos c)) ∧
    (∀ j : ℕ, (oBegun r).contains j = true ↔ Begun σ (TofOf (oW t) j)) ∧
    (∀ j ∈ oPending r, j < (oW t).slices.size) ∧
    (∀ c : C3, 0 ≤ c.y → ((oSealing r).contains c = true ↔ toPos c ∈ σ.built))

/-- `strandReason_sound`'s `hseal`, read off the render: at a plane at or above zero the
sealing set answers the model's built set, column by column. -/
theorem render_hseal {t : Conformance.Trace} {r : OSt} {σ : State}
    (h : ORender t r σ) :
    ∀ (c : Col) (yy : ℤ), 0 ≤ yy →
      ((oSealing r).contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built) :=
  fun c yy hy => h.2.2.2.2.2 ⟨c.1, yy, c.2⟩ hy

/-- `strandReason_sound`'s `hsolid`, read off the render — the full-equality conjunct,
whose construction is where the filled-half-space ingestion assumption enters. -/
theorem render_hsolid {t : Conformance.Trace} {r : OSt} {σ : State}
    (h : ORender t r σ) :
    ∀ c : C3, (oSolid r).contains c = true ↔ σ.solid (toPos c) :=
  h.2.2.1

theorem scaf_empty_of_render {t : Conformance.Trace} {r : OSt} {σ : State}
    (h : ORender t r σ) (he : (oScaf r).isEmpty = true) : σ.scaf = ∅ := by
  by_contra hne
  obtain ⟨p, hp⟩ := Finset.nonempty_iff_ne_empty.mpr hne
  have hc := (h.2.1 (ofPos p)).mpr (by simpa using hp)
  rw [contains_false_of_isEmpty he (ofPos p)] at hc
  exact absurd hc (by decide)

/-- **The menu theorem's per-step payload.** A `.place` carries the ledger half of
`Conforming` at every block and the whole of it at the slice's first block; a
`.pillarChoice` carries what `checkPillarChoice` gives. Every other arm carries nothing,
which is the truth about them: they run no menu test. -/
def MenuSide (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) : Prop :=
  ∀ σ : State, ORender t r σ →
    match step with
    | .place p f _ _ _ =>
        ∀ i, (oW t).sliceOf.get? (oSh t p) = some i → i ∈ oPending r →
          LedgerStep (extOf (SchemOf (t.blocks.map (oSh t))))
              (SchemOf (t.blocks.map (oSh t))) (theSlices (SchemOf (t.blocks.map (oSh t))))
              ((oPending r).map (TofOf (oW t))) σ.built (TofOf (oW t) i) ∧
            ((oScaf r).isEmpty = true → (oBegun r).contains i = false →
              ∃ (b : Pos) (S : Shape),
                MenuReunion (t.blocks.map (oSh t)) σ ((oPending r).map (TofOf (oW t)))
                    (TofOf (oW t) i) b (f - oShift t) →
                  Conforming (extOf (SchemOf (t.blocks.map (oSh t))))
                    (SchemOf (t.blocks.map (oSh t)))
                    (theSlices (SchemOf (t.blocks.map (oSh t))))
                    ((oPending r).map (TofOf (oW t))) σ (TofOf (oW t) i) b S)
    | .pillarChoice target _ _ _ =>
        ∀ i, (oW t).sliceOf.get? (oSh t target) = some i →
          ∃ (c : Pos) (S : Shape),
            PillarChoiceSide (extOf (SchemOf (t.blocks.map (oSh t))))
              (SchemOf (t.blocks.map (oSh t))) (theSlices (SchemOf (t.blocks.map (oSh t))))
              ((oPending r).map (TofOf (oW t))) σ (TofOf (oW t) i)
              (toPos (oSh t target)) c S
    | _ => True

/-- One accepted step's menu facts. -/
theorem menuSide_of_yield {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (h : obody t step r = .yield r') : MenuSide t step r := by
  intro σ hren
  obtain ⟨hbuilt, hscafr, hsolid, hbegun, hpr, hsealr⟩ := hren
  cases step
  case place p f pes pey cert =>
    obtain ⟨i', hi', hg, he, hres, hcs⟩ := obody_place_menu h
    intro i hi hip
    have hii : i' = i := by rw [hi'] at hi; injection hi
    subst hii
    have hilt := hpr i' hip
    have hschem := mkWld_schem (t.blocks.map (oSh t))
    refine ⟨⟨List.mem_map.mpr ⟨i', hip, rfl⟩,
      ⟨(gatesOk_iff (w := oW t) (i := i') (T := TofOf (oW t) i') hschem hbuilt
        (fun c => mem_TofOf.symm)).mp hg, by simp⟩,
      (eligible_iff_end (t.blocks.map (oSh t)) i' (oPending r) hilt).mp he,
      reserveOk_reserveFor (t.blocks.map (oSh t)) hbuilt hpr hres⟩, ?_⟩
    intro hsc hb
    obtain ⟨-, -, -, bb, hbb, ss, hss, ht⟩ := checkStep_none (oD t) (oBuilt r) (oPending r)
      (oLast r) (f - oShift t) i' (hcs hb)
    obtain ⟨S, hcorr⟩ := shapes_sound bb hss
    refine ⟨toPos bb, S, fun hre => ?_⟩
    exact conforming_of_csTests (t.blocks.map (oSh t)) hbuilt
      (scaf_empty_of_render ⟨hbuilt, hscafr, hsolid, hbegun, hpr, hsealr⟩ hsc) hpr hip hg
      he hres
      (Array.mem_toList_iff.mp hbb) hcorr ht hre
  case pillarChoice target name forced pcells =>
    intro i hi
    obtain ⟨i₀, s₀, S₀, first₀, hsl₀, -, -, -, -, hside, -⟩ :=
      checkPillarChoice_side (t.blocks.map (oSh t)) hbuilt hsolid hbegun
        (obody_pillarChoice_menu h)
    have hii : i₀ = i := Option.some.inj (hsl₀.symm.trans hi)
    subst hii
    exact ⟨toPos first₀, S₀, hside⟩
  all_goals trivial

/-- **The menu theorem, at the order loop.** `along_of_sync` with the relation taken to be
equality is the single-loop reading of the two-loop skeleton — the movement pass plays no
part here, because the menu is a fact of the ORDER state. -/
theorem menuAlong_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    Along (MenuSide t) (obody t) t.steps.toList (oinit t) := by
  obtain ⟨-, htail⟩ := orderReplay_pass hterr h
  refine along_of_sync (f := obody t) (g := obody t) (R := fun (b c : OSt) => b = c)
    (P := MenuSide t) (Q := fun cc => ∃ y k m, otail t cc = .pass y k m)
    (sfx := [Conformance.TStep.walk t.start])
    (fun a cc cc' hd => ?_) (fun a b c c' hR hy => ?_) (fun a b b' c c' hR hf hg => ?_)
    t.steps.toList (oinit t) (oinit t) rfl ?_
  · obtain ⟨d, hd'⟩ := obody_done_fail hd
    rintro ⟨y, k, m, hx⟩
    rw [otail_of_fail hd'] at hx
    exact absurd hx (by simp)
  · subst hR; exact menuSide_of_yield hy
  · subst hR
    rw [hf] at hg
    exact congrArg (fun z : ForInStep OSt => match z with | .yield y => y | .done y => y) hg
  · rw [← Array.toList_push]; exact ⟨x, k, n, htail⟩

/-! ## The burst's shape: the owner's ruling, along an accepted run

A BURST is the span between the scaffold that raises a pillar column's first cell and the
vanishing that takes its last one away. The order pass defers the descent question across
that span (`oHeld`) precisely because the interior states are nobody's scheduler state —
Java evaluates no invariant there and the model's schedule visits only `σ.scaf = ∅` — so the
interior is the one place in a plan that no other judgment reaches. The owner's ruling
closes it: a burst is ONE act with a form, and the form is now verified.

**Where the executable asks it.** L1 (`oPlaceBurst`) is the placement half: inside a burst
the block must be the target the burst's own column was committed for, and the served flag
must still be `false`, so the act serves at most once. U1 (the `.unscaffold` arm at the cell
whose removal empties the scaffold set) is the other end: the flag must be `true` there, so
the act served at all. The flag is written once and one-way, so "at most one" and "at least
one" compose into EXACTLY one with no counter anywhere.

**What this section adds.** `OBurstInv` ties `burst` to `scafLive` — live exactly while
scaffolding stands. It is not a test the loop runs; it is the bookkeeping's own consistency,
and it is what makes "mid-burst" and "scaffolded" the same instants. Without it the payload
below could not split a `.place` by `(oScaf r).isEmpty` alone, which is the split `MenuSide`
already gates on. `BurstSide` is the per-step reading, `burstAlong_of_pass` carries it along
an accepted run — the invariant rides in `along_of_sync`'s RELATION, which is what a
single-loop `Along` with a state invariant costs — and `menuOrBurstAlong_of_pass` is the
composite: a scaffold-free `.place` is a `Conforming` menu item, and a mid-burst `.place` is
not offered as an item at all. It is the single service of a column that WAS offered, as a
`PillarChoiceSide` item, at the scaffold that opened the burst. -/

/-- Erasing from an empty set leaves it empty. The one `Std.HashSet` fact the bookkeeping
needs, and it is needed because the two arms test DIFFERENT sets: `.scaffold` asks whether
the set was empty BEFORE its insert, `.unscaffold` whether it is empty AFTER its erase, and
nothing but this connects the two questions. -/
theorem isEmpty_erase_of_isEmpty {s : Std.HashSet C3} (a : C3) (h : s.isEmpty = true) :
    (s.erase a).isEmpty = true := by
  rw [Std.HashSet.isEmpty_erase, h]
  rfl

/-- **The burst invariant.** `burst` is `some` exactly while scaffolding stands. -/
def OBurstInv (r : OSt) : Prop :=
  ((oScaf r).isEmpty = true → oBurst r = none) ∧
    ((oScaf r).isEmpty = false → (oBurst r).isSome = true)

theorem oburstInv_init (t : Conformance.Trace) : OBurstInv (oinit t) := by
  constructor <;> simp [oinit, oScaf, oBurst]

/-! ### The burst and scaffold fields, arm by arm

The five inner `.place` layers touch neither field, so the whole chain is one `rfl` per
layer; L1 is the only writer and it writes `burst` alone. -/

theorem oPlaceCommit_keep {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceCommit t p pes f pey i switches begun r = .yield r') :
    oBurst r' = oBurst r ∧ oScaf r' = oScaf r := by
  simp only [oPlaceCommit, oFail] at h
  repeat' split at h
  all_goals first | (injection h with h; subst h; exact ⟨rfl, rfl⟩) | injection h

theorem oPlaceLedger_keep {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceLedger t p pes f pey i switches begun r = .yield r') :
    oBurst r' = oBurst r ∧ oScaf r' = oScaf r := by
  simp only [oPlaceLedger, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceCommit_keep h

theorem oPlaceServe_keep {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceServe t p pes f pey i switches r = .yield r') :
    oBurst r' = oBurst r ∧ oScaf r' = oScaf r := by
  simp only [oPlaceServe, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceLedger_keep h

theorem oPlaceLock_keep {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceLock t p pes f pey i switches r = .yield r') :
    oBurst r' = oBurst r ∧ oScaf r' = oScaf r := by
  simp only [oPlaceLock, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceServe_keep h

theorem oPlaceRest_keep {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceRest t p pes f pey r = .yield r') :
    oBurst r' = oBurst r ∧ oScaf r' = oScaf r := by
  simp only [oPlaceRest, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceLock_keep h

/-- L1 writes `burst` and only `burst`, and it never turns it off: `isSome` is preserved. -/
theorem oPlaceBurst_keep {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceBurst t p pes f pey r = .yield r') :
    (oBurst r').isSome = (oBurst r).isSome ∧ oScaf r' = oScaf r := by
  simp only [oPlaceBurst, oFail] at h
  split at h
  · rename_i bt bs hb
    repeat' split at h
    all_goals first
      | injection h
      | (have hh := oPlaceRest_keep h; exact ⟨by rw [hh.1, hb]; rfl, hh.2⟩)
  · have hh := oPlaceRest_keep h
    exact ⟨by rw [hh.1], hh.2⟩

/-- **The ruling, read off an accepted `.place`.** Mid-burst the block is the target and the
act has not served before. -/
theorem oPlaceBurst_shape {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceBurst t p pes f pey r = .yield r') :
    ∀ bt bs, oBurst r = some (bt, bs) → bs = false ∧ oSh t p = bt := by
  intro bt bs hb
  simp only [oPlaceBurst, hb, oFail] at h
  split at h
  · injection h
  · rename_i hbs
    split at h
    · injection h
    · rename_i hne
      exact ⟨by simpa using hbs, by simpa using hne⟩

theorem oarms_place_burst {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : oarms t (.place p f pes pey cert) r = .yield r') :
    ∀ bt bs, oBurst r = some (bt, bs) → bs = false ∧ oSh t p = bt := by
  simp only [oarms] at h
  exact oPlaceBurst_shape h

theorem obody_place_burst {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.place p f pes pey cert) r = .yield r') :
    ∀ bt bs, oBurst r = some (bt, bs) → bs = false ∧ oSh t p = bt := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_place_burst h; exact hh)

/-- **The other end of the ruling.** A vanishing that empties the scaffold set closes a burst
that served. -/
theorem oarms_unscaffold_burst {t : Conformance.Trace} {c : C3} {r r' : OSt}
    (h : oarms t (.unscaffold c) r = .yield r') :
    ((oScaf r).erase (oSh t c)).isEmpty = true →
      ∀ bt bs, oBurst r = some (bt, bs) → bs = true := by
  intro he bt bs hb
  cases bs with
  | true => rfl
  | false =>
    exfalso
    simp only [oarms, oFail] at h
    rw [he, hb] at h
    simp at h

theorem obody_unscaffold_burst {t : Conformance.Trace} {c : C3} {r r' : OSt}
    (h : obody t (.unscaffold c) r = .yield r') :
    ((oScaf r).erase (oSh t c)).isEmpty = true →
      ∀ bt bs, oBurst r = some (bt, bs) → bs = true := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_unscaffold_burst h; exact hh)

/-- **The burst's opening, and S4's target named at last.** The arm calls
`checkPillarChoice` at a target it reads out of `oChoices r` rather than out of the step,
which is why the inventory's S4 stood at `True`: the row was proved, but nothing named the
choice it was about. `find?` names it here, and the same record is what the burst records as
its target — so the column a burst runs is a column that was on the pillar menu at the
instant the burst opened. -/
theorem oarms_scaffold_choice {t : Conformance.Trace} {b pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : oarms t (.scaffold b f pes pey cert) r = .yield r') :
    ∃ (pair : Conformance.RecordedPillarChoice × Nat) (sname : String) (scells : List C3)
        (sclean : Bool),
      (oChoices r).find? (fun choice => Conformance.pillarNext choice == some (oSh t b))
          = some pair ∧
        (oD t).checkPillarChoice (oBuilt r) (oSolid r) (oPending r) (oBegun r)
            pair.1.target sname scells sclean = none ∧
        ((oScaf r).isEmpty = true → oBurst r' = some (pair.1.target, false)) := by
  simp only [oarms, oFail] at h
  split at h
  · injection h
  · split at h
    · injection h
    · split at h
      · rename_i pair hfind
        split at h
        · injection h
        · rename_i hcp
          refine ⟨pair, _, _, _, hfind, hcp, ?_⟩
          intro hemp
          rw [if_pos hemp] at h
          injection h with h
          subst h
          rfl
      · injection h

theorem obody_scaffold_choice {t : Conformance.Trace} {b pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.scaffold b f pes pey cert) r = .yield r') :
    ∃ (pair : Conformance.RecordedPillarChoice × Nat) (sname : String) (scells : List C3)
        (sclean : Bool),
      (oChoices r).find? (fun choice => Conformance.pillarNext choice == some (oSh t b))
          = some pair ∧
        (oD t).checkPillarChoice (oBuilt r) (oSolid r) (oPending r) (oBegun r)
            pair.1.target sname scells sclean = none ∧
        ((oScaf r).isEmpty = true → oBurst r' = some (pair.1.target, false)) := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_scaffold_choice h; exact hh)

/-! ### The invariant is preserved -/

theorem oarms_burstInv {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hinv : OBurstInv r) (h : oarms t step r = .yield r') : OBurstInv r' := by
  cases step
  case walk c => simp only [oarms, oGo] at h; injection h with h; subst h; exact hinv
  case ret c d => simp only [oarms, oGo] at h; injection h with h; subst h; exact hinv
  case unscaffold c =>
    simp only [oarms, oFail] at h
    split at h
    · rename_i he
      -- the closing-state burst match now carries the served-target anchor rule: every
      -- yield arm parks `burst := none`, so one payload serves them all
      repeat' split at h
      all_goals first
        | (injection h; done)
        | (injection h with h
           subst h
           refine ⟨fun _ => rfl, fun hf => absurd hf ?_⟩
           change ¬ (((oScaf r).erase (oSh t c)).isEmpty = false)
           rw [he]; decide)
    · rename_i hne
      injection h with h
      subst h
      refine ⟨fun hemp => absurd hemp ?_, fun _ => ?_⟩
      · change ¬ (((oScaf r).erase (oSh t c)).isEmpty = true)
        exact hne
      · change (oBurst r).isSome = true
        refine hinv.2 ?_
        cases hs : (oScaf r).isEmpty with
        | false => rfl
        | true => exact absurd (isEmpty_erase_of_isEmpty (oSh t c) hs) hne
  case pillarAbandon target cells =>
    simp only [oarms] at h
    split at h <;> (injection h with h; subst h; exact hinv)
  case pillarChoice target name forced pcells =>
    simp only [oarms, oFail] at h
    split at h
    · injection h
    · injection h with h; subst h; exact hinv
  case scaffold bb ff pp pyy cc =>
    simp only [oarms, oFail] at h
    repeat' split at h
    -- `injection` SUCCEEDS on a `.yield X = .yield r'` leaf without closing anything, so the
    -- closing alternative has to come first (`done` is what makes it closing)
    all_goals first
      | (injection h; done)
      | (injection h with h
         subst h
         refine ⟨fun hemp => absurd hemp ?_, fun _ => ?_⟩
         · change ¬ (((oScaf r).insert (oSh t bb)).isEmpty = true)
           simp
         · first
             | rfl
             | (change (oBurst r).isSome = true
                exact hinv.2 (by simpa using (by assumption : ¬ ((oScaf r).isEmpty = true)))))
  case place p f pes pey cert =>
    simp only [oarms] at h
    obtain ⟨hsome, hscaf⟩ := oPlaceBurst_keep h
    refine ⟨fun he => ?_, fun hf => ?_⟩
    · have hnone : oBurst r = none := hinv.1 (by rw [← hscaf]; exact he)
      have hfalse : (oBurst r').isSome = false := by rw [hsome, hnone]; rfl
      cases hb : oBurst r' with
      | none => rfl
      | some x => rw [hb] at hfalse; simp at hfalse
    · rw [hsome]; exact hinv.2 (by rw [← hscaf]; exact hf)

theorem obody_burstInv {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hinv : OBurstInv r) (h : obody t step r = .yield r') : OBurstInv r' := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (refine oarms_burstInv ?_ h; exact hinv)

/-! ### The payload, and the run -/

/-- **The burst's shape, as a per-step payload.** The invariant travels with it because the
two clauses are only about bursts once "mid-burst" and "scaffolded" are the same instants. -/
def BurstSide (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) : Prop :=
  OBurstInv r ∧
    match step with
    | .place p _ _ _ _ =>
        ∀ bt bs, oBurst r = some (bt, bs) → bs = false ∧ oSh t p = bt
    | .unscaffold c =>
        ((oScaf r).erase (oSh t c)).isEmpty = true →
          ∀ bt bs, oBurst r = some (bt, bs) → bs = true
    | .scaffold b f pes pey cert =>
        (oScaf r).isEmpty = true →
          ∃ (pair : Conformance.RecordedPillarChoice × Nat) (sname : String) (scells : List C3)
              (sclean : Bool),
            (oChoices r).find? (fun choice => Conformance.pillarNext choice == some (oSh t b))
                = some pair ∧
              (oD t).checkPillarChoice (oBuilt r) (oSolid r) (oPending r) (oBegun r)
                  pair.1.target sname scells sclean = none ∧
              oBurst ((obody t (.scaffold b f pes pey cert) r).value)
                = some (pair.1.target, false)
    | _ => True

theorem burstSide_of_yield {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hinv : OBurstInv r) (h : obody t step r = .yield r') : BurstSide t step r := by
  refine ⟨hinv, ?_⟩
  cases step
  case place p f pes pey cert => exact obody_place_burst h
  case unscaffold c => exact obody_unscaffold_burst h
  case scaffold b f pes pey cert =>
    intro hemp
    obtain ⟨pair, sname, scells, sclean, hfind, hcp, hburst⟩ := obody_scaffold_choice h
    exact ⟨pair, sname, scells, sclean, hfind, hcp, by rw [h]; exact hburst hemp⟩
  all_goals trivial

/-- **The burst theorem, at the order loop.** Same skeleton as `menuAlong_of_pass`, with the
invariant carried in the relation rather than proved separately: `along_of_sync`'s `R` is the
only place a single-loop `Along` can put a state invariant. -/
theorem burstAlong_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    Along (BurstSide t) (obody t) t.steps.toList (oinit t) := by
  obtain ⟨-, htail⟩ := orderReplay_pass hterr h
  refine along_of_sync (f := obody t) (g := obody t)
    (R := fun (b c : OSt) => b = c ∧ OBurstInv c)
    (P := BurstSide t) (Q := fun cc => ∃ y k m, otail t cc = .pass y k m)
    (sfx := [Conformance.TStep.walk t.start])
    (fun a cc cc' hd => ?_) (fun a b c c' hR hy => ?_) (fun a b b' c c' hR hf hg => ?_)
    t.steps.toList (oinit t) (oinit t) ⟨rfl, oburstInv_init t⟩ ?_
  · obtain ⟨d, hd'⟩ := obody_done_fail hd
    rintro ⟨y, k, m, hx⟩
    rw [otail_of_fail hd'] at hx
    exact absurd hx (by simp)
  · obtain ⟨rfl, hinv⟩ := hR
    exact burstSide_of_yield hinv hy
  · obtain ⟨rfl, hinv⟩ := hR
    rw [hf] at hg
    have heq : b' = c' :=
      congrArg (fun z : ForInStep OSt => match z with | .yield y => y | .done y => y) hg
    exact ⟨heq, heq ▸ obody_burstInv hinv hf⟩
  · rw [← Array.toList_push]; exact ⟨x, k, n, htail⟩

/-- **The composite the ruling implies**, along the whole accepted run: every step carries
both readings at once. -/
theorem menuOrBurstAlong_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    Along (fun step r => MenuSide t step r ∧ BurstSide t step r) (obody t)
      t.steps.toList (oinit t) :=
  along_and t.steps.toList (oinit t) (menuAlong_of_pass hterr h) (burstAlong_of_pass hterr h)

/-- **One accepted placement, adjudicated.** Off a burst it is a menu item and `MenuSide`
says which; inside one it is not adjudicated as an item at all — the burst is live, it has
not served, and the block is the target its column was committed for. The two cases are
exhaustive because `OBurstInv` says `burst` is live exactly while scaffolding stands. -/
theorem place_burst_item {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r : OSt}
    (hb : BurstSide t (.place p f pes pey cert) r) (hne : (oScaf r).isEmpty = false) :
    ∃ bt, oBurst r = some (bt, false) ∧ oSh t p = bt := by
  obtain ⟨binv, hplace⟩ := hb
  have hs := binv.2 hne
  cases hbb : oBurst r with
  | none => rw [hbb] at hs; exact absurd hs (by decide)
  | some y =>
    obtain ⟨bt, bs⟩ := y
    obtain ⟨h1, h2⟩ := hplace bt bs hbb
    subst h1
    exact ⟨bt, rfl, h2⟩

/-- **The burst's one item.** At the scaffold that OPENS a burst, the column the burst is
about to run is on the pillar menu — `PillarChoiceSide` at its target, the whole of what
`checkPillarChoice` gives — and that target is exactly what the burst records. With
`place_burst_item` at the other end, the pair is the owner's reading of a burst: one item,
the pillar choice, and one block, the target it was committed for. -/
theorem scaffold_opens_burst_item {t : Conformance.Trace} {b pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r : OSt} {σ : State}
    (hren : ORender t r σ) (hb : BurstSide t (.scaffold b f pes pey cert) r)
    (hemp : (oScaf r).isEmpty = true) :
    ∃ (tgt : C3) (i : ℕ) (c : Pos) (S : Shape),
      (oW t).sliceOf.get? tgt = some i ∧
        oBurst ((obody t (.scaffold b f pes pey cert) r).value) = some (tgt, false) ∧
          PillarChoiceSide (extOf (SchemOf (t.blocks.map (oSh t))))
            (SchemOf (t.blocks.map (oSh t))) (theSlices (SchemOf (t.blocks.map (oSh t))))
            ((oPending r).map (TofOf (oW t))) σ (TofOf (oW t) i) (toPos tgt) c S := by
  obtain ⟨hbuilt, -, hsolid, hbegun, -, -⟩ := hren
  obtain ⟨-, hsc⟩ := hb
  obtain ⟨pair, sname, scells, sclean, -, hcp, hburst⟩ := hsc hemp
  obtain ⟨i, s, S, first, hsl, -, -, -, -, hside, -⟩ :=
    checkPillarChoice_side (t.blocks.map (oSh t)) hbuilt hsolid hbegun hcp
  exact ⟨pair.1.target, i, toPos first, S, hsl, hburst, hside⟩

/-! ## The lock-discharge invariant: every live lock's target stays eligible

The OQ2 narrowing (owner ruled (c), 2026-08-07) reads `BraidConforming.wake`/`unseals`
at the owed-form `Gates`, as `guard` always has, so the model excuses exactly the
live-locked slices — the ones `deliveryDomains`'s `pillarHeldPre` filter (over
`oChoices r ++ oAband r`) keeps out of the checker's W/U families. What the serve-item
assembly must therefore supply, per live lock, is (i) the model-side refutation of the
owed-form `Gates` at the discharge state — the geometry bridge
`lock_refutes_owed_gates` — and (ii) the death of the `Held` disjunct at the lock's
target, which is not geometric: it is `checkPillarChoice`'s `eligible` test at
commitment (`Conformance.lean:713`), preserved along the run because `pending` only
shrinks and `eligible` is a `pending.all` over static charge data
(`Conformance.lean:391-395`). `OLockInv` is that preservation, `OBurstInv`-patterned:
the def, its `init`, per-arm `yield` preservation, and an `Along` reading off an
accepted replay; `olockInv_not_held` is the payload — `eligible_iff_end` +
`not_held_iff_elig` + `Held.mono` read the carried Boolean as the model's `¬ Held` at
every sub-menu of the pending list. -/

/-- `eligible` is antitone in `pending`: it is a `pending.all` over static charge data
(`hasPeel`/`chargeBlocks` read no run state), so any sub-list keeps it. This is the
whole preservation argument — `pending` only ever shrinks, and nothing else in the row
varies. -/
theorem eligible_sub {D : Data} {i : ℕ} {pending pending' : List ℕ}
    (hsub : ∀ j ∈ pending', j ∈ pending) (h : D.eligible i pending = true) :
    D.eligible i pending' = true := by
  unfold Conformance.Data.eligible at h ⊢
  simp only [List.all_eq_true] at h ⊢
  intro y hy
  have hh := h y hy
  cases hp : D.hasPeel y i with
  | none => rfl
  | some r =>
    rw [hp] at hh
    simp only [List.all_eq_true] at hh ⊢
    exact fun j hj => hh j (hsub j hj)

/-- `findPillar`'s hit is a member — the pair `pillarAbandon` moves to the abandoned
list was on the live one. -/
theorem findPillar_mem :
    ∀ {l : List (Conformance.RecordedPillarChoice × Nat)} {target : C3} {cells : List C3}
      {cp : Conformance.RecordedPillarChoice × Nat},
      Conformance.findPillar l target cells = some cp → cp ∈ l := by
  intro l
  induction l with
  | nil => intro target cells cp h; simp [Conformance.findPillar] at h
  | cons a tl ih =>
    intro target cells cp h
    rw [Conformance.findPillar] at h
    split at h
    · injection h with h
      subst h
      exact List.mem_cons_self
    · exact List.mem_cons_of_mem _ (ih h)

/-- `dropPillar` only ever removes: every kept pair was on the list. -/
theorem dropPillar_sub :
    ∀ {l : List (Conformance.RecordedPillarChoice × Nat)} {target : C3} {cells : List C3}
      {cp : Conformance.RecordedPillarChoice × Nat},
      cp ∈ Conformance.dropPillar l target cells → cp ∈ l := by
  intro l
  induction l with
  | nil => intro target cells cp h; simp [Conformance.dropPillar] at h
  | cons a tl ih =>
    intro target cells cp h
    rw [Conformance.dropPillar] at h
    split at h
    · exact List.mem_cons_of_mem _ h
    · rcases List.mem_cons.mp h with rfl | h
      · exact List.mem_cons_self
      · exact List.mem_cons_of_mem _ (ih h)

/-- `advancePillar` moves a count, never a record: every output pair carries an input
pair's commitment, and liveness pulls back — the advanced pair's guard was
`pillarNext = some c`, itself live. -/
theorem advancePillar_mem :
    ∀ {l : List (Conformance.RecordedPillarChoice × Nat)} {c : C3}
      {cp' : Conformance.RecordedPillarChoice × Nat},
      cp' ∈ Conformance.advancePillar l c →
      ∃ cp ∈ l, cp'.1 = cp.1 ∧
        ((Conformance.pillarNext cp').isSome = true →
          (Conformance.pillarNext cp).isSome = true) := by
  intro l
  induction l with
  | nil => intro c cp' h; simp [Conformance.advancePillar] at h
  | cons a tl ih =>
    intro c cp' h
    rw [Conformance.advancePillar] at h
    split at h
    · rename_i hguard
      rcases List.mem_cons.mp h with rfl | h
      · refine ⟨a, List.mem_cons_self, rfl, fun _ => ?_⟩
        have hpn : Conformance.pillarNext a = some c := by simpa using hguard
        rw [hpn]
        rfl
      · exact ⟨cp', List.mem_cons_of_mem _ h, rfl, fun hx => hx⟩
    · rcases List.mem_cons.mp h with rfl | h
      · exact ⟨cp', List.mem_cons_self, rfl, fun hx => hx⟩
      · obtain ⟨cp, hcp, h1, h2⟩ := ih h
        exact ⟨cp, List.mem_cons_of_mem _ hcp, h1, h2⟩

/-- `advanceAllPillars`, same reading: a map that touches only counts. -/
theorem advanceAllPillars_mem {l : List (Conformance.RecordedPillarChoice × Nat)}
    {c : C3} {cp' : Conformance.RecordedPillarChoice × Nat}
    (h : cp' ∈ Conformance.advanceAllPillars l c) :
    ∃ cp ∈ l, cp'.1 = cp.1 ∧
      ((Conformance.pillarNext cp').isSome = true →
        (Conformance.pillarNext cp).isSome = true) := by
  simp only [Conformance.advanceAllPillars] at h
  obtain ⟨cp, hcp, heq⟩ := List.mem_map.mp h
  by_cases hguard : (Conformance.pillarNext cp == some c) = true
  · rw [if_pos hguard] at heq
    subst heq
    refine ⟨cp, hcp, rfl, fun _ => ?_⟩
    have hpn : Conformance.pillarNext cp = some c := by simpa using hguard
    rw [hpn]
    rfl
  · rw [if_neg hguard] at heq
    subst heq
    exact ⟨cp, hcp, rfl, fun hx => hx⟩

/-! ### The lock lists through the `.place` layers: no layer writes them -/

theorem oPlaceCommit_locks {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceCommit t p pes f pey i switches begun r = .yield r') :
    oChoices r' = oChoices r ∧ oAband r' = oAband r := by
  simp only [oPlaceCommit, oFail] at h
  repeat' split at h
  all_goals first | (injection h with h; subst h; exact ⟨rfl, rfl⟩) | injection h

theorem oPlaceLedger_locks {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceLedger t p pes f pey i switches begun r = .yield r') :
    oChoices r' = oChoices r ∧ oAband r' = oAband r := by
  simp only [oPlaceLedger, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceCommit_locks h

theorem oPlaceServe_locks {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceServe t p pes f pey i switches r = .yield r') :
    oChoices r' = oChoices r ∧ oAband r' = oAband r := by
  simp only [oPlaceServe, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceLedger_locks h

theorem oPlaceLock_locks {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceLock t p pes f pey i switches r = .yield r') :
    oChoices r' = oChoices r ∧ oAband r' = oAband r := by
  simp only [oPlaceLock, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceServe_locks h

theorem oPlaceRest_locks {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceRest t p pes f pey r = .yield r') :
    oChoices r' = oChoices r ∧ oAband r' = oAband r := by
  simp only [oPlaceRest, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceLock_locks h

theorem oPlaceBurst_locks {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceBurst t p pes f pey r = .yield r') :
    oChoices r' = oChoices r ∧ oAband r' = oAband r := by
  simp only [oPlaceBurst, oFail] at h
  repeat' split at h
  all_goals first
    | injection h
    | (obtain ⟨h1, h2⟩ := oPlaceRest_locks h; exact ⟨h1, h2⟩)

/-! ### The invariant, its init, and its preservation -/

/-- **The lock-discharge invariant.** Every live lock — a pair of the live or abandoned
commitment lists that still owes a cell — carries what its own `checkPillarChoice`
tested at commitment: the recorded triple names one of the five shapes at its target,
the target is schematic, and the target slice is `eligible` at the CURRENT pending
menu. Eligibility survives every step because `pending` only shrinks
(`eligible_sub`); the record survives because no arm ever edits a commitment's
`RecordedPillarChoice` — `advancePillar`/`advanceAllPillars` move counts,
`dropPillar`/`findPillar` move whole pairs, `.unscaffold` only clears. -/
def OLockInv (t : Conformance.Trace) (r : OSt) : Prop :=
  ∀ cp ∈ oChoices r ++ oAband r, (Conformance.pillarNext cp).isSome = true →
    (∃ sh, Conformance.traceShape cp.1.target cp.1.shape cp.1.cells = some sh) ∧
    ∃ i, (oW t).sliceOf.get? cp.1.target = some i ∧
      (oD t).eligible i (oPending r) = true

theorem olockInv_init (t : Conformance.Trace) : OLockInv t (oinit t) := by
  intro cp hcp
  simp [oinit, oChoices, oAband] at hcp

/-- Preservation off any state whose lock lists shrank (as sets) and whose pending
sub-listed — every arm but `.scaffold` and `.pillarChoice` is an instance. -/
theorem olockInv_sub {t : Conformance.Trace} {r r' : OSt} (hinv : OLockInv t r)
    (hl : ∀ cp ∈ oChoices r' ++ oAband r', cp ∈ oChoices r ++ oAband r)
    (hp : ∀ j ∈ oPending r', j ∈ oPending r) : OLockInv t r' := by
  intro cp hcp hlive
  obtain ⟨hsh, i, hi, helig⟩ := hinv cp (hl cp hcp) hlive
  exact ⟨hsh, i, hi, eligible_sub hp helig⟩

theorem oarms_lockInv {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hinv : OLockInv t r) (h : oarms t step r = .yield r') : OLockInv t r' := by
  cases step
  case walk c =>
    simp only [oarms, oGo] at h
    injection h with h
    subst h
    exact hinv
  case ret c d =>
    simp only [oarms, oGo] at h
    injection h with h
    subst h
    exact hinv
  case unscaffold c =>
    simp only [oarms, oFail] at h
    repeat' split at h
    all_goals first
      | (injection h; done)
      | (injection h with h
         subst h
         refine olockInv_sub hinv (fun cp hcp => ?_) (fun j hj => hj)
         rw [List.mem_append] at hcp ⊢
         rcases hcp with hcp | hcp
         · exact Or.inl hcp
         · exact absurd hcp List.not_mem_nil)
  case pillarAbandon target cells =>
    simp only [oarms] at h
    split at h
    · rename_i cp₀ hfind
      injection h with h
      subst h
      refine olockInv_sub hinv (fun cp hcp => ?_) (fun j hj => hj)
      rw [List.mem_append] at hcp ⊢
      rcases hcp with hcp | hcp
      · exact Or.inl (dropPillar_sub hcp)
      · rcases List.mem_cons.mp hcp with rfl | hcp
        · exact Or.inl (findPillar_mem hfind)
        · exact Or.inr hcp
    · injection h with h
      subst h
      refine olockInv_sub hinv (fun cp hcp => ?_) (fun j hj => hj)
      rw [List.mem_append] at hcp ⊢
      rcases hcp with hcp | hcp
      · exact Or.inl (dropPillar_sub hcp)
      · exact Or.inr hcp
  case pillarChoice target name forced pcells =>
    simp only [oarms, oFail] at h
    split at h
    · injection h
    · rename_i hcp0
      injection h with h
      subst h
      intro cp hcp hlive
      rw [List.mem_append] at hcp
      rcases hcp with hcp | hcp
      · rcases List.mem_cons.mp hcp with rfl | hcp
        · -- the fresh commitment: everything from its own `checkPillarChoice`
          obtain ⟨i, sh, -, hsl, hts, -, -, -, -, -, helig, -⟩ :=
            checkPillarChoice_none hcp0
          exact ⟨⟨sh, hts⟩, i, hsl, helig⟩
        · exact hinv cp (List.mem_append.mpr (Or.inl hcp)) hlive
      · exact hinv cp (List.mem_append.mpr (Or.inr hcp)) hlive
  case scaffold bb ff pp pyy cc =>
    simp only [oarms, oFail] at h
    repeat' split at h
    all_goals first
      | (injection h; done)
      | (injection h with h
         subst h
         intro cp hcp hlive
         rw [List.mem_append] at hcp
         rcases hcp with hcp | hcp
         · obtain ⟨cp₀, hcp₀, heq1, hlift⟩ := advancePillar_mem hcp
           obtain ⟨hsh, i, hi, helig⟩ :=
             hinv cp₀ (List.mem_append.mpr (Or.inl hcp₀)) (hlift hlive)
           exact ⟨by rw [heq1]; exact hsh, i, by rw [heq1]; exact hi, helig⟩
         · obtain ⟨cp₀, hcp₀, heq1, hlift⟩ := advanceAllPillars_mem hcp
           obtain ⟨hsh, i, hi, helig⟩ :=
             hinv cp₀ (List.mem_append.mpr (Or.inr hcp₀)) (hlift hlive)
           exact ⟨by rw [heq1]; exact hsh, i, by rw [heq1]; exact hi, helig⟩)
  case place p f pes pey cert =>
    obtain ⟨i, -, -, -, hpend⟩ := oarms_place_step h
    have hlocks : oChoices r' = oChoices r ∧ oAband r' = oAband r := by
      simp only [oarms] at h
      exact oPlaceBurst_locks h
    refine olockInv_sub hinv (fun cp hcp => ?_) (fun j hj => ?_)
    · rw [hlocks.1, hlocks.2] at hcp
      exact hcp
    · rcases hpend with ⟨-, hfil⟩ | ⟨-, heq⟩
      · rw [hfil] at hj
        exact (List.mem_filter.mp hj).1
      · rw [heq] at hj
        exact hj

theorem obody_lockInv {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hinv : OLockInv t r) (h : obody t step r = .yield r') : OLockInv t r' := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (refine oarms_lockInv ?_ h; exact hinv)

/-- **The invariant, along an accepted replay** — the `Along` reading every discharge
instant consumes: at each step's pre-state, every live lock's target is eligible. -/
theorem lockInvAlong_of_pass {t : Conformance.Trace} {x : Bool} {k n : ℕ}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    Along (fun _ r => OLockInv t r) (obody t) t.steps.toList (oinit t) := by
  obtain ⟨-, htail⟩ := orderReplay_pass hterr h
  refine along_of_sync (f := obody t) (g := obody t)
    (R := fun (b c : OSt) => b = c ∧ OLockInv t c)
    (P := fun _ r => OLockInv t r)
    (Q := fun cc => ∃ y k m, otail t cc = .pass y k m)
    (sfx := [Conformance.TStep.walk t.start])
    (fun a cc cc' hd => ?_) (fun a b c c' hR hy => ?_) (fun a b b' c c' hR hf hg => ?_)
    t.steps.toList (oinit t) (oinit t) ⟨rfl, olockInv_init t⟩ ?_
  · obtain ⟨d, hd'⟩ := obody_done_fail hd
    rintro ⟨y, k, m, hx⟩
    rw [otail_of_fail hd'] at hx
    exact absurd hx (by simp)
  · obtain ⟨rfl, hinv⟩ := hR
    exact hinv
  · obtain ⟨rfl, hinv⟩ := hR
    rw [hf] at hg
    have heq : b' = c' :=
      congrArg (fun z : ForInStep OSt => match z with | .yield y => y | .done y => y) hg
    exact ⟨heq, heq ▸ obody_lockInv hinv hf⟩
  · rw [← Array.toList_push]; exact ⟨x, k, n, htail⟩

/-! ### The payload and the geometry bridge -/

/-- **The payload: a live lock's target is never `Held`.** Eligibility was tested at
commitment (`checkPillarChoice`, Conformance.lean:713), rides the run because `pending`
only shrinks, and `eligible_iff_end` + `not_held_iff_elig` read the carried Boolean as
the model's `¬ Held` — at the current pending menu and, through `Held.mono`, at every
sub-menu the assembly serves. This is the wake trigger's Held disjunct dying by pure
proof for a `pillarHeldPre`-excluded slice. -/
theorem olockInv_not_held {t : Conformance.Trace} {r : OSt}
    {cp : Conformance.RecordedPillarChoice × Nat}
    (hinv : OLockInv t r) (hcp : cp ∈ oChoices r ++ oAband r)
    (hlive : (Conformance.pillarNext cp).isSome = true)
    {i : ℕ} (hi : (oW t).sliceOf.get? cp.1.target = some i)
    {sub : List ℕ} (hsub : ∀ j ∈ sub, j ∈ oPending r) :
    ¬ Held (extOf (SchemOf (t.blocks.map (oSh t)))) (SchemOf (t.blocks.map (oSh t)))
      (theSlices (SchemOf (t.blocks.map (oSh t)))) (sub.map (TofOf (oW t)))
      (TofOf (oW t) i) := by
  obtain ⟨-, i', hi', helig⟩ := hinv cp hcp hlive
  have hii : i' = i := by
    rw [hi] at hi'
    exact (Option.some.inj hi').symm
  subst hii
  have hilt : i' < (oW t).slices.size := mkWld_sliceOf_lt _ hi
  have hnh : ¬ Held (extOf (SchemOf (t.blocks.map (oSh t))))
      (SchemOf (t.blocks.map (oSh t))) (theSlices (SchemOf (t.blocks.map (oSh t))))
      ((oPending r).map (TofOf (oW t))) (TofOf (oW t) i') := by
    rw [not_held_iff_elig]
    exact (eligible_iff_end (t.blocks.map (oSh t)) i' (oPending r) hilt).mp helig
  intro hheld
  refine hnh (hheld.mono fun U hU => ?_)
  rw [List.mem_map] at hU ⊢
  obtain ⟨j, hj, rfl⟩ := hU
  exact ⟨j, hsub j hj, rfl⟩

/-- **The geometry bridge** — a live lock's rendered next cell refutes the owed-form
`Gates` of its target slice: the recorded commitment names one of the five shapes at
the target (validated at commitment, carried by `OLockInv`), every shape cell lies in
the target's own pillar box (`cells_mem_pillarBox`), and the target is a block of the
slice. So any `owed` instantiation containing the cell fails the pillar conjunct
wherever the cell is not standing — at `σ.scaf = ∅` in particular, which is every
state the block tier judges. This is what the serve-item assembly hands the narrowed
`wake`/`unseals` fields for a `pillarHeldPre`-excluded slice: the fields' owed-form
premise is FALSE there, so the obligation is vacuous, exactly as the checker's W/U
domains never contained the slice. -/
theorem lock_refutes_owed_gates {t : Conformance.Trace} {r : OSt}
    {cp : Conformance.RecordedPillarChoice × Nat}
    (hinv : OLockInv t r) (hcp : cp ∈ oChoices r ++ oAband r)
    {c : C3} (hnext : Conformance.pillarNext cp = some c)
    {i : ℕ} (hi : (oW t).sliceOf.get? cp.1.target = some i)
    {owedT : Finset Pos} (howed : toPos c ∈ owedT)
    {built scaf : Finset Pos} (hns : toPos c ∉ scaf) :
    ¬ Gates (SchemOf (t.blocks.map (oSh t))) built (TofOf (oW t) i) owedT scaf := by
  obtain ⟨⟨s, hts⟩, -⟩ := hinv cp hcp (by rw [hnext]; rfl)
  obtain ⟨hsm, hcells⟩ := traceShape_sound hts
  obtain ⟨S, hdir, -, hSc, -⟩ := shapes_sound cp.1.target hsm
  have hcmem : c ∈ cp.1.cells :=
    List.drop_subset _ _
      (List.mem_of_mem_head? (show (cp.1.cells.drop cp.2).head? = some c from hnext))
  have hcS : toPos c ∈ S.cells (toPos cp.1.target) := by
    rw [← hSc, hcells]
    exact List.mem_map.mpr ⟨c, hcmem, rfl⟩
  have hbT : toPos cp.1.target ∈ TofOf (oW t) i :=
    mem_TofOf.mpr (mkWld_sliceOf_mem _ hi)
  exact Gates.not_of_owed hbT howed (cells_mem_pillarBox hdir hcS) hns

/-! ## The no-strand guard: `strandReason` against `AccessibleFrom`

The order pass's P3: its output is exactly the second disjunct of both positional fields
of `Conforming`, so it is what `MenuReunion` was named for.

**The domain is Java's.** `strandReason` filters the sweep's list to IMPRINTABLE blocks
(`Conformance.imprintable` — a face-adjacent solid neighbor, `Planner.supportable`)
before judging anything, so the sweep's inclusion lemmas stay wide (`owedSweep_covers`
covers every unbuilt block) while the guard judges Java's registrable set;
`imprintable_iff` reads the filter into the model's `Imprintable`, and every conclusion
of this row is gated on it. The reflection is `AccessibleFrom` per accepted block — or
`FlatLeapAccess` for the acceptance the flat leap carries (`Navmesh.java:914`,
`claimNow`'s `c = w, cf = 0` certificate): landing ON a standable jump stance through
the corridor at the block's OWN plane is not an `AccessibleFrom` maneuver (its landing
sits one below the entry band), so the row concludes the disjunction.

**Six loops, and only one of them has an early return.** The five accumulating loops
(`planes` twice, `regions`, `exitPlane`, `L`) always `yield`, so they are `List.foldl` —
which means the bridge needs `ite_pure_yield` BEFORE `forIn_id_foldl`, and
`forIn_id_step'` strictly AFTER both, since `forIn_id_step'` is unconditional and will
otherwise claim every loop for `stepRun`. Three separate `simp only` calls in that order;
one call with all four lemmas renders the folds as scans and the `rfl` bridge dies. The
domain filter is a pure `List.filter`, not a loop; it rides the bridge as a `let`.

**Nothing is reflected that is not read.** The `planes` list never appears in a conclusion:
`srRegions_get` says every value the map holds is the `openRegion` of its own key
regardless of which keys were inserted, so `srOpenAt`'s soundness is independent of the
plane list. The other accumulators get one soundness lemma each, all of the same
shape — the fold either left the initial value alone or produced a witness.

**The four loosenesses, closed.** The landing column and the flood plane's sign close as
before (`escape_at_work` through the plus constraint and `Inv.openSky`; `hopen` at
`0 ≤ p`, every judged plane bounded by `habove`). The two that were named residues are
now tests the checker itself runs, per the imprintable-domain ruling (91,004 traces,
buckets unchanged, verdict lines byte-identical):

* **The exit scan is FLAT-ONLY** (`[s.y]`). A nontrivial scan exit is a climb-reachable
  stance whose own row floods to the exterior — realizable outright, nothing to assume
  (`srExit_climb`). What survives of the old `hexit` is one point-fact about the
  RETAINED guarantee arm alone: `ey` may sit one above its stance `es` (`checkCert`'s
  at-feet exit, the certificate's `bj` flag), which the guard cannot see — `hey` states
  it, per guard, with the raised form carrying `AccessibleFrom`'s three executability
  conditions; the certificate row is its supplier.
* **The corridor acceptance is STANCE-BACKED** (`corridorOpen`'s third conjunct), so the
  landing footing is the checker's own witness. Nothing of `hstand` survives.

The exit is threaded as an abstract plane `ep` with an abstract `openAt`, so `srTail_sound`
is stated once and instantiated twice — at the escape guarantee's plane `ey` and at the
scan's own maximum — and `hexit` is consulted only under a fired corridor or leap, which
is what bounds the plane. -/

abbrev SSt := MProd (Option (Option C3)) PUnit

/-- One `planes` insertion. -/
def srAddPlane (planes : List Int) (p : Int) : List Int :=
  if !planes.contains p then p :: planes else planes

/-- The guard's domain: the sweep's list filtered to imprintable blocks — Java's
registrable set. -/
def srDom (solid : Std.HashSet C3) (owed : List C3) : List C3 :=
  owed.filter (Conformance.imprintable solid)

/-- Every plane the guard floods at: the escape guarantee's, the FLAT row of every
climb-reachable stance, and every domain block's stance row and approach band (the
leap lands at `w.y`, the corridor enters at `w.y + 1`). -/
def srPlanes (R owed : List C3) (ey : Int) : List Int :=
  owed.foldl (fun planes w => [w.y, w.y + 1].foldl srAddPlane planes)
    (R.foldl (fun planes s => srAddPlane planes s.y) [ey])

/-- The plane → open-region map, as the fold of inserts that builds it. -/
def srRegions (sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int) (planes : List Int) :
    Std.HashMap Int (Std.HashSet Col) :=
  planes.foldl
    (fun regions p => regions.insert p (Conformance.openRegion sealing minX maxX minZ maxZ p)) ∅

/-- The guard's column test, with the missing-plane default. -/
def srOpenAt (regions : Std.HashMap Int (Std.HashSet Col)) (p : Int) (c : Col) : Bool :=
  ((regions.get? p).map (·.contains c)).getD false

/-- One stance's contribution to the exit plane: its own FLAT row. -/
def srExitStep (openAt : Int → Col → Bool) (exitPlane : Int) (s : C3) : Int :=
  if exitPlane < s.y && openAt s.y (s.x, s.z) then s.y else exitPlane

def srExit (openAt : Int → Col → Bool) (R : List C3) : Int :=
  R.foldl (srExitStep openAt) (-1000000)

/-- A work's approach corridor: its band at or below the exit plane, open at one of its
stance columns, and STANCE-BACKED — a standable stance to land for (the checker-side
conjunct that retired `hstand`). -/
def srCorridorOpen (solid : Std.HashSet C3) (openAt : Int → Col → Bool)
    (exitPlane : Int) (w : C3) : Bool :=
  w.y + 1 ≤ exitPlane &&
    ((w.x, w.z) :: Conformance.dirs.map fun d => (w.x + d.1, w.z + d.2)).any (openAt (w.y + 1)) &&
    (Conformance.stancesOf w).any (Conformance.canStand solid)

/-- The flat leap (`Navmesh.java:914`): the block's own jump stance is standable and the
corridor at the STANCE plane, in the block's own column, reaches the exterior at or
below the exit. -/
def srLeapOk (solid : Std.HashSet C3) (openAt : Int → Col → Bool)
    (exitPlane : Int) (w : C3) : Bool :=
  Conformance.canStand solid w && w.y ≤ exitPlane && openAt w.y (w.x, w.z)

/-- The reunion landings: everything climb-reachable from a standable stance of a domain
block with a stance-backed corridor, or from a flat-leap landing's own jump stance. -/
def srL (solid : Std.HashSet C3) (co lp : C3 → Bool) (owed : List C3) : Std.HashSet C3 :=
  owed.foldl (fun L l =>
    if co l then
      (Conformance.stancesOf l).foldl (fun L sl =>
        if Conformance.canStand solid sl && !L.contains sl then
          (Conformance.climbSet solid sl).toList.foldl (fun L r => L.insert r) L
        else L) L
    else if lp l then
      if !L.contains l then
        (Conformance.climbSet solid l).toList.foldl (fun L r => L.insert r) L
      else L
    else L) ∅

/-- The guard's verdict at a fixed exit plane — the shared join point of the escape
guarantee's two branches. -/
def srTail (solid : Std.HashSet C3) (R : Std.HashSet C3) (owed : List C3)
    (openAt : Int → Col → Bool) (exitPlane : Int) : Option C3 :=
  let co := srCorridorOpen solid openAt exitPlane
  let lp := srLeapOk solid openAt exitPlane
  let L := srL solid co lp owed
  match (stepRun (fun w (_ : SSt) =>
      if (!(Conformance.stancesOf w).any fun s => R.contains s || L.contains s) && !co w
          && !lp w then
        (.done ⟨some (some w), PUnit.unit⟩ : ForInStep SSt)
      else .yield ⟨none, PUnit.unit⟩) owed ⟨none, PUnit.unit⟩).fst with
  | none => none
  | some a => a

def srOpen (solid sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int) (perch : C3)
    (owed : List C3) (ey : Int) : Int → Col → Bool :=
  srOpenAt (srRegions sealing minX maxX minZ maxZ
    (srPlanes (Conformance.climbSet solid perch).toList owed ey))

/-- The exit plane the guard actually judges at: the scan's maximum, or the retained
escape guarantee when that is higher and its stance is still climb-reachable. -/
def srEP (solid sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (perch es : C3) (ey : Int) (owed : List C3) : Int :=
  if srExit (srOpen solid sealing minX maxX minZ maxZ perch owed ey)
        (Conformance.climbSet solid perch).toList < ey &&
      (Conformance.climbSet solid perch).contains es &&
      srOpen solid sealing minX maxX minZ maxZ perch owed ey ey (es.x, es.z) then ey
  else srExit (srOpen solid sealing minX maxX minZ maxZ perch owed ey)
    (Conformance.climbSet solid perch).toList

/-- **`strandReason` as a structural recursion.** The domain filter runs first; every
downstream structure sees only the filtered list. -/
def srRun (solid sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (perch es : C3) (ey : Int) (owedAll : List C3) : Option C3 :=
  if (srDom solid owedAll).isEmpty then none
  else if srExit (srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey)
        (Conformance.climbSet solid perch).toList < ey &&
      (Conformance.climbSet solid perch).contains es &&
      srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey ey
        (es.x, es.z) then
    srTail solid (Conformance.climbSet solid perch) (srDom solid owedAll)
      (srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey) ey
  else
    srTail solid (Conformance.climbSet solid perch) (srDom solid owedAll)
      (srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey)
      (srExit (srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey)
        (Conformance.climbSet solid perch).toList)

/-- The rendering is the checker. The three `simp only` calls are ordered on purpose; see
the section header. -/
theorem srRun_eq (solid sealing schem : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (perch es : C3) (ey : Int) (owed : List C3) :
    Conformance.strandReason solid sealing schem minX maxX minZ maxZ perch es ey owed
      = srRun solid sealing minX maxX minZ maxZ perch es ey owed := by
  unfold Conformance.strandReason srRun srDom srOpen srTail srL srExit srExitStep
    srRegions srPlanes srOpenAt srCorridorOpen srLeapOk
  simp only [Id.run, id_bind_eq]
  simp only [ite_pure_yield]
  simp only [forIn_id_foldl]
  simp only [forIn_id_step', id_pure_eq]
  rfl

/-- The final scan's body: the one loop here that returns early. -/
def srScanBody (R L : Std.HashSet C3) (co lp : C3 → Bool) (w : C3) : ForInStep SSt :=
  if (!(Conformance.stancesOf w).any fun s => R.contains s || L.contains s) && !co w
      && !lp w then
    .done ⟨some (some w), PUnit.unit⟩
  else .yield ⟨none, PUnit.unit⟩

theorem srTail_eq (solid : Std.HashSet C3) (R : Std.HashSet C3) (owed : List C3)
    (openAt : Int → Col → Bool) (exitPlane : Int) :
    srTail solid R owed openAt exitPlane =
      (match (stepRun (fun w (_ : SSt) =>
          srScanBody R
            (srL solid (srCorridorOpen solid openAt exitPlane)
              (srLeapOk solid openAt exitPlane) owed)
            (srCorridorOpen solid openAt exitPlane)
            (srLeapOk solid openAt exitPlane) w) owed ⟨none, PUnit.unit⟩).fst with
       | none => none
       | some a => a) := rfl

theorem srScan_res (R L : Std.HashSet C3) (co lp : C3 → Bool) :
    ∀ (l : List C3) (s : SSt), s.fst = none →
      (stepRun (fun w (_ : SSt) => srScanBody R L co lp w) l s).fst = none ∨
        ∃ w, (stepRun (fun w (_ : SSt) => srScanBody R L co lp w) l s).fst = some (some w) := by
  intro l
  induction l with
  | nil => intro s hs; exact Or.inl hs
  | cons a t ih =>
    intro s hs
    rw [stepRun]
    by_cases hc : (((!(Conformance.stancesOf a).any fun s' => R.contains s' || L.contains s') &&
        !co a) && !lp a) = true
    · simp only [srScanBody, if_pos hc]
      exact Or.inr ⟨a, rfl⟩
    · simp only [srScanBody, if_neg hc]
      exact ih ⟨none, PUnit.unit⟩ rfl

theorem srScan_pass (R L : Std.HashSet C3) (co lp : C3 → Bool) :
    ∀ (l : List C3) (s : SSt), s.fst = none →
      (stepRun (fun w (_ : SSt) => srScanBody R L co lp w) l s).fst = none →
      ∀ w ∈ l, ((Conformance.stancesOf w).any fun s' => R.contains s' || L.contains s') = true ∨
        co w = true ∨ lp w = true := by
  intro l
  induction l with
  | nil => intro s _ _ w hw; exact absurd hw List.not_mem_nil
  | cons a t ih =>
    intro s hs hrun w hw
    rw [stepRun] at hrun
    by_cases hc : (((!(Conformance.stancesOf a).any fun s' => R.contains s' || L.contains s') &&
        !co a) && !lp a) = true
    · rw [show srScanBody R L co lp a = .done ⟨some (some a), PUnit.unit⟩ from
        by simp only [srScanBody, if_pos hc]] at hrun
      exact absurd hrun (by simp)
    · rw [show srScanBody R L co lp a = .yield (⟨none, PUnit.unit⟩ : SSt) from
        by simp only [srScanBody, if_neg hc]] at hrun
      rcases List.mem_cons.mp hw with rfl | hw'
      · by_cases hA : ((Conformance.stancesOf w).any fun s' =>
            R.contains s' || L.contains s') = true
        · exact Or.inl hA
        · by_cases hB : co w = true
          · exact Or.inr (Or.inl hB)
          · by_cases hC : lp w = true
            · exact Or.inr (Or.inr hC)
            · exfalso
              apply hc
              rw [Bool.not_eq_true] at hA hB hC
              rw [hA, hB, hC]
              rfl
      · exact ih ⟨none, PUnit.unit⟩ rfl hrun w hw'

/-! ### The four accumulators, read for soundness -/

theorem srRegions_get (sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int) :
    ∀ (planes : List Int) (m : Std.HashMap Int (Std.HashSet Col)),
      (∀ p X, m.get? p = some X → X = Conformance.openRegion sealing minX maxX minZ maxZ p) →
      ∀ p X, (planes.foldl (fun regions p =>
          regions.insert p (Conformance.openRegion sealing minX maxX minZ maxZ p)) m).get? p
        = some X → X = Conformance.openRegion sealing minX maxX minZ maxZ p := by
  intro planes
  induction planes with
  | nil => intro m hm p X h; exact hm p X h
  | cons a t ih =>
    intro m hm p X h
    refine ih _ (fun p' X' h' => ?_) p X h
    rw [Std.HashMap.get?_insert] at h'
    split at h'
    · have hpa : a = p' := by simpa using (by assumption : (a == p') = true)
      subst hpa
      injection h' with h'
      exact h'.symm
    · exact hm p' X' h'

/-- Whatever plane list was built, a positive column test is a column of that plane's own
open region. -/
theorem srOpenAt_sound (sealing : Std.HashSet C3) (minX maxX minZ maxZ : Int)
    (planes : List Int) (p : Int) (c : Col)
    (h : srOpenAt (srRegions sealing minX maxX minZ maxZ planes) p c = true) :
    (Conformance.openRegion sealing minX maxX minZ maxZ p).contains c = true := by
  simp only [srOpenAt, Option.getD_eq_iff, Option.map_eq_some_iff] at h
  rcases h with ⟨X, hX, hc⟩ | ⟨-, hbad⟩
  · rw [srRegions_get sealing minX maxX minZ maxZ planes ∅ (fun p X h => by simp at h) p X hX]
      at hc
    exact hc
  · exact absurd hbad (by simp)

theorem srInsertFold_sound : ∀ (l : List C3) (L : Std.HashSet C3) (s : C3),
    (l.foldl (fun L r => L.insert r) L).contains s = true → L.contains s = true ∨ s ∈ l := by
  intro l
  induction l with
  | nil => intro L s h; exact Or.inl h
  | cons a t ih =>
    intro L s h
    rcases ih (L.insert a) s h with h1 | h1
    · rw [Std.HashSet.contains_insert] at h1
      rcases Bool.or_eq_true .. |>.mp h1 with h2 | h2
      · exact Or.inr (List.mem_cons.mpr (Or.inl (show a = s by simpa using h2).symm))
      · exact Or.inl h2
    · exact Or.inr (List.mem_cons_of_mem _ h1)

theorem srStanceFold_sound (solid : Std.HashSet C3) : ∀ (sts : List C3)
    (L : Std.HashSet C3) (s : C3),
    (sts.foldl (fun L sl =>
      if Conformance.canStand solid sl && !L.contains sl then
        (Conformance.climbSet solid sl).toList.foldl (fun L r => L.insert r) L
      else L) L).contains s = true →
    L.contains s = true ∨ ∃ sl ∈ sts, Conformance.canStand solid sl = true ∧
      (Conformance.climbSet solid sl).contains s = true := by
  intro sts
  induction sts with
  | nil => intro L s h; exact Or.inl h
  | cons a t ih =>
    intro L s h
    by_cases hc : (Conformance.canStand solid a && !L.contains a) = true
    · rw [List.foldl_cons, if_pos hc] at h
      rcases ih _ s h with h1 | ⟨sl, hsl, hst, hcl⟩
      · rcases srInsertFold_sound _ L s h1 with h2 | h2
        · exact Or.inl h2
        · exact Or.inr ⟨a, List.mem_cons_self, (Bool.and_eq_true .. |>.mp hc).1,
            by simpa using h2⟩
      · exact Or.inr ⟨sl, List.mem_cons_of_mem _ hsl, hst, hcl⟩
    · rw [List.foldl_cons, if_neg hc] at h
      rcases ih L s h with h1 | ⟨sl, hsl, hst, hcl⟩
      · exact Or.inl h1
      · exact Or.inr ⟨sl, List.mem_cons_of_mem _ hsl, hst, hcl⟩

theorem srL_fold_sound (solid : Std.HashSet C3) (co lp : C3 → Bool) : ∀ (owed : List C3)
    (L : Std.HashSet C3) (s : C3),
    (owed.foldl (fun L l =>
      if co l then
        (Conformance.stancesOf l).foldl (fun L sl =>
          if Conformance.canStand solid sl && !L.contains sl then
            (Conformance.climbSet solid sl).toList.foldl (fun L r => L.insert r) L
          else L) L
      else if lp l then
        if !L.contains l then
          (Conformance.climbSet solid l).toList.foldl (fun L r => L.insert r) L
        else L
      else L) L).contains s = true →
    L.contains s = true ∨
      (∃ l ∈ owed, co l = true ∧ ∃ sl ∈ Conformance.stancesOf l,
        Conformance.canStand solid sl = true ∧
        (Conformance.climbSet solid sl).contains s = true) ∨
      ∃ l ∈ owed, lp l = true ∧ (Conformance.climbSet solid l).contains s = true := by
  intro owed
  induction owed with
  | nil => intro L s h; exact Or.inl h
  | cons a t ih =>
    intro L s h
    by_cases hc : co a = true
    · rw [List.foldl_cons, if_pos hc] at h
      rcases ih _ s h with h1 | ⟨l, hl, hco, hrest⟩ | ⟨l, hl, hlp, hcl⟩
      · rcases srStanceFold_sound solid _ L s h1 with h2 | ⟨sl, hsl, hst, hcl⟩
        · exact Or.inl h2
        · exact Or.inr (Or.inl ⟨a, List.mem_cons_self, hc, sl, hsl, hst, hcl⟩)
      · exact Or.inr (Or.inl ⟨l, List.mem_cons_of_mem _ hl, hco, hrest⟩)
      · exact Or.inr (Or.inr ⟨l, List.mem_cons_of_mem _ hl, hlp, hcl⟩)
    · by_cases hl2 : lp a = true
      · rw [List.foldl_cons, if_neg hc, if_pos hl2] at h
        by_cases hm : (!L.contains a) = true
        · rw [if_pos hm] at h
          rcases ih _ s h with h1 | ⟨l, hl, hco, hrest⟩ | ⟨l, hl, hlp, hcl⟩
          · rcases srInsertFold_sound _ L s h1 with h2 | h2
            · exact Or.inl h2
            · exact Or.inr (Or.inr ⟨a, List.mem_cons_self, hl2, by simpa using h2⟩)
          · exact Or.inr (Or.inl ⟨l, List.mem_cons_of_mem _ hl, hco, hrest⟩)
          · exact Or.inr (Or.inr ⟨l, List.mem_cons_of_mem _ hl, hlp, hcl⟩)
        · rw [if_neg hm] at h
          rcases ih L s h with h1 | ⟨l, hl, hco, hrest⟩ | ⟨l, hl, hlp, hcl⟩
          · exact Or.inl h1
          · exact Or.inr (Or.inl ⟨l, List.mem_cons_of_mem _ hl, hco, hrest⟩)
          · exact Or.inr (Or.inr ⟨l, List.mem_cons_of_mem _ hl, hlp, hcl⟩)
      · rw [List.foldl_cons, if_neg hc, if_neg hl2] at h
        rcases ih L s h with h1 | ⟨l, hl, hco, hrest⟩ | ⟨l, hl, hlp, hcl⟩
        · exact Or.inl h1
        · exact Or.inr (Or.inl ⟨l, List.mem_cons_of_mem _ hl, hco, hrest⟩)
        · exact Or.inr (Or.inr ⟨l, List.mem_cons_of_mem _ hl, hlp, hcl⟩)

/-- A reunion landing came from a domain block with a stance-backed corridor and a
standable stance, or from a flat-leap landing's own standable jump stance. -/
theorem srL_sound (solid : Std.HashSet C3) (co lp : C3 → Bool) (owed : List C3) (s : C3)
    (h : (srL solid co lp owed).contains s = true) :
    (∃ l ∈ owed, co l = true ∧ ∃ sl ∈ Conformance.stancesOf l,
      Conformance.canStand solid sl = true ∧
      (Conformance.climbSet solid sl).contains s = true) ∨
    ∃ l ∈ owed, lp l = true ∧ (Conformance.climbSet solid l).contains s = true := by
  rcases srL_fold_sound solid co lp owed ∅ s h with h1 | h1 | h1
  · exact absurd h1 (by simp)
  · exact Or.inl h1
  · exact Or.inr h1

theorem srExitStep_sound (openAt : Int → Col → Bool) (e : Int) (s : C3) :
    srExitStep openAt e s = e ∨
      (srExitStep openAt e s = s.y ∧ openAt s.y (s.x, s.z) = true) := by
  simp only [srExitStep]
  by_cases h1 : (decide (e < s.y) && openAt s.y (s.x, s.z)) = true
  · rw [if_pos h1]; exact Or.inr ⟨rfl, (Bool.and_eq_true .. |>.mp h1).2⟩
  · rw [if_neg h1]; exact Or.inl rfl

theorem srExit_fold_sound (openAt : Int → Col → Bool) : ∀ (R : List C3) (e0 : Int),
    R.foldl (srExitStep openAt) e0 = e0 ∨
      ∃ s ∈ R, R.foldl (srExitStep openAt) e0 = s.y ∧
        openAt (R.foldl (srExitStep openAt) e0) (s.x, s.z) = true := by
  intro R
  induction R with
  | nil => intro e0; exact Or.inl rfl
  | cons a t ih =>
    intro e0
    rw [List.foldl_cons]
    rcases ih (srExitStep openAt e0 a) with h1 | ⟨s, hs, hpl, hop⟩
    · rw [h1]
      rcases srExitStep_sound openAt e0 a with h2 | ⟨hpl, hop⟩
      · exact Or.inl h2
      · exact Or.inr ⟨a, List.mem_cons_self, hpl, by rw [hpl]; exact hop⟩
    · exact Or.inr ⟨s, List.mem_cons_of_mem _ hs, hpl, hop⟩

/-- A nontrivial exit plane is some climb-reachable stance's own FLAT row, open to the
exterior there. -/
theorem srExit_sound (openAt : Int → Col → Bool) (R : List C3)
    (hne : (-1000000 : Int) < srExit openAt R) :
    ∃ s ∈ R, srExit openAt R = s.y ∧
      openAt (srExit openAt R) (s.x, s.z) = true := by
  rcases srExit_fold_sound openAt R (-1000000) with h1 | h1
  · rw [srExit] at hne; omega
  · exact h1

/-! ### The model side -/

/-- `stancesOf` is `workStance`: the jump stance and the four cardinal perches. -/
theorem workStance_of_mem {w s : C3} (h : s ∈ Conformance.stancesOf w) :
    workStance (toPos w) (toPos s) := by
  simp only [Conformance.stancesOf, List.mem_cons, List.mem_map] at h
  rcases h with rfl | ⟨d, hd, rfl⟩
  · exact Or.inl rfl
  · refine Or.inr ⟨d, by rwa [dirs_eq] at hd, ?_⟩
    apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.side, Pos.up]

/-- The executable domain filter is the model's `Imprintable`. -/
theorem imprintable_iff {solid : Std.HashSet C3} {σ : State}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c)) (w : C3) :
    Conformance.imprintable solid w = true ↔ Imprintable σ (toPos w) := by
  have hup : toPos (Conformance.MC3 w 0 1 0) = (toPos w).up := by
    apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.up]
  have hdown : toPos (Conformance.MC3 w 0 (-1) 0) = (toPos w).down := by
    apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.down] <;> omega
  have hside : ∀ dx dz : Int, toPos (Conformance.MC3 w dx 0 dz) = (toPos w).side (dx, dz) := by
    intro dx dz
    apply Pos.ext <;> simp [toPos, Conformance.MC3, Pos.side]
  constructor
  · intro h
    simp only [Conformance.imprintable, List.any_eq_true] at h
    obtain ⟨c, hc, hcs⟩ := h
    have hsol := (hsolid c).mp hcs
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
    rcases hc with rfl | rfl | rfl | rfl | rfl | rfl
    · exact Or.inr (Or.inr ⟨(1, 0), by simp [dirs], by rwa [hside 1 0] at hsol⟩)
    · exact Or.inr (Or.inr ⟨(-1, 0), by simp [dirs], by rwa [hside (-1) 0] at hsol⟩)
    · exact Or.inr (Or.inr ⟨(0, 1), by simp [dirs], by rwa [hside 0 1] at hsol⟩)
    · exact Or.inr (Or.inr ⟨(0, -1), by simp [dirs], by rwa [hside 0 (-1)] at hsol⟩)
    · exact Or.inr (Or.inl (by rwa [hup] at hsol))
    · exact Or.inl (by rwa [hdown] at hsol)
  · intro h
    simp only [Conformance.imprintable, List.any_eq_true]
    rcases h with h | h | ⟨d, hd, h⟩
    · exact ⟨Conformance.MC3 w 0 (-1) 0, by simp, (hsolid _).mpr (by rwa [hdown])⟩
    · exact ⟨Conformance.MC3 w 0 1 0, by simp, (hsolid _).mpr (by rwa [hup])⟩
    · simp only [dirs, List.mem_cons, List.not_mem_nil, or_false] at hd
      rcases hd with rfl | rfl | rfl | rfl
      · exact ⟨Conformance.MC3 w 1 0 0, by simp, (hsolid _).mpr (by rwa [hside 1 0])⟩
      · exact ⟨Conformance.MC3 w (-1) 0 0, by simp, (hsolid _).mpr (by rwa [hside (-1) 0])⟩
      · exact ⟨Conformance.MC3 w 0 0 1, by simp, (hsolid _).mpr (by rwa [hside 0 1])⟩
      · exact ⟨Conformance.MC3 w 0 0 (-1), by simp, (hsolid _).mpr (by rwa [hside 0 (-1)])⟩

/-- **The landing column, closed.** An escape at a cardinal neighbour of an unbuilt
schematic block's column is an escape at the block's own column — `Escape.step` plus
`Inv.openSky` at the two cells over the block. -/
theorem escape_at_work {Ext : ℤ × ℤ → Prop} {cells : Array C3} {σ : State}
    (habove : ∀ p ∈ SchemOf cells, 0 ≤ p.y) (hI : Inv (SchemOf cells) σ)
    {l : C3} (hlm : toPos l ∈ SchemOf cells) (hlu : toPos l ∉ σ.built)
    {c : Col} (hc : Escape Ext σ (l.y + 1) c) (hadj : c = (l.x, l.z) ∨ colAdj c (l.x, l.z)) :
    Escape Ext σ (l.y + 1) (l.x, l.z) := by
  rcases hadj with rfl | hadj
  · exact hc
  have hsky := hI.openSky habove (toPos l) hlm hlu
  have h1 : ¬ σ.solid (toPos l).up := hsky _ ⟨toPos l, Or.inl rfl, Or.inl rfl⟩
  have h2 : ¬ σ.solid (toPos l).up.up := hsky _ ⟨toPos l, Or.inl rfl, Or.inr rfl⟩
  have hy : 0 ≤ l.y := habove _ hlm
  refine hc.step hadj ⟨by omega, ?_, ?_⟩
  · intro hb
    exact h1 (Or.inr (Or.inl (by simpa [colPos, toPos, Pos.up] using hb)))
  · intro hb
    exact h2 (Or.inr (Or.inl (by
      simpa [colPos, toPos, Pos.up, show l.y + 1 + 1 = l.y + 1 + 1 from rfl] using hb)))

/-- **The guard's verdict at a fixed exit plane, per domain block:** `AccessibleFrom`, or
the flat leap's maneuver shape (`FlatLeapAccess`). `hexit` is consulted only under a
fired corridor or leap, which is what bounds the plane; the corridor's landing footing
is the checker's own stance conjunct. -/
theorem srTail_sound {Ext : ℤ × ℤ → Prop} (cells : Array C3) {solid : Std.HashSet C3}
    {σ : State} {perch : C3} {owed : List C3} {openAt : Int → Col → Bool} {ep : Int}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hperch : Conformance.canStand solid perch = true)
    (habove : ∀ p ∈ SchemOf cells, 0 ≤ p.y) (hI : Inv (SchemOf cells) σ)
    (howed : ∀ w ∈ owed, toPos w ∈ SchemOf cells ∧ toPos w ∉ σ.built)
    (hopen : ∀ (p : Int) (c : Col), 0 ≤ p → openAt p c = true → Escape Ext σ p c)
    (hexit : (∃ l ∈ owed, srCorridorOpen solid openAt ep l = true ∨
        srLeapOk solid openAt ep l = true) →
      ∃ e, Climb σ (toPos perch) e ∧
        (ep = e.y ∨ (ep = e.y + 1 ∧ e ∉ SchemOf cells ∧ ¬ σ.solid e.up.up ∧
          ∀ q ∈ SchemOf cells, gateBox e q → q ∈ σ.built)) ∧
        Escape Ext σ ep e.col)
    (h : srTail solid (Conformance.climbSet solid perch) owed openAt ep = none) :
    ∀ w ∈ owed, AccessibleFrom Ext (SchemOf cells) σ
        {q | q ∈ SchemOf cells ∧ q ∉ σ.built} (toPos perch) (toPos w) ∨
      FlatLeapAccess Ext (SchemOf cells) σ
        {q | q ∈ SchemOf cells ∧ q ∉ σ.built} (toPos perch) (toPos w) := by
  rw [srTail_eq] at h
  have hrun : (stepRun (fun w (_ : SSt) =>
      srScanBody (Conformance.climbSet solid perch)
        (srL solid (srCorridorOpen solid openAt ep) (srLeapOk solid openAt ep) owed)
        (srCorridorOpen solid openAt ep) (srLeapOk solid openAt ep) w) owed
      ⟨none, PUnit.unit⟩).fst = none := by
    rcases srScan_res (Conformance.climbSet solid perch)
      (srL solid (srCorridorOpen solid openAt ep) (srLeapOk solid openAt ep) owed)
      (srCorridorOpen solid openAt ep) (srLeapOk solid openAt ep) owed
      ⟨none, PUnit.unit⟩ rfl with h1 | ⟨w, hw⟩
    · exact h1
    · rw [hw] at h; exact absurd h (by simp)
  have hdisj := srScan_pass (Conformance.climbSet solid perch)
    (srL solid (srCorridorOpen solid openAt ep) (srLeapOk solid openAt ep) owed)
    (srCorridorOpen solid openAt ep) (srLeapOk solid openAt ep) owed
    ⟨none, PUnit.unit⟩ rfl hrun
  -- corridor facts: band at or below the exit, escape at the block's own column, and
  -- the checker's own standable stance
  have hcorr : ∀ l ∈ owed, srCorridorOpen solid openAt ep l = true →
      (l.y + 1 ≤ ep ∧ Escape Ext σ (l.y + 1) (l.x, l.z)) ∧
        ∃ sl ∈ Conformance.stancesOf l, Conformance.canStand solid sl = true := by
    intro l hl hco
    obtain ⟨h12, hstance⟩ := Bool.and_eq_true .. |>.mp hco
    obtain ⟨hle, hany⟩ := Bool.and_eq_true .. |>.mp h12
    refine ⟨⟨by simpa using hle, ?_⟩, List.any_eq_true.mp hstance⟩
    obtain ⟨c, hcm, hcop⟩ := List.any_eq_true.mp hany
    refine escape_at_work habove hI (howed l hl).1 (howed l hl).2
      (hopen _ _ (by have hy : (0 : Int) ≤ l.y := habove _ (howed l hl).1; omega) hcop) ?_
    rcases List.mem_cons.mp hcm with rfl | hcm
    · exact Or.inl rfl
    · obtain ⟨d, hd, rfl⟩ := List.mem_map.mp hcm
      exact Or.inr (colAdj_symm ⟨d, by rwa [dirs_eq] at hd, rfl⟩)
  -- leap facts: stance plane at or below the exit, escape at the stance plane in the
  -- block's own column, the jump stance standable
  have hleap : ∀ l ∈ owed, srLeapOk solid openAt ep l = true →
      l.y ≤ ep ∧ Escape Ext σ l.y (l.x, l.z) ∧
        Conformance.canStand solid l = true := by
    intro l hl hlp
    obtain ⟨h12, hop⟩ := Bool.and_eq_true .. |>.mp hlp
    obtain ⟨hst, hle⟩ := Bool.and_eq_true .. |>.mp h12
    exact ⟨by simpa using hle, hopen _ _ (habove _ (howed l hl).1) hop, hst⟩
  intro w hw
  rcases hdisj w hw with hA | hC | hLp
  · obtain ⟨s, hs, hsRL⟩ := List.any_eq_true.mp hA
    rcases Bool.or_eq_true .. |>.mp hsRL with hR | hL
    · exact Or.inl (Or.inl ⟨toPos s, workStance_of_mem hs,
        (climbSet_iff hsolid hperch s).mp hR⟩)
    · rcases srL_sound solid _ _ owed s hL with
        ⟨l, hl, hco, sl, hsl, hst, hcl⟩ | ⟨l, hl, hlp, hcl⟩
      · obtain ⟨e, hce, hpl, hesc⟩ := hexit ⟨l, hl, Or.inl hco⟩
        obtain ⟨⟨hle, hescl⟩, -⟩ := hcorr l hl hco
        exact Or.inl (Or.inr ⟨e, ep, hce, hpl, hesc, toPos l,
          ⟨(howed l hl).1, (howed l hl).2⟩,
          by simpa using hle, hescl, toPos sl, toPos s, workStance_of_mem hsl,
          (canStand_iff sl hsolid).mp hst, workStance_of_mem hs,
          (climbSet_iff hsolid hst s).mp hcl⟩)
      · obtain ⟨e, hce, hpl, hesc⟩ := hexit ⟨l, hl, Or.inr hlp⟩
        obtain ⟨hle, hescl, hstl⟩ := hleap l hl hlp
        exact Or.inr ⟨e, ep, hce, hpl, hesc, toPos l,
          ⟨(howed l hl).1, (howed l hl).2⟩,
          by simpa using hle, hescl, (canStand_iff l hsolid).mp hstl,
          toPos s, workStance_of_mem hs, (climbSet_iff hsolid hstl s).mp hcl⟩
  · obtain ⟨e, hce, hpl, hesc⟩ := hexit ⟨w, hw, Or.inl hC⟩
    obtain ⟨⟨hle, hescw⟩, sl, hsl, hst⟩ := hcorr w hw hC
    exact Or.inl (Or.inr ⟨e, ep, hce, hpl, hesc, toPos w,
      ⟨(howed w hw).1, (howed w hw).2⟩,
      by simpa using hle, hescw, toPos sl, toPos sl, workStance_of_mem hsl,
      (canStand_iff sl hsolid).mp hst, workStance_of_mem hsl, .refl⟩)
  · obtain ⟨e, hce, hpl, hesc⟩ := hexit ⟨w, hw, Or.inr hLp⟩
    obtain ⟨hle, hescw, hstw⟩ := hleap w hw hLp
    exact Or.inr ⟨e, ep, hce, hpl, hesc, toPos w,
      ⟨(howed w hw).1, (howed w hw).2⟩,
      by simpa using hle, hescw, (canStand_iff w hsolid).mp hstw,
      toPos w, Or.inl rfl, .refl⟩

/-- A nontrivial FLAT scan exit is realizable outright: the stance is climb-reachable and
its own row floods to the exterior — nothing is left to assume. -/
theorem srExit_climb {Ext : ℤ × ℤ → Prop} {solid : Std.HashSet C3} {σ : State} {perch : C3}
    {openAt : Int → Col → Bool}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hperch : Conformance.canStand solid perch = true)
    (hopen : ∀ (p : Int) (c : Col), 0 ≤ p → openAt p c = true → Escape Ext σ p c)
    (hep : 0 ≤ srExit openAt (Conformance.climbSet solid perch).toList)
    (hne : (-1000000 : Int) < srExit openAt (Conformance.climbSet solid perch).toList) :
    ∃ e, Climb σ (toPos perch) e ∧
      srExit openAt (Conformance.climbSet solid perch).toList = e.y ∧
      Escape Ext σ (srExit openAt (Conformance.climbSet solid perch).toList) e.col := by
  obtain ⟨s, hs, hpl, hop⟩ := srExit_sound openAt _ hne
  refine ⟨toPos s, (climbSet_iff hsolid hperch s).mp (by simpa using hs), hpl, ?_⟩
  exact hopen _ _ hep hop

/-- **The no-strand guard is the model's anchored accessibility over Java's domain.**
The verdict covers exactly the imprintable owed blocks, and each accepted block is
`AccessibleFrom` the perch or reachable by the flat leap's maneuver (`FlatLeapAccess`).
One hypothesis survives of the retired residue pair: `hey`, the retained escape
guarantee's plane fact — `ey` is its stance's own row, or one above with the at-feet
jump's three executability conditions — which `checkCert` verifies and the guard cannot
see. The scan's own exit needs nothing (`srExit_climb`), and the corridor's landing
footing is the checker's own stance conjunct. -/
theorem strandReason_sound {Ext : ℤ × ℤ → Prop} (cells : Array C3)
    {solid sealing schem : Std.HashSet C3} {σ : State} {minX maxX minZ maxZ : ℤ}
    {perch es : C3} {ey : ℤ} {owedAll : List C3}
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hseal : ∀ (c : Col) (yy : ℤ), 0 ≤ yy →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (hring : ∀ c : Col, RingExt (minX - 3) (maxX + 3) (minZ - 3) (maxZ + 3) c → Ext c)
    (hperch : Conformance.canStand solid perch = true)
    (habove : ∀ p ∈ SchemOf cells, 0 ≤ p.y) (hI : Inv (SchemOf cells) σ)
    (howed : ∀ w ∈ owedAll, toPos w ∈ SchemOf cells ∧ toPos w ∉ σ.built)
    (hey : (Conformance.climbSet solid perch).contains es = true →
      ey = es.y ∨ (ey = es.y + 1 ∧ toPos es ∉ SchemOf cells ∧
        ¬ σ.solid (toPos es).up.up ∧
        ∀ q ∈ SchemOf cells, gateBox (toPos es) q → q ∈ σ.built))
    (h : Conformance.strandReason solid sealing schem minX maxX minZ maxZ perch es ey
      owedAll = none) :
    ∀ w ∈ owedAll, Conformance.imprintable solid w = true →
      AccessibleFrom Ext (SchemOf cells) σ
        {q | q ∈ SchemOf cells ∧ q ∉ σ.built} (toPos perch) (toPos w) ∨
      FlatLeapAccess Ext (SchemOf cells) σ
        {q | q ∈ SchemOf cells ∧ q ∉ σ.built} (toPos perch) (toPos w) := by
  have hdom : ∀ w ∈ srDom solid owedAll, toPos w ∈ SchemOf cells ∧ toPos w ∉ σ.built :=
    fun w hw => howed w (List.mem_filter.mp hw).1
  have hopen : ∀ (p : Int) (c : Col), 0 ≤ p →
      srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey p c = true →
      Escape Ext σ p c := by
    intro p c hp hc
    exact escape_extMono hring (openRegion_sound hp
      (fun c yy hg => hseal c yy (by rcases hg with rfl | rfl <;> omega)) c
      (srOpenAt_sound sealing minX maxX minZ maxZ _ p c hc))
  rw [srRun_eq] at h
  unfold srRun at h
  suffices hsuff : ∀ w ∈ srDom solid owedAll,
      AccessibleFrom Ext (SchemOf cells) σ
        {q | q ∈ SchemOf cells ∧ q ∉ σ.built} (toPos perch) (toPos w) ∨
      FlatLeapAccess Ext (SchemOf cells) σ
        {q | q ∈ SchemOf cells ∧ q ∉ σ.built} (toPos perch) (toPos w) by
    intro w hw himp
    exact hsuff w (List.mem_filter.mpr ⟨hw, himp⟩)
  by_cases he : (srDom solid owedAll).isEmpty = true
  · intro w hw
    rw [List.isEmpty_iff.mp he] at hw
    exact absurd hw List.not_mem_nil
  rw [if_neg he] at h
  by_cases hc : (decide (srExit
        (srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey)
        (Conformance.climbSet solid perch).toList < ey) &&
      (Conformance.climbSet solid perch).contains es &&
      srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey ey
        (es.x, es.z)) = true
  · rw [if_pos hc] at h
    refine srTail_sound cells hsolid hperch habove hI hdom hopen ?_ h
    rintro ⟨l, hl, hfired⟩
    have h1 := Bool.and_eq_true .. |>.mp hc
    have h2 := Bool.and_eq_true .. |>.mp h1.1
    have hclimb : Climb σ (toPos perch) (toPos es) :=
      (climbSet_iff hsolid hperch es).mp h2.2
    have hly : (0 : Int) ≤ l.y := habove _ (hdom l hl).1
    have hy0 : (0 : Int) ≤ ey := by
      rcases hfired with hco | hlp
      · have hb := (Bool.and_eq_true .. |>.mp ((Bool.and_eq_true .. |>.mp hco).1)).1
        have := of_decide_eq_true hb
        omega
      · have hb := (Bool.and_eq_true .. |>.mp ((Bool.and_eq_true .. |>.mp hlp).1)).2
        have := of_decide_eq_true hb
        omega
    refine ⟨toPos es, hclimb, ?_, hopen _ _ hy0 h1.2⟩
    rcases hey h2.2 with hflat | ⟨hpl, hns, hh, hg⟩
    · exact Or.inl hflat
    · exact Or.inr ⟨hpl, hns, hh, hg⟩
  · rw [if_neg hc] at h
    refine srTail_sound cells hsolid hperch habove hI hdom hopen ?_ h
    rintro ⟨l, hl, hfired⟩
    have hly : (0 : Int) ≤ l.y := habove _ (hdom l hl).1
    have hy0 : (0 : Int) ≤ srExit
        (srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey)
        (Conformance.climbSet solid perch).toList := by
      rcases hfired with hco | hlp
      · have hb := (Bool.and_eq_true .. |>.mp ((Bool.and_eq_true .. |>.mp hco).1)).1
        have := of_decide_eq_true hb
        omega
      · have hb := (Bool.and_eq_true .. |>.mp ((Bool.and_eq_true .. |>.mp hlp).1)).2
        have := of_decide_eq_true hb
        omega
    have hne : (-1000000 : Int) < srExit
        (srOpen solid sealing minX maxX minZ maxZ perch (srDom solid owedAll) ey)
        (Conformance.climbSet solid perch).toList := by omega
    obtain ⟨e, hce, hpl, hesc⟩ := srExit_climb hsolid hperch hopen hy0 hne
    exact ⟨e, hce, Or.inl hpl, hesc⟩

/-! ## Adjudication: `javaGatesOk`, landed — the guard's domain is Java's

`Data.javaGatesOk`'s docstring calls itself a PHASE-2 ADJUDICATION POINT and asks the
reflection phase to decide whether the model demands the wider per-cell domain. The ruling:
the MODEL carries Java's slice-granular unlock. `SealedOn` quantifies over the whole gate
box — some pending, begun slice owns a schematic gate cell of `T'` — so the guard's
`¬ SealedOn` premise exempts exactly the slices `SliceManager` still counts in
`gatesRemaining`, and the checker's pair `!D.sealed && D.javaGatesOk` reads that exemption
exactly at a `gatesOk`-true slice (`not_sealedOn_iff_checker` below).

**The split, as it lands.** `javaGatesOk` fails for slice `T'` when some schematic cell `q`
of some block `b ∈ T'`'s gate box is owned by a pending slice `g ≠ T'`.

* Under `gatesOk` — the guard domain's own first conjunct — that cell is BUILT, so its
  owner is `Begun`: a `SealedOn` witness (`sealedOn_of_gate_owner`; the own-column
  instance is `sealedOn_of_own_column_gate`).
* Conversely a `SealedOn` witness's cell is schematic and pending-owned, so `javaGatesOk`
  is false at `T'` — the registry names the owner (`mkWld_sliceOf_complete`; the slicer's
  components are disjoint, so a cell's writer is unique).
* The checker's `sealed` conjunct is the own-column arm (`sealed_iff` at `SealedOnCol`),
  subsumed by the wide form (`SealedOnCol.toSealedOn`); `plus_side_gate_forces_own` pins
  where the plus-side arm genuinely exceeds it: only where the block overhangs
  (the own-column cell at that depth is not schematic).

**What this settles.** `owedReady`'s gate conjuncts are the model guard's domain in BOTH
polarities: soundness (an admitted slice is in the model's domain) and completeness (every
slice of the model's domain is admitted — the direction the owed sweep reads, and
`replay_menu`'s first blocker, now closed at the predicate level). The two cantilever
traces that separated the per-cell reading from Java's are model-conformant through the
seal arm: the plus-side gate cell's owner is begun and pending across the window, the
dependent rides `deliv`'s `SealedOn` disjunct, and its debt comes due at the owner's
completion, where `braid_frontier`'s unseal serves it with the shape footed on the witness
cell — `diag1`/`diag2` for a plus-side column, exactly `Planner.diagonalPillar`, whose
support must be a block of the just-completed slice. -/

/-- **A pending owner of a built gate cell seals** — the wide form, at any witness cell of
the box. This is the checker-to-model direction of the domain equivalence: a slice
`javaGatesOk` excludes at a `gatesOk`-true state is one the model's guard already
exempts. -/
theorem sealedOn_of_gate_owner {σ : State} {remaining : List (Finset Pos)}
    {T' g : Finset Pos} (hg : g ∈ remaining) (hne : g ≠ T')
    {b : Pos} (hb : b ∈ T') {q : Pos} (hgq : gateBox b q)
    (hqg : q ∈ g) (hqb : q ∈ σ.built) : SealedOn σ remaining T' :=
  ⟨g, hg, hne, ⟨q, hqg, hqb⟩, b, hb, q, hqg, hgq⟩

/-- The own-column instance: a built schematic cell one or two directly beneath a block
of `T'`, owned by another pending slice — the checker's `sealed` witness, read into the
wide seal. -/
theorem sealedOn_of_own_column_gate {σ : State} {remaining : List (Finset Pos)}
    {T' g : Finset Pos} (hg : g ∈ remaining) (hne : g ≠ T')
    {b : Pos} (hb : b ∈ T') {q : Pos} (hq : q = b.down ∨ q = b.down.down)
    (hqg : q ∈ g) (hqb : q ∈ σ.built) : SealedOn σ remaining T' := by
  rcases hq with rfl | rfl
  · exact sealedOn_of_gate_owner hg hne hb (gateBox_down b) hqg hqb
  · exact sealedOn_of_gate_owner hg hne hb (gateBox_downDown b) hqg hqb

/-- **The domain equivalence.** At a `gatesOk`-true slice, the checker's pair
`!sealed && javaGatesOk` is exactly the model's `¬ SealedOn` — Java's
`gatesRemaining == 0`, read off the state. Forward: a wide seal witness's cell is
schematic and pending-owned, so `javaGatesOk` is false (`mkWld_sliceOf_complete` names
the owner). Backward: `sealed` would give the own-column arm (`sealed_iff`,
`SealedOnCol.toSealedOn`), and a `javaGatesOk` failure gives a pending owner of a gate
cell that `gatesOk` has already built, hence begun (`sealedOn_of_gate_owner`). This is
what makes `owedReady`'s gate conjuncts the model guard's domain in both polarities. -/
theorem not_sealedOn_iff_checker {cells : Array C3} {D : Data} {σ : State}
    {begun : Std.HashSet Nat} {built : Std.HashSet C3} {i : Nat} {pending : List Nat}
    {Tof : Nat → Finset Pos} {schematic : Finset Pos}
    (hDw : D.w = Conformance.mkWld cells)
    (hschem : ∀ c : C3, D.w.schem.contains c = true ↔ toPos c ∈ schematic)
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built)
    (hslice : ∀ j : Nat, ∀ c : C3, c ∈ D.w.slices[j]! ↔ toPos c ∈ Tof j)
    (hinj : ∀ j ∈ pending, j ≠ i → Tof j ≠ Tof i)
    (hbegun : ∀ j : Nat, begun.contains j = true ↔ Begun σ (Tof j))
    (hpend : ∀ j ∈ pending, j < D.w.slices.size)
    (hgatesOk : Conformance.gatesOk D.w built i = true) :
    (!Data.sealed D begun i pending && Data.javaGatesOk D pending i) = true ↔
      ¬ SealedOn σ (pending.map Tof) (Tof i) := by
  constructor
  · intro hb hseal
    rw [Bool.and_eq_true] at hb
    obtain ⟨-, hjg⟩ := hb
    obtain ⟨C, hC, hne, hbeg, p, hp, q, hq, hgq⟩ := hseal
    obtain ⟨g, hgp, rfl⟩ := List.mem_map.mp hC
    have hgi : g ≠ i := fun h => hne (by rw [h])
    have hqg : ofPos q ∈ D.w.slices[g]! := (hslice g (ofPos q)).mpr (by simpa using hq)
    have hpg : ofPos p ∈ D.w.slices[i]! := (hslice i (ofPos p)).mpr (by simpa using hp)
    have hsome : D.w.sliceOf.get? (ofPos q) = some g := by
      rw [hDw]
      exact mkWld_sliceOf_complete cells (by rw [← hDw]; exact hpend g hgp)
        (by rw [← hDw]; exact hqg)
    have hqs : D.w.schem.contains (ofPos q) = true := by
      rw [hDw]
      exact mkWld_slices_sub cells g (ofPos q) (by rw [← hDw]; exact hqg)
    simp only [Data.javaGatesOk, Array.all_eq_true', List.all_eq_true] at hjg
    have hx := hjg (ofPos p) hpg (ofPos q)
      ((mem_gateCells_iff (ofPos p) (ofPos q)).mpr (by simpa using hgq))
    rw [hqs, hsome] at hx
    simp only [Bool.not_true, Bool.false_or, Bool.or_eq_true, beq_iff_eq,
      Bool.not_eq_true', ← Bool.not_eq_true] at hx
    rcases hx with h | h
    · exact hgi h
    · exact h (by simpa using hgp)
  · intro hns
    rw [Bool.and_eq_true]
    refine ⟨?_, ?_⟩
    · rw [Bool.not_eq_true']
      cases hsealed : Data.sealed D begun i pending
      · rfl
      · exact absurd (((sealed_iff hslice hinj hbegun).mp hsealed).toSealedOn) hns
    · simp only [Data.javaGatesOk, Array.all_eq_true', List.all_eq_true]
      intro b hb q hq
      cases hqs : D.w.schem.contains q
      · simp
      · cases hlook : D.w.sliceOf.get? q with
        | none => simp
        | some g =>
          simp only [Bool.not_true, Bool.false_or, Bool.or_eq_true, beq_iff_eq]
          by_cases hgi : g = i
          · exact Or.inl hgi
          · refine Or.inr ?_
            rw [Bool.not_eq_true']
            by_contra hgp'
            have hgp : g ∈ pending := by
              have : pending.contains g = true := by
                revert hgp'
                cases pending.contains g <;> simp
              simpa using this
            have hqmem : q ∈ D.w.slices[g]! := by
              rw [hDw]
              exact mkWld_sliceOf_mem cells (by rw [← hDw]; exact hlook)
            have hbq : toPos q ∈ σ.built :=
              (gatesOk_iff hschem hbuilt (hslice i)).mp hgatesOk (toPos b)
                ((hslice i b).mp hb) (toPos q) ((hschem q).mp hqs)
                ((mem_gateCells_iff b q).mp hq)
            exact hns (sealedOn_of_gate_owner (List.mem_map.mpr ⟨g, hgp, rfl⟩)
              (hinj g hgp hgi) ((hslice i b).mp hb) ((mem_gateCells_iff b q).mp hq)
              ((hslice g q).mp hqmem) hbq)

/-- **`owedReady`, complete over the model guard's domain.** A pending slice with the
model's domain facts — per-cell gates, not wide-sealed, not waiting, peel-eligible, not
frozen — passes every semantic conjunct of `owedReady`. The two history conjuncts
(`bornAbove`, `pillarLocked`) are the checker's parking/commitment renderings and enter
as boolean facts of the replay state. This is the polarity the owed sweep reads
(inclusion), assembled from `gatesOk_iff`, `not_sealedOn_iff_checker`, `waiting_iff`,
`eligible_iff_end`, and `frozen_sound`. -/
theorem owedReady_complete (cells : Array C3) {σ : State}
    {built : Std.HashSet C3} {begun bornAbove : Std.HashSet Nat}
    {pillarLocked : Nat → Bool} {i : Nat} {pending : List Nat}
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built)
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    (hpend : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (hi : i < (Conformance.mkWld cells).slices.size)
    (hscaf : σ.scaf = ∅)
    (hgates : ∀ b ∈ TofOf (Conformance.mkWld cells) i, ∀ q ∈ SchemOf cells,
      gateBox b q → q ∈ σ.built)
    (hnsl : ¬ SealedOn σ (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) i))
    (hnw : ¬ Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) i \ σ.built))
    (helig : PeelEligibleB (extOf (SchemOf cells)) (SchemOf cells)
      (theSlices (SchemOf cells)) (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) i))
    (hnf : ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) σ.built
      (TofOf (Conformance.mkWld cells) i))
    (hborn : bornAbove.contains i = false) (hpl : pillarLocked i = false) :
    (Conformance.mkData (Conformance.mkWld cells)).owedReady built pending begun
      bornAbove pillarLocked i = true := by
  have hw : (Conformance.mkData (Conformance.mkWld cells)).w = Conformance.mkWld cells :=
    mkData_w _
  -- every `D.w`-typed correspondence is routed through `mkData_w` propositionally:
  -- `mkData` is an `Id.run do`, so definitional `.w` extraction is a whnf blowup
  have hschemD : ∀ c : C3,
      (Conformance.mkData (Conformance.mkWld cells)).w.schem.contains c = true ↔
        toPos c ∈ SchemOf cells := by
    rw [hw]
    exact fun c => mkWld_schem cells c
  have hsliceD : ∀ j : Nat, ∀ c : C3,
      c ∈ (Conformance.mkData (Conformance.mkWld cells)).w.slices[j]! ↔
        toPos c ∈ TofOf (Conformance.mkWld cells) j := by
    rw [hw]
    exact fun j c => mem_TofOf.symm
  have hpendD : ∀ j ∈ pending,
      j < (Conformance.mkData (Conformance.mkWld cells)).w.slices.size := by
    rw [hw]
    exact hpend
  have h1 : Conformance.gatesOk (Conformance.mkData (Conformance.mkWld cells)).w
      built i = true := by
    rw [hw]
    exact (gatesOk_iff (fun c => mkWld_schem cells c) hbuilt
      (fun c => mem_TofOf.symm)).mpr hgates
  have h24 := (not_sealedOn_iff_checker (cells := cells)
    (D := Conformance.mkData (Conformance.mkWld cells)) hw
    hschemD hbuilt hsliceD
    (fun j hj hne => TofOf_ne cells hne (hpend j hj)) hbegun hpendD h1).mpr hnsl
  rw [Bool.and_eq_true] at h24
  have h3 : (Conformance.mkData (Conformance.mkWld cells)).waiting built i = false :=
    Bool.eq_false_iff.mpr (fun hw' => hnw ((waiting_iff hschemD
      hbuilt (hsliceD i) hscaf).mp hw'))
  have h5 := (eligible_iff_end cells i pending hi).mpr helig
  have h6 : (Conformance.mkData (Conformance.mkWld cells)).frozen built i pending
      = false :=
    Bool.eq_false_iff.mpr (fun hf => hnf (frozen_sound cells hbuilt hpend hf))
  simp only [Conformance.Data.owedReady, Bool.and_eq_true, Bool.not_eq_true']
  exact ⟨⟨⟨⟨⟨⟨⟨h1, h24.2⟩, h3⟩, by simpa using h24.1⟩, h5⟩, h6⟩, hborn⟩, hpl⟩

/-- **The owed sweep covers the model guard's domain.** At a scaffold-free state whose
correspondences hold, a pending slice with the model's domain facts — and off the
checker's two history sets — has EVERY unbuilt block in P2's owed list, so
`strandReason_sound`'s per-owed-block conclusion is `AccessAll`'s quantifier, met
inclusively. -/
theorem owedSweep_covers (cells : Array C3) {σ : State}
    {built : Std.HashSet C3} {begun bornAbove : Std.HashSet Nat}
    {pillarLocked : Nat → Bool} {i : Nat} {pending : List Nat}
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built)
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    (hpend : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (hi : i < (Conformance.mkWld cells).slices.size) (him : i ∈ pending)
    (hscaf : σ.scaf = ∅)
    (hgates : ∀ b ∈ TofOf (Conformance.mkWld cells) i, ∀ q ∈ SchemOf cells,
      gateBox b q → q ∈ σ.built)
    (hnsl : ¬ SealedOn σ (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) i))
    (hnw : ¬ Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) i \ σ.built))
    (helig : PeelEligibleB (extOf (SchemOf cells)) (SchemOf cells)
      (theSlices (SchemOf cells)) (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) i))
    (hnf : ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) σ.built
      (TofOf (Conformance.mkWld cells) i))
    (hborn : bornAbove.contains i = false) (hpl : pillarLocked i = false)
    {w : Pos} (hw : w ∈ TofOf (Conformance.mkWld cells) i) (hwnb : w ∉ σ.built)
    (owed0 : List C3) :
    ofPos w ∈ stepRun (fun j owed =>
      if (Conformance.mkData (Conformance.mkWld cells)).owedReady built pending begun
          bornAbove pillarLocked j then
        .yield (stepRun (fun q owed =>
          if !built.contains q then .yield (q :: owed) else .yield owed)
          (((Conformance.mkWld cells).slices[j]!).toList) owed)
      else .yield owed) pending owed0 :=
  stepRun_owedSweep_mem _ _ _ pending owed0 him
    (owedReady_complete cells hbuilt hbegun hpend hi hscaf hgates hnsl hnw helig hnf
      hborn hpl)
    (Array.mem_toList_iff.mpr (mem_TofOf.mp (by simpa using hw)))
    (Bool.eq_false_iff.mpr (fun hc => hwnb (by simpa using (hbuilt (ofPos w)).mp hc)))

/-- **The discharged guard, read at the model guard's domain** — the braid lift's
`WorkAccess`-shaped contact point, judged per the owner's burst ruling at the DISCHARGE
instant's world and perch (for an ordinary placement that instant's state is the
placement's own post-state; for a burst it is the closing world with the closing
perch, which is what the held tuple records). A `none` verdict from P3's
`strandReason`, over P2's owed sweep, makes every IMPRINTABLE unbuilt block of every
model-guard-domain slice `AccessibleFrom` the discharged perch or flat-leap reachable:
`owedSweep_covers` puts the block in the sweep, the domain filter keeps it
(`imprintable_iff`), and `strandReason_sound` walks it. The one hypothesis is `hey` —
the retained escape guarantee's plane fact, per guard, the certificate row's fact to
supply. -/
theorem owedGuard_accessAll {Ext : ℤ × ℤ → Prop} (cells : Array C3) {σ : State}
    {solid sealing built : Std.HashSet C3}
    {begun bornAbove : Std.HashSet Nat} {pillarLocked : Nat → Bool}
    {pending : List Nat} {minX maxX minZ maxZ : ℤ} {perch es : C3} {ey : ℤ}
    {owed : List C3}
    (howedEq : owed = stepRun (fun j owed =>
      if (Conformance.mkData (Conformance.mkWld cells)).owedReady built pending begun
          bornAbove pillarLocked j then
        .yield (stepRun (fun q owed =>
          if !built.contains q then .yield (q :: owed) else .yield owed)
          (((Conformance.mkWld cells).slices[j]!).toList) owed)
      else .yield owed) pending [])
    (hsolid : ∀ c : C3, solid.contains c = true ↔ σ.solid (toPos c))
    (hseal : ∀ (c : Col) (yy : ℤ), 0 ≤ yy →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (hbuilt : ∀ c : C3, built.contains c = true ↔ toPos c ∈ σ.built)
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    (hpend : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (hscaf : σ.scaf = ∅)
    (hring : ∀ c : Col, RingExt (minX - 3) (maxX + 3) (minZ - 3) (maxZ + 3) c → Ext c)
    (hperch : Conformance.canStand solid perch = true)
    (habove : ∀ p ∈ SchemOf cells, 0 ≤ p.y) (hI : Inv (SchemOf cells) σ)
    (hey : (Conformance.climbSet solid perch).contains es = true →
      ey = es.y ∨ (ey = es.y + 1 ∧ toPos es ∉ SchemOf cells ∧
        ¬ σ.solid (toPos es).up.up ∧
        ∀ q ∈ SchemOf cells, gateBox (toPos es) q → q ∈ σ.built))
    (hnone : Conformance.strandReason solid sealing (Conformance.mkWld cells).schem
      minX maxX minZ maxZ perch es ey owed = none) :
    ∀ i ∈ pending,
      (∀ b ∈ TofOf (Conformance.mkWld cells) i, ∀ q ∈ SchemOf cells,
        gateBox b q → q ∈ σ.built) →
      ¬ SealedOn σ (pending.map (TofOf (Conformance.mkWld cells)))
        (TofOf (Conformance.mkWld cells) i) →
      ¬ Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) i \ σ.built) →
      PeelEligibleB (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
        (pending.map (TofOf (Conformance.mkWld cells)))
        (TofOf (Conformance.mkWld cells) i) →
      ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
        (pending.map (TofOf (Conformance.mkWld cells))) σ.built
        (TofOf (Conformance.mkWld cells) i) →
      bornAbove.contains i = false → pillarLocked i = false →
      ∀ w ∈ TofOf (Conformance.mkWld cells) i, w ∉ σ.built → Imprintable σ w →
        AccessibleFrom Ext (SchemOf cells) σ
          {q | q ∈ SchemOf cells ∧ q ∉ σ.built} (toPos perch) w ∨
        FlatLeapAccess Ext (SchemOf cells) σ
          {q | q ∈ SchemOf cells ∧ q ∉ σ.built} (toPos perch) w := by
  intro i hip hgates hnsl hnw helig hnf hborn hpl w hw hwnb himp
  have howed : ∀ x ∈ owed, toPos x ∈ SchemOf cells ∧ toPos x ∉ σ.built := by
    intro x hx
    rw [howedEq] at hx
    rcases stepRun_owedSweep_sound _ _ _ pending [] hx with h | ⟨j, hj, -, hcell, hnb⟩
    · exact absurd h List.not_mem_nil
    · have hxs : x ∈ (Conformance.mkWld cells).slices[j]! :=
        Array.mem_toList_iff.mp hcell
      refine ⟨(mkWld_schem cells x).mp (mkWld_slices_sub cells j x hxs), ?_⟩
      intro hb
      rw [(hbuilt x).mpr hb] at hnb
      exact absurd hnb (by decide)
  have hmem : ofPos w ∈ owed := by
    rw [howedEq]
    exact owedSweep_covers cells hbuilt hbegun hpend (hpend i hip) hip hscaf hgates
      hnsl hnw helig hnf hborn hpl hw hwnb []
  have himp' : Conformance.imprintable solid (ofPos w) = true :=
    (imprintable_iff hsolid (ofPos w)).mpr (by simpa using himp)
  have haccess := strandReason_sound cells hsolid hseal hring hperch habove hI
    howed hey hnone (ofPos w) hmem himp'
  rcases haccess with hacc | hacc
  · exact Or.inl (by simpa using hacc)
  · exact Or.inr (by simpa using hacc)

/-- **…and the plus-side half is a cantilever condition.** The slicer closes a slice under
cardinal adjacency (`mkWld_slices_closed`), so a plus-side gate cell and the own-column cell
at the SAME depth are in the same slice whenever both are schematic. Hence the only
configurations `javaGatesOk` rules out that `!sealed` does not are those where the
own-column cell is not schematic at all — the block overhangs. -/
theorem plus_side_gate_forces_own (cells : Array C3) {g : ℕ} {b : C3} {d : Int × Int}
    (hd : d ∈ Conformance.dirs) (k : Int)
    (hq : ((b.side d).down k) ∈ (Conformance.mkWld cells).slices[g]!)
    (hown : (Conformance.mkWld cells).schem.contains (b.down k) = true) :
    (b.down k) ∈ (Conformance.mkWld cells).slices[g]! := by
  have hneg : (-d.1, -d.2) ∈ Conformance.dirs := by
    simp only [Conformance.dirs, List.mem_cons, List.not_mem_nil, or_false] at hd ⊢
    rcases hd with rfl | rfl | rfl | rfl <;> simp
  have he : ((b.side d).down k).side (-d.1, -d.2) = b.down k := by
    simp only [Conformance.C3.side, Conformance.C3.down, Conformance.C3.mk.injEq]
    refine ⟨by ring, trivial, by ring⟩
  rw [← he]
  exact mkWld_slices_closed cells g _ hq _ hneg (by rw [he]; exact hown)

/-! ## The `ResidentCert` row: the movement pass's certificates against `esc`

`BraidConforming.esc` asks for `ResidentCert` at the placement's post-state — an exit
witness with its flat corridor, plus the three population conjuncts (S1: standing
dependents; M1/M2: owed mints). What the movement pass VERIFIES pins each piece.

* **The exit is the perch, and nothing else.** The only post-world corridor any arm
  verifies is the `.place` arm's closing ambient assert — `flatEscapes` at the advanced
  player, i.e. the perch's own plane and column (`mbody_place_ambient`). The emitted
  escape guarantee (`es`/`ey`) and a `.maneuver` cert's exit stance are both verified at
  the PRE-placement world (`vSolid`/`vSealing`), with no climb from the post-perch
  anywhere (`checkCert`'s `walkConnected` runs from the OLD player, and no arm tests
  `σ.feet.y ≤ es.y`), and `Escape` is anti-monotone in the built set, so neither survives
  the insert. Hence the row's exit witness is `σ.feet` by `Climb.refl` — which makes M1's
  exit arm (`lvl T ≤ e.y`) buy nothing beyond its anchor arm (`lvl T ≤ atop + 1`): every
  population fact reduces to the one mint discharge `hpm`.
* **This covers the burst's closing state verbatim.** `sealing` is written by `.place`
  alone — a scaffold never enters it and a vanishing never leaves it — and the player is
  not moved by `.unscaffold`, so the mid-burst `.place`'s ambient assert (which the arm
  runs against the LIVE `sealing`, not the burst snapshot) is byte-for-byte the corridor
  fact of the burst's CLOSING world at its closing perch: exactly where the owner's burst
  ruling says the deferred payload is judged.
* **S1 is void.** The discharge instant is scaffold-free, and a standing dependent's
  support is a standing scaffold — `EscapeCert.resident_of_noscaf`'s dispatch.
* **M1/M2 ride `hpm`** — one obligation per owed mint slice: `DeliveredB` at the anchor
  or anchor-near (`lvl T ≤ atop + 1`, decidable at consumption). Its discharge from the
  ORDER pass's facts (`preemptOk`, `enterable`, the discharged guard) is the `DeliveredB`
  reconciliation, the braid analogue of `MenuReunion` — not this row's business. -/

/-- The `.place` arm's closing writes and its ambient assert, read off an accepted arm:
the player advances to the perch, `sealing` gains exactly the block, and the perch's own
flat corridor at the POST world was the arm's last test. -/
theorem mbody_place_ambient {minX maxX minZ maxZ : Int} {b : C3} {f : Int} {es : C3}
    {ey : Int} {cert : Conformance.Cert} {r r' : MSt}
    (h : mbody minX maxX minZ maxZ (.place b f es ey cert) r = .yield r') :
    mPlayer r' = Conformance.MC3 b 0 1 0 ∧
      mSealing r' = (mSealing r).insert b ∧
      Conformance.flatEscapes ((mSealing r).insert b) minX maxX minZ maxZ
        (Conformance.MC3 b 0 1 0) = true := by
  simp only [mbody] at h
  (repeat' split at h) <;>
    first
      | (injection h with h; subst h;
         exact ⟨rfl, rfl, by simpa using (by assumption :
           ¬ ((!Conformance.flatEscapes ((mSealing r).insert b) minX maxX minZ maxZ
             (Conformance.MC3 b 0 1 0)) = true))⟩)
      | simp at h

/-- **The residency certificate, from the ambient assert** — `esc`'s shape at the
discharge instant. The exit is the perch itself (`Climb.refl` plus the assert's corridor);
S1 is void at the scaffold-free discharge state; M1/M2 consume the mint discharge `hpm`.
`Ext` is abstract above `OutOfBounds`, so the caller instantiates it at
`extOf (SchemOf cells)` through `extOf_iff_outOfBounds`'s ingestion bounds — the same
entry `strandReason_sound`'s corridor facts take. -/
theorem residentCert_of_flatEscapes {Ext : ℤ × ℤ → Prop} {sealing : Std.HashSet C3}
    {σ : State} {minX maxX minZ maxZ : ℤ} {player : C3} {atop delY : ℤ}
    {schematic : Finset Pos} {slices remaining : List (Finset Pos)} {W : Finset Pos}
    (hscaf : σ.scaf = ∅) (hfeet : σ.feet = toPos player) (hy : 0 ≤ player.y)
    (hay : atop ≤ (toPos player).y)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = player.y ∨ yy = player.y + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (hext : ∀ c : Col, OutOfBounds minX maxX minZ maxZ c → Ext c)
    (hflat : Conformance.flatEscapes sealing minX maxX minZ maxZ player = true)
    (hpm : ∀ T ∈ remaining, Gates schematic σ.built T → ¬ SealedOn σ remaining T →
      ¬ Waiting schematic σ (T \ σ.built) →
      ¬ Held Ext schematic slices remaining T →
      ¬ Frozen Ext schematic slices remaining σ.built T →
      PillaredMint schematic σ (T \ σ.built) →
      DeliveredB Ext schematic σ delY W (T \ σ.built) ∨ lvl T ≤ atop + 1) :
    ResidentCert Ext schematic slices remaining W atop atop σ delY := by
  refine EscapeCert.resident_of_noscaf hscaf (by rw [hfeet]; omega) hpm
    (escapeCert_of_feetEscape ?_)
  have hesc := (flatEscapes_iff (σ := σ) (Ext := OutOfBounds minX maxX minZ maxZ)
    player hy hseal (fun _ => Iff.rfl)).mp hflat
  rw [hfeet]
  exact escape_extMono hext hesc

/-- **The scaffold-free dispatch at a caller-supplied exit** — `resident_of_noscaf`'s
body with the exit witness handed in rather than pinned to the feet: whatever position
the caller can climb to, at or above the feet, with the flat corridor at its OWN row
and the certified plane at most one above it, closes the certificate; S1 still dies on
the empty scaffold set and M1/M2 still ride the one mint discharge `hpm`, now judged at
`certY`. This is the shape every raised-exit source must land on — the perch
(`residentCert_of_flatEscapes_covered` below), and whichever raised witness the
esc-plane adjudication legitimizes. -/
theorem resident_of_exit {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY delY : ℤ}
    {σ : State}
    (hs : σ.scaf = ∅) {e : Pos} (hclm : Climb σ σ.feet e) (hfe : σ.feet.y ≤ e.y)
    (hce : certY ≤ e.y + 1) (hEe : Escape Ext σ e.y e.col)
    (hpm : ∀ T ∈ remaining, Gates schematic σ.built T → ¬ SealedOn σ remaining T →
      ¬ Waiting schematic σ (T \ σ.built) →
      ¬ Held Ext schematic slices remaining T →
      ¬ Frozen Ext schematic slices remaining σ.built T →
      PillaredMint schematic σ (T \ σ.built) →
      DeliveredB Ext schematic σ delY W (T \ σ.built) ∨ lvl T ≤ atop + 1) :
    ResidentCert Ext schematic slices remaining W atop certY σ delY :=
  ⟨e, hclm, hfe, hce,
    fun T _ _ _ _ _ _ ⟨_, _, _, _, _, _, hsup, _⟩ =>
      absurd (hs ▸ hsup) (Finset.notMem_empty _),
    fun T hT hg hnsl hnw hnh hnf _ hpil =>
      (hpm T hT hg hnsl hnw hnh hnf hpil).imp id Or.inr,
    fun T hT hg hnsl hnw hnh hnf _ hpil => hpm T hT hg hnsl hnw hnh hnf hpil,
    hEe⟩

/-- **The ambient assert covers one plane above the perch.** `ResidentCert`'s exit
conjunct is `certY ≤ e.y + 1`, so the perch witness — `Climb.refl` plus the `.place`
arm's closing corridor — carries any certified plane up to `(toPos player).y + 1`: at a
discharge state this is `deliveryPlane ≤ b.y + 2`, band A of the 2026-08-07 seam census
(99.41% of all discharge instants on both corpora). `atop` rides free — the braid row
takes the re-based landing, the retained row its kept anchor — and `hpm` is judged at
the certified plane. -/
theorem residentCert_of_flatEscapes_covered {Ext : ℤ × ℤ → Prop}
    {sealing : Std.HashSet C3} {σ : State} {minX maxX minZ maxZ : ℤ} {player : C3}
    {atop certY delY : ℤ} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos}
    (hscaf : σ.scaf = ∅) (hfeet : σ.feet = toPos player) (hy : 0 ≤ player.y)
    (hcy : certY ≤ (toPos player).y + 1)
    (hseal : ∀ (c : Col) (yy : ℤ), (yy = player.y ∨ yy = player.y + 1) →
      (sealing.contains ⟨c.1, yy, c.2⟩ = true ↔ colPos c yy ∈ σ.built))
    (hext : ∀ c : Col, OutOfBounds minX maxX minZ maxZ c → Ext c)
    (hflat : Conformance.flatEscapes sealing minX maxX minZ maxZ player = true)
    (hpm : ∀ T ∈ remaining, Gates schematic σ.built T → ¬ SealedOn σ remaining T →
      ¬ Waiting schematic σ (T \ σ.built) →
      ¬ Held Ext schematic slices remaining T →
      ¬ Frozen Ext schematic slices remaining σ.built T →
      PillaredMint schematic σ (T \ σ.built) →
      DeliveredB Ext schematic σ delY W (T \ σ.built) ∨ lvl T ≤ atop + 1) :
    ResidentCert Ext schematic slices remaining W atop certY σ delY := by
  refine resident_of_exit hscaf (e := σ.feet) .refl (le_refl _)
    (by rw [hfeet]; exact hcy) ?_ hpm
  have hesc := (flatEscapes_iff (σ := σ) (Ext := OutOfBounds minX maxX minZ maxZ)
    player hy hseal (fun _ => Iff.rfl)).mp hflat
  rw [hfeet]
  exact escape_extMono hext hesc

/-! ## The `DeliveredB` reconciliation: the braid guard against the checker's planes

The braid analogue of `MenuReunion`, for `BraidConforming.guard`'s judgment —
`DeliveredB` at the placement's post-plane (`b.y + 1`), post-state, with the stepped
window (`windowStep W b`). The checker's two delivery sources sit at DIFFERENT planes
and states, and each lands on a specific arm.

* `preemptOk` judges `walkReach` at the SUPERPOSITION plane (`feetY + 1`) at the
  pre-placement world. `preemptOk_post` transports its `WalkReach` across the placement
  verbatim: the inserted cell is schematic and a fit's cells are not, so
  `WalkReach.mono`'s shape promotions never fire and the plane carries unchanged. The
  guard is read at the CERTIFIED plane `certY` — the checker's discharge plane is
  `Conformance.deliveryPlane`, the tracked anchor raised to the held hint — and when
  that plane clears the superposition (`feetY + 1 ≤ certY`) the transported fact IS
  the guard's `WalkReach` arm, `WalkReach.le` direct (`braidGuard_of_preemptOk`; at an
  ordinary serve's `certY = max (b.y + 1) feetY` this is exactly the reconciled
  `feetY ≤ b.y` case); otherwise the guard is carried by the reunion's second
  disjunct — `BraidReunion` names it, exactly as `MenuReunion` names the span form's.
  UNLIKE `MenuReunion`'s, this residue has no P3-shaped discharge:
  `owedGuard_accessAll` concludes `AccessibleFrom`, and `DeliveredB` — a clean fitting
  shape with an anchored corridor — is not derivable from reachability alone. What
  discharges it on the model side is the class invariant (`BraidSched.deliv`
  transported through the step); the trace-side analogue is a run-level delivery
  invariant along the accepted run, and whether to build that induction is the
  assembly's remaining decision. Recorded, not improvised around.
* `enterable` judges the SERVED slice's entry at the serve, and its three arms are
  `DeliveredB`'s three disjuncts at their own planes (`enterable_delivered`): the
  approach arm is already `WalkReach` at the hint's plane — no corridor needed — and
  the wake arm's two corridors upgrade from `FloodReach` to the model's `Escape` at
  `extOf` (`escape_extOf_of_floodReach`, the padding argument). The two shape-sensitive
  landings are packaged by `mintTouch_of_corridor` (any-neighbour, the `gap` form —
  first pillar cell in the block's own column) and `contB_of_supportCorridor`
  (support-column, the `diag2` form — the plane-equality anchor, window-free, so the
  stepped window types but never binds).
* The served slice's REST after the placement needs no checker fact at all:
  `frontier_reach` at the post-state — the slice is begun there by the fresh block —
  is `cont`'s `WalkReach` arm, plane `lvl T + 1 = b.y + 1`. Recorded here so the
  assembly does not re-derive it. -/

/-- **`preemptOk`'s `WalkReach`, carried across the placement.** The insert is a
schematic cell and a fit's pillar cells are non-schematic, so no `WalkReach.mono`
promotion fires: the fit, its cleanliness and its plane transport verbatim to the
post-state. Stated at the checker's own plane, like `preemptOk_sound` — the post-plane
reconciliation is the reunion's, below. -/
theorem preemptOk_post (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hscaf : σ.scaf = ∅) (hbsub : σ.built ⊆ SchemOf cells)
    {i : ℕ} {pending : List ℕ} {feetY : ℤ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).preemptOk built i pending feetY = true)
    {b : Pos} (hbs : b ∈ SchemOf cells)
    {j : ℕ} (hj : j ∈ pending) (hji : j ≠ i)
    (hg : Gates (SchemOf cells) σ.built (TofOf (Conformance.mkWld cells) j))
    (hw : ¬ Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j \ σ.built))
    (hel : PeelEligibleB (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) (TofOf (Conformance.mkWld cells) j))
    (hfz : ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) σ.built
      (TofOf (Conformance.mkWld cells) j)) :
    WalkReach (SchemOf cells) ⟨insert b σ.built, σ.scaf, b.up⟩
      (TofOf (Conformance.mkWld cells) j \ σ.built) (feetY + 1) :=
  WalkReach.mono (σ := σ) (σ' := ⟨insert b σ.built, σ.scaf, b.up⟩) (L := feetY)
    (Finset.subset_insert _ _) Finset.Subset.rfl
    (Finset.insert_subset_iff.mpr ⟨hbs, hbsub⟩)
    (fun _ hp hnp => absurd hp hnp) (le_refl _) (le_refl _)
    (preemptOk_sound cells hbuilt hscaf hpr h hj hji hg hw hel hfz)

/-- The reconciliation the braid guard owes the checker's superposition plane, named
once — `MenuReunion`'s braid twin, read at the certified plane. Either the certified
plane clears the superposition, or every other unlocked, unsuspended pending slice is
delivered at that plane by some other fact. -/
def BraidReunion (cells : Array C3) (σ : State) (remaining : List (Finset Pos))
    (T : Finset Pos) (b : Pos) (W : Finset Pos) (feetY certY : ℤ) : Prop :=
  feetY + 1 ≤ certY ∨ ∀ T' ∈ remaining, T' ≠ T →
    Gates (SchemOf cells) σ.built T' →
    ¬ Waiting (SchemOf cells) σ (T' \ σ.built) →
    ¬ SealedOn σ remaining T' →
    ¬ Held (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      remaining T' →
    ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      remaining σ.built T' →
    DeliveredB (extOf (SchemOf cells)) (SchemOf cells) ⟨insert b σ.built, σ.scaf, b.up⟩
      certY (windowStep W b) (T' \ σ.built)

/-- **The braid guard's field, from `preemptOk` under the reunion.** The reconciled arm
is `preemptOk_post` weakened along the plane — `WalkReach.le` direct, the disjunct
carrying exactly the bound the certified plane owes; the other arm is the reunion's
own payload. The `¬ Held`/`PeelEligibleB` polarity swap is `not_held_iff_elig`. -/
theorem braidGuard_of_preemptOk (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hscaf : σ.scaf = ∅) (hbsub : σ.built ⊆ SchemOf cells)
    {i : ℕ} {pending : List ℕ} {feetY certY : ℤ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).preemptOk built i pending feetY = true)
    {b : Pos} (hbs : b ∈ SchemOf cells) {W : Finset Pos}
    (hre : BraidReunion cells σ (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) i) b W feetY certY)
    {j : ℕ} (hj : j ∈ pending) (hji : j ≠ i)
    (hg : Gates (SchemOf cells) σ.built (TofOf (Conformance.mkWld cells) j))
    (hw : ¬ Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j \ σ.built))
    (hnsl : ¬ SealedOn σ (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) j))
    (hnh : ¬ Held (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) (TofOf (Conformance.mkWld cells) j))
    (hfz : ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) σ.built
      (TofOf (Conformance.mkWld cells) j)) :
    DeliveredB (extOf (SchemOf cells)) (SchemOf cells) ⟨insert b σ.built, σ.scaf, b.up⟩
      certY (windowStep W b) (TofOf (Conformance.mkWld cells) j \ σ.built) := by
  rcases hre with hfy | hguard
  · exact Or.inl (WalkReach.le hfy
      (preemptOk_post cells hbuilt hscaf hbsub hpr h hbs hj hji hg hw
        (not_held_iff_elig.mp hnh) hfz))
  · exact hguard _ (List.mem_map.mpr ⟨j, hj, rfl⟩)
      (TofOf_ne cells hji (hpr j hj)) hg hw hnsl hnh hfz

/-- **The retained guard's reconciled arm** — the retained twin of
`braidGuard_of_preemptOk`'s first case, read at the certified plane: when the
certified plane clears the checker's superposition hint (`feetY + 1 ≤ certY`),
`preemptOk`'s `WalkReach` carries across the placement (`preemptOk_post`) and weakens
into it — `WalkReach.le` direct — for any window. At the checker's discharge plane
(`Conformance.deliveryPlane`, `max atop feetY` with the retained anchor) the bound
holds exactly when the anchor already cleared the hint, so the anchor-vs-feetHint
census (2026-08-03, both corpora) still measures this arm's reach honestly: the
retained hint sits AT the anchor at ~97% of retained instants — where the max is the
hint itself and this arm cannot fire — and strictly under it at 8 instants
corpus-wide. The arm is sound and nearly always silent; the retained row's guard
obligations are therefore the run-level delivery vocabulary's business (the G/W/U
tests at the tracked window and the resolved plane), not `preemptOk`
reconciliation. -/
theorem retainedGuard_of_preemptOk (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hscaf : σ.scaf = ∅) (hbsub : σ.built ⊆ SchemOf cells)
    {i : ℕ} {pending : List ℕ} {feetY certY : ℤ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).preemptOk built i pending feetY
      = true)
    {b : Pos} (hbs : b ∈ SchemOf cells) {W : Finset Pos}
    (hfy : feetY + 1 ≤ certY)
    {j : ℕ} (hj : j ∈ pending) (hji : j ≠ i)
    (hg : Gates (SchemOf cells) σ.built (TofOf (Conformance.mkWld cells) j))
    (hw : ¬ Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j \ σ.built))
    (hnh : ¬ Held (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) (TofOf (Conformance.mkWld cells) j))
    (hfz : ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) σ.built
      (TofOf (Conformance.mkWld cells) j)) :
    DeliveredB (extOf (SchemOf cells)) (SchemOf cells) ⟨insert b σ.built, σ.scaf, b.up⟩
      certY W (TofOf (Conformance.mkWld cells) j \ σ.built) :=
  Or.inl (WalkReach.le hfy
    (preemptOk_post cells hbuilt hscaf hbsub hpr h hbs hj hji hg hw
      (not_held_iff_elig.mp hnh) hfz))

/-- A `FloodReach` over the built set, above ground, is the model's corridor at the
model's own exterior — `escape_of_floodReach` under `mkWld`'s padding, then the
exterior swap. The one-call form every wake-corridor upgrade uses. -/
theorem escape_extOf_of_floodReach (cells : Array C3) {σ : State} {y : ℤ} {c : Col}
    (hy : 0 ≤ y) (hbs : ∀ p ∈ σ.built, p ∈ SchemOf cells)
    (h : FloodReach (ExtOf (Conformance.mkWld cells)) σ.built y ∅ c) :
    Escape (extOf (SchemOf cells)) σ y c :=
  escape_extMono (fun _ h' => extOf_of_ExtOf cells h')
    (escape_of_floodReach hy
      (fun _ he => ⟨ext_not_built (mkWld_pad cells) hbs he y,
        ext_not_built (mkWld_pad cells) hbs he (y + 1)⟩) h)

/-- **The entry corridor, as delivery.** `enterable_sound`'s three arms at the served
slice, with the wake arm's corridors upgraded to the model's `Escape`: the `last` arm
is `Cont`'s anchor (corridor deliberately NOT conjured — it comes from the placement's
own certificate where a consumer wants `ContB`), the approach arm is already
`WalkReach` at the hint's plane, and the wake arm carries the two corridor forms the
shape dispatch below packages. -/
theorem enterable_delivered (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hbsub : ∀ p ∈ σ.built, p ∈ SchemOf cells)
    {b : C3} {s : Shp} {S : Shape} (hs : s ∈ Conformance.shapes b) (hcorr : ShpOf b s S)
    (hb : toPos b ∈ SchemOf cells)
    {i : ℕ} (hbT : toPos b ∈ TofOf (Conformance.mkWld cells) i) (hbnb : toPos b ∉ σ.built)
    (hfit : ShapeFits (SchemOf cells) σ (toPos b) S)
    (hclean : ∀ c ∈ S.cells (toPos b), ∀ q ∈ SchemOf cells, gateBox c q → q ∈ σ.built)
    {last : Option ℕ} {feetY : ℤ}
    (h : (Conformance.mkData (Conformance.mkWld cells)).enterable built b s last feetY
      = true) :
    (∃ l, last = some l ∧
        (S.support (toPos b) ∈ TofOf (Conformance.mkWld cells) l ∨
          ∃ x ∈ TofOf (Conformance.mkWld cells) l, ∃ d ∈ dirs,
            S.support (toPos b) = x.side d)) ∨
    WalkReach (SchemOf cells) σ (TofOf (Conformance.mkWld cells) i \ σ.built) feetY ∨
    (feetY = (toPos b).y - 1 ∧ 0 ≤ (toPos b).y - 1 ∧
      ((∃ ct, Escape (extOf (SchemOf cells)) σ ((toPos b).y - 1) ct ∧
          colAdj (toPos b).col ct) ∨
        Escape (extOf (SchemOf cells)) σ ((toPos b).y - 1)
          (S.support (toPos b)).col)) := by
  rcases enterable_sound cells hbuilt hs hcorr hb h with h1 | ⟨hap, ct, hfl, hadj⟩ | h3
  · exact Or.inl h1
  · exact Or.inr (Or.inl ⟨toPos b, Finset.mem_sdiff.mpr ⟨hbT, hbnb⟩, S, hfit, hclean, hap⟩)
  · obtain ⟨hfy, hy0, harm⟩ := h3
    refine Or.inr (Or.inr ⟨hfy, hy0, ?_⟩)
    rcases harm with ⟨ct, hfl, hadj⟩ | hfl
    · exact Or.inl ⟨ct, escape_extOf_of_floodReach cells hy0 hbsub hfl, hadj⟩
    · exact Or.inr (escape_extOf_of_floodReach cells hy0 hbsub hfl)

/-- The any-neighbour wake corridor, packaged: a fit whose FIRST pillar cell sits in the
block's own column at the corridor plane is the mint-touch delivery — the `gap` form. -/
theorem mintTouch_of_corridor {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {T : Finset Pos} {b : Pos} {S : Shape} {h : ℤ} {c₀ : Pos} {rest : List Pos} {ct : Col}
    (hlev : ∀ q ∈ T, q.y = h + 1)
    (hbT : b ∈ T) (hbnb : b ∉ σ.built)
    (hfit : ShapeFits schematic σ b S)
    (hclean : ∀ c ∈ S.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hcells : S.cells b = c₀ :: rest) (hc₀y : c₀.y = h) (hc₀col : c₀.col = b.col)
    (hesc : Escape Ext σ h ct) (hadj : colAdj b.col ct) :
    MintTouch Ext schematic σ h (T \ σ.built) := by
  refine ⟨fun q hq => hlev q (Finset.mem_sdiff.mp hq).1,
    b, Finset.mem_sdiff.mpr ⟨hbT, hbnb⟩, S, hfit, hclean, c₀, rest, hcells, hc₀y,
    ct, hesc, ?_⟩
  rw [hc₀col]
  exact colAdj_symm hadj

/-- The support-column wake corridor, packaged: the plane-equality rider — the `diag2`
form, window-free (`ContB`'s third anchor), so any window argument types. -/
theorem contB_of_supportCorridor {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ : State} {T : Finset Pos} {b : Pos} {S : Shape} {h : ℤ} {P : Finset Pos}
    (hbT : b ∈ T) (hbnb : b ∉ σ.built)
    (hfit : ShapeFits schematic σ b S)
    (hclean : ∀ c ∈ S.cells b, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built)
    (hsp : (S.support b).y + 1 = h)
    (hesc : Escape Ext σ h (S.support b).col) :
    ContB Ext schematic σ h P (T \ σ.built) :=
  ⟨b, Finset.mem_sdiff.mpr ⟨hbT, hbnb⟩, S, hfit, hclean,
    Or.inr (Or.inr (Or.inl hsp)), hesc⟩

/-! ## The three serve conjuncts, reflected

`entrySealOk` and `reserveUntouchedOk` are `.place`-arm tests, each read as its
`BraidConforming` field. `braidOk` is the ROUTER between the two proven block tiers,
not a failure condition: a scaffold-free serve satisfying it is the ordinary braid row,
one failing it is the retained-altitude block row (`RetainedBlockConforming` /
`BraidSched.stepBlockRetained`, the block twin of `stepPillarRetained`) — Java's
wake-below-begun geometry, 9,387 traces of the 25,845 interleaved (the 2026-08-03
discovery sweep; the other two tests are corpus-free). The routing lives in the order
loop's own anchor/window slot (`windowAnchor`/`windowCells`/`wokenServes` — the
trace-side rendering of the model's `(W, atop)`, mirrored here as
`oAnchor`/`oWindow`/`oWoken`), and the `PASS-RETAINED` bucket is the verdict's own
`retained` payload. All three conjuncts are judged at scaffold-free instants only — a burst's
placement is the pillar item's service (the corrected end-theorem statement), and the
cross-level retained tier owns its altitude. `braidOk_sound` reads the router's true
side as the ordinary row's `braid` field; `braidOk_false_heldAbove` reads the false
side as the retained row's trigger. -/

/-- `braidOk` against `BraidConforming.braid`: every begun pending slice other than the
served one sits at or below the placement's own plane. -/
theorem braidOk_sound (cells : Array C3) {σ : State} {begun : Std.HashSet Nat}
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    {i : ℕ} {pending : List ℕ} {y : ℤ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).braidOk begun i pending y = true) :
    ∀ C ∈ pending.map (TofOf (Conformance.mkWld cells)),
      C ≠ TofOf (Conformance.mkWld cells) i → Begun σ C → lvl C ≤ y := by
  intro C hC hne hbeg
  obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hC
  have hji : j ≠ i := fun he => hne (by rw [he])
  simp only [Conformance.Data.braidOk, mkData_w, List.all_eq_true, Bool.or_eq_true,
    beq_iff_eq, Bool.not_eq_true', decide_eq_true_eq] at h
  rcases h j hj with (he | hnb) | hle
  · exact absurd he hji
  · rw [(hbegun j).mpr hbeg] at hnb
    exact absurd hnb (by decide)
  · obtain ⟨q, hq⟩ := mkWld_TofOf_nonempty cells (hpr j hj)
    have hqy := mkWld_lvl_of cells j q hq
    have hmin : lvl (TofOf (Conformance.mkWld cells) j) ≤ q.y := by
      rw [lvl, dif_pos ⟨q, hq⟩]
      exact Finset.min'_le _ _ (Finset.mem_image.mpr ⟨q, hq, rfl⟩)
    omega

/-- **`braidOk`'s negation against the retained tier's trigger**: some begun pending
slice sits strictly ABOVE the placement's plane — the routing condition of
`RetainedBlockConforming.heldAbove`, read off the executable router. With
`braidOk_sound` this is the assembly's case split: `braidOk` true routes a scaffold-free
serve to the ordinary braid row, false to the retained-altitude row. -/
theorem braidOk_false_heldAbove (cells : Array C3) {σ : State} {begun : Std.HashSet Nat}
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    {i : ℕ} {pending : List ℕ} {y : ℤ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).braidOk begun i pending y
      = false) :
    ∃ C ∈ pending.map (TofOf (Conformance.mkWld cells)),
      C ≠ TofOf (Conformance.mkWld cells) i ∧ Begun σ C ∧ y < lvl C := by
  by_contra hcon
  push Not at hcon
  have hall : (Conformance.mkData (Conformance.mkWld cells)).braidOk begun i pending y
      = true := by
    simp only [Conformance.Data.braidOk, mkData_w, List.all_eq_true]
    intro j hj
    by_cases hji : j = i
    · simp [hji]
    · by_cases hb : begun.contains j = true
      · have hbegj : Begun σ (TofOf (Conformance.mkWld cells) j) := (hbegun j).mp hb
        have hle := hcon (TofOf (Conformance.mkWld cells) j)
          (List.mem_map.mpr ⟨j, hj, rfl⟩) (TofOf_ne cells hji (hpr j hj)) hbegj
        rw [lvl_TofOf cells (hpr j hj)] at hle
        simp [hle]
      · simp [hb]
  rw [hall] at h
  exact absurd h (by decide)

/-- `entrySealOk` against `BraidConforming.entrySeal`'s inner conjunction, per begun
pending slice: no schematic gate-box overlap with the entering slice, and no entering
cell directly one or two under a begun slice's cell (the own-column mirror). -/
theorem entrySealOk_sound (cells : Array C3) {σ : State} {begun : Std.HashSet Nat}
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    {i : ℕ} {pending : List ℕ}
    (h : (Conformance.mkData (Conformance.mkWld cells)).entrySealOk begun i pending
      = true) :
    ∀ C ∈ pending.map (TofOf (Conformance.mkWld cells)),
      C ≠ TofOf (Conformance.mkWld cells) i → Begun σ C →
      (∀ p ∈ TofOf (Conformance.mkWld cells) i, ∀ q ∈ C, ¬ gateBox p q) ∧
      (∀ q ∈ C, q.down ∉ TofOf (Conformance.mkWld cells) i ∧
        q.down.down ∉ TofOf (Conformance.mkWld cells) i) := by
  intro C hC hne hbeg
  obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hC
  have hji : j ≠ i := fun he => hne (by rw [he])
  simp only [Conformance.Data.entrySealOk, mkData_w, List.all_eq_true, Bool.or_eq_true,
    beq_iff_eq, Bool.not_eq_true', Bool.and_eq_true, Array.all_eq_true'] at h
  rcases h j hj with (he | hnb) | ⟨h1, h2⟩
  · exact absurd he hji
  · rw [(hbegun j).mpr hbeg] at hnb
    exact absurd hnb (by decide)
  · constructor
    · intro p hp q hq hgb
      have hpc : ofPos p ∈ (Conformance.mkWld cells).slices[i]! :=
        mem_TofOf.mp (by simpa using hp)
      have hqg : ofPos q ∈ (ofPos p).gateCells :=
        (mem_gateCells_iff (ofPos p) (ofPos q)).mpr (by simpa using hgb)
      have hfalse := h1 (ofPos p) hpc (ofPos q) hqg
      rw [mem_arr_iff_mem_TofOf.mpr (by simpa using hq)] at hfalse
      exact absurd hfalse (by decide)
    · intro q hq
      have hqc : ofPos q ∈ (Conformance.mkWld cells).slices[j]! :=
        mem_TofOf.mp (by simpa using hq)
      obtain ⟨hd1, hd2⟩ := h2 (ofPos q) hqc
      constructor
      · intro hmem
        rw [mem_arr_iff_mem_TofOf.mpr (by simpa using hmem)] at hd1
        exact absurd hd1 (by decide)
      · intro hmem
        rw [mem_arr_iff_mem_TofOf.mpr (by simpa using hmem)] at hd2
        exact absurd hd2 (by decide)

/-- `reserveUntouchedOk` against `BraidConforming.sep`: `ReserveUntouched` at the state
whose built set and begun bookkeeping the checker holds — the post-placement state, at
the arm's call site. -/
theorem reserveUntouchedOk_sound (cells : Array C3) {σ : State}
    {built : Std.HashSet C3} {begun : Std.HashSet Nat}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    {pending : List ℕ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (h : (Conformance.mkData (Conformance.mkWld cells)).reserveUntouchedOk built begun
      pending = true) :
    ReserveUntouched (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) σ := by
  intro R hR hdanger
  obtain ⟨iR, hiRm, rfl⟩ := List.mem_map.mp hR
  obtain ⟨U, hU, hdr⟩ := hdanger
  obtain ⟨iU, hiUm, rfl⟩ := List.mem_map.mp hU
  simp only [Conformance.Data.reserveUntouchedOk, mkData_w, List.all_eq_true,
    Bool.or_eq_true, Bool.not_eq_true'] at h
  rcases h iR hiRm with (hno | hgs) | hsupp
  · exfalso
    have hy : (pending.any fun iU' =>
        (Conformance.mkData (Conformance.mkWld cells)).drains iR iU') = true :=
      List.any_eq_true.mpr ⟨iU, hiUm, (drains_iff_end cells (hpr iR hiRm) iU).mpr hdr⟩
    rw [hy] at hno
    exact absurd hno (by decide)
  · exact Or.inr ((gapSeeded_iff_end cells (hpr iR hiRm)).mp hgs)
  · left
    obtain ⟨q, hq, htest⟩ := List.any_eq_true.mp hsupp
    obtain ⟨⟨b, hb, c, hplus, hqc⟩, hs, hu⟩ := (unbuiltGate_iff cells hbuilt iR q).mp hq
    obtain ⟨e, hlook⟩ : ∃ e, (Conformance.mkWld cells).sliceOf.get? q = some e :=
      Option.isSome_iff_exists.mp (by
        by_contra hno
        rw [Option.not_isSome_iff_eq_none] at hno
        rw [hno] at htest
        exact absurd htest Bool.false_ne_true)
    rw [hlook] at htest
    replace htest : (pending.any (· == e) && !begun.contains e) = true := htest
    rw [Bool.and_eq_true] at htest
    obtain ⟨hpend, hnb⟩ := htest
    obtain ⟨x, hx, hxe⟩ := List.any_eq_true.mp hpend
    have hxe' : x = e := by simpa using hxe
    rw [hxe'] at hx
    refine ⟨b, hb, c, hplus, by rw [← hqc]; exact hs, by rw [← hqc]; exact hu,
      TofOf (Conformance.mkWld cells) e, List.mem_map.mpr ⟨e, hx, rfl⟩, ?_, ?_⟩
    · rw [← hqc]
      exact mem_TofOf.mpr (mkWld_sliceOf_mem cells hlook)
    · intro hbeg
      have hcon := (hbegun e).mpr hbeg
      rw [hcon] at hnb
      exact absurd hnb (by decide)

/-! ## The G/W/U delivery tests, reflected

`delivered` is the guard family's conclusion vocabulary — `DeliveredB`'s three arms at
the tracked `(anchor, W)` — and `sealedWide` is the unseal family's exact trigger
(`SealedOn`, both polarities). The three call sites live in the order loop's delivery
discharge (`obodyDeliv`, fed by `oPlaceCommit`'s pre-placement domain lists); the
lemmas here are the Data-level readings the assembly consumes: `delivered_sound`
concludes `DeliveredB` from an accepted test at the tracked pair, and the domain
lemmas send the model's per-field hypotheses into the checker's filters, so the
assembly knows the loop tested every slice the fields obligate — `gwFilter_of_hyps`
for `guard`/`wake`'s shared pre-triple, `eligPair_of_hyps` for the G mark (pre) and
the wake's release (post), `sealedWide_iff` for the unseal trigger (pre) and
`uPost_of_hyps` for its post-filter. The recorded domain caveat: slices still owed
cells by a live pillar commitment are excluded from all three families (the checker's
`pillarHeldPre`), exactly as `owedReady` records — the guard field's own
`Gates … (owed T') σ.scaf` hypothesis excludes them on the model side, and the
wake/unseal exclusion is the same recorded reading (their delivery is their column's
continuation, re-judged when the deliverer lands). -/

/-- `sealedWide` against `SealedOn` — the wide gate-box form, both polarities: some
schematic gate cell of the slice is owned by a different pending slice that has
already begun (the cell itself need not be built). -/
theorem sealedWide_iff (cells : Array C3) {σ : State} {begun : Std.HashSet Nat}
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    {i : ℕ} {pending : List ℕ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size) :
    (Conformance.mkData (Conformance.mkWld cells)).sealedWide begun i pending = true ↔
      SealedOn σ (pending.map (TofOf (Conformance.mkWld cells)))
        (TofOf (Conformance.mkWld cells) i) := by
  simp only [Conformance.Data.sealedWide, mkData_w, Array.any_eq_true', List.any_eq_true]
  constructor
  · rintro ⟨p, hp, q, hq, htest⟩
    split at htest
    · rename_i g hlook
      simp only [Bool.and_eq_true, bne_iff_ne, ne_eq] at htest
      obtain ⟨⟨hgi, hgp⟩, hgb⟩ := htest
      have hgp' : g ∈ pending := by simpa using hgp
      refine ⟨TofOf (Conformance.mkWld cells) g, List.mem_map.mpr ⟨g, hgp', rfl⟩,
        TofOf_ne cells hgi (hpr g hgp'), (hbegun g).mp hgb,
        toPos p, mem_TofOf.mpr hp, toPos q,
        mem_TofOf.mpr (mkWld_sliceOf_mem cells hlook), ?_⟩
      exact (mem_gateCells_iff p q).mp hq
    · exact absurd htest (by decide)
  · rintro ⟨C, hC, hne, hbeg, p, hp, q, hq, hgb⟩
    obtain ⟨g, hgp, rfl⟩ := List.mem_map.mp hC
    have hgi : g ≠ i := fun he => hne (by rw [he])
    have hqg : ofPos q ∈ (Conformance.mkWld cells).slices[g]! :=
      mem_TofOf.mp (by simpa using hq)
    refine ⟨ofPos p, mem_TofOf.mp (by simpa using hp), ofPos q,
      (mem_gateCells_iff (ofPos p) (ofPos q)).mpr (by simpa using hgb), ?_⟩
    rw [mkWld_sliceOf_complete cells (hpr g hgp) hqg]
    simp only [Bool.and_eq_true, bne_iff_ne, ne_eq]
    exact ⟨⟨hgi, by simpa using hgp⟩, (hbegun g).mpr hbeg⟩

/-- **The delivery test, sound** — an accepted `delivered` at the tracked `(anchor, W)`
is the model's `DeliveredB` there, at any state the checker's built set renders and any
window the checker's cell list is a sublist of. Arm by arm: `walkReach` is `WalkReach`
(`walkReach_iff`); the window arm builds `ContB` — the fit via `shapes_sound` and
`fits_iff`/`cleanSh_iff`, the anchor from window membership, side-adjacency, or the
plane equality, the corridor via `liveReach_iff_escape_end` at the support's own
column (`shape_supp_inBox` pays the box condition); the wake arm is
`mintTouch_of_corridor` at the explicit `gap` record — first pillar cell in the
block's own column at the anchor plane, corridor cardinally beside it (`inBox_nbr`).
The `ScafPin` anchor is unreachable from the checker, which only strengthens the
test. -/
theorem delivered_sound (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hscaf : σ.scaf = ∅) (hbsub : ∀ p ∈ σ.built, p ∈ SchemOf cells)
    {window : List C3} {P : Finset Pos} (hP : ∀ x ∈ window, toPos x ∈ P)
    {anchor : ℤ} {j : ℕ}
    (h : (Conformance.mkData (Conformance.mkWld cells)).delivered built window anchor j
      = true) :
    DeliveredB (extOf (SchemOf cells)) (SchemOf cells) σ anchor P
      (TofOf (Conformance.mkWld cells) j \ σ.built) := by
  have hschemD : ∀ c : C3,
      (Conformance.mkData (Conformance.mkWld cells)).w.schem.contains c = true ↔
        toPos c ∈ SchemOf cells := fun c => mkWld_schem cells c
  simp only [Conformance.Data.delivered, mkData_w, Bool.or_eq_true, Bool.and_eq_true,
    Array.any_eq_true', List.any_eq_true, decide_eq_true_eq, beq_iff_eq] at h
  rcases h with (hwr | ⟨hy0, b, hb, hnb, s, hs, ⟨⟨⟨hfit, hcl⟩, hanch⟩, hcorr⟩⟩) |
    ⟨⟨hlvl, hy0⟩, b, hb, ⟨⟨hnb, hfit⟩, hcl⟩, d, hd, hnbr⟩
  · exact Or.inl ((walkReach_iff (D := Conformance.mkData (Conformance.mkWld cells))
      (i := j) (T := TofOf (Conformance.mkWld cells) j) (h := anchor)
      hschemD hbuilt (fun c => mem_TofOf.symm) hscaf).mp hwr)
  · -- the window arm: `ContB` at the tracked pair
    obtain ⟨S, hcorrS⟩ := shapes_sound b hs
    have hbnb : toPos b ∉ σ.built := fun hin => by
      rw [(hbuilt b).mpr hin] at hnb
      exact absurd hnb (by decide)
    have hesc : Escape (extOf (SchemOf cells)) σ anchor (S.support (toPos b)).col := by
      have he := (liveReach_iff_escape_end cells (s.supp.x, s.supp.z) hbuilt
        (shape_supp_inBox cells hs
          ((mkWld_schem cells b).mp (mkWld_slices_sub cells j b hb)))
        hy0 hbsub).mp hcorr
      rw [show (S.support (toPos b)).col = (s.supp.x, s.supp.z) from by
        rw [← hcorrS.2.1]; rfl]
      exact he
    refine Or.inr (Or.inl ⟨toPos b, Finset.mem_sdiff.mpr ⟨mem_TofOf.mpr hb, hbnb⟩, S,
      (fits_iff hcorrS hschemD hbuilt hscaf).mp hfit,
      (cleanSh_iff hcorrS hschemD hbuilt).mp hcl, ?_, hesc⟩)
    rcases hanch with (⟨x, hx, hxe⟩ | ⟨x, hx, d, hd, hxe⟩) | hpl
    · exact Or.inl (by rw [← hcorrS.2.1, ← hxe]; exact hP x hx)
    · refine Or.inr (Or.inl ⟨toPos x, hP x hx, d, by rwa [dirs_eq] at hd, ?_⟩)
      rw [← hcorrS.2.1, ← hxe]
      apply Pos.ext <;> simp [toPos, Conformance.C3.side, Pos.side]
    · refine Or.inr (Or.inr (Or.inl ?_))
      rw [← hcorrS.2.1]
      simpa using hpl
  · -- the wake arm: `MintTouch` through the explicit `gap` record
    have hcorrS : ShpOf b ⟨"gap", b.down 2, [b.down 1], b.y⟩ Shape.gap :=
      ⟨trivial, by simp [Shape.support], by simp [Shape.cells], rfl⟩
    have hbs : toPos b ∈ SchemOf cells :=
      (mkWld_schem cells b).mp (mkWld_slices_sub cells j b hb)
    have hbnb : toPos b ∉ σ.built := fun hin => by
      rw [(hbuilt b).mpr hin] at hnb
      exact absurd hnb (by decide)
    have hlev : ∀ q ∈ TofOf (Conformance.mkWld cells) j, q.y = anchor + 1 := by
      intro q hq
      rw [mkWld_lvl_of cells j q hq, hlvl]
    have hby : (toPos b).y = anchor + 1 := hlev (toPos b) (mem_TofOf.mpr hb)
    have hesc := (liveReach_iff_escape_end cells (b.x + d.1, b.z + d.2) hbuilt
      (inBox_nbr (bandCorr_mkWld cells).pad hbs (by rwa [dirs_eq] at hd))
      hy0 hbsub).mp hnbr
    refine Or.inr (Or.inr (mintTouch_of_corridor (c₀ := (toPos b).down) (rest := [])
      hlev (mem_TofOf.mpr hb) hbnb
      ((fits_iff hcorrS hschemD hbuilt hscaf).mp hfit)
      ((cleanSh_iff hcorrS hschemD hbuilt).mp hcl)
      rfl (by simp only [Pos.down_y]; omega) rfl hesc
      ⟨d, by rwa [dirs_eq] at hd, rfl⟩))

/-- **The G/W pre-domain filter, from the model's shared hypotheses** — the checker's
four-conjunct pre-triple that admits a slice to the guard/wake families: `Gates`'s
schematic conjunct drives `gatesOk`, `¬ Waiting` drives `!waiting`, and `¬ SealedOn`
drives both seal conjuncts through the adjudicated pair (`not_sealedOn_iff_checker`).
The checker's remaining conjunct (`!pillarHeldPre`) is the recorded pillar-commitment
caveat, supplied where consumed. -/
theorem gwFilter_of_hyps (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    {begun : Std.HashSet Nat}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hscaf : σ.scaf = ∅)
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    {i j : ℕ} {pending : List ℕ}
    (hpr : ∀ j' ∈ pending, j' < (Conformance.mkWld cells).slices.size)
    (hji : j ≠ i)
    (hg : ∀ b ∈ TofOf (Conformance.mkWld cells) j, ∀ q ∈ SchemOf cells,
      gateBox b q → q ∈ σ.built)
    (hw : ¬ Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j \ σ.built))
    (hns : ¬ SealedOn σ (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) j)) :
    (j != i && Conformance.gatesOk (Conformance.mkWld cells) built j &&
      (Conformance.mkData (Conformance.mkWld cells)).javaGatesOk pending j &&
      !(Conformance.mkData (Conformance.mkWld cells)).sealed begun j pending &&
      !(Conformance.mkData (Conformance.mkWld cells)).waiting built j) = true := by
  have hDw := mkData_w (Conformance.mkWld cells)
  have hschemD : ∀ c : C3,
      (Conformance.mkData (Conformance.mkWld cells)).w.schem.contains c = true ↔
        toPos c ∈ SchemOf cells := by
    rw [hDw]
    exact fun c => mkWld_schem cells c
  have hsliceD : ∀ j' : Nat, ∀ c : C3,
      c ∈ (Conformance.mkData (Conformance.mkWld cells)).w.slices[j']! ↔
        toPos c ∈ TofOf (Conformance.mkWld cells) j' := by
    rw [hDw]
    exact fun j' c => mem_TofOf.symm
  have hpendD : ∀ j' ∈ pending,
      j' < (Conformance.mkData (Conformance.mkWld cells)).w.slices.size := by
    rw [hDw]
    exact hpr
  have hgok : Conformance.gatesOk (Conformance.mkWld cells) built j = true :=
    (gatesOk_iff (fun c => mkWld_schem cells c) hbuilt (fun c => mem_TofOf.symm)).mpr hg
  have hgokD : Conformance.gatesOk (Conformance.mkData (Conformance.mkWld cells)).w
      built j = true := by
    rw [hDw]
    exact hgok
  have hpair := (not_sealedOn_iff_checker (cells := cells)
    (D := Conformance.mkData (Conformance.mkWld cells)) hDw hschemD hbuilt hsliceD
    (fun g hgp hne => TofOf_ne cells hne (hpr g hgp)) hbegun hpendD hgokD).mpr hns
  rw [Bool.and_eq_true] at hpair
  have hwn : (Conformance.mkData (Conformance.mkWld cells)).waiting built j = false :=
    Bool.eq_false_iff.mpr (fun hw' => hw ((waiting_iff hschemD hbuilt (hsliceD j)
      hscaf).mp hw'))
  simp only [Bool.and_eq_true, bne_iff_ne, ne_eq, Bool.not_eq_true']
  exact ⟨⟨⟨⟨hji, hgok⟩, hpair.2⟩, by simpa using hpair.1⟩, hwn⟩

/-- **The eligible/frozen pair, from the model's `¬ Held`/`¬ Frozen`** — the G mark at
the pre state and the wake's release test at the post state are one reading: `¬ Held`
is peel-eligibility in both polarities (`not_held_iff_elig`, `eligible_iff_end`), and
`¬ Frozen` refutes the checker's `frozen` through `frozen_sound`. -/
theorem eligPair_of_hyps (cells : Array C3) {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B)
    {j : ℕ} {pending : List ℕ}
    (hpr : ∀ j' ∈ pending, j' < (Conformance.mkWld cells).slices.size)
    (hj : j < (Conformance.mkWld cells).slices.size)
    (hnh : ¬ Held (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) j))
    (hfz : ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) B
      (TofOf (Conformance.mkWld cells) j)) :
    ((Conformance.mkData (Conformance.mkWld cells)).eligible j pending &&
      !(Conformance.mkData (Conformance.mkWld cells)).frozen built j pending) = true := by
  rw [Bool.and_eq_true, Bool.not_eq_true']
  refine ⟨(eligible_iff_end cells j pending hj).mpr (not_held_iff_elig.mp hnh), ?_⟩
  cases hfc : (Conformance.mkData (Conformance.mkWld cells)).frozen built j pending
  · rfl
  · exact absurd (frozen_sound cells hbuilt hpr hfc) hfz

/-- **The unseal family's post-filter, from the model's post-state hypotheses** —
`Gates`'s schematic conjunct, `¬ Waiting`, and the exact `¬ SealedOn`
(`sealedWide_iff`'s refutation side). The trigger side is `sealedWide_iff.mpr` itself
at the pre state. -/
theorem uPost_of_hyps (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    {begun : Std.HashSet Nat}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hscaf : σ.scaf = ∅)
    (hbegun : ∀ j : Nat, begun.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    {j : ℕ} {pending : List ℕ}
    (hpr : ∀ j' ∈ pending, j' < (Conformance.mkWld cells).slices.size)
    (hg : ∀ b ∈ TofOf (Conformance.mkWld cells) j, ∀ q ∈ SchemOf cells,
      gateBox b q → q ∈ σ.built)
    (hw : ¬ Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j \ σ.built))
    (hns : ¬ SealedOn σ (pending.map (TofOf (Conformance.mkWld cells)))
      (TofOf (Conformance.mkWld cells) j)) :
    (Conformance.gatesOk (Conformance.mkWld cells) built j &&
      !(Conformance.mkData (Conformance.mkWld cells)).waiting built j &&
      !(Conformance.mkData (Conformance.mkWld cells)).sealedWide begun j pending)
      = true := by
  have hschemD : ∀ c : C3,
      (Conformance.mkData (Conformance.mkWld cells)).w.schem.contains c = true ↔
        toPos c ∈ SchemOf cells := fun c => mkWld_schem cells c
  simp only [Bool.and_eq_true, Bool.not_eq_true']
  refine ⟨⟨(gatesOk_iff (fun c => mkWld_schem cells c) hbuilt
    (fun c => mem_TofOf.symm)).mpr hg, ?_⟩, ?_⟩
  · exact Bool.eq_false_iff.mpr (fun hw' => hw ((waiting_iff hschemD hbuilt
      (fun c => mem_TofOf.symm) hscaf).mp hw'))
  · exact Bool.eq_false_iff.mpr (fun hs' => hns ((sealedWide_iff cells hbegun hpr).mp hs'))

/-- **The death certificate for the parked-fresh class** — a slice the delivery
domains admit is `Serviceable` at the discharge state, and at every later state the
same facts re-admit it (gates are monotone under placements, and the domain's own
tests are re-judged per discharge), so the class of in-domain slices with no fit at
any plane is EMPTY by theorem. Gates⇒fit, by case analysis over the shape menu: a
BEGUN slice is 4-connected, so a built cell reaches the unbuilt remainder and the
built/unbuilt boundary serves a `lateral` fit — no pillar cells, clean for free, no
`waiting` fact consumed at all; a FRESH slice runs `shape_exists` off its good-slice
seed (a schematic gate is built by `gatesOk`, hence solid; the gateless floor slice is
seeded by the ground), and the domain's own `!waiting` upgrades the fit to clean
(`Waiting` is exactly "some fit is dirty"). This is why `Data.deliveryDomains`
carries no serviceability filter — the 2026-08-06 re-census's B/A "no fit" modes were
a classifier artifact, and the residue was pure plane. -/
theorem serviceable_of_domain (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hscaf : σ.scaf = ∅)
    {j : ℕ} (hj : j < (Conformance.mkWld cells).slices.size)
    (hgood : GoodSlice (SchemOf cells) (TofOf (Conformance.mkWld cells) j))
    (hg : Conformance.gatesOk (Conformance.mkWld cells) built j = true)
    (hw : (Conformance.mkData (Conformance.mkWld cells)).waiting built j = false)
    {b₀ : Pos} (hb₀ : b₀ ∈ TofOf (Conformance.mkWld cells) j) (hb₀n : b₀ ∉ σ.built) :
    Serviceable (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j \ σ.built) := by
  have hgate : ∀ b ∈ TofOf (Conformance.mkWld cells) j, ∀ q ∈ SchemOf cells,
      gateBox b q → q ∈ σ.built :=
    (gatesOk_iff (fun c => mkWld_schem cells c) hbuilt (fun c => mem_TofOf.symm)).mp hg
  by_cases hbeg : ∃ p ∈ TofOf (Conformance.mkWld cells) j, p ∈ σ.built
  · -- begun: the built/unbuilt boundary serves a `lateral` — clean for free
    obtain ⟨p, hpT, hpB⟩ := hbeg
    have key : ∀ c : Pos, Relation.ReflTransGen
        (sliceAdj (TofOf (Conformance.mkWld cells) j)) p c → c ∉ σ.built →
        ∃ x ∈ TofOf (Conformance.mkWld cells) j, x ∉ σ.built ∧
          ∃ s ∈ σ.built, ∃ d ∈ dirs, x = s.side d := by
      intro c hchain
      induction hchain with
      | refl => exact fun hc => absurd hpB hc
      | tail _hab hstep ih =>
        rename_i b' c'
        intro hc
        obtain ⟨hcT, d, hd, hEq⟩ := hstep
        subst hEq
        by_cases hb : b' ∈ σ.built
        · exact ⟨b'.side d, hcT, hc, b', hb, d, hd, rfl⟩
        · exact ih hb
    obtain ⟨x, hxT, hxn, s, hsB, d, hd, hxs⟩ :=
      key b₀ (mkWld_sliceConn cells hj p hpT b₀ hb₀) hb₀n
    subst hxs
    obtain ⟨d', hd', hrev⟩ := dirs_neg hd
    refine ⟨s.side d, Finset.mem_sdiff.mpr ⟨hxT, hxn⟩, .lateral d', ⟨hd', ?_, ?_⟩, ?_⟩
    · show σ.solid ((s.side d).side d')
      rw [hrev s]
      exact Or.inr (Or.inl hsB)
    · intro c hc
      simp [Shape.cells] at hc
    · intro c hc
      simp [Shape.cells] at hc
  · -- fresh: `shape_exists` off the good-slice seed; `!waiting` upgrades to clean
    push_neg at hbeg
    have hseed : ∃ b ∈ TofOf (Conformance.mkWld cells) j, ∃ q, gateBox b q ∧ σ.solid q := by
      obtain ⟨b, hb, q, hgq, hor⟩ := hgood.seeded
      exact ⟨b, hb, q, hgq,
        hor.elim (fun h => Or.inl h) (fun h => Or.inr (Or.inl (hgate b hb q h hgq)))⟩
    obtain ⟨b, hbT, sh, hfit⟩ :=
      shape_exists (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j)
        hgate hgood.closed hseed
    have hclean : ∀ c ∈ sh.cells b, ∀ q ∈ SchemOf cells, gateBox c q → q ∈ σ.built := by
      by_contra hnc
      push_neg at hnc
      obtain ⟨c, hc, q, hq, hgb, hnq⟩ := hnc
      have hwait : Waiting (SchemOf cells) σ (TofOf (Conformance.mkWld cells) j \ σ.built) :=
        ⟨b, Finset.mem_sdiff.mpr ⟨hbT, hbeg b hbT⟩, sh, hfit, c, hc, q, hq, hgb, hnq⟩
      have hw' := (waiting_iff (D := Conformance.mkData (Conformance.mkWld cells))
        (i := j) (T := TofOf (Conformance.mkWld cells) j)
        (fun c => mkWld_schem cells c) hbuilt (fun c => mem_TofOf.symm) hscaf).mpr hwait
      rw [hw] at hw'
      exact absurd hw' (by decide)
    exact ⟨b, Finset.mem_sdiff.mpr ⟨hbT, hbeg b hbT⟩, sh, hfit, hclean⟩

/-! ### The discharge, read off an accepted step

The loop-level threading that hands the tests above to the `replay_menu` assembly: a
`.yield` out of `obodyDeliv` with a held window is the sweep's acceptance
(`obodyDeliv_accept`), and the two `find?`-none readings turn `deliveryViolation = none`
into per-member executable delivery at the tracked window and the resolved plane — G
members outright, W members under the released eligible/frozen pair, U members under the
unsealed post-filter — where each member lands on `delivered_sound`, with the family
filters supplied by `gwFilter_of_hyps`/`eligPair_of_hyps`/`uPost_of_hyps`. -/

/-- **The delivery discharge, accepted** — a `.yield` out of `obodyDeliv` with a held
window means `deliveryViolation` answered `none` at the tracked window and the RESOLVED
plane (`Conformance.deliveryPlane`, the tracked anchor raised to the held feet hint): the
violation arm is `oFail`, a `.done`. This is the per-step acceptance the assembly reads
member by member through the two `find?`-none lemmas below. -/
theorem obodyDeliv_accept {t : Conformance.Trace} {step : Conformance.TStep} {r r'' : OSt}
    {dd : List (Nat × Bool) × List Nat} {dfeet : Int} {dname : String}
    (hd : oDeliv r = some (dd, dfeet, dname))
    (h : obodyDeliv t step r = .yield r'') :
    (oD t).deliveryViolation (oBuilt r) (oBegun r) (oPending r) (oWindow r)
      (Conformance.deliveryPlane (oAnchor r) dfeet) dd = none := by
  simp only [obodyDeliv, hd, oFail] at h
  split at h
  · injection h
  · assumption

/-- **The `find?`-none reading, guard/wake side** — an accepted sweep delivered every
G-marked member outright and every W member whose eligible/frozen pair is released at
the tested state: the sweep's first `find?` found nobody, so a member released either
way fails the violation test only by being delivered. -/
theorem deliveryViolation_none_guard {D : Data} {built : Std.HashSet C3}
    {begun : Std.HashSet Nat} {pending : List Nat} {window : List C3} {plane : Int}
    {dd : List (Nat × Bool) × List Nat} {j : Nat} {g : Bool}
    (h : D.deliveryViolation built begun pending window plane dd = none)
    (hmem : (j, g) ∈ dd.1)
    (hrel : g = true ∨ (D.eligible j pending && !D.frozen built j pending) = true) :
    D.delivered built window plane j = true := by
  simp only [Conformance.Data.deliveryViolation] at h
  split at h
  · exact absurd h (by simp)
  · rename_i hf
    have hx := List.find?_eq_none.mp hf (j, g) hmem
    simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', not_and] at hx
    have hor : g = true ∨
        (D.eligible j pending = true ∧ D.frozen built j pending = false) := by
      rcases hrel with hg | hw
      · exact Or.inl hg
      · rw [Bool.and_eq_true, Bool.not_eq_true'] at hw
        exact Or.inr hw
    cases hdd : D.delivered built window plane j
    · exact absurd hdd (hx hor)
    · rfl

/-- **The `find?`-none reading, unseal side** — an accepted sweep delivered every U
member that is gated, unwaiting and genuinely unsealed at the tested state: the sweep's
first `find?` found nobody, so the second family ran, and its `.map` answers `none` only
when that `find?` found nobody either. -/
theorem deliveryViolation_none_unseal {D : Data} {built : Std.HashSet C3}
    {begun : Std.HashSet Nat} {pending : List Nat} {window : List C3} {plane : Int}
    {dd : List (Nat × Bool) × List Nat} {j : Nat}
    (h : D.deliveryViolation built begun pending window plane dd = none)
    (hmem : j ∈ dd.2)
    (hpost : (Conformance.gatesOk D.w built j && !D.waiting built j &&
      !D.sealedWide begun j pending) = true) :
    D.delivered built window plane j = true := by
  simp only [Conformance.Data.deliveryViolation] at h
  split at h
  · exact absurd h (by simp)
  · rw [Option.map_eq_none_iff] at h
    have hx := List.find?_eq_none.mp h j hmem
    simp only [Bool.and_eq_true, Bool.not_eq_true', not_and] at hx
    rw [Bool.and_eq_true, Bool.and_eq_true, Bool.not_eq_true', Bool.not_eq_true'] at hpost
    cases hdd : D.delivered built window plane j
    · exact absurd hdd (hx hpost)
    · rfl

/-! ### The served slice is still pending

`MenuSide`'s first named obligation, discharged — but note WHERE it can be discharged. The
`.place` arm never tests `i ∈ pending`, and nothing in the order pass does; what rules it out
is the MOVEMENT pass's freshness test, through `OSync`. So this is a two-pass fact and cannot
live inside an order-pass-only predicate: `replay_menu` has to be stated through `OFull`,
exactly as `replay_physics` is, and `MenuSide` keeps the hypothesis. -/

/-- **`i ∈ oPending r`.** A slice off the pending list is fully built (`ODone`); the placed
cell belongs to slice `i` and the movement pass just refused it as already-solid if it were
built (`oplace_fresh`). -/
theorem oplace_pending {t : Conformance.Trace} {minX maxX minZ maxZ : Int}
    {p pes : C3} {f pey : Int} {cert : Conformance.Cert} {b b' : MSt} {c : OSt} {i : ℕ}
    (hfull : OFull t b c)
    (hm : mbody minX maxX minZ maxZ (.place p f pes pey cert) b = .yield b')
    (hi : (oW t).sliceOf.get? (oSh t p) = some i) :
    i ∈ oPending c := by
  by_contra hni
  have hb := hfull.2.2.2.2 i hni (oSh t p) (mkWld_sliceOf_mem _ hi)
  rw [oplace_fresh hfull.1 hfull.2.1 hm] at hb
  exact absurd hb (by decide)

/-- The two-pass payload the menu theorem was blocked on: at every accepted `.place` the
served slice is still pending — a fact of the MOVEMENT pass's freshness test carried to
the order state through `OFull` (`oplace_pending`), so it is threaded by the two-loop
induction and can never live inside an order-pass-only payload. -/
def PendingSide (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) : Prop :=
  match step with
  | .place p _ _ _ _ => ∀ i, (oW t).sliceOf.get? (oSh t p) = some i → i ∈ oPending r
  | _ => True

/-- **The threading** — `along_of_sync` run the other way round from
`orderAlong_of_pass`: the payload side is the ORDER loop, the acceptance side the
MOVEMENT loop (no sentinel — the movement pass runs the bare step list), and the
relation is `OFull` with its two arguments swapped. `hP` receives the movement arm's
`.yield`, which is exactly `oplace_pending`'s second hypothesis, and `hR` is
`ofull_yield` with its yield arguments swapped. -/
theorem pendingAlong_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat} {σ₀ : State}
    (hterr : t.terrain.isEmpty = false) (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y)
    (h0 : MReplay σ₀ (minit t)) (h : Conformance.replay t = .pass x k n) :
    Along (PendingSide t) (obody t) t.steps.toList (oinit t) := by
  obtain ⟨hmove, -⟩ := orderReplay_pass hterr h
  refine along_of_sync (f := obody t)
    (g := mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
    (R := fun (bo : OSt) (cm : MSt) => OFull t cm bo)
    (P := PendingSide t) (Q := fun cm => mtail cm = none)
    (sfx := [])
    (fun a cc cc' hd => ?_) (fun a b c c' hR hy => ?_)
    (fun a b b' c c' hR hf hg => ofull_yield hpos hR hg hf)
    t.steps.toList (oinit t) (minit t) (ofull_init t ⟨σ₀, h0⟩) ?_
  · obtain ⟨m, hm⟩ := mbody_done_msg hd
    simp [mtail, hm]
  · cases a
    case place p f pes pey cert => exact fun i hi => oplace_pending hR hy hi
    all_goals trivial
  · rw [List.append_nil, ← movementReplay_eq]
    exact hmove

/-- **The composite payload along the whole accepted run**: at every step, the menu
facts, the burst facts, and the pending fact at once. `MenuSide`'s first named
obligation is thereby dischargeable at every consumption site — `place_menu_item`
below is the per-item reading. -/
theorem menuBurstPendingAlong_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    {σ₀ : State}
    (hterr : t.terrain.isEmpty = false) (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y)
    (h0 : MReplay σ₀ (minit t)) (h : Conformance.replay t = .pass x k n) :
    Along (fun step r => (MenuSide t step r ∧ BurstSide t step r) ∧ PendingSide t step r)
      (obody t) t.steps.toList (oinit t) :=
  along_and t.steps.toList (oinit t) (menuOrBurstAlong_of_pass hterr h)
    (pendingAlong_of_pass hterr hpos h0 h)

/-- **One accepted `.place`, its menu facts unconditional on pendency**: `MenuSide`'s
payload with the served slice's pendency discharged by the threading — the ledger half
at every block, and at a scaffold-free first block the whole span item under the one
remaining reunion. -/
theorem place_menu_item {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r : OSt} {σ : State} {i : ℕ}
    (hm : MenuSide t (.place p f pes pey cert) r)
    (hp : PendingSide t (.place p f pes pey cert) r)
    (hren : ORender t r σ)
    (hi : (oW t).sliceOf.get? (oSh t p) = some i) :
    i ∈ oPending r ∧
      LedgerStep (extOf (SchemOf (t.blocks.map (oSh t))))
        (SchemOf (t.blocks.map (oSh t))) (theSlices (SchemOf (t.blocks.map (oSh t))))
        ((oPending r).map (TofOf (oW t))) σ.built (TofOf (oW t) i) ∧
      ((oScaf r).isEmpty = true → (oBegun r).contains i = false →
        ∃ (b : Pos) (S : Shape),
          MenuReunion (t.blocks.map (oSh t)) σ ((oPending r).map (TofOf (oW t)))
              (TofOf (oW t) i) b (f - oShift t) →
            Conforming (extOf (SchemOf (t.blocks.map (oSh t))))
              (SchemOf (t.blocks.map (oSh t)))
              (theSlices (SchemOf (t.blocks.map (oSh t))))
              ((oPending r).map (TofOf (oW t))) σ (TofOf (oW t) i) b S) := by
  have hip := hp i hi
  obtain ⟨h1, h2⟩ := hm σ hren i hi hip
  exact ⟨hip, h1, h2⟩

/-! ## The count-exactness payload: `post`'s two arms at every accepted `.place`

The `post` field's consumer reads the write `rem[i]! - 1` two ways: zero says the slice
completed (every cell in the successor `built`, the reading `ofull_yield` already runs),
nonzero says it continues — and the continuation arm owes a WITNESS, a cell of the slice
still unbuilt at the successor state. `OCnt`'s inequality can never give the second;
`OCntE` gives both, and it is a two-pass relation for the same reason `PendingSide` is —
exactness at the placed cell IS the movement pass's freshness. `oplace_count_arms` is the
per-step reading, `CountSide`/`countAlong_of_pass` the threading to every step of an
accepted run; the Finset bridge from `contains = false` to `(T \ insert b σ.built)` is
the assembly's, through `ORender`, not owed here. -/

/-- **The two arms at one accepted `.place`, in checker terms**: with the exact count at
the PRE state, the written `rem[i]!` is zero exactly when every cell of slice `i` is in
the successor `built` — nonzero, and some cell is not. -/
theorem oplace_count_arms {t : Conformance.Trace} {minX maxX minZ maxZ : Int}
    {p pes : C3} {f pey : Int} {cert : Conformance.Cert} {b b' : MSt} {c c' : OSt} {i : ℕ}
    (hfull : OFull t b c) (hE : OCntE t c)
    (hm : mbody minX maxX minZ maxZ (.place p f pes pey cert) b = .yield b')
    (ho : obody t (.place p f pes pey cert) c = .yield c')
    (_hi : (oW t).sliceOf.get? (oSh t p) = some i) :
    ((oRem c')[i]! = 0 → ∀ q ∈ (oW t).slices[i]!, (oBuilt c').contains q = true) ∧
      ((oRem c')[i]! ≠ 0 → ∃ q ∈ (oW t).slices[i]!, (oBuilt c').contains q = false) := by
  have hE' := ocntE_yield hfull hE hm ho
  constructor
  · intro h0 q hq
    have hz := hE' i
    rw [h0] at hz
    have hq0 := List.countP_eq_zero.mp hz q (Array.mem_toList_iff.mpr hq)
    simpa using hq0
  · intro hne
    have hpos : 0 < ((oW t).slices[i]! : Array C3).toList.countP
        (fun q => !(oBuilt c').contains q) := by
      rw [hE' i]
      omega
    obtain ⟨q, hq, hpq⟩ := List.countP_pos_iff.mp hpos
    exact ⟨q, Array.mem_toList_iff.mp hq, by simpa using hpq⟩

/-- The per-step payload: at a `.place`, both readings of the successor count at the
served slice. -/
def CountSide (t : Conformance.Trace) (step : Conformance.TStep) (r : OSt) : Prop :=
  match step with
  | .place p f pes pey cert => ∀ i, (oW t).sliceOf.get? (oSh t p) = some i →
      ∀ r', obody t (.place p f pes pey cert) r = .yield r' →
        ((oRem r')[i]! = 0 → ∀ q ∈ (oW t).slices[i]!, (oBuilt r').contains q = true) ∧
        ((oRem r')[i]! ≠ 0 → ∃ q ∈ (oW t).slices[i]!, (oBuilt r').contains q = false)
  | _ => True

/-- **The threading**, `pendingAlong_of_pass`'s twin at the exact count: `along_of_sync`
with the payload side the ORDER loop, the acceptance side the MOVEMENT loop, and the
relation `OFull` (swapped) carrying `OCntE` beside it. -/
theorem countAlong_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat} {σ₀ : State}
    (hterr : t.terrain.isEmpty = false) (hpos : ∀ p ∈ t.blocks, 0 ≤ p.y)
    (h0 : MReplay σ₀ (minit t)) (h : Conformance.replay t = .pass x k n) :
    Along (CountSide t) (obody t) t.steps.toList (oinit t) := by
  obtain ⟨hmove, -⟩ := orderReplay_pass hterr h
  refine along_of_sync (f := obody t)
    (g := mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
    (R := fun (bo : OSt) (cm : MSt) => OFull t cm bo ∧ OCntE t bo)
    (P := CountSide t) (Q := fun cm => mtail cm = none)
    (sfx := [])
    (fun a cc cc' hd => ?_) (fun a b c c' hR hy => ?_)
    (fun a b b' c c' hR hf hg => ⟨ofull_yield hpos hR.1 hg hf, ocntE_yield hR.1 hR.2 hg hf⟩)
    t.steps.toList (oinit t) (minit t) ⟨ofull_init t ⟨σ₀, h0⟩, ocntE_init t⟩ ?_
  · obtain ⟨m, hm⟩ := mbody_done_msg hd
    simp [mtail, hm]
  · cases a
    case place p f pes pey cert =>
      exact fun i hi r' ho => oplace_count_arms hR.1 hR.2 hy ho hi
    all_goals trivial
  · rw [List.append_nil, ← movementReplay_eq]
    exact hmove

/-! ### The Finset bridge: the count arms as the block item's `post` field

`oplace_count_arms` speaks `contains`; the block tiers' `post` field speaks
`T \ insert b σ.built`. The difference is two membership sends — `mem_TofOf` outward,
the built-set rendering inward — plus the pending list's own send: filtering the INDEX
list by `≠ i` is filtering the SLICE list by `≠ TofOf i`, because `TofOf` separates
in-range indices (`TofOf_ne`). `oplace_post_arms` assembles the three at one accepted
`.place`, in the exact disjunction shape `BraidConforming.post` /
`RetainedBlockConforming.post` state. The pending write's own reader is sharp on both
sides (`OStep`): the completion arm fires exactly when the written count is zero, which
is what lets the two arms line up with the count's. -/

/-- Every cell of the slice built at the successor state ⇒ its remainder is empty. -/
theorem sdiff_eq_empty_of_all_built {w : Wld} {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B) {i : ℕ}
    (h : ∀ q ∈ (w.slices[i]! : Array C3), built.contains q = true) :
    TofOf w i \ B = ∅ :=
  Finset.sdiff_eq_empty_iff_subset.mpr fun p hp => by
    simpa using (hbuilt (ofPos p)).mp (h (ofPos p) (mem_TofOf.mp (by simpa using hp)))

/-- One cell of the slice still unbuilt ⇒ its remainder is nonempty. -/
theorem sdiff_nonempty_of_unbuilt {w : Wld} {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B) {i : ℕ}
    (h : ∃ q ∈ (w.slices[i]! : Array C3), built.contains q = false) :
    (TofOf w i \ B).Nonempty := by
  obtain ⟨q, hq, hqb⟩ := h
  refine ⟨toPos q, Finset.mem_sdiff.mpr ⟨mem_TofOf.mpr hq, fun hin => ?_⟩⟩
  rw [(hbuilt q).mpr hin] at hqb
  exact absurd hqb (by decide)

/-- The pending list's send: the loop filters INDICES, the menu item filters SLICES, and
the two agree because distinct in-range indices name distinct slices. -/
theorem pendingMap_filter {t : Conformance.Trace} {pending : List ℕ} {i : ℕ}
    (hpr : ∀ j ∈ pending, j < (oW t).slices.size) :
    (pending.filter (fun x => x != i)).map (TofOf (oW t)) =
      (pending.map (TofOf (oW t))).filter (· ≠ TofOf (oW t) i) := by
  induction pending with
  | nil => rfl
  | cons j tl ih =>
    have hj : j < (oW t).slices.size := hpr j List.mem_cons_self
    have ihp := ih (fun k hk => hpr k (List.mem_cons_of_mem _ hk))
    by_cases hji : j = i
    · rw [hji]
      simp [List.filter_cons, ihp]
    · have hne : TofOf (oW t) j ≠ TofOf (oW t) i := TofOf_ne (t.blocks.map (oSh t)) hji hj
      simp [List.filter_cons, hji, hne, ihp]

/-- **The `post` field at one accepted `.place`**, off the exact-count payload and the
loop's own pending write: a zeroed successor count completes the slice and drops it from
the menu's remainder, a nonzero one names a cell still unbuilt and keeps the remainder
whole. This is `BraidConforming.post` / `RetainedBlockConforming.post` verbatim, at the
served slice and the placed cell. -/
theorem oplace_post_arms {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt} {σ : State} {i : ℕ}
    (hren : ORender t r σ)
    (hcs : CountSide t (.place p f pes pey cert) r)
    (ho : obody t (.place p f pes pey cert) r = .yield r')
    (hi : (oW t).sliceOf.get? (oSh t p) = some i) :
    ((TofOf (oW t) i \ insert (toPos (oSh t p)) σ.built).Nonempty ∧
        (oPending r').map (TofOf (oW t)) = (oPending r).map (TofOf (oW t))) ∨
      (TofOf (oW t) i \ insert (toPos (oSh t p)) σ.built = ∅ ∧
        (oPending r').map (TofOf (oW t)) =
          ((oPending r).map (TofOf (oW t))).filter (· ≠ TofOf (oW t) i)) := by
  obtain ⟨i', hi', hbuilt', -, hpend⟩ := obody_place_step ho
  have hii : i' = i := Option.some.inj (hi'.symm.trans hi)
  rw [hii] at hpend
  have hb' : ∀ q : C3, (oBuilt r').contains q = true ↔
      toPos q ∈ insert (toPos (oSh t p)) σ.built := by
    intro q
    rw [hbuilt', Std.HashSet.contains_insert, Bool.or_eq_true, beq_iff_eq, hren.1 q,
      Finset.mem_insert]
    constructor
    · rintro (rfl | h)
      · exact Or.inl rfl
      · exact Or.inr h
    · rintro (h | h)
      · exact Or.inl (toPos_injective h).symm
      · exact Or.inr h
  have harms := hcs i hi r' ho
  rcases hpend with ⟨hz, hfil⟩ | ⟨hnz, heq⟩
  · exact Or.inr ⟨sdiff_eq_empty_of_all_built hb' (harms.1 hz),
      by rw [hfil]; exact pendingMap_filter hren.2.2.2.2.1⟩
  · exact Or.inl ⟨sdiff_nonempty_of_unbuilt hb' (harms.2 hnz), by rw [heq]⟩

/-! ### The `route` field: the movement pass's own per-step run

`BraidConforming.route` offers `AccessibleFrom … σ.feet b` or `PlacedRun Ext schematic σ b`,
and the second disjunct is exactly what the movement pass verifies at a `.place`:
`replay_events` hands back a `WalkRun` from the pre-state to `mstep σ step`, which at the
`.place` arm IS `⟨insert (toPos p) σ.built, σ.scaf, (toPos p).up⟩` — `PlacedRun`'s successor
shape on the nose. The only gap is the exterior: the movement pass runs at
`OutOfBounds minX maxX minZ maxZ` and the item's `Ext` is the model's, so the run is widened
through the ingestion bounds. `Ext` enters `WalkRun` ONLY through `Justified`, hence only
through a teleport's `Maneuver`, hence only through `Walk.free`'s two exterior columns —
three one-line inductions. -/

theorem walk_extMono {Ext Ext' : ℤ × ℤ → Prop} (hmono : ∀ c, Ext c → Ext' c)
    {σ : State} {p q : Pos} (h : Walk Ext σ p q) : Walk Ext' σ p q := by
  induction h with
  | refl => exact .refl
  | step _ hadj hy hopen ih => exact .step ih hadj hy hopen
  | free _ hq hr hy ih => exact .free ih (hmono _ hq) (hmono _ hr) hy

theorem maneuver_extMono {Ext Ext' : ℤ × ℤ → Prop} (hmono : ∀ c, Ext c → Ext' c)
    {σ : State} {p q : Pos} (h : Maneuver Ext σ p q) : Maneuver Ext' σ p q := by
  cases h with
  | walk hw => exact .walk (walk_extMono hmono hw)
  | drop hw hadj hy hopen => exact .drop (walk_extMono hmono hw) hadj hy hopen

theorem justified_extMono {Ext Ext' : ℤ × ℤ → Prop} (hmono : ∀ c, Ext c → Ext' c)
    {σ : State} {e : Event} (h : Justified Ext σ e) : Justified Ext' σ e := by
  cases e <;> first | trivial | exact maneuver_extMono hmono h

theorem walkRun_extMono {Ext Ext' : ℤ × ℤ → Prop} (hmono : ∀ c, Ext c → Ext' c)
    {schematic : Finset Pos} {I : State → Prop} {σ σ' : State} {es : List Event}
    (h : WalkRun Ext schematic I σ es σ') : WalkRun Ext' schematic I σ es σ' := by
  induction h with
  | nil hI => exact .nil hI
  | cons hI hstep hj _ ih => exact .cons hI hstep (justified_extMono hmono hj) ih

/-- **`route`, at one accepted `.place`** — the block tiers' second disjunct, read off the
movement pass. The run is the arm's own verified movement, widened to the model's exterior
through the ingestion bounds. -/
theorem placedRun_of_mbody {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {minX maxX minZ maxZ : Int} {σ : State} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : MSt}
    (hext : ∀ c : Col, OutOfBounds minX maxX minZ maxZ c → Ext c)
    (hI : Inv schematic σ) (hinv : MReplay σ r) (hst : MStand r)
    (hord : OrderSide schematic σ (.place p f pes pey cert))
    (h : mbody minX maxX minZ maxZ (.place p f pes pey cert) r = .yield r') :
    PlacedRun Ext schematic σ (toPos p) := by
  obtain ⟨es, hrun, hbl⟩ :=
    replay_events (fun _ _ _ hI' hs => Inv.step hI' hs) hI hinv hst hord h
  exact ⟨es, mstep σ (.place p f pes pey cert), walkRun_extMono hext hrun, rfl, rfl, rfl,
    hbl⟩

/-! ## Adjudication: the raised exit, LANDED with the imprintable domain

The raised exit row is DEAD, and the ruling is the owed DOMAIN, not the exit scan. Under
the wide all-cells sweep the flat-only scan failed 2,775 traces (321 of them even against
the model's raised-arm conditions) — every failure a floating cell of an admitted slice
demanding an approach corridor one plane above the best flat exit. Those cells are not in
Java's registry: `Navmesh.descentThreat` ranges over IMPRINTED work only, and a work is
imprintable only with a face-adjacent solid neighbor (`Planner.supportable`; the
registration sweeps are face-contact-driven — the proximity unlock's touch test, the
post-placement neighbor sweep, the peel unlock's `supportable` filter). With
`strandReason`'s domain filtered to `imprintable` the flat-only scan is corpus-free —
91,004 traces, buckets unchanged, verdict lines byte-identical — PROVIDED the checker
carries `Navmesh.java:914`'s flat-leap arm, which is load-bearing at 53 instants in 51
traces (`leapOk`; the arm can only fire at `w.y = exitPlane` exactly, Java's
`escapeY == blockPos.y` seam, because a fired corridor at `w.y + 1` would have consumed
the case). The 2,775, the 321, and the 53 are the same seam seen three ways: worlds
whose crown slices unlock with most cells still floating — the trident's `{F,E,D,E,F}`
over one prong is the pinned example, Java imprinting only `D`, the E/F cells entering
the domain one placement at a time as the DEFEF chain stances them.

What survives, per guard, is `hey`: the RETAINED guarantee arm may sit one above its
stance (`checkCert`'s at-feet exit, the certificate's `bj` flag), and the raised form of
that single plane carries `AccessibleFrom`'s three executability conditions. It is a
fact about the escape certificate the movement pass verified, not about the scan, and
the `ResidentCert` row is its supplier. `hstand` is gone outright: the corridor
acceptance arm is stance-backed in the checker itself. -/

/-! ## The delivery window, threaded to its discharge instant

The `replay_menu` assembly consumes the G/W/U obligations a scaffold-free `.place`
writes (`oPlaceCommit`'s `windowDeliv` slot) at their DISCHARGE instant — the run's next
accepted non-pillar scaffold-free step. The readers here expose the arm's writes
(`oPlaceCommit_deliv`, the braidOk routing `oPlaceCommit_braid`, the post-state reserve
`oPlaceCommit_reserve`, the first-serve entry seal `oPlaceServe_entrySeal`), the pillar
bookkeeping arms' frame (`obody_pillar_fields`), and the prologue's acceptance at a held
window (`obody_deliv_accept`); `deliv_discharged` composes them along the run — the only
steps that can stand between a scaffold-free write and its discharge are the two pillar
bookkeeping arms, which preserve every field the discharge reads, so the verdict is
`deliveryViolation = none` at the WRITING state's own fields, which ARE the discharge
instant's. `along_decompose` and `accepted_at` are the prefix bridges that put a consumer
at an arbitrary decomposition point of an accepted run. -/

/-- **Consuming an `Along` at one decomposition point of an accepted run**: the payload
holds at the state the prefix computes, because acceptance forces every prefix step to
yield. -/
theorem along_decompose {α β : Type} {S : α → β → Prop} {g : α → β → ForInStep β}
    {Q : β → Prop} (hdone : ∀ a c c', g a c = .done c' → ¬ Q c') :
    ∀ (pre : List α) {a : α} {post : List α} (s : β),
      Along S g (pre ++ a :: post) s → Q (stepRun g (pre ++ a :: post) s) →
      S a (stepRun g pre s) := by
  intro pre
  induction pre with
  | nil => intro a post s hal _; exact hal.1
  | cons b pre' ih =>
    intro a post s hal hQ
    simp only [List.cons_append] at hal
    simp only [List.cons_append, stepRun] at hQ
    cases hg : g b s with
    | done c' => rw [hg] at hQ; exact absurd hQ (hdone b s c' hg)
    | yield c' =>
      rw [hg] at hQ
      have h2 := hal.2
      rw [hg] at h2
      simpa [stepRun, hg] using ih c' h2 hQ

/-- **The decomposition of an accepted order run at one step**: the step at the prefix's
state yields, and the run stays accepted from its post-state. -/
theorem accepted_at {t : Conformance.Trace} (pre : List Conformance.TStep)
    {a : Conformance.TStep} {post : List Conformance.TStep} {s : OSt}
    (hQ : ∃ y k m, otail t (stepRun (obody t) (pre ++ a :: post) s) = .pass y k m) :
    ∃ r', obody t a (stepRun (obody t) pre s) = .yield r' ∧
      ∃ y k m, otail t (stepRun (obody t) post r') = .pass y k m := by
  have hdone : ∀ (b : Conformance.TStep) (c c' : OSt), obody t b c = .done c' →
      ¬ ∃ y k m, otail t c' = .pass y k m := by
    intro b c c' hd
    obtain ⟨d, hd'⟩ := obody_done_fail hd
    rintro ⟨y, k, m, hx⟩
    rw [otail_of_fail hd'] at hx
    exact absurd hx (by simp)
  rw [stepRun_append_of_accept hdone pre (a :: post) s hQ] at hQ
  simp only [stepRun] at hQ
  cases hg : obody t a (stepRun (obody t) pre s) with
  | done rr => rw [hg] at hQ; exact absurd hQ (hdone _ _ _ hg)
  | yield r' => rw [hg] at hQ; exact ⟨r', rfl, hQ⟩

/-- `.place`, layer 6, the delivery-window write: an accepted commit holds the G/W/U
domains of the PRE-placement state — keyed at the stamped `begun` it received and the
live locks — with the placement's own verified feet hint, writes the no-strand guard in
the same breath, and stamps `begun` through. -/
theorem oPlaceCommit_deliv {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceCommit t p pes f pey i switches begun r = .yield r') :
    oDeliv r' = some ((oD t).deliveryDomains (oBuilt r) begun (oPending r) i
        (oChoices r ++ oAband r), f - oShift t, p.str) ∧
      oHeld r' = some (Conformance.MC3 (oSh t p) 0 1 0, oSh t pes, pey - oShift t,
        some i, p.str) ∧
      oBegun r' = begun := by
  simp only [oPlaceCommit, oFail] at h
  repeat' split at h
  all_goals first
    | (injection h; done)
    | (injection h with h; subst h; exact ⟨rfl, rfl, rfl⟩)

/-- `.place`, layer 6, the braidOk routing at a scaffold-free serve, with the router's
own verdict exposed for the assembly's case split: an ordinary serve re-bases the
tracked pair to its own landing, a retained serve keeps it. -/
theorem oPlaceCommit_braid {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceCommit t p pes f pey i switches begun r = .yield r')
    (hscaf : (oScaf r).isEmpty = true) :
    ((oD t).braidOk begun i (oPending r) (oSh t p).y = true ∧
        oAnchor r' = (oSh t p).y + 1 ∧
        oWindow r' = oSh t p :: (oWindow r).filter (fun q => q.y == (oSh t p).y)) ∨
      ((oD t).braidOk begun i (oPending r) (oSh t p).y = false ∧
        oAnchor r' = oAnchor r ∧ oWindow r' = oWindow r) := by
  simp only [oPlaceCommit, oFail] at h
  split at h
  · split at h
    · rename_i hbr
      refine Or.inl ⟨hbr, ?_⟩
      repeat' split at h
      all_goals first
        | (injection h; done)
        | (injection h with h; subst h; exact ⟨rfl, rfl⟩)
    · rename_i hbr
      refine Or.inr ⟨bool_of_not hbr, ?_⟩
      repeat' split at h
      all_goals first
        | (injection h; done)
        | (injection h with h; subst h; exact ⟨rfl, rfl⟩)
  · rename_i hsc
    exact absurd hscaf hsc

/-- `.place`, layer 6, the fourth `k3` test: an accepted scaffold-free commit passed the
untouched reserve at the POST state — the inserted block, the stamped `begun`, the
completion-filtered `pending`. -/
theorem oPlaceCommit_reserve {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceCommit t p pes f pey i switches begun r = .yield r')
    (hscaf : (oScaf r).isEmpty = true) :
    (oD t).reserveUntouchedOk ((oBuilt r).insert (oSh t p)) begun (oPending r')
      = true := by
  simp only [oPlaceCommit, oFail] at h
  repeat' split at h
  all_goals first
    | (injection h; done)
    | (rename_i hcond
       injection h with h
       subst h
       refine bool_of_not_not fun hcon => hcond ?_
       rw [hscaf, Bool.true_and]
       exact hcon)

/-- `.place`, layer 4's second test: a scaffold-free FIRST serve passed the entry seal at
the pre-stamp begun set. -/
theorem oPlaceServe_entrySeal {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : ℕ} {r r' : OSt}
    (h : oPlaceServe t p pes f pey i switches r = .yield r')
    (hb : (oBegun r).contains i = false) (hscaf : (oScaf r).isEmpty = true) :
    (oD t).entrySealOk (oBegun r) i (oPending r) = true := by
  simp only [oPlaceServe, oFail] at h
  rw [if_pos (show (!(oBegun r).contains i) = true by rw [hb]; rfl)] at h
  split at h
  · injection h
  · split at h
    · injection h
    · rename_i hcond
      refine bool_of_not_not fun hcon => hcond ?_
      rw [hscaf, Bool.true_and]
      exact hcon

/-- The two pillar bookkeeping arms write `oChoices`/`oAband` and NOTHING else: every
field the delivery discharge reads rides through them unchanged, which is what lets a
held window survive to its scaffold-free discharge instant intact. -/
theorem obody_pillar_fields {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (hrec : oRecordsPillar step = true) (h : obody t step r = .yield r') :
    oBuilt r' = oBuilt r ∧ oBegun r' = oBegun r ∧ oPending r' = oPending r ∧
      oWindow r' = oWindow r ∧ oAnchor r' = oAnchor r ∧ oDeliv r' = oDeliv r ∧
      oScaf r' = oScaf r ∧ oHeld r' = oHeld r := by
  cases step
  case pillarAbandon target cells =>
    simp only [obody] at h
    rw [if_neg (by simp [oRecordsPillar])] at h
    simp only [oarms] at h
    split at h <;>
      (injection h with h; subst h; exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩)
  case pillarChoice target name forced pcells =>
    simp only [obody] at h
    rw [if_neg (by simp [oRecordsPillar])] at h
    simp only [oarms, oFail] at h
    split at h
    · injection h
    · injection h with h; subst h; exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩
  all_goals simp [oRecordsPillar] at hrec

/-- **The prologue's delivery discharge, read off an accepted `obody` step.** At a
non-pillar step with the scaffold set empty the prologue runs, and a held window is
tested before any arm writes: acceptance is `deliveryViolation = none` at the held
window, the state's own tracked pair, and the resolved plane. -/
theorem obody_deliv_accept {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    {dd : List (Nat × Bool) × List Nat} {dfeet : Int} {dname : String}
    (hd : oDeliv r = some (dd, dfeet, dname)) (hrec : oRecordsPillar step = false)
    (hscaf : (oScaf r).isEmpty = true) (h : obody t step r = .yield r') :
    (oD t).deliveryViolation (oBuilt r) (oBegun r) (oPending r) (oWindow r)
      (Conformance.deliveryPlane (oAnchor r) dfeet) dd = none := by
  simp only [obody, oFail] at h
  rw [if_pos (show (!oRecordsPillar step && (oScaf r).isEmpty) = true by
    rw [hrec, hscaf]; rfl)] at h
  split at h
  · -- a guard is held: P1 clears it, P3 either fails (killed) or hands the CLEARED
    -- state to `obodyDeliv` — every field the discharge reads is `r`'s own, so the
    -- accept reading is taken at the explicit cleared tuple and transported by defeq
    split at h
    · split at h <;> injection h
    · exact obodyDeliv_accept
        (r := ⟨r.fst, oAband r, oBegun r, oBorn r, oBuilt r, oBurst r, none, oLast r,
          oPending r, oChoices r, oPrev r, oRem r, oScaf r, oSealing r, oSolid r,
          oSwitches r, oUnlock r, oAnchor r, oWindow r, oDeliv r, oWoken r⟩) hd h
  · exact obodyDeliv_accept hd h

/-- **The held window reaches its discharge intact.** From any state of an accepted run
that holds a delivery window at a scaffold-free instant, the run's next non-pillar step
discharges it, and the only steps the run can interpose are the pillar bookkeeping arms,
which preserve every field the discharge reads — so the verdict is
`deliveryViolation = none` at THIS state's built/begun/pending/window/anchor, which is
exactly the discharge instant's own reading. The slot/guard pairing hypothesis holds
wherever a consumer stands: `.place` writes both slots in one breath
(`oPlaceCommit_deliv`), and `r.fst = none` is `obody_yield_slot`. -/
theorem deliv_discharged {t : Conformance.Trace} :
    ∀ (l : List Conformance.TStep) (r : OSt),
      (∃ y k m, otail t (stepRun (obody t) l r) = .pass y k m) →
      r.fst = none → ((oDeliv r).isSome = true → (oHeld r).isSome = true) →
      ∀ (dd : List (Nat × Bool) × List Nat) (dfeet : Int) (dname : String),
        oDeliv r = some (dd, dfeet, dname) → (oScaf r).isEmpty = true →
        (oD t).deliveryViolation (oBuilt r) (oBegun r) (oPending r) (oWindow r)
          (Conformance.deliveryPlane (oAnchor r) dfeet) dd = none := by
  intro l
  induction l with
  | nil =>
    intro r hacc hfst hpair dd dfeet dname hd hscaf
    obtain ⟨y, k, m, hx⟩ := hacc
    simp only [stepRun, otail, hfst] at hx
    obtain ⟨⟨gp, gpes, gpey, gsl, gn⟩, hh⟩ :=
      Option.isSome_iff_exists.mp (hpair (by rw [hd]; rfl))
    rw [hh] at hx
    simp at hx
  | cons a tl ih =>
    intro r hacc hfst hpair dd dfeet dname hd hscaf
    simp only [stepRun] at hacc
    cases hga : obody t a r with
    | done rr =>
      rw [hga] at hacc
      obtain ⟨y, k, m, hx⟩ := hacc
      obtain ⟨d, hd'⟩ := obody_done_fail hga
      rw [otail_of_fail hd'] at hx
      exact absurd hx (by simp)
    | yield r₂ =>
      rw [hga] at hacc
      cases hrec : oRecordsPillar a with
      | false => exact obody_deliv_accept hd hrec hscaf hga
      | true =>
        obtain ⟨hbu, hbe, hpe, hwi, han, hde, hsc, hhe⟩ := obody_pillar_fields hrec hga
        have hres := ih r₂ hacc (obody_yield_slot hga)
          (by rw [hde, hhe]; exact hpair) dd dfeet dname
          (by rw [hde]; exact hd) (by rw [hsc]; exact hscaf)
        rw [hbu, hbe, hpe, hwi, han] at hres
        exact hres

/-! ### The domain membership rows, and the `begunPre` recovery

`deliveryViolation`'s two `find?`-none readings (`deliveryViolation_none_guard`,
`deliveryViolation_none_unseal`) consume MEMBERSHIP in the held domain lists; the rows
here supply it from the definition's filters verbatim. The filters are keyed at the
`begunPre` recovery of the pre-stamp begun set, and the two recovery lemmas say it is
exact in both serve cases — pointwise, which is all the seal tests consume. The lock
conjunct (`pillarHeldPre`) is the callers' business, per the recorded caveat. -/

/-- A member survives a filterMap whose body is an accepted `if`. -/
theorem mem_filterMap_of_ite {α β : Type} {C : α → Bool} {f : α → β} {l : List α} {a : α}
    (ha : a ∈ l) (hC : C a = true) :
    f a ∈ l.filterMap (fun x => if C x then some (f x) else none) := by
  refine List.mem_filterMap.mpr ⟨a, ha, ?_⟩
  simp [hC]

/-- **G/W membership in the delivery domains** — a pending slice whose pre-placement
filter passes is on the guard/wake list, marked by its own eligible/frozen pair. The
condition is the definition's filter verbatim, `begunPre` and the lock test inlined. -/
theorem deliveryDomains_mem_gw (D : Conformance.Data) (built : Std.HashSet C3)
    (begun : Std.HashSet Nat) (pending : List Nat) (i : Nat)
    (locks : List (Conformance.RecordedPillarChoice × Nat)) {j : Nat} (hj : j ∈ pending)
    (hcond : (j != i && Conformance.gatesOk D.w built j && D.javaGatesOk pending j &&
        !D.sealed (if (D.w.slices[i]!).all (fun q => !built.contains q) then
          begun.erase i else begun) j pending &&
        !D.waiting built j &&
        !(locks.any fun active =>
          match D.w.sliceOf.get? active.1.target with
          | none => false
          | some k => k == j && (Conformance.pillarNext active).isSome)) = true) :
    (j, D.eligible j pending && !D.frozen built j pending) ∈
      (D.deliveryDomains built begun pending i locks).1 := by
  simp only [Conformance.Data.deliveryDomains]
  exact mem_filterMap_of_ite hj hcond

/-- **U membership in the delivery domains** — a pending slice wide-sealed at the
pre-placement `begunPre` is on the unseal list. -/
theorem deliveryDomains_mem_u (D : Conformance.Data) (built : Std.HashSet C3)
    (begun : Std.HashSet Nat) (pending : List Nat) (i : Nat)
    (locks : List (Conformance.RecordedPillarChoice × Nat)) {j : Nat} (hj : j ∈ pending)
    (hcond : (j != i &&
        D.sealedWide (if (D.w.slices[i]!).all (fun q => !built.contains q) then
          begun.erase i else begun) j pending &&
        !(locks.any fun active =>
          match D.w.sliceOf.get? active.1.target with
          | none => false
          | some k => k == j && (Conformance.pillarNext active).isSome)) = true) :
    j ∈ (D.deliveryDomains built begun pending i locks).2 := by
  simp only [Conformance.Data.deliveryDomains]
  exact List.mem_filter.mpr ⟨hj, hcond⟩

/-- At a FIRST serve `deliveryDomains`' `begunPre` recovers exactly the pre-stamp begun
set: no cell of an unbegun slice is built, so the all-unbuilt test fires — and the erase
takes back exactly the stamp. -/
theorem begunPre_first (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    {begun0 : Std.HashSet Nat}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hbegun : ∀ j : Nat, begun0.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    {i : ℕ} (hib : begun0.contains i = false) :
    ((Conformance.mkWld cells).slices[i]!).all (fun q => !built.contains q) = true ∧
      ∀ g : ℕ, ((begun0.insert i).erase i).contains g = begun0.contains g := by
  constructor
  · refine Array.all_eq_true'.mpr fun q hq => ?_
    cases hc : built.contains q with
    | false => rfl
    | true =>
      exfalso
      have hbeg : Begun σ (TofOf (Conformance.mkWld cells) i) :=
        ⟨toPos q, mem_TofOf.mpr hq, (hbuilt q).mp hc⟩
      rw [(hbegun i).mpr hbeg] at hib
      exact absurd hib (by decide)
  · intro g
    rw [Std.HashSet.contains_erase, Std.HashSet.contains_insert]
    cases hg : (i == g) with
    | false => simp
    | true =>
      have hgi : i = g := beq_iff_eq.mp hg
      subst hgi
      simp [hib]

/-- At a NON-first serve the all-unbuilt test cannot fire — a begun slice has a built
cell — so `begunPre` is the incoming begun set unchanged. -/
theorem begunPre_begun (cells : Array C3) {built : Std.HashSet C3} {σ : State}
    {begun0 : Std.HashSet Nat}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ σ.built)
    (hbegun : ∀ j : Nat, begun0.contains j = true ↔
      Begun σ (TofOf (Conformance.mkWld cells) j))
    {i : ℕ} (hib : begun0.contains i = true) :
    ((Conformance.mkWld cells).slices[i]!).all (fun q => !built.contains q) = false := by
  obtain ⟨p, hpT, hpB⟩ := (hbegun i).mp hib
  cases hall : ((Conformance.mkWld cells).slices[i]!).all (fun q => !built.contains q) with
  | false => rfl
  | true =>
    exfalso
    have hq := Array.all_eq_true'.mp hall (ofPos p) (mem_TofOf.mp (by simpa using hpT))
    rw [(hbuilt (ofPos p)).mpr (by simpa using hpB)] at hq
    exact absurd hq (by decide)

/-- **`reserveOk` refutes `Frozen` at the served slice** — the ledger's L5 row already
carries the item's `nf` field: a frozen slice names a dangered unseeded ring whose every
unbuilt direct support lies inside it, and `reserveOk` demands of every such ring a
support OUTSIDE the served slice or a seed — the same rows, negated. Routed through
`frozen_complete`, so the contradiction is purely Boolean. -/
theorem reserveOk_not_frozen (cells : Array C3) {built : Std.HashSet C3} {B : Finset Pos}
    (hbuilt : ∀ q : C3, built.contains q = true ↔ toPos q ∈ B)
    {i : ℕ} {pending : List ℕ}
    (hpr : ∀ j ∈ pending, j < (Conformance.mkWld cells).slices.size)
    (hres : (Conformance.mkData (Conformance.mkWld cells)).reserveOk built i pending
      = true) :
    ¬ Frozen (extOf (SchemOf cells)) (SchemOf cells) (theSlices (SchemOf cells))
      (pending.map (TofOf (Conformance.mkWld cells))) B
      (TofOf (Conformance.mkWld cells) i) := by
  intro hF
  have hfz := frozen_complete cells hbuilt hpr hF
  simp only [Conformance.Data.frozen, mkData_w, List.any_eq_true, Bool.and_eq_true,
    bne_iff_ne, ne_eq, Bool.not_eq_true', List.isEmpty_eq_false_iff,
    List.all_eq_true] at hfz
  obtain ⟨iR, hiRm, hiRne, ⟨⟨hne, hall⟩, hgs⟩, iU, hiUm, ⟨hiUi, hiUR⟩, hdr⟩ := hfz
  simp only [Conformance.Data.reserveOk, mkData_w, List.all_eq_true, Bool.or_eq_true,
    beq_iff_eq, Bool.not_eq_true'] at hres
  rcases hres iR hiRm with ((hii | hnd) | hany) | hgs'
  · exact hiRne hii
  · have hy : (pending.any fun iU' => iU' != i && iU' != iR &&
        (Conformance.mkData (Conformance.mkWld cells)).drains iR iU') = true :=
      List.any_eq_true.mpr ⟨iU, hiUm, by
        simp only [Bool.and_eq_true, bne_iff_ne, ne_eq]
        exact ⟨⟨hiUi, hiUR⟩, hdr⟩⟩
    rw [hy] at hnd
    exact absurd hnd (by decide)
  · obtain ⟨q, hq, hqt⟩ := List.any_eq_true.mp hany
    rw [hall q hq] at hqt
    exact absurd hqt (by decide)
  · rw [hgs'] at hgs
    exact absurd hgs (by decide)

/-! ### The `.place` write dossier, threaded to the accepted step

The assembly consumes the commit-level writes at the OBODY level: one dossier per
accepted scaffold-free `.place`, keyed at the stamped `begun`, with the first-serve
discriminator and the entry seal riding the same existential. The chaining is the
`_gates` template through the six layers and the prologue. -/

/-- The `.place` arm's writes at a scaffold-free serve, keyed at the stamped `begun`:
the delivery-window slot (the PRE-state G/W/U domains with the placement's own feet
hint), the held no-strand guard, the stamp itself, the post-state untouched reserve,
and the braidOk routing of the tracked pair. -/
def OPlaceDossier (t : Conformance.Trace) (p pes : C3) (f pey : Int) (i : Nat)
    (begun : Std.HashSet Nat) (r r' : OSt) : Prop :=
  oDeliv r' = some ((oD t).deliveryDomains (oBuilt r) begun (oPending r) i
      (oChoices r ++ oAband r), f - oShift t, p.str) ∧
    oHeld r' = some (Conformance.MC3 (oSh t p) 0 1 0, oSh t pes, pey - oShift t,
      some i, p.str) ∧
    oBegun r' = begun ∧
    (oD t).reserveUntouchedOk ((oBuilt r).insert (oSh t p)) begun (oPending r')
      = true ∧
    (((oD t).braidOk begun i (oPending r) (oSh t p).y = true ∧
        oAnchor r' = (oSh t p).y + 1 ∧
        oWindow r' = oSh t p :: (oWindow r).filter (fun q => q.y == (oSh t p).y)) ∨
      ((oD t).braidOk begun i (oPending r) (oSh t p).y = false ∧
        oAnchor r' = oAnchor r ∧ oWindow r' = oWindow r))

theorem oPlaceCommit_dossier {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceCommit t p pes f pey i switches begun r = .yield r')
    (hscaf : (oScaf r).isEmpty = true) :
    OPlaceDossier t p pes f pey i begun r r' :=
  ⟨(oPlaceCommit_deliv h).1, (oPlaceCommit_deliv h).2.1, (oPlaceCommit_deliv h).2.2,
    oPlaceCommit_reserve h hscaf, oPlaceCommit_braid h hscaf⟩

theorem oPlaceLedger_dossier {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {begun : Std.HashSet Nat} {r r' : OSt}
    (h : oPlaceLedger t p pes f pey i switches begun r = .yield r')
    (hscaf : (oScaf r).isEmpty = true) :
    OPlaceDossier t p pes f pey i begun r r' := by
  simp only [oPlaceLedger, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceCommit_dossier h hscaf

/-- Layer 4 introduces the stamp: the dossier's `begun'` is the stamped set, and at a
first serve the entry seal rides along. -/
theorem oPlaceServe_dossier {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceServe t p pes f pey i switches r = .yield r')
    (hscaf : (oScaf r).isEmpty = true) :
    ∃ begun', (((oBegun r).contains i = false ∧ begun' = (oBegun r).insert i ∧
        (oD t).entrySealOk (oBegun r) i (oPending r) = true) ∨
      ((oBegun r).contains i = true ∧ begun' = oBegun r)) ∧
      OPlaceDossier t p pes f pey i begun' r r' := by
  cases hb : (oBegun r).contains i with
  | false =>
    refine ⟨(oBegun r).insert i, Or.inl ⟨rfl, rfl, oPlaceServe_entrySeal h hb hscaf⟩, ?_⟩
    simp only [oPlaceServe, oFail] at h
    rw [if_pos (show (!(oBegun r).contains i) = true by rw [hb]; rfl)] at h
    repeat' split at h
    all_goals first | injection h | exact oPlaceLedger_dossier h hscaf
  | true =>
    refine ⟨oBegun r, Or.inr ⟨rfl, rfl⟩, ?_⟩
    simp only [oPlaceServe, oFail] at h
    rw [if_neg (show ¬((!(oBegun r).contains i) = true) by rw [hb]; decide)] at h
    exact oPlaceLedger_dossier h hscaf

theorem oPlaceLock_dossier {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i switches : Nat} {r r' : OSt}
    (h : oPlaceLock t p pes f pey i switches r = .yield r')
    (hscaf : (oScaf r).isEmpty = true) :
    ∃ begun', (((oBegun r).contains i = false ∧ begun' = (oBegun r).insert i ∧
        (oD t).entrySealOk (oBegun r) i (oPending r) = true) ∨
      ((oBegun r).contains i = true ∧ begun' = oBegun r)) ∧
      OPlaceDossier t p pes f pey i begun' r r' := by
  simp only [oPlaceLock, oFail] at h
  repeat' split at h
  all_goals first | injection h | exact oPlaceServe_dossier h hscaf

theorem oPlaceRest_dossier {t : Conformance.Trace} {p pes : C3} {f pey : Int} {r r' : OSt}
    (h : oPlaceRest t p pes f pey r = .yield r')
    (hscaf : (oScaf r).isEmpty = true) :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧
      ∃ begun', (((oBegun r).contains i = false ∧ begun' = (oBegun r).insert i ∧
          (oD t).entrySealOk (oBegun r) i (oPending r) = true) ∨
        ((oBegun r).contains i = true ∧ begun' = oBegun r)) ∧
        OPlaceDossier t p pes f pey i begun' r r' := by
  simp only [oPlaceRest, oFail] at h
  split at h
  · injection h
  · rename_i i heq
    refine ⟨i, heq, ?_⟩
    (repeat' split at h)
    all_goals exact oPlaceLock_dossier h hscaf

theorem oarms_place_dossier {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : oarms t (.place p f pes pey cert) r = .yield r')
    (hscaf : (oScaf r).isEmpty = true) :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧
      ∃ begun', (((oBegun r).contains i = false ∧ begun' = (oBegun r).insert i ∧
          (oD t).entrySealOk (oBegun r) i (oPending r) = true) ∨
        ((oBegun r).contains i = true ∧ begun' = oBegun r)) ∧
        OPlaceDossier t p pes f pey i begun' r r' := by
  simp only [oarms, oPlaceBurst, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oPlaceRest_dossier h hscaf; exact hh)

/-- **The `.place` writes, read off an accepted scaffold-free step** — the dossier the
`replay_menu` assembly consumes at the decomposition point: the served slice, the
stamped `begun` with the first-serve discriminator and the entry seal, the
delivery-window write keyed at the PRE state, the held guard, the post-state untouched
reserve, and the braidOk routing of the tracked pair. -/
theorem obody_place_dossier {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.place p f pes pey cert) r = .yield r')
    (hscaf : (oScaf r).isEmpty = true) :
    ∃ i, (oW t).sliceOf.get? (oSh t p) = some i ∧
      ∃ begun', (((oBegun r).contains i = false ∧ begun' = (oBegun r).insert i ∧
          (oD t).entrySealOk (oBegun r) i (oPending r) = true) ∨
        ((oBegun r).contains i = true ∧ begun' = oBegun r)) ∧
        OPlaceDossier t p pes f pey i begun' r r' := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_place_dossier h hscaf; exact hh)

theorem oarms_place_scaf {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : oarms t (.place p f pes pey cert) r = .yield r') : oScaf r' = oScaf r := by
  simp only [oarms] at h
  exact (oPlaceBurst_keep h).2

/-- A `.place` never touches the scaffold set — the obody-level frame that carries
`(oScaf r').isEmpty` past the placement to `deliv_discharged`'s call site. -/
theorem obody_place_scaf {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (h : obody t (.place p f pes pey cert) r = .yield r') : oScaf r' = oScaf r := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first | injection h | (have hh := oarms_place_scaf h; exact hh)

/-! ## Handoff: the remaining track

One track is left. It is written here at the level of detail that made the last five rounds
cheap: the statement, the order, and the traps already found.

**A standing gate for any round that touches `Conformance.lean`.** `Conformance` is only a
`lean_exe` root, not in `defaultTargets`, and **`Reflect`'s module trace does not record it
as a dependency at all**. So `lake build` leaves `Reflect`'s olean cached against a
`Conformance` that no longer exists, and `lake build conformance` first is NOT enough —
that rebuilds the exe and silently widens the inconsistency. `touch` does not help either
(lake hashes content, not mtime). The only way to recompile `Reflect` against a changed
`Conformance` is to delete `.lake/build/lib/lean/Reflect.olean` (and its `.trace`), or to
edit `Reflect.lean` in the same round. A round that changes only `Conformance.lean` and
reports a green `lake build` has verified nothing.

**The pin.** The current provisional pin and verdict-lines bar are recorded in the
closing round section of this handoff. A pure-proof round must leave `Conformance.lean`
untouched; an executable round replaces the pin and re-runs the whole Track-A protocol
(unit, the tamper suite, the 91,004-trace sweep against the standing bar) before
recording a new one.

**All six rows are landed, and S4's target is named.** What is left is not a row but an
ASSEMBLY, and it is blocked on two things that are decisions rather than proofs — see "The
three obligations" below and "What blocks `replay_menu`" at the end. The burst ruling
(`BurstSide` and its two corollaries) is the ASSEMBLY's other half and is landed: it says what
a burst contributes as a menu item, which is the one thing the item-by-item reading of a run
was previously silent about.

### The menu theorem

**The statement, landed.** `MenuSide` and `menuAlong_of_pass` are above. The end theorem
`replay_menu` is one `Along`-consumption away and is deliberately not written yet: it should
be written once the three obligations `MenuSide` names are discharged, so that the headline
does not carry hypotheses that read as scope caveats.

The physics theorem is about `Step`; this one is about the SCHEDULE, and it is what makes
the corpus evidence about `BlockSched`/`BraidSched` rather than about physics. Do not fuse
them.

**What it needs, in dependency order.** Only the SOUND direction of each row is needed
(checker accepts ⇒ model proposition); a checker stricter than the model costs nothing —
except where a row is consumed NEGATED, and then the biconditional is compulsory.

1. **LANDED.** `drains ↔ Drains` and `gapSeeded ↔ GapSeeded` (biconditionals, because
   `frozen` and `reserveOk` read them negated), `frozen → Frozen`, and
   `reserveOk → Reserved` at the post-slice state. See "The reservation cluster" above.
2. **LANDED (`enterable_sound`), and one gap sharpened.** The three arms are not a field of
   `Conforming` at all — they are `DeliveredB`'s three disjuncts (`Braid.lean:424`). The row
   states what each arm actually gives, at the given block and shape, with the corridors
   stopping at `FloodReach`; see "The positional cluster" above. Two things a successor
   must not re-derive and one that is still open.
   (a) The `last` arm lands on `Cont` (`Strategy.lean:518`), NOT `ContB` (`Braid.lean:329`):
   `ContB` demands `Escape Ext σ h (sh.support b).col` and the checker's arm does not test
   it. Take that corridor from the placement's `escapeCert` in the movement pass; do not
   conjure it.
   (b) **RESOLVED, by narrowing the checker.** The wake arm's two shapes deliver against
   different model disjuncts — `gap` against `MintTouch` (its first pillar cell is
   `b.down`, so the any-neighbour test is exactly the model's `colAdj`), `diag2` against
   `ContB` (first cell one step over; the four block-adjacent columns are *disjoint* from
   `MintTouch`'s targets, while `ContB` wants the corridor AT `(sh.support b).col`, which
   is one of them). `Data.enterable` now pins that column for `diag2` and keeps
   any-neighbour for `gap`. Corpus-free, and verified as such: 91,004 traces, 0 skip,
   0 fail, verdict-lines md5 `618ba31591fc44e71dc2c5f647304ebc` — the standing bar,
   byte-for-byte. Every real `diag2` wake corridor was already at the support column.
   (c) `MintTouch`'s opening `∀ q ∈ R, q.y = h + 1` still closes on `mkWld_lvl_of` /
   `level_iff` — that part of the first scout stands.
3. **LANDED (`preemptOk_sound`).** Stated at the checker's own plane, unconditional. Note
   for whoever spends the completeness half of `frozen`: `preemptOk` does NOT need it —
   `¬ Frozen` is consumed by contradiction against the checker's positive disjunct, so
   `frozen_sound` suffices.
4. **LANDED (`checkStep_eq`, `checkStep_none`, `conforming_of_csTests`).** The five-layer
   decomposition is as drafted, and the drafting was right down to the `MProd` order; the
   only surprise was pleasant, that the elaborated body is a chain of nine real join points
   (`have __do_jp := fun best bestRank y => …`) and duplicates nothing, so the layers close
   the `rfl` bridge on the first attempt. What the row does NOT give is the two positional
   fields unconditionally: `below` and `preempt` are stated under `MenuReunion`, and the
   section header above records why the feet hint cannot be made to reconcile from
   `checkStep`'s own tests. `preemptOk_sound`'s plane note was exactly right — the residue
   is `AccessAll`, i.e. row (5).
5. **LANDED (`srRun_eq`, `srTail_sound`, `strandReason_sound`), re-landed at the
   imprintable domain.** The conclusion is per-domain-block `AccessibleFrom` at the perch
   — or `FlatLeapAccess` for the flat-leap arms — gated on `Conformance.imprintable`
   (`imprintable_iff` reads it into the model's `Imprintable`), so it meets
   `MenuReunion`'s reunion shape with the domain gate carried. The row originally
   uncovered FOUR places where the checker was looser than the model, all permissive.
   Two closed on the spot (the landing column, through `Inv.openSky`; the flood plane's
   sign). The other two are now CHECKER TESTS, per the imprintable-domain ruling: the
   exit scan is flat-only (`srExit_climb` needs nothing) and the corridor arm is
   stance-backed. What survives is `hey` — the retained guarantee's plane may sit one
   above its stance (`checkCert`'s `bj` exit), one point-fact per guard, the
   `ResidentCert` row's fact to supply.
6. **LANDED (`checkPillarChoice_none`, `checkPillarChoice_side`), and one obligation
   uncovered.** Ten of `PillarOperational`'s sixteen fields, with `clean` conditional on
   `requireClean`; `PillarChoiceSide.toOperational` names the residue. The one that is not
   simply deferred to another pass is **`nf`**: the checker tests `frozen = false` and the
   model wants `¬ Frozen`, so this reader needs the COMPLETENESS half of the `frozen` row,
   which tranche 1 did not prove and `preemptOk_sound` was careful not to need. Whoever
   takes it should note that `frozen`'s completeness needs `gapSeeded`'s soundness and
   `drains`' — both biconditional already — plus the `unbuiltDirectGates` row read the other
   way, so it is a contained job. The `.scaffold` arm's S4 was the same row at a target read
   out of `oChoices r`; **that bookkeeping is done** — `oarms_scaffold_choice` names the
   target with `find?` and `scaffold_opens_burst_item` runs the row at it.

**The statement, as it landed.** Both drafted caveats held: the frame is SHIFTED and the
state enters under `ORender`, universally quantified, exactly mirroring `OrderAlong`'s
`∀ σ, MReplay σ b → …`. `along_of_sync` turned out to serve the single-loop reading too —
instantiate its relation at equality and `f = g = obody t`, and the two-loop skeleton
degenerates to the one-loop one with no new induction.

**Its three named obligations, and where each one lives.** None of them is a fact of the
tests `checkStep` runs, which is why none of them could be discharged in this row.

* `i ∈ oPending r` at the served slice — LANDED, by the two-pass threading
  (`PendingSide`/`pendingAlong_of_pass`, the reversed `along_of_sync` exactly as drafted
  below), and `place_menu_item` is the per-item reading with the pendency unconditional.
  `MenuSide` keeps the hypothesis (the payload stays order-pass-only); the threading
  discharges it at every consumption site.
* `(oScaf r).isEmpty` — **answered, and the answer is no.** `obody`'s prologue gates only
  the no-strand guard's DISCHARGE on a scaffold-free state; `oarms` runs the `.place` arm
  unconditionally, and `oScaf` is non-empty for exactly the span of a delivery burst — which
  is when Java places the blocks a pillar was built to serve. So a `.place` mid-burst is
  normal and `MenuSide`'s scaffold-free gate genuinely excludes it. It is not repairable
  inside `Conforming`: the checker's `solid built p` has no scaffold disjunct, and
  `Strategy.lean`'s menu has no `scaf` field to put one in. Lifting means restating the
  payload at `BraidConforming` — a much larger row (owed gates, the window, `DeliveredB`,
  `ResidentCert`) — and that is the standing DECISION, deliberately not taken here.
* `MenuReunion` — row (5)'s output, and the two now meet: `strandReason_sound` concludes
  `AccessibleFrom … σ.feet w` for every owed `w`, which is `AccessAll` verbatim. What is
  NOT yet done is the threading, and it is a real piece of work — see below.

`.scaffold`'s S4 is **no longer at `True`.** It calls `checkPillarChoice` at a target found
by `pillarNext` in `oChoices r`, not at the step's own cell; `oarms_scaffold_choice` names
that record with `find?`, and `scaffold_opens_burst_item` points `checkPillarChoice_side` at
it. The same record is the one the burst writes as its target, which is why the row landed as
part of the burst payload rather than as a fifth clause of `MenuSide`.

### The owner's burst ruling, and what it did and did not settle

The executable half is L1/U1 and is corpus-free (91,004 traces, verdict lines byte-identical
to the standing bar — Java asserts exactly these facts, so a divergence would have been a
finding about Java, not about the checker). The proof half is `BurstSide` /
`burstAlong_of_pass` / `menuOrBurstAlong_of_pass`, and the two corollaries that read it:
`scaffold_opens_burst_item` at the opening scaffold, `place_burst_item` at the served block.

**What is NOT proved, and why it is not a gap in the ruling.** The ruling's "k ∈ {1,2}
scaffolds that are exactly the checked choice's cells" is not a separate check, and adding
one was deliberately declined. `k` is bounded by the shape menu, which `checkPillarChoice`
already tests at every cell (S3/S4), and "the burst's cells are the choice's cells" is what
`advancePillar` walking one record's residual MEANS — a mid-burst scaffold that belonged to
another column would have to be that column's next residual, and its target would then be a
different `pair.1.target` at a later `find?`. A checker that additionally demanded SAME-record
for every cell of a burst is strictly stronger than Java's own assert, and a stronger checker
is only free where the corpus says it is; that experiment was not run and should be run before
any successor adds it. What IS closed is exactly what Java asserts and what the model needs:
one act, one served block, that block the committed target, and no scaffolding left over.

**The order the executable asks its questions in is load-bearing.** L1 runs BEFORE the
`sliceOf` lookup and before every menu test, because a two-block burst is a question about
the shape of the act rather than about the menu; putting it later would report the second
block's menu verdict instead, which is a verdict about a state the model does not have. The
`twoplace` tamper case is the regression for that ordering: with a control that truncates at
the same point WITHOUT the injection, the two verdicts differ, so the message is caused by
the second placement and not by the truncation.

### What blocks `replay_menu`, precisely

`replay_menu` is NOT one `Along`-consumption away any more; that estimate was made before
row (5) exposed what P3 actually needs. Four things stand between `strandReason_sound` and
an unconditional `MenuSide`, and they are listed in the order they must be done.

1. **The owed sweep — LANDED, both halves.** The predicate half: the model's guard domain
   carries Java's slice-granular unlock (`SealedOn` over the whole gate box), and
   `not_sealedOn_iff_checker` reads the sweep's gate conjuncts (`gatesOk`, `!sealed`,
   `javaGatesOk`) as exactly the model's `Gates` + `¬ SealedOn`, in BOTH polarities. The
   fold half: P2's nested folds are read soundly (`stepRun_owedSweep_sound` — everything
   in the result is an unbuilt cell of an admitted pending slice, `strandReason_sound`'s
   `howed` once slice membership is sent through `mkWld_slices_sub`) and INCLUSIVELY
   (`stepRun_owedSweep_mem`). `owedReady_complete` assembles the admission from the model
   guard's domain facts — per-cell gates, `¬ SealedOn`, `¬ Waiting`, `PeelEligibleB`,
   `¬ Frozen`, plus the two history booleans (`bornAbove`, `pillarLocked`, the checker's
   parking/commitment renderings) — and `owedSweep_covers` composes the two: every unbuilt
   block of every domain slice is in P2's list, so `strandReason_sound`'s per-owed-block
   conclusion is `AccessAll`'s quantifier, met inclusively.
2. **`oSolid`/`oSealing` as model state — LANDED.** `ORender` carries the sealing
   conjunct, guarded at the ground plane (below it the set holds the ingested terrain,
   which no model built set contains, and no flat flood ever queries there —
   `SealingLiveOf`/`sealingLive_iff_of_nonneg` are the decomposition the loop's writes
   satisfy: `.place` inserts, nothing else touches it). `render_hsolid`/`render_hseal`
   read `strandReason_sound`'s two state hypotheses straight off the render, and `hseal`
   itself is guarded at `0 ≤ yy` (`openRegion_sound`'s own plane bound supplies it at
   every use). CONSTRUCTING a render remains the assembly's ingestion step: the `oSolid`
   full equality is where the filled-half-space corpus assumption enters, exactly as the
   `solidLive` section records.
3. **The perch — a DECISION, not a proof, beyond the ordinary case.** `AccessAll`'s
   judgment is at `σ.feet` for `below` and at the post-placement perch
   `⟨σ.built ∪ T, σ.scaf, b.up⟩` for `preempt`, while P3 judges at the HELD record's
   perch at the DISCHARGE instant — the first later non-pillar-recording scaffold-free
   step. The split: with no burst attached, the discharge instant's state IS the
   placement's post-state and `gperch` its perch (walks and rets write nothing — pure
   bookkeeping). With a burst attached, every held-tuple write between hold and
   discharge is the burst's own (each scaffold cell, then the served block's `.place`
   overwrites), so the discharged record is the burst's CLOSING perch judged at the
   burst's CLOSING world — exactly the owner's burst ruling ("the guard is held across
   the burst and discharged at the instant the scaffold set empties, judged against THAT
   world"). The model-side contact for that case is `BraidConforming`'s deferred guard,
   not `Conforming.preempt` at the serve state: relating them without the
   MenuSide→`BraidConforming` lift would re-litigate the ruling. The owner's two
   standing rulings answer the lift's instant question — the Goodhart directive pins
   the end theorem to the stack-braid menu itself, and the burst ruling pins the
   deferred guard's payload to the burst's CLOSING world and perch, which is exactly
   what the held tuple records. `owedGuard_accessAll` is the lift's landed contact
   point at that instant: a discharged `strandReason` verdict makes every IMPRINTABLE
   unbuilt block of every model-guard-domain slice `AccessibleFrom` the discharged
   perch or flat-leap reachable — the `WorkAccess`/`postHighAccess` shape the
   `Reachable*` braid records consume (both restated over `Imprintable`),
   with `hey` the one riding fact. The three items measured
   beyond it are now LANDED in their honest forms — the `ResidentCert` row
   (`mbody_place_ambient`, `residentCert_of_flatEscapes`: the exit is the perch and
   nothing else, S1 void at the scaffold-free discharge, M1/M2 riding the one mint
   discharge `hpm`), the `DeliveredB` reconciliation (`preemptOk_post`,
   `BraidReunion`, `braidGuard_of_preemptOk`, `escape_extOf_of_floodReach`,
   `enterable_delivered`, `mintTouch_of_corridor`, `contB_of_supportCorridor` —
   the reconciled arms plus the named residue), and the two-pass threading
   (`PendingSide`, `pendingAlong_of_pass`, `menuBurstPendingAlong_of_pass`,
   `place_menu_item`). Landing them MEASURED the assembly, and the result is
   recorded in the closing section below: the recorded target statement is not
   reachable from the pinned checker by pure proof, for reasons that are
   adjudication points rather than proof gaps.
4. **The residue of (5), resolved by the imprintable ruling.** The escape-plane grant
   landed as the DOMAIN ruling: the raised row is deleted, the corridor arm is
   stance-backed, and `hexit`/`hstand` are dead — `hey` (the retained guarantee's
   plane, one fact per guard, `ResidentCert`-suppliable) is all that threads to
   `replay_menu`.

The honest stop is the `hey`-form. A successor should still NOT write `replay_menu`
with open payload implications as hypotheses — a headline theorem with scope caveats is
worse than no headline. (1), (2) and (3)'s three measured items are landed; (4) is
resolved; the closing section holds the measurement.

**Where each one is read off the loop.** The arm inventory names them: L4 (`checkStep`), L5
(`eligible`, `reserveOk`), S4 and `.pillarChoice` (`checkPillarChoice`), P3
(`strandReason`). Each is one `_gates`-shaped layer chain away from an accepted `.yield`,
and `oPlaceLedger_gates`/`oPlaceServe_gates`/`oPlaceLock_gates` are the template: kill the
`.done` exits by `injection`, read the survivor's Boolean by `bool_of_not_not`, chain
upward. Put the CLOSING alternative first in every `first` — on a `.yield X = .yield r'`
leaf a bare `injection h` succeeds without closing the goal, and the round-24 spelling of
that trap cost a build.

### The assembly, measured: why `replay_menu` at `BraidConforming` is not written

The three measured items are landed, and landing them settled what the assembly would
have to carry. The recorded target — accepted trace ⇒ at every serve/burst item,
`∃ remaining' b, BraidConforming` at the discharge instant, hypotheses ingestion +
`hey` only — is not reachable from the PINNED checker by pure proof, and
the reasons are precise enough to adjudicate.

1. **The burst half is refuted by the retained-altitude corpus.**
   `mutualFortressSealsWaitForBothBuriedSnakes` runs its low-gap bursts below an
   already-begun higher pending slice; `BraidConforming.braid` (`lvl C ≤ b.y` for every
   begun pending `C ≠ T`) is false at those discharge instants — exactly the mismatch
   the model side resolved by `stepPillarRetained`/`RetainedPillarOperational`, not by
   the block menu. A burst's item IS the pillar item, and that half is already landed:
   `scaffold_opens_burst_item` (the opening scaffold's `PillarChoiceSide` at the burst's
   own target) with `place_burst_item` (the served block is that target). The end
   theorem's burst arm belongs there; asking `BraidConforming` of it asks for a theorem
   that is false of an accepted trace.
2. **For scaffold-free serve items, acceptance does not test three structural fields.**
   The `.place` arm runs: burst shape (L1), `sliceOf`, `pillarLocked`, `checkStep` at a
   first block, the per-block ledger (`gatesOk`/`eligible`/`reserveOk`), the write
   table, and the deferred guard. NOTHING in that list tests `braid` (no begun-slice
   altitude comparison anywhere in the order pass's schematic path), `entrySeal` (the
   gate-box and own-column seal tests exist only in `checkPillarChoice`'s loop and in
   `owedReady`'s sweep domain — never at a schematic serve), or `sep`'s untouched
   strengthening (`reserveOk_sound` lands on `Reserved`, the span form; the reserve
   slice's `¬ Begun` is not tested). Java's own chooser may never emit a violation, but
   the theorem quantifies over ACCEPTED traces, so each of these is an EXECUTABLE round
   (add the test to the `.place` arm, re-run the 91,004 against the standing bar) or an
   owner ruling narrowing the target — adjudication, not proof.
3. **The guard family's vocabulary wall, measured exactly.** `guard`/`wake`/`unseals`
   and `esc`'s M1/M2 demand `DeliveredB` — a clean fitting shape with an anchored
   corridor — for every domain slice at the post-plane with the stepped window. The
   reconciled arms are landed: `braidGuard_of_preemptOk` is the guard's `WalkReach` arm
   whenever the hint reconciles (`feetY ≤ b.y`), `enterable_delivered` plus the two
   packagers are the served slice's wake forms, and `frontier_reach` (`Braid.lean`,
   model-side, no checker fact) is `cont` outright. What remains has NO local checker
   source: when the hint sits above the placement, and for `wake`/`unseals`' freshly
   lifted suspensions (whose `Gates` may complete only AT this placement, so even
   `preemptOk`'s domain misses them), the only post-state fact acceptance supplies is
   `owedGuard_accessAll`'s `AccessibleFrom` — and `DeliveredB` is not derivable from
   reachability: no fit, no cleanliness, no anchor. On the model side these obligations
   are carried by `BraidSched.deliv` and transported; a trace-side twin would be a
   run-level delivery invariant re-established at every accepted step, and its
   re-establishment hits the same plane gap plus the window's trace-side bookkeeping
   (no order-state field tracks the rider prefix). `BraidReunion` names the residue in
   `MenuReunion`'s exact mold; carrying it as a payload implication is the scope-caveat
   headline the round-32 stop forbids, so `replay_menu` stays unwritten.

What IS honestly assembled: `place_menu_item` (a scaffold-free serve is a `Conforming`
span item, pendency unconditional, `MenuReunion` the one named reunion, `hey` the one
upstream fact of the guard row) and the burst pair above. A successor should spend the
adjudications in order — the burst arm's restatement at the pillar item costs nothing and
unblocks the statement's shape; (2) is one executable round; (3) is the owner's call
between the run-level delivery invariant and a narrowed guard vocabulary.

### The executable round (owner-sanctioned), and what its discovery sweep found

The owner ruled on the measurement above: full verification, more checker tests, the
corrected statement (serve → `BraidConforming`, burst → the pillar item). The serve
conjuncts landed as three `Data` methods, each a single-`if` at the `.place` arm,
all gated on `scafLive.isEmpty` (a burst's placement is the pillar item's service):

* `Data.braidOk` (`Conformance.lean:503`, call site `:1598`, pre-write state) — the
  `braid` field: every begun pending slice `j ≠ i` has `lvl[j] ≤ c.y`. Reflected by
  `braidOk_sound`.
* `Data.entrySealOk` (`:513`, call site `:1575`, at a first serve after `checkStep`,
  before `begun.insert`) — `entrySeal`'s inner conjunction, both directions (gate-box
  ownership and the own-column mirror at depth 1 and 2). Reflected by
  `entrySealOk_sound`.
* `Data.reserveUntouchedOk` (`:528`, call site `:1618`, POST-write state: `built`
  inserted, `pending` filtered, `begun` stamped) — `sep`/`ReserveUntouched`: every
  drained pending ring is gap-seeded or keeps an unbuilt direct support in an unbegun
  pending slice. Reflected by `reserveUntouchedOk_sound`.

The `obody` layer chain mirrors all three verbatim (`oPlaceServe`'s post-`checkStep`
ite, `oPlaceLedger`'s fourth ite, `oPlaceCommit`'s pre-yield ite inside `k3`), and the
`rfl` bridge survived; the downstream layer proofs needed only the `oFail`-unfolding +
two-alternative `injection` spelling at `oPlaceCommit`'s three readers.

**Discovery sweep (91,004 traces, shards `/var/tmp/sweep4/b1..b8`, outputs persisted at
`/var/tmp/sweep-new-2026-08-03/`):** `entrySealOk` and `reserveUntouchedOk` are
CORPUS-FREE. `braidOk` fails **9,387** traces — every one out of the old
pass-interleaved bucket (65,159 plain passes byte-identical; 25,845 = 16,458 still
passing + 9,387 failing), i.e. 36% of interleaved traces place a schematic block
scaffold-free BELOW a begun pending slice. Geometry (e.g.
`b1/trace-8100869920922288-48840`, block at lvl 1 of a gates-complete slice served
while lvl-2+ slices are begun-pending): Java serves below still-begun siblings —
charges drain at slice COMPLETION (`SliceManager.drainCharges`, `blockPlaced`'s
completion branch, `SliceManager.java:794-814`), but co-open slices complete while
their begun siblings still pend, the first-block reserve re-lock sheds floors per
block (`:757-793`), and the chooser also simply returns to an already-open lower
slice's tail with no release anywhere near (`Planner.nearestWork` has no altitude
ordering, `Planner.java:293-308`). The model's braid class had no arm for this (`braidLe`
is a class invariant; thaw re-entries land in the SPAN tower's territory, where one
open span means the holder completed first). THE ADJUDICATION: either the braid class
gains a parked/retained BLOCK arm (the block twin of `stepPillarRetained` — a
`Braid.lean` change, the escape hatch), or the wake-below-begun serves belong to a
different proven tier. The test's rendering is faithful (`braidOk_sound`); do NOT
weaken it silently, and do NOT read the 9,387 as regressions.

**PROVISIONAL BAR (not final — batches with the in-flight Java burst fix's possible
corpus re-dump and the raised-exit ruling):** `Conformance.lean` md5
`2abe11cbfd2f1852c4d468c8f3bdff10` (the 84511698… pin is dead with this round);
verdict-lines md5 `d3286f3b2819ee7dc0e8d45a883eef83` (recipe: cat the eight shard
outputs, drop the `==` summary lines, sort, md5sum); the 9,387 braid failures listed at
`/var/tmp/sweep4/braid-fails-provisional.lst`. Old tamper suite: baseline passes, all
seven mutations still fail with their original messages.

**What this round did not do:** (i) tamper causation controls for the two corpus-free
tests (`entrySealOk`/`reserveUntouchedOk`) — each needs a hand-crafted mutation only
that test catches; the existing seven cases live one-per-directory under
`/var/tmp/baritone-traces/tamper/`; (ii) the delivery-window bookkeeping (finding (3)'s
strong route) — the design is recorded in the measurement section above (three
per-field tests G/W/U keyed on pre/post domain facts, `delivered` = executable
`WalkReach`/`ContB`/`MintTouch` over the post state with the trace-derived window
`W := insert c (W.filter (·.y = c.y))` per placement, held across bursts exactly as
`heldGuard` is; derivable from the existing trace format, no re-dump needed); (iii) the
assembly at the corrected statement — blocked anyway on the braid adjudication, since
`BraidConforming.braid` is exactly the field the corpus refutes.

### The retained block tier, landed (2026-08-03)

The braid adjudication is resolved: the class gained the parked/retained BLOCK arm, the
block twin of `stepPillarRetained`, geometry-keyed (never wake-keyed — the corpus's
first violations are 84% fresh entries and in-flow tail returns with no lock release
anywhere near; see the measurement below).

`Braid.lean` (additive; every prior statement byte-identical): `RetainedBlockConforming`
— ledger/entry fields verbatim from `BraidConforming`, the `heldAbove` trigger (a begun
pending `C ≠ T` with `b.y < lvl C`, exactly `braidOk`'s negation), and
`guard`/`wake`/`unseals`/`esc` concluding at the RETAINED `(atop, W)` with the wake
exemption keyed on `atop` (the key tracks the plane the obligation delivers at); no
`cont` field (`frontier_reach` + `WalkReach.le` deliver the begun remainder at the
retained plane). `BraidSched.stepBlockRetained` preserves every scheduler field at the
same `(W, atop)`: `braidLe` survives verbatim, the trigger plus `braidLe` pin the
landing at `b.y + 2 ≤ atop`, and the retained-plane delivery dispatch is CORRIDOR-FREE —
everything the placement produces (waiting-evolve continuations, fresh-gate seed fits,
drain wakes) lands within two planes of it, hence at or below the anchor, so the
`WalkReach` arm absorbs what the stepped-plane dispatch needed `ContB`/`MintTouch` for
(`Cont.walkReach`, `approachY_le_support`), and `owedLive`'s own `atop < lvl` component
decides the pillar-name split outright. `OperationalWorkMenu` gained the
`blockRetained` arm and `executeOperationalWork` its case (block-half
`RetainedWorkDelta`, same measure). `complete_flat`, `progress`, and
`braid_buildable_on_foot` are untouched; the flat driver never dispatches the arm,
exactly as with `stepPillarRetained`.

`Conformance.lean`: the order pass carries NO braid test — `Data.braidOk` is the ROUTER
between the two proven block tiers (its docstring is the semantics), and a routed
serve's obligations are exactly the `.place` arm's other checks, judged at the retained
superposition plane as ever (`preemptOk`, the escape certificates — the plane the
checker always used). `retainedInstants` enumerates the routed instants standalone,
mirroring exactly the `pending`/`begun`/`scafLive` bookkeeping `braidOk` reads; `main`
buckets `PASS-RETAINED {name} [{file}] (slices, below-begun serves)`. The enumerator is
a deliberate stopgap: folding the mark into the order loop costs an 18th `OSt` slot
(every literal in the obody chain re-spelled for a Bool only the summary consumes),
while the anchor-bookkeeping round adds state slots regardless — the routing slot,
the braidOk-keyed window/anchor update (true ⇒ `W := insert c (W.filter (·.y = c.y))`,
`anchor := c.y + 1`; false ⇒ both unchanged), and the loop-side enumeration land there
together.

`Reflect.lean`: `oPlaceLedger` carries the three remaining ledger ites (its readers
survived untouched — the `repeat' split` pattern is count-insensitive);
`braidOk_sound` unchanged, now the router's TRUE side (the ordinary row's `braid`
field); `braidOk_false_heldAbove` is the FALSE side, concluding the retained row's
`heldAbove` trigger via `TofOf_ne`/`lvl_TofOf`. The retained twin of
`braidGuard_of_preemptOk` is deliberately NOT stated: there is no trace-side anchor to
state it against until the anchor bookkeeping lands, and its reconciled arm needs
`feetY + 1 ≤ atop` where the retained hint sits at or above the anchor — it is that
round's first theorem, not this one's.

**SWEEP (91,004, shards `/var/tmp/sweep4/b1..b8`, outputs
`/var/tmp/sweep-retained-2026-08-03/`): 65,159 pass, 16,458 pass-interleaved, 9,387
pass-retained, 0 skip, 0 fail.** The retained traces are SET-EQUAL to the provisional
fail list (`braid-fails-provisional.lst`, by file name), and the pass-interleaved line
set is byte-identical to the previous round's. Tamper suite: baseline passes, all seven
mutations fail with their original messages. `AxiomCheck` clean over 970 declarations
(`stepBlockRetained`: propext, Classical.choice, Quot.sound).

**PROVISIONAL BAR (still batches with the in-flight Java burst fix's possible corpus
re-dump):** `Conformance.lean` md5 `45138165e8ea0d274b38d653187fa4ed` (the
2abe11cb… pin is dead with this round); verdict-lines md5
`ddf17373c5dd1868751027f692ffd319` (same recipe: cat the eight shard outputs, drop the
`==` summary lines, sort, md5sum).

**Measurement (the owner's flag on fresh entries below the anchor):** among the 9,387
first violations, **7,883 are fresh entries** (the below-begun serve is the served
slice's FIRST block) and **1,504 are continuations** of an already-begun lower slice;
23,753 retained instants corpus-wide (an independent Python replay,
`/var/tmp/sweep-retained-2026-08-03/risk3.py`, zero drift against `retainedInstants`).
So the dominant shape is a fresh slice ENTERED below still-begun work — the
`entrySeal`-carrying arm of the retained record, not merely tail returns.

**The `replay_menu` blocker list, updated:** (i) the imprintable ship stage (the
checker-bridge sidecar restatement, separate investigation); (ii) the anchor/window
bookkeeping + G/W/U delivery-tests round, which now also owns the routing slot, the
loop-side retained enumeration, and the retained `braidGuard_of_preemptOk` twin;
(iii) the corpus re-dump; (iv) the assembly, its serve arm the braidOk-keyed
disjunction — `BraidConforming` (true, via `braidOk_sound`) ∨ `RetainedBlockConforming`
(false, via `braidOk_false_heldAbove`) — and its burst arm at the pillar item as
already ruled.

### The imprintable domain, landed (2026-08-03) — the raised exit row and both guard residues die

Stage 2 of the batched program (blocker (i) above), as ruled by the owner off the
owed-domain investigation (probe corpus evidence: 0 strands in all four arms —
imprintable × flat/raised exit, strict-cardinal × flat/raised — plus FLATLEAP
load-bearing at 53 instants in 51 traces and HSTAND, the stanceless-corridor
acceptance under the new domain, ZERO corpus-wide).

`Conformance.lean`: `imprintable` (a face-adjacent solid neighbor —
`Planner.supportable`, terrain counts) filters `strandReason`'s owed list before
anything is judged; the exit scan is FLAT-ONLY (the raised `s.y + 1` row is deleted;
the retained `es`/`ey` guarantee arm stays); the corridor acceptance arm is
STANCE-BACKED; and the flat-leap arm lands (`leapOk` — `Navmesh.java:914`,
`claimNow`'s `c = w, cf = 0` certificate: the block's own standable jump stance, its
own column's corridor at the STANCE plane, at or below the exit; a leap landing
contributes its jump stance alone to the reunion set — the arm can only fire at
`w.y = exitPlane` exactly, Java's `escapeY == blockPos.y` seam). The sweep's slice
admission (`owedReady`) is untouched: the block-granular domain lives in
`strandReason`, so `owedSweep_covers` stays wide and needed no restatement.
`javaGatesOk` STAYS — `not_sealedOn_iff_checker` makes the pair
`!sealed && javaGatesOk` exactly the model's `¬ SealedOn` in both polarities, so
dropping it would break the domain reading's soundness half, not merely widen the
sweep; the optional drop is DECLINED and recorded here.

`Braid.lean` (sidecar only; the headline statements — `complete_flat`,
`braid_buildable_on_foot`, `BraidSched`, `BraidConforming`, the retained tier — are
byte-identical): `Imprintable` (the model's reading of the filter) and
`FlatLeapAccess` (the leap's maneuver-certificate shape) are new; `ApproachCorridor`
loses its raised disjunct and its `schematic` parameter; `WorkAccess` /
`ImprintAccessRefinement` / `HighUnbegunWorkAccess` quantify per-block over
`Imprintable` blocks only, threaded through `WorkAccess.of_topmost_imprint` /
`_after_rebase` / `of_heightGuardSafe`, `WorkPost.of_topmost_imprint`,
`ReachableBraidSched` (+ `.workPost` / `.step`), `ReachableBraidConforming`
(`postHighAccess` / `postAccess` / `workPost`), `BraidConforming.toReachable`;
`firstLanding_access`'s upper-boundary case collapses to the landing's own jump cell
(the sole imprintable block up there), retiring its raised-corridor construction. The
census's stronger recommendation — delete `WorkReach`'s second arm outright — is NOT
soundly reachable and is hereby measured: `workReach_of_topped` discharges begun and
lower slices structurally for blocks that may be momentarily stanceless mid-fill,
imprintable does not imply a standable stance (a lateral block beside a two-tall built
wall is the counterexample), and `AccessibleFrom` is false for stanceless blocks — so
the structural corridor arm stays, flat-only, with the checker strictly stronger than
it (stance-backed), and checker acceptance never lands on it.

`Reflect.lean`: the guard row re-landed (`srDom`/`srLeapOk` new; `srPlanes` and
`srExitStep` flat; `srCorridorOpen` stance-backed; `srL`/`srTail`/`srScanBody` with
the leap branch; the `srRun_eq` rfl-bridge intact, the filter riding as a `let`).
**`hexit` and `hstand` are DEAD.** The death certificates: `srExit_climb` — a flat
scan exit is realizable outright, so the hypothesis that reduced to the raised arm's
three conditions no longer exists — and `srCorridorOpen`'s stance conjunct read by
`srTail_sound`'s `hcorr` — the landing footing is the checker's own witness. What
survives, per guard, is **`hey`**: the retained guarantee's plane is its stance's row
or one above with `AccessibleFrom`'s three executability conditions (`checkCert`'s
`bj` exit); `strandReason_sound` and `owedGuard_accessAll` carry it as their one
non-ingestion hypothesis, and the `ResidentCert` row is its supplier.
`strandReason_sound` concludes per-domain-block `AccessibleFrom ∨ FlatLeapAccess`,
gated on `imprintable` (`imprintable_iff`); `owedGuard_accessAll` concludes the same
under the model's `Imprintable`.

**SWEEP (91,004, shards `/var/tmp/sweep4/b1..b8`, outputs
`/var/tmp/owed-domain/ship-sweep/`): 65,159 pass, 16,458 pass-interleaved, 9,387
pass-retained, 0 skip, 0 fail — verdict lines BYTE-IDENTICAL to the standing bar.**
Tamper suite: baseline passes, all seven mutations fail with their original messages.
Guard liveness under the new domain, on record: the blackbox-six live-strand instant
(broadblobs-65750, `--menu` at instant 44) still strands `place (4,2,7)`, the owed
witness now the imprintable `(6,4,5)`, and the stance-backed arm catches two further
off-menu items at the same instant. `AxiomCheck` clean over 971 declarations.

**PROVISIONAL BAR (still batches with the corpus re-dump; the FINAL pin waits for
it):** `Conformance.lean` md5 `d85d364e145682847c6a3a21a8c0b8ef` (the 45138165… pin is
dead with this round); verdict-lines md5 `ddf17373c5dd1868751027f692ffd319`, CARRIED
OVER byte-identically — the domain ruling is verdict-neutral on the corpus by
construction and now by measurement twice.

**What the narrowing costs, on record:** the guard deliberately drops strand-power
over FLOATING cells — a tampered trace that strands only a stanceless, faceless cell
of an admitted slice now passes the guard. Such a cell is not Java's to keep reachable
(no work is minted for it); its slice's serviceability is `deliv`/`DeliveredB`'s
story, not the descent audit's. The replay-level causation control for the one
STRENGTHENED axis (a mutation only the stance-backed corridor catches: an imprintable
block beside a two-tall wall, corridor open, all five stances blocked) needs the
cantilever-beside-wall geometry hand-built with valid certificates — not cheap; it
batches with the re-dump round's tamper additions alongside the
`entrySealOk`/`reserveUntouchedOk` controls still owed from the serve-conjunct round.

**The `replay_menu` blocker list, updated:** (i) DONE (this round); (ii) the
anchor/window bookkeeping + G/W/U delivery-tests round, unchanged, still owning the
routing slot, the loop-side retained enumeration, and the retained
`braidGuard_of_preemptOk` twin; (iii) the corpus re-dump; (iv) the assembly as already
ruled — with `hey` now the guard row's only threading fact.

### The anchor/window routing slot, landed (2026-08-03) — and the census

Stage 4, part 1 of blocker (ii). The order loop carries the tracked `(anchor, W)` pair
and the retained count as its own state (`windowAnchor`/`windowCells`/`wokenServes`;
mirror accessors `oAnchor`/`oWindow`/`oWoken`), braidOk-keyed exactly as the retained
round recorded: an ordinary scaffold-free serve re-bases the pair to its own landing
(`W := c :: W.filter (·.y = c.y)`, `anchor := c.y + 1` — the executable `windowStep`),
a retained serve leaves both untouched and increments the count, and a burst's served
target applies the same rule at the burst's closing vanish (`stepPillar` re-bases,
`stepPillarRetained` retains; the bucket counts only scaffold-free serves, keeping it
the pinned 9,387). The pair is seeded at the walk-in (`t.start.y - shift`, Java's
initial escape guarantee, `Planner.java:233-234`). `Verdict.pass` carries the count
(`retained : Nat`), the standalone enumerator is gone (single source), and `main`'s
buckets are unchanged. The mirror re-spell: three tail slots on `OSt`, the
braidOk-keyed CPS join in `oPlaceCommit` (`k0`), the burst-close arms in `oarms`'
unscaffold, `.pass` arity threaded through the completeness tail and the physics end
theorems — the `orderReplay_eq` rfl bridge survived unchanged, and the count-sensitive
readers needed only `oPlaceCommit_step` (the two extra routing splits) and
`oarms_burstInv`'s unscaffold case (uniform payload over the new closing arms).

**THE CENSUS (the owner's empirical input; script and outputs persisted at
`/var/tmp/sweep-anchor-2026-08-03/census*.{py,txt}`).** Tracked anchor vs the trace's
published `feetHint`, at every scaffold-free schematic placement, BOTH corpora (old
91,004 / regen 91,010): **exact agreement at 97.1%** (3,555,191 of 3,660,559 old;
3,554,415 of 3,660,847 regen). **Hint ABOVE the tracked anchor at 2.61%** (old: +1 =
83,970, +2 = 13,890, +3 = 1,695, +4 = 163, +5 = 6; regen within 1% of each) — Java's
escape-guarantee RATCHET made visible: where an at-or-above serve re-bases the tracked
pair DOWN, Java's `escapeStance`/`escapeY` stays high (`Planner.java:493-497`), so the
published plane exceeds the serve-derived anchor. This is exactly where "the plane you
certify from" and "the plane you're building at" separate, per the owner's directive;
the tracked anchor is the model's `atop` — the plane `deliv` OBLIGATES delivery at —
and it is a lower bound of Java's certified plane at 99.85% of instants. **Hint BELOW
at 0.15%** (−1 = 5,641 old / 5,633 regen; −2 = 3) — the pre-placement claim vs
post-placement anchor skew at level-ups, not a semantic disagreement. Retained
instants: 23,753 old / 23,758 regen, hint AT the anchor at ~97% of them.

`retainedGuard_of_preemptOk` — this round's recorded first theorem — is landed: the
reconciled arm (`feetY + 1 ≤ atop`, `preemptOk_post` weakened into the retained plane,
any window), and the census prices it at 8 firing instants corpus-wide. The guard
vocabulary for both rows at their real planes is therefore the G/W/U delivery tests',
not `preemptOk` reconciliation's.

**SWEEPS (outputs `/var/tmp/sweep-anchor-2026-08-03/`):** OLD corpus 65,159 pass /
16,458 pass-interleaved / 9,387 pass-retained / 0 skip / 0 fail — verdict-lines md5
`ddf17373c5dd1868751027f692ffd319`, **carried over byte-identically for the third
consecutive round** (the loop-slot refactor is verdict-neutral at the bar level, and
the retained set stays the pinned list). REGEN corpus (burst-fixed tree, 91,010):
**65,162 / 16,459 / 9,389 / 0 skip / 0 fail — CLEAN**; regen verdict-lines md5
`6d2894f69324179ff8b4a894a6a06edf` (the regen corpus's own first bar). Tamper suite:
baseline passes, all seven mutations fail with their original messages. PROVISIONAL
PIN: `Conformance.lean` md5 `d2f34fd9bc3b6efc0d867e7979b0a92a` (the d85d364e… pin is
dead with this round); the FINAL pin waits on the G/W/U part and the owner.

**DEFERRED to this round's part 2, with succession notes (capacity boundary-stop):**
the G/W/U delivery-window tests themselves. The design stands as recorded, sharpened
by this round: (a) the tracked `(anchor, W)` now EXISTS in the loop state, so the
tests are one executable `delivered` predicate + three call sites + soundness lemmas;
(b) assemble `delivered` from existing pieces — `Conformance.shapes`/`ShpOf` for fits,
`gateCells` for cleanliness, the `walkReach` flood at the ANCHOR plane for corridors,
`windowCells` membership and side-adjacency for the `ContB` anchors (the `ScafPin` arm
is dead at scaffold-free instants), and the `lvl = anchor + 1` `MintTouch` form for
wakes; (c) judge at scaffold-free instants only, holding across bursts exactly as
`heldGuard` is; (d) EXPECT the census's 2.61% hint-above instants to be where a test
can fail — a pending slice whose only fit approaches at Java's higher entitled plane
is finding (3)'s residue surfacing as a concrete divergence, to be reported
cantilever-style with examples, NOT absorbed, and it is the empirical decision point
between testing at the tracked anchor (the model's obligation) and widening the model
toward the ratcheted guarantee (the owner's escape-machinery reading). Tamper
causation controls for the three tests batch with the same part, alongside the
`entrySealOk`/`reserveUntouchedOk` controls still owed.

**The `replay_menu` blocker list, updated:** (i) DONE; (ii) part 1 (routing slot, loop
enumeration, twin, census) DONE — part 2 is the G/W/U tests as above; (iii) the corpus
re-dump is STAGED AND VALIDATED (the regen sweep above is clean; the re-dump round
reduces to re-pinning the bars once G/W/U lands); (iv) the assembly as already ruled —
serve arm the braidOk-keyed disjunction, now with the checker's own tracked
`(anchor, W)` to state the retained row against, and `hey` the guard row's only
threading fact.

### The G/W/U delivery tests, landed (2026-08-06) — and the tracked-anchor FINDING

Stage 4, part 2 — the last unchecked menu vocabulary — plus its discovery sweep, which
CONFIRMED THE REGISTERED PREDICTION. The sweeps are NOT clean; per the prediction's own
protocol this round characterizes, stops at the green boundary, and mints NO pin — the
verdict collapse (the staged stage C) stays blocked on the owner's adjudication below.

**THE VOCABULARY.** `Data.sealedWide` is the wide `SealedOn`, exact in both polarities
(`sealedWide_iff`) — the unseal family's trigger. `Data.delivered` is `DeliveredB`'s
three arms at the tracked `(anchor, W)`: `walkReach` at the anchor; the `ContB` arm — a
clean fit whose support is a window cell, cardinally beside one, or at the
plane-equality anchor `support.y + 1 = anchor`, with the `liveReach` corridor at the
anchor plane at the support's own column (`ScafPin` dead at the scaffold-free judging
instants); and the `lvl = anchor + 1` `MintTouch` wake — the explicit `gap` record with
the any-neighbour corridor (a `diag2` wake lands on the plane-equality arm, exactly as
in `enterable`). The corridor arms carry `0 ≤ anchor` (`openCol`'s ground clause).

**THE CALL SITES.** `Data.deliveryDomains`, computed at the PRE-placement state inside
the `.place` arm's writes (`oPlaceCommit`): `begunPre := begun.erase i` at a first serve
(no cell of the served slice is built yet, so the stamp — and only the stamp — is
erased; the recovery is exact) and `begun` otherwise; G = gated (schematic AND Java
slice-granular), unwaiting, unsealed, eligible, unfrozen — marked true; W = the same
gates/waiting/seal pre-facts marked false (the wake fires only if the eligible/frozen
pair is released at the discharge state); U = the `sealedWide` slices. Live pillar
commitments' targets are excluded from all three (the `owedReady` caveat: `Gates`'s
owed conjunct on the model side; their delivery is their column's continuation).
`Data.deliveryViolation` is the discharge: G outright, W on post-release, U post-
filtered on `gatesOk && !waiting && !sealedWide` — first violation wins, tagged
GUARD/WAKE/UNSEAL. The obligations ride a new `windowDeliv` loop slot (mirror `oDeliv`,
OSt slot 20, between the window and the retained count), written by `.place` alongside
`heldGuard` and discharged in the prologue right after the strand guard (`obodyDeliv`)
— held across bursts exactly as `heldGuard` is, so a burst's obligations conclude at
its closing scaffold-free state AFTER the closing vanish's anchor rule. A held slot is
never silently dropped: only `.place` writes it, always writing `heldGuard` in the same
breath, so the tail's undischarged-guard check covers both.

**THE MIRROR LESSON, on record.** The first rendering inlined the domain filters and
the discharge's `find?` lambdas into the loop term. That broke `orderReplay_eq` — first
as a heartbeat-fragile `simp` (the initial defeq work grew past the default budget,
nondeterministically across builds: shared whnf caches make the budget's reach depend
on elaboration order), then, at a 1M budget, as genuine `rfl` failures on exactly the
five prologue-live arms. Factoring the two computations into named `Data` functions
(`deliveryDomains`/`deliveryViolation`) shrank the defeq surface back to plumbing and
the bridge closed unchanged. The executable is BEHAVIOR-IDENTICAL across the factoring:
shard b1 byte-compared, then both corpora re-swept byte-identically. "Factor first,
split second" applies to the SOURCE side too, not only to proofs.

**REFLECT.** `sealedWide_iff` (both polarities), `delivered_sound` (an accepted test is
`DeliveredB` at the tracked pair, any state the built set renders, any window the cell
list maps into — the three arms land on `walkReach_iff`, a hand-built `ContB` through
`liveReach_iff_escape_end`/`shape_supp_inBox`, and `mintTouch_of_corridor` at the
explicit gap record), and the domain lemmas the assembly consumes: `gwFilter_of_hyps`
(the shared G/W pre-triple from `Gates`'s schematic conjunct, `¬ Waiting`, and
`¬ SealedOn` through `not_sealedOn_iff_checker`), `eligPair_of_hyps` (the G mark at pre
and the wake release at post are one reading: `not_held_iff_elig`/`eligible_iff_end`
and `frozen_sound`'s refutation), `uPost_of_hyps`. The mirror re-spell: `oDeliv`, the
literal sites, `obodyDeliv` + `obody` rewiring (readers took `obodyDeliv` into their
`simp only` sets — count-insensitive as always), `oPlaceCommit`'s one new `let`,
`oPlaceCommit_step`'s positional `rename_i` replaced by a `simp_all` recovery (the
`begunPre` ite adds a split axis), `orderReplay_eq` under `maxHeartbeats 1000000`.
Full build green, 0 sorries; `AxiomCheck` clean over 980 declarations (the six new
entries on the standard three axioms; `obodyDeliv_slot` on propext + Quot.sound).

**TAMPER.** Old suite: baseline passes, all seven mutations fail with their original
messages. NEW causation controls (hand-built worlds, one per directory under
`/var/tmp/baritone-traces/tamper/`): `entryseal` (a slice served while its gate-owning
slice is begun-pending — caught by exactly ENTRY-SEALED; its U-family instants fire and
pass en route), `braidok` + `braidokbase` (the router's control is the BUCKET FLIP: the
same world passes plain in the natural order and PASS-RETAINED with 2 below-begun
serves when a lvl-2 begin precedes the lvl-1 tail — the router is a dispatcher, not a
failure condition, so the flip IS its causation signal), `deliveryguard` (a stepped
tower with a stair, A3 deferred past a far low slice served at the ratcheted hint 4:
the anchor re-bases to 2 and unlocked A3 at lvl 3 loses every arm — caught by exactly
DELIVERY-GUARD; this is the residue geometry below, minimally reproduced, and doubles
as the finding's repro). RECORDED AS GENUINELY TOO EXPENSIVE: failing-instant controls
for DELIVERY-WAKE, DELIVERY-UNSEAL, and `reserveUntouchedOk`. The wake and reserve
controls need a genuine `Held`-release/dangered-ring — the band/charge machinery's
tower geometry with a full valid movement script; the unseal control is blocked by
the model's own theorems: an unseal's last owner completes at `lvl T' - 1` or
`lvl T' - 2`, so `braidLe` pins the unseal anchor at `lvl T'` or `lvl T' - 1`, where
`walkReach`/`MintTouch`/the plane arm deliver every gate-legal geometry we could
construct (each attempt was delivered by exactly the arm the model's wake theorems
predict); a failing unseal needs the retained low-anchor path composed with corridor
blockade — the same residue territory as the finding, i.e. adjudication-gated. The
mitigation on record: both tests demonstrably FIRE and pass on the corpora and on the
hand-built worlds (the `deliveryguard` world's A2/F unseals, `entryseal`'s U instants),
and the sweep proves them failure-free corpus-wide.

**STAGE B — THE FINDING (the registered prediction, confirmed).** Sweeps with the full
checker (movement + order + G/W/U), outputs `/var/tmp/sweep-gwu-2026-08-04/` and the
byte-identical confirmation `/var/tmp/sweep-gwu-final/`:

* OLD corpus (91,004): **64,975 pass / 16,204 pass-interleaved / 9,345 pass-retained /
  0 skip / 480 FAIL** (diagnostic verdict bar `12154eb018676cf005b439557b73241a` — a
  bar, not a pin).
* REGEN corpus (91,010): **64,978 / 16,205 / 9,347 / 0 / 480 FAIL** (bar
  `d7750ae76b8f8979a40fcf92fd0771cc`).
* Every one of the 960 failures is **DELIVERY-GUARD**. DELIVERY-WAKE and
  DELIVERY-UNSEAL are failure-free on both corpora. The bucket deltas are IDENTICAL
  across corpora (pass −184, interleaved −254, retained −42), as are the geometry
  histograms — the residue is a deterministic rate of the planner, not seed noise.
  The corpora share no filenames (different seeds), so the match is distributional.

**THE CHARACTERIZATION** (scripts: `conjunct*.py`, `probe.py`, the batch drivers —
persisted beside the sweeps):

1. **Where.** At ALL 480 old-corpus failing instants the published, movement-VERIFIED
   `feetHint` sits strictly above the tracked anchor: hint − anchor ∈ {+2: 208,
   +3: 231, +4: 38, +5: 3}, none at or below. The failures live exclusively in the
   census's hint-above band — Java's escape-guarantee ratchet, made concrete. The
   failing slice sits lvl − anchor ∈ {+1: 221, +2: 224, +3: 32, +4: 3}; all 480 are
   FRESH (unbegun) slices; 42 failures come from previously PASS-RETAINED traces,
   254 from PASS-INTERLEAVED, 184 from plain passes.
2. **Which conjunct.** Corridors are essentially NEVER the failing conjunct (exactly 1
   instant had a ContB anchor-form fit whose corridor failed). The modes: **D (171)**
   clean fits exist but every approach is 1–4 above the anchor and no ContB/MintTouch
   form applies — a pure PLANE failure; **C (147)** same, at `lvl = anchor + 1`, where
   `MintTouch` dies for want of a `gap` fit (own-column support absent or the gap cell
   built); **B (136)** NO fitting shape at all at the discharge state (side-gated
   overhangs whose approaches run through their own slice's unbuilt cells or
   not-yet-built neighbor towers); **A (26)** fits exist but none clean — the
   discharging placement itself birthed a dirty fit (waiting-at-post, unwaiting at the
   pre-keyed domain).
3. **The counterfactual.** Re-judging `delivered` at Java's certified plane instead of
   the tracked anchor: **318/480 pass outright** (`walkReach` alone — same fit, same
   cleanliness, only the plane differs); the remaining 162 (B + A) are not
   `Serviceable` at ANY plane at that instant, so no plane choice fixes them — they are
   a VOCABULARY gap, not a plane gap.
4. **The cantilever (what Java actually does).** The failing slices are all served
   later in their traces — 443 by PLAIN serves once neighbor growth opens an approach
   (at the ratcheted plane, `enterable`'s ordinary arms), 37 by pillar BURSTS (the
   mint machinery, `scaffoldOnto`). Java's maintained invariant is visibly "every
   unlocked slice is serviceable at the RATCHETED guarantee plane, or becomes
   serviceable by neighbor growth/mint by the time its serve arrives" — never "every
   unlocked slice is `DeliveredB` at the serve-derived tracked anchor at every
   placement". Worked examples (old corpus): `b1/trace-8100830853762549-13144`
   (block (5,4,4): braidOk re-base 6→4 while the hint stays 7; slice 12 at lvl 6,
   mode D), `b6/trace-8100806849252426-269` (block (6,4,5), previously PASS-RETAINED:
   anchor 4, hint 6, five pending slices above the anchor, mode C),
   `b1/trace-8100845824120888-27256` (block (6,4,4): a BURST-served target whose
   closing vanish re-based the anchor to 4 while the burst's published hint was 7 —
   the burst variant).
5. **The read, for the adjudication.** Two distinguishable residues, NOT one: (i) the
   318 are finding (3)'s recorded residue exactly — the model's `deliv`/guard-family
   obligation is stated at the tracked `atop` while Java's entitlement is the
   ratcheted guarantee; the fits are right, the plane is not. (ii) the 162 are a
   missing-arm observation ON TOP of the plane: fresh, unlocked, unsuspended slices
   that are momentarily UNSERVICEABLE (no fit at any plane) — Java parks them
   implicitly (they are neither `Waiting` nor `SealedOn` nor `Held`/`Frozen`) and
   delivers them later by growth or mint; the model's parking vocabulary (born-above
   `SealedOn` suspension, `Waiting`, the pillar locks) does not cover the side-gated
   overhang shape at scaffold-free instants. The checker rendering was audited against
   both readings (conjunct autopsy above, `delivered_sound`'s exactness, the
   byte-identical refactor) — this is not a rendering bug. The tests are NOT weakened;
   the adjudication is the owner's: widen the tracked pair toward the ratcheted
   guarantee (e.g. carry Java's `escapeY` ratchet as the test plane — the census
   machinery already computes it), add the missing parked-fresh arm (the B/A modes'
   twin of the retained block tier), or keep the strict vocabulary and record the 480
   as the measured residue. Stage C (the verdict collapse and the FINAL pin) stays
   blocked until then.

**PROVISIONAL PIN (continuity only — the d2f34fd9… pin is dead with this round; the
FINAL pin remains unminted per the finding protocol):** `Conformance.lean` md5
`8d318d9296036bd1d4aabbeb2b3c3c2b`.

**The `replay_menu` blocker list, updated:** (i) DONE; (ii) DONE — the routing slot
AND the G/W/U tests are landed and reflected; what remains of (ii) is consuming them:
the loop-level threading that hands `deliveryViolation = none` per accepted step to
the assembly (the `find?`-acceptance reading of `obodyDeliv`, the analogue of
`obody_place_menu`), unwritten; (iii) the corpus re-dump stays staged (re-pinning
blocked on the adjudication); (iv) the assembly as ruled — serve arm the braidOk-keyed
disjunction, retained row against the checker's tracked `(anchor, W)`, burst arm at
the pillar item, `hey` the guard row's only threading fact — with the guard-family
fields now supplied by `delivered_sound` + the domain lemmas at the instants the
adjudication legitimizes.

### The certified-plane round CLOSED — sweeps, tamper, VERDICT COLLAPSE, FINAL PIN (2026-08-07)

The remainder of the delivery-plane round, executed stage-by-stage with a green
boundary after each. Stages A (Braid's `certY` tracked plane) and B (the checker's
`deliveryPlane` discharge + `serviceable_of_domain`) were inherited in-tree from the
interrupted predecessors and are VERIFIED here, not re-derived.

**STAGE 1 — VERIFICATION (green).** Fresh full Docker build from the tree with
`Reflect.olean`/`.trace` deleted first (the olean trap), `lake build conformance` and
`lake build` as SEPARATE invocations, then `AxiomCheck`: all exit 0, 0 sorries, clean
over 985 axiom-dependent declarations (+23 axiom-free) on exactly
{propext, Classical.choice, Quot.sound} — `serviceable_of_domain` the one new entry,
Stage B's death certificate for the parked-fresh class, landed and audited. Evidence:
`/var/tmp/final-pin-2026-08-07/` (build logs, axiom outputs, sweeps, audits).

**STAGE 2 — SWEEPS (clean; the finding's 960 failures die at the resolved plane).**
Both corpora with the verified binary: OLD (91,004): 65,159 pass / 16,458
pass-interleaved / 9,387 pass-retained / 0 skip / **0 fail** — verdict-lines md5
`ddf17373c5dd1868751027f692ffd319`, byte-stable for the fourth consecutive round
(line-SET equality against the 2026-08-03 outputs checked directly, not only the
hash). REGEN (91,010): 65,162 / 16,459 / 9,389 / 0 / **0 fail** —
`6d2894f69324179ff8b4a894a6a06edf`, byte-stable. DELIVERY-GUARD/WAKE/UNSEAL all
failure-free at `deliveryPlane = max(anchor, heldFeetY)`. RECIPE TRAP, recorded: the
bar recipe's `sort` is the DEFAULT-locale sort (en_US.UTF-8); `LC_ALL=C sort` yields
a different md5 over the same byte-identical line set.

**STAGE 3 — TAMPER (clean, one expectation-note).** Old suite: baseline passes, all
seven mutations fail with their original messages, byte-identical before and after
the collapse. Controls re-verified: `entryseal` (ENTRY-SEALED), `braidok`/
`braidokbase` (the bucket flip; post-collapse the signal reads from the summary
counts, 1 retained vs 0). EXPECTATION-NOTE: the old `deliveryguard` world does NOT
pass under the new plane (the prior round predicted it would) — it still fails with
exactly DELIVERY-GUARD, because its tail serve `(9,2,2)` publishes a NON-ratcheted
hint equal to the re-based anchor (internal 2), so the max is trivial at that
instant; the world is a ratchet-tamper and stays a live control. The REBUILT control
per the recorded recipe is `tamper/deliveryguardraised`: violator slice `{(2,6,2)}`
(internal lvl 5) atop a two-cell tower, far low serve published at the JUMP-form
ratcheted hint (`f = w.y + 1`, held feet 4) — preempt clears at `feetY + 1`
(approach 5 ≤ 5; note `preemptOk` has NO bornAbove exemption, so the published hint
must cover the violator), the discharge plane is GENUINELY RAISED (anchor 2 < held
feet 4 < lvl 5), `walkReach` dies above the plane, `MintTouch` fires
(`lvl = plane + 1`) but its `gap` fit dies on the BUILT pillar cell, and no
window/plane-equality `ContB` form exists — caught by exactly DELIVERY-GUARD at the
raised plane. Causation pair: the identical world minus the one violator cell passes
plain (`/var/tmp/final-pin-2026-08-07/dgr-control/`). Design lesson for successors:
a violator beside the stair gets DELIVERED by the `diag2` plane-equality `ContB` arm
(support = the stair step, corridor open at the plane) — the violator column must be
clear of ALL side/diag supports at its plane, or the corridor genuinely shafted; and
the player leaves a tower top only by `R` (one terminal drop), never by walking.
The predecessor's staged `tamper-staging/deliveryguard2` is superseded
(input-invalid: two gateless slices).

**STAGE 4 — THE VERDICT COLLAPSE (owner-ruled) AND THE FINAL PIN.** `main`'s three
pass buckets collapse to ONE: every passing trace prints `PASS {name} [{file}]
({n} slices)`; interleaved/retained are dispatch bookkeeping of proven tiers, not
verdict grades, and live on the summary line only (`== conformance: N pass
(I interleaved, R retained), S skip, F fail (T traces)`). `replay` and the whole
proof surface are untouched — the collapse is `main`-only, and `orderReplay_eq`
survives byte-identical. Green boundary re-run in full (olean deletion, two build
invocations, AxiomCheck: same 985 + 23 on the standard three). FINAL sweeps: OLD
**91,004 pass (16,458 interleaved, 9,387 retained), 0 skip, 0 fail**; REGEN
**91,010 pass (16,459 interleaved, 9,389 retained), 0 skip, 0 fail**.

**THE SET-EQUALITY AUDIT (verified, exit 0).** The new pass-line set, normalized by
stripping the bucket label and payload down to the file key: exactly equal to the
union of the clean sweep's three buckets — which in a clean sweep is the full corpus
listing (91,004 / 91,010 files, since skip = fail = 0) — with zero duplicates; and
per-shard the demoted (interleaved, retained) counts equal the stage-2 bucket counts
exactly while the new pass count equals their three-bucket sum. Script + outputs:
`/var/tmp/final-pin-2026-08-07/audit-collapse.sh`, `audit-*.txt`.

**FINAL PIN (the provisional-pin era ENDS here):** `Conformance.lean` md5
`d49cf3b6239cd46636d17fd5c14ad85b` (the 8d318d92… provisional pin is dead with this
round, as is the 1c9fd086… Stage-B intermediate). FINAL verdict bars (same recipe:
cat the eight shard outputs, drop the `==` summary lines, default-locale sort,
md5sum — PASS lines now included):

* OLD corpus (91,004): **`722eea3320d7f158fcc6af5d569ab362`**
* REGEN corpus (91,010): **`3c192ea1c72bc071b149cb75b09d4491`**

**The `replay_menu` blocker list, updated:** (i) DONE; (ii) landed and reflected —
what remains is ONE lemma: the `find?`-acceptance reading of `obodyDeliv` (the
analogue of `obody_place_menu`): from an accepted step with
`oDeliv r = some (dd, dfeet, _)`, conclude `deliveryViolation … = none` and hence,
via the `find?`-none reading, per-member executable delivery at
`deliveryPlane (oAnchor r) dfeet` with the tracked `oWindow r` — G members outright,
W members under the released eligible/frozen pair, U members under the unsealed
post-filter — each then lands on `delivered_sound` + `gwFilter_of_hyps` /
`eligPair_of_hyps` / `uPost_of_hyps`; (iii) the corpus re-dump reduces to re-pinning
against THIS final pin; (iv) the assembly as ruled. Field-by-field supplier map for
the serve arm's `BraidConforming`, so the assembly is threading rather than
discovery: `mem`/`block`/`unbuilt`/`gates`/`elig` and the routed `post` from
`obody_place_menu`/`place_menu_item`; `sep` = `reserveUntouchedOk_sound`; `braid` =
`braidOk_sound` (TRUE side of the router); `entrySeal` = `entrySealOk_sound`; `nf` =
`frozen_sound`'s refutation; `route` = the movement pass's access facts; `certLe` =
definitional on `deliveryPlane` at the re-based landing (`b.y + 1 ≤ certY` is
`le_max_left`-shaped there); `guard`/`wake`/`unseals` = the (ii) lemma above at the
discharge instant; `cont` = `frontier_reach` + `WalkReach.le` (recorded, do not
re-derive); `esc` = `residentCert_of_flatEscapes` with `hey` — and the recorded
observation stands: `hey` and the `certY ≤ e.y + 1` conjunct are essentially the
same fact, so the exit threading should be stated once, not twice. The retained row
(`RetainedBlockConforming`, the router's FALSE side) reuses the same suppliers with
`braidOk_false_heldAbove` for the trigger at the RETAINED `(atop, W)`; the burst arm
is `place_burst_item`/`scaffold_opens_burst_item` at the pillar item.

ADDENDUM (same round): blocker (ii) is CLOSED — `obodyDeliv_accept` +
`deliveryViolation_none_guard`/`deliveryViolation_none_unseal` hand
`deliveryViolation = none` per accepted step to the assembly; axiom-checked on the
standard three.

### `replay_menu`: the threading landed, the assembly BOUNDARY-STOPPED (2026-08-07)

The assembly round, run against the final pin (`Conformance.lean` md5
`d49cf3b6239cd46636d17fd5c14ad85b`, byte-frozen and verified unchanged). What follows is
the whole of what landed, the consumption template it establishes, and the exact walls
the headline is stopped on. The headline is NOT stated: two of the recorded open
questions resolve AGAINST a pure-proof assembly this round, and a weakened statement —
an extra hypothesis excluding pillar locks, or a narrowed `esc` — is the scope-caveat
headline the round-32 stop forbids.

**Landed (0 sorries, axiom-checked on the standard three).** The discharge threading:
`deliv_discharged` walks a held delivery window along an accepted run to its discharge
instant — the only steps that can stand between a scaffold-free write and the next
non-pillar step are the two pillar bookkeeping arms (`obody_pillar_fields`: they write
`oChoices`/`oAband` and nothing else), so the verdict is `deliveryViolation = none` at
the WRITING state's own built/begun/pending/window/anchor, which ARE the discharge
instant's arguments; `obody_deliv_accept` reads the prologue's acceptance (the P1-cleared
state differs from `r` only in the held slot, transported by defeq at the explicit
tuple), and the slot/guard pairing rides as a hypothesis re-established through the
pillar arms (`.place` writes both slots in one breath — `oPlaceCommit_deliv`;
`r.fst = none` is `obody_yield_slot`). The prefix bridges: `along_decompose` (an `Along`
consumed at one decomposition point) and `accepted_at` (the step at the prefix's state
yields, and the run stays accepted from its post-state) on top of the in-tree
`stepRun_append_of_accept`. The `.place` write dossier, threaded to the obody level
(`obody_place_dossier` at `OPlaceDossier`): the served slice, the stamped `begun` with
the first-serve discriminator and the entry seal (`oPlaceServe_entrySeal`), the
delivery-window write keyed at the PRE state, the held guard, the post-state untouched
reserve (`oPlaceCommit_reserve`), the braidOk routing of the tracked pair
(`oPlaceCommit_braid`), and the scaffold frame (`obody_place_scaf`). The domain rows:
`deliveryDomains_mem_gw`/`deliveryDomains_mem_u` (membership with the definition's
filters verbatim, through `mem_filterMap_of_ite`), the `begunPre` recovery exact in both
serve cases (`begunPre_first` POINTWISE — hash sets are not extensional and the seal
tests consume `contains` only; `begunPre_begun`), and `reserveOk_not_frozen` — the
item's `nf` field read off the ledger's L5 row. Deviations from the work order, with
reasons: `reserveOk_not_frozen` routes through `frozen_complete` (already in-tree) as a
purely Boolean contradiction instead of the prescribed model-side destructuring —
strictly simpler, same statement; `deliv_discharged` carries `r.fst = none` and the
`oDeliv`-`oHeld` pairing as hypotheses (the work order's own "simplest" option); the
`begunPre` recovery is pointwise rather than a set equality, as above.

**The consumption template** (the successor starts here): decompose the accepted run at
a scaffold-free `.place` with `orderReplay_pass` + `accepted_at` (the list is
`(t.steps.push (.walk t.start)).toList`); read the dossier with `obody_place_dossier`;
the discharge verdict is `deliv_discharged` at the post-state `r'` — `hacc` from
`accepted_at`'s second component, the slot from `obody_yield_slot`, the pairing from the
dossier's `oHeld`/`oDeliv` rows, `(oScaf r').isEmpty` from `obody_place_scaf` —
instantiated at the dossier's `dd` and `dfeet = f - oShift t`, judged at the POST
anchor/window, and the braidOk routing row says which pair that is (re-based landing or
retained). Then per member: `deliveryViolation_none_guard`/`_unseal` → `delivered_sound`
with the membership rows, `gwFilter_of_hyps`/`eligPair_of_hyps`/`uPost_of_hyps`, and the
`begunPre` recovery at the dossier's first-serve discriminator. The `Along` payloads
(`MenuSide`/`BurstSide`/`PendingSide`, hence `place_menu_item`/`place_burst_item`/
`scaffold_opens_burst_item` for the burst arms) reach the same decomposition point
through `along_decompose` on `menuBurstPendingAlong_of_pass`; the two-loop facts
(`oplace_fresh`, `oplace_pending`) through `OFull` exactly as `pendingAlong_of_pass`
runs it.

**The walls, measured exactly (why the headline stops here).**

* **OQ2 — the lock exclusion of the wake/unseal families.** `deliveryDomains` excludes
  pillar-locked slices (`pillarHeldPre`) from all three families. The `guard` field
  excludes them model-side through its `owed` instantiation (`Gates … (owed T') σ.scaf`
  fails for a locked slice at `σ.scaf = ∅` once `owed T'` is the rendered committed
  cells whose choice targets `T'`), but `wake` and `unseals` take the BARE `Gates` and
  carry no lock hypothesis, so a locked slice released at this placement owes a
  `DeliveredB` the checker never judged. Findings: (i) `checkPillarChoice` tests
  `eligible` AND `!frozen` at commitment (`Conformance.lean:713,715` — the work order
  recorded only `eligible`), and `Held` is anti-monotone in `remaining` (its `U` rides
  `remaining`; `HasPeel`/`Charges` are state-free), so the Held disjunct of a locked
  slice's wake trigger is refutable GIVEN a new run invariant — every live lock's target
  eligible at commitment, preserved because `pending` only shrinks and `eligible` is a
  `pending.all`; an `OBurstInv`-style relation over `oChoices ++ oAband`, unwritten.
  (ii) `Frozen` is PRESERVED by a mid-slice placement — the freeze's witness reserve
  cell lies in `T''` and the placed block does not (slice disjointness), and
  `unbuiltDirectGates R ⊆ T''` only shrinks — so a Frozen-release wake forces a
  COMPLETING serve, `remaining' = remaining.filter (· ≠ T)`, where `frozen_thaw_sharp`
  (Braid.lean:3457) pins `lvl T'' = lvl T + 1 = b.y + 1` EXACTLY (the `R = T` case dies
  on the completing slice's own `Gates`; the preservation lemma itself is also
  unwritten). (iii) THE WALL: delivering the released slice at the post state needs a
  CLEAN fit THERE, and no `¬ Waiting`-at-post exists for a `pillarHeldPre`-excluded
  slice; a fresh non-lateral fit's approach `= lvl T'' = b.y + 1 ≤ certY` would close if
  post-cleanliness were available — this is the mode-A dirty-fit residue geometry of the
  2026-08-06 census, now pinned to the single level `b.y + 1`. The lateral `+1` case is
  vacuous — locked slices are unbegun (the commitment tests `!begun`, and L3 bars every
  block of a locked slice thereafter). `unseals` hits the same wall, and a locked slice
  CAN be wide-sealed (the commitment's seal loop, `Conformance.lean:732`, is own-column
  only). Candidate next moves, in order: the lock-eligibility run invariant (mechanical);
  a post-state cleanliness source for released locked slices — a new checker test at the
  discharge (an executable round against the standing bars) or a model-side dirty-fit
  analysis at the exact `b.y + 1` pin; or the owner narrows the two fields' lock scope
  the way `guard`'s `owed` already does — adjudication, not proof.
* **OQ3 — `esc`'s certY against the ratcheted hint.** `residentCert_of_flatEscapes`
  yields the record at `certY = atop = b.y + 1`; the item wants
  `certY = Conformance.deliveryPlane anchor' dfeet`, which exceeds the perch plane
  whenever the hint ratchets (`hint − anchor` up to `+5` in the census). The populations
  are NOT the obstacle — `hpm` is caller-supplied and the guard-family machinery already
  concludes at the discharge plane — the residue is the EXIT conjunct `certY ≤ e.y + 1`.
  The movement pass verifies the held hint as `feet = w.y + (bj ? 1 : 0)` at a stance `w`
  standable and walk-reachable, with the exit plane flat-open (`checkCert`,
  `Conformance.lean:1188–1217`), so `hey` IS an acceptance fact; the remaining work is
  transporting that exit witness across the insert to the post world (standability can
  break at the head space; `escape_mono_built_below` survives growth strictly below the
  plane; the placement lands at `b.y < dfeet` in the ratcheted band — measure the
  equality seam). The recorded observation stands: `hey` and the `certY ≤ e.y + 1`
  conjunct are one fact and should be stated once.
* **OQ1 — the `post` field's count sync,** measured, not landed: `OCnt` is an
  INEQUALITY (`countP ≤ rem[i]!`; the slice cell arrays carry no proved `Nodup`), so
  `rem[i]! − 1 = 0` yields the completion arm (`T \ insert b σ.built = ∅`, exactly as
  `ofull_yield` reads it), but the continuation arm's `(T \ insert b σ.built).Nonempty`
  from `rem[i]! − 1 ≠ 0` needs count EXACTNESS — a slicer `Nodup` lemma, or a different
  witness for the remainder.

**What remains beyond the walls:** the serve-item master lemma (braid row at the
re-based pair, retained row at the kept pair — `braidOk_sound`/`braidOk_false_heldAbove`
route them off the dossier's braid row), the headline statement with the burst arms
routed through `place_burst_item`/`scaffold_opens_burst_item`, and — after the headline
— the acceptance-completeness direction, the owner's next candidate target (recorded
here; deliberately not started). -/

/- ### The OQ round: OQ1 LANDED, OQ2 and OQ3 resolved to priced adjudications (2026-08-07)

Run against the FINAL pin (`Conformance.lean` md5 `d49cf3b6239cd46636d17fd5c14ad85b`,
verified unchanged at every boundary). `replay_menu` is deliberately NOT stated: one wall
fell to proof, and the other two resolved AGAINST pure-proof assembly — each is now a
measured, priced adjudication, and this section is the decision brief the owner rules
from.

**OQ1 — LANDED (count exactness).** The slicer never pushes a cell twice — the scan's
`seen` guard IS the dedup — proved as `compIns_nodup`/`foldl_compIns_nodup`/
`compAbsorb_nodup`/`compScan_nodup`/`compStep_nodup`/`foldl_compStep_nodup`/
`components_nodup`/`mkWld_slices_nodup`; `countP_pred_of_nodup` is the one-flip counting
step. `OCntE` states `countP = rem[i]!` (the exactness `OCnt` deliberately avoided),
`ocntE_init`/`ocntE_yield` thread it alongside `OFull` untouched, and the payload is
`oplace_count_arms` + `CountSide`/`countAlong_of_pass`: at every accepted `.place`, a
zeroed `rem[i]!` builds the whole slice and a nonzero one NAMES a still-unbuilt cell —
the `post` field's continuation witness in checker terms. The Finset bridge to
`(T \ insert b σ.built).Nonempty` is assembly work, one membership send away.

**OQ2 — the lock exclusion: adjudication, recommendation (c).** One framing correction,
load-bearing: the pillar lock NEVER changes across a `.place` (`advancePillar` runs at
`.scaffold`, Conformance.lean:1737-1738; `dropPillar` at `.pillarAbandon`;
`abandonedLocks` clears at the first vanish, :1667), so a `pillarHeldPre` slice's
wake/unseal trigger always fires with the lock LIVE on both sides of the placement.
Findings: (i) the Held disjunct dies in full by pure proof — `eligible` is a
`pending.all` over static charge data (Conformance.lean:391-395), tested at commitment
(:713), preserved because `pending` only shrinks (:1843), and `not_held_iff_elig`
(Progress.lean:4809) + `Held.mono` (:4800) + `eligible_iff_end` (Reflect) carry it to
every later state (~150-300 lines, `OBurstInv`-pattern). (ii) A locked slice CAN freeze
mid-run: `unbuiltDirectGates` is `Frozen`'s only run-varying ingredient, later
placements can push a ring's reserve entirely into the locked unbegun target, and
`reserveUntouchedOk` legally hosts it there; Java documents the case
(SliceManager.java:608-609, `settle`'s `reserveFrozen` re-ask :861) — so (a) alone
CANNOT dissolve the wall. (iii) New: the wake's own pre-state hypotheses close the
non-lateral sub-case without post-cleanliness (`shape_exists` at pre + pre-`¬ Waiting`
+ a sharp one-insert fit transport + `certLe` arithmetic at the thaw's pinned
`lvl T' = b.y + 1`); the surviving residues are the lateral-only-at-pre geometry (wake)
and the `lvl T' = b.y + 2` seal-owner arm (unseals), plus a checker under-rendering:
Java forbids a locked slice being wide-sealed (`dependSliceOnScaffold` throws unless
`gatesRemaining == 0`, SliceManager.java:1420-1428) but `checkPillarChoice` tests only
cell-granular gates (:711). Options priced: (a) ~400-700 lines and `replay_menu` stays
blocked; (b) no pin-breaking checker variant is both corpus-safe and sufficient ((b′) =
render `javaGatesOk` in `checkPillarChoice` — safe by construction, kills only the
unseal residue); (c) narrow `wake`/`unseals` to the owed `Gates` form `guard` already
carries (Braid.lean:4827, :4848 vs :4816) — a 2-line model diff + ~150-300 Reflect
lines, Java-FAITHFUL: `settle` structurally cannot wake a live-locked slice
(SliceManager.java:861-863), the release IS the throw-enforced column continuation
(Planner.java:652-658, 1080-1130), and every path that hands a target back to generic
machinery operates on a dead lock, which the checker mirrors (`pillarHeldPre` false
from the first vanish). Both residues vanish and (a)'s invariant becomes unnecessary.
ADJUDICATION FLAGS: (1) the completeness-side consumers must not need the two fields
for locked slices — precedent: `progress_topped` paying for the `gates` narrowing;
(2) a JAVA-THROW world — a lock target whose freeze is still live when its column lands
makes Java throw (Planner.java:653-657); the narrowing makes the model silent about a
state Java crashes on — PAUSE-grade, the owner must rule, never a recorded caveat;
(3) confirm live sibling columns sharing a next cell cannot coexist with a running
burst (`advancePillar` advances the first only, Conformance.lean:1299-1303).

**OQ3 — the esc plane: adjudication, recommendation (c3); band-A fragment LANDED.** The
prescribed seam measurement ran on BOTH corpora (3,873,438 / 3,873,797 discharge
instants; recomputed anchors validated 960/960 against the 2026-08-04 sweep's own fail
output; scripts + per-instant dumps at `/var/tmp/oq3-seam-2026-08-07/`). The bands:
the perch covers `deliveryPlane ≤ b.y + 2` at 99.41% of instants (band A, both
corpora); the guarantee-stance exit covers almost all of the rest; the TRUE seam —
family-nonempty instants with NO acceptance-fact exit — is 383 OLD / 6 REGEN, and the
approach-dominated hint band (`dfeet > ey + 1`) is EXTINCT in REGEN: current Java never
publishes a hint more than one above the guarantee plane. The bj = 1 corridor-row seam
is 2-3 instants per corpus. The decisive negative: pricing the candidate executable
exit-coverage test (`deliveryPlane ≤ exitCover + 1` in `strandReason`'s own post-world
semantics) found it NOT corpus-clean — 102 OLD / 111 REGEN failures (~100 traces each),
where the corridor at `ey` is open but the escape stance is NOT climb-reachable from
the discharge perch (shortfall one level in ~85%). So the missing es-climb fact is not
merely unverified — it is FALSE at real accepted instants: no transport lemma can be
sound, no test of this form can be clean, and the boundary-stop's `hey`-transport
reading is corrected by measurement. Structural conclusion: with ONE `certY` serving
`guard` (which must sit at the checker's `deliveryPlane` — `delivered`'s plane enters
as equalities, `delivered_sound` is exact there) and `esc` (whose exit must cover
`certY`), the item over-promises relative to what Java maintains at the forced perch.
LANDED (the pure-proof fragment): `resident_of_exit` (the scaffold-free residency
dispatch at a caller-supplied exit) and `residentCert_of_flatEscapes_covered` (the
perch witness carries every certified plane up to `feet.y + 1` — band A closed).
OPTIONS: (c3) decouple the esc plane model-side — `esc` judged at a covered plane (the
perch-covered `b.y + 2`, or a carried guarantee plane) while the delivery families stay
at `deliveryPlane`; a Braid.lean change, owner-adjudicated; the ~100 unreachable-stance
instants and the bj = 1 pairs are exactly why nothing weaker suffices. (b3) the
executable test: DEAD as formulated (corpus cost above; family-gating still fails
81/89). Datum for the design: es IS climb-reachable at 99.4% of raised bj = 0 instants,
and REGEN's band-D extinction bounds the decoupled plane's shortfall vs `deliveryPlane`
by one except at retained anchors (4 anchor-dominated instants per corpus).

**Distance to `replay_menu` after the two rulings:** if OQ2 rules (c) and OQ3 rules
(c3), no wall is known to remain — the execution is the 2-line + esc-field model diffs,
their ~150-300-line lock-discharge invariant, the esc field's covered witness (already
landed), the OQ1 payload's Finset bridge, then the serve-item master lemma and the
headline exactly per the standing consumption template. No corpus re-pin is required by
either recommendation (both are model-side; the pin survives). The alternates that
touch the checker ((b′), (b3)) are priced above and not recommended. -/

/- ### OQ1's Finset bridge, and the census that forced the PLANE SPLIT (2026-08-07)

Run against the FINAL pin (`Conformance.lean` md5 `d49cf3b6239cd46636d17fd5c14ad85b`,
verified unchanged at every boundary). Two deliveries: OQ1's bridge, and the population
census that decides WHERE `ResidentCert`'s three population arms are judged. The census
is this section's load-bearing content — it is the evidence base of the plane split
(owner ruled (e1), same day), and `ResidentCert`'s trailing `delY` is where it went.

**LANDED — OQ1's Finset bridge (the `post` field, both tiers).** `sdiff_eq_empty_of_all_built`
and `sdiff_nonempty_of_unbuilt` are the two membership sends (`mem_TofOf` outward, the
built-set rendering inward); `pendingMap_filter` is the pending list's send — filtering the
INDEX list by `≠ i` is filtering the SLICE list by `≠ TofOf i`, because `TofOf` separates
in-range indices (`TofOf_ne`); `oplace_post_arms` assembles the three at one accepted
`.place` and IS the `post` field verbatim, at the served slice and the placed cell, off
`CountSide` and the loop's own pending write. One in-tree statement was SHARPENED to make
the arms line up: `OStep`'s pending disjunct reads
`((oRem r')[i]! = 0 ∧ pending' = pending.filter (· != i)) ∨`
`((oRem r')[i]! ≠ 0 ∧ pending' = pending)` — the second arm carries a count fact, so a
zeroed count excludes the non-filtering branch and the completion arm's
`remaining' = remaining.filter (· ≠ T)` is reachable. The two consumers (`ofull_yield`,
`oarms_lockInv`) take the extra component by one `rcases` pattern each;
`oPlaceCommit_step`'s leaf discharges it from the split's own negated `if` condition.
Axiom-checked on the standard three.

**THE CENSUS — `esc`'s M1/M2 populations at `atop`, refuted on both corpora.**

*The statement.* The census judges the (c3) spelling of `ResidentCert`, in which the three
population arms conclude at `atop` and `certY` keys only the exit conjunct
`certY ≤ e.y + 1`. `BraidConforming.esc` is
`ResidentCert … remaining' (windowStep W b) (b.y + 1) (b.y + 2)`
`⟨insert b σ.built, σ.scaf, b.up⟩`,
so its `atop` is the LANDING `b.y + 1`; `RetainedBlockConforming.esc` keeps the retained
`atop`. Both landed suppliers (`resident_of_exit`, `residentCert_of_flatEscapes_covered`)
witness the exit with the perch, `e = σ'.feet`, `e.y = b.y + 1`, and both route S1/M1/M2
through the single obligation

    hpm : ∀ T ∈ remaining', Gates schematic σ'.built T → ¬ SealedOn σ' remaining' T →
      ¬ Waiting schematic σ' (T \ σ'.built) → ¬ Held … remaining' T →
      ¬ Frozen … remaining' σ'.built T → PillaredMint schematic σ' (T \ σ'.built) →
      DeliveredB … σ' atop (windowStep W b) (T \ σ'.built) ∨ lvl T ≤ atop + 1

(M1's own `lvl T ≤ e.y` escape is `lvl T ≤ b.y + 1`, weaker than the `atop + 1` disjunct
at the ordinary row and unavailable at the retained one; M2 has no exit escape at all).

*Why `DeliveredB … atop` is unsatisfiable above `atop + 1`.* For `lvl T ≥ atop + 2`:
`WalkReach` needs `approachY sh b' ≤ atop` and `approachY` is `b'.y` (`b'.y + 1` for
`lateral`), so it is `≥ atop + 2`; `ContB`'s every anchor form pins `support.y = atop - 1`
(the window's cells sit at `atop - 1` by `windowStep_lev`, side-adjacency preserves the row,
and the plane-equality anchor is `support.y + 1 = atop`) while a fit's support is at most two
under its block, hence `≥ atop`; `ScafPin` is dead at a scaffold-free state; `MintTouch` wants
`lvl T = atop + 1` exactly. So `hpm` reduces to a POPULATION claim: **no post-state pending
slice at `lvl ≥ atop + 2` is simultaneously gated, unsealed, unwaiting, unfrozen and
pillared-mint.**

*The measurement.* That claim is FALSE at accepted instants. Probe + outputs persisted at
`/var/tmp/esc-pop-2026-08-07/` (`esc_pop*.py`; the replay is `conjunct3.py`'s, verbatim,
with the predicate above evaluated over every pending slice of the POST state). Domain:
the 480 instants per corpus that the 2026-08-04 anchor-plane sweep named — the richest
known source, and a LOWER BOUND, since `hpm` quantifies over every scaffold-free serve.
Result, OLD (91,004) and REGEN (91,010) alike: **213 of 480 instants carry a violating
slice — 190 of them the checker's OWN reported G-family member** (so `eligible ∧ ¬frozen ∧
¬pillarHeldPre ∧ gatesOk ∧ ¬waiting ∧ ¬sealed` are the checker's admission facts at PRE,
and `¬ Held` at POST is free by `Held.mono` since `pending` only shrinks), 23 a different
post-state slice. `lvl − atop` among the violations: `+2` 176, `+3` 33, `+4` 4. The 267
CLEAR instants are those whose failing slice sits at `lvl = atop + 1`, where the `lvl T ≤
atop + 1` disjunct pays. The probe excludes any slice for which a freezing ring could
exist (`Data.frozen`'s necessary condition: some other pending ring's unbuilt direct
supports nonempty and wholly inside the slice), so the exclusion is conservative in the
refutation's favour.

*The exhibit.* `/var/tmp/sweep4/b3/trace-8100814368895050-4146.txt`, shifted frame: the
scaffold-free serve of `b = (3,2,3)` re-bases the pair to `atop = 3`, window `{(3,2,3)}`.
Pending slice 16 sits at `lvl 5 = atop + 2`, FRESH, remainder `{(7,5,5)}`, gates complete,
unsealed, unwaiting, unfreezable, and carries the clean `diag2` fit with support `(7,3,4)`
and pillar cells `[(7,4,4),(7,5,4)]` — `PillaredMint` outright. `lvl T = 5 > atop + 1 = 4`
and every delivery arm at plane 3 is dead by the paragraph above. The trace PASSES the
pinned checker.

*What this is and is not.* It is not a rendering bug and not a missing supplier: the
checker verifies delivery at `deliveryPlane = max(anchor, heldFeetY)` — the certified-plane
round's own resolution of the 2026-08-06 finding, which measured anchor-plane delivery
false at exactly these instants — while (c3) moved `esc`'s populations DOWN to the anchor.
The two axes trade off and the trade is now priced on both sides: the PRE-(c3) form
(populations at `certY`) is supplied by the G family verbatim at `certY := deliveryPlane`,
and its cost is the exit conjunct — OQ3's own census put the true exit seam at 383 OLD /
**6 REGEN** instants (band A, the perch cover, carries 99.41%). The POST-(c3) form pays 213
OLD / 213 REGEN on the population axis. On the corpus that reflects current Java the
pre-(c3) form is two orders of magnitude cheaper.

*Options, priced, for the owner.* (e1) SPLIT THE PLANES INSIDE `ResidentCert`: keep the
exit conjunct at the perch-covered `certY` (what (c3) bought) and put the population arms
back at a THIRD parameter instantiated at `deliveryPlane` — a `Braid.lean` change adding
one plane argument, whose supply side is then `delivered_sound` + the G/W/U domain lemmas
exactly as for `guard`, and whose consumption side must be re-checked at
`BraidSched.escape`, `stepBlock`, `stepPillar*`, `stepBlockRetained` and the flat driver's
`esc` constructions. This is the only option that pays neither seam. (e2) Keep (c3) and
add a checker test that the population claim holds at the anchor — REFUTED by the
measurement above (it would fail ≥213 instants per corpus; it is Java's behaviour, not a
tampering signal). (e3) Keep (c3) and supply M1 with a RAISED exit witness — dead on
OQ3's own measurement: the escape stance is not climb-reachable from the discharge perch
at real accepted instants (102 OLD / 111 REGEN), and M2 has no exit escape at all. (e4)
Narrow the population arms' premises so the violating slices are excluded — this is a
model-side narrowing of the born-above parking vocabulary (the violators are FRESH,
unbegun, un-suspended slices two-plus planes above the landing whose only fits are pillar
fits), i.e. the same "parked-fresh" class `serviceable_of_domain` retired on the
serviceability axis; it would have to be re-opened on the mint axis, and every consumer of
M1/M2 in `stepBlock`/`stepPillar`/the flat driver re-audited.

**THE RULING (owner, same day): (e1), landed.** `ResidentCert` carries a TRAILING OPTIONAL
plane `delY` defaulting to `atop`: the exit conjunct stays at the perch-covered `certY`,
the population arms are judged at `delY`, and every `esc`/`escape`/`residency`/`post` field
passes its own certified plane. The flat driver, where `certY = atop`, reads exactly as the
single-plane spelling did. Neither seam is paid — the exit stays inside band A's cover and
the populations sit where `delivered_sound` supplies them. -/

/- ### The serve-item assembly: BOUNDARY-STOPPED on the lock exclusion in `esc`
     (2026-08-08)

Run against the FINAL pin (`Conformance.lean` md5 `d49cf3b6239cd46636d17fd5c14ad85b`,
verified unchanged at entry and exit; `Conformance`/`Rules`/`Strategy`/`Progress`/
`Interleave`/`Braid` byte-untouched this round). `replay_menu` is NOT written and the
serve-item master lemma is NOT written, because one of the seventeen fields has no
supplier and cannot get one from acceptance: `esc`. This section is the stop record.
The stop is on a `Braid.lean` STATEMENT, so it is an adjudication, not proof work.

**Boundary verified before and after.** `lake build conformance` exit 0 (after deleting
`Reflect.olean`/`.hash`/`.trace`), `lake build` exit 0, `AxiomCheck` exit 0 over 1050
axiom-dependent declarations (+24 axiom-free) on exactly
{`propext`, `Classical.choice`, `Quot.sound`}, 0 sorries.

**THE WALL — `esc` obligates delivery for PILLAR-LOCKED slices; the checker excludes them
from all three delivery families.** This is OQ2's lock exclusion, in the one field the
owner's OQ2 ruling (c) did not reach.

*The asymmetry, exactly.* `guard`, `wake` and `unseals` each take the OWED-form gate
premise `Gates schematic σ.built T' (owed T') σ.scaf`, so `lock_refutes_owed_gates` makes
them VACUOUS at a slice a live pillar commitment still owes cells to — mirroring
`deliveryDomains`'s `pillarHeldPre` filter, which drops such a slice from the G, the W and
the U family alike. `ResidentCert`'s three population arms (S1/M1/M2, and hence
`resident_of_exit`'s single obligation `hpm`, and hence `esc` in BOTH block tiers) take the
PLAIN `Gates schematic σ.built T`. A locked slice satisfies it — the lock lives in the
pillar population, not the schematic one — so `esc` demands
`DeliveredB … σ' certY W' (T \ σ'.built) ∨ lvl T ≤ atop + 1` for a slice the checker never
judged. The obligation is not vacuous: `olockInv_not_held` proves precisely that a live
lock's target is NOT `Held` (eligibility is tested at commitment and `pending` only
shrinks), which is the one premise that might otherwise have excused it.

*Why no other acceptance fact reaches it.* Three exits, all closed. (1) The U family
carries the same `!pillarHeldPre` filter, so the seal dispatch does not help. (2)
`DeliveredB` is NOT monotone in its plane — `ContB` pins `support.y = atop - 1` and
`MintTouch` wants `lvl T = plane + 1`, both equalities — so no delivery verdict at another
plane transports to `certY = deliveryPlane (oAnchor r') dfeet`. (3) `preemptOk` is the one
checker test with NO lock exclusion, and its `walkReach` sits at `feetY + 1` with
`feetY = dfeet`; `WalkReach.le` only goes UP, so it reaches `certY = max(atop, dfeet)` only
when `dfeet < atop`. Measured: that never happens at a residual instant (0 of 3,995 on each
corpus) — the hint is at or above the anchor at every one of them, which is exactly what
the escape-guarantee ratchet maintains.

*The measurement (both corpora, every scaffold-free serve).* Probe and per-trace outputs at
`/var/tmp/esc-lock-2026-08-08/` (`esc_prem.py`, `prem2-old.txt`, `prem2-regen.txt`,
`prem3-old.txt`). Domain: EVERY scaffold-free `.place` of every trace — 3,660,559 serves in
91,004 OLD traces, 3,660,847 in 91,010 REGEN — with the POST-state premises of `hpm`
evaluated over every POST-pending slice at `lvl ≥ atop + 2` (where the `lvl T ≤ atop + 1`
disjunct cannot pay), then each such residual obligation classified by whether the PRE state
admits it into a checker family. Result, IDENTICAL on both corpora:

* residual obligations **4,435**; of these **3,995 are `pillarHeldPre` at the serve**, in
  **1,226 traces**, and 440 are ordinary G-family members (dischargeable).
* over the 3,322 locked residuals the probe emits detail lines for (it prints at most six
  per trace), `lvl − atop` is `+2` 2,874, `+3` 420, `+4` 28, and both rows are hit: 3,306
  at a re-based pair (`BraidConforming`), 16 at a retained one
  (`RetainedBlockConforming`).
* `preemptOk`-dischargeable locked residuals: **0**.
* The probe excludes any slice for which a freezing ring could exist (`Data.frozen`'s
  necessary condition), so the count is conservative in the refutation's favour, and it does
  not model `Held` — which costs nothing here, since `olockInv_not_held` proves `¬ Held` for
  exactly the locked class.

*The exhibit.* `/var/tmp/sweep4/b4/trace-8100829771977445-12315.txt`, world frame, file
lines 308-312: `K 9 5 4 gap 1 1 9 4 4` commits a pillar column for target `(9,5,4)` with the
single cell `(9,4,4)`; the next two steps are the SCAFFOLD-FREE serves `P 11 2 8 …` and
`P 12 2 8 …`, with no `C 9 4 4` between them, so the lock is live on both sides of each
placement (`advancePillar` runs at `.scaffold` only). At each, the target's slice sits at
`lvl = atop + 2` with complete gates, unsealed, unwaiting, unfreezable and carrying its
clean `gap` fit — `PillaredMint` outright — while `deliveryDomains` drops it from G, W and
U. The trace PASSES the pinned checker.

**The second premise transport, unproved but unrefuted: `¬ Waiting`.** `hpm`'s premises are
at the POST state; the G/W filter's `!waiting` is at the PRE state, and `Waiting` transports
in NEITHER direction for free (a placement both creates fits and cleans pillar gates). The
counterexample geometry is pinned and narrow: a fit's pillar cells sit at `≥ lvl T − 1`, a
gate box reaches exactly two below, so the placed cell `b` can be the sole dirty gate only
at `lvl T = b.y + 3`, i.e. exactly `atop + 2` at a re-based pair. Measured over 81,996 of
the 91,004 OLD traces (3,950 of the 4,435 residual obligations): **0 residual slices are
PRE-waiting, and 0 are PRE-sealed** — so the U route is never needed and the `Waiting`
transport is never exercised, but neither fact is proved. The same sweep confirms the
`Gates` transport IS free on the residual population: 0 residuals fail PRE-gates, which is
the "gate box reaches exactly two below" argument, and that argument is the one to write
first in any future assembly.

**What IS threading, so the ruling round is short.** Every other field of both block tiers
has a landed supplier and needs only the standing consumption template: `mem`
(`place_menu_item` + `List.mem_map`), `block` (`mkWld_sliceOf_mem`), `unbuilt`
(`oplace_fresh`), `gates` (`LedgerStep.gates` + `lock_refutes_owed_gates` for the owed
conjunct), `elig` (`LedgerStep.elig`), `post` (`oplace_post_arms`), `sep`
(`reserveUntouchedOk_sound`), `braid`/`heldAbove` (`braidOk_sound` /
`braidOk_false_heldAbove`), `entrySeal` (`entrySealOk_sound`), `nf`
(`reserveOk_not_frozen`), `route` (`placedRun_of_mbody`), `certLe` (`le_max_left` on
`deliveryPlane`), `guard`/`wake`/`unseals` (`deliv_discharged` +
`deliveryViolation_none_guard`/`_unseal` + `delivered_sound` with
`gwFilter_of_hyps`/`eligPair_of_hyps`/`uPost_of_hyps`, the `begunPre` recovery, and the lock
exclusion by `lock_refutes_owed_gates` + `olockInv_not_held`), `cont` (`frontier_reach` +
`WalkReach.le`). The `esc` exit half is landed too
(`residentCert_of_flatEscapes_covered` at the perch, off `mbody_place_ambient`); it is only
`hpm` that stops.

**Options, priced, for the owner.**

* **(f1) Extend OQ2's ruling (c) to `ResidentCert`'s population arms** — give `ResidentCert`
  an `owed : Finset Pos → Finset Pos` parameter (default `fun _ => ∅`, the `Gates` pattern
  the `delY` split already uses) and read `Gates schematic σ.built T (owed T) σ.scaf` in
  S1/M1/M2. `BraidSched` and `ReachableBraidSched` already carry an `owed` argument, so the
  supply side is `lock_refutes_owed_gates` verbatim, exactly as for `guard`. Java-faithful
  for the recorded OQ2 reason: `settle` structurally cannot wake a live-locked slice
  (`SliceManager.java:861-863`) and the release IS the throw-enforced column continuation
  (`Planner.java:652-658, 1080-1130`); the checker mirrors it in `deliveryDomains`. Cost:
  a Braid.lean parameter change plus a re-audit of every CONSUMER of M1/M2 — narrowing the
  arms' premises makes them easier to produce and harder to consume, so producers
  (`stepBlock`, `stepPillar*`, `stepBlockRetained`, the flat driver) are safe by
  construction while `BraidSched.escape`'s consumers must be checked. In the flat driver
  `owed` is `fun _ => ∅`, so the owed form and the plain form coincide and nothing moves
  there at all. ADJUDICATION FLAG, the same one OQ2 carried: a lock target whose freeze is
  still live when its column lands makes Java throw (`Planner.java:653-657`), so the
  narrowing makes the model silent about a state Java crashes on — PAUSE-grade, the owner
  rules, never a recorded caveat.
* **(f2) A checker test.** Add the locked slices back into the delivery domains. REFUTED as
  formulated: it would have to deliver 3,995 obligations per corpus that Java does not
  maintain at those planes; it is Java's behaviour, not a tampering signal, and it breaks
  the pin.
* **(f3) A model-side narrowing of the population arms' premises** so locked slices fall
  out geometrically rather than by the owed gate. This is (e4)'s shape on a different axis
  and re-opens the parked-fresh class `serviceable_of_domain` retired; not recommended
  while (f1) is available and already precedented.
* **(f4) Build the run-level delivery invariant** — carry `BraidSched.deliv` along the
  accepted run as an induction rather than reading it per discharge. This is the move the
  2026-08-07 `BraidReunion` note records as "the assembly's remaining decision"; it would
  subsume both this wall and the `Waiting` transport, and it is a large induction (the
  invariant must be re-established across every arm, including the pillar bookkeeping).

**PROGRAM SUMMARY — what is proved, stated once.**

*The Dream pair, first half: the strategy always succeeds under the Rules.*
`Builder.braid_buildable_on_foot` (`Braid.lean`) — for any schematic with non-negative
blocks, a bottom-supported slicing and an exterior start, there exist events and a final
state with `WalkRun (extOf schematic) schematic (Inv schematic) ⟨∅, ∅, start⟩ es σ'`,
`σ'.built = schematic` and `blocky es`: the whole schematic gets built, on foot, by legal
physics, from nothing. Its engine is `Builder.BraidSched.complete_flat` — from any
scaffold-free state carrying the stack-braid scheduler invariant and the legacy parked
dispatch, the same conclusion, by induction on `(schematic \ σ.built).card`. Hypotheses are
geometric and static only: `habove`, `hext`, `hgood`, `hconnS`, `hdisj`, `hrkP`, `hrkL` —
good slices, connected, pairwise disjoint, with peel and leave ranks. No strategy is named
anywhere: the menu is quantified over, and every conforming choice steps the class
(`OperationalWorkMenu`, `executeOperationalWork`).

*The Dream pair, second half: an accepted trace is a legal run building exactly the
schematic.* `Reflect.replay_physics_complete` and `Reflect.replay_physics_exact`
(`Reflect.lean`) — from `Conformance.replay t = .pass x k n` plus the ingestion facts
(`hterr`, `hpos`, `hI0`, `h0`, `hs0`, and for `_exact` the empty start `hempty`): events
`es` and a state `σ` with `WalkRun (OutOfBounds …) (SchemOf t.blocks) (Inv …) σ₀ es σ`,
`blocky es`, `Inv … σ`, the movement-pass correspondence `MReplay σ …`, and
`σ.built = SchemOf t.blocks`. The executable checker is `Conformance.lean`, byte-frozen at
the FINAL pin; the corpus verdict is 91,004 OLD / 91,010 REGEN pass, 0 skip, 0 fail, bars
`722eea3320d7f158fcc6af5d569ab362` / `3c192ea1c72bc071b149cb75b09d4491`.

*The third leg, `replay_menu` — every action on the proven menu — is NOT proved.* What IS
proved of the SCHEDULE, per accepted step: `place_menu_item` (a scaffold-free serve is a
`Conforming` span item, pendency unconditional, `MenuReunion` its one named reunion);
`place_burst_item` + `scaffold_opens_burst_item` (a burst is ONE item — the pillar choice at
its own target, and the served block is that target); `menuBurstPendingAlong_of_pass` (the
three payloads at every step of an accepted run); `countAlong_of_pass` + `oplace_post_arms`
(the count arms as the block tiers' `post`); `deliv_discharged` + `obodyDeliv_accept` +
`delivered_sound` (the G/W/U delivery obligations, per member, at the discharge instant);
`placedRun_of_mbody` (`route`); `residentCert_of_flatEscapes_covered` (`esc`'s exit);
`strandReason_sound` + `owedGuard_accessAll` (the no-strand guard as `AccessibleFrom` over
the imprintable domain); `lockInvAlong_of_pass` + `olockInv_not_held` (every live lock's
target stays eligible). The gap between that and the headline is exactly `esc`'s `hpm`.

**NEXT CANDIDATE TARGET (the owner's, recorded, NOT started): acceptance completeness.**
The converse direction — every conforming run has a faithful encoding the checker accepts.
Shape: from a `WalkRun` produced by `complete_flat`'s driver (or from any run whose steps
lie on `OperationalWorkMenu`), construct a `Conformance.Trace` whose terrain/blocks/steps
render that run, and prove `Conformance.replay t = .pass …`. It is the missing half of the
soundness statements above — today a trace the checker REJECTS is known to be nothing, and
this would make rejection meaningful. It is a different kind of induction from everything in
this file (constructing the executable's accepting path rather than reading one), and it
should not be started until the `esc` adjudication lands, because its `.place` arm has to
emit exactly the certificates the serve item carries.

ADDENDUM — (f1) ATTEMPTED AND REVERTED, with the cost measured (2026-08-08). The owner's
sequence of record retires the PAUSE flag that made (f1) look unrulable: the JAVA-THROW
world was probed and found REACHABLE (39-block production crash, 22/300 black-box seeds),
the owner ruled the fix, and it LANDED — burst-run selection is freeze-aware
(`columnRunnable` requires every owner re-locked behind the column's top cell to be
non-`reserveFrozen`, consulted by BOTH `chainFrozen` (the menu condition) and
`pillarColumnRunnable` (the serving choice) so they cannot disagree; the freeze cannot
change between selection and landing because a burst's interior places only scaffold cells,
which never move the ring conditions; freeze onset withdraws a live base at `blockPlaced`'s
`unstartedDirectGates`-to-1 transition and the drain's completion re-emits it; no deadlock
since a reserve is never a drain, `bottom_thaw`). So the model's silence about locked slices
renders a real menu condition, not an unexamined assert, and OQ2 (c) was ruled on that basis.

(f1) was implemented on that authority and REVERTED at the measured cost. The encoding
itself is free: `owed` paired with its scaffold set (`oscaf`) as TWO trailing optionals
defaulting to `(fun _ => ∅, ∅)` makes the default premise SYNTACTICALLY the plain `Gates`,
so adding the parameters and rewriting the three population arms costs ZERO churn. What is
not free is narrowing the fields. The chain is forced: `BraidSched.step` fills the
scheduler's `escape` from the item's `esc`, so narrowing `esc` forces narrowing `escape`;
and `escape`'s population arms have CONSUMERS. Measured, at the point of reversion, 17
errors, in three groups.

* **The flat driver moves — and this is the recorded stop condition.** Twelve sites. The
  decisive one is `Gates.toPlain` (`Braid.lean:11422`): the flat driver deliberately WEAKENS
  owed-form gates to the plain form before feeding the residency arms, and the narrowing
  reverses that arrow. Others hold only the plain form outright (`:10096`,
  `hm2₀ T' hT'r hg` with `hg : Gates schematic σ.built T'`), or construct certificates at the
  default that must then be built at `owed σ.scaf` (`:10355` `hesc'`, `:10759` `hescF`).
* **The premise "`owed = ∅` in the flat driver" is FALSE.** `complete_flat` universally
  quantifies `owed`, and its induction threads a fresh `owed₁` per step
  (`Braid.lean:15511`). The flat driver runs at an ARBITRARY owed map carried by
  `BraidSched`, so narrowing by the scheduler's own `owed` bites it directly. Any pricing of
  (f1) that assumes otherwise is pricing a different change.
* **The item's `owed` and the successor scheduler's `owed'` are different maps.** Five step
  lemmas (`step`, `stepPillar`, `stepPillarStaged`, `stepPillarRetained`,
  `stepBlockRetained`) fill `escape` at `owed'` from a certificate at `owed`, and
  `ResidentCert` is not monotone across that change. `ResidentCert.narrow_owed` (the a
  fortiori coercion from the default) does not bridge it — it only goes from `∅`.

None of this refutes (f1); it prices it. What it costs is a re-audit of every M1/M2 consumer
in the flat driver plus an `owed`→`owed'` transport for the step lemmas — model-side proof
work in the file whose two headline statements must stay byte-identical, i.e. exactly the
"(a) ~400-700 lines" shape OQ2 priced and declined. The alternatives stand as the previous
section records them, and (f4) — the run-level delivery invariant — is now the more
attractive of the two remaining, because it subsumes BOTH this wall and the `¬ Waiting`
pre/post transport in one induction rather than paying for them separately.

Two residues to carry forward honestly, neither swept: (a) `replay_menu`, when it is
written, will claim NOTHING about pillar-locked slices' delivery — that is the pillar tier's
`committed`/`owedLive` machinery's job and the checker's own `pillarHeldPre` exclusion, and
it must be stated as such rather than left implicit; (b) the `¬ Waiting` pre/post transport
is a genuine proof gap that is EMPIRICALLY EMPTY (0 residuals PRE-waiting and 0 PRE-sealed
across 81,996 of 91,004 OLD traces) — it must appear as a named hypothesis or a recorded
residue, never as silence. -/

end Reflect
