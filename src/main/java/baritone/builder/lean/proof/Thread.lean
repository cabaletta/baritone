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
blocky walk-run. That is the "Java never paints itself into a corner" statement.

**This file is sorry-free.** Every piece of the thread is a theorem, and the last one to
land — the ROUTE — is proved TRACE-side, forward through the trace's own steps, rather
than model-side from the schedule's fields; see the ROUTE section for the shape.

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

## THE FRAME TRAP, and how the route escapes it

`BraidSched.step` consumes the schedule and the item AT THE SAME STATE. The schedule act
`k − 1` leaves is at act `k − 1`'s PERCH; the item `replay_menu_folded_of_pass` hands out
for act `k` is judged at act `k`'s OPENING stance; the player walked (or took a return maneuver)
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
not the ledger — is what `opening_sched_of_pass` states (strong recursion on the length of
the prefix before the act's placement, through the menu row at act `k - 1`). The `route`
field at the carried stance is NOT re-derived from the schedule's own fields — it is a
fact about the TRACE: the carried stance is act `k - 1`'s perch, the trace itself walks
from that perch to act `k`'s opening, and act `k`'s own span places the block. That is
`block_route_of_sched`, proved forward through the trace's own steps (see the ROUTE
section), and its conclusion is always the `PlacedRun` arm of the disjunct.

