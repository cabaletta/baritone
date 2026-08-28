import Composition

/-!
# Trace soundness: a passing trace followed the proven strategy

`Conformance.lean` is the executable validator: it replays a planner trace block by
block — the state is the set of placed cells, everything re-derived from the built
world, nothing taken on the planner's word — and answers `pass` or `fail`. The three
theorems below say what a `pass` verdict *means*. Acceptance
(`Conformance.replay t = .pass x k n`) is the only hypothesis about the trace; the
checker-side floor test is reflected to `BottomSupported` rather than repeated as a premise.

* `accepted_trace_builds_the_schematic` — an accepted trace is a legal, walk-justified,
  validator-strength block-by-block run (`ValidatorRun`, `Rules.lean`) from the trace's
  own start that builds EXACTLY the schematic.
* `accepted_trace_on_the_menu` — every schematic placement of an accepted trace is a
  `StrategyStep`, judged at the state the run visits at the placement's own opening
  instant. Its `StrategyItem` is the same guarded ordinary-or-retained predicate that
  `GuaranteedProgress.lean` proves safe, and its landing carries the successor schedule.
* `accepted_trace_never_stuck` — from the perch of every placement of an accepted
  trace, the rest of the schematic is still completable by a legal run of the
  proven strategy: an accepted planner never paints itself into a corner.

How the trace is read: `parseTrace` normalizes the vertical frame (the terrain plate's
top row lands on the model's ground row), and `Conformance.ingestOk` — run before
anything else — decides the input contract; both are part of `replay` itself, so the
theorems' single acceptance hypothesis includes them. The statements name the trace in
the checker's own vocabulary (`stepRun`/`obody` is the checker's order pass, `mrun` the
model state it visits, `oSh`/`oShift` the frame shift, which acceptance forces to zero);
each theorem is stated in full here and proved by a one-line application of its
original in `proof/Reflect.lean`/`proof/Composition.lean`, so the kernel checks that every
statement printed on this page follows from the one proved there. `AxiomCheck.lean`
audits exactly these declarations.

What is deliberately NOT claimed: the converse (that the validator accepts every
menu-conforming trace) is unproven, and no theorem is about `Planner.java` itself —
the bridge to Java is running this validator on Java's traces, where the emitted
movement data is itself movement-verified by the replay.
-/

namespace Reflect

open Builder
open Conformance (C3)

/-- **An accepted trace is a valid plan.** For a trace the checker accepts, there is a
legal, walk-justified run from the empty world at the trace's own start whose
final built set is EXACTLY the schematic, visiting the very states the checker's
movement pass replays (`MReplay`). Its events are the exact image of the trace arms and
obey Java's atomic scaffold-burst discipline. -/
theorem accepted_trace_builds_the_schematic {t : Conformance.Trace} {x : Bool}
    {k n : Nat} (h : Conformance.replay t = .pass x k n) :
    ∃ (es : List Event) (σ : State),
      ValidatorRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        (SchemOf t.blocks) (Inv (SchemOf t.blocks)) ⟨∅, ∅, toPos t.start⟩ es σ ∧
      Inv (SchemOf t.blocks) σ ∧
      MReplay σ (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t)
          (Conformance.fillableOf t))
        t.steps.toList (minit t)) ∧
      σ.built = SchemOf t.blocks ∧ σ.scaf = ∅ ∧ BurstShape es ∧
      ReplayEvents t.steps.toList es :=
  replay_physics_exact_of_pass h

