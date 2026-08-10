import Reflect
import TwoPlane

/-!
# The thread: an accepted trace is a run of a strategy proven to succeed

`Reflect.lean` ends with rows of the form "acceptance ⇒ this act is a menu item at the state
the run visits". `Braid.lean`/`TwoPlane.lean` end with "from a schedule state, the black-box
strategy finishes". Neither leg is the project's claim; the claim is their COMPOSITION, and
this file is the composition's skeleton.

`replay_braid_thread_of_pass` says: at every schematic placement of an accepted trace there
is a scaffold-free state carrying a full three-plane braid schedule `BraidSchedE` together
with the parking band `ParkedE`. `replay_never_stuck_of_pass` spends it against
`BraidSchedE.complete`: from that very state the schematic is still completable by a legal,
blocky walk-run. That is the "Java never paints itself into a corner" statement, and it needs
no sorry of its own — every hole is in the thread.

**This file is deliberately a SKELETON.** Its remaining gaps are `sorry`s, each with a
`-- SORRY-LEDGER:` line naming the missing fact and the reason it is missing.

## THE FRAME: PERCHES, not opening states

The schedule is stated at the act's **PERCH** — the state
`⟨insert b σ.built, ∅, b.up⟩` in which the act's block `b` is placed, nothing is
scaffolded, and the player stands on top of it. That state is
`BraidSched.step`'s own output state (`Braid.lean:5004-5005`: `σ'.built = insert b σ.built`,
`σ'.scaf = σ.scaf`, `σ'.feet = b.up`), it is the state `replay_burst_atom_of_pass` proves
the run visits at the close of every act (`Reflect.lean:21464-21469`), and it is Java's own
scheduler state — Java runs its escape ratchet and its `descentThreat` check only at
`burstClaim == null` instants (`Planner.java:496-517`, loop top `:264-278`). Stating the
thread anywhere else is what made the previous round expensive.

Everything that mentions the FEET is free at a perch, and nothing else is:

* `BraidSched.escape` — `ResidentCert … (σ.feet.y + 1) σ certY` — IS the menu item's own
  `esc` field. `BraidConforming.esc` (`Braid.lean:4930`) is a `ResidentCert` at
  `⟨insert b σ.built, σ.scaf, b.up⟩` with cover `b.y + 2`, and at the perch
  `σ.feet.y + 1 = b.y + 2` on the nose. So `esc-corridor` and `mint-discharge` — two of the
  previous round's nineteen holes — do not exist in this frame: the item carries the
  corridor (the `.place` arm's own closing ambient assert, `Conformance.lean:1514`, runs on
  the POST-placement player) and carries the M1/M2 populations already discharged.
* `feetOK` is the perch's own stance: the footing is the just-placed block, and the two air
  cells are the checker's `canStand solid player` at `:1512`, read through the render.
* the parking band `ParkedE atop σ` — `σ.feet.y ≤ atop` — is `rfl` in the BRAID arm (the
  anchor re-bases to the landing) and `braidLe` at the held slice in the RETAINED arm. It is
  the widening `TwoPlane.lean` took to cover the retained tier: `LegacyParked` is FALSE
  there, and on 10.32% of the corpus.
* `certLe` is the item's own `certLe`.

## The escape plane `escY`, and where it comes from

The plane is act `k + 1`'s emitted stance, NOT act `k`'s own emitted `pey`, and that is a
frame correction rather than a proof trick. Java ratchets `escapeY` only at
`burstClaim == null` loop tops (`Planner.java:496-517`, `:264-278`) — that is, at a PERCH —
so the guarantee held at perch `k` is the one act `k + 1` carries; act `k`'s own `pey` is
perch `k − 1`'s. The checker then judges act `k + 1`'s guarantee against exactly perch `k`'s
world: at a scaffold-free instant `vSolid`/`vSealing`/`vPlayer` are the live sets and the live
player (`Conformance.lean:1518-1520`), `.walk` writes neither set (`:1511-1516`), and the last
write was act `k`'s own placement. So `replay_perch_exit_of_next` builds the raised exit with
no transport lemma at all: `replay_walk_climb_of_pass` chains the intervening walks into one
`Climb` AT the perch, `checkEscape`'s own `walkConnected` extends it to the emitted stance in
that same world, and `flatEscapes` gives the corridor there outright.

`escY := min (max (σ.feet.y) pes'.y) certY` when that route is open, and
`min (σ.feet.y + 1) certY` — the perch's own cover, which `base.escape` already carries — when
it is not. The `min` with `certY` is what makes `escLe` free: the class demands
`escY ≤ certY`, so capping there is the canonical instantiation and costs nothing, since
`escY` occurs only in the exit-cover conjunct while the population arms read `certY`. This
replaces the previous round's attempt to pair act `k`'s `pey` with act `k`'s `certY`, which no
checker arm tests (`checkEscape`'s `ey ≤ feet` relates each act's OWN pair).

The route's four preconditions are all decidable and are taken by `by_cases`, so the theorem
needs no sorry: only `.walk` steps between the two acts (a `.ret` severs the chain by
construction — `Conformance.lean:1586` rejects a return that is still connected, and no
`Climb` spans it), the act's own instant scaffold-free, the next act's instant scaffold-free,
and the next act's plane FLAT (`pey' = pes'.y`) rather than the jump-bonus row, which is the
one row where `checkEscape`'s flood and its `walkConnected` speak about different cells.
Measured over both corpora (91,004 OLD / 91,010 REGEN traces, 3,873,438 / 3,873,797 placement
acts; probe at `/var/tmp/thread-esc-2026-08-09/`): the four hold together on 3,381,471 /
3,381,705 acts (87.30% either way) — the misses are 212,879 / 212,950 mid-burst acts, 216,715
/ 216,766 with a non-walk step between (43,981 / 43,986 of them a `.ret`), 62,361 / 62,363
last-placements and 12 / 13 jump-bonus rows — and on 4,911 / 5,246 of them the raise strictly
BITES, i.e. yields a certified plane above the perch's own `σ.feet.y + 1` cover that
`BraidSched` alone cannot state. That count is this file's non-vacuity witness for
`BraidSchedE`: on those acts the three-plane schedule carries something the two-plane one
does not.

## The ledger half

The thirteen ledger/window/gate fields do not mention the feet, are `BraidSched.step`'s
output verbatim, and are invariant under a pure feet move — so no per-act `_of_pass` row can
ever export them. They are split off as `BraidLedger`, and `replay_braid_ledger_of_pass` is
now a THEOREM: it is exactly one application of `BraidSched.step` (`Braid.lean:4991`) or
`BraidSched.stepBlockRetained` (`:7487`), whose outputs ARE the thirteen fields at the
perch. Everything else in `BraidSched` is assembled from the item and the render by
`braidSched_at_perch`, also with no sorry.

That step is asked for ONE tracked pair per act — the one the checker's router
`Data.braidOk` selects — and its arm hypothesis is the router's own model-side rendering
(`BraidConforming.braid` on the left, `RetainedBlockConforming.heldAbove` on the right, exact
negations of each other), supplied by the item at the consumption site. Offering the two
pairs as a free disjunction instead is FALSE on the corpus, in both directions; the numbers
and the two witness traces are recorded at the lemma.

## THE FRAME TRAP, and where the remaining hole sits

`BraidSched.step` consumes the schedule and the item AT THE SAME STATE. The schedule act
`k − 1` leaves is at act `k − 1`'s PERCH; the item `replay_menu_folded_of_pass` hands out
for act `k` is judged at act `k`'s OPENING stance; the player walked (or teleported)
between them. Exactly one of the two transports exists, and this is not a matter of cost:

* the schedule cannot move forward to the opening stance, because `BraidSched.escape` is a
  `ResidentCert` covering `σ.feet.y + 1` and that is FALSE at a general opening stance —
  avoiding it is the whole reason this file works at perches;
* the item CAN move back to the perch. `braidConforming_feet` /
  `retainedBlockConforming_feet` transport every field of both item classes across a change
  of stance; all but one are definitional (`ShapeFits` is the one predicate that needs a
  spelled-out congruence, since it is a structure rather than a definition), and `route` is
  the only field a change of stance genuinely invalidates.

So the induction's carried datum is a schedule TOGETHER WITH a stance, and that pairing —
not the ledger — is what `opening_sched_of_pass` states and what remains open.

## THE SORRY LEDGER: one entry

* `opening-schedule` (`opening_sched_of_pass`) — **LARGE.** At the state each act opens
  from there is a `BraidSched` carrying the checker's own opening ledger, at some stance of
  that world from which the act's block is routable. Three pieces are inside: the SEED
  (`BraidSched.init`, `Braid.lean:15749`, matched to `oinit t`), the CARRY from the previous
  act's perch (the bookkeeping agreement — `oPending`/`oWindow`/`oAnchor` do not move over a
  place-free interval, and `WinOf` commutes with `windowStep`), and the ROUTE from that
  perch to this act's block (the one field the item transport does not carry, and the one
  place a `.ret` bites).

The pillar-gate population needs no entry of its own. The checker judges the live-locked
population in ALL THREE delivery families, so the item's `owed` parameter is `fun _ => ∅`
at every instantiation and `BraidSched.owedLive` is satisfied vacuously — no claim about
what a span leaves standing is required anywhere on this path.

The previous round's single `braid-induction` entry is discharged in the sense that matters:
the thirteen fields are no longer named anywhere as an obligation. What is left is the
schedule-and-stance carry that produces them.

`raised-cover residue` is closed HERE, by the threading route described above: the exit is
act `k + 1`'s emitted stance read at perch `k`'s own world, so it is a fact about the trace
after all, and `replay_perch_exit_of_next` proves it outright. What the previous round read
as a frame mismatch was one: it was pairing perch `k` with perch `k − 1`'s guarantee.