`opening_sched_of_pass` is a THEOREM. SIX pieces are inside:

  * **carry** — the bookkeeping agreement between act `k - 1`'s closing instant and act
    `k`'s opening one. **DONE**, in the `CARRY` section below: `oledger_frozen_of_pass`
    (pending, window and anchor are all frozen by a place-free stretch that starts at a
    scaffold-free instant), `ostock_frozen_of_pass` (built/begun/pending frozen by ANY
    place-free stretch, which is the leg over a burst's closing tail, where the served
    flag is up and the window rule does fire), `oledger_between_of_pass` (the two instants
    in whichever order they come — nothing exported orders them), and `winOf_windowStep`
    with `winOf_of_anchorRule` and its two arm-level instances
    `winOf_of_placeDossier`/`winOf_of_unscaffold` (the checker's window write rendered —
    the EQUALITY, where `windowStep_of_oWindow`, `Reflect.lean:17524`, exports only `⊆`,
    and `⊆` is the wrong direction because `deliv` reads `W` positively).
  * **list plumbing** — `last_place_split` below names the previous act (or says there is
    none), which is the recursion's own case split. **DONE.**
  * **prefix ordering** — `opening_carry_of_pass` below, the carry's three instants placed
    against each other: act `k - 1`'s post-placement `rP'`, its scaffold-free closing `rC`,
    and act `k`'s scaffold-free opening `rO`. `mid₁₁` and `post₁` are two independently
    produced tails of one list, so nothing orders `rC` against `rO`;
    `List.prefix_or_prefix_of_prefix` compares them and the difference falls inside the
    longer tail, hence is place-free either way. **DONE.**
  * **seed** — a `BraidSched` at the trace's FIRST opening state (`built = ∅`). **DONE**,
    `braidSched_seed` below, with `escape_of_empty_built` and `feet_y_zero_of_stance`
    beside it and `braidSched_seed_nonvacuous` as the hypothesis-set model. It is *not*
    `BraidSched.init` (`Braid.lean:15749`): that theorem concludes a `ReachableBraidSched`
    at a state the STRATEGY reaches after placing its own pristine first block
    (`:15763-15767`), which is not a state of the trace at all. Two of `init`'s premises
    turn out not to be needed here, which matters because acceptance supplies neither:
    `hstart : Ext start.col` (at `built = ∅` every column is open at every non-negative
    plane, so the exit is a ray, not a hypothesis) and `hstartY : 0 ≤ start.y` (`stanceOK`
    at the empty world forces `feet.y = 0` outright, both bounds). `hbottom` is not needed
    either: `ground_shape` (`Progress.lean:6162`) already returns `lvl S ≤ 1`. The planes
    are free — `BraidSched.step` takes the schedule's `certY₀` and the item's `certY` as
    INDEPENDENT parameters (`Braid.lean:4993`, `:5000-5001`) and returns the item's — and
    the seed picks `atop = feet.y = 0`, `certY = 1`. NB the previous round's note that
    `atop₀ = certY₀ = feet₀.y` "collapses all three `ResidentCert` population arms through
    `lvl T ≤ atop + 1`" is wrong twice over: at `feet₀.y = 0` that reads `lvl T ≤ 1`, which
    is false for any slice above the second course, and the third arm's `lvl T ≤ atop + 1`
    is CONJOINED with `PillaredMint`, which nothing supplies at the empty world. The arms
    go through their FIRST disjunct instead — `DeliveredB` — which every one of them
    offers, and which `ground_shape` supplies from the `Gates schematic ∅ T` premise the
    arms share with `deliv`.
  * **route** — a route to the act's block FROM the previous act's perch. **DONE**,
    `block_route_of_sched` in the ROUTE section: a `PlacedRun` built forward through the
    trace's own steps — act `k - 1` closes AT the perch (the placement itself when it is
    scaffold-free, `replay_burst_atom_of_pass` when it is bursted), the inter-act interval
    is movement-only and renders by `replay_moves_run_of_pass` (a `.ret` inside it is one
    walk-justified returnManeuver, so it does not obstruct the run), and act `k`'s own span is
    `opening_place_run_of_pass`.

  The SIXTH piece — **arm/write agreement** — is DONE, on the `Reflect.lean` side:
  `serve_item`/`burst_serve_item` and their `_of_pass` exports now return an extra final
  conjunct `OBraidWrite t (mrun σ₀ preO) p i rO rC` (`Reflect.lean:17688`), pairing each
  router arm's model-side condition with the checker's anchor/window write for that arm
  (`windowStep`-at-the-landing and `b.y + 1` when `braidOk` fires, the retained pair when
  it does not). The two arms' first components are exact negations of one another — the
  braid condition and `heldAbove` — so a consumer holding either the item's constructor or
  the retained condition itself selects the matching arm by contradiction.
  `opening_sched_of_pass` spends it twice: act `k - 1`'s conjunct identifies the stepped
  pair with the checker's closing write (through `winOf_windowStep`), and act `k`'s own —
  re-derived by `opening_act_of_pass` and transported across the fold's decomposition
  point — pins `oAnchor rC = oAnchor rO` under the retained condition, which is the
  conclusion's `atop₀ = oAnchor rC` constraint after the carry.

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

/-! ## CARRY: the checker's opening ledger does not move over a place-free interval

The induction hands act `k` the ledger act `k - 1` closed with, and the two are read at
different instants of the trace: act `k - 1`'s closing prefix and act `k`'s opening prefix.
Nothing in `Reflect.lean` exports their agreement — `oburst_frozen` (`Reflect.lean:19362`)
is the MID-BURST statement and its `OMenuFields` payload is only available while
scaffolding stands, because the scaffold-free prologue writes `oDeliv` and the held guard
on its way through. The ledger reads neither, so the right payload is the five fields
below, and they are frozen by a place-free interval at ANY scaffold level.

The one arm that could move them without a `.place` is the burst-closing `.unscaffold`
(`Reflect.lean:9397-9404`), and it is exactly the arm the served flag gates. So the
induction carries `burstServed (oBurst r) = none` alongside: it holds at any scaffold-free
instant (`OBurstInv`, `Reflect.lean:12695`), no non-`.place` arm can set the flag, and the
unserved closing vanish is a `.fail` (`:9392-9396`) rather than a write. -/

/-- The five checker fields the opening ledger is read from. `OMenuFields`
(`Reflect.lean:19232`) is this plus `oDeliv` and the held guard, and those two are the
fields a scaffold-FREE interval does not freeze. -/
def OLedgerFields (r r' : OSt) : Prop :=
  oBuilt r' = oBuilt r ∧ oBegun r' = oBegun r ∧ oPending r' = oPending r ∧
    oWindow r' = oWindow r ∧ oAnchor r' = oAnchor r

theorem OLedgerFields.rfl' (r : OSt) : OLedgerFields r r := ⟨rfl, rfl, rfl, rfl, rfl⟩

theorem OLedgerFields.trans {r r' r'' : OSt} (h : OLedgerFields r r')
    (h' : OLedgerFields r' r'') : OLedgerFields r r'' :=
  ⟨h'.1.trans h.1, h'.2.1.trans h.2.1, h'.2.2.1.trans h.2.2.1,
    h'.2.2.2.1.trans h.2.2.2.1, h'.2.2.2.2.trans h.2.2.2.2⟩

theorem OLedgerFields.symm {r r' : OSt} (h : OLedgerFields r r') : OLedgerFields r' r :=
  ⟨h.1.symm, h.2.1.symm, h.2.2.1.symm, h.2.2.2.1.symm, h.2.2.2.2.symm⟩

theorem OLedgerFields.of_menu {r r' : OSt} (h : OMenuFields r r') : OLedgerFields r r' :=
  ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1, h.2.2.2.2.1⟩

/-- **The prologue is transparent to the ledger.** `obody`'s scaffold-free preamble — the
no-strand guard and the two delivery discharges (`Reflect.lean:9661-9694`,
`:9634-9659`) — either rejects outright or hands `oarms` a state that differs from its
input in `oHeld`/`oDeliv` alone. So every arm-level frame lemma in `Reflect.lean` applies
to `obody` unchanged, which is what lets the carry below be an `oarms` argument. -/
theorem obody_arms_of_yield {t : Conformance.Trace} {step : Conformance.TStep} {r r' : OSt}
    (h : obody t step r = .yield r') :
    ∃ r₀ : OSt, oarms t step r₀ = .yield r' ∧
      oBuilt r₀ = oBuilt r ∧ oBegun r₀ = oBegun r ∧ oPending r₀ = oPending r ∧
      oWindow r₀ = oWindow r ∧ oAnchor r₀ = oAnchor r ∧ oBurst r₀ = oBurst r ∧
      oScaf r₀ = oScaf r := by
  simp only [obody, obodyDeliv, oFail] at h
  repeat' split at h
  all_goals first
    | injection h
    | exact ⟨_, h, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- The scaffold arm keeps the ledger, and the burst it may OPEN is unserved by
construction (`Reflect.lean:9481`). -/
theorem oarms_scaffold_unserved {t : Conformance.Trace} {b pes : C3} {f pey : Int}
    {cert : Conformance.Cert} {r r' : OSt}
    (huns : Conformance.burstServed (oBurst r) = none)
    (h : oarms t (.scaffold b f pes pey cert) r = .yield r') :
    Conformance.burstServed (oBurst r') = none := by
  simp only [oarms, oFail] at h
  repeat' split at h
  all_goals first
    | (injection h with h; subst h; first | rfl | exact huns)
    | injection h

/-- **The vanishing arm, with the flag down.** With no serve inside it, the burst-closing
`.unscaffold` cannot reach the re-basing branch: the checker rejects a burst that breaks
its cells without placing its block (`Reflect.lean:9392-9396`), so the surviving branches
all carry the tracked pair through. -/
theorem oarms_unscaffold_ledger {t : Conformance.Trace} {c : C3} {r r' : OSt}
    (huns : Conformance.burstServed (oBurst r) = none)
    (h : oarms t (.unscaffold c) r = .yield r') :
    OLedgerFields r r' ∧ Conformance.burstServed (oBurst r') = none := by
  have hb : oBurst r = none ∨ ∃ bt, oBurst r = some (bt, false) := by
    cases hh : oBurst r with
    | none => exact Or.inl rfl
    | some x =>
      obtain ⟨bt, bs⟩ := x
      cases bs with
      | false => exact Or.inr ⟨bt, rfl⟩
      | true => rw [hh] at huns; exact absurd huns (by simp [Conformance.burstServed])
  rcases hb with hb | ⟨bt, hb⟩ <;>
    · simp only [oarms, oFail, hb] at h
      repeat' split at h
      all_goals first
        | (injection h with h; subst h; exact ⟨⟨rfl, rfl, rfl, rfl, rfl⟩, rfl⟩)
        | injection h

/-- **One non-`.place` step of the order pass, on the ledger.** -/
theorem obody_ledger_of_noPlace {t : Conformance.Trace} {step : Conformance.TStep}
    {r r' : OSt} (huns : Conformance.burstServed (oBurst r) = none)
    (hnp : ∀ p f pes pey cert, step ≠ Conformance.TStep.place p f pes pey cert)
    (h : obody t step r = .yield r') :
    OLedgerFields r r' ∧ Conformance.burstServed (oBurst r') = none := by
  obtain ⟨r₀, harm, hbu, hbe, hpe, hwi, han, hbr, -⟩ := obody_arms_of_yield h
  have huns₀ : Conformance.burstServed (oBurst r₀) = none := by rw [hbr]; exact huns
  have hcong : ∀ {ρ : OSt}, OLedgerFields r₀ ρ → OLedgerFields r ρ := by
    rintro ρ ⟨h1, h2, h3, h4, h5⟩
    exact ⟨h1.trans hbu, h2.trans hbe, h3.trans hpe, h4.trans hwi, h5.trans han⟩
  cases step with
  | walk c =>
    have hv : (oarms t (.walk c) r₀).value = r' := by rw [harm]; rfl
    exact ⟨hcong (OLedgerFields.of_menu (oarms_walk_frozen harm)),
      by rw [← hv, oarms_walk_burst]; exact huns₀⟩
  | ret c d =>
    have hv : (oarms t (.ret c d) r₀).value = r' := by rw [harm]; rfl
    exact ⟨hcong (OLedgerFields.of_menu (oarms_ret_frozen harm)),
      by rw [← hv, oarms_ret_burst]; exact huns₀⟩
  | pillarChoice tg nm fo ce =>
    have hv : (oarms t (.pillarChoice tg nm fo ce) r₀).value = r' := by rw [harm]; rfl
    exact ⟨hcong (OLedgerFields.of_menu (oarms_pillarChoice_frozen harm)),
      by rw [← hv, oarms_pillarChoice_burst]; exact huns₀⟩
  | pillarAbandon tg ce =>
    have hv : (oarms t (.pillarAbandon tg ce) r₀).value = r' := by rw [harm]; rfl
    exact ⟨hcong (OLedgerFields.of_menu (oarms_pillarAbandon_frozen harm)),
      by rw [← hv, oarms_pillarAbandon_burst]; exact huns₀⟩
  | scaffold b f pes pey cert =>
    exact ⟨hcong (OLedgerFields.of_menu (oarms_scaffold_frozen harm)),
      oarms_scaffold_unserved huns₀ harm⟩
  | unscaffold c =>
    obtain ⟨hled, hu⟩ := oarms_unscaffold_ledger huns₀ harm
    exact ⟨hcong hled, hu⟩
  | place p f pes pey cert => exact absurd rfl (hnp p f pes pey cert)

/-- **The carry, along a place-free stretch.** Neither the pending list nor the tracked
window/anchor pair moves between two instants of an accepted trace that no placement
separates. This is the piece nothing in `Reflect.lean` exports, and it is what identifies
act `k - 1`'s closing ledger with act `k`'s opening one. -/
theorem oledger_frozen_of_noPlace {t : Conformance.Trace} :
    ∀ (l sfx : List Conformance.TStep) (r : OSt),
      (∃ y k m, otail t (stepRun (obody t) (l ++ sfx) r) = .pass y k m) →
      (∀ s ∈ l, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      Conformance.burstServed (oBurst r) = none →
      OLedgerFields r (stepRun (obody t) l r) ∧
        Conformance.burstServed (oBurst (stepRun (obody t) l r)) = none := by
  intro l
  induction l with
  | nil => intro sfx r _ _ hu; exact ⟨OLedgerFields.rfl' r, hu⟩
  | cons a l' ih =>
    intro sfx r hacc hnp hu
    simp only [List.cons_append, stepRun] at hacc ⊢
    cases hg : obody t a r with
    | done c' => rw [hg] at hacc; exact absurd hacc (obody_done_not_pass t a r c' hg)
    | yield r₁ =>
      rw [hg] at hacc
      obtain ⟨hstep, hu₁⟩ := obody_ledger_of_noPlace hu
        (fun p f pes pey cert hc => hnp a List.mem_cons_self p f pes pey cert hc) hg
      obtain ⟨hrest, hurest⟩ :=
        ih sfx r₁ hacc (fun s hs => hnp s (List.mem_cons_of_mem _ hs)) hu₁
      exact ⟨hstep.trans hrest, hurest⟩

/-- **The carry, at a prefix of an accepted trace.** The scaffold-free premise is only used
to start the served flag down (`OBurstInv`), so the stretch itself may raise and drop as
much scaffolding as it likes — what it may not contain is a `.place`. -/
theorem oledger_frozen_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    ∀ (pre l sfx : List Conformance.TStep),
      t.steps.toList = pre ++ l ++ sfx →
      (∀ s ∈ l, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      (oScaf (stepRun (obody t) pre (oinit t))).isEmpty = true →
      OLedgerFields (stepRun (obody t) pre (oinit t))
        (stepRun (obody t) (pre ++ l) (oinit t)) := by
  obtain ⟨-, htail⟩ := orderReplay_pass hterr h
  intro pre l sfx hts hnp hscaf
  have hfull : (t.steps.push (Conformance.TStep.walk t.start)).toList
      = pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start])) := by
    rw [Array.toList_push, hts]; simp
  rw [hfull] at htail
  have hacc : ∃ y kk mm, otail t (stepRun (obody t)
      (pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start]))) (oinit t)) = .pass y kk mm :=
    ⟨x, k, n, htail⟩
  have hsplit := stepRun_split_of_accept (obody_done_not_pass t) pre
    (l ++ (sfx ++ [Conformance.TStep.walk t.start]))
    (pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start]))) (oinit t) rfl hacc
  have hacc' : ∃ y kk mm, otail t (stepRun (obody t)
      (l ++ (sfx ++ [Conformance.TStep.walk t.start]))
      (stepRun (obody t) pre (oinit t))) = .pass y kk mm := by
    rw [← hsplit]; exact hacc
  have hinv : OBurstInv (stepRun (obody t) pre (oinit t)) :=
    oburstInv_prefix pre (l ++ (sfx ++ [Conformance.TStep.walk t.start])) (oinit t)
      (oburstInv_init t) hacc
  have huns : Conformance.burstServed (oBurst (stepRun (obody t) pre (oinit t))) = none := by
    rw [hinv.1 hscaf]; rfl
  have hsplit₂ := stepRun_split_of_accept' (obody_done_not_pass t) pre l
    (sfx ++ [Conformance.TStep.walk t.start])
    (pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start]))) (oinit t) (by simp) hacc
  rw [hsplit₂]
  exact (oledger_frozen_of_noPlace l (sfx ++ [Conformance.TStep.walk t.start])
    (stepRun (obody t) pre (oinit t)) hacc' hnp huns).1

/-! ### The unconditional half of the carry

The tracked window and anchor need the served flag down, and that is what confines
`OLedgerFields` to stretches whose bursts do not close. The built/begun/pending triple
needs nothing at all: `.unscaffold` carries it through at every scaffold level
(`oarms_unscaffold_slots`, `Reflect.lean:19302`), served or not. That is the leg the
induction spends over act `k - 1`'s CLOSING tail, where the flag is up by construction and
`OLedgerFields` is unavailable — and it is exactly the leg that identifies the item's own
`remaining'` (`(oPending rP').map (TofOf (oW t))`) with act `k`'s opening pending list. -/

/-- The three checker fields no arm but `.place` writes, at any scaffold level. -/
def OStockFields (r r' : OSt) : Prop :=
  oBuilt r' = oBuilt r ∧ oBegun r' = oBegun r ∧ oPending r' = oPending r

theorem OStockFields.rfl' (r : OSt) : OStockFields r r := ⟨rfl, rfl, rfl⟩

theorem OStockFields.trans {r r' r'' : OSt} (h : OStockFields r r')
    (h' : OStockFields r' r'') : OStockFields r r'' :=
  ⟨h'.1.trans h.1, h'.2.1.trans h.2.1, h'.2.2.trans h.2.2⟩

theorem OStockFields.of_ledger {r r' : OSt} (h : OLedgerFields r r') : OStockFields r r' :=
  ⟨h.1, h.2.1, h.2.2.1⟩

theorem obody_stock_of_noPlace {t : Conformance.Trace} {step : Conformance.TStep}
    {r r' : OSt}
    (hnp : ∀ p f pes pey cert, step ≠ Conformance.TStep.place p f pes pey cert)
    (h : obody t step r = .yield r') : OStockFields r r' := by
  obtain ⟨r₀, harm, hbu, hbe, hpe, -, -, -, -⟩ := obody_arms_of_yield h
  have hcong : ∀ {ρ : OSt}, OStockFields r₀ ρ → OStockFields r ρ := by
    rintro ρ ⟨h1, h2, h3⟩
    exact ⟨h1.trans hbu, h2.trans hbe, h3.trans hpe⟩
  cases step with
  | walk c => exact hcong (OStockFields.of_ledger (.of_menu (oarms_walk_frozen harm)))
  | ret c d => exact hcong (OStockFields.of_ledger (.of_menu (oarms_ret_frozen harm)))
  | pillarChoice tg nm fo ce =>
    exact hcong (OStockFields.of_ledger (.of_menu (oarms_pillarChoice_frozen harm)))
  | pillarAbandon tg ce =>
    exact hcong (OStockFields.of_ledger (.of_menu (oarms_pillarAbandon_frozen harm)))
  | scaffold b f pes pey cert =>
    exact hcong (OStockFields.of_ledger (.of_menu (oarms_scaffold_frozen harm)))
  | unscaffold c =>
    obtain ⟨h1, h2, h3, -, -⟩ := oarms_unscaffold_slots harm
    exact hcong ⟨h1, h2, h3⟩
  | place p f pes pey cert => exact absurd rfl (hnp p f pes pey cert)

theorem ostock_frozen_of_noPlace {t : Conformance.Trace} :
    ∀ (l sfx : List Conformance.TStep) (r : OSt),
      (∃ y k m, otail t (stepRun (obody t) (l ++ sfx) r) = .pass y k m) →
      (∀ s ∈ l, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      OStockFields r (stepRun (obody t) l r) := by
  intro l
  induction l with
  | nil => intro sfx r _ _; exact OStockFields.rfl' r
  | cons a l' ih =>
    intro sfx r hacc hnp
    simp only [List.cons_append, stepRun] at hacc ⊢
    cases hg : obody t a r with
    | done c' => rw [hg] at hacc; exact absurd hacc (obody_done_not_pass t a r c' hg)
    | yield r₁ =>
      rw [hg] at hacc
      exact (obody_stock_of_noPlace
        (fun p f pes pey cert hc => hnp a List.mem_cons_self p f pes pey cert hc) hg).trans
        (ih sfx r₁ hacc (fun s hs => hnp s (List.mem_cons_of_mem _ hs)))

/-- **The unconditional carry, at a prefix of an accepted trace.** No scaffold hypothesis
anywhere: the stretch may open a burst, serve nothing in it and close it again, and the
pending list still does not move. -/
theorem ostock_frozen_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    ∀ (pre l sfx : List Conformance.TStep),
      t.steps.toList = pre ++ l ++ sfx →
      (∀ s ∈ l, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      OStockFields (stepRun (obody t) pre (oinit t))
        (stepRun (obody t) (pre ++ l) (oinit t)) := by
  obtain ⟨-, htail⟩ := orderReplay_pass hterr h
  intro pre l sfx hts hnp
  have hfull : (t.steps.push (Conformance.TStep.walk t.start)).toList
      = pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start])) := by
    rw [Array.toList_push, hts]; simp
  rw [hfull] at htail
  have hacc : ∃ y kk mm, otail t (stepRun (obody t)
      (pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start]))) (oinit t)) = .pass y kk mm :=
    ⟨x, k, n, htail⟩
  have hsplit := stepRun_split_of_accept (obody_done_not_pass t) pre
    (l ++ (sfx ++ [Conformance.TStep.walk t.start]))
    (pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start]))) (oinit t) rfl hacc
  have hacc' : ∃ y kk mm, otail t (stepRun (obody t)
      (l ++ (sfx ++ [Conformance.TStep.walk t.start]))
      (stepRun (obody t) pre (oinit t))) = .pass y kk mm := by
    rw [← hsplit]; exact hacc
  have hsplit₂ := stepRun_split_of_accept' (obody_done_not_pass t) pre l
    (sfx ++ [Conformance.TStep.walk t.start])
    (pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start]))) (oinit t) (by simp) hacc
  rw [hsplit₂]
  exact ostock_frozen_of_noPlace l (sfx ++ [Conformance.TStep.walk t.start])
    (stepRun (obody t) pre (oinit t)) hacc' hnp

/-- **The carry, between two scaffold-free instants, in whichever order they come.** The
induction relates act `k - 1`'s CLOSING prefix to act `k`'s OPENING prefix, and nothing
orders those two: `preO` is the instant act `k`'s span opens at, which may sit inside act
`k - 1`'s own closing tail (`mid₁`) as easily as after it. Both are prefixes of one list,
so one extends the other; the stretch between them carries no `.place` either way, and
`OLedgerFields` is a conjunction of equalities, so the direction costs a `.symm`. -/
theorem oledger_between_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    ∀ (P₁ P₂ D sfx : List Conformance.TStep),
      ((P₁ ++ D = P₂ ∧ t.steps.toList = P₂ ++ sfx) ∨
        (P₂ ++ D = P₁ ∧ t.steps.toList = P₁ ++ sfx)) →
      (∀ s ∈ D, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      (oScaf (stepRun (obody t) P₁ (oinit t))).isEmpty = true →
      (oScaf (stepRun (obody t) P₂ (oinit t))).isEmpty = true →
      OLedgerFields (stepRun (obody t) P₁ (oinit t))
        (stepRun (obody t) P₂ (oinit t)) := by
  intro P₁ P₂ D sfx hord hnp hs₁ hs₂
  rcases hord with ⟨hcat, hts⟩ | ⟨hcat, hts⟩
  · have := oledger_frozen_of_pass hterr h P₁ D sfx (by rw [hts, hcat]) hnp hs₁
    rwa [hcat] at this
  · have := oledger_frozen_of_pass hterr h P₂ D sfx (by rw [hts, hcat]) hnp hs₂
    rw [hcat] at this
    exact this.symm

/-- **The previous act, located.** A list of steps either holds no placement at all — the
seed's case, where the act about to run is the trace's first and the model world is still
empty — or splits at its LAST one, and everything after that split is placement-free. This
is the recursion's own case analysis: `replay_menu_folded_of_pass` applies at the placement
the split names, and `oledger_between_of_pass` spans the tail. -/
theorem last_place_split :
    ∀ (L : List Conformance.TStep),
      (∀ s ∈ L, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) ∨
      ∃ (pre post : List Conformance.TStep) (p pes : C3) (f pey : Int)
        (cert : Conformance.Cert),
        L = pre ++ Conformance.TStep.place p f pes pey cert :: post ∧
        (∀ s ∈ post, ∀ p' f' pes' pey' cert',
          s ≠ Conformance.TStep.place p' f' pes' pey' cert') := by
  classical
  intro L
  induction L with
  | nil => exact Or.inl (fun s hs => absurd hs List.not_mem_nil)
  | cons a L' ih =>
    rcases ih with hno | ⟨pre, post, p, pes, f, pey, cert, hL, hpost⟩
    · by_cases hp : ∃ (p pes : C3) (f pey : Int) (cert : Conformance.Cert),
          a = Conformance.TStep.place p f pes pey cert
      · obtain ⟨p, pes, f, pey, cert, rfl⟩ := hp
        exact Or.inr ⟨[], L', p, pes, f, pey, cert, rfl, hno⟩
      · refine Or.inl (fun s hs p' f' pes' pey' cert' hc => ?_)
        rcases List.mem_cons.mp hs with rfl | hs'
        · exact hp ⟨p', pes', f', pey', cert', hc⟩
        · exact hno s hs' p' f' pes' pey' cert' hc
    · exact Or.inr ⟨a :: pre, post, p, pes, f, pey, cert, by rw [hL]; rfl, hpost⟩

/-- **`WinOf` commutes with the checker's window step.** The re-based window the checker
writes is the placed cell consed onto its own plane's survivors (`Reflect.lean:9272` at a
scaffold-free serve, `:9404` at a burst's closing vanish); rendering that list gives the
model's `windowStep` at the rendered block ON THE NOSE, because `toPos` preserves `y` and
so the checker's `==` filter and the model's `=` filter are the same test.

`windowStep_of_oWindow` (`Reflect.lean:17524`) exports the `⊆` half only, and containment
is the WRONG direction for the ledger: `deliv`'s `DeliveredB Ext schematic σ certY W …`
reads `W` positively, so a smaller window makes the obligation strictly harder. -/
theorem winOf_windowStep (win : List C3) (p : C3) :
    WinOf (p :: win.filter (fun q => q.y == p.y)) = windowStep (WinOf win) (toPos p) := by
  have hmem : ∀ (L : List C3) (z : Pos), z ∈ WinOf L ↔ ∃ c ∈ L, toPos c = z := by
    intro L z; simp [WinOf]
  refine Finset.ext (fun z => ?_)
  rw [hmem]
  constructor
  · rintro ⟨c, hc, rfl⟩
    rcases List.mem_cons.mp hc with rfl | hc'
    · exact mem_windowStep_self
    · obtain ⟨hcw, hcy⟩ := List.mem_filter.mp hc'
      refine Finset.mem_insert_of_mem (Finset.mem_filter.mpr
        ⟨(hmem win (toPos c)).mpr ⟨c, hcw, rfl⟩, ?_⟩)
      change c.y = p.y
      simpa using hcy
  · intro hz
    rcases Finset.mem_insert.mp hz with rfl | hz'
    · exact ⟨p, List.mem_cons_self, rfl⟩
    · obtain ⟨hzw, hzy⟩ := Finset.mem_filter.mp hz'
      obtain ⟨c, hc, rfl⟩ := (hmem win z).mp hzw
      exact ⟨c, List.mem_cons_of_mem _ (List.mem_filter.mpr ⟨hc, by simpa using hzy⟩), rfl⟩

/-- **The checker's braidOk-keyed anchor rule, rendered.** The checker writes the same rule
at three sites — the scaffold-free serve (`OPlaceDossier`'s last clause,
`Reflect.lean:16440`), the burst's closing vanish (`oarms_unscaffold_window`, `:19316`),
and the `_of_pass` export of the latter (`replay_burst_window_of_pass` clause (C),
`Reflect.lean:21417-21420`) — and all three spell it on the SHIFTED cell. This renders any
of them into the model's pair, at a trace whose shift is zero. -/
theorem winOf_of_anchorRule {t : Conformance.Trace} {b : C3} {rO rC : OSt}
    (hsh : oShift t = 0)
    (hrule : (oAnchor rC = (oSh t b).y + 1 ∧
        oWindow rC = oSh t b :: (oWindow rO).filter (fun q => q.y == (oSh t b).y)) ∨
      (oAnchor rC = oAnchor rO ∧ oWindow rC = oWindow rO)) :
    (oAnchor rC = (toPos b).y + 1 ∧
        WinOf (oWindow rC) = windowStep (WinOf (oWindow rO)) (toPos b)) ∨
      (oAnchor rC = oAnchor rO ∧ WinOf (oWindow rC) = WinOf (oWindow rO)) := by
  have hps : oSh t b = b := oSh_id hsh b
  rcases hrule with ⟨ha, hw⟩ | ⟨ha, hw⟩
  · exact Or.inl ⟨by rw [ha, hps]; rfl, by rw [hw, hps]; exact winOf_windowStep _ _⟩
  · exact Or.inr ⟨ha, by rw [hw]⟩

/-- **The window write at a scaffold-free serve, rendered.** `OPlaceDossier`
(`Reflect.lean:16440`) states the checker's own routing; this is that clause read through
`WinOf`, which is the form `BraidSched.step`'s output pair is in. -/
theorem winOf_of_placeDossier {t : Conformance.Trace} {p pes : C3} {f pey : Int}
    {i : Nat} {begun : Std.HashSet Nat} {r r' : OSt} (hsh : oShift t = 0)
    (hd : OPlaceDossier t p pes f pey i begun r r') :
    (oAnchor r' = (toPos p).y + 1 ∧
        WinOf (oWindow r') = windowStep (WinOf (oWindow r)) (toPos p)) ∨
      (oAnchor r' = oAnchor r ∧ WinOf (oWindow r') = WinOf (oWindow r)) := by
  refine winOf_of_anchorRule hsh ?_
  rcases hd.2.2.2.2 with ⟨-, ha, hw⟩ | ⟨-, ha, hw⟩
  · exact Or.inl ⟨ha, hw⟩
  · exact Or.inr ⟨ha, hw⟩

/-- **The window write at a burst's closing vanish, rendered.** The mid-burst serve rides
its tracked pair through untouched (`oPlaceCommit_braid_ne`, `Reflect.lean:19427`) and the
closing `.unscaffold` applies the same routing at the act's closing state
(`oarms_unscaffold_window`, `:19316`); so for a bursted act this is where the model's
`windowStep` lands. -/
theorem winOf_of_unscaffold {t : Conformance.Trace} {c bt : C3} {ib : Nat} {r r' : OSt}
    (h : oarms t (.unscaffold c) r = .yield r')
    (hemp : ((oScaf r).erase (oSh t c)).isEmpty = true)
    (hb : oBurst r = some (bt, true))
    (hib : (oW t).sliceOf.get? bt = some ib) :
    (oAnchor r' = (toPos bt).y + 1 ∧
        WinOf (oWindow r') = windowStep (WinOf (oWindow r)) (toPos bt)) ∨
      (oAnchor r' = oAnchor r ∧ WinOf (oWindow r') = WinOf (oWindow r)) := by
  rcases oarms_unscaffold_window h hemp hb hib with ⟨-, ha, hw⟩ | ⟨-, ha, hw⟩
  · exact Or.inl ⟨ha, by rw [hw]; exact winOf_windowStep _ _⟩
  · exact Or.inr ⟨ha, by rw [hw]⟩

/-! ## SEED: the schedule at the pristine world

The trace's first act opens at a state with nothing built and nothing standing. That is
NOT `BraidSched.init`'s state: `init` (`Braid.lean:15749`) concludes a
`ReachableBraidSched` at `σ₁`, the state reached AFTER the strategy walks in and places
its own pristine first block (`:15763-15767`), which no instant of the trace visits. What
the seed needs is the schedule one step earlier, and at the empty world most of it is
vacuous — nothing is `Begun`, so `psound`, `begunGates`, `opensTops`, `javaGatesInv` and
`braidLe` have no instances, and nothing stands, so `grounded`, `committed` and `owedLive`
are the scaffold-free driver's own vacuities.

Three fields are not vacuous, and each is cheaper here than in `init`'s preamble:

* the exterior `Escape` — at `built = ∅` every column is open at every non-negative plane,
  so the exit is a straight ray east past the schematic's own bound and needs no
  `Ext start.col` hypothesis at all (`init` takes one; acceptance does not supply it);
* `sep` — `ReserveUntouched` collapses because `¬ Begun σ E` is free, so the reserve's
  first arm is just "some ring block has a schematic cell under its plus", and its failure
  is `no_direct_support_seeded`'s hypothesis on the nose;
* `deliv` and the three `ResidentCert` population arms — all four take a
  `Gates schematic ∅ T` slice, which is a slice with no schematic gate at all, and
  `ground_shape` (`Progress.lean:6162`) serves exactly those off the terrain at
  `approachY = lvl T ≤ 1`.

The planes are free: `BraidSched.step` takes the schedule's `certY₀` and the item's
`certY` as independent parameters (`Braid.lean:4993`, `:5000-5001`) and returns the
item's, so the seed may pick its own. It picks `atop = σ.feet.y` and `certY = σ.feet.y + 1`,
and `stanceOK` at the empty world pins `σ.feet.y = 0` (the footing must be the terrain
plane and the feet cell must not be), so `certY = 1` clears every `ground_shape` approach.
-/

/-- **Every column escapes at the pristine world.** With nothing built, every column is
open at every non-negative plane, so the exit is the straight ray east past the
schematic's own `x` bound — the same construction `flood_of_ray` (`Progress.lean:6714`)
runs for the band flood, at the `Escape` relation instead. -/
theorem escape_of_empty_built {schematic : Finset Pos} {σ : State} (hb : σ.built = ∅)
    {y : ℤ} (hy : 0 ≤ y) (c : ℤ × ℤ) : Escape (extOf schematic) σ y c := by
  classical
  have hopen : ∀ cc : ℤ × ℤ, openCol σ y cc := fun cc =>
    ⟨hy, by rw [hb]; exact Finset.notMem_empty _,
      by rw [hb]; exact Finset.notMem_empty _⟩
  obtain ⟨T, hT⟩ : ∃ T : ℕ, ∀ p ∈ schematic, p.x < c.1 + T := by
    by_cases hne : schematic.Nonempty
    · obtain ⟨b, hbmem, hmax⟩ := schematic.exists_max_image Pos.x hne
      refine ⟨(b.x - c.1).toNat + 1, fun p hp => ?_⟩
      have h1 := hmax p hp
      have h2 : b.x - c.1 ≤ ((b.x - c.1).toNat : ℤ) := Int.self_le_toNat _
      push_cast
      omega
    · exact ⟨1, fun p hp => absurd ⟨p, hp⟩ hne⟩
  suffices h : ∀ k : ℕ, k ≤ T →
      Escape (extOf schematic) σ y (c.1 + (T - k : ℕ), c.2) by
    have := h T le_rfl
    simpa using this
  intro k
  induction k with
  | zero =>
    intro _
    refine .ext (Or.inr (Or.inl fun q hq => ?_)) (hopen _)
    have h1 := hT q hq
    change q.x < c.1 + ((T - 0 : ℕ) : ℤ)
    have h2 : ((T - 0 : ℕ) : ℤ) = (T : ℤ) := by simp
    omega
  | succ n ih =>
    intro hk
    have hstep : colAdj (c.1 + ((T - n : ℕ) : ℤ), c.2)
        (c.1 + ((T - (n + 1) : ℕ) : ℤ), c.2) := by
      refine ⟨(-1, 0), by simp [dirs], ?_⟩
      apply Prod.ext
      · simp only
        omega
      · simp
    exact .step (ih (by omega)) hstep (hopen _)

/-- **The pristine stance is on the ground.** At the empty world the only solid cells are
the terrain half-space, so a standable stance has its footing at `y = -1` and its own cell
at `y = 0`. This is what makes the seed's planes concrete: the render supplies `stanceOK`
at every instant of an accepted trace, and at the trace's first instant it therefore
supplies `feet.y = 0`. -/
theorem feet_y_zero_of_stance {f : Pos} (h : stanceOK (⟨∅, ∅, f⟩ : State) f) : f.y = 0 := by
  obtain ⟨h1, h2, -⟩ := h
  have hge : ¬ (f.y < 0) := fun hc => h2 (Or.inl hc)
  rcases h1 with h1 | h1 | h1
  · simp only [Pos.down_y] at h1
    omega
  · exact absurd h1 (Finset.notMem_empty _)
  · exact absurd h1 (Finset.notMem_empty _)

/-- **The seed.** A full `BraidSched` at the trace's pristine opening state, with every
slice still pending, the window empty, the anchor at the feet and the certified plane one
above them.

`remaining` is left general — the checker's rendered pending list at `oinit`, which is a
permutation of `theSlices` rather than that list itself — and is asked only for what every
field reads: it lists slices, it lists them all, and it is pairwise disjoint. -/
theorem braidSched_seed {schematic : Finset Pos} {slices remaining : List (Finset Pos)}
    {f : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hcovS : ∀ q ∈ schematic, ∃ S ∈ slices, q ∈ S)
    (hrsub : ∀ U ∈ remaining, U ∈ slices)
    (hrall : ∀ S ∈ slices, S ∈ remaining)
    (hrdisj : remaining.Pairwise (fun A B => Disjoint A B))
    (hstance : stanceOK (⟨∅, ∅, f⟩ : State) f) :
    BraidSched (extOf schematic) schematic slices remaining ∅ f.y (f.y + 1)
      (⟨∅, ∅, f⟩ : State) (fun _ => ∅) := by
  classical
  have hfy : f.y = 0 := feet_y_zero_of_stance hstance
  have hnobegun : ∀ U : Finset Pos, ¬ Begun (⟨∅, ∅, f⟩ : State) U := by
    rintro U ⟨q, -, hqb⟩
    exact absurd hqb (Finset.notMem_empty q)
  -- the ground serves every gateless slice, and at the empty world every gated slice IS
  -- gateless: `Gates schematic ∅ T` says no schematic cell sits in any of `T`'s gate boxes
  have hserve : ∀ T ∈ remaining, Gates schematic (⟨∅, ∅, f⟩ : State).built T →
      DeliveredB (extOf schematic) schematic (⟨∅, ∅, f⟩ : State) (f.y + 1) ∅
        (T \ (⟨∅, ∅, f⟩ : State).built) := by
    intro T hT hg
    have hnogate : ∀ b ∈ T, ∀ q ∈ schematic, ¬ gateBox b q := fun b hb q hq hgb =>
      absurd (hg.1 b hb q hq hgb) (Finset.notMem_empty q)
    obtain ⟨hlvl1, b, hb, sh, hfit, hclean, happ, -⟩ :=
      ground_shape (σ := (⟨∅, ∅, f⟩ : State)) habove (Finset.empty_subset _) rfl
        (hgood T (hrsub T hT)) hnogate
    exact Or.inl ⟨b, Finset.mem_sdiff.mpr ⟨hb, Finset.notMem_empty b⟩, sh, hfit, hclean,
      by rw [happ]; omega⟩
  have hsep : ReserveUntouched (extOf schematic) schematic slices remaining
      (⟨∅, ∅, f⟩ : State) := by
    intro R hR hd
    have hRs : R ∈ slices := hrsub R hR
    by_cases hall : ∃ b' ∈ R, ∃ c, inPlus b' c ∧ c.down ∈ schematic
    · obtain ⟨b', hb', c, hplus, hcs⟩ := hall
      obtain ⟨E, hE, hsE⟩ := hcovS c.down hcs
      exact Or.inl ⟨b', hb', c, hplus, hcs, Finset.notMem_empty _, E, hrall E hE, hsE,
        hnobegun E⟩
    · push Not at hall
      refine Or.inr ?_
      obtain ⟨U₀, hU₀r, rr, dd, hp1, hU₀lev, -, -⟩ := hd
      have hU₀s : U₀ ∈ slices := hrsub U₀ hU₀r
      refine no_direct_support_seeded (hgood R hRs) (hconnS R hRs) hRs ?_ hp1 hall
      obtain ⟨u, hu⟩ := (hgood U₀ hU₀s).nonempty
      have h1 := hU₀lev u hu
      have h2 := habove u ((hgood U₀ hU₀s).sub u hu)
      omega
  have hescape : ResidentCert (extOf schematic) schematic slices remaining ∅ f.y
      (f.y + 1) (⟨∅, ∅, f⟩ : State) (f.y + 1) := by
    refine ⟨f, .refl, le_refl _, le_refl _, ?_, ?_, ?_,
      escape_of_empty_built rfl (by omega) f.col⟩
    · intro T hT hg
      intros
      exact Or.inl (hserve T hT hg)
    · intro T hT hg
      intros
      exact Or.inl (hserve T hT hg)
    · intro T hT hg
      intros
      exact Or.inl (hserve T hT hg)
  exact
    { inv := ⟨by rintro s (hs | hs) <;> exact absurd hs (Finset.notMem_empty s),
        fun p hp => absurd hp (Finset.notMem_empty p)⟩
      builtSub := Finset.empty_subset _
      grounded := fun c hc => absurd hc (Finset.notMem_empty c)
      cover := fun q hq _ => by
        obtain ⟨S, hS, hqS⟩ := hcovS q hq
        exact ⟨S, hrall S hS, hqS⟩
      pend := fun T hT => by
        obtain ⟨q, hq⟩ := (hgood T (hrsub T hT)).nonempty
        exact ⟨q, hq, Finset.notMem_empty q⟩
      rsub := hrsub
      rdisj := hrdisj
      full := fun S hS => Or.inl (hrall S hS)
      psound := fun W _ hbeg => absurd hbeg (hnobegun W)
      begunGates := fun T _ hbeg => absurd hbeg (hnobegun T)
      sep := hsep
      opensTops := fun T _ hbeg => absurd hbeg (hnobegun T)
      javaGatesInv := fun S _ hbeg => absurd hbeg (hnobegun S)
      Wsub := Finset.Subset.refl _
      Wlev := fun q hq => absurd hq (Finset.notMem_empty q)
      braidLe := fun T _ hbeg => absurd hbeg (hnobegun T)
      certLe := by omega
      feetOK := hstance
      escape := hescape
      deliv := fun T hT hg => Or.inl (hserve T hT hg)
      committed := by intro hne; exact absurd hne (by simp)
      owedLive := by intro T hne; exact absurd hne (by simp) }

/-- **The seed is not vacuous**, at exactly the data the thread instantiates it with: the
computed slices of any schematic that passes the terrain check, taken whole as the pending
list, with the player on the ground plane. The standing rule (a statement is recorded as a
result only once a model of its hypotheses is exhibited) applies to the hypothesis SET
here, not to the conclusion — the conclusion is proved above. -/
theorem braidSched_seed_nonvacuous {schematic : Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hbottom : BottomSupported schematic (theSlices schematic)) :
    BraidSched (extOf schematic) schematic (theSlices schematic) (theSlices schematic)
      ∅ (0 : ℤ) (0 + 1 : ℤ) (⟨∅, ∅, ⟨0, 0, 0⟩⟩ : State) (fun _ => ∅) := by
  refine braidSched_seed (f := (⟨0, 0, 0⟩ : Pos)) habove
    (theSlices_good_of_bottom hbottom) theSlices_conn theSlices_cover
    (fun _ hU => hU) (fun _ hS => hS) theSlices_disj ⟨Or.inl ?_, ?_, ?_⟩
  · norm_num [Pos.down_y]
  · rintro (hs | hs | hs)
    · norm_num at hs
    · exact absurd hs (Finset.notMem_empty _)
    · exact absurd hs (Finset.notMem_empty _)
  · rintro (hs | hs | hs)
    · norm_num [Pos.up_y] at hs
    · exact absurd hs (Finset.notMem_empty _)
    · exact absurd hs (Finset.notMem_empty _)

/-! ## The prefixes, ordered: act `k - 1`'s two instants against act `k`'s opening

The induction hands act `k` three states of the order pass at once, and they are read at
three different prefixes of ONE list:

* `rP'` — act `k - 1`'s post-placement instant, `pre₁ ++ [place p₁]`, where the stock
  (built/begun/pending) takes its last write;