/-- **Every placement of an accepted trace has the raw structural item.** For every schematic
placement of a trace the checker accepts, the act's span is located (`preO` is the
opening instant — the placement's own instant, or its burst's opening when the placement
is mid-burst; nothing between opening and closing places another schematic block), the
opening and closing checker states are scaffold-free, and the placement is a `BlockItem`
— the ordinary or retained-altitude arm of the proven menu — judged at the model state
the run visits at the opening, at the checker's own rendered pending list, window,
anchor, and certified delivery plane. The exact held guard row and its `ORender`
landing correspondence remain in the statement; `OBraidWrite` pins which arm was taken to the
checker's own window/anchor write at the act's close. The safety theorems consume both
arms in exactly this rendered shape: `Builder.any_menu_choice_safe` takes the ordinary
arm at any window and plane, and `Builder.any_retained_choice_safe` takes the retained
arm at any window/anchor pair — the rendered pair included. The frame shift is pinned to
zero in-statement, so the `SchemOf (t.blocks.map (oSh t))` this theorem speaks of is
`SchemOf t.blocks` — the same schematic as the other two theorems. -/
theorem accepted_trace_structural_item {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    oShift t = 0 ∧
    ∀ (pre : List Conformance.TStep) (p pes : C3) (f pey : Int) (cert : Conformance.Cert)
      (post : List Conformance.TStep),
      t.steps.toList = pre ++ .place p f pes pey cert :: post →
      ∃ (preO mid₀ mid₁ post' : List Conformance.TStep) (i : ℕ) (rO rP rP' rC : OSt),
        preO ++ mid₀ = pre ∧
        t.steps.toList = preO ++ (mid₀ ++ .place p f pes pey cert :: mid₁) ++ post' ∧
        (∀ s ∈ mid₀ ++ mid₁, ∀ p' f' pes' pey' cert',
          s ≠ Conformance.TStep.place p' f' pes' pey' cert') ∧
        stepRun (obody t) preO (oinit t) = rO ∧
        stepRun (obody t) (preO ++ mid₀) (oinit t) = rP ∧
        stepRun (obody t) (preO ++ mid₀ ++ [Conformance.TStep.place p f pes pey cert])
          (oinit t) = rP' ∧
        stepRun (obody t) (preO ++ mid₀ ++ .place p f pes pey cert :: mid₁) (oinit t) = rC ∧
        (oScaf rO).isEmpty = true ∧ (oScaf rC).isEmpty = true ∧
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf = ∅ ∧
        (oW t).sliceOf.get? (oSh t p) = some i ∧
        oHeld rC = some (Conformance.MC3 (oSh t p) 0 1 0, oSh t pes,
          pey - oShift t, some i, p.str) ∧
        ORender t rC
          (⟨insert (toPos (oSh t p))
              (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
            ∅, (toPos (oSh t p)).up⟩ : State) ∧
        BlockItem (extOf (SchemOf (t.blocks.map (oSh t))))
          (SchemOf (t.blocks.map (oSh t))) (theSlices (SchemOf (t.blocks.map (oSh t))))
          ((oPending rO).map (TofOf (oW t))) ((oPending rP').map (TofOf (oW t)))
          (WinOf (oWindow rO))
          (oAnchor rC) (Conformance.deliveryPlane (oAnchor rC) (f - oShift t))
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) (TofOf (oW t) i) (toPos (oSh t p)) ∧
        OBraidWrite t (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) p i rO rC :=
  ⟨oShift_zero_of_pass h, replay_menu_folded_of_pass h⟩

/-- **Every accepted Java placement is literally a step of the proved strategy.** The
opening state is the one the act visits (or the scaffold-free opening of its burst), the
chosen block is a `StrategyItem` of the ordinary or retained router tier, its checker-
verified landing guard is part of that same item, and the landing re-establishes the
parked schedule.  Unlike the lower-level structural theorem above, this is the exact
guarded two-tier predicate used by `Builder.any_strategy_choice_safe`. -/
theorem accepted_trace_on_the_menu {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    ∀ (pre : List Conformance.TStep) (p pes : C3) (f pey : Int) (cert : Conformance.Cert)
      (post : List Conformance.TStep),
      t.steps.toList = pre ++ .place p f pes pey cert :: post →
      ∃ (preO mid₀ : List Conformance.TStep),
        preO ++ mid₀ = pre ∧
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf = ∅ ∧
        StrategyStep (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
          (theSlices (SchemOf t.blocks))
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) (toPos p) :=
  replay_braid_thread_of_pass h

/-- **An accepted planner is never stuck.** From the perch of every schematic placement
of an accepted trace — the block placed, nothing standing, the player atop it — the rest
of the schematic is still completable by a legal, walk-justified run of the
proven strategy. Acceptance supplies the same solve-time `BottomSupported` contract
that `GuaranteedProgress.strategy_completes_any_schematic` carries. -/
theorem accepted_trace_never_stuck {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    ∀ (pre : List Conformance.TStep) (p pes : C3) (f pey : Int) (cert : Conformance.Cert)
      (post : List Conformance.TStep),
      t.steps.toList = pre ++ .place p f pes pey cert :: post →
      ∃ preO mid₀ : List Conformance.TStep, preO ++ mid₀ = pre ∧
        ∃ es σ', ValidatorRun (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
            (Inv (SchemOf t.blocks))
            (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
              (toPos p).up⟩ : State) es σ' ∧
          σ'.built = SchemOf t.blocks :=
  replay_never_stuck_of_pass h

end Reflect
