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

/-- **Completion for the scaffold-free driver over the three-plane schedule.** This is
`BraidSched.complete_flat` generalized in two directions at once: the schedule is `BraidSchedE`,
carrying the escape plane `escY` between the perch and the delivery plane
(`σ.feet.y ≤ escY ≤ certY`, with `atop ≤ certY` from the base class) instead of the collapsed
`escY = certY = atop`; and the parking dispatch is the band `ParkedE` — the perch anywhere at or
below the anchor — instead of `LegacyParked`'s two admitted altitudes. The geometric hypotheses,
the measure, the scaffold-freeness premise and the conclusion are unchanged.

This theorem is ADMITTED. `complete_flat_of_complete` below discharges non-vacuity: it exhibits
the existing proven driver `BraidSched.complete_flat` as this statement's diagonal instance
(`escY = certY = atop`, `ParkedE` from `LegacyParked`), so what is admitted is a statement about
a strictly larger class of schedules, not an empty or malformed one. -/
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
  sorry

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

end Builder