* `rC` — act `k - 1`'s CLOSING instant, `pre₁ ++ place p₁ :: mid₁₁`, scaffold-free, where a
  bursted act's tracked window/anchor pair takes its last write;
* `rO` — act `k`'s OPENING instant, `pre₁ ++ place p₁ :: post₁`, scaffold-free, the state
  the schedule is wanted at.

`post₁` is `last_place_split`'s place-free tail and `mid₁₁` is act `k - 1`'s own place-free
closing tail, so ALL THREE sit inside one place-free stretch after `place p₁` — but nothing
orders `rC` against `rO`, because `mid₁₁` and `post₁` are two independently-produced tails
of the same list. `List.prefix_or_prefix_of_prefix` supplies the comparison and the
difference lands inside whichever tail is longer, so it is place-free either way, which is
exactly the disjunction `oledger_between_of_pass` takes. -/

/-- **The carry, act `k - 1`'s two instants to act `k`'s opening.** The stock rides from the
placement itself (no scaffold hypothesis: `.unscaffold` carries built/begun/pending through
at every level), and the full ledger — window and anchor included — rides from the closing
instant, which is the one the served flag is down at. -/
theorem opening_carry_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    ∀ (pre₁ post₁ mid₁₁ post₁' sfx : List Conformance.TStep) (p₁ pes₁ : C3)
      (f₁ pey₁ : Int) (cert₁ : Conformance.Cert),
      t.steps.toList = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
        (mid₁₁ ++ post₁') →
      t.steps.toList = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
        (post₁ ++ sfx) →
      (∀ s ∈ mid₁₁, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      (∀ s ∈ post₁, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      (oScaf (stepRun (obody t) (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
        mid₁₁) (oinit t))).isEmpty = true →
      (oScaf (stepRun (obody t) (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
        post₁) (oinit t))).isEmpty = true →
      OStockFields
          (stepRun (obody t) (pre₁ ++ [Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁])
            (oinit t))
          (stepRun (obody t)
            (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: post₁) (oinit t)) ∧
        OLedgerFields
          (stepRun (obody t)
            (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: mid₁₁) (oinit t))
          (stepRun (obody t)
            (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: post₁) (oinit t)) := by
  intro pre₁ post₁ mid₁₁ post₁' sfx p₁ pes₁ f₁ pey₁ cert₁ hts₁ hts₂ hnpM hnpP hsC hsO
  -- the two tails run over the same steps, so one contains the other
  have htails : mid₁₁ ++ post₁' = post₁ ++ sfx := by
    have := hts₁.symm.trans hts₂
    have h2 := List.append_cancel_left this
    exact List.cons.inj h2 |>.2
  constructor
  · -- the stock, from the placement's own instant
    have hstock := ostock_frozen_of_pass hterr h
      (pre₁ ++ [Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁]) post₁ sfx
      (by rw [hts₂]; simp) hnpP
    rw [show (pre₁ ++ [Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁]) ++ post₁
        = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: post₁ from by simp]
      at hstock
    exact hstock
  · -- the ledger, from the closing instant, in whichever order the two tails come
    have hpM : mid₁₁ <+: mid₁₁ ++ post₁' := List.prefix_append _ _
    have hpP : post₁ <+: mid₁₁ ++ post₁' := by
      rw [htails]; exact List.prefix_append _ _
    rcases List.prefix_or_prefix_of_prefix hpM hpP with ⟨D, hD⟩ | ⟨D, hD⟩
    · refine oledger_between_of_pass hterr h
        (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: mid₁₁)
        (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: post₁) D sfx
        (Or.inl ⟨by rw [← hD]; simp, by rw [hts₂]; simp⟩) ?_ hsC hsO
      intro s hs
      exact hnpP s (by rw [← hD]; exact List.mem_append_right _ hs)
    · refine oledger_between_of_pass hterr h
        (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: mid₁₁)
        (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: post₁) D post₁'
        (Or.inr ⟨by rw [← hD]; simp, by rw [hts₁]; simp⟩) ?_ hsC hsO
      intro s hs
      exact hnpM s (by rw [← hD]; exact List.mem_append_right _ hs)

/-- **A prefix that runs past a split's LAST placement contains it.** `preO`'s complement
`mid₀` is place-free, so the split's placement cannot sit inside it: `preO` extends
`pre₁ ++ [place]`, and the split's tail is `preO`'s own remainder followed by `mid₀`. The
degenerate overhang (`preO = pre₁ ++ [place]` exactly) is the `D = []` instance; a proper
overhang is refuted by reversing the offending equation, which puts the placement at the
head of a sublist of `mid₀`. -/
theorem last_place_prefix :
    ∀ (preO mid₀ pre₁ post₁ : List Conformance.TStep) (p₁ pes₁ : C3) (f₁ pey₁ : Int)
      (cert₁ : Conformance.Cert),
      preO ++ mid₀ = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: post₁ →
      (∀ s ∈ mid₀, ∀ p' f' pes' pey' cert',
        s ≠ Conformance.TStep.place p' f' pes' pey' cert') →
      ∃ D, preO = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D ∧
        D ++ mid₀ = post₁ := by
  intro preO mid₀ pre₁ post₁ p₁ pes₁ f₁ pey₁ cert₁ hsp hnp
  have hsp' : preO ++ mid₀
      = (pre₁ ++ [Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁]) ++ post₁ := by
    rw [hsp]; simp
  rcases List.append_eq_append_iff.mp hsp' with ⟨a', ha, hb⟩ | ⟨D, ha, hb⟩
  · cases a' with
    | nil =>
      simp only [List.append_nil] at ha
      exact ⟨[], by rw [← ha], by simpa using hb⟩
    | cons c cs =>
      exfalso
      have har := congrArg List.reverse ha
      rw [List.reverse_append, List.reverse_append] at har
      cases hrev : (c :: cs).reverse with
      | nil => exact absurd hrev (by simp)
      | cons d ds =>
        rw [hrev] at har
        simp only [List.reverse_cons, List.reverse_nil, List.nil_append,
          List.cons_append] at har
        obtain ⟨hd, -⟩ := List.cons.inj har
        have hdm : d ∈ mid₀ := by
          rw [hb]
          exact List.mem_append_left _
            (List.mem_reverse.mp (by rw [hrev]; exact List.mem_cons_self))
        exact hnp d hdm p₁ f₁ pes₁ pey₁ cert₁ hd.symm
  · exact ⟨D, by rw [ha]; simp, hb.symm⟩

/-! ## ROUTE: the perch walks forward through the trace's own steps

The induction's one route obligation — from the stance the opening schedule is carried at,
the act's block is placeable — is a fact about the TRACE, not about the schedule: the
carried stance is the previous act's perch, the trace itself walks from that perch to the
act's opening (its closing tail and the inter-act steps), and the act's own span then
places the block. So the route is proved forward, through the trace's own steps, and the
conclusion is always the `PlacedRun` arm.

The alphabet argument that makes the inter-act interval renderable: it is `.place`-free by
the recursion's own split, and both its ends are scaffold-free. A `.scaffold` inside it
would open a burst that place-freeness forbids from serving — the served flag stays down
across non-`.place` steps (`obody_ledger_of_noPlace`) and the closing vanish with the flag
down is a `.fail` (`Reflect.lean:9392-9396`) — so the far end could not be scaffold-free
(`oscaf_nonempty_of_noPlace`). An `.unscaffold` inside it is refused by the MOVEMENT pass,
whose standing set renders the model's empty one (`mbody_unscaffold_contains` against
`MReplay.hscaf`). What remains is `.walk`s (checker-verified `Climb`s), `.ret`s (return maneuvers
`Justified` by `Maneuver` — `ret_events`) and the two pillar no-ops, which is exactly
`replay_events`' movement repertoire, composed by `replay_moves_run_of_pass`. -/

/-- The `.unscaffold` arm's first test, read off an accepted arm: the cell is a standing
scaffold of the movement pass. -/
theorem mbody_unscaffold_contains {minX maxX minZ maxZ : Int} {c : C3} {r r' : MSt}
    (h : mbody minX maxX minZ maxZ (.unscaffold c) r = .yield r') :
    (mScaf r).contains c = true := by
  simp only [mbody] at h
  (repeat' split at h) <;>
    first
      | exact bool_of_not_not (by assumption)
      | simp at h

/-- Global acceptance of the order pass, respelled at any spelling of the sentinel-closed
step list. -/
theorem oaccept_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    ∀ L : List Conformance.TStep,
      t.steps.toList ++ [Conformance.TStep.walk t.start] = L →
      ∃ y kk mm, otail t (stepRun (obody t) L (oinit t)) = .pass y kk mm := by
  obtain ⟨-, htail⟩ := orderReplay_pass hterr h
  intro L hL
  rw [← hL, ← Array.toList_push]
  exact ⟨x, k, n, htail⟩

/-- **A burst that has not served cannot close** — the per-step half. With the served flag
down, the closing vanish is a `.fail` (`Reflect.lean:9392-9396`), and every other accepted
arm keeps the scaffold set nonempty. -/
theorem obody_scaf_stays_of_unserved {t : Conformance.Trace} {step : Conformance.TStep}
    {r r' : OSt} (hinv : OBurstInv r)
    (huns : Conformance.burstServed (oBurst r) = none)
    (hne : (oScaf r).isEmpty = false) (h : obody t step r = .yield r') :
    (oScaf r').isEmpty = false := by
  cases hemp : (oScaf r').isEmpty with
  | false => rfl
  | true =>
    exfalso
    obtain ⟨c, rfl, herase⟩ := obody_scaf_shrink hne hemp h
    rw [obody_of_scaf_ne hne] at h
    have hsome : (oBurst r).isSome = true := hinv.2 hne
    cases hb : oBurst r with
    | none => rw [hb] at hsome; exact absurd hsome (by simp)
    | some pair =>
      obtain ⟨bt, bs⟩ := pair
      cases bs with
      | true =>
        rw [hb] at huns
        exact absurd huns (by simp [Conformance.burstServed])
      | false =>
        have hcond : ((oScaf r).erase (oSh t c)).isEmpty = true := by
          rw [← herase]; exact hemp
        simp only [oarms, oFail, hb] at h
        split at h
        · injection h
        · exact absurd hcond (by assumption)

/-- **A burst that has not served spans the whole place-free stretch.** The stretch may
break cells, but the one that would close the burst is refused with the flag down, so a
scaffolded, unserved instant stays scaffolded until a `.place`. -/
theorem oscaf_nonempty_of_noPlace {t : Conformance.Trace} :
    ∀ (l sfx : List Conformance.TStep) (r : OSt),
      OBurstInv r →
      (∃ y kk mm, otail t (stepRun (obody t) (l ++ sfx) r) = .pass y kk mm) →
      (∀ s ∈ l, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      Conformance.burstServed (oBurst r) = none →
      (oScaf r).isEmpty = false →
      (oScaf (stepRun (obody t) l r)).isEmpty = false := by
  intro l
  induction l with
  | nil => intro sfx r _ _ _ _ hne; exact hne
  | cons a l' ih =>
    intro sfx r hinv hacc hnp huns hne
    simp only [List.cons_append, stepRun] at hacc ⊢
    cases hg : obody t a r with
    | done c' => rw [hg] at hacc; exact absurd hacc (obody_done_not_pass t a r c' hg)
    | yield r₁ =>
      rw [hg] at hacc
      obtain ⟨-, huns₁⟩ := obody_ledger_of_noPlace huns
        (fun p f pes pey cert hc => hnp a List.mem_cons_self p f pes pey cert hc) hg
      exact ih sfx r₁ (obody_burstInv hinv hg) hacc
        (fun s hs => hnp s (List.mem_cons_of_mem _ hs)) huns₁
        (obody_scaf_stays_of_unserved hinv huns hne hg)

/-- A place-free, `.scaffold`-free stretch keeps the checker's scaffold set empty: the
movement arms carry it, a vanishing can only erase from it, and the two writers are
excluded. -/
theorem oscaf_empty_of_moves {t : Conformance.Trace} :
    ∀ (l sfx : List Conformance.TStep) (r : OSt),
      (∃ y kk mm, otail t (stepRun (obody t) (l ++ sfx) r) = .pass y kk mm) →
      (∀ s ∈ l, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      (∀ s ∈ l, ∀ b f pes pey cert, s ≠ Conformance.TStep.scaffold b f pes pey cert) →
      (oScaf r).isEmpty = true →
      (oScaf (stepRun (obody t) l r)).isEmpty = true := by
  intro l
  induction l with
  | nil => intro sfx r _ _ _ he; exact he
  | cons a l' ih =>
    intro sfx r hacc hnp hns he
    simp only [List.cons_append, stepRun] at hacc ⊢
    cases hg : obody t a r with
    | done c' => rw [hg] at hacc; exact absurd hacc (obody_done_not_pass t a r c' hg)
    | yield r₁ =>
      rw [hg] at hacc
      refine ih sfx r₁ hacc (fun s hs => hnp s (List.mem_cons_of_mem _ hs))
        (fun s hs => hns s (List.mem_cons_of_mem _ hs)) ?_
      cases a with
      | walk c => rw [(obody_walk_fields hg).2.1]; exact he
      | ret c d => rw [(obody_ret_fields hg).2.1]; exact he
      | pillarChoice tg nm fo ce => rw [(obody_pillarChoice_fields hg).2.1]; exact he
      | pillarAbandon tg ce => rw [(obody_pillarAbandon_fields hg).2.1]; exact he
      | unscaffold c =>
        rw [(obody_unscaffold_fields hg).2.1]
        exact isEmpty_erase_of_isEmpty _ he
      | place p f pes pey cert =>
        exact absurd rfl (hnp _ List.mem_cons_self p f pes pey cert)
      | scaffold b f pes pey cert =>
        exact absurd rfl (hns _ List.mem_cons_self b f pes pey cert)

/-- `oscaf_empty_of_moves` at a prefix of an accepted trace. -/
theorem oscaf_empty_of_moves_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (hterr : t.terrain.isEmpty = false) (h : Conformance.replay t = .pass x k n) :
    ∀ (pre l sfx : List Conformance.TStep),
      t.steps.toList = pre ++ l ++ sfx →
      (∀ s ∈ l, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      (∀ s ∈ l, ∀ b f pes pey cert, s ≠ Conformance.TStep.scaffold b f pes pey cert) →
      (oScaf (stepRun (obody t) pre (oinit t))).isEmpty = true →
      (oScaf (stepRun (obody t) (pre ++ l) (oinit t))).isEmpty = true := by
  intro pre l sfx hts hnp hns he
  have hacc := oaccept_of_pass hterr h
    (pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start]))) (by rw [hts]; simp)
  have hacc' : ∃ y kk mm, otail t (stepRun (obody t)
      (l ++ (sfx ++ [Conformance.TStep.walk t.start]))
      (stepRun (obody t) pre (oinit t))) = .pass y kk mm := by
    rw [← stepRun_split_of_accept (obody_done_not_pass t) pre
      (l ++ (sfx ++ [Conformance.TStep.walk t.start]))
      (pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start]))) (oinit t) rfl hacc]
    exact hacc
  rw [stepRun_split_of_accept' (obody_done_not_pass t) pre l
    (sfx ++ [Conformance.TStep.walk t.start])
    (pre ++ (l ++ (sfx ++ [Conformance.TStep.walk t.start]))) (oinit t) (by simp) hacc]
  exact oscaf_empty_of_moves l (sfx ++ [Conformance.TStep.walk t.start])
    (stepRun (obody t) pre (oinit t)) hacc' hnp hns he

/-- **One accepted movement step, rendered.** A `.walk`, a `.ret` or a pillar no-op of an
accepted trace is a blocky walk-run from the model state at its own prefix to the state it
leaves: the walk by `walkConnected_sound` through `climb_run_gen`, the return by
`ret_events` (one returnManeuver, `Justified` by the arm's own two `flatEscapes`), the no-ops by
the empty run — `replay_events`' three movement arms, at the state `replay_render` proves
the run visits. -/
theorem replay_move_step_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    ∀ (pre : List Conformance.TStep) (a : Conformance.TStep)
      (rest : List Conformance.TStep),
      t.steps.toList = pre ++ a :: rest →
      ((∃ c, a = Conformance.TStep.walk c) ∨ (∃ c d, a = Conformance.TStep.ret c d) ∨
        (∃ tg nm fo ce, a = Conformance.TStep.pillarChoice tg nm fo ce) ∨
        (∃ tg ce, a = Conformance.TStep.pillarAbandon tg ce)) →
      ∃ es, WalkRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
          (SchemOf t.blocks) (Inv (SchemOf t.blocks))
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre) es
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) (pre ++ [a])) ∧ blocky es := by
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  obtain ⟨hmr, hms⟩ := mreplay_of_ingest (ingestOk_of_pass h)
  have hpos : ∀ q ∈ t.blocks, 0 ≤ q.y := hpos_of_pass h
  obtain ⟨hmove, -⟩ := orderReplay_pass hterr h
  intro pre a rest hts hmv
  have hjren := replay_render hterr hpos (inv_of_empty_start rfl rfl) rfl hmr hms h pre
    (a :: rest) hts
  have hmacc : mtail (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
      (pre ++ (a :: rest)) (minit t)) = none := by
    rw [← hts, ← movementReplay_eq]
    exact hmove
  obtain ⟨b', hm⟩ := mbody_yield_of_acc (t := t)
    (mtail_suffix pre (a :: rest) (minit t) hmacc)
  have hord : OrderSide (SchemOf t.blocks) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre) a := by
    rcases hmv with ⟨c, rfl⟩ | ⟨c, d, rfl⟩ | ⟨tg, nm, fo, ce, rfl⟩ | ⟨tg, ce, rfl⟩ <;>
      trivial
  obtain ⟨es, hrun, hbl⟩ := replay_events (fun _ _ _ hI' hs => Inv.step hI' hs)
    hjren.2.2.2.2.2 hjren.1 hjren.2.1 hord (schemOf_nonneg hpos) hm
  refine ⟨es, ?_, hbl⟩
  rw [mrun_append]
  exact hrun

/-- **The movement leg.** A place-free stretch of an accepted trace whose two ends are
scaffold-free is movement-only, and renders as one blocky, walk-justified run between the
model states at its ends. See the section header for the alphabet argument that refuses
`.scaffold` and `.unscaffold` inside it. -/
theorem replay_moves_run_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    ∀ (l pre post : List Conformance.TStep),
      t.steps.toList = pre ++ l ++ post →
      (∀ s ∈ l, ∀ p f pes pey cert, s ≠ Conformance.TStep.place p f pes pey cert) →
      (oScaf (stepRun (obody t) pre (oinit t))).isEmpty = true →
      (oScaf (stepRun (obody t) (pre ++ l) (oinit t))).isEmpty = true →
      ∃ es, WalkRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
          (SchemOf t.blocks) (Inv (SchemOf t.blocks))
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre) es
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) (pre ++ l)) ∧ blocky es := by
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  obtain ⟨hmr, hms⟩ := mreplay_of_ingest (ingestOk_of_pass h)
  have hpos : ∀ q ∈ t.blocks, 0 ≤ q.y := hpos_of_pass h
  obtain ⟨hmove, -⟩ := orderReplay_pass hterr h
  intro l
  induction l with
  | nil =>
    intro pre post hts _ _ _
    rw [List.append_nil]
    have hjren := replay_render hterr hpos (inv_of_empty_start rfl rfl) rfl hmr hms h pre
      post (by rw [hts]; simp)
    exact ⟨[], .nil hjren.2.2.2.2.2, blocky_nil⟩
  | cons a l' ih =>
    intro pre post hts hnp hscP hscE
    have htsA : t.steps.toList = pre ++ (a :: (l' ++ post)) := by rw [hts]; simp
    have hoacc := oaccept_of_pass hterr h
      (pre ++ (a :: (l' ++ (post ++ [Conformance.TStep.walk t.start]))))
      (by rw [hts]; simp)
    obtain ⟨r₁, hy, hacc'⟩ := accepted_at (t := t) pre
      (a := a) (post := l' ++ (post ++ [Conformance.TStep.walk t.start]))
      (s := oinit t) hoacc
    have hstep1 : stepRun (obody t) (pre ++ [a]) (oinit t) = r₁ := by
      rw [stepRun_split_of_accept' (obody_done_not_pass t) pre [a]
        (l' ++ (post ++ [Conformance.TStep.walk t.start]))
        (pre ++ (a :: (l' ++ (post ++ [Conformance.TStep.walk t.start]))))
        (oinit t) (by simp) hoacc]
      simp only [stepRun, hy]
    have hscE' : (oScaf (stepRun (obody t) ((pre ++ [a]) ++ l') (oinit t))).isEmpty
        = true := by
      rw [show (pre ++ [a]) ++ l' = pre ++ a :: l' from by simp]
      exact hscE
    -- the four movement arms share one body: render the step, recurse behind it
    have hkey : ((∃ c, a = Conformance.TStep.walk c) ∨
          (∃ c d, a = Conformance.TStep.ret c d) ∨
          (∃ tg nm fo ce, a = Conformance.TStep.pillarChoice tg nm fo ce) ∨
          (∃ tg ce, a = Conformance.TStep.pillarAbandon tg ce)) →
        oScaf r₁ = oScaf (stepRun (obody t) pre (oinit t)) →
        ∃ es, WalkRun (OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
          (SchemOf t.blocks) (Inv (SchemOf t.blocks))
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre) es
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) (pre ++ a :: l')) ∧ blocky es := by
      intro hmv hframe
      obtain ⟨es₁, hrun₁, hbl₁⟩ := replay_move_step_of_pass h pre a (l' ++ post) htsA hmv
      have hsc₁ : (oScaf (stepRun (obody t) (pre ++ [a]) (oinit t))).isEmpty = true := by
        rw [hstep1, hframe]
        exact hscP
      obtain ⟨es₂, hrun₂, hbl₂⟩ := ih (pre ++ [a]) post (by rw [hts]; simp)
        (fun s hs => hnp s (List.mem_cons_of_mem _ hs)) hsc₁ hscE'
      refine ⟨es₁ ++ es₂, ?_, blocky_append hbl₁ hbl₂⟩
      have hcat := hrun₁.append hrun₂
      rwa [show (pre ++ [a]) ++ l' = pre ++ a :: l' from by simp] at hcat
    cases a with
    | walk c => exact hkey (Or.inl ⟨c, rfl⟩) (obody_walk_fields hy).2.1
    | ret c d => exact hkey (Or.inr (Or.inl ⟨c, d, rfl⟩)) (obody_ret_fields hy).2.1
    | pillarChoice tg nm fo ce =>
      exact hkey (Or.inr (Or.inr (Or.inl ⟨tg, nm, fo, ce, rfl⟩)))
        (obody_pillarChoice_fields hy).2.1
    | pillarAbandon tg ce =>
      exact hkey (Or.inr (Or.inr (Or.inr ⟨tg, ce, rfl⟩)))
        (obody_pillarAbandon_fields hy).2.1
    | place p f pes pey cert =>
      exact absurd rfl (hnp _ List.mem_cons_self p f pes pey cert)
    | scaffold b f pes pey cert =>
      -- the burst this would open cannot close: the far end could not be scaffold-free
      exfalso
      have hinvP : OBurstInv (stepRun (obody t) pre (oinit t)) :=
        oburstInv_prefix pre
          (Conformance.TStep.scaffold b f pes pey cert ::
            (l' ++ (post ++ [Conformance.TStep.walk t.start])))
          (oinit t) (oburstInv_init t) hoacc
      have hunsP : Conformance.burstServed
          (oBurst (stepRun (obody t) pre (oinit t))) = none := by
        rw [hinvP.1 hscP]; rfl
      obtain ⟨-, huns₁⟩ := obody_ledger_of_noPlace hunsP
        (fun p' f' pes' pey' cert' hc =>
          hnp _ List.mem_cons_self p' f' pes' pey' cert' hc) hy
      have hne₁ : (oScaf r₁).isEmpty = false := by
        rw [(obody_scaffold_fields hy).2.1]
        simp
      have hend := oscaf_nonempty_of_noPlace l'
        (post ++ [Conformance.TStep.walk t.start]) r₁ (obody_burstInv hinvP hy) hacc'
        (fun s hs => hnp s (List.mem_cons_of_mem _ hs)) huns₁ hne₁
      have hsp2 : stepRun (obody t) ((pre ++ [Conformance.TStep.scaffold b f pes pey cert])
          ++ l') (oinit t) = stepRun (obody t) l' r₁ := by
        rw [stepRun_split_of_accept' (obody_done_not_pass t)
          (pre ++ [Conformance.TStep.scaffold b f pes pey cert]) l'
          (post ++ [Conformance.TStep.walk t.start])
          (pre ++ (Conformance.TStep.scaffold b f pes pey cert ::
            (l' ++ (post ++ [Conformance.TStep.walk t.start]))))
          (oinit t) (by simp) hoacc, hstep1]
      rw [← hsp2] at hend
      rw [hscE'] at hend
      simp at hend
    | unscaffold c =>
      -- nothing stands: the movement pass's own membership test refuses the vanish
      exfalso
      have hmacc : mtail (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
          (pre ++ (Conformance.TStep.unscaffold c :: (l' ++ post))) (minit t)) = none := by
        rw [← htsA, ← movementReplay_eq]
        exact hmove
      obtain ⟨b', hm⟩ := mbody_yield_of_acc (t := t)
        (mtail_suffix pre (Conformance.TStep.unscaffold c :: (l' ++ post)) (minit t) hmacc)
      have hjren := replay_render hterr hpos (inv_of_empty_start rfl rfl) rfl hmr hms h pre
        (Conformance.TStep.unscaffold c :: (l' ++ post)) htsA
      have hflatP : (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre).scaf = ∅ :=
        (replay_flat_of_pass h).1 pre (Conformance.TStep.unscaffold c :: (l' ++ post))
          htsA hscP
      have hmem := (hjren.1.hscaf c).mp (mbody_unscaffold_contains hm)
      rw [hflatP] at hmem
      exact absurd hmem (Finset.notMem_empty _)

/-- A list of steps either holds no `.scaffold` at all, or splits at its FIRST one — the
act-leg's own case analysis: a scaffold-free approach places directly, a scaffolded one
opens its burst exactly there. -/
theorem first_scaffold_split :
    ∀ L : List Conformance.TStep,
      (∀ s ∈ L, ∀ b f pes pey cert, s ≠ Conformance.TStep.scaffold b f pes pey cert) ∨
      ∃ (pre post : List Conformance.TStep) (b pes : C3) (f pey : Int)
        (cert : Conformance.Cert),
        L = pre ++ Conformance.TStep.scaffold b f pes pey cert :: post ∧
        (∀ s ∈ pre, ∀ b' f' pes' pey' cert',
          s ≠ Conformance.TStep.scaffold b' f' pes' pey' cert') := by
  classical
  intro L
  induction L with
  | nil => exact Or.inl (fun s hs => absurd hs List.not_mem_nil)
  | cons a L' ih =>
    by_cases hp : ∃ (b pes : C3) (f pey : Int) (cert : Conformance.Cert),
        a = Conformance.TStep.scaffold b f pes pey cert
    · obtain ⟨b, pes, f, pey, cert, rfl⟩ := hp
      exact Or.inr ⟨[], L', b, pes, f, pey, cert, rfl,
        fun s hs => absurd hs List.not_mem_nil⟩
    · have hstep : ∀ b' f' (pes' : C3) pey' cert',
          a ≠ Conformance.TStep.scaffold b' f' pes' pey' cert' :=
        fun b' f' pes' pey' cert' hc => hp ⟨b', pes', f', pey', cert', hc⟩
      rcases ih with hno | ⟨pre, post, b, pes, f, pey, cert, hL, hpre⟩
      · refine Or.inl (fun s hs b' f' pes' pey' cert' hc => ?_)
        rcases List.mem_cons.mp hs with rfl | hs'
        · exact hstep b' f' pes' pey' cert' hc
        · exact hno s hs' b' f' pes' pey' cert' hc
      · refine Or.inr ⟨a :: pre, post, b, pes, f, pey, cert, by rw [hL]; rfl, ?_⟩
        intro s hs b' f' pes' pey' cert' hc
        rcases List.mem_cons.mp hs with rfl | hs'
        · exact hstep b' f' pes' pey' cert' hc
        · exact hpre s hs' b' f' pes' pey' cert' hc

/-- **The act's own leg.** From the model state at any scaffold-free instant of an
accepted trace whose next placement `p` is separated from it by a place-free approach, the
act that places `p` executes as a `PlacedRun`: some blocky, walk-justified run adds
exactly `toPos p` and parks the player atop it. A scaffold-free approach is movement-only
(`replay_moves_run_of_pass`) and the placement itself is `Step.placeBlock`, rendered by
`replay_events` with the order pass's own gate half (`orderSide_of_sync`); a scaffolded
approach opens the act's burst at its first `.scaffold`, and `replay_burst_atom_of_pass`
IS the span's `PlacedRun`, whose served block the place-free approach pins to `p`
(`place_decomp_unique`). -/
theorem opening_place_run_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    ∀ (preO mid₀ rest : List Conformance.TStep) (p pes : C3) (f pey : Int)
      (cert : Conformance.Cert),
      t.steps.toList
        = preO ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest) →
      (∀ s ∈ mid₀, ∀ p' f' pes' pey' cert',
        s ≠ Conformance.TStep.place p' f' pes' pey' cert') →
      (oScaf (stepRun (obody t) preO (oinit t))).isEmpty = true →
      PlacedRun (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) (toPos p) := by
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  obtain ⟨hmr, hms⟩ := mreplay_of_ingest (ingestOk_of_pass h)
  have hpos : ∀ q ∈ t.blocks, 0 ≤ q.y := hpos_of_pass h
  have hsh : oShift t = 0 := oShift_eq_zero hterr rfl hmr
  have hblk : t.blocks.map (oSh t) = t.blocks := oBlocks_id hsh
  have hps : ∀ c : C3, oSh t c = c := oSh_id hsh
  obtain ⟨hmove, -⟩ := orderReplay_pass hterr h
  have hextm : ∀ c : ℤ × ℤ, OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t) c →
      extOf (SchemOf t.blocks) c := by
    intro c hc
    have hx := outOfBounds_extOf t hc
    rwa [hblk] at hx
  intro preO mid₀ rest p pes f pey cert hts hnp hscO
  have hflatO : (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf = ∅ :=
    (replay_flat_of_pass h).1 preO _ hts hscO
  rcases first_scaffold_split mid₀ with hnos |
    ⟨m1, m2, b₀, pes₀, f₀, pey₀, cert₀, hm, hm1⟩
  · -- movement-only approach: walk in, place the block from the live stance
    have hscP : (oScaf (stepRun (obody t) (preO ++ mid₀) (oinit t))).isEmpty = true :=
      oscaf_empty_of_moves_of_pass hterr h preO mid₀
        (Conformance.TStep.place p f pes pey cert :: rest) (by rw [hts]; simp)
        hnp hnos hscO
    obtain ⟨es₁, hrun₁, hbl₁⟩ := replay_moves_run_of_pass h mid₀ preO
      (Conformance.TStep.place p f pes pey cert :: rest) (by rw [hts]; simp)
      hnp hscO hscP
    have htsP : t.steps.toList = (preO ++ mid₀)
        ++ (Conformance.TStep.place p f pes pey cert :: rest) := by rw [hts]; simp
    have hjren := replay_render hterr hpos (inv_of_empty_start rfl rfl) rfl hmr hms h
      (preO ++ mid₀) (Conformance.TStep.place p f pes pey cert :: rest) htsP
    have hmacc : mtail (stepRun (mbody (minXOf t) (maxXOf t) (minZOf t) (maxZOf t))
        ((preO ++ mid₀) ++ (Conformance.TStep.place p f pes pey cert :: rest))
        (minit t)) = none := by
      rw [← htsP, ← movementReplay_eq]
      exact hmove
    obtain ⟨b', hmP⟩ := mbody_yield_of_acc (t := t)
      (mtail_suffix (preO ++ mid₀) (Conformance.TStep.place p f pes pey cert :: rest)
        (minit t) hmacc)
    obtain ⟨rP', hoP, -⟩ := accepted_at (t := t) (preO ++ mid₀)
      (a := Conformance.TStep.place p f pes pey cert)
      (post := rest ++ [Conformance.TStep.walk t.start]) (s := oinit t)
      (oaccept_of_pass hterr h _ (by rw [hts]; simp))
    obtain ⟨es₂, hrun₂, hbl₂⟩ := replay_events (fun _ _ _ hI' hs => Inv.step hI' hs)
      hjren.2.2.2.2.2 hjren.1 hjren.2.1 (orderSide_of_sync hjren.2.2.2.2.1 hjren.1 hoP)
      (schemOf_nonneg hpos) hmP
    have hbuiltP : (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀)).built
        = (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built := by
      rw [mrun_append]
      exact mrun_built_of_noPlace mid₀ _ hnp
    have hflatP : (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀)).scaf = ∅ :=
      (replay_flat_of_pass h).1 (preO ++ mid₀) _ htsP hscP
    refine ⟨es₁ ++ es₂,
      mstep (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀))
        (Conformance.TStep.place p f pes pey cert),
      walkRun_extMono hextm (hrun₁.append hrun₂), ?_, rfl, ?_,
      blocky_append hbl₁ hbl₂⟩
    · change insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀)).built
        = insert (toPos p) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built
      rw [hbuiltP]
    · change (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ mid₀)).scaf
        = (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf
      rw [hflatP, hflatO]
  · -- the act is a burst: walk to the scaffold that opens it, then the burst atom
    have hnpm1 : ∀ s ∈ m1, ∀ p' f' pes' pey' cert',
        s ≠ Conformance.TStep.place p' f' pes' pey' cert' :=
      fun s hs => hnp s (by rw [hm]; exact List.mem_append_left _ hs)
    have hnpm2 : ∀ s ∈ m2, ∀ p' f' pes' pey' cert',
        s ≠ Conformance.TStep.place p' f' pes' pey' cert' :=
      fun s hs => hnp s
        (by rw [hm]; exact List.mem_append_right _ (List.mem_cons_of_mem _ hs))
    have htsB : t.steps.toList = (preO ++ m1)
        ++ Conformance.TStep.scaffold b₀ f₀ pes₀ pey₀ cert₀ ::
          (m2 ++ Conformance.TStep.place p f pes pey cert :: rest) := by
      rw [hts, hm]; simp
    have hscB : (oScaf (stepRun (obody t) (preO ++ m1) (oinit t))).isEmpty = true :=
      oscaf_empty_of_moves_of_pass hterr h preO m1
        (Conformance.TStep.scaffold b₀ f₀ pes₀ pey₀ cert₀ ::
          (m2 ++ Conformance.TStep.place p f pes pey cert :: rest))
        (by rw [hts, hm]; simp) hnpm1 hm1 hscO
    obtain ⟨es₁, hrun₁, hbl₁⟩ := replay_moves_run_of_pass h m1 preO
      (Conformance.TStep.scaffold b₀ f₀ pes₀ pey₀ cert₀ ::
        (m2 ++ Conformance.TStep.place p f pes pey cert :: rest))
      (by rw [hts, hm]; simp) hnpm1 hscO hscB
    obtain ⟨midA, mid₀A, mid₁A, postA, bA, pesA, fA, peyA, certA, hrestA, hmidA, -, -,
        hnoSA, -, -, -, -, -, hplaced⟩ :=
      replay_burst_atom_of_pass h (preO ++ m1) b₀ pes₀ f₀ pey₀ cert₀
        (m2 ++ Conformance.TStep.place p f pes pey cert :: rest) htsB hscB
    -- the served block is this act's own: the approach after the scaffold is place-free
    have hmid2 : ∃ w, midA = m2 ++ Conformance.TStep.place p f pes pey cert :: w := by
      have hplA : Conformance.TStep.place bA fA pesA peyA certA ∈ midA := by
        rw [hmidA]
        exact List.mem_append_right _ List.mem_cons_self
      rcases List.append_eq_append_iff.mp hrestA with ⟨a', ha, hb⟩ | ⟨c', ha, hb⟩
      · cases a' with
        | nil =>
          rw [List.append_nil] at ha
          rw [ha] at hplA
          exact absurd rfl (hnpm2 _ hplA bA fA pesA peyA certA)
        | cons s w' =>
          simp only [List.cons_append, List.cons.injEq] at hb
          exact ⟨w', by rw [ha, hb.1]⟩
      · rw [ha] at hnpm2
        exact absurd rfl
          (hnpm2 _ (List.mem_append_left _ hplA) bA fA pesA peyA certA)
    obtain ⟨w, hmid2⟩ := hmid2
    obtain ⟨-, hb0, -, -, -, -, -⟩ := place_decomp_unique hmidA hmid2 hnoSA
    rw [hblk, hb0, hps p] at hplaced
    obtain ⟨es₂, σ', hrun₂, hb₂, hf₂, hs₂, hbl₂⟩ := hplaced
    have hbuiltB : (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ m1)).built
        = (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built := by
      rw [mrun_append]
      exact mrun_built_of_noPlace m1 _ hnpm1
    have hflatB : (mrun (⟨∅, ∅, toPos t.start⟩ : State) (preO ++ m1)).scaf = ∅ :=
      (replay_flat_of_pass h).1 (preO ++ m1) _ htsB hscB
    refine ⟨es₁ ++ es₂, σ', (walkRun_extMono hextm hrun₁).append hrun₂, ?_, hf₂, ?_,
      blocky_append hbl₁ hbl₂⟩
    · rw [hb₂, hbuiltB]
    · rw [hs₂, hflatB, hflatO]

/-- **ROUTE — the schedule's carried stance places the next act's block.** From act
`k - 1`'s PERCH — the stance the opening schedule is carried at — act `k`'s block has a
`PlacedRun` in act `k`'s opening world. The witness is the trace itself, walked forward:

* act `k - 1` CLOSES at the perch. When its placement instant is scaffold-free the closing
  instant is the placement itself (`mstep` puts the feet at `(toPos p₁).up` and the
  scaffold set is empty on both sides); when it is mid-burst, `last_flat_scaffold` walks
  back to the scaffold that opened the burst and `replay_burst_atom_of_pass` closes the
  span AT the perch — built grown by the one served block, nothing standing, feet atop
  it — with the served block pinned to `p₁` by `place_decomp_unique` against the walked
  interval's own place-freeness;
* the interval from that closing instant to act `k`'s opening sits inside the place-free
  `D` (the burst span's minimality refuses the other order against the opening's
  scaffold-freeness), so it is movement-only and renders by `replay_moves_run_of_pass`;
* act `k`'s own span is `opening_place_run_of_pass`.

The composition changes no built or scaffold cells before the final placement, so the
endpoints are `PlacedRun`'s own. A `.ret` inside the interval is one walk-justified
returnManeuver — ascent is `Step.climb`, descent is the maneuver — so no arm of this route is
obstructed by where Java actually walked. -/
theorem block_route_of_sched {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    ∀ (pre₁ D mid₀ rest : List Conformance.TStep) (p₁ pes₁ p pes : C3)
      (f₁ pey₁ f pey : Int) (cert₁ cert : Conformance.Cert),
      t.steps.toList = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
        (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest)) →
      (∀ s ∈ D ++ mid₀, ∀ p' f' pes' pey' cert',
        s ≠ Conformance.TStep.place p' f' pes' pey' cert') →
      (oScaf (stepRun (obody t)
        (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D)
        (oinit t))).isEmpty = true →
      PlacedRun (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
        (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State)
            (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D)).built,
          (mrun (⟨∅, ∅, toPos t.start⟩ : State)
            (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D)).scaf,
          (toPos p₁).up⟩ : State) (toPos p) := by
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  obtain ⟨hmr, hms⟩ := mreplay_of_ingest (ingestOk_of_pass h)
  have hpos : ∀ q ∈ t.blocks, 0 ≤ q.y := hpos_of_pass h
  have hblk : t.blocks.map (oSh t) = t.blocks := oBlocks_id (oShift_eq_zero hterr rfl hmr)
  have hextm : ∀ c : ℤ × ℤ, OutOfBounds (minXOf t) (maxXOf t) (minZOf t) (maxZOf t) c →
      extOf (SchemOf t.blocks) c := by
    intro c hc
    have hx := outOfBounds_extOf t hc
    rwa [hblk] at hx
  intro pre₁ D mid₀ rest p₁ pes₁ p pes f₁ pey₁ f pey cert₁ cert hts hnp hscO
  have hnpD : ∀ s ∈ D, ∀ p' f' pes' pey' cert',
      s ≠ Conformance.TStep.place p' f' pes' pey' cert' :=
    fun s hs => hnp s (List.mem_append_left _ hs)
  -- (I) act `k - 1`'s closing instant: a prefix of `D` whose state is the PERCH
  have hperch : ∃ w E, D = w ++ E ∧
      (oScaf (stepRun (obody t)
        (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: w)
        (oinit t))).isEmpty = true ∧
      mrun (⟨∅, ∅, toPos t.start⟩ : State)
          (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: w)
        = (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State)
              (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D)).built, ∅,
            (toPos p₁).up⟩ : State) := by
    cases hscP₁ : (oScaf (stepRun (obody t) pre₁ (oinit t))).isEmpty with
    | true =>
      -- act `k - 1` served scaffold-free: the placement instant IS the closing instant
      have hacc₁ := oaccept_of_pass hterr h
        (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
          (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest)
            ++ [Conformance.TStep.walk t.start]))
        (by rw [hts]; simp)
      obtain ⟨r₁, hy₁, -⟩ := accepted_at (t := t) pre₁
        (a := Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁)
        (post := D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest)
          ++ [Conformance.TStep.walk t.start]) (s := oinit t) hacc₁
      have hst₁ : stepRun (obody t)
          (pre₁ ++ [Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁]) (oinit t) = r₁ := by
        rw [stepRun_split_of_accept' (obody_done_not_pass t) pre₁
          [Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁]
          (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest)
            ++ [Conformance.TStep.walk t.start])
          (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
            (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest)
              ++ [Conformance.TStep.walk t.start]))
          (oinit t) (by simp) hacc₁]
        simp only [stepRun, hy₁]
      have hscafPre₁ : (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre₁).scaf = ∅ :=
        (replay_flat_of_pass h).1 pre₁
          (Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
            (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest)))
          (by rw [hts]) hscP₁
      have hCl : mrun (⟨∅, ∅, toPos t.start⟩ : State)
          (pre₁ ++ [Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁])
          = (⟨insert (toPos p₁) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre₁).built,
              (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre₁).scaf, (toPos p₁).up⟩
            : State) := by
        rw [mrun_append]
        rfl
      have hbuiltD : (mrun (⟨∅, ∅, toPos t.start⟩ : State)
          (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D)).built
          = insert (toPos p₁) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre₁).built := by
        rw [show pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D
            = (pre₁ ++ [Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁]) ++ D from by
            simp,
          mrun_append, mrun_built_of_noPlace D _ hnpD, hCl]
      refine ⟨[], D, by simp, ?_, ?_⟩
      · rw [hst₁, obody_place_scaf hy₁]
        exact hscP₁
      · rw [hCl, hbuiltD, hscafPre₁]
    | false =>
      -- act `k - 1` served mid-burst: the atom closes the span at the perch
      obtain ⟨preB, l₁, c₀, pesB, fB, peyB, certB, hpreB, hflatB, hliveB⟩ :=
        last_flat_scaffold (oinit t) ((replay_flat_of_pass h).2.1) pre₁
          (Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
            (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest))
            ++ [Conformance.TStep.walk t.start])
          (oaccept_of_pass hterr h _ (by rw [hts]; simp)) hscP₁
      have htsB : t.steps.toList = preB
          ++ Conformance.TStep.scaffold c₀ fB pesB peyB certB ::
            (l₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
              (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest))) := by
        rw [hts, hpreB]; simp
      obtain ⟨midA, mid₀A, mid₁A, postA, bA, pesA, fA, peyA, certA, hrestA, hmidA,
          hcloseA, hliveA, hnoSA, -, hscafPreB, -, hscafCA, hfeetA, -⟩ :=
        replay_burst_atom_of_pass h preB c₀ pesB fB peyB certB
          (l₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
            (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest)))
          htsB hflatB
      -- the span runs past act `k - 1`'s placement: `l₁` never goes scaffold-free
      have hmidL : ∃ v, midA
          = l₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: v := by
        rcases List.append_eq_append_iff.mp hrestA with ⟨a', ha, hb⟩ | ⟨c', ha, hb⟩
        · cases a' with
          | nil =>
            exfalso
            rw [List.append_nil] at ha
            have hlive := hliveB l₁ [] (by simp)
            rw [← ha] at hlive
            rw [hcloseA] at hlive
            simp at hlive
          | cons s w' =>
            simp only [List.cons_append, List.cons.injEq] at hb
            exact ⟨w', by rw [ha, hb.1]⟩
        · exfalso
          have hlive := hliveB midA c' ha
          rw [hcloseA] at hlive
          simp at hlive
      obtain ⟨v, hmidL⟩ := hmidL
      obtain ⟨-, hb0, -, -, -, -, hm1v⟩ := place_decomp_unique hmidA hmidL hnoSA
      rw [← hm1v] at hmidL
      rw [hb0] at hfeetA
      -- the closing prefix, respelled through act `k - 1`'s own placement
      have hClEq : preB ++ Conformance.TStep.scaffold c₀ fB pesB peyB certB :: midA
          = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: mid₁A := by
        rw [hmidL, hpreB]; simp
      -- the interval to act `k`'s opening extends the span's own closing tail
      have hDE : ∃ E, D = mid₁A ++ E := by
        have hcmp : D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest)
            = mid₁A ++ postA := by
          rw [hmidL] at hrestA
          have h1 : l₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
              (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest))
              = l₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
                (mid₁A ++ postA) := by
            rw [hrestA]; simp
          exact List.cons.inj (List.append_cancel_left h1) |>.2
        have hpD : D <+: mid₁A ++ postA :=
          ⟨mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest, hcmp⟩
        have hpA : mid₁A <+: mid₁A ++ postA := List.prefix_append _ _
        rcases List.prefix_or_prefix_of_prefix hpD hpA with ⟨E, hE⟩ | ⟨E, hE⟩
        · cases E with
          | nil => exact ⟨[], by rw [← hE]; simp⟩
          | cons s E' =>
            exfalso
            have hq : midA = (l₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D)
                ++ (s :: E') := by
              rw [hmidL, ← hE]; simp
            have hlive := hliveA _ _ hq (by simp)
            rw [show preB ++ Conformance.TStep.scaffold c₀ fB pesB peyB certB ::
                (l₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D)
                = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D from by
                rw [hpreB]; simp] at hlive
            rw [hscO] at hlive
            simp at hlive
        · exact ⟨E, hE.symm⟩
      obtain ⟨E, hDE⟩ := hDE
      have hnpE : ∀ s ∈ E, ∀ p' f' pes' pey' cert',
          s ≠ Conformance.TStep.place p' f' pes' pey' cert' :=
        fun s hs => hnpD s (by rw [hDE]; exact List.mem_append_right _ hs)
      refine ⟨mid₁A, E, hDE, by rw [← hClEq]; exact hcloseA, ?_⟩
      rw [← hClEq]
      refine State.ext ?_ ?_ ?_
      · rw [show pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D
            = (preB ++ Conformance.TStep.scaffold c₀ fB pesB peyB certB :: midA) ++ E
            from by rw [hClEq, hDE]; simp,
          mrun_append (⟨∅, ∅, toPos t.start⟩ : State)
            (preB ++ Conformance.TStep.scaffold c₀ fB pesB peyB certB :: midA) E,
          mrun_built_of_noPlace E _ hnpE]
      · rw [hscafCA, hscafPreB]
      · exact hfeetA
  obtain ⟨w, E, hDE, hscCl, hstCl⟩ := hperch
  -- (II) the movement leg over the inter-act interval
  have hnpE : ∀ s ∈ E, ∀ p' f' pes' pey' cert',
      s ≠ Conformance.TStep.place p' f' pes' pey' cert' :=
    fun s hs => hnpD s (by rw [hDE]; exact List.mem_append_right _ hs)
  have hwD : (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: w) ++ E
      = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D := by
    rw [hDE]; simp
  obtain ⟨es₁, hrun₁, hbl₁⟩ := replay_moves_run_of_pass h E
    (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: w)
    (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest)
    (by rw [hts, hDE]; simp) hnpE hscCl (by rw [hwD]; exact hscO)
  rw [hwD, hstCl] at hrun₁
  -- (III) act `k`'s own leg, from the opening state the interval lands in
  obtain ⟨es₂, σ', hrun₂, hb₂, hf₂, hs₂, hbl₂⟩ :=
    opening_place_run_of_pass h
      (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D) mid₀ rest p pes f pey
      cert (by rw [hts]; simp) (fun s hs => hnp s (List.mem_append_right _ hs)) hscO
  -- (IV) the composition, at the perch's own spelling of the opening world
  have hflatO : (mrun (⟨∅, ∅, toPos t.start⟩ : State)
      (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D)).scaf = ∅ :=
    (replay_flat_of_pass h).1 (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D)
      (mid₀ ++ Conformance.TStep.place p f pes pey cert :: rest) (by rw [hts]; simp) hscO
  rw [hflatO] at hs₂ ⊢
  exact ⟨es₁ ++ es₂, σ', (walkRun_extMono hextm hrun₁).append hrun₂, hb₂, hf₂, hs₂,
    blocky_append hbl₁ hbl₂⟩

/-- **Act `k`'s own ledger writes, read at the CALLER's instants.** The fold
(`replay_menu_folded_of_pass`) re-derives the act's span from the placement alone, but at
its OWN decomposition point, which nothing forces to be the caller's: two scaffold-free
opening instants of one act may differ by a stretch of the act's place-free approach, and
likewise the two closing instants. The ledger between the openings is frozen
(`oledger_between_of_pass`, both scaffold-free), the model's built set is frozen
(`mrun_built_of_noPlace`), and the closings compare through `opening_carry_of_pass` at the
shared placement — so the fold's `BlockItem` and its `OBraidWrite` conjunct transport to
the caller's `(rO, rC)` pair. The write's retained arm is what pins the anchor across the
act under the retained condition — the conjunct's two arms' first components are exact
negations, so the condition itself selects the arm. -/
theorem opening_act_of_pass {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n) :
    ∀ (preO mid₀ mid₁ post' : List Conformance.TStep) (p pes : C3) (f pey : Int)
      (cert : Conformance.Cert) (i : ℕ) (rO rC : OSt),
      t.steps.toList = preO ++ (mid₀ ++ .place p f pes pey cert :: mid₁) ++ post' →
      (∀ s ∈ mid₀ ++ mid₁, ∀ p' f' pes' pey' cert',
        s ≠ Conformance.TStep.place p' f' pes' pey' cert') →
      stepRun (obody t) preO (oinit t) = rO →
      stepRun (obody t) (preO ++ mid₀ ++ .place p f pes pey cert :: mid₁) (oinit t) = rC →
      (oScaf rO).isEmpty = true →
      (oScaf rC).isEmpty = true →
      (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf = ∅ →
      (oW t).sliceOf.get? (oSh t p) = some i →
      ∃ (fI : Pos) (remaining' : List (Finset Pos)),
        BlockItem (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
            (theSlices (SchemOf t.blocks)) ((oPending rO).map (TofOf (oW t))) remaining'
            (fun _ => ∅) (WinOf (oWindow rO)) (oAnchor rC)
            (Conformance.deliveryPlane (oAnchor rC) (f - oShift t))
            (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
              (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf, fI⟩ : State)
            (TofOf (oW t) i) (toPos p) ∧
          ((∃ C ∈ (oPending rO).map (TofOf (oW t)), C ≠ TofOf (oW t) i ∧
              Begun (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) C ∧
              (toPos p).y < lvl C) →
            oAnchor rC = oAnchor rO) := by
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  obtain ⟨hmr, -⟩ := mreplay_of_ingest (ingestOk_of_pass h)
  have hsh : oShift t = 0 := oShift_eq_zero hterr rfl hmr
  have hblk : t.blocks.map (oSh t) = t.blocks := oBlocks_id hsh
  have hps : ∀ c : C3, oSh t c = c := oSh_id hsh
  intro preO mid₀ mid₁ post' p pes f pey cert i rO rC hts hnopl hrO hrC hscO hscC hflat hsl
  have htsK : t.steps.toList = (preO ++ mid₀)
      ++ Conformance.TStep.place p f pes pey cert :: (mid₁ ++ post') := by
    rw [hts]; simp
  obtain ⟨preO₂, mid₀₂, mid₁₂, post₂', i₂, rO₂, rP₂, rP₂', rC₂, hpre₂, hts₂, hnopl₂,
      hrO₂, hrP₂, hrP₂', hrC₂, hscO₂, hscC₂, hflat₂, hsl₂, hitem₂, hwrite₂⟩ :=
    replay_menu_folded_of_pass h (preO ++ mid₀) p pes f pey cert (mid₁ ++ post') htsK
  have hii : i₂ = i := Option.some.inj (hsl₂.symm.trans hsl)
  rw [hblk, hps p, hii] at hitem₂
  rw [hii] at hwrite₂
  unfold OBraidWrite at hwrite₂
  rw [hps p] at hwrite₂
  -- the two OPENING instants: scaffold-free, place-free between, in whichever order
  have hpO : preO <+: preO ++ mid₀ := ⟨mid₀, rfl⟩
  have hpO₂ : preO₂ <+: preO ++ mid₀ := ⟨mid₀₂, hpre₂⟩
  have hkey : OLedgerFields rO rO₂ ∧
      (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₂).built
        = (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built := by
    rcases List.prefix_or_prefix_of_prefix hpO hpO₂ with ⟨D₂, hD₂⟩ | ⟨D₂, hD₂⟩
    · have hDin : D₂ ++ mid₀₂ = mid₀ := by
        have h1 : preO ++ (D₂ ++ mid₀₂) = preO ++ mid₀ := by
          rw [← List.append_assoc, hD₂, hpre₂]
        exact List.append_cancel_left h1
      have hDnp : ∀ s ∈ D₂, ∀ p' f' pes' pey' cert',
          s ≠ Conformance.TStep.place p' f' pes' pey' cert' := by
        intro s hs
        refine hnopl s (List.mem_append_left _ ?_)
        rw [← hDin]
        exact List.mem_append_left _ hs
      constructor
      · have hbet := oledger_between_of_pass hterr h preO preO₂ D₂
          (mid₀₂ ++ Conformance.TStep.place p f pes pey cert :: (mid₁₂ ++ post₂'))
          (Or.inl ⟨hD₂, by rw [hts₂]; simp⟩) hDnp
          (by rw [hrO]; exact hscO) (by rw [hrO₂]; exact hscO₂)
        rw [hrO, hrO₂] at hbet
        exact hbet
      · rw [← hD₂, mrun_append, mrun_built_of_noPlace D₂ _ hDnp]
    · have hDin : D₂ ++ mid₀ = mid₀₂ := by
        have h1 : preO₂ ++ (D₂ ++ mid₀) = preO₂ ++ mid₀₂ := by
          rw [← List.append_assoc, hD₂, hpre₂]
        exact List.append_cancel_left h1
      have hDnp : ∀ s ∈ D₂, ∀ p' f' pes' pey' cert',
          s ≠ Conformance.TStep.place p' f' pes' pey' cert' := by
        intro s hs
        refine hnopl₂ s (List.mem_append_left _ ?_)
        rw [← hDin]
        exact List.mem_append_left _ hs
      constructor
      · have hbet := oledger_between_of_pass hterr h preO preO₂ D₂
          (mid₀ ++ Conformance.TStep.place p f pes pey cert :: (mid₁ ++ post'))
          (Or.inr ⟨hD₂, by rw [hts]; simp⟩) hDnp
          (by rw [hrO]; exact hscO) (by rw [hrO₂]; exact hscO₂)
        rw [hrO, hrO₂] at hbet
        exact hbet
      · rw [← hD₂, mrun_append, mrun_built_of_noPlace D₂ _ hDnp]
  obtain ⟨hLO, hbuiltO₂⟩ := hkey
  -- the two CLOSING instants, through the shared placement
  have hts₂' : t.steps.toList = (preO ++ mid₀)
      ++ Conformance.TStep.place p f pes pey cert :: (mid₁₂ ++ post₂') := by
    rw [hts₂, ← hpre₂]; simp
  obtain ⟨-, hledK⟩ := opening_carry_of_pass hterr h (preO ++ mid₀) mid₁ mid₁₂ post₂'
    post' p pes f pey cert hts₂' htsK
    (fun s hs => hnopl₂ s (List.mem_append_right _ hs))
    (fun s hs => hnopl s (List.mem_append_right _ hs))
    (by rw [← hpre₂, hrC₂]; exact hscC₂)
    (by rw [hrC]; exact hscC)
  have hrC₂' : stepRun (obody t) ((preO ++ mid₀)
      ++ Conformance.TStep.place p f pes pey cert :: mid₁₂) (oinit t) = rC₂ := by
    rw [← hpre₂]; exact hrC₂
  rw [hrC₂', hrC] at hledK
  -- the write's retained arm, transported: the anchor is kept across the act
  have hanchK : (∃ C ∈ (oPending rO).map (TofOf (oW t)), C ≠ TofOf (oW t) i ∧
      Begun (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO) C ∧ (toPos p).y < lvl C) →
      oAnchor rC = oAnchor rO := by
    rintro ⟨C, hC, hCne, ⟨q, hqC, hqb⟩, hClvl⟩
    have hC₂ : C ∈ (oPending rO₂).map (TofOf (oW t)) := by
      rw [hLO.2.2.1]; exact hC
    have hbeg₂ : Begun (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₂) C :=
      ⟨q, hqC, by rw [hbuiltO₂]; exact hqb⟩
    rcases hwrite₂ with ⟨hforall, -, -⟩ | ⟨-, han, -⟩
    · exact absurd (hforall C hC₂ hCne hbeg₂) (by omega)
    · exact (hledK.2.2.2.2.trans han).trans hLO.2.2.2.2
  -- the item, moved to the caller's opening coordinates
  have hst₂ : mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₂
      = (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf,
          (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₂).feet⟩ : State) :=
    State.ext hbuiltO₂ (by rw [hflat₂, hflat]) rfl
  rw [hst₂, hLO.2.2.1, hLO.2.2.2.1, ← hledK.2.2.2.2] at hitem₂
  exact ⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₂).feet,
    (oPending rP₂').map (TofOf (oW t)), hitem₂, hanchK⟩

/-- **The seed, at the trace's own opening prefix.** Before the first placement the model
world is empty and the checker's ledger is `oinit`'s own — pending is the full range,
window empty, anchor pristine — identified across the place-free prefix by
`oledger_frozen_of_pass` from the empty prefix (whose scaffold-freeness is `oinit`'s).
`braidSched_seed` then assembles the schedule at the run's own stance, which the render
proves standable, and `feet_y_zero_of_stance` (inside `braidSched_seed`) pins its planes.
The stance is returned as an identity — `feet₀ = (mrun σ₀ preO).feet` — which is what
hands `opening_place_run_of_pass` its trace-side start; the built-set emptiness is
returned alongside and makes the anchor constraint vacuous at the seed (nothing is
`Begun` at the empty world). -/
theorem opening_sched_seed {t : Conformance.Trace} {x : Bool} {k n : Nat}
    (h : Conformance.replay t = .pass x k n)
    (hbottom : BottomSupported (SchemOf t.blocks) (theSlices (SchemOf t.blocks))) :
    ∀ (preO rest : List Conformance.TStep) (rO : OSt),
      t.steps.toList = preO ++ rest →
      (∀ s ∈ preO, ∀ p' f' pes' pey' cert',
        s ≠ Conformance.TStep.place p' f' pes' pey' cert') →
      stepRun (obody t) preO (oinit t) = rO →
      (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf = ∅ →
      ∃ feet₀ : Pos,
        feet₀ = (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).feet ∧
        (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built = ∅ ∧
        BraidSched (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
          (theSlices (SchemOf t.blocks)) ((oPending rO).map (TofOf (oW t)))
          (WinOf (oWindow rO)) feet₀.y (feet₀.y + 1)
          (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
            (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf, feet₀⟩ : State)
          (fun _ => ∅) := by
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  obtain ⟨hmr, hms⟩ := mreplay_of_ingest (ingestOk_of_pass h)
  have hpos : ∀ q ∈ t.blocks, 0 ≤ q.y := hpos_of_pass h
  have hsh : oShift t = 0 := oShift_eq_zero hterr rfl hmr
  have hblk : t.blocks.map (oSh t) = t.blocks := oBlocks_id hsh
  intro preO rest rO hts hno hrO hflat
  have hbuilt0 : (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built = ∅ :=
    mrun_built_of_noPlace preO _ hno
  -- the pristine ledger rides the place-free prefix
  have hled : OLedgerFields (oinit t) rO := by
    have hfz := oledger_frozen_of_pass hterr h [] preO rest (by simpa using hts) hno
      (replay_flat_of_pass h).2.1
    rw [List.nil_append, hrO] at hfz
    exact hfz
  have hpend : oPending rO = List.range (oW t).slices.size := by rw [hled.2.2.1]; rfl
  have hwinE : WinOf (oWindow rO) = ∅ := by rw [hled.2.2.2.1]; rfl
  -- the run's own stance, standable by the render
  have hren := replay_render hterr hpos (inv_of_empty_start rfl rfl) rfl hmr hms h
    preO rest hts
  rw [hrO] at hren
  have hstance : stanceOK (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO)
      (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).feet := by
    rw [hren.1.hfeet]
    exact canStand_sound _ hren.1.hsolid hren.2.1
  have hmst : mrun (⟨∅, ∅, toPos t.start⟩ : State) preO
      = (⟨∅, ∅, (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).feet⟩ : State) :=
    State.ext hbuilt0 hflat rfl
  rw [hmst] at hstance
  -- the pending menu is the whole family
  have hrsub : ∀ U ∈ (oPending rO).map (TofOf (oW t)),
      U ∈ theSlices (SchemOf t.blocks) := by
    intro U hU
    obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hU
    have hjs : j < (oW t).slices.size := hren.2.2.1.2.2.2.2.1 j hj
    have hmem := (slices_mem_iff (t.blocks.map (oSh t)) (TofOf (oW t) j)).mp
      (List.mem_map.mpr ⟨j, List.mem_range.mpr hjs, rfl⟩)
    rwa [hblk] at hmem
  have hrall : ∀ S ∈ theSlices (SchemOf t.blocks),
      S ∈ (oPending rO).map (TofOf (oW t)) := by
    intro S hS
    rw [hpend]
    have hS' : S ∈ theSlices (SchemOf (t.blocks.map (oSh t))) := by rw [hblk]; exact hS
    exact ((theSlices_perm (t.blocks.map (oSh t))).mem_iff).mp hS'
  have hrdisj : ((oPending rO).map (TofOf (oW t))).Pairwise
      (fun A B => Disjoint A B) := by
    rw [hpend]
    exact mkWld_pairwise_disjoint (t.blocks.map (oSh t))
  have hsched := braidSched_seed
    (f := (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).feet)
    (schemOf_nonneg hpos) (theSlices_good_of_bottom hbottom) theSlices_conn
    theSlices_cover hrsub hrall hrdisj hstance
  refine ⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).feet, rfl, hbuilt0, ?_⟩
  rw [hbuilt0, hflat, hwinE]
  exact hsched

/-! ## The one induction -/

/-- **The opening schedule — the one induction, a THEOREM.**

At the state each act OPENS from — `mrun σ₀ preO`, scaffold-free by hypothesis — the
checker's own opening ledger (`(oPending rO).map (TofOf (oW t))`, `WinOf (oWindow rO)`) is
carried by a `BraidSched`, at SOME stance `feet₀` of that world from which the act's block
is routable, and with the empty pillar-gate population the item is judged against.

## WHY THE STANCE IS EXISTENTIAL — the frame trap the induction runs into

The natural induction carries a schedule across the acts by `BraidSched.step`
(`Braid.lean:4991`), whose output IS the thirteen ledger fields verbatim and whose output
state is exactly this file's perch. But `step` consumes the schedule and the item AT THE
SAME STATE, and the two are handed over at DIFFERENT stances: the schedule act `k - 1`
leaves is at act `k - 1`'s perch, while the item `replay_menu_folded_of_pass` hands out for
act `k` is judged at act `k`'s opening stance. Between them the player walked (and may have
return-maneuvered: a `.ret` severs any climb by construction, `Conformance.lean:1586`).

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

## THE SIX PIECES — six theorems

1. **list plumbing** — **DONE.** `last_place_split` splits the steps before the act at
   their LAST placement, or says there is none. The recursion is on
   `(preO ++ mid₀).length`: act `k - 1`'s own `pre` is a strict prefix of it
   (`last_place_prefix` locates the split INSIDE `preO`, since `mid₀` is place-free), so
   the measure drops, and `replay_menu_folded_of_pass` re-derives act `k - 1`'s whole span
   from that split — the recursion goes through the MENU row, not through
   `replay_braid_ledger_of_pass`, so it is not mutual.
2. **carry** — **DONE**, in the `CARRY` section above; see the header's ledger entry for
   the four lemmas and what each covers. Two notes worth keeping. First, nothing exported
   orders the two instants — that act `k`'s opening prefix `preO` cannot sit strictly
   inside act `k - 1`'s closing tail `mid₁` is a fact about where the scaffold-free
   instants of a burst are, not a hypothesis anyone hands over — so
   `oledger_between_of_pass` takes the disjunction, which costs one `.symm`. Second, the
   window equality has two homes, not one: at a scaffold-free serve the checker writes it
   at the placement (`OPlaceDossier`'s last clause), and at a bursted act it writes it at
   the closing vanish with the served flag up (`oarms_unscaffold_window`, and —
   `_of_pass`-exported already — clause (C) of `replay_burst_window_of_pass`,
   `Reflect.lean:21417-21420`). `winOf_of_anchorRule` renders all three into the model's
   pair, and `winOf_of_placeDossier`/`winOf_of_unscaffold` are the two arm-level
   instances, so both homes are covered.
3. **prefix ordering** — **DONE.** `opening_carry_of_pass` above puts act `k - 1`'s two
   instants and act `k`'s opening one on one line and spends the two carry rows against
   them. It is the piece that makes "the carry" usable rather than merely available: the
   two tails involved (`mid₁₁`, act `k - 1`'s own closing tail, and `post₁`,
   `last_place_split`'s) are produced independently and neither contains the other by
   construction.
4. **seed** — **DONE**, `braidSched_seed` above, spent through `opening_sched_seed` (which
   also identifies the opening ledger with `oinit`'s pristine one across the place-free
   prefix, and returns the built-set emptiness that makes the anchor constraint vacuous
   there). See the header ledger: `BraidSched.init` is not it, and the seed needs neither
   of `init`'s two start premises. `hbottom` is still spent here, but for `GoodSlice`
   (`theSlices_good_of_bottom`) rather than for the floor level — `ground_shape` returns
   `lvl S ≤ 1` on its own — which is why the hypothesis had to be added here and at the
   thread (see that theorem's note).
5. **arm/write agreement** — **DONE**, on the `Reflect.lean` side: the `_of_pass` menu
   rows now return the `OBraidWrite` conjunct (see the header ledger's sixth entry). The
   step case below selects act `k - 1`'s arm by exact negation against the item's own
   field (`braid` / `heldAbove`), turns the braid-arm write into the model pair through
   `winOf_windowStep`, and — through `opening_act_of_pass`, which re-derives act `k`'s own
   conjunct and transports it across the fold's decomposition point — pins the retained
   anchor for the conclusion's constraint.
6. **route** — **DONE**, as `block_route_of_sched` in the ROUTE section: a `PlacedRun`
   to the act's block FROM THE PERCH the previous act left (or, at the seed, from the
   run's own ground stance, which `opening_sched_seed` returns as an identity so
   `opening_place_run_of_pass` starts there directly). It is a TRACE-side statement,
   proved forward through the trace's own steps, and it never consumes the item or the
   schedule: the perch is where act `k - 1` provably closes, the inter-act interval is
   movement-only (a `.ret` inside it is one walk-justified returnManeuver, so it severs a
   `Climb` but not a `WalkRun`), and act `k`'s own span places the block. The `.walk`s
   Java took after a `.ret` are re-walked from wherever the maneuver landed — the run
   IS Java's own movement, so no reachability question is left open.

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
  obtain ⟨hterr, -, -, -⟩ := ingest_parts (ingestOk_of_pass h)
  have hpos : ∀ q ∈ t.blocks, 0 ≤ q.y := hpos_of_pass h
  have hsh : oShift t = 0 :=
    oShift_eq_zero hterr rfl (mreplay_of_ingest (ingestOk_of_pass h)).1
  have hblk : t.blocks.map (oSh t) = t.blocks := oBlocks_id hsh
  have hps : ∀ c : C3, oSh t c = c := oSh_id hsh
  have habove : ∀ q ∈ SchemOf t.blocks, 0 ≤ q.y := schemOf_nonneg hpos
  have hext : ∀ c, extOf (SchemOf t.blocks) c → ∀ yy : ℤ,
      colPos c yy ∉ SchemOf t.blocks :=
    fun c hc yy hmem => by
      rcases hc with h1 | h1 | h1 | h1 <;> · have h2 := h1 _ hmem; simp at h2
  have hgood := theSlices_good_of_bottom hbottom
  -- strong recursion on the length of the prefix before the act's placement: act `k - 1`'s
  -- own prefix is strictly shorter, so the bound drops through the menu row
  suffices H : ∀ (N : ℕ) (preO mid₀ mid₁ post' : List Conformance.TStep) (p pes : C3)
      (f pey : Int) (cert : Conformance.Cert) (i : ℕ) (rO rP rP' rC : OSt),
      (preO ++ mid₀).length < N →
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
              (toPos p).y < lvl C) → atop₀ = oAnchor rC) by
    intro preO mid₀ mid₁ post' p pes f pey cert i rO rP rP' rC hts hnopl hrO hrP hrP' hrC
      hscO hscC hflat hsl
    exact H ((preO ++ mid₀).length + 1) preO mid₀ mid₁ post' p pes f pey cert i
      rO rP rP' rC (Nat.lt_succ_self _) hts hnopl hrO hrP hrP' hrC hscO hscC hflat hsl
  intro N
  induction N with
  | zero =>
    intro preO mid₀ mid₁ post' p pes f pey cert i rO rP rP' rC hlen
    exact absurd hlen (Nat.not_lt_zero _)
  | succ N ih =>
    intro preO mid₀ mid₁ post' p pes f pey cert i rO _rP _rP' rC hlen hts hnopl hrO _hrP
      _hrP' hrC hscO hscC hflat hsl
    -- act `k`'s anchor rule, normalized to the caller's `(rO, rC)`
    obtain ⟨-, -, -, hanchK⟩ := opening_act_of_pass h preO mid₀ mid₁ post' p pes
      f pey cert i rO rC hts hnopl hrO hrC hscO hscC hflat hsl
    rcases last_place_split (preO ++ mid₀) with hno |
      ⟨pre₁, post₁, p₁, pes₁, f₁, pey₁, cert₁, hsplit₁, hpost₁⟩
    · -- ### SEED: no placement before the act — the world is pristine
      obtain ⟨feet₀, hfeet0, hbuilt0, hsched⟩ := opening_sched_seed h hbottom preO
        ((mid₀ ++ Conformance.TStep.place p f pes pey cert :: mid₁) ++ post') rO
        (by rw [hts]; simp) (fun s hs => hno s (List.mem_append_left _ hs)) hrO hflat
      refine ⟨feet₀, feet₀.y, feet₀.y + 1, hsched, Or.inr ?_, ?_⟩
      · -- the route: the seed's stance is the run's own, so the act's leg starts there
        have hstate : (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
            (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf, feet₀⟩ : State)
            = mrun (⟨∅, ∅, toPos t.start⟩ : State) preO :=
          State.ext rfl rfl hfeet0
        rw [hstate]
        exact opening_place_run_of_pass h preO mid₀ (mid₁ ++ post') p pes f pey cert
          (by rw [hts]; simp) (fun s hs => hnopl s (List.mem_append_left _ hs))
          (by rw [hrO]; exact hscO)
      · rintro ⟨C, -, -, ⟨q, -, hqb⟩, -⟩
        rw [hbuilt0] at hqb
        exact absurd hqb (Finset.notMem_empty q)
    · -- ### STEP: the previous act's schedule, stepped to its perch and carried over
      have hts₁' : t.steps.toList
          = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
            (post₁ ++ Conformance.TStep.place p f pes pey cert :: (mid₁ ++ post')) := by
        have h0 : t.steps.toList = (preO ++ mid₀)
            ++ Conformance.TStep.place p f pes pey cert :: (mid₁ ++ post') := by
          rw [hts]; simp
        rw [h0, hsplit₁]
        simp
      obtain ⟨preO₁, mid₀₁, mid₁₁, post₁', i₁, rO₁, rP₁, rP₁', rC₁, hpre₁, hts₁, hnopl₁,
          hrO₁, hrP₁, hrP₁', hrC₁, hscO₁, hscC₁, hflat₁, hsl₁, hitem₁, hwrite₁⟩ :=
        replay_menu_folded_of_pass h pre₁ p₁ pes₁ f₁ pey₁ cert₁
          (post₁ ++ Conformance.TStep.place p f pes pey cert :: (mid₁ ++ post')) hts₁'
      -- the measure drops: act `k - 1`'s prefix is strictly shorter than act `k`'s
      have hlen₁ : (preO₁ ++ mid₀₁).length < N := by
        have h1 : (preO ++ mid₀).length = pre₁.length + (post₁.length + 1) := by
          rw [hsplit₁]
          simp only [List.length_append, List.length_cons]
        have h2 : (preO₁ ++ mid₀₁).length = pre₁.length := by rw [hpre₁]
        omega
      obtain ⟨feet₁, atop₁, certY₁', hsched₁, hroute₁, hanch₁⟩ :=
        ih preO₁ mid₀₁ mid₁₁ post₁' p₁ pes₁ f₁ pey₁ cert₁ i₁ rO₁ rP₁ rP₁' rC₁ hlen₁
          hts₁ hnopl₁ hrO₁ hrP₁ hrP₁' hrC₁ hscO₁ hscC₁ hflat₁ hsl₁
      -- the item and its paired write, in the model spelling
      rw [hblk, hps p₁] at hitem₁
      unfold OBraidWrite at hwrite₁
      rw [hps p₁] at hwrite₁
      -- act `k - 1` stepped to its perch, on the arm the item's constructor selects: the
      -- write's mismatched arm is refuted by exact negation against the item's own field
      have hW₁ : BraidSched (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
          (theSlices (SchemOf t.blocks)) ((oPending rP₁').map (TofOf (oW t)))
          (WinOf (oWindow rC₁)) (oAnchor rC₁)
          (Conformance.deliveryPlane (oAnchor rC₁) (f₁ - oShift t))
          (⟨insert (toPos p₁) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₁).built, ∅,
            (toPos p₁).up⟩ : State) (fun _ => ∅) := by
        rcases hitem₁ with hc₁ | hr₁
        · -- ordinary braid arm: the anchor re-bases to the landing, `step` writes the pair
          rcases hwrite₁ with ⟨-, hanW, hwinW⟩ | ⟨⟨C, hC, hCne, hCbeg, hClvl⟩, -, -⟩
          · obtain ⟨_es, σ', owed', _hrun, _hbl, hb', hs', hf', hW'⟩ :=
              BraidSched.step habove hext hgood theSlices_conn theSlices_disj
                theSlices_rkL hsched₁ (braidConforming_feet hc₁ hroute₁)
            have hst : σ' = (⟨insert (toPos p₁)
                (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₁).built, ∅,
                (toPos p₁).up⟩ : State) :=
              State.ext hb' (by rw [hs']; exact hflat₁) hf'
            rw [hst] at hW'
            have howed : owed' = fun _ => (∅ : Finset Pos) :=
              funext fun U => hW'.owedFlat rfl U
            rw [howed] at hW'
            have hanW' : oAnchor rC₁ = (toPos p₁).y + 1 := hanW
            have hwinW' : WinOf (oWindow rC₁)
                = windowStep (WinOf (oWindow rO₁)) (toPos p₁) := by
              rw [hwinW]
              exact winOf_windowStep _ _
            rw [← hanW', ← hwinW'] at hW'
            exact hW'
          · exact absurd (hc₁.braid C hC hCne hCbeg) (by omega)
        · -- retained-altitude arm: the pair is kept, and the IH's constraint aligns the
          -- schedule's anchor with the item's before `stepBlockRetained` consumes both
          rcases hwrite₁ with ⟨hforall, -, -⟩ | ⟨-, hanW, hwinW⟩
          · obtain ⟨C, hC, hCne, hCbeg, hClvl⟩ := hr₁.heldAbove
            exact absurd (hforall C hC hCne hCbeg) (by omega)
          · rw [hanch₁ hr₁.heldAbove] at hsched₁
            obtain ⟨_es, σ', owed', _hrun, _hbl, hb', hs', hf', hW'⟩ :=
              BraidSched.stepBlockRetained habove hext hgood theSlices_conn
                theSlices_disj hsched₁ (retainedBlockConforming_feet hr₁ hroute₁)
            have hst : σ' = (⟨insert (toPos p₁)
                (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₁).built, ∅,
                (toPos p₁).up⟩ : State) :=
              State.ext hb' (by rw [hs']; exact hflat₁) hf'
            rw [hst] at hW'
            have howed : owed' = fun _ => (∅ : Finset Pos) :=
              funext fun U => hW'.owedFlat rfl U
            rw [howed] at hW'
            have hwinW' : WinOf (oWindow rC₁) = WinOf (oWindow rO₁) := by rw [hwinW]
            rw [← hwinW'] at hW'
            exact hW'
      -- act `k` opens PAST act `k - 1`'s placement: `mid₀` is place-free, so the split's
      -- placement sits inside `preO`
      obtain ⟨D, hD, hDpost⟩ := last_place_prefix preO mid₀ pre₁ post₁ p₁ pes₁ f₁ pey₁
        cert₁ hsplit₁ (fun s hs => hnopl s (List.mem_append_left _ hs))
      have hDnp : ∀ s ∈ D, ∀ p' f' pes' pey' cert',
          s ≠ Conformance.TStep.place p' f' pes' pey' cert' := by
        intro s hs
        exact hpost₁ s (by rw [← hDpost]; exact List.mem_append_left _ hs)
      -- the carry: act `k - 1`'s closing pair IS act `k`'s opening pair
      have htsM : t.steps.toList = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
          (mid₁₁ ++ post₁') := by
        rw [hts₁, ← hpre₁]; simp
      have htsP : t.steps.toList = pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ ::
          (D ++ (mid₀ ++ Conformance.TStep.place p f pes pey cert :: (mid₁ ++ post'))) := by
        rw [hts, hD]; simp
      obtain ⟨hstockC, hledC⟩ := opening_carry_of_pass hterr h pre₁ D mid₁₁ post₁'
        (mid₀ ++ Conformance.TStep.place p f pes pey cert :: (mid₁ ++ post'))
        p₁ pes₁ f₁ pey₁ cert₁ htsM htsP
        (fun s hs => hnopl₁ s (List.mem_append_right _ hs)) hDnp
        (by rw [← hpre₁, hrC₁]; exact hscC₁)
        (by rw [← hD, hrO]; exact hscO)
      rw [hpre₁] at hrP₁'
      have hrOD : stepRun (obody t)
          (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D) (oinit t) = rO := by
        rw [← hD]; exact hrO
      have hrCM : stepRun (obody t)
          (pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: mid₁₁) (oinit t)
          = rC₁ := by
        rw [← hpre₁]; exact hrC₁
      rw [hrP₁', hrOD] at hstockC
      rw [hrCM, hrOD] at hledC
      -- the perch, in act `k`'s own spelling
      have hpre₁built : (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre₁).built
          = (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₁).built := by
        rw [← hpre₁, mrun_append,
          mrun_built_of_noPlace mid₀₁ _ (fun s hs => hnopl₁ s (List.mem_append_left _ hs))]
      have hbuiltEq : (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built
          = insert (toPos p₁) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₁).built := by
        rw [hD, show pre₁ ++ Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁ :: D
            = (pre₁ ++ [Conformance.TStep.place p₁ f₁ pes₁ pey₁ cert₁]) ++ D from by simp,
          mrun_append, mrun_built_of_noPlace D _ hDnp, mrun_append]
        change insert (toPos p₁) (mrun (⟨∅, ∅, toPos t.start⟩ : State) pre₁).built
            = insert (toPos p₁) (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO₁).built
        rw [hpre₁built]
      have hschedK : BraidSched (extOf (SchemOf t.blocks)) (SchemOf t.blocks)
          (theSlices (SchemOf t.blocks)) ((oPending rO).map (TofOf (oW t)))
          (WinOf (oWindow rO)) (oAnchor rC₁)
          (Conformance.deliveryPlane (oAnchor rC₁) (f₁ - oShift t))
          (⟨(mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).built,
            (mrun (⟨∅, ∅, toPos t.start⟩ : State) preO).scaf, (toPos p₁).up⟩ : State)
          (fun _ => ∅) := by
        rw [hstockC.2.2, hledC.2.2.2.1, hbuiltEq, hflat]
        exact hW₁
      refine ⟨(toPos p₁).up, oAnchor rC₁,
        Conformance.deliveryPlane (oAnchor rC₁) (f₁ - oShift t), hschedK, Or.inr ?_, ?_⟩
      · -- the route, forward through the trace from act `k - 1`'s perch
        have hroute := block_route_of_sched h pre₁ D mid₀ (mid₁ ++ post')
          p₁ pes₁ p pes f₁ pey₁ f pey cert₁ cert (by rw [hts, hD]; simp)
          (by
            intro s hs
            rcases List.mem_append.mp hs with hs' | hs'
            · exact hDnp s hs'
            · exact hnopl s (List.mem_append_left _ hs'))
          (by rw [hrOD]; exact hscO)
        rw [← hD] at hroute
        exact hroute
      · intro hex
        exact ((hanchK hex).trans hledC.2.2.2.2).symm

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
      hpre, hts, hnopl, hrO, hrP, hrP', hrC, hscO, hscC, hflat, hsl, hitem, -⟩ :=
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