`LegacyParked-retained` is closed on the STRATEGY side: on the retained-altitude block tier
the perch sits strictly below the anchor (proved in the file, `hlow`), so the legacy
two-plane dispatch is FALSE there — 18,776 of 182,014 corpus traces.
`BraidSchedE.complete`'s premise was widened to the band `ParkedE` (`TwoPlane.lean`), which
is exactly the disjunction of `LegacyParked` with what the retained tier proves, and both
arms of the thread now discharge it outright.

## `BottomSupported` is now a premise of the thread

`BraidSched.step` and `BraidSched.init` both need `GoodSlice` of every slice, which
`theSlices_good_of_bottom` (`Progress.lean:6651`) derives from `BottomSupported` and nothing
weaker — acceptance does not supply it. So `replay_braid_thread_of_pass` carries it now,
alongside `replay_never_stuck_of_pass`, which already did. Downstream this costs nothing:
the payoff theorem's statement is unchanged.

Eight of the previous round's nineteen died outright rather than being folded into the
induction: `esc-corridor` and `mint-discharge` (the item's `esc` field IS `BraidSched.escape`
at a perch), `feetLe` and `escLe` (both free once `escY` is capped at `certY` by a `min`),
`certLe` (the item's own field), the `feetOK`/stance obligation, and parking on the braid arm
(`le_refl`) and on the retained arm (`braidLe` at the held slice).
-/

namespace Reflect

open Builder
open Conformance (C3 Shp Wld Data Col)

/-- The `| _ =>` catch-all a `if let some e := … then …` transcribes to binds the whole
scrutinee rather than the `none` constructor (`Reflect.lean:7590`), so `split` hands its
surviving branch the refutation form. This is the adapter back. -/
theorem option_eq_none_of_ne_some {α : Type} {o : Option α} (h : ∀ a, o = some a → False) :
    o = none := by
  cases o with
  | none => rfl
  | some a => exact (h a rfl).elim

/-! ## The walk chain: one world, one `Climb`

`.walk` writes neither `solid` nor `sealing` (`Conformance.lean:1511-1516`), so a block of
walk steps between two instants of a trace is a chain of `walkConnected` tests taken against
ONE set — the set of the instant the block starts at. `walkConnected_sound` turns each link
into a `Climb` move there, and `Climb.trans` closes the chain. This is the whole transport
the threading route needs: no monotonicity lemma, because nothing moves. -/

/-- `Climb` reads the state only through `solid`, so it transports along any state with the
same solid cells — in particular across a pure feet move, which is what a `.walk` is. -/
theorem climb_solid_congr {σ σ' : State} (hs : ∀ q : Pos, σ'.solid q ↔ σ.solid q)
    {p q : Pos} (h : Climb σ p q) : Climb σ' p q := by
  induction h with
  | refl => exact .refl
  | step _ hadj hy hstand hcell hhead hdesc hasc ih =>
    exact .step ih hadj hy ((hs _).mpr hstand) (fun hc => hcell ((hs _).mp hc))
      (fun hc => hhead ((hs _).mp hc)) (fun he hc => hdesc he ((hs _).mp hc))
      (fun he hc => hasc he ((hs _).mp hc))

/-- The `.walk` arm's three facts, read off an accepted arm: the connectivity test that
let it yield, the player it advances to, and the world it leaves alone. -/
theorem mbody_walk_yield {minX maxX minZ maxZ : Int} {c : C3} {r r' : MSt}
    (h : mbody minX maxX minZ maxZ (.walk c) r = .yield r') :
    Conformance.walkConnected (mSolid r) (mPlayer r) c = true ∧
      mPlayer r' = c ∧ mSolid r' = mSolid r := by
  simp only [mbody] at h
  (repeat' split at h) <;>
    first
      | (injection h with h; subst h;
         exact ⟨by simpa using (by assumption :
           ¬ ((!Conformance.walkConnected (mSolid r) (mPlayer r) c) = true)), rfl, rfl⟩)
      | simp at h

/-- **The walk chain.** A run of `.walk` steps inside an accepted trace carries the player
from the feet of the instant it opens at to the feet of the instant it closes at by a
`Climb` IN THE OPENING WORLD. Every link is the arm's own `walkConnected` against the
opening `solid` (walks do not write it) and every stance is the arm's own `canStand`, so
`walkConnected_sound` applies link by link and `Climb.trans` closes it. -/
theorem replay_walk_climb_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    ∀ (mid pre post : List Conformance.TStep),
      t.steps.toList = pre ++ mid ++ post →
      (∀ s ∈ mid, ∃ c, s = Conformance.TStep.walk c) →
      Climb (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre)
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).feet
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) (pre ++ mid)).feet := by
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  obtain ⟨hmr, hms⟩ := mreplay_of_ingest (ingestOk_of_pass h)
  have hpos : ∀ q ∈ t.blocks, 0 ≤ q.y := hpos_of_pass h
  obtain ⟨hmove, -⟩ := orderReplay_pass hterr h
  intro mid
  induction mid with
  | nil =>
    intro pre post _ _
    rw [List.append_nil]
    exact .refl
  | cons a mid' ih =>
    intro pre post hsplit hall
    obtain ⟨c, rfl⟩ := hall a List.mem_cons_self
    have hts : t.steps.toList = pre ++ (Conformance.TStep.walk c :: (mid' ++ post)) := by
      rw [hsplit]; simp
    have hjren := replay_render hterr hpos (inv_of_empty_start rfl rfl) rfl hmr hms h pre
      (Conformance.TStep.walk c :: (mid' ++ post)) hts
    have hmacc : mtail (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        (pre ++ (Conformance.TStep.walk c :: (mid' ++ post))) (minit t)) = none := by
      rw [← hts, ← movementReplay_eq]
      exact hmove
    obtain ⟨b', hm⟩ := mbody_yield_of_acc (t := t)
      (mtail_suffix pre (Conformance.TStep.walk c :: (mid' ++ post)) (minit t) hmacc)
    obtain ⟨hconn, -, -⟩ := mbody_walk_yield hm
    have hstep : Climb (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre)
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).feet (toPos c) := by
      rw [hjren.1.hfeet]
      exact walkConnected_sound hjren.1.hsolid hjren.2.1 hconn
    have hnext : mrun (⟨∅, ∅, toPos t.start⟩ : State)
        (pre ++ [Conformance.TStep.walk c])
        = (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).built,
            (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).scaf, toPos c⟩ : State) := by
      rw [mrun_append]; rfl
    have hrest := ih (pre ++ [Conformance.TStep.walk c]) post
      (by rw [hts]; simp) (fun s hs => hall s (List.mem_cons_of_mem _ hs))
    rw [show (pre ++ [Conformance.TStep.walk c]) ++ mid'
        = pre ++ Conformance.TStep.walk c :: mid' from by simp] at hrest
    rw [hnext] at hrest
    rw [show ((⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).built,
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).scaf, toPos c⟩ : State)).feet = toPos c
      from rfl] at hrest
    refine hstep.trans (climb_solid_congr ?_ hrest)
    intro _
    exact Iff.rfl

/-- The other four `checkEscape` tests, read out of an accepted call: the stance stands, the
player of that instant climbs to it, the plane is the stance's own row or one above it, and
the corridor at that plane over the stance's column reaches the exterior. -/
theorem checkEscape_parts {solid sealing : Std.HashSet C3} {minX maxX minZ maxZ : Int}
    {player es : C3} {feet ey : Int}
    (h : Conformance.checkEscape solid sealing minX maxX minZ maxZ player feet es ey = none) :
    Conformance.canStand solid es = true ∧
      Conformance.walkConnected solid player es = true ∧
      (ey = es.y ∨ ey = es.y + 1) ∧
      Conformance.flatEscapes sealing minX maxX minZ maxZ ⟨es.x, ey, es.z⟩ = true := by
  simp only [Conformance.checkEscape, Id.run, id_bind_eq, id_pure_eq] at h
  (repeat' split at h) <;>
    first
      | exact ⟨by simpa using (by assumption :
            ¬ ((!Conformance.canStand solid es) = true)),
          by simpa using (by assumption :
            ¬ ((!Conformance.walkConnected solid player es) = true)),
          by
            have hb := (by assumption : ¬ ((ey != es.y && ey != es.y + 1) = true))
            by_cases h1 : ey = es.y
            · exact Or.inl h1
            · by_cases h2 : ey = es.y + 1
              · exact Or.inr h2
              · exact absurd (by simp [h1, h2]) hb,
          by simpa using (by assumption :
            ¬ ((!Conformance.flatEscapes sealing minX maxX minZ maxZ
              ⟨es.x, ey, es.z⟩) = true))⟩
      | simp at h

/-- The escape guarantee an accepted `.place` arm ran, at a SCAFFOLD-FREE instant, where the
arm's `vSolid`/`vSealing`/`vPlayer` (`Conformance.lean:1518-1520`) are the live sets and the
live player. -/
theorem mbody_place_escape {minX maxX minZ maxZ : Int} {b : C3} {f : Int} {es : C3}
    {ey : Int} {cert : Conformance.Cert} {r r' : MSt}
    (hscaf : (mScaf r).isEmpty = true)
    (h : mbody minX maxX minZ maxZ (.place b f es ey cert) r = .yield r') :
    Conformance.checkEscape (mSolid r) (mSealing r) minX maxX minZ maxZ
      (mPlayer r) f es ey = none := by
  simp only [mbody, hscaf, if_true] at h
  (repeat' split at h) <;>
    first
      | exact option_eq_none_of_ne_some (by assumption)
      | simp at h

/-- Walks move the feet and nothing else, so a block of them frames the built and scaffold
sets. -/
theorem mrun_walks_frame : ∀ (l : List Conformance.TStep) (σ : State),
    (∀ s ∈ l, ∃ c, s = Conformance.TStep.walk c) →
    (mrun σ l).built = σ.built ∧ (mrun σ l).scaf = σ.scaf := by
  intro l
  induction l with
  | nil => intro σ _; exact ⟨rfl, rfl⟩
  | cons a tl ih =>
    intro σ hall
    obtain ⟨c, rfl⟩ := hall a List.mem_cons_self
    exact ih _ (fun s hs => hall s (List.mem_cons_of_mem _ hs))

/-- `Escape` reads the state only through `built` (`openCol`, `Definitions.lean:225-226`),
so it too transports across a pure feet move. -/
theorem escape_built_congr {Ext : ℤ × ℤ → Prop} {σ σ' : State} {y : ℤ} {c : ℤ × ℤ}
    (hb : σ'.built = σ.built) (h : Escape Ext σ y c) : Escape Ext σ' y c := by
  induction h with
  | ext hc hopen =>
    exact .ext hc ⟨hopen.1, by rw [hb]; exact hopen.2.1, by rw [hb]; exact hopen.2.2⟩
  | step _ hadj hopen ih =>
    exact ih.step hadj ⟨hopen.1, by rw [hb]; exact hopen.2.1, by rw [hb]; exact hopen.2.2⟩

/-- **The perch's raised exit, taken from the NEXT act's guarantee.** This is the threading
repair the residue's diagnosis called for, as a theorem.

Java ratchets `escapeY` only at `burstClaim == null` loop tops (`Planner.java:496-517`,
`:264-278`) — that is, at a perch — so the guarantee that is true AT perch `k` is the one act
`k + 1` emits, not the one act `k` emitted (which is perch `k - 1`'s). And the checker judges
act `k + 1`'s guarantee against exactly perch `k`'s world: at a scaffold-free instant
`vSolid`/`vSealing` are the live sets (`Conformance.lean:1518-1520`), `.walk` writes neither
(`:1511-1516`), and `.place` last wrote them at act `k` itself. So the exit needs no transport
lemma at all — `replay_walk_climb_of_pass` chains the intervening walks into one `Climb` at
the perch, and `checkEscape`'s own `walkConnected` extends it to the emitted stance in that
same world, while `flatEscapes` gives the corridor there outright.

The hypotheses are exactly the four things the corpus says can fail (all four are decidable,
so a consumer takes them by `by_cases` and falls back to the perch's own cover):
`ws` all walks (a `.ret` between the two acts severs the chain by construction —
`Conformance.lean:1586` rejects a return that is still connected), the act's own span
scaffold-free at its open, the next act's instant scaffold-free, and the emitted plane FLAT
(`pey' = pes'.y`) rather than the jump-bonus row — the one plane at which `checkEscape`'s
flood and its `walkConnected` speak about the same cell. -/
theorem replay_perch_exit_of_next {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    ∀ (pre ws rest : List Conformance.TStep) (p p' pes pes' : C3)
      (f pey f' pey' : Int) (cert cert' : Conformance.Cert),
      t.steps.toList = pre ++ Conformance.TStep.place p f pes pey cert ::
        (ws ++ Conformance.TStep.place p' f' pes' pey' cert' :: rest) →
      (∀ s ∈ ws, ∃ c, s = Conformance.TStep.walk c) →
      (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).scaf = ∅ →
      (mScaf (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        (pre ++ Conformance.TStep.place p f pes pey cert :: ws) (minit t))).isEmpty = true →
      pey' = pes'.y → 0 ≤ pes'.y →
      Climb (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).built, ∅,
          (toPos p).up⟩ : State) (toPos p).up (toPos pes') ∧
        Escape (extOf (SchemOf t.blocks))
          (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).built, ∅,
            (toPos p).up⟩ : State) pes'.y (pes'.x, pes'.z) := by
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  obtain ⟨hmr, hms⟩ := mreplay_of_ingest (ingestOk_of_pass h)
  have hpos : ∀ q ∈ t.blocks, 0 ≤ q.y := hpos_of_pass h
  have hsh : oShift t = 0 := oShift_eq_zero hterr rfl hmr
  have hblk : t.blocks.map (oSh t) = t.blocks := oBlocks_id hsh
  obtain ⟨hmove, -⟩ := orderReplay_pass hterr h
  intro pre ws rest p p' pes pes' f pey f' pey' cert cert' hts hws hscafPre hscafJ hbon hy0
  -- the perch is the model state the placement leaves
  have hperch : mrun (⟨∅, ∅, toPos t.start⟩ : State)
      (pre ++ [Conformance.TStep.place p f pes pey cert])
      = (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).built, ∅,
          (toPos p).up⟩ : State) := by
    have e1 : mrun (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre)
        [Conformance.TStep.place p f pes pey cert]
        = (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).built,
            (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).scaf, (toPos p).up⟩ : State) := rfl
    rw [mrun_append, e1, hscafPre]
  -- the judging instant: the same world, the player where the walks left him
  have hJts : t.steps.toList
      = (pre ++ Conformance.TStep.place p f pes pey cert :: ws)
        ++ (Conformance.TStep.place p' f' pes' pey' cert' :: rest) := by
    rw [hts]; simp
  have hjren := replay_render hterr hpos (inv_of_empty_start rfl rfl) rfl hmr hms h
    (pre ++ Conformance.TStep.place p f pes pey cert :: ws)
    (Conformance.TStep.place p' f' pes' pey' cert' :: rest) hJts
  have hmacc : mtail (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
      ((pre ++ Conformance.TStep.place p f pes pey cert :: ws)
        ++ (Conformance.TStep.place p' f' pes' pey' cert' :: rest)) (minit t)) = none := by
    rw [← hJts, ← movementReplay_eq]
    exact hmove
  obtain ⟨b'', hm⟩ := mbody_yield_of_acc (t := t)
    (mtail_suffix (pre ++ Conformance.TStep.place p f pes pey cert :: ws)
      (Conformance.TStep.place p' f' pes' pey' cert' :: rest) (minit t) hmacc)
  obtain ⟨-, hconn, -, hflatE⟩ := checkEscape_parts (mbody_place_escape hscafJ hm)
  -- the judging state is the perch's world with the feet moved
  have hlist : pre ++ Conformance.TStep.place p f pes pey cert :: ws
      = (pre ++ [Conformance.TStep.place p f pes pey cert]) ++ ws := by simp
  have hframe := mrun_walks_frame ws
    (mrun (⟨∅, ∅, toPos t.start⟩ : State) (pre ++ [Conformance.TStep.place p f pes pey cert]))
    hws
  rw [hperch] at hframe
  have hbuiltJ : (mrun (⟨∅, ∅, toPos t.start⟩ : State)
      (pre ++ Conformance.TStep.place p f pes pey cert :: ws)).built
      = insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).built := by
    rw [hlist, mrun_append, hperch]; exact hframe.1
  have hscafJm : (mrun (⟨∅, ∅, toPos t.start⟩ : State)
      (pre ++ Conformance.TStep.place p f pes pey cert :: ws)).scaf = ∅ := by
    rw [hlist, mrun_append, hperch]; exact hframe.2
  have hsolidJ : ∀ q : Pos,
      (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).built, ∅,
        (toPos p).up⟩ : State).solid q ↔
      (mrun (⟨∅, ∅, toPos t.start⟩ : State)
        (pre ++ Conformance.TStep.place p f pes pey cert :: ws)).solid q := by
    intro q
    rw [State.solid, State.solid, hbuiltJ, hscafJm]
  constructor
  · -- the chain, then the emitted stance
    have hchain := replay_walk_climb_of_pass h ws
      (pre ++ [Conformance.TStep.place p f pes pey cert])
      (Conformance.TStep.place p' f' pes' pey' cert' :: rest) (by rw [hts]; simp) hws
    rw [hperch] at hchain
    rw [← hlist] at hchain
    refine (hchain.trans (climb_solid_congr hsolidJ ?_) : Climb _ _ _)
    rw [hjren.1.hfeet]
    exact walkConnected_sound hjren.1.hsolid hjren.2.1 hconn
  · refine escape_built_congr (by rw [hbuiltJ]) ?_
    have hpy : (0 : ℤ) ≤ pey' := by omega
    have hpy1 : (0 : ℤ) ≤ pey' + 1 := by omega
    have hesc := (flatEscapes_iff
        (σ := mrun (⟨∅, ∅, toPos t.start⟩ : State)
          (pre ++ Conformance.TStep.place p f pes pey cert :: ws))
        (Ext := OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        ⟨pes'.x, pey', pes'.z⟩ hpy
        (fun c yy hyy => hjren.1.hseal c yy
          (by rcases hyy with rfl | rfl; exacts [hpy, hpy1]))
        (fun _ => Iff.rfl)).mp hflatE
    rw [hbon] at hesc
    refine escape_extMono (fun c hc => ?_) hesc
    have hx := outOfBounds_extOf t hc
    rwa [hblk] at hx

/-! ## The ledger half of the schedule, split off -/

/-- **The thirteen ledger/window/gate fields of `BraidSched`, verbatim.** Exactly the fields
that do not mention `σ.feet`, and exactly the fields `BraidSched.step` re-establishes by
carrying the previous state's copy across the placement. None of them mentions the pillar-gate
population `owed` either, so the parameter is dropped.

Splitting them off is what lets the thread say, in one statement, which part of the schedule
is a per-act fact (everything else: the item supplies it at the perch) and which part is an
induction over the whole trace (this). -/
structure BraidLedger (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop certY : ℤ)
    (σ : State) : Prop where
  cover : ∀ q ∈ schematic, q ∉ σ.built → ∃ T ∈ remaining, q ∈ T
  pend : ∀ T ∈ remaining, ∃ q ∈ T, q ∉ σ.built
  rdisj : remaining.Pairwise (fun A B => Disjoint A B)
  full : ∀ S ∈ slices, S ∈ remaining ∨ ∀ q ∈ S, q ∈ σ.built
  psound : PeelSoundBlk Ext schematic slices remaining σ
  begunGates : ∀ T ∈ remaining, Begun σ T → Gates schematic σ.built T
  sep : ReserveUntouched Ext schematic slices remaining σ
  opensTops : ∀ T ∈ remaining, Begun σ T → ∀ p ∈ T, p ∈ σ.built →
    p.up ∉ σ.built ∧ p.up.up ∉ σ.built
  javaGatesInv : ∀ S ∈ slices, Begun σ S →
    ∀ g ∈ remaining, g ≠ S → ∀ p ∈ S, ∀ q ∈ g, ¬ gateBox p q
  Wsub : W ⊆ σ.built
  Wlev : ∀ q ∈ W, q.y + 1 = atop
  braidLe : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ atop
  deliv : ∀ T ∈ remaining, Gates schematic σ.built T →
    DeliveredB Ext schematic σ certY W (T \ σ.built) ∨
    Waiting schematic σ (T \ σ.built) ∨
    SealedOn σ remaining T ∨
    ((Held Ext schematic slices remaining T ∨
      Frozen Ext schematic slices remaining σ.built T) ∧
      Serviceable schematic σ (T \ σ.built)) ∨
    (σ.scaf.Nonempty ∧ ((∃ h, StandingDep schematic σ (T \ σ.built) h) ∨
      (atop < lvl T ∧ PillaredMint schematic σ (T \ σ.built))))

/-- **The schedule at a perch, assembled — no sorry.** At the state a placement leaves the
player in (`b` built, nothing standing, feet at `b.up`) every field of `BraidSched` outside
`BraidLedger` is either free of the state entirely or read straight off the perch:

* `grounded`, `committed`, `owedLive` are the scaffold-free driver's own vacuities —
  nothing stands, so nothing is grounded, committed or named (`BraidSched.owedFlat`);
* `feetOK` is the perch stance: the footing is the block just placed, the two air cells come
  from the checker's `canStand solid player` at the post-placement player
  (`Conformance.lean:1512`);
* `escape` is the item's `esc` field with the plane spelling changed from the item's literal
  `b.y + 2` to the scheduler's `σ.feet.y + 1` — the same integer
  (`ResidentCert.plane_congr`, `Braid.lean:3272`). This is the whole point of the perch
  frame: at the OPENING state the exit corridor is not available at the feet at all (a tower
  placement stands one plane below the only corridor the checker verifies), while at the
  perch it is the act's own emitted, checked datum. -/
theorem braidSched_at_perch {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY : ℤ}
    (b : Pos) {built : Finset Pos}
    (hinv : Inv schematic (⟨insert b built, ∅, b.up⟩ : State))
    (hbs : (insert b built : Finset Pos) ⊆ schematic)
    (hair : ¬ (⟨insert b built, ∅, b.up⟩ : State).solid b.up ∧
      ¬ (⟨insert b built, ∅, b.up⟩ : State).solid b.up.up)
    (hrsub : ∀ U ∈ remaining, U ∈ slices)
    (hcertLe : atop ≤ certY)
    (hesc : ResidentCert Ext schematic slices remaining W atop (b.y + 2)
      (⟨insert b built, ∅, b.up⟩ : State) certY)
    (hled : BraidLedger Ext schematic slices remaining W atop certY
      (⟨insert b built, ∅, b.up⟩ : State)) :
    BraidSched Ext schematic slices remaining W atop certY
      (⟨insert b built, ∅, b.up⟩ : State) (fun _ => ∅) where
  inv := hinv
  builtSub := hbs
  grounded := by intro c hc; exact absurd hc (Finset.notMem_empty c)
  cover := hled.cover
  pend := hled.pend
  rsub := hrsub
  rdisj := hled.rdisj
  full := hled.full
  psound := hled.psound
  begunGates := hled.begunGates
  sep := hled.sep
  opensTops := hled.opensTops
  javaGatesInv := hled.javaGatesInv
  Wsub := hled.Wsub
  Wlev := hled.Wlev
  braidLe := hled.braidLe
  certLe := hcertLe
  feetOK := ⟨by
      rw [show (⟨insert b built, ∅, b.up⟩ : State).feet.down = b from Pos.up_down b]
      exact Or.inr (Or.inl (Finset.mem_insert_self _ _)),
    hair.1, hair.2⟩
  escape := hesc.plane_congr (by
    change b.y + 2 = b.y + 1 + 1
    omega)
  deliv := hled.deliv
  committed := by intro hne; exact absurd hne (by simp)
  owedLive := by intro T hne; exact absurd hne (by simp)

/-- The ledger half of a schedule, projected. This is the direction the induction spends:
`BraidSched.step` returns a whole schedule and the thread wants only the feet-free part. -/
theorem BraidLedger.of_sched {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed) :
    BraidLedger Ext schematic slices remaining W atop certY σ where
  cover := hW.cover
  pend := hW.pend
  rdisj := hW.rdisj
  full := hW.full
  psound := hW.psound
  begunGates := hW.begunGates
  sep := hW.sep
  opensTops := hW.opensTops
  javaGatesInv := hW.javaGatesInv
  Wsub := hW.Wsub
  Wlev := hW.Wlev
  braidLe := hW.braidLe
  deliv := hW.deliv

/-! ## Feet transport: an item is judged by the world, not by the stance

Every field of the two block-tier conformances reads the state through `σ.built` and
`σ.scaf` alone — `route` (`Braid.lean:4917`, `:6560`) is the sole exception, and it is the
only field a change of stance can invalidate. So an item at one stance is an item at any
other stance of the same world, once a route from that stance is supplied. Writing the
target state as the literal triple `⟨σ.built, σ.scaf, f'⟩` makes every other field's type
*definitionally* the original's — the projections below are the whole proof.

This is what breaks the frame mismatch the one induction runs into. `BraidSched.step`
(`Braid.lean:4991`) consumes a schedule and an item AT THE SAME STATE, but the schedule the
previous act leaves is at that act's PERCH while the item the checker hands out is at this
act's opening stance, and the two differ by exactly a walk. Transport in the other
direction is impossible, not merely expensive: the schedule's `escape` field is a
`ResidentCert` at `σ.feet.y + 1`, which is FALSE at a general opening stance (that is the
whole reason this file works at perches). Transporting the ITEM is possible, and costs
exactly one field. -/

/-- A shape fits by the world, not by the stance: `ShapeFits` reads `σ` only through
`σ.solid` (`Strategy.lean:146-149`). It is a structure rather than a definition, so unlike
`Begun`/`SealedOn`/`Frozen` it does not reduce across the stance change on its own, and the
three predicates below — the only ones the two item classes apply to the OPENING state
rather than to the landing — need it spelled out. -/
theorem shapeFits_feet {schematic : Finset Pos} {σ : State} {b : Pos} {sh : Shape}
    {f' : Pos} :
    ShapeFits schematic (⟨σ.built, σ.scaf, f'⟩ : State) b sh ↔ ShapeFits schematic σ b sh :=
  ⟨fun h => ⟨h.hdir, h.hsupp, h.hcells⟩, fun h => ⟨h.hdir, h.hsupp, h.hcells⟩⟩

/-- `Waiting` is stance-free. -/
theorem waiting_feet {schematic : Finset Pos} {σ : State} {T : Finset Pos} {f' : Pos} :
    Waiting schematic (⟨σ.built, σ.scaf, f'⟩ : State) T ↔ Waiting schematic σ T := by
  constructor
  · rintro ⟨b, hb, sh, hfit, c, hc, q, hq, hgq, hnb⟩
    exact ⟨b, hb, sh, shapeFits_feet.mp hfit, c, hc, q, hq, hgq, hnb⟩
  · rintro ⟨b, hb, sh, hfit, c, hc, q, hq, hgq, hnb⟩
    exact ⟨b, hb, sh, shapeFits_feet.mpr hfit, c, hc, q, hq, hgq, hnb⟩

/-- `StandingDep` is stance-free. -/
theorem standingDep_feet {schematic : Finset Pos} {σ : State} {R : Finset Pos} {y : ℤ}
    {f' : Pos} :
    StandingDep schematic (⟨σ.built, σ.scaf, f'⟩ : State) R y ↔
      StandingDep schematic σ R y := by
  constructor
  · rintro ⟨b, hb, sh, hfit, hcells, hsup, hpl⟩
    exact ⟨b, hb, sh, shapeFits_feet.mp hfit, hcells, hsup, hpl⟩
  · rintro ⟨b, hb, sh, hfit, hcells, hsup, hpl⟩
    exact ⟨b, hb, sh, shapeFits_feet.mpr hfit, hcells, hsup, hpl⟩

/-- `PillaredMint` is stance-free. -/
theorem pillaredMint_feet {schematic : Finset Pos} {σ : State} {R : Finset Pos}
    {f' : Pos} :
    PillaredMint schematic (⟨σ.built, σ.scaf, f'⟩ : State) R ↔
      PillaredMint schematic σ R := by
  constructor
  · rintro ⟨b, hb, sh, hfit, hclean, hne⟩
    exact ⟨b, hb, sh, shapeFits_feet.mp hfit, hclean, hne⟩
  · rintro ⟨b, hb, sh, hfit, hclean, hne⟩
    exact ⟨b, hb, sh, shapeFits_feet.mpr hfit, hclean, hne⟩

/-- The ordinary braid item at another stance of the same world. -/
theorem braidConforming_feet {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {owed : Finset Pos → Finset Pos}
    {W : Finset Pos} {certY : ℤ} {σ : State} {T : Finset Pos} {b f' : Pos}
    (hc : BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b)
    (hroute : AccessibleFrom Ext schematic (⟨σ.built, σ.scaf, f'⟩ : State)
        {q | q ∈ schematic ∧ q ∉ σ.built} f' b ∨
      PlacedRun Ext schematic (⟨σ.built, σ.scaf, f'⟩ : State) b) :
    BraidConforming Ext schematic slices remaining remaining' owed W certY
      (⟨σ.built, σ.scaf, f'⟩ : State) T b where
  mem := hc.mem
  block := hc.block
  unbuilt := hc.unbuilt
  gates := hc.gates
  elig := hc.elig
  post := hc.post
  sep := hc.sep
  braid := hc.braid
  entrySeal := hc.entrySeal
  nf := hc.nf
  route := hroute
  certLe := hc.certLe
  guard := by
    intro T' hT' hne hg hnw hns hnh hnf hnsd
    refine hc.guard T' hT' hne hg (fun hw => hnw (waiting_feet.mpr hw)) hns hnh hnf ?_
    rintro ⟨hnem, y, hy⟩
    exact hnsd ⟨hnem, y, standingDep_feet.mpr hy⟩
  cont := hc.cont
  wake := by
    intro T' hT' hne hg hnw hns hsusp hnh hnf hnsd
    refine hc.wake T' hT' hne hg (fun hw => hnw (waiting_feet.mpr hw)) hns hsusp hnh hnf ?_
    rintro ⟨hnem, (⟨y, hy⟩ | ⟨hlt, hpm⟩)⟩
    · exact hnsd ⟨hnem, Or.inl ⟨y, standingDep_feet.mpr hy⟩⟩
    · exact hnsd ⟨hnem, Or.inr ⟨hlt, pillaredMint_feet.mpr hpm⟩⟩
  unseals := hc.unseals
  esc := hc.esc

/-- The retained-altitude block item at another stance of the same world. -/
theorem retainedBlockConforming_feet {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {owed : Finset Pos → Finset Pos}
    {W : Finset Pos} {atop certY : ℤ} {σ : State} {T : Finset Pos} {b f' : Pos}
    (hc : RetainedBlockConforming Ext schematic slices remaining remaining' owed W atop
      certY σ T b)
    (hroute : AccessibleFrom Ext schematic (⟨σ.built, σ.scaf, f'⟩ : State)
        {q | q ∈ schematic ∧ q ∉ σ.built} f' b ∨
      PlacedRun Ext schematic (⟨σ.built, σ.scaf, f'⟩ : State) b) :
    RetainedBlockConforming Ext schematic slices remaining remaining' owed W atop certY
      (⟨σ.built, σ.scaf, f'⟩ : State) T b where
  mem := hc.mem
  block := hc.block
  unbuilt := hc.unbuilt
  gates := hc.gates
  elig := hc.elig
  post := hc.post
  sep := hc.sep
  heldAbove := hc.heldAbove
  entrySeal := hc.entrySeal
  nf := hc.nf
  route := hroute
  certLe := hc.certLe
  guard := by
    intro T' hT' hne hg hnw hns hnh hnf hnsd
    refine hc.guard T' hT' hne hg (fun hw => hnw (waiting_feet.mpr hw)) hns hnh hnf ?_
    rintro ⟨hnem, y, hy⟩
    exact hnsd ⟨hnem, y, standingDep_feet.mpr hy⟩
  wake := by
    intro T' hT' hne hg hnw hns hsusp hnh hnf hnsd
    refine hc.wake T' hT' hne hg (fun hw => hnw (waiting_feet.mpr hw)) hns hsusp hnh hnf ?_
    rintro ⟨hnem, (⟨y, hy⟩ | ⟨hlt, hpm⟩)⟩
    · exact hnsd ⟨hnem, Or.inl ⟨y, standingDep_feet.mpr hy⟩⟩
    · exact hnsd ⟨hnem, Or.inr ⟨hlt, pillaredMint_feet.mpr hpm⟩⟩
  unseals := hc.unseals
  esc := hc.esc

/-! ## The one induction -/

/-- **The opening schedule — the file's one remaining `sorry`.**

At the state each act OPENS from — `mrun σ₀ preO`, scaffold-free by hypothesis — the
checker's own opening ledger (`(oPending rO).map (TofOf (oW t))`, `WinOf (oWindow rO)`) is
carried by a `BraidSched`, at SOME stance `feet₀` of that world from which the act's block
is routable, and with the empty pillar-gate population the item is judged against.
Everything else in this file is a theorem.

## WHY THE STANCE IS EXISTENTIAL — the frame trap the induction runs into

The natural induction carries a schedule across the acts by `BraidSched.step`
(`Braid.lean:4991`), whose output IS the thirteen ledger fields verbatim and whose output
state is exactly this file's perch. But `step` consumes the schedule and the item AT THE
SAME STATE, and the two are handed over at DIFFERENT stances: the schedule act `k - 1`
leaves is at act `k - 1`'s perch, while the item `replay_menu_folded_of_pass` hands out for
act `k` is judged at act `k`'s opening stance. Between them the player walked (and may have
teleported: a `.ret` severs any climb by construction, `Conformance.lean:1586`).

Only one of the two transports exists.

* Moving the SCHEDULE forward to the opening stance is impossible, not merely expensive.
  `BraidSched.escape` is a `ResidentCert` whose exit must cover `σ.feet.y + 1`, and at a
  general opening stance that is FALSE — a tower placement stands one plane below the only
  corridor the checker verifies. Avoiding exactly this is why the whole file works at
  perches.
* Moving the ITEM back to the perch is possible and costs exactly one field:
  `braidConforming_feet` / `retainedBlockConforming_feet` above transport every other field
  definitionally, leaving `route`.

So the induction's carried datum is the schedule together with a stance, and the stance is
the existential this statement hands back. `replay_braid_ledger_of_pass` below spends it
with no sorry of its own.

## WHAT IS LEFT INSIDE, in three pieces

1. **base** — the first act. `BraidSched.init` (`Braid.lean:15749`) at the empty world,
   matched against the checker's `oinit t` (pending = every slice, window empty, anchor at
   the floor). This is where `hbottom` is spent, and it is why the hypothesis had to be
   added here and at the thread (see that theorem's note).
2. **carry** — from act `k - 1`'s perch schedule to act `k`'s opening schedule. The state
   is the same world (`mrun_built_of_noPlace` across the place-free interval), so this is
   the bookkeeping agreement: `oPending`, `oWindow`, `oAnchor` do not move between act
   `k - 1`'s closing instant and act `k`'s opening instant, since `windowAnchor` is written
   at exactly two sites (`Conformance.lean:2030-2031`, `:1866-1867`) and neither occurs in
   between. `WinOf (oWindow rC) = windowStep (WinOf (oWindow rO)) (toPos p)` is an equality,
   not merely the containment `windowStep_of_oWindow` (`Reflect.lean:21538`) exports: `WinOf`
   commutes with the level filter because `toPos` preserves `y`.
3. **route** — a route to the act's block FROM THE PERCH the previous act left. This is the
   one field the item transport does not carry, and the one place a `.ret` bites: the
   player Java actually walked from may be unreachable from the perch, and the witness then
   has to be `AccessibleFrom`'s SECOND arm — climb to the perch's own certified exit,
   descend outside, land at the target's approach corridor — which is what the perch's
   `escape` field plus the target's `deliv` arm supply
   (`BraidSched.workReach_of_topped`, `Braid.lean:5632`, is that argument at
   `σ.feet.y = atop`).

The pillar-gate population is not one of the pieces: it is `fun _ => ∅` by the item's own
instantiation, so `BraidSched.owedLive` holds vacuously and nothing has to be established
about what a span leaves standing.

`atop₀` is existential and constrained only on the retained arm, where the item's own
`atop` is the checker's retained anchor and `stepBlockRetained` demands the schedule carry
it. On the braid arm `BraidConforming` does not mention `atop` at all, so nothing is owed
there — which is exactly why the free-disjunction form recorded at
`replay_braid_ledger_of_pass` is false while this one is not. -/
theorem opening_sched_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n)
    (hbottom : BottomSupported (SchemOf t.blocks) (theSlices (SchemOf t.blocks))) :
    ∀ (preO mid₀ mid₁ post' : List Conformance.TStep) (p pes : C3) (f pey : Int)
      (cert : Conformance.Cert) (i : ℕ) (rO rP rP' rC : OSt),
      t.steps.toList = preO ++ (mid₀ ++ .place p f pes pey cert :: mid₁) ++ post' →
      (∀ s ∈ mid₀ ++ mid₁, ∀ p' f' pes' pey' cert',
        s ≠ Conformance.TStep.place p' f' pes' pey' cert') →
      stepRun (obody t) preO (oinit t) = rO →
      stepRun (obody t) (preO ++ mid₀) (oinit t) = rP →
      stepRun (obody t) (preO ++ mid₀ ++ [Conformance.TStep.place p f pes pey cert])
        (oinit t) = rP' →
      stepRun (obody t) (preO ++ mid₀ ++ .place p f pes pey cert :: mid₁) (oinit t) = rC →
      (oScaf rO).isEmpty = true →
      (oScaf rC).isEmpty = true →
      (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf = ∅ →
      (oW t).sliceOf.get? (oSh t p) = some i →
      ∃ (feet₀ : Pos) (atop₀ certY₀ : ℤ),
        BraidSched (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
            (theSlices (SchemOf t.blocks)) ((oPending rO).map (TofOf (oW t)))
            (WinOf (oWindow rO)) atop₀ certY₀
            (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
              (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf, feet₀⟩ : State)
            (fun _ => ∅) ∧
          (AccessibleFrom (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
              (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
                (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf, feet₀⟩ : State)
              {q | q ∈ SchemOf t.blocks ∧
                q ∉ (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built} feet₀ (toPos p) ∨
            PlacedRun (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
              (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
                (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf, feet₀⟩ : State)
              (toPos p)) ∧
          ((∃ C ∈ (oPending rO).map (TofOf (oW t)), C ≠ TofOf (oW t) i ∧
              Begun (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) C ∧
              (toPos p).y < lvl C) → atop₀ = oAnchor rC) := by
  -- SORRY-LEDGER (opening-schedule): LARGE. The induction over the acts of the accepted
  -- trace: `BraidSched.init` at the seed, and act by act the carry from the previous
  -- perch (bookkeeping agreement + the route from the perch + the empty pillar-gate
  -- population). The per-act STEP is no longer part of this hole — it is
  -- `replay_braid_ledger_of_pass` below, which spends this statement with no sorry.
  sorry

/-- **The ledger at every perch — now a theorem.**

The thirteen fields are `BraidSched.step`'s output verbatim (`Braid.lean:4991`: from a
schedule at `σ` and a conforming item it returns a schedule at `remaining'`,
`windowStep W b`, `b.y + 1`) and every one of them is invariant under a pure feet move, so
none is a per-act fact that a `_of_pass` row could export. This theorem is that one step:
`opening_sched_of_pass` supplies the schedule at the act's opening world (at a stance of its
own choosing, with a route), `braidConforming_feet` / `retainedBlockConforming_feet` move
the checker's item to that stance, and `BraidSched.step` / `BraidSched.stepBlockRetained`
close it. The output state is `⟨insert b σ.built, σ.scaf, b.up⟩` — the perch — on the nose
(`Braid.lean:5004-5005`).

## ONE PAIR PER ACT — the arm hypothesis is the ROUTER, not a free disjunction

`(W, atop)` is the act's own post-pair, and WHICH pair that is, is decided by the checker's
router `Data.braidOk` (`Conformance.lean:526`): true re-bases the tracked pair onto the
landing (`:2030-2031`, and at a burst's close `:1866-1867`), false retains both. A statement
that offered the two pairs as a free disjunction — "either pair, at every act" — is FALSE,
measured on the 91,004-trace corpus / 3,873,438 placement acts:

* the retained pair's `Wlev` fails at **620,424** acts (16.0%). `W = WinOf (oWindow rO)` is
  the act's OPENING window while `atop = oAnchor rC` is its CLOSING anchor; at a re-basing
  serve the anchor moves to `b.y + 1` and the opening window still sits at the previous
  level, so the two come from different instants. Witness:
  `/var/tmp/sweep4/b1/trace-8100801129900477-0.txt` step 3 (block `(1,1,2)`,
  `W = {(1,0,2)}`, `atop = 2`).
* the re-based pair's `braidLe` fails at **26,872** acts — exactly the retained-altitude
  serves, the count matching the router's own false-branch tally to the unit. Witness:
  `/var/tmp/sweep4/b1/trace-8100807104523927-384.txt` step 55 (block `(5,1,9)`,
  `atop = 2`, begun pending slice 6 at `lvl = 2`).

So the arm hypothesis is keyed to the router. It is keyed to the router's MODEL-SIDE
rendering rather than to `braidOk` itself, because that is what the consumer holds:
`replay_menu_folded_of_pass` hands out a `BlockItem`, and its two constructors are chosen by
`braidOk` through `braidOk_sound` / `braidOk_false_heldAbove` (`Reflect.lean:18042-18123`)
— left arm here is `BraidConforming.braid` (`Braid.lean:4846`) verbatim, right arm is
`RetainedBlockConforming.heldAbove` (`:6562`) verbatim. The two are exact negations of one
another on the same `(remaining, T, b, σ)`, so at every act EXACTLY ONE arm applies and this
theorem claims exactly one pair; the item is now a HYPOTHESIS, so the proof reads the
mismatched cross terms off as contradictions rather than assuming them away. Nothing here is
available to the checker's router bit directly: no `_of_pass` row exports `braidOk`'s value
at a general `.place`.

## THE SPLIT IS THE MENU'S OWN

`preO`/`mid₀`/`mid₁`/`post'` are constrained to the split `replay_menu_folded_of_pass`
produces, hypothesis for hypothesis: no `.place` anywhere in `mid₀ ++ mid₁`, the opening and
closing instants scaffold-free on both sides of the render, and the placement's slice index.
Without them `rO` and `rC` — and so `certY = deliveryPlane (oAnchor rC) …` — could be pulled
to instants the act never visits, and the anchor is exactly what `deliv` is judged at (a
control with that plane dropped by two fails at 2,696,286 acts). With them the anchor cannot
drift: `windowAnchor` is written at exactly two sites, the scaffold-free `.place`
(`Conformance.lean:2030-2031`) and the burst-closing `.unscaffold` (`:1866-1867`), a burst
that closes has placed its one block (`:1855`), and `mid₀ ++ mid₁` carries no `.place` — so
the only anchor write inside the span is this act's own, and `(oScaf rC).isEmpty` forces
`mid₁` to reach past it. -/
theorem replay_braid_ledger_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n)
    (hbottom : BottomSupported (SchemOf t.blocks) (theSlices (SchemOf t.blocks))) :
    ∀ (preO mid₀ mid₁ post' : List Conformance.TStep) (p pes : C3) (f pey : Int)
      (cert : Conformance.Cert) (i : ℕ) (rO rP rP' rC : OSt) (W : Finset Pos) (atop : ℤ),
      t.steps.toList = preO ++ (mid₀ ++ .place p f pes pey cert :: mid₁) ++ post' →
      (∀ s ∈ mid₀ ++ mid₁, ∀ p' f' pes' pey' cert',
        s ≠ Conformance.TStep.place p' f' pes' pey' cert') →
      stepRun (obody t) preO (oinit t) = rO →
      stepRun (obody t) (preO ++ mid₀) (oinit t) = rP →
      stepRun (obody t) (preO ++ mid₀ ++ [Conformance.TStep.place p f pes pey cert])
        (oinit t) = rP' →
      stepRun (obody t) (preO ++ mid₀ ++ .place p f pes pey cert :: mid₁) (oinit t) = rC →
      (oScaf rO).isEmpty = true →
      (oScaf rC).isEmpty = true →
      (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf = ∅ →
      (oW t).sliceOf.get? (oSh t p) = some i →
      BlockItem (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
        (theSlices (SchemOf t.blocks)) ((oPending rO).map (TofOf (oW t)))
        ((oPending rP').map (TofOf (oW t))) (fun _ => ∅)
        (WinOf (oWindow rO)) (oAnchor rC)
        (Conformance.deliveryPlane (oAnchor rC) (f - oShift t))
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) (TofOf (oW t) i) (toPos p) →
      (((∀ C ∈ (oPending rO).map (TofOf (oW t)), C ≠ TofOf (oW t) i →
              Begun (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) C → lvl C ≤ (toPos p).y) ∧
            W = windowStep (WinOf (oWindow rO)) (toPos p) ∧ atop = (toPos p).y + 1) ∨
        ((∃ C ∈ (oPending rO).map (TofOf (oW t)), C ≠ TofOf (oW t) i ∧
              Begun (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) C ∧ (toPos p).y < lvl C) ∧
            W = WinOf (oWindow rO) ∧ atop = oAnchor rC)) →
      BraidLedger (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
        (theSlices (SchemOf t.blocks)) ((oPending rP').map (TofOf (oW t))) W atop
        (Conformance.deliveryPlane (oAnchor rC) (f - oShift t))
        (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
          (toPos p).up⟩ : State) := by
  have habove : ∀ q ∈ SchemOf t.blocks, 0 ≤ q.y := schemOf_nonneg (hpos_of_pass h)
  have hext : ∀ c, extOf (SchemOf t.blocks) c → ∀ yy : ℤ,
      colPos c yy ∉ SchemOf t.blocks :=
    fun c hc yy hmem => by
      rcases hc with h1 | h1 | h1 | h1 <;> · have h2 := h1 _ hmem; simp at h2
  have hgood := theSlices_good_of_bottom hbottom
  intro preO mid₀ mid₁ post' p pes f pey cert i rO rP rP' rC W atop
    hts hnopl hrO hrP hrP' hrC hscO hscC hflat hsl hitem harm
  obtain ⟨feet₀, atop₀, certY₀, hW, hroute, hanch⟩ :=
    opening_sched_of_pass h hbottom preO mid₀ mid₁ post' p pes f pey cert i rO rP rP' rC
      hts hnopl hrO hrP hrP' hrC hscO hscC hflat hsl
  rcases hitem with hc | hr
  · -- ### The ordinary braid item: the anchor re-bases, and `step` writes the pair
    rcases harm with ⟨-, rfl, rfl⟩ | ⟨⟨C, hC, hCne, hCbeg, hClvl⟩, -, -⟩
    · obtain ⟨_es, σ', _owed', _hrun, _hbl, hb', hs', hf', hW'⟩ :=
        BraidSched.step habove hext hgood theSlices_conn theSlices_disj theSlices_rkL hW
          (braidConforming_feet hc hroute)
      have hst : σ' = (⟨insert (toPos p)
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅, (toPos p).up⟩ : State) :=
        State.ext hb' (by rw [hs']; exact hflat) hf'
      rw [hst] at hW'
      exact BraidLedger.of_sched hW'
    · exact absurd (hc.braid C hC hCne hCbeg) (by omega)
  · -- ### The retained-altitude block item: the anchor is kept, and so is the pair
    rcases harm with ⟨hbr, -, -⟩ | ⟨hex, rfl, rfl⟩
    · obtain ⟨C, hC, hCne, hCbeg, hClvl⟩ := hr.heldAbove
      exact absurd (hbr C hC hCne hCbeg) (by omega)
    · rw [hanch hex] at hW
      obtain ⟨_es, σ', _owed', _hrun, _hbl, hb', hs', hf', hW'⟩ :=
        BraidSched.stepBlockRetained habove hext hgood theSlices_conn theSlices_disj hW
          (retainedBlockConforming_feet hr hroute)
      have hst : σ' = (⟨insert (toPos p)
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅, (toPos p).up⟩ : State) :=
        State.ext hb' (by rw [hs']; exact hflat) hf'
      rw [hst] at hW'
      exact BraidLedger.of_sched hW'

/-! ## The thread -/

/-- **The thread.** At every schematic placement of an accepted trace there is a
scaffold-free prefix state `mrun σ₀ preO` — the state the act OPENS from — such that at the
act's PERCH `⟨insert (toPos p) (mrun σ₀ preO).built, ∅, (toPos p).up⟩` the whole three-plane
braid schedule holds, together with the parking band `ParkedE` that `BraidSchedE.complete`
consumes.

`preO ++ mid₀ = pre` locates the opening: `preO` is the prefix at which the act's span opens
(the burst's opening instant when the placement is mid-burst, the placement's own instant
otherwise), and `mid₀` is the span's scaffold work before the placement. The perch is that
state with the act's one block added, nothing standing, and the player atop it — the state
`replay_burst_atom_of_pass` proves the act closes in (`Reflect.lean:21464-21469`), which is
`BraidSched.step`'s output state and Java's own `burstClaim == null` scheduler state.

**The data the schedule is instantiated at**, all read off the order pass at the act's own
instants (`replay_menu_folded_of_pass`):

* `remaining := (oPending rP').map (TofOf (oW t))` — the checker's pending slice list
  immediately after the placement, rendered; this is the item's own `remaining'`;
* `W`, `atop` — the item's own post-window/post-anchor pair: `windowStep` at the placed block
  and `(toPos p).y + 1` on the braid arm, the retained window and `oAnchor rC` on the
  retained-altitude arm;
* `escY` — the perch, raised to the NEXT act's emitted stance and capped at `certY` when the
  threading route is open (`replay_perch_exit_of_next`), and the perch's own cover otherwise;
  the next act's pair is Java's `escapeY` AT this perch, since the ratchet fires only at
  `burstClaim == null` loop tops (`Planner.java:496-517`);
* `certY := Conformance.deliveryPlane (oAnchor rC) (f - oShift t)` — the anchor raised to the
  placement's verified feet hint, which is Java's delivery entitlement, and the item's own
  certified plane;
* `owed := fun _ => ∅` — `BraidSched.owedFlat` forces it: nothing stands at a perch, so
  nothing is named.

`hbottom` is new here. `BraidSched.step`/`init` need `GoodSlice` of every slice, and
`theSlices_good_of_bottom` (`Progress.lean:6651`) derives it from `BottomSupported` and from
nothing weaker — acceptance does not supply it. `replay_never_stuck_of_pass` already carried
the premise, so the payoff theorem's statement is unchanged. -/
theorem replay_braid_thread_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n)
    (hbottom : BottomSupported (SchemOf t.blocks) (theSlices (SchemOf t.blocks))) :
    ∀ (pre : List Conformance.TStep) (p pes : C3) (f pey : Int) (cert : Conformance.Cert)
      (post : List Conformance.TStep),
      t.steps.toList = pre ++ .place p f pes pey cert :: post →
      ∃ (preO mid₀ : List Conformance.TStep) (remaining : List (Finset Pos))
        (W : Finset Pos) (atop escY certY : ℤ) (owed : Finset Pos → Finset Pos),
        preO ++ mid₀ = pre ∧
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf = ∅ ∧
        BraidSchedE (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
            (theSlices (SchemOf t.blocks)) remaining W atop escY certY
            (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
              (toPos p).up⟩ : State) owed ∧
        ParkedE atop
            (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
              (toPos p).up⟩ : State) := by
  classical
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  obtain ⟨hmr, hms⟩ := mreplay_of_ingest (ingestOk_of_pass h)
  have hpos : ∀ q ∈ t.blocks, 0 ≤ q.y := hpos_of_pass h
  have hsh : oShift t = 0 := oShift_eq_zero hterr rfl hmr
  have hblk : t.blocks.map (oSh t) = t.blocks := oBlocks_id hsh
  have hps : ∀ c : C3, oSh t c = c := oSh_id hsh
  intro pre p pes f pey cert post hsplit
  obtain ⟨preO, mid₀, mid₁, post', i, rO, rP, rP', rC,
      hpre, hts, hnopl, hrO, hrP, hrP', hrC, hscO, hscC, hflat, hsl, hitem⟩ :=
    replay_menu_folded_of_pass h pre p pes f pey cert post hsplit
  rw [hblk, hps p] at hitem
  have hitem₀ := hitem
  -- ### The two renders: the act's opening instant, and the placement's own post instant
  have hren := replay_render hterr hpos (inv_of_empty_start rfl rfl) rfl hmr hms h preO
    ((mid₀ ++ Conformance.TStep.place p f pes pey cert :: mid₁) ++ post')
    (by rw [hts]; exact List.append_assoc _ _ _)
  rw [hrO] at hren
  have hrenP := replay_render hterr hpos (inv_of_empty_start rfl rfl) rfl hmr hms h
    (preO ++ mid₀ ++ [Conformance.TStep.place p f pes pey cert]) (mid₁ ++ post')
    (by rw [hts]; simp)
  rw [hrP'] at hrenP
  -- ### The perch, as a state of the run
  have hbuiltM : (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀)).built
      = (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built := by
    rw [mrun_append]
    exact mrun_built_of_noPlace mid₀ _ (fun s hs => hnopl s (List.mem_append_left _ hs))
  have hstateP : mrun (⟨∅, ∅, toPos t.start⟩ : State)
      (preO ++ mid₀ ++ [Conformance.TStep.place p f pes pey cert])
      = (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀)).scaf, (toPos p).up⟩ :
          State) := by
    have e1 : mrun (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀))
        [Conformance.TStep.place p f pes pey cert]
        = (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀)).built,
            (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀)).scaf, (toPos p).up⟩ :
            State) := rfl
    rw [mrun_append, e1, hbuiltM]
  -- ### The perch-free fields, from the two renders
  have hbsP : (insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built :
      Finset Pos) ⊆ SchemOf t.blocks := by
    intro q hq
    have hq' := bsub_of_render hrenP.2.2.1 hrenP.2.2.2.1 q (by rw [hstateP]; exact hq)
    rwa [hblk] at hq'
  have hinvP : Inv (SchemOf t.blocks)
      (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
        (toPos p).up⟩ : State) := by
    refine ⟨fun s hs q hq hgq => ?_, fun s hs => absurd hs (Finset.notMem_empty s)⟩
    rcases hs with hs | hs
    · have hg := hrenP.2.2.2.2.2.gateSound s (Or.inl (by rw [hstateP]; exact hs)) q hq hgq
      rw [hstateP] at hg
      exact hg
    · exact absurd hs (Finset.notMem_empty s)
  have hstanceP : stanceOK (mrun (⟨∅, ∅, toPos t.start⟩ : State)
      (preO ++ mid₀ ++ [Conformance.TStep.place p f pes pey cert]))
      (mrun (⟨∅, ∅, toPos t.start⟩ : State)
        (preO ++ mid₀ ++ [Conformance.TStep.place p f pes pey cert])).feet := by
    rw [hrenP.1.hfeet]
    exact canStand_sound _ hrenP.1.hsolid hrenP.2.1
  rw [hstateP] at hstanceP
  have hair : ¬ (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
        (toPos p).up⟩ : State).solid (toPos p).up ∧
      ¬ (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
        (toPos p).up⟩ : State).solid (toPos p).up.up := by
    constructor
    · intro hsd
      refine hstanceP.2.1 ?_
      rcases hsd with h1 | h1 | h1
      · exact Or.inl h1
      · exact Or.inr (Or.inl h1)
      · exact absurd h1 (Finset.notMem_empty _)
    · intro hsd
      refine hstanceP.2.2 ?_
      rcases hsd with h1 | h1 | h1
      · exact Or.inl h1
      · exact Or.inr (Or.inl h1)
      · exact absurd h1 (Finset.notMem_empty _)
  have hrsub : ∀ U ∈ (oPending rP').map (TofOf (oW t)),
      U ∈ theSlices (SchemOf t.blocks) := by
    intro U hU
    obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hU
    have hjs : j < (oW t).slices.size := hrenP.2.2.1.2.2.2.2.1 j hj
    have hmem := (slices_mem_iff (t.blocks.map (oSh t)) (TofOf (oW t) j)).mp
      (List.mem_map.mpr ⟨j, List.mem_range.mpr hjs, rfl⟩)
    rwa [hblk] at hmem
  have hpy0 : (0 : ℤ) ≤ (toPos p).y :=
    schemOf_nonneg hpos _ (hbsP (Finset.mem_insert_self _ _))
  have hbq : (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).built
      = (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built := by rw [← hpre]; exact hbuiltM
  -- ### The escape plane, once for both arms
  --
  -- The two `BlockItem` tiers carry the SAME certificate at the SAME perch and the same
  -- certified plane, differing only in the `(W, atop)` pair, so the escape axis is settled
  -- once here and the plane is handed back existentially: each arm spends whichever plane
  -- this produced. `hnext` is the threading route's precondition — the next act, the walks
  -- between, the two scaffold-free instants and the flat emitted plane — and it is
  -- CLASSICAL rather than assumed: when it fails the plane falls back to the perch's own
  -- cover, which `base.escape` already carries.
  have hnextP : ∀ (W : Finset Pos) (atop : ℤ),
      (toPos p).y + 1 ≤ Conformance.deliveryPlane (oAnchor rC) (f - oShift t) →
      ResidentCert (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
          (theSlices (SchemOf t.blocks)) ((oPending rP').map (TofOf (oW t))) W atop
          ((toPos p).y + 2)
          (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
            (toPos p).up⟩ : State) (Conformance.deliveryPlane (oAnchor rC) (f - oShift t)) →
      ∃ escY : ℤ, (toPos p).y + 1 ≤ escY ∧
        escY ≤ Conformance.deliveryPlane (oAnchor rC) (f - oShift t) ∧
        ResidentCert (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
          (theSlices (SchemOf t.blocks)) ((oPending rP').map (TofOf (oW t))) W atop escY
          (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
            (toPos p).up⟩ : State)
          (Conformance.deliveryPlane (oAnchor rC) (f - oShift t)) := by
    intro W atop hcertLo hesc
    by_cases hgood : ∃ (ws rest : List Conformance.TStep) (p' pes' : C3) (f' pey' : Int)
        (cert' : Conformance.Cert),
        post = ws ++ Conformance.TStep.place p' f' pes' pey' cert' :: rest ∧
        (∀ s ∈ ws, ∃ c, s = Conformance.TStep.walk c) ∧
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).scaf = ∅ ∧
        (mScaf (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
          (pre ++ Conformance.TStep.place p f pes pey cert :: ws) (minit t))).isEmpty = true ∧
        pey' = pes'.y ∧ (toPos p).y + 1 ≤ pes'.y
    · obtain ⟨ws, rest, p', pes', f', pey', cert', hpost, hws, hsc1, hsc2, hbon, hhigh⟩ :=
        hgood
      have hte : (toPos pes').y = pes'.y := rfl
      obtain ⟨hclm, hE⟩ := replay_perch_exit_of_next h pre ws rest p p' pes pes' f pey f' pey'
        cert cert' (by rw [hsplit, hpost]) hws hsc1 hsc2 hbon (by omega)
      rw [hbq] at hclm hE
      refine ⟨min (max ((toPos p).y + 1) pes'.y)
        (Conformance.deliveryPlane (oAnchor rC) (f - oShift t)),
        le_min (le_max_left _ _) hcertLo, min_le_right _ _, ?_⟩
      obtain ⟨e₀, hclm₀, hfe₀, hcov₀, ha1, ha2, ha3, hE₀⟩ := hesc
      have hfe : (toPos p).y + 1 ≤ e₀.y := hfe₀
      by_cases hcov : min (max ((toPos p).y + 1) pes'.y)
          (Conformance.deliveryPlane (oAnchor rC) (f - oShift t)) ≤ e₀.y + 1
      · -- the item's own exit already covers the plane: the raise is not needed here
        exact ⟨e₀, hclm₀, hfe₀, hcov, ha1, ha2, ha3, hE₀⟩
      · -- the raise BITES: the next act's stance is the exit, strictly above the item's own
        refine ⟨toPos pes', hclm, hhigh, by omega, ?_, ?_, ha3, hE⟩
        · intro T hT hg hns hnw hnh hnf hsd
          rcases ha1 T hT hg hns hnw hnh hnf hsd with h1 | ⟨hy, hsd', hle⟩ | h3
          · exact Or.inl h1
          · exact Or.inr (Or.inl ⟨hy, hsd', by omega⟩)
          · exact Or.inr (Or.inr h3)
        · intro T hT hg hns hnw hnh hnf hgs hpm
          rcases ha2 T hT hg hns hnw hnh hnf hgs hpm with h1 | h2 | h3
          · exact Or.inl h1
          · exact Or.inr (Or.inl (by omega))
          · exact Or.inr (Or.inr h3)
    · -- No usable next act: the plane falls back to the perch's own cover. Nothing is lost
      -- that the trace certifies — a `.ret` between the two acts severs the walk chain by
      -- construction (`Conformance.lean:1586` rejects a return that is still connected), the
      -- last placement of a trace has no successor, and at the jump-bonus row
      -- (`pey' = pes'.y + 1`) `checkEscape`'s flood and its `walkConnected` speak about two
      -- different cells, so no exit witness is available at the flooded plane.
      exact ⟨min ((toPos p).y + 2) (Conformance.deliveryPlane (oAnchor rC) (f - oShift t)),
        le_min (by omega) hcertLo, min_le_right _ _, hesc.lower_cover (min_le_left _ _)⟩
  rcases hitem with hc | hr
  · -- ### The ordinary braid item: the anchor re-bases to the landing, and the perch IS it
    --
    -- The ledger is asked for THIS arm's pair only, and the router's left side — the item's
    -- own `braid` field, `braidOk`'s rendering — is what selects it.
    have hled := replay_braid_ledger_of_pass h hbottom preO mid₀ mid₁ post' p pes f pey
      cert i rO rP rP' rC (windowStep (WinOf (oWindow rO)) (toPos p)) ((toPos p).y + 1)
      hts hnopl hrO hrP hrP' hrC hscO hscC hflat hsl hitem₀ (Or.inl ⟨hc.braid, rfl, rfl⟩)
    have hescA := hc.esc
    rw [hflat] at hescA
    obtain ⟨escY, hfeetLe, hescLe, hescE⟩ := hnextP _ _ hc.certLe hescA
    refine ⟨preO, mid₀, (oPending rP').map (TofOf (oW t)),
      windowStep (WinOf (oWindow rO)) (toPos p), (toPos p).y + 1, escY,
      Conformance.deliveryPlane (oAnchor rC) (f - oShift t), fun _ => ∅, hpre, hflat,
      ?_, le_refl _⟩
    have hbase := braidSched_at_perch (toPos p) hinvP hbsP hair hrsub hc.certLe hescA hled
    exact { base := hbase, feetLe := hfeetLe, escLe := hescLe, escapeE := hescE }
  · -- ### The retained-altitude block item: Java's wake-below-begun serve, anchor RETAINED
    --
    -- The ledger is asked for THIS arm's pair only, and the router's right side — the
    -- item's own `heldAbove` field, `braidOk`'s negation — is what selects it.
    have hled := replay_braid_ledger_of_pass h hbottom preO mid₀ mid₁ post' p pes f pey
      cert i rO rP rP' rC (WinOf (oWindow rO)) (oAnchor rC)
      hts hnopl hrO hrP hrP' hrC hscO hscC hflat hsl hitem₀ (Or.inr ⟨hr.heldAbove, rfl, rfl⟩)
    have hescB := hr.esc
    rw [hflat] at hescB
    -- the retained anchor is at least two above the landing: a begun slice is held above it
    obtain ⟨C, hCr, hCne, hCbeg, hClvl⟩ := hr.heldAbove
    have hCmem : C ∈ (oPending rP').map (TofOf (oW t)) := by
      rcases hr.post with ⟨-, he⟩ | ⟨-, he⟩
      · rw [he]; exact hCr
      · rw [he]; exact List.mem_filter.mpr ⟨hCr, by simpa using hCne⟩
    have hCbeg' : Begun (⟨insert (toPos p)
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅, (toPos p).up⟩ : State) C := by
      obtain ⟨q, hq, hqb⟩ := hCbeg
      exact ⟨q, hq, Finset.mem_insert_of_mem hqb⟩
    -- the block sits at least two below the anchor, i.e. the PERCH at least one: this kills
    -- `LegacyParked`'s left arm outright, and its right arm has no follow-up datum here
    have hlow : (toPos p).y + 2 ≤ oAnchor rC := by
      have hbr := hled.braidLe C hCmem hCbeg'
      omega
    obtain ⟨escY, hfeetLe, hescLe, hescE⟩ :=
      hnextP _ _ (le_trans (by omega) hr.certLe) hescB
    refine ⟨preO, mid₀, (oPending rP').map (TofOf (oW t)), WinOf (oWindow rO), oAnchor rC,
      escY, Conformance.deliveryPlane (oAnchor rC) (f - oShift t), fun _ => ∅, hpre, hflat,
      ?_, ?_⟩
    · have hbase := braidSched_at_perch (toPos p) hinvP hbsP hair hrsub hr.certLe hescB hled
      exact { base := hbase, feetLe := hfeetLe, escLe := hescLe, escapeE := hescE }
    · -- The parking band on the retained tier, from `heldAbove` through the ledger's
      -- `braidLe`. `LegacyParked` is FALSE here and `ParkedE` is what replaced it: the feet
      -- sit at `(toPos p).y + 1` and `hlow` puts the retained anchor at `(toPos p).y + 2` or
      -- above, so the perch is strictly below the anchor with no follow-up datum anywhere in
      -- `RetainedBlockConforming` (`Braid.lean:6550`). `heldAbove` bounds `lvl C` from below
      -- only, so `(toPos p).y + 2 = oAnchor rC` is attainable and nothing stronger than the
      -- band is available at this perch.
      change (toPos p).y + 1 ≤ oAnchor rC
      omega

/-- **The payoff: Java never paints itself into a corner.** From the perch of every act of
an accepted trace — the block placed, nothing standing, the player on top of it — the rest of
the schematic is still completable by a legal, blocky walk-run of the proven strategy.

No sorry of its own: this is `replay_braid_thread_of_pass` handed straight to
`BraidSchedE.complete`. The scaffold-freeness premise is now `rfl` (the perch is named with
an empty scaffold set) rather than a transported render fact. The geometric premises are the
ones `braid_buildable_on_foot` (`Braid.lean:16493`) takes — `hbottom` is the only one not
free of the schematic, and it is the same `BottomSupported` hypothesis the scaffold-free
headline already carries. -/
theorem replay_never_stuck_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n)
    (hbottom : BottomSupported (SchemOf t.blocks) (theSlices (SchemOf t.blocks))) :
    ∀ (pre : List Conformance.TStep) (p pes : C3) (f pey : Int) (cert : Conformance.Cert)
      (post : List Conformance.TStep),
      t.steps.toList = pre ++ .place p f pes pey cert :: post →
      ∃ preO mid₀ : List Conformance.TStep, preO ++ mid₀ = pre ∧
        ∃ es σ', WalkRun (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
            (Inv (SchemOf t.blocks))
            (⟨insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built, ∅,
              (toPos p).up⟩ : State) es σ' ∧
          σ'.built = SchemOf t.blocks ∧ blocky es := by
  have habove : ∀ q ∈ SchemOf t.blocks, 0 ≤ q.y := schemOf_nonneg (hpos_of_pass h)
  have hext : ∀ c, extOf (SchemOf t.blocks) c → ∀ yy : ℤ,
      colPos c yy ∉ SchemOf t.blocks :=
    fun c hc yy hmem => by
      rcases hc with h1 | h1 | h1 | h1 <;> · have h2 := h1 _ hmem; simp at h2
  intro pre p pes f pey cert post hsplit
  obtain ⟨preO, mid₀, remaining, W, atop, escY, certY, owed, hpre, -, hW, hparked⟩ :=
    replay_braid_thread_of_pass h hbottom pre p pes f pey cert post hsplit
  exact ⟨preO, mid₀, hpre,
    BraidSchedE.complete habove hext (theSlices_good_of_bottom hbottom) theSlices_conn
      theSlices_disj theSlices_rkP theSlices_rkL
      (SchemOf t.blocks \ (insert (toPos p)
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built)).card
      remaining W atop escY certY _ owed (le_refl _) rfl hW hparked⟩

#print axioms Reflect.replay_braid_thread_of_pass
#print axioms Reflect.replay_never_stuck_of_pass

end Reflect
