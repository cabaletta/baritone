import Braid

/-!
# The escape plane, split off the perch

`BraidSched` judges its certificate's EXIT at `σ.feet.y + 1` — the plane the player's own
perch covers — and its POPULATION arms at the ratcheted `certY`. That pins the exit cover to
the feet, which is strictly weaker than what Java maintains. `Planner.java:496-517` ratchets
`escapeY` on two explicit branches only (`escapeY = playerSuperposition.y`); the fall-through
— the player descended and `navmesh.connected(escapeStance, playerSuperposition)` came back
true — leaves `escapeY` where it was, i.e. STRICTLY ABOVE the perch. So Java guarantees a
climb-reachable escape stance at a plane at or above the perch, and the scheduler's spelling
throws that away the moment the feet drop.

This file names the three-plane schedule `BraidSchedE`, which records the escape plane `escY`
as its own parameter between the perch and the delivery plane, and states the completion
theorem over it. The collapsed `escY = certY = atop` schedule — the flat driver — is exhibited
as an instance (`BraidSchedE.of_flat`), and the existing proven driver `BraidSched.complete_flat`
is re-derived from the generalized statement (`complete_flat_of_complete`), which is what makes
the generalization a statement about a strictly larger class rather than an empty one.

**The headline is `BraidSchedE.any_menu_safe`**: from a state of the class, for ANY menu item,
the successor is in the class and the schematic is still completable from it. It is deliberately
separated from menu NON-EMPTINESS. Non-emptiness (`BraidSchedE.progress`) is an existential and
may name a convenient block; invariant preservation (`BraidSchedE.step_any`) is universal over
the item and may not read anything off it. Only the former is admitted; the driver
`BraidSchedE.complete` is the measure induction over the two, with no hole of its own.
-/

namespace Builder

/-- **The certificate is antitone in its exit-cover slot.** `certY` occurs in exactly one
conjunct of `ResidentCert`, the exit's coverage demand `certY ≤ e.y + 1`; the population arms
read the trailing `delY` instead. So a certificate covering a higher plane is a certificate
covering every lower one, with the same exit. -/
theorem ResidentCert.lower_cover {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY certY' delY : ℤ}
    {σ : State}
    (h : ResidentCert Ext schematic slices remaining W atop certY σ delY)
    (hle : certY' ≤ certY) :
    ResidentCert Ext schematic slices remaining W atop certY' σ delY :=
  let ⟨e, hc, hf, hcov, h1, h2, h3, he⟩ := h
  ⟨e, hc, hf, le_trans hle hcov, h1, h2, h3, he⟩

/-- **The parking band the three-plane driver takes**, in place of `LegacyParked`.

`LegacyParked` (`Braid.lean:4289-4293`) admits exactly two altitudes: the perch AT the anchor,
or one plane below it carrying a `PillarFollowUp` witness. Java's retained-altitude block tier
satisfies neither. `RetainedBlockConforming` (`Braid.lean:6550`) is the wake-below-begun serve,
and its defining field `heldAbove` (`:6562`) keeps a still-begun pending slice `C` strictly
above the placed block (`b.y < lvl C`); the schedule's own `braidLe` then reads `lvl C + 1 ≤
atop`, so the perch — feet at `b.up` — sits at `σ.feet.y + 1 ≤ atop`, with no follow-up datum
anywhere in the tier. That tier is 18,776 of 182,014 corpus traces (10.32%), so the two-plane
dispatch is not a premise the thread can supply.

`ParkedE` is the weakest statement that both `LegacyParked` arms and the retained band satisfy,
and it is exactly their disjunction rather than a lossy weakening of it: the retained band's
own bound is `σ.feet.y < atop`, which already subsumes `LegacyParked`'s one-low arm, so
`LegacyParked ∨ σ.feet.y < atop` collapses to `σ.feet.y ≤ atop` on the nose. Nothing is thrown
away by dropping `PillarFollowUp` — any premise that covers the retained tier must already
handle a one-low perch that carries no follow-up, because `heldAbove` bounds `lvl C` from below
only and `lvl C = b.y + 1` is attainable.

This is a widening of an ADMITTED theorem's premise, i.e. a strengthening of the theorem: the
scaffold-free driver must make progress from a perch anywhere at or below the anchor. That is
the statement Java's own scheduler needs. -/
def ParkedE (atop : ℤ) (σ : State) : Prop := σ.feet.y ≤ atop

/-- `LegacyParked` lands in the band from either arm: at the anchor, or one below it. -/
theorem ParkedE.of_legacy {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    (h : LegacyParked Ext schematic slices remaining W atop σ) : ParkedE atop σ := by
  change σ.feet.y ≤ atop
  rcases h with hft | ⟨hlow, -⟩ <;> omega

/-- **The three-plane braid schedule.** `base` is the braid class verbatim, so every structural
field — ledger, window, stack separation, delivery disjunction, commitment map — reads exactly
as before, and `base.certLe` still supplies `atop ≤ certY`. What is added is the escape plane
`escY`, sitting at or above the perch (`feetLe`) and at or below the delivery plane (`escLe`),
together with a certificate whose EXIT covers `escY` rather than merely the perch's own
`σ.feet.y + 1` (`escapeE`), its population arms still judged at `certY`.

`escY` is Java's maintained `escapeY` (`Planner.java:496-517`): the two ratchet branches drop it
onto the perch, but the fall-through — descent with `navmesh.connected(escapeStance,
playerSuperposition)` verified — leaves it high, so the retained escape stance is reachable at a
plane that the feet have since fallen below. `base.escape` can only ever say `σ.feet.y + 1`;
`escapeE` is where the retained plane lives. -/
structure BraidSchedE (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop escY certY : ℤ)
    (σ : State) (owed : Finset Pos → Finset Pos) : Prop where
  base : BraidSched Ext schematic slices remaining W atop certY σ owed
  feetLe : σ.feet.y ≤ escY
  escLe : escY ≤ certY
  escapeE : ResidentCert Ext schematic slices remaining W atop escY σ certY

/-- **The flat driver is the diagonal instance.** Collapsing `escY` and `certY` onto the anchor
recovers exactly the schedule the existing driver runs on: the escape plane is the anchor, and
the anchor's certificate is `base.escape`'s with its cover lowered from the perch's `σ.feet.y + 1`
to `atop`.

The hypotheses are the two-sided band `σ.feet.y ≤ atop ≤ σ.feet.y + 1` — the perch is at the
anchor or one below it. Both are needed and both are cheap: the lower bound is `feetLe`, the
upper bound is what lets `ResidentCert.lower_cover` move the cover down onto `atop`. `LegacyParked`
supplies both from either of its arms. -/
theorem BraidSchedE.of_flat {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {owed : Finset Pos → Finset Pos}
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hfeet : σ.feet.y ≤ atop) (hcov : atop ≤ σ.feet.y + 1) :
    BraidSchedE Ext schematic slices remaining W atop atop atop σ owed where
  base := hW
  feetLe := hfeet
  escLe := le_refl atop
  escapeE := hW.escape.lower_cover hcov

/-! ## The three pieces

The driver is deliberately split so that the two halves of the owner's ruling are separate
statements, and so that only the first of them is admitted:

* **`BraidSchedE.progress` — the menu is non-empty.** Existential: *some* legal next block
  exists. The witness may be picked for convenience; nothing downstream may assume it was
  the block placed. This is the piece that carries the `sorry`.
* **`BraidSchedE.step_any` — any menu item preserves the class.** Universally quantified over
  the item: an ARBITRARY `BraidConforming` at an arbitrary certified plane, from an arbitrary
  state of the class, executes as one blocky run and lands back in the class. Fully proven.
* **`BraidSchedE.complete` — the driver.** The measure induction over the two above, with no
  hole of its own.

`BraidSchedE.any_menu_safe` is the headline these three are for: from a state of the class,
for ANY menu item, the successor is in the class AND the schematic is still completable from
it. -/

/-- **The menu is non-empty at the three-plane schedule.** The mirror of
`BraidSched.progress` (`Braid.lean:15266`) with its two admitted altitudes (`LegacyParked`)
widened to the band `ParkedE` and the schedule widened to `BraidSchedE`. Scaffold-freeness is
a premise, which is what collapses the source theorem's pillar-tier disjunct
(`PillarConforming`, guarded by `σ.scaf.Nonempty`) and discharges both of its side inputs
(`CornerServedAt` via `cornerServedAt_of_scaf_empty`, and the pillar-world residue `hbase`
vacuously) — exactly the dispatch `BraidSched.complete_flat` performs at its own call site.

The item is produced at the certified plane `b.y + 1`, the source theorem's plane, not at the
schedule's own `certY`: `BraidMenu` (`Braid.lean:4957`) quantifies the certified plane
existentially, so this is a menu item on the nose, and the delivery obligations
(`guard`/`cont`/`wake`/`unseals`/`esc`) are the ones actually established at a landing rather
than the strictly stronger family at a ratcheted plane. Universality over the plane lives in
`step_any`, which consumes an item at ANY `certY`.

This theorem is ADMITTED. What is missing relative to `BraidSched.progress` is exactly the
parking widening: `LegacyParked` dispatches on the feet being at the anchor or one below it
carrying a `PillarFollowUp`, and `ParkedE` admits the whole band beneath the anchor, for which
the source theorem's two-arm case split has no third arm. It is an EXISTENTIAL, so no
consumer may read anything off the block it names. -/
theorem BraidSchedE.progress {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ owed)
    (hparked : ParkedE atop σ)
    (hne : remaining ≠ []) :
    ∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ T b := by
  sorry

/-- **Any menu item preserves the class.** The item is universally quantified: an arbitrary
`BraidConforming` at an arbitrary certified plane `certY`, judged at the arbitrary state `σ`
of an arbitrary `BraidSchedE`. Nothing here picks a block, a slice, or a plane.

`BraidSched.step` (`Braid.lean:4991`) already does all the structural work — it is already
polymorphic in the item's plane (its own schedule reads `certY₀`, the item reads `certY`, and
the two are unrelated), so it supplies the `base` field verbatim, together with the run, its
blockiness and the landing `σ' = ⟨insert b σ.built, σ.scaf, b.up⟩`. The three-plane fields are
what is left, and at the landing they are free:

* the escape plane is instantiated at `min (b.y + 2) certY` — Java's own cap, the shape
  `Thread.lean` threads (`escY := min … certY`, `Thread.lean:790, 817`);
* `feetLe` is `b.y + 1 ≤ min (b.y + 2) certY`, i.e. the item's own `certLe`;
* `escLe` is `min_le_right`;
* `escapeE` is the ITEM's own `esc` field (`Braid.lean:4930`) — a `ResidentCert` at cover
  `b.y + 2`, at the post-placement state, with populations already at `certY` — lowered onto
  the cap by `ResidentCert.lower_cover`.

So the escape plane the successor carries is not a fresh promise: it is the coverage the menu
already demanded of the item, retained instead of collapsed onto the perch. -/
theorem BraidSchedE.step_any {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ owed)
    (hc : BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b) :
    ∃ (es : List Event) (σ' : State) (owed' : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = σ.scaf ∧ σ'.feet = b.up ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        (min (b.y + 2) certY) certY σ' owed' := by
  obtain ⟨es, σ', owed', hrun, hbl, hbuilt', hscaf', hfeet', hbase'⟩ :=
    BraidSched.step habove hext hgood hconnS hdisj hrkL hW.base hc
  have hσ' : σ' = (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
    State.ext hbuilt' hscaf' hfeet'
  refine ⟨es, σ', owed', hrun, hbl, hbuilt', hscaf', hfeet',
    ⟨hbase', ?_, min_le_right _ _, ?_⟩⟩
  · rw [hfeet']
    simp only [Pos.up_y]
    exact le_min (by omega) hc.certLe
  · rw [hσ']
    exact hc.esc.lower_cover (min_le_left _ _)

/-- **Completion for the scaffold-free driver over the three-plane schedule.** This is
`BraidSched.complete_flat` generalized in two directions at once: the schedule is `BraidSchedE`,
carrying the escape plane `escY` between the perch and the delivery plane
(`σ.feet.y ≤ escY ≤ certY`, with `atop ≤ certY` from the base class) instead of the collapsed
`escY = certY = atop`; and the parking dispatch is the band `ParkedE` — the perch anywhere at or
below the anchor — instead of `LegacyParked`'s two admitted altitudes. The geometric hypotheses,
the measure, the scaffold-freeness premise and the conclusion are unchanged.

The proof is `BraidSched.complete_flat`'s skeleton verbatim over the two pieces above: the
measure induction, `progress` to name a next block, `step_any` to execute it, and the same
`(schematic \ σ.built).card` erase argument to feed the inductive hypothesis. It has NO hole
of its own — every gap is `progress`'s, and `progress` is an existential, so the class
preservation this driver iterates is `step_any`'s universal one.

`complete_flat_of_complete` below discharges non-vacuity: it exhibits the existing proven
driver `BraidSched.complete_flat` as this statement's diagonal instance
(`escY = certY = atop`, `ParkedE` from `LegacyParked`), so what is generalized is a statement
about a strictly larger class of schedules, not an empty or malformed one. -/
theorem BraidSchedE.complete {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (W : Finset Pos) (atop escY certY : ℤ)
      (σ : State) (owed : Finset Pos → Finset Pos),
      (schematic \ σ.built).card ≤ n → σ.scaf = ∅ →
      BraidSchedE Ext schematic slices remaining W atop escY certY σ owed →
      ParkedE atop σ →
      ∃ es σ', WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = schematic ∧ blocky es := by
  intro n
  induction n with
  | zero =>
    intro remaining W atop escY certY σ owed hlen hscaf hW hparked
    have hall : schematic ⊆ σ.built := by
      intro q hq
      by_contra hqb
      have h1 := Finset.card_pos.mpr ⟨q, Finset.mem_sdiff.mpr ⟨hq, hqb⟩⟩
      omega
    exact ⟨[], σ, .nil hW.base.inv,
      Finset.Subset.antisymm hW.base.builtSub hall, blocky_nil⟩
  | succ n ih =>
    intro remaining W atop escY certY σ owed hlen hscaf hW hparked
    by_cases hne : remaining = []
    · subst hne
      have hall : schematic ⊆ σ.built := by
        intro q hq
        by_contra hqb
        obtain ⟨U, hU, -⟩ := hW.base.cover q hq hqb
        cases hU
      exact ⟨[], σ, .nil hW.base.inv,
        Finset.Subset.antisymm hW.base.builtSub hall, blocky_nil⟩
    · obtain ⟨T, b, remaining', hc⟩ :=
        BraidSchedE.progress habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hparked hne
      obtain ⟨es₁, σ₁, owed₁, hrun₁, hbl₁, hbuilt₁, hscaf₁, hfeet₁, hW₁⟩ :=
        BraidSchedE.step_any habove hext hgood hconnS hdisj hrkL hW hc
      have hbs : b ∈ schematic := (hgood T (hW.base.rsub T hc.mem)).sub b hc.block
      have hlen₁ : (schematic \ σ₁.built).card ≤ n := by
        have hmem : b ∈ schematic \ σ.built := Finset.mem_sdiff.mpr ⟨hbs, hc.unbuilt⟩
        have hsd : schematic \ σ₁.built = (schematic \ σ.built).erase b := by
          rw [hbuilt₁]
          ext x
          simp only [Finset.mem_sdiff, Finset.mem_erase, Finset.mem_insert, not_or]
          tauto
        rw [hsd, Finset.card_erase_of_mem hmem]
        have := Finset.card_pos.mpr ⟨b, hmem⟩
        omega
      have hparked₁ : ParkedE (b.y + 1) σ₁ := by
        have hf : σ₁.feet.y = b.y + 1 := by rw [hfeet₁]; simp only [Pos.up_y]
        change σ₁.feet.y ≤ b.y + 1
        omega
      obtain ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩ :=
        ih remaining' (windowStep W b) (b.y + 1) (min (b.y + 2) (b.y + 1)) (b.y + 1) σ₁ owed₁
          hlen₁ (by rw [hscaf₁, hscaf]) hW₁ hparked₁
      exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, blocky_append hbl₁ hbl₂⟩

/-- **The existing driver, re-derived.** `BraidSched.complete_flat`'s exact statement — same
hypotheses, same conclusion — as a corollary of `BraidSchedE.complete` at `escY = certY = atop`.

The only work is `of_flat`'s band. `LegacyParked` is a disjunction: its left arm parks the feet
at the anchor (`σ.feet.y = atop`), its right arm one below it (`σ.feet.y + 1 = atop`, the pillar
follow-up), and both land inside `σ.feet.y ≤ atop ≤ σ.feet.y + 1`. The lower half is also the
whole of `ParkedE`, so the widened parking premise is discharged from the same rcases. -/
theorem complete_flat_of_complete {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (W : Finset Pos) (atop : ℤ) (σ : State)
      (owed : Finset Pos → Finset Pos),
      (schematic \ σ.built).card ≤ n → σ.scaf = ∅ →
      BraidSched Ext schematic slices remaining W atop atop σ owed →
      LegacyParked Ext schematic slices remaining W atop σ →
      ∃ es σ', WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = schematic ∧ blocky es := by
  intro n remaining W atop σ owed hlen hscaf hW hparked
  have hband : σ.feet.y ≤ atop ∧ atop ≤ σ.feet.y + 1 := by
    rcases hparked with hft | ⟨hlow, -⟩ <;> omega
  exact BraidSchedE.complete habove hext hgood hconnS hdisj hrkP hrkL
    n remaining W atop atop atop σ owed hlen hscaf
    (BraidSchedE.of_flat hW hband.1 hband.2) hband.1

/-- **THE HEADLINE. Anything on the menu is safe.**

From any state of the three-plane class, for ANY menu item — any pending slice `T`, any block
`b` of it, any certified plane `certY`, any post-list `remaining'` conforming to
`BraidConforming` — there is a legal, blocky, scaffold-neutral run that places exactly that
block, lands the player atop it, and leaves the state
*(a)* back inside the class, at the stepped window, the new anchor `b.y + 1`, the escape plane
retained at Java's cap `min (b.y + 2) certY`, and the delivery plane `certY`; parked
(`ParkedE`); and still scaffold-free; and
*(b)* still able to finish the schematic — a further legal blocky run from the successor state
whose built set is the whole schematic, and, appended, one such run from `σ` itself.

The item is a universally quantified hypothesis. Nothing in this statement or its proof names
a block: the choice belongs to the black-box strategy, and every conclusion holds for whatever
it chooses. That is the sentence "you can do anything from the menu and maintain all
invariants" — `step_any` is the invariant half, `complete` the completability half.

Menu non-emptiness is the SEPARATE claim `BraidSchedE.progress`, and it is the only admitted
one. Its convenient witness is confined to the existential it lives in; it can never be read
back out as "the block that was placed", because this theorem takes the item as an input. -/
theorem BraidSchedE.any_menu_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ owed)
    (hc : BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b) :
    ∃ (es : List Event) (σ' : State) (owed' : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        (min (b.y + 2) certY) certY σ' owed' ∧
      ParkedE (b.y + 1) σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic ∧ blocky es') ∧
      (∃ (esAll : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic ∧ blocky esAll) := by
  obtain ⟨es, σ', owed', hrun, hbl, hbuilt', hscaf', hfeet', hW'⟩ :=
    BraidSchedE.step_any habove hext hgood hconnS hdisj hrkL hW hc
  have hscafE : σ'.scaf = ∅ := by rw [hscaf', hscaf]
  have hparked' : ParkedE (b.y + 1) σ' := by
    have hf : σ'.feet.y = b.y + 1 := by rw [hfeet']; simp only [Pos.up_y]
    change σ'.feet.y ≤ b.y + 1
    omega
  obtain ⟨es', σ'', hrun', hfin', hbl'⟩ :=
    BraidSchedE.complete habove hext hgood hconnS hdisj hrkP hrkL
      (schematic \ σ'.built).card remaining' (windowStep W b) (b.y + 1)
      (min (b.y + 2) certY) certY σ' owed' (le_refl _) hscafE hW' hparked'
  exact ⟨es, σ', owed', hrun, hbl, hbuilt', hscafE, hfeet', hW', hparked',
    ⟨es', σ'', hrun', hfin', hbl'⟩,
    ⟨es ++ es', σ'', hrun.append hrun', hfin', blocky_append hbl hbl'⟩⟩

end Builder
