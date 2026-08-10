# Closing-round orchestrator notes (2026-08-07)

Succession record for the pure-proof closing round. Source of truth: Reflect.lean's dated
closing sections (OQ round ~16344, assembly boundary-stop ~16225, G/W/U ~15939,
certified-plane ~16115). Owner rulings: OQ2 = (c) narrowing; OQ3 = (c3) esc-plane decoupling.
Conformance.lean byte-frozen at md5 d49cf3b6239cd46636d17fd5c14ad85b.

## Stage ledger

- BASELINE (done): tree as committed. `lake build conformance` + `lake build` exit 0
  (logs/baseline-conformance.log, logs/baseline-build.log; Reflect.olean deleted first).
  AxiomCheck exit 0, all listed declarations on {propext, Classical.choice, Quot.sound}
  (logs/baseline-axiomcheck.log; 1026 axiom-dependent lines). Pin verified before and after.
- STAGE 1 (OQ2 narrowing + lock-discharge invariant): LANDED, boundary verified by orchestrator
  (builds exit 0; AxiomCheck exit 0, 1033 entries standard-three, 0 sorryAx; pin + frozen
  statements verified; diff = Braid +165/-28, Reflect +390, AxiomCheck +16).
  Handoff: logs/handoff-stage1-oq2.md. Worker report highlights: wake/unseals narrowed in both
  tiers (BraidConforming ~4844/~4880, RetainedBlockConforming ~6500/~6520); consumption sites
  fixed in BraidSched.step + stepBlockRetained via owedLive/relocked_low_delivered/PillaredMint
  contradictions; Reflect gained OLockInv section (~12622): eligible_sub, findPillar_mem,
  dropPillar_sub, advancePillar_mem, advanceAllPillars_mem, oPlace*_locks, OLockInv,
  olockInv_init/_sub, oarms_lockInv, obody_lockInv, lockInvAlong_of_pass, olockInv_not_held,
  lock_refutes_owed_gates. Flag (1) clean (no completeness consumer needs the fields for locked
  slices; progress_topped untouched). Flag (3) confirmed (advanceAllPillars covers oAband;
  residual: mid-burst forced diagonalPillar would fail loudly, no corpus instance).
  ASSEMBLY CONSUMPTION (stage 4): lockInvAlong_of_pass (compose via along_and); at
  pillarHeldPre j = true extract the .any witness pair, instantiate owed T' with toPos of its
  pillarNext cell, lock_refutes_owed_gates voids the narrowed fields, olockInv_not_held kills
  the Held disjunct.
- STAGE 2 (OQ3 esc decoupling): sub-worker to run; handoff logs/handoff-stage2-oq3.md.
  Design analysis (orchestrator recon):
  * The wall is the ITEM esc field (assembly side), not the sched. Items: BraidConforming.esc
    (~4854) at (b.y+1, certY); RetainedBlockConforming.esc (~6463) at (atop, certY).
  * Ruling (c3): esc judged at the perch-covered plane b.y+2 (post-feet.y+1) — or a carried
    guarantee plane if proofs prefer; delivery families stay at certY.
  * BraidSched must NOT gain parameters (complete_flat's frozen statement writes
    `BraidSched Ext schematic slices remaining W atop atop σ owed`). Candidate: sched
    `escape : ResidentCert … W atop (σ.feet.y + 1) σ` — post-step feet = b.up makes both rows'
    items supply exactly (row atop', b.y+2). Retained rows CANNOT supply atop+1 (perch too low)
    — that is the measured seam; do not try.
  * Landed suppliers for the assembly: resident_of_exit (Reflect ~13758),
    residentCert_of_flatEscapes_covered (~13784) — covered plane ≤ feet.y+1, atop rides free.
  * Consumers to fix: BraidSched.step (~5066 fills escape from hc.esc; destructuring at ~5522),
    retained/pillar steps (~6765, ~7004, ~7428), escape-arm consumers at ~9831, ~10846, ~11303,
    ~14034, ~14809, ~15032; flat-driver esc constructions ~11932, ~13345, ~13482, ~13627.
- STAGE 3 (OQ1 Finset bridge): not started. countAlong_of_pass (~14753), CountSide (~14742),
  oplace_count_arms (~14717) give checker-term arms; bridge to
  `(T \ insert b σ.built) = ∅ / .Nonempty` via ORender — "one membership send away".
- STAGE 4 (serve-item master lemma): consumption template verbatim at Reflect ~16265-16280;
  field-by-field supplier map at ~16204-16218 (of the certified-plane section).
- STAGE 5 (replay_menu): hypotheses = ingestion facts only; burst arms place_burst_item /
  scaffold_opens_burst_item; serve arm braidOk-keyed disjunction.
- STAGE 6 (AxiomCheck + closing handoff in Reflect.lean).

## Boundary checklist (every stage)

1. md5sum Conformance.lean == d49cf3b6239cd46636d17fd5c14ad85b.
2. git diff --stat: only Braid.lean / Reflect.lean / AxiomCheck.lean (+ logs/, untracked).
3. Frozen statements byte-identical: braid_buildable_on_foot, BraidSched.complete_flat
   (statement), replay_physics_complete, replay_physics_exact (verify via git diff hunks).
4. Delete /var/tmp/baritone-lean/lake/build/lib/lean/Reflect.olean + .trace when in doubt;
   `lake build conformance` then `lake build`, separate Docker invocations
   (-u "$(id -u):$(id -g)" -e HOME=/tmp, cache mount /var/tmp/baritone-lean/lake).
5. grep for sorry/partial/native_decide in the diff; no tombstones.
6. AxiomCheck at stage boundaries (baseline recipe), standard three axioms only.

## Java files

Fresh git status shows the Java tree CLEAN (the owner's commit evidently absorbed the landed
fix the work order mentions as uncommitted). Leave Planner.java / SliceManager.java /
PlannerTest.java strictly alone either way.

## Round (h1) — the ingestion repair (2026-08-08)

Source of truth: Reflect.lean section `(h1)` at the end of the file. Summary:

- `SolidCorr` (sound / complete-above-ground / floor) replaces the total `hsolid`
  biconditional in `ReplayInv`, `MReplay` and `ORender`. Models exhibited in-tree:
  `solidCorr_ground`, `solidCorr_of_solidLiveOf`, `replayInv_model`, `mreplay_model`
  (a literal `modelTrace` satisfying all four ingestion-shaped hypotheses of the physics
  end theorems), `solidCorr_groundUnder_model`.
- `replay_physics` / `_complete` / `_exact` re-proved; STATEMENTS byte-identical to
  logs/frozen-statements.txt (only `_complete`'s proof body gained one argument).
- The movement BFS rows are now SOUND-ONLY; their completeness halves are FALSE, and
  `canStand_complete_refuted` proves it. `climb_closed`, `walkScan_leaf`, `nonneg_of_air`
  are gone (no consumer: all fourteen call sites were `.mp`).
- FRAME SPLIT RESOLVED as a theorem: `oShift_eq_zero` / `oSh_id` / `oSchem_eq`. Write the
  master lemma at the RAW frame; do not look for a transport (a shift moves the ground plane).
- STILL OPEN: the post-state render (no `oSolid`/`oSealing` write lemma yet). `replay_menu`
  has NO WALL — (f5)'s supplier map is complete; the first draft of (h1) cited the older
  "assembly, measured" blockers and was corrected in place. The repair's only deltas to that
  map are `placedRun_of_mbody` +`hsch` (free from `hpos`) and `owedGuard_accessAll` +`hgnd`
  (`GroundUnder`, the filled-half-space premise, on the `MenuReunion` path only).
- Boundary: `lake build conformance` + `lake build` exit 0 (separate); AxiomCheck exit 0,
  1077 axiom-dependent + 24 axiom-free, standard three only, 0 sorryAx; pin
  607eb5bc703756780c80265a0d7caa33; Rules/Strategy/Progress/Interleave/Braid/Definitions
  byte-untouched. Logs: h1-build-conformance.log, h1-build-full.log, h1-build-final.log,
  h1-axiomcheck.log, h1-axiomcheck2.log.

## Round (i1) — the render construction; BOUNDARY-STOP before the master lemma (2026-08-08)

Source of truth: Reflect.lean section `(i1)` at the end of the file. Summary:

- **Item 1 of the work order (the post-state render) is COMPLETE.** `oPlaceCommit_seal` →
  `obody_place_seal` (the two writes that had no lemma: `oSealing`/`oSolid` gain the placed
  cell) and `oplace_render` (the transport to
  `⟨insert (toPos (oSh t p)) σ.built, σ.scaf, (toPos (oSh t p)).up⟩`, i.e. the state
  `BraidConforming`'s `sep`/`unseals`/`esc` are judged at). `hscaf` is NOT a hypothesis of
  it — it holds at mid-burst placements too, which is what the threading needs.
- **The construction the standing rule demanded.** `obody_render` transports the render
  across ALL seven arms (`ORenFields` + `orender_keep`/`_erase`/`_insert`, side conditions
  `mbody_place_floor`/`mbody_scaffold_floor`/`mbody_unscaffold_unbuilt`); `orender_init`
  DERIVES `ORender t (oinit t) σ₀` from `replay_physics_exact`'s own hypotheses
  (`oterr_eq_mterr` at the raw frame), so the headline gains NO ingestion premise;
  `JRen`/`jren_step`/`jren_prefix`/`replay_render` thread it to every prefix of an accepted
  run at the model state `mrun σ₀ pre` that `replay_physics`'s own induction carries.
  Effect: every `∀ σ, ORender t r σ → …` payload in the file (`MenuSide`,
  `place_menu_item`, `place_burst_item`, `menuAlong_of_pass`, …) is now about a state that
  EXISTS at the state it is read at.
- **`serve_site`** packages the first half of the standing consumption template: at any
  `.place` decomposition of an accepted trace, both loops' arms yield, `JRen` holds at pre
  AND post, and the order run stays accepted from the successor.
- **NOT started: work-order items 2 (serve-item master lemma), 3 (`GroundUnder` threading —
  nothing to thread into yet), 4 (`replay_menu`).** No wall; the stop is budget. The `(i1)`
  section carries a field-by-field measurement of the remaining distance, and names the ONE
  genuinely new lemma the master lemma still needs: `hbsub` along the run (the built set
  stays inside the schematic at every prefix), which `delivered_sound` wants and which the
  tree supplies only at the END of a run (`walkRun_built_sub`). It fits the `JRen` step
  exactly as the render does. Also named: the `owed` instantiation (rendered live-lock
  cells, so `unseals` excludes `pillarHeldPre` slices via `lock_refutes_owed_gates` while
  `guard`/`wake` need no lock condition since (f2)) and the `windowStep`/`oWindow`
  correspondence off `oPlaceCommit_braid`'s true arm.
- Boundary: `lake build conformance` + `lake build` exit 0 (SEPARATE, olean deleted between);
  AxiomCheck exit 0, **1094 axiom-dependent + 24 axiom-free**, standard three only, 0 sorryAx,
  0 sorries, no new `partial`/`native_decide`; four frozen statements byte-identical; pin
  `607eb5bc703756780c80265a0d7caa33` unchanged (PURE-PROOF round, no sweep owed);
  Rules/Strategy/Progress/Interleave/Braid/Definitions byte-untouched. Logs:
  `i1-build-conformance.log`, `i1-build-full.log`, `i1-build-final.log`, `i1-axiomcheck.log`,
  `i1-axiomcheck2.log`.

## Round (j1) — THE FINAL ASSEMBLY: `serve_item` + `replay_menu` LANDED (2026-08-08)

Source of truth: Reflect.lean section `(j1)` at the end of the file. Summary:

- **All five work-order items landed.** (1) `hbsub` along the run: `OBSub`/`obsub_init`/
  `sliceOf_schem`/`obody_bsub`/`bsub_of_render`, threaded on `JRen` — which also gained
  `OSync` and `Inv (SchemOf t.blocks) σ` (the two other run facts a mid-run consumer cannot
  recover from the renders; `jren_step` pays for `Inv` with `replay_events` + `Inv.step`,
  costing it `hpos`). (2) The two correspondences: `oOwed` (rendered live-lock population,
  `oOwed_served` = ∅ at the served slice so `gates` is unweakened, `oOwed_locked` +
  `lock_refutes_owed_gates` voids `unseals` at every U-excluded slice — the owner's
  owed-form narrowing DISCHARGED) and `WinOf`/`windowStep_of_oWindow` off
  `oPlaceCommit_braid`'s true arm. (3) `serve_item`: every accepted scaffold-free `.place`
  is a `BlockItem` (BraidConforming | RetainedBlockConforming) at the state the run visits,
  field by field off (f5)'s template. New mechanical bridges: `sealed_congr`/
  `sealedWide_congr`, `along_decompose'`, `outOfBounds_extOf` (+ fold helpers) — the last
  RETIRES `route`'s ingestion bounds, they are a theorem. (4) `GroundUnder`: nothing to
  thread — the block tiers' `route` is `PlacedRun` and their delivery is the discharge's,
  so the serve path never reaches `AccessAll`. (5) `replay_menu`, and one premise came OFF:
  `inv_of_empty_start` + `mreplay_scaf_empty` derive `hI0`.
- **`replay_menu` hypotheses (all six):** `hterr`, `hpos`, `hempty`, `h0`, `hs0` —
  ingestion-shaped, model exhibited by `menu_ingestion_model` (new, at `modelTrace`); and
  `h : Conformance.replay t = .pass x k n` — executable, witness = the corpus, not a term.
  Honest limit recorded in `(j1)`: the exhibited model has an empty block array, so the
  conclusion is vacuous THERE; a simultaneously accepted + block-placing model would need
  the replay decided in the kernel (`native_decide` barred), so that witness stays the
  corpus. Same stance as `replay_physics_*`.
- Boundary: `lake build conformance` + `lake build` exit 0 (SEPARATE, olean deleted
  between); AxiomCheck exit 0 twice, byte-identical, **1116 axiom-dependent + 25 axiom-free**,
  standard three only, 0 sorryAx, 0 sorries, no new `partial`/`native_decide`; four frozen
  STATEMENTS byte-identical; pin `607eb5bc703756780c80265a0d7caa33` unchanged (PURE-PROOF
  round, no sweep owed); Rules/Strategy/Progress/Interleave/Braid/Definitions byte-untouched.
  Logs: `j1-build-conformance.log`, `j1-build-full.log`, `j1-axiomcheck.log`,
  `j1-axiomcheck2.log`.
- NEXT TARGET, recorded and NOT started: acceptance completeness (the converse — every
  conforming run has an encoding the checker accepts), carrying (f5)'s two caveats on its
  ledger (residency at burst discharges judged against the tracked window rather than the
  pillar tiers' filtered one; the served slice not excluded). It would also retire the
  non-vacuity limit above, since it exhibits accepted traces as terms.

## Round (k1) — the ingestion FRAME: the corpus is now a witness for the menu leg (2026-08-08)

Source of truth: `Conformance.lean`'s `parseTrace` and the `shiftC3`/`shiftCert`/`shiftStep`
trio above it. A checker-only round; no proof was touched and none needed to be. Summary:

- **The defect.** Every menu-leg end theorem (`replay_menu` :18115, `serve_item` :17631,
  `replay_render` :17250, `orender_init` :17216, `replay_physics_exact` :11292) carries
  `hempty : σ₀.built = ∅`, and `terrain_ground_row` (:9134) turns that plus `MReplay` into
  "every ingested terrain cell has `y = -1`", which is what `oShift_eq_zero` (:9152) rests
  on. The Java dumper writes its test world's absolute altitudes and `parseTrace` did no
  normalization, so every trace in both corpora carried its plate at `y = 0` — measured, not
  assumed: all 182,014 traces of the two corpora have max terrain `y = 0`, min block `y = 1`,
  start `y = 1`, with no exceptions. Hence `oShift = 1 ≠ 0` and **no corpus trace satisfied
  those theorems' hypotheses**. The menu leg was quantifying over a set the corpus was not in.
- **The fix, and why it is a convention repair.** `parseTrace` now translates the whole trace
  vertically at ingestion — start, terrain, blocks, and every `TStep` (cells, the feet hint,
  the escape plane, and every coordinate inside the `Cert`; the `Cert` `Bool`s are level
  BONUSES, not levels, and are frame-independent) — by `d = -(1 + max terrain y)`, so the
  plate lands on the ground row. Terrain-empty traces have no plate and are left as written
  (`replay` skips them and `hterr` excludes them). The Java dumper is untouched, the corpora
  were NOT regenerated, and the trace files remain valid inputs: this changes which `Trace`
  value a file denotes, not the file.
- **Why the verdict cannot move, established before running anything.** The movement pass is
  y-translation-symmetric — it works in raw coordinates and every test in `movementReplay`'s
  whole range is relative (`ey != es.y + 1`, `canStand`, the BFSes); grep finds no absolute-y
  comparison anywhere in it. The order pass already shifted internally (`replay`'s
  `shift := tmax + 1`, applied via `sh` to cells and by `- shift` to `f`, `pey` and
  `t.start.y`), so pre-normalizing makes `shift` compute to 0 and the composite is the
  identity on the order-pass world. `menuAt` shares that arithmetic. Confirmed empirically:
  all 16 shard outputs byte-identical.
- **`parseTrace` appears zero times in `Reflect.lean`**, so no proof mentions it; and the
  AxiomCheck output is byte-identical to (j1)'s, which is the sharpest available statement
  that the proof surface did not move.
- **Frame evidence, taken through the model's own definitions.** A temporary `FrameProbe.lean`
  (`#eval`, deleted after the run; source and output in `k1-frameprobe.log`) ingested three
  real corpus traces — two OLD, one of them burst-carrying, and one REGEN — and reported, via
  `Reflect.oTop`/`oShift` rather than a reimplementation: max terrain `y = -1`, min block
  `y = 0`, start `y = 0`, **`oShift t = 0`**, `terrain.all (·.y == -1) = true` (literally
  `terrain_ground_row`'s conclusion), `hpos = true`, verdict still `pass`.
- **The shift is COMPUTED, not a hardcoded `-1`.** 40 corpus traces (34 burst-carrying) were
  re-dumped at four source altitudes (plate at `y` = 0, +37, -5, +1000; every y-valued field
  moved, the `Cert` bonus `Bool`s left alone) and run through the fixed checker: verdict lines
  identical across all four, and the probe reports `oShift = 0` / plate at `y = -1` / `hpos`
  for every one of them. So a corpus dumped from a differently-sited Java test world would
  land in the model's frame too, rather than silently reopening this defect.
- **One latent bug fell out.** The two mid-burst shape diagnostics (:1881, :1884) printed the
  RAW `p.str` next to the SHIFTED `btarget.str` — mixed frames in one sentence, e.g.
  "block (9,7,7) ... is not (8,6,6)" for a burst committed at raw `(8,7,6)`. The comparison
  they guard (`c != btarget`) was always between two shifted cells and was never wrong; only
  the message misled. With `shift = 0` the two frames coincide and the sentences now agree.
  This is the ONLY behavioural difference anywhere in the round, and it is confined to text.
- Boundary: `lake build conformance` + `lake build` exit 0 (SEPARATE invocations, all five
  `Reflect.olean`/`.ilean`/`.trace`/`.hash` artifacts deleted between — `Reflect` genuinely
  rebuilt, 136s, and its warning set is identical to (j1)'s); AxiomCheck exit 0 twice,
  byte-identical to each other AND to `j1-axiomcheck.log`, **1116 axiom-dependent + 25
  axiom-free**, standard three only (26 `[propext]`, 373 `[propext, Quot.sound]`, 714
  `[propext, Classical.choice, Quot.sound]`), 0 `sorryAx`, 0 sorries, 0 `ofReduceBool`/native.
  SWEEP ROUND: both corpora swept before AND after with the two binaries; all 16 shards
  byte-identical; verdict-line bars unchanged and equal to the recorded standing bars
  (OLD `722eea3320d7f158fcc6af5d569ab362` at 91,004 pass / 0 skip / 0 fail, REGEN
  `3c192ea1c72bc071b149cb75b09d4491` at 91,010 pass / 0 skip / 0 fail). The recorded bars
  REPRODUCED exactly; the recipe is `cat b1..b8 | grep -E '^(PASS|FAIL|SKIP)' | sort | md5sum`
  with the host paths left in place (no stripping) — recording it here so the next round need
  not rediscover it. Unit corpus 68 pass / 0 skip / 0 fail, output byte-identical. Tamper
  suite: baseline PASS, braidok/braidokbase PASS, all ten others FAIL with unchanged reasons;
  the only diff is quoted raw coordinates now printing one row lower. Pin MOVES:
  `607eb5bc703756780c80265a0d7caa33` → **`c3c121b0dc683b8ff6ce2405e9a26cb6`**;
  Reflect/Braid/Rules/Strategy/Progress/Interleave/Definitions/AxiomCheck byte-untouched, no
  `.java` touched. Logs: `k1-build-conformance.log`, `k1-build-full.log`, `k1-axiomcheck.log`,
  `k1-axiomcheck2.log`, `k1-sweep.log`, `k1-tamper.log`, `k1-frameprobe.log`.

## Round (l1) — the ingestion premises come off: acceptance is now the ONLY hypothesis (2026-08-08)

Source of truth: `Conformance.lean`'s new `ingestOk`/`replay` pair and `Reflect.lean`'s
"The ingestion premises, discharged by the verdict" section. An executable round: the
checker gained one test, and five hypotheses became theorems. Summary:

- **The defect, and it was not bookkeeping.** `replay_menu` (:18115), `replay_physics_exact`
  (:11292) and `replay_physics_complete` (:11274) each carried `hterr`, `hpos`, `hempty`,
  `h0 : MReplay σ₀ (minit t)` and `hs0 : MStand (minit t)` beside acceptance, and each was
  discharged by hand-argument about the corpus. Acceptance did NOT imply them, and the
  witness is executable: `tamper/baseline` plus a single extra terrain cell one row lower
  (`ingestprobe/multilevel`) **PASSES** the pre-round checker, and at that trace
  `SolidCorr.floor` is false, so `MReplay` cannot hold — a passing trace outside every end
  theorem's domain. `k1` fixed which frame a file denotes; this round fixes what the verdict
  guarantees about it.
- **The fix.** `Conformance.ingestOk t` — terrain non-empty, `terrain.all (·.y == -1)`,
  `start.y == 0`, `terrain.contains ⟨start.x, -1, start.z⟩` — and `replay` is now the
  contract in front of the replay proper (the old body, renamed `replayInFrame`, byte-for-byte
  otherwise). A violation is a `.skip`, matching the terrain-below-schematic filter's
  treatment of input-contract violations. On a single ground row the last two conjuncts ARE
  `canStand` at the terrain-only world, so the test is `canStand` written without the set.
- **What came off, and how.** `ingestOk_of_pass`/`replayInFrame_of_pass` split the wrapper
  (`orderReplay_pass` gained one line and its statement is unchanged, so all 14 call sites
  are untouched). `ingest_parts` unpacks the contract. `mreplay_of_ingest` is
  `replayInv_model` generalized from one ground cell to a whole ground row — `SolidCorr` from
  `solidCorr_ground`, the `hseal` band and `Live` from `minit_solid_iff`/`minit_sealing_iff`
  (the terrain fold's membership, both directions, which the tree had only in the `→`
  direction as `minit_solid_terrain`), the other five fields from sets that start empty —
  and it hands back `MReplay ⟨∅, ∅, toPos t.start⟩ (minit t)` AND `MStand (minit t)`.
  `hpos_of_pass` reads `oShift_eq_zero` back through the SKIP filter (`oprologue_skipTest`).
  `hempty` is not a fact about `t` at all: it is `rfl` at the chosen `σ₀`, and `hI0` comes
  with it via `inv_of_empty_start`.
- **The prize.** `replay_physics_exact_of_pass` and `replay_menu_of_pass`: the two end
  theorems' exact conclusions at `σ₀ = ⟨∅, ∅, toPos t.start⟩`, with
  `Conformance.replay t = .pass x k n` as their ONLY hypothesis. The originals are unchanged
  and still carry their five premises; the new forms sit beside them.
- **Non-vacuity, stated rather than implied.** The hypothesis is one decidable predicate and
  the corpus decides it: **all 182,014 traces** (91,004 OLD + 91,010 REGEN, plus the 68-trace
  unit corpus and the tamper baseline/braidok/braidokbase) are in the new theorems' domain —
  not a characterized subset, every passing trace. The corpus is still the witness for
  acceptance rather than an in-tree term; what changed is that there is nothing ELSE left to
  witness. `ingest_model` supplies the term half: the contract holds at a trace whose block
  array is NOT empty, which is the degeneracy `menu_ingestion_model` could not escape.
- **The census that predicted the null diff** (`l1-corpus-shape.log`): scanned on the trace
  files, all 182,014 have non-empty terrain occupying exactly ONE y level and a START whose
  floor cell is terrain and whose two body cells are not — 0 violations in either corpus.
  Hence the contract cannot move a verdict, and it does not.
- **The contract is a real test, not a no-op** (`l1-tamper.log`, ingestion probes): three
  violations built from `tamper/baseline` — an extra terrain row, START raised one, the plate
  cell under START deleted — all SKIP with the ingestion reason. Under the pre-round binary
  the first PASSED and the other two failed by accident of geometry (`walk target … not
  reachable`), which is the same "three accidents are not a premise" pattern the `MStand`
  section already records for `NoSelfFloor`.
- Boundary: `lake build conformance` + `lake build` exit 0 (SEPARATE invocations, all five
  `Reflect.olean`/`.olean.hash`/`.ilean`/`.ilean.hash`/`.trace` artifacts deleted between —
  `Reflect` genuinely rebuilt, 112s); the build's warning set is 27 entries, identical to
  (k1)'s content-for-content modulo line numbers (the new section adds none). AxiomCheck
  exit 0 twice, the two runs byte-identical, **1129 axiom-dependent + 25 axiom-free**
  (1116 + 13 new `#print axioms` rows), standard three only (26 `[propext]`, 375
  `[propext, Quot.sound]`, 728 `[propext, Classical.choice, Quot.sound]`), 0 `sorryAx`,
  0 sorries, 0 `ofReduceBool`/native, no `partial` added. The first 1147 lines of
  `l1-axiomcheck.log` are BYTE-IDENTICAL to `k1-axiomcheck.log`, so no previously recorded
  declaration moved. All four frozen STATEMENTS verified present verbatim against
  `logs/frozen-statements.txt`. SWEEP ROUND: both corpora swept before AND after with the two
  binaries; all 16 shards byte-identical; bars reproduce the standing bars exactly (OLD
  `722eea3320d7f158fcc6af5d569ab362` at 91,004 pass / 0 skip / 0 fail, REGEN
  `3c192ea1c72bc071b149cb75b09d4491` at 91,010 pass / 0 skip / 0 fail). Unit corpus 68 pass /
  0 skip / 0 fail, output byte-identical; tamper suite output BYTE-IDENTICAL (baseline,
  braidok, braidokbase PASS; the other ten FAIL with unchanged reasons). Pin MOVES:
  `c3c121b0dc683b8ff6ce2405e9a26cb6` → **`937d34d85661c75456b05e1321f69d5b`**;
  Rules/Strategy/Progress/Interleave/Braid/Definitions byte-untouched, no `.java` touched.
  Logs: `l1-build-conformance.log`, `l1-build-full.log`, `l1-axiomcheck.log`,
  `l1-axiomcheck2.log`, `l1-sweep.log`, `l1-tamper.log`, `l1-corpus-shape.log`.
- NEXT TARGET, unchanged and NOT started: acceptance completeness (the converse — every
  conforming run has an encoding the checker accepts). It would retire the last non-vacuity
  caveat outright, since it exhibits accepted traces as terms rather than as sweep evidence.

## Round (m1) — the scaffold-free tier, and the burst as an atom (2026-08-08)

Source of truth: `Reflect.lean`'s two new sections, "`replay_flat`: an accepted run is
scaffold-free at every scheduler instant" and "`replay_burst_atom`: the burst is one act of
the block tier". A PURE-PROOF round: `Conformance.lean` was not touched, so the pin does not
move and no sweep is owed. Design: `/var/tmp/burst-atom/DESIGN.md` (read-only audit of
2026-08-08); this round landed its M1, M2, M3 and M7, declined its M4 and M5, and left its
M6 (the executable round) untouched by construction. Summary:

- **M1 — `replay_flat`, and it retires a standing question.** Leg 1's unconditional success
  theorem is `BraidSched.complete_flat`, the scaffold-FREE driver; the scaffold-bearing
  `BraidSched.complete` needs `hCS : CornerServed` and a base-case `hbase` that nobody has
  discharged. `replay_flat` says the question does not arise for real traces: under
  `replay_menu`'s six premises, at EVERY prefix of an accepted trace at which the checker's
  scaffold set is empty, the model state the run visits has `σ.scaf = ∅` — and the run's
  first and last prefixes are two such. `complete_flat` discharges both extra premises on the
  spot from `σ.scaf = ∅`, so they are dead weight for accepted traces. The proof is a
  COMPOSITION, not an induction: `replay_render` renders the model state at every prefix and
  `scaf_empty_of_render` reads `σ.scaf = ∅` off it. The two endpoints are `oinit` (the loop
  starts the set empty) and `oscaf_final` — the tail's own "the finished plan leaves
  scaffolding standing" test, read off a `.pass` through `otail_pass_scaf`, the twin of
  `opending_final`.
- **M2 — the burst record's stability, the round's one genuinely new induction.**
  `obody_burst_step`: at a mid-burst step of an accepted run the recorded target never moves,
  the served flag only goes up, and ONLY a `.place` moves it at all — the five other arms are
  identities on `burst` (`oarms_*_burst`), the vanishing that would clear it is exactly the
  one that empties the set, and the scaffold that would REPLACE it is exactly the one taken
  at a scaffold-free instant, which a mid-burst step is not (`obody_of_scaf_ne`: with
  scaffolding standing the prologue is not entered at all). `oburst_span_carry` carries it
  along a span. The corollary that does the work is `oburst_span_at_most_one`: once the flag
  is up, no further placement can be TAKEN, because the flag IS the test L1 runs
  (`oPlaceBurst_shape`). "At least one" is the other end — `obody_unscaffold_burst` rejects a
  burst that breaks its cells without having served — routed through `obody_scaf_shrink`
  (only a vanishing can empty the set, so a span's last step is one).
- **M3 — the span is derived, not assumed.** `oburst_span` produces the burst's extent as a
  LEAST index: a closing index exists because `oscaf_final` says the run's last state has an
  empty scaffold set, and `Nat.find` takes the first one. Leastness is exactly what makes the
  interior scaffolded at every proper prefix. This is what keeps the atom theorem's premise
  set at `replay_menu`'s six: no `BurstSpan` structure is introduced as a hypothesis, so
  nothing new has to be exhibited.
- **M7 — `replay_burst_atom`.** The owner's ruling ("in the middle of a burst isn't a valid
  state, they need to be treated as an atom") as a forward statement about a trace. At every
  scaffold-free instant at which an accepted trace opens a burst there are `mid`, `mid₀`,
  `mid₁`, `post` and a served block `b` with: `rest = mid ++ post`;
  `mid = mid₀ ++ .place b … :: mid₁`; the span closes scaffold-free and stands scaffolded at
  every proper prefix; `mid₀ ++ mid₁` contains no placement at all; the opening state's burst
  record is `some (oSh t b, false)`; and on the MODEL side `(mrun σ₀ pre).scaf = ∅`, the built
  set across the whole span grows by exactly `insert (toPos b)`, and the scaffold set returns
  to its starting value. The last is B4 of the design and it is free rather than an induction:
  both ends of a span are the instants where `oScaf` is empty, `replay_flat` turns each into
  `σ.scaf = ∅`, and `∅ = ∅` — nothing tracks an insert against an erase.
- **`_of_pass` forms, matching (l1).** `replay_flat_of_pass` and `replay_burst_atom_of_pass`
  take `Conformance.replay t = .pass x k n` as their ONLY hypothesis, via `ingest_parts` /
  `mreplay_of_ingest` / `hpos_of_pass` at `σ₀ = ⟨∅, ∅, toPos t.start⟩`.
- **What did NOT land, and why.** (a) `PlacedRun` — the design's own §1.4. The atom's
  conclusion is deliberately the STATE content, not `BraidConforming.route`'s field:
  `PlacedRun` additionally asks `σ'.feet = w.up` at the span's end and the pinned checker does
  not forbid a `.walk` between the served `.place` and the closing vanishings. That is the
  design's M6, an executable round, explicitly out of this round's scope. (b) M5, the
  span-generic `WalkRun`: worth having but only reaches `PlacedRun`-minus-feet without M6, so
  it was left with M6. (c) M4's two extractions (`pillarLocked = false` at the serve; no
  `.ret` inside a span) — both independently useful, neither needed by the statements above;
  the `.ret` one wants a new `oScaf ≠ ∅ → mScaf ≠ ∅` bridge into the movement loop.
- **What M6 would change, recorded for the successor.** Two tests, both measured free on both
  corpora by the design's §A: (1) a `.scaffold` while a burst is live must advance the
  BURST'S OWN column (`Conformance.lean`'s `.scaffold` arm selects by
  `pillarChoices.find? (pillarNext · == some c)` and never consults `burst`); (2) reject
  `.walk`/`.ret` while `burst = some (_, true)`. Test 1 buys the ruling's literal "and
  nothing else"; test 2 buys `PlacedRun`'s feet conjunct and hence `route`. Neither was
  written this round — `Conformance.lean` is byte-frozen at the (l1) pin.
- **Non-vacuity, through the model's own definitions.** The standing rule wants more here
  than `replay_menu` needs, because the atom's conclusion is GUARDED ("the trace has a
  `.scaffold` at a scaffold-free instant") and a theorem about bursts is worth nothing if
  accepted traces have no bursts. Layer 1 (the design's Python census): 48,509 / 91,004 OLD
  and 48,515 / 91,010 REGEN traces are burst-carrying, 425,829 spans. Layer 2, required
  before recording and RUN (`logs/m1-burstprobe.log`, a temporary `BurstProbe.lean` deleted
  after the run, in the style of (k1)'s `FrameProbe.lean`): three accepted corpus traces
  walked through `Reflect.obody`/`oScaf`/`oBurst` rather than a re-implementation — 7 + 13 +
  10 = **30 spans, every one** opening scaffold-free, closing scaffold-free, scaffolded at
  every interior instant, with **exactly one** placement, and with the burst record's target
  CONSTANT from the opening scaffold through the serve and its flag going `false → true →`
  cleared at the close. Every span has length ≥ 3, so the atom's interior clause (which is
  vacuous at length 1) is checked where it says something; and the same traces carry 41 / 86 /
  54 scaffold-FREE instants, so `replay_flat`'s prefix quantifier fires in bulk on interior
  instants and not merely at the two endpoints it proves for itself. The acceptance premise's
  witness is unchanged and is the whole sweep: all 182,014 traces are in the `_of_pass`
  forms' domain.
- Boundary: `lake build` exit 0 (~113s, `Reflect` genuinely rebuilt); the build's warning set
  is 27 entries, IDENTICAL content-for-content to (l1)'s (the new sections add none — the four
  new-material long lines and the uncommented `maxHeartbeats` were fixed before recording).
  `lake env lean AxiomCheck.lean` exit 0 twice, the two runs BYTE-IDENTICAL,
  **1153 axiom-dependent + 28 axiom-free** (1129 + 25 before; 27 new `#print axioms` rows),
  standard three only (27 `[propext]`, 384 `[propext, Quot.sound]`, 739
  `[propext, Classical.choice, Quot.sound]`), 0 `sorryAx`, 0 sorries, 0 `ofReduceBool`/native,
  no `partial` added. The first 1147 lines of `m1-axiomcheck.log` are BYTE-IDENTICAL to
  `l1-axiomcheck.log`, so no previously recorded declaration moved. All four frozen STATEMENTS
  verified present verbatim against `logs/frozen-statements.txt`. PURE-PROOF ROUND:
  `Conformance.lean` byte-frozen at the (l1) pin `937d34d85661c75456b05e1321f69d5b`, so no
  sweep, no unit run and no tamper run is owed and none was performed;
  `Rules`/`Strategy`/`Progress`/`Interleave`/`Braid`/`Definitions` byte-untouched against
  `git show HEAD:`; no `.java` touched. Logs: `m1-build-full.log`, `m1-axiomcheck.log`,
  `m1-axiomcheck2.log`, `m1-burstprobe.log`.
- NEXT TARGET, unchanged: acceptance completeness (every conforming run has an encoding the
  checker accepts). Nearest cheap successor: the design's M6 as an executable round, which
  turns `replay_burst_atom`'s state content into `PlacedRun` and hence into
  `BraidConforming.route`'s second disjunct — at which point a burst serve is an ordinary
  `BlockItem` at the burst's OPENING state and `replay_menu`'s burst arm can be REMOVED
  rather than added to.

## Round (n1) — the burst contract, and the atom as a `PlacedRun` (2026-08-08)

Source of truth: `Conformance.lean`'s `.walk`/`.ret`/`.scaffold` arms and `Reflect.lean`'s
two new blocks ("The burst contract's two new tests, read back" and "The span run"), plus the
extended `replay_burst_atom`. A TWO-PHASE round: an executable phase that moves the pin, then
a proof phase on top of it. Design: `/var/tmp/burst-atom/DESIGN.md`; this round landed its M6
and M5, extended its M7 to `PlacedRun`, and did NOT land M7's fold (see the last bullet).
Summary:

- **Phase A, tightening 1 — ONE COLUMN PER BURST.** The `.scaffold` arm selected its pillar
  record by `pillarChoices.find? (pillarNext · == some c)` and never consulted `burst`, so a
  burst that interleaved cells of two committed columns was accepted and its interior was no
  single column's run. `Conformance.burstOffColumn` is the test: when a burst is live, the
  record `find?` selects must be the burst's OWN column. The earlier round that declined this
  asked for a corpus experiment first; the experiment is this round's sweep.
- **Phase A, tightening 2 — NO MOVEMENT AFTER THE SERVE.** `.walk` and `.ret` are rejected
  while `burst = some (_, true)` (`Conformance.burstServed`), mirrored in `oarms` so the
  reflected loop still matches — `orderReplay_eq`'s seven-`rfl` bridge survived untouched.
  A bundle vanishes its column from the perch the placement left the player on, which is the
  executable half of `placeEntryBlock`'s `feet = b.up`.
- **The measurement is the artifact's, not a script's.** The design's span census came from a
  Python re-implementation and was explicitly flagged as needing re-derivation. Sweeping the
  TIGHTENED binary is that re-derivation: both corpora before and after with the two binaries,
  all 16 shards BYTE-IDENTICAL, bars unmoved (OLD `722eea3320d7f158fcc6af5d569ab362`, REGEN
  `3c192ea1c72bc071b149cb75b09d4491`), 182,014 pass / 0 skip / 0 fail. Both tightenings are
  free, and the number that says so is the checker's own.
- **Three tamper cases, and one of them shows the gap was REAL.** `walkafterserve` = baseline
  plus ONE inserted no-op walk between the served `.place` and the vanishings: PASSED before,
  FAILs now. `twocolumn` = baseline plus a `diag1` commitment on `(9,7,7)` whose only cell is
  the burst's second cell, recorded mid-burst once that cell's support is solid, plus the
  abandonment of the burst's own record so nothing downstream notices: **PASSED before** —
  the pre-round checker really did accept a two-column burst, which the design had argued
  definitionally but not exhibited — and FAILs now with the one-column message. `twoplacefeet`
  = a second placement at the player's OWN FEET with no walk between, which restores the
  coverage of L1's SECOND-placement message.
- **One existing tamper's REASON moved, and it is the tightening working.** `twoplace`'s
  fixture inserts `W 8 8 7` before its second placement (the perch of the served block is a
  stance of no other schematic cell — checked for all 15 bursts of that fixture), so the walk
  test now fires one step before L1. Verdict unchanged (FAIL); message is now the walk one.
  `twoplacefeet` is the repair, not a rewrite of `twoplace`, which is byte-untouched.
- **Phase B, M5 — `jren_run` / `replay_span_run`, the span run.** `movementReplay_walkRun`
  runs the physics induction over the WHOLE step list; `jren_prefix` already walks the joint
  correspondence to any prefix and throws the events away. Keeping them gives a blocky
  `WalkRun` between ANY two decomposition points of an accepted trace, at no new premise.
- **Phase B, the feet conjunct — and it needs BOTH tightenings, not one.**
  `oburst_span_after_serve`: after the serve nothing moves the player. `.walk`/`.ret` are the
  new rejections; a second `.place` is L1's; and a `.scaffold` — which the brief's two tests
  do not name and which `mstep` WOULD move `feet` with — is refused by the two tests TOGETHER:
  the one-column test forces the cell onto the burst's own column, and that column's target is
  now BUILT, which `checkPillarChoice` rejects. Tightening 2 alone would not have bought the
  `feet` conjunct.
- **`replay_burst_atom` now concludes `PlacedRun`** at the burst's OPENING state, in
  `replay_menu`'s own vocabulary (`extOf (SchemOf (t.blocks.map (oSh t)))`), beside the two
  state equalities it already had and a new explicit `feet = (toPos b).up`. That is literally
  `ShapeFits.placeEntryBlock`'s conclusion and literally `BraidConforming.route`'s second
  disjunct. `replay_burst_atom_of_pass` carries the same two new conjuncts.
- **The fold did NOT close, and the reason is not `route`.** `BraidConforming` has three more
  fields whose checker suppliers are `scafLive.isEmpty`-gated and so do not fire at a mid-burst
  `.place` at all: `entrySeal` (`entrySealOk` is skipped for a burst target — `checkPillarChoice`
  runs its own seal loop instead), `sep` (`reserveUntouchedOk`), and the window/anchor pair
  `guard` is judged against (a burst's anchor rule runs at the CLOSING vanish and its delivery
  obligations discharge there). `MenuSide`'s `Conforming` half carries `(oScaf r).isEmpty =
  true` inside its payload, so the positional item is not exported mid-burst either. The
  remaining distance is therefore a re-derivation of those three fields from the closing
  state's discharges and from the pillar row — NOT a re-run of `serve_item`'s template at
  another state, which is what the design projected.
- **Non-vacuity, through the model's own definitions** (`logs/n1-burstprobe.log`, a temporary
  `BurstProbe.lean` deleted after the run, in the style of (m1)'s). Three accepted corpus
  traces, 30 spans, walked through `Reflect.obody`/`oScaf`/`oBurst`/`oBuilt` and `mstep`/`mrun`
  rather than a re-implementation. Every span: the post-serve suffix `mid₁` is NON-EMPTY
  (lengths 1, 2 and 5 — so `oburst_span_after_serve`'s `∀ s ∈ mid₁` says something) and
  contains only `U` and `K` steps; `oBurst` after the serve is `some (bt, true)` and `oBuilt`
  there contains `bt`, so both of that lemma's hypotheses hold at real states; the model's feet
  at the span's end EQUAL `(toPos b).up` (30/30); the served cell is unbuilt at the opening
  state and `built` grows by exactly 1, so `PlacedRun`'s insert is a real insert; `scaf` is
  empty at both ends; and the feet at the two ends DIFFER in every span, so the run is not the
  trivial one. The acceptance premise's witness is unchanged and is the whole sweep.
- Boundary: `lake build conformance` + `lake build` exit 0 (SEPARATE invocations, all five
  `Reflect.olean`/`.olean.hash`/`.ilean`/`.ilean.hash`/`.trace` artifacts deleted between);
  the build's warning set is 27 entries, IDENTICAL content-for-content to (m1)'s (the new
  material adds none). `lake env lean AxiomCheck.lean` exit 0 twice, the two runs
  BYTE-IDENTICAL, **1165 axiom-dependent + 29 axiom-free** (1153 + 28 before; 13 new
  `#print axioms` rows, one of them a `def` with no axioms), standard three only, 0 `sorryAx`,
  0 sorries, 0 `ofReduceBool`/native, no `partial` added. The first 1187 lines of
  `n1-axiomcheck.log` are BYTE-IDENTICAL to `m1-axiomcheck.log`, so no previously recorded
  declaration moved. All four frozen STATEMENTS verified present verbatim against
  `logs/frozen-statements.txt`. SWEEP ROUND: both corpora swept before AND after with the two
  binaries, all 16 shards byte-identical, bars reproduce the standing bars exactly (91,004 /
  91,010 pass, 0 skip, 0 fail); unit corpus 68 pass, output byte-identical; tamper suite 16
  cases, the thirteen of record unchanged in verdict (one changed in REASON, above) and the
  three new ones behaving as designed. Pin MOVES: `937d34d85661c75456b05e1321f69d5b` →
  **`11f4ea438a6340e40594098f54dc2cb7`**;
  `Rules`/`Strategy`/`Progress`/`Interleave`/`Braid`/`Definitions` byte-untouched against
  `git show HEAD:`; no `.java` touched. Logs: `n1-build-conformance.log`, `n1-build-full.log`,
  `n1-axiomcheck.log`, `n1-axiomcheck2.log`, `n1-sweep.log`, `n1-tamper.log`,
  `n1-burstprobe.log`.
- NEXT TARGET, unchanged: acceptance completeness (every conforming run has an encoding the
  checker accepts). Nearest cheap successor is now the fold's three gated fields, priced in
  the bullet above.

## Round (o1) — the burst's window, and the fold's real boundary (2026-08-08)

Source of truth: `Reflect.lean`'s new section "`replay_burst_window`: the burst's tracked
pair, and where its obligations discharge" and its boundary note. A PURE-PROOF round:
`Conformance.lean` was not touched, so the pin does not move and no sweep is owed. The task
was to close the distance (n1) reported — three `BraidConforming` obligations whose checker
suppliers are `scafLive.isEmpty`-gated and do not fire at a mid-burst `.place`. Summary:

- **The three do not split evenly, and that is the round's finding.** (n1) priced all three
  as "a re-derivation at the closing state". Exactly ONE of them is. The window/anchor pair
  re-derives and is now a theorem; `sep` and `entrySeal` are not re-derivations at all —
  the checker never asks them for a burst target at ANY state, and nothing it does ask
  implies them. So the fold is a CHECKER CHANGE away, not a proof away.
- **`replay_burst_window`, the one that lands.** At every burst opening of an accepted
  trace: the checker's ledger (`built`, `begun`, `pending`, the tracked window/anchor pair,
  the held delivery slot) is FROZEN from the opening scaffold to the served block, so every
  built-set-keyed test the mid-burst `.place` runs is a test at the burst's opening state;
  the serve HOLDS the tracked pair rather than re-basing it (the routing slot is the gated
  one); the CLOSING vanish applies the braidOk-keyed anchor rule, giving exactly `windowStep`
  at the served block computed from the window the burst OPENED with; and the held delivery
  and residency obligations are discharged at that state. Premises: `hterr` and acceptance —
  no ingestion premise and no model state appear in the statement, so `_of_pass` is two
  lines.
- **The pieces.** `OMenuFields` + six `oarms_*_frozen` arms + `obody_menu_of_scaf_ne` +
  `oburst_frozen` (interior invariance — the formal content of "the middle of a burst is not
  a state anything decides at"; with scaffolding standing `obody_of_scaf_ne` says the
  prologue is not entered at all, so nothing is discharged in there either);
  `OPlaceBurstDossier` + the six-layer `_dossier_ne` chain (the mid-burst twin of
  `OPlaceDossier`: the two clauses the checker gates away are replaced by the FRAME);
  `oarms_unscaffold_window`/`_slots` (the anchor rule and the surviving slots at the close);
  `braidOk_pending_self` (the router's verdict is blind to the served slice leaving
  `pending`, so the closing verdict IS the opening state's — which is the list
  `braidOk_sound` consumes). `deliv_discharged`/`esc_discharged` are used UNCHANGED: a
  burst's closing state is scaffold-free, which is exactly their hypothesis.
- **The boundary, stated exactly.** `sep`: `Data.reserveUntouchedOk` has one call site,
  `Conformance.lean`'s `.place` arm behind `if scafLive.isEmpty && !D.reserveUntouchedOk …`;
  the closing vanish does not run it and the run's next scaffold-free `.place` runs it at a
  strictly larger built world. `reserveOk`, which the burst's `.place` DOES run ungated,
  gives only the weaker `Reserved` (`ReserveUntouched.reserved` is one-way). `entrySeal`:
  `Data.entrySealOk` has one call site behind the same guard, and the comment there ("a
  burst's target runs `checkPillarChoice`'s own seal loop instead") is about a DIFFERENT
  statement — that loop tests `∀ p ∈ T, p.down ∉ C ∧ p.down.down ∉ C` (`PillarChoiceSide.
  noseal`, T does not sit over a begun slice) where `entrySeal`'s second conjunct asks
  `∀ q ∈ C, q.down ∉ T ∧ q.down.down ∉ T`, and it carries no gate-box clause where
  `entrySeal`'s first conjunct is `∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q`. `gatesOk` does not
  close it either: it says a schematic gate cell of T is BUILT, and the configuration
  `entrySealOk`'s first conjunct exists to reject is a gate cell that is built AND belongs
  to a begun pending slice.
- **What the rest of `BraidConforming` costs, recorded field by field** (the boundary note
  in `Reflect.lean` carries the same list). `mem`/`block`/`unbuilt`/`gates`/`elig`/`post`/
  `nf` from the mid-burst `.place`'s own ungated tests at the opening state by interior
  invariance; `route` from `replay_burst_atom`'s `PlacedRun`; `braid`/`certLe`/`guard`/
  `wake`/`unseals`/`cont`/`esc` from this round's discharge, with `serve_item`'s conversion
  chain still to be lifted out of its proof and re-run at the closing state's fields — an
  ASSEMBLY, since that chain is already stated for any window the tracked list renders into
  (`hguard`/`hwake`/`hunseal`/`hescR` quantify over `Pwin`, `windowStep_of_oWindow` is the
  renderer). Not written this round, and not claimed.
- **What was NOT done, deliberately.** No folded theorem. A `burst_serve_item` stated with
  `sep` and `entrySeal` as hypotheses was considered and REJECTED: it would read as the
  fold and is not one — the hypotheses would be exactly the unproved part, dressed as
  premises. `PillarOperational`'s `guard`/`esc` were not chased (the owner's ruling puts
  them at a state nothing decides at). `replay_menu` is untouched.
- **Non-vacuity, through the model's own definitions** (`logs/o1-burstprobe.log`, a
  temporary `BurstProbe.lean` deleted after the run, in the style of (m1)/(n1)). Three
  accepted corpus traces, 30 burst spans, read through `Reflect.obody`/`oScaf`/`oBurst`/
  `oWindow`/`oAnchor`/`oD.braidOk`/`oD.deliveryDomains` rather than a re-implementation.
  Every span: the ledger is frozen across the interior (30/30), the closing pair IS
  `windowStep`-of-the-opening-pair (30/30), and the OPENING window is non-empty (1 to 7
  cells, so `windowStep W b` is a genuine step and not `insert b ∅`). The router's TRUE arm
  is the live one in all 30 — the retained arm of conjunct (C) is not exercised by these
  traces, which is recorded rather than glossed. The delivery discharge is non-vacuous in
  23 of 30 spans (G/W domain 1 to 4); the U family is empty in all 30, so the `unseals` half
  of the discharge says nothing on these traces. And the two SKIPPED tests, evaluated at the
  states the checker would have run them at, would both have PASSED in all 30 — which is the
  executable round's corpus price on this sample, measured through the model's definitions
  rather than by a script. This is 3 traces / 30 spans, NOT a corpus sweep, and is reported
  as such: a 120-trace aggregate over both corpora was attempted through the same
  definitions and ABANDONED — the Lean interpreter had not finished after ~50 minutes at
  100% CPU with memory still climbing, so a wider layer-2 measurement wants a `lean_exe`
  driver rather than `#eval`, and the executable round that ungates the two tests will get
  the number for free from its own sweep anyway.
- Boundary: `lake build` exit 0 (~110s, `Reflect` genuinely rebuilt); the build's warning set
  is 27 entries, BYTE-IDENTICAL as a set to the round-start build's (`diff` clean). `lake env
  lean AxiomCheck.lean` exit 0 twice, the two runs BYTE-IDENTICAL, **1192 axiom-dependent +
  29 axiom-free** (1165 + 29 before; 27 new `#print axioms` rows, none of them axiom-free),
  standard three only (30 `[propext]`, 412 `[propext, Quot.sound]`, 747 `[propext,
  Classical.choice, Quot.sound]`), 0 `sorryAx`, 0 sorries, 0 `ofReduceBool`/native, no
  `partial` added. The first 1200 lines of `o1-axiomcheck.log` are BYTE-IDENTICAL to
  `n1-axiomcheck.log`, so no previously recorded declaration moved. All four frozen
  STATEMENTS verified present verbatim against `logs/frozen-statements.txt` (block 3's
  recorded PROOF BODY differs by the `hs0` argument `(h1)` threaded through
  `schemOf_sub_built`; that drift is at `git HEAD` too and is not this round's). PURE-PROOF
  ROUND: `Conformance.lean` byte-frozen at the (n1) pin
  `11f4ea438a6340e40594098f54dc2cb7`, so no sweep, no unit run and no tamper run is owed and
  none was performed; `Rules`/`Strategy`/`Progress`/`Interleave`/`Braid`/`Definitions`
  byte-untouched against `git show HEAD:`; no `.java` touched. Logs: `o1-build-full.log`,
  `o1-axiomcheck.log`, `o1-axiomcheck2.log`, `o1-burstprobe.log`.
- NEXT TARGET, unchanged: acceptance completeness. The nearest cheap successor is now an
  EXECUTABLE round: remove (or burst-qualify) the two `scafLive.isEmpty &&` guards on
  `entrySealOk` and `reserveUntouchedOk` so both also run at a mid-burst first serve, sweep
  both corpora against the standing bars, and then the fold is the assembly named above.

## Round (p1) — the two skipped tests fire at a burst serve, and buy `sep`/`entrySeal` (2026-08-09)

Source of truth: `Conformance.lean`'s `.place` arm (the two `if`s at `:1978` and `:2027`) and
`Reflect.lean`'s new blocks ("The two menu tests that a burst's served block now answers" and
"`replay_burst_sep_entry`"). A TWO-PHASE round: an executable phase that moves the pin, then a
proof phase on top of it. This is the executable successor (o1) named. Summary:

- **Phase A — the guards come off, and the gap they hid was real.** `Data.entrySealOk` and
  `Data.reserveUntouchedOk` each had exactly one call site, both behind `scafLive.isEmpty &&`,
  so for a burst's served block the checker asked NEITHER at any state: the closing vanish does
  not run them and the next scaffold-free `.place` runs them at a strictly larger built world.
  Both guards are DELETED. `scafLive.isEmpty` is `burst.isNone` (the loop's own `OBurstInv`), so
  deleting the guard is exactly "ask them at a burst serve too", and it is the owner's ruling
  applied: a burst is ONE act judged at its opening state, so the questions a scaffold-free
  serve answers its block must be answered for a burst's block.
- **The state they are asked at IS the opening state, checked rather than assumed.** Both tests
  read `built`, `begun`, `pending` and the served index and NOTHING else — `D` is fixed for the
  run — and those three are the first three fields `OMenuFields` freezes, so (o1)'s
  `oburst_frozen` covers every input either test consults. `reserveUntouchedOk` is read at the
  arm's POST state, which mid-burst is the opening world plus the one block the act serves —
  which is literally `BraidConforming.sep`'s state. Nothing either test reads is
  interior-variant; had one been, the design would have changed and the round would have stopped.
- **`checkPillarChoice`'s own seal loop STAYS, and the round says why.** It tests
  `∀ p ∈ T, p.down ∉ C ∧ p.down.down ∉ C` (no begun slice's cell one or two BELOW a cell of the
  committed target) where `entrySeal`'s mirror conjunct asks `∀ q ∈ C, q.down ∉ T ∧ q.down.down
  ∉ T`, and it carries no gate-box clause where `entrySeal`'s first conjunct is
  `∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q`. Neither implies the other, and they are asked at two
  different instants (the pillar commitment and the serve). The `entrysealburst` fixture below
  exercises BOTH: its construction had to move a `K` line past the new placement precisely
  because the pillar loop rejects the commitment the entry seal would later have caught.
- **The acceptance criterion, and it was met.** Both corpora swept before AND after with the two
  binaries: all 16 shards BYTE-IDENTICAL, bars reproduce the standing bars exactly
  (`722eea3320d7f158fcc6af5d569ab362` / `3c192ea1c72bc071b149cb75b09d4491`), 182,014 pass / 0
  skip / 0 fail. NOTHING newly fails; the tightening is free. Unit corpus 68 pass, output
  byte-identical.
- **The entry seal, watched rejecting a burst serve.** New tamper `entrysealburst`: `baseline`
  plus one schematic cell welded to the bottom slice and its placement deferred past the first
  burst, so slice 0 — which owns a schematic gate cell of the burst's target slice — is still
  BEGUN and PENDING when the burst serves. PASSES on the pre-round binary (the gap was real, and
  this exhibits it by construction) and FAILs on the post-round binary with the ENTRY-SEALED
  message. The suite is 17 cases; exactly this one moves, the other sixteen byte-identical in
  verdict AND reason.
- **The reserve half has NO tamper, and that is reported rather than glossed**
  (`logs/p1-reserve-tamper.log`). The reason is structural and was measured through the
  checker's own definitions: `reserveOk`, which the burst's `.place` already ran UNGATED,
  forbids beginning a slice that owns ALL of a live ring's surviving direct supports, so a
  `reserveUntouchedOk` violation needs a ring whose supports span TWO pending slices, both
  begun. Static scan of 8,000 corpus traces: 21 such rings exist. Replay scan of the same
  8,000 at burst serves: 88 post-states one pending-drainer away from a violation, 23 of them
  also `reserveOk`-safe — and in every one the drainer had already completed, which is exactly
  why the test holds. Three constructions were attempted and the first two died on `reserveOk`
  / `checkPillarChoice`'s `frozen`; the third (`trace-8100824751576058-9699`, a genuine
  two-owner ring at a burst serve) is a real three-way reorder and was left for a successor.
  So the test now RUNS at every burst serve and was evaluated there on all 182,014 accepted
  traces, but nobody has watched it reject. Open item, not a pass.
- **Phase B — `replay_burst_sep_entry`.** The two `BraidConforming` fields (o1) recorded as
  ABSENT are theorems now, at the burst's OPENING state: `sep` as `ReserveUntouched … ⟨insert b
  σ.built, σ.scaf, b.up⟩` — literally the field's own post-state — and `entrySeal` as its inner
  conjunction, both directions, over the opening state's pending menu. The suppliers are the two
  new `hscaf`-free chains (`obody_place_untouched`, `obody_place_entrySeal`: the arm's two
  verdicts read off ANY accepted `.place`, chained up the six layers with no scaffold hypothesis
  at all), `replay_burst_window`'s conjunct (A) to move them to the opening ledger, and three
  `replay_render` renders. The one arithmetic step — that the opening MODEL built set is the
  mid-burst one — is read back through two of those renders and the checker's own frame
  (`oBuilt rP = oBuilt rO`), so `Finset.ext` closes it; no model-side induction. `_of_pass` form
  beside it, acceptance the only hypothesis.
- **The fold did NOT close, and the obstruction is named exactly.** `burst_serve_item` needs, on
  top of this round's two: `route` (have it — `replay_burst_atom`'s `PlacedRun`); the ledger half
  `mem`/`block`/`unbuilt`/`gates`/`elig`/`post`/`nf` (the mid-burst `.place`'s own ungated tests,
  transported by interior invariance — mechanical, not written); and
  `braid`/`certLe`/`guard`/`wake`/`unseals`/`cont`/`esc`, which is the ASSEMBLY (o1) priced: a
  lift of `serve_item`'s `hmemGW`/`hdelGW`/`hdelU`/`hguard`/`hwake`/`hunseal`/`hescR` block out
  of its proof and a re-run at `replay_burst_window`'s closing-state fields. The concrete
  blocker met this round: `replay_burst_window` exports `oBuilt rC` and `oBegun rC` but NOT
  `oPending rC`, and `serve_item`'s chain needs the post-state pending list at the discharge
  state; supplying it means either re-running the window's span preamble to export the
  post-serve freeze over `mid₁`, or reconciling `replay_burst_window`'s span with
  `replay_burst_atom`'s (a least-index uniqueness argument). Neither was attempted. `replay_menu`
  is UNTOUCHED, and no theorem was stated with the unproved parts dressed as hypotheses.
- **Non-vacuity.** `replay_burst_sep_entry` inherits `replay_menu`'s exact premise set plus the
  guard "the trace has a `.scaffold` at a scaffold-free instant", whose witness is (m1)'s
  measurement: 48,509 / 91,004 OLD and 48,515 / 91,010 REGEN traces are burst-carrying. The
  conclusion is not vacuous on the guard's own terms either — (o1)'s probe evaluated both
  skipped tests at the states the checker now runs them on and both PASSED in 30/30 spans, and
  this round's sweep is that measurement at corpus scale. The `entrySeal` row's antecedent
  `¬ Begun σ T` is real rather than always-false: (n1)'s probe found the served cell unbuilt at
  the opening state in 30/30 spans, and the `entrysealburst` fixture is a trace where the row's
  conclusion is FALSE and the checker rejects — the sharpest available evidence that the row
  says something. What is NOT exercised on any sample: the two-owner reserve shape (above).
- Boundary: `lake build conformance` + `lake build` exit 0 (SEPARATE invocations, all five
  `Reflect.olean`/`.olean.hash`/`.ilean`/`.ilean.hash`/`.trace` artifacts deleted between —
  `Reflect` genuinely rebuilt, 123s); the build's warning set is 27 entries, IDENTICAL
  content-for-content to (o1)'s (`diff` clean modulo line numbers; the three unused-simp-argument
  warnings are pre-existing and sit above the new material). `lake env lean AxiomCheck.lean`
  exit 0 twice, the two runs BYTE-IDENTICAL, **1204 axiom-dependent + 29 axiom-free** (1192 + 29
  before; 12 new `#print axioms` rows), standard three only (30 `[propext]`, 422
  `[propext, Quot.sound]`, 749 `[propext, Classical.choice, Quot.sound]`), 0 `sorryAx`, 0
  sorries, 0 `ofReduceBool`/native, no `partial` added (`Conformance.lean`'s two are `menuAt` and
  `main`, both pre-existing and outside the proof surface). The first 1200 lines of
  `p1-axiomcheck.log` are BYTE-IDENTICAL to `o1-axiomcheck.log`, so no previously recorded
  declaration moved. All four frozen STATEMENTS verified present verbatim against
  `logs/frozen-statements.txt` — and block 3's recorded PROOF BODY, which had drifted from the
  tree by the `hs0` argument to `schemOf_sub_built` since before (o1) and is present at `git HEAD`
  too, is now REPAIRED IN THE RECORD (the theorem was not touched). SWEEP ROUND: both corpora
  swept before AND after with the two binaries, all 16 shards byte-identical, bars reproduce the
  standing bars exactly (91,004 / 91,010 pass, 0 skip, 0 fail); unit corpus 68 pass, output
  byte-identical; tamper suite 17 cases, sixteen byte-identical and one new PASS→FAIL. Pin MOVES:
  `11f4ea438a6340e40594098f54dc2cb7` → **`f80450af2e22414ef8efe0d025563a33`**;
  `Rules`/`Strategy`/`Progress`/`Interleave`/`Braid`/`Definitions` byte-untouched against
  `git show HEAD:`; no `.java` touched. Logs: `p1-build-conformance.log`, `p1-build-full.log`,
  `p1-axiomcheck.log`, `p1-axiomcheck2.log`, `p1-sweep.log`, `p1-tamper.log`,
  `p1-reserve-tamper.log`.
- NEXT TARGET, unchanged: acceptance completeness. Nearest cheap successors, in order: (1) export
  `oPending rC` from the burst window and lift `serve_item`'s conversion chain — that is the
  whole remaining distance to `burst_serve_item`; (2) finish the two-owner reserve tamper from
  `trace-8100824751576058-9699`.

## Round (q1) — THE FOLD: every schematic placement is a block-tier menu item (2026-08-09)

Source of truth: `Reflect.lean`'s new material — `burst_window_of_span` (beside
`replay_burst_window`, whose statement is now its corollary) and the new section "The fold:
every schematic placement is a block-tier menu item" (`place_decomp_unique`,
`burst_serve_item`, `obody_scaf_grow`, `last_flat_scaffold`, `replay_menu_folded`), plus the
two `_of_pass` forms. A PURE-PROOF round: `Conformance.lean` was not touched, so the pin does
not move and no sweep is owed. The task was (p1)'s named blocker and the assembly behind it.
Summary:

- **The fold closed.** `replay_menu_folded`: for EVERY `.place` of an accepted trace there is
  a scaffold-free prefix `preO` and an ACT `mid₀ ++ .place … :: mid₁` — empty on both sides
  at a scaffold-free serve, the burst's own span mid-burst — that carries exactly that one
  placement, runs from a scaffold-free state to a scaffold-free state (`(oScaf rO).isEmpty`,
  `(oScaf rC).isEmpty`, `(mrun σ₀ preO).scaf = ∅`), and IS a `BlockItem` at the state it
  starts from. The parameters are the same on both sides of the old split — the pending menu
  `(oPending rO).map`, the post-menu `(oPending rP').map`, the live-lock population
  `oOwed t (oChoices rP ++ oAband rP) i`, the window `WinOf (oWindow rO)`, the anchor
  `oAnchor rC` and the plane `deliveryPlane (oAnchor rC) (f - oShift t)` — and each of the
  four states is PINNED by its own `stepRun` equation, so nothing in the statement is
  existentially loose. `replay_menu` is UNTOUCHED and stands beside it.
- **`burst_serve_item`, the mid-burst half.** `serve_item`'s field-by-field consumption
  template, rerun at the burst's OPENING state. The ledger half (`mem`/`block`/`unbuilt`/
  `gates`/`elig`/`post`/`nf`) is the mid-burst `.place`'s own ungated tests read through
  `place_menu_item`/`obody_place_menu`/`oplace_post_arms` and transported by interior
  invariance; `route` is `replay_burst_atom`'s `PlacedRun`; `sep`/`entrySeal` are (p1)'s two
  newly-ungated tests; `braid`/`certLe` and the window are the closing vanish's own anchor
  rule; `guard`/`cont`/`wake`/`unseals`/`esc` are the closing state's two discharges, consumed
  by exactly the chain `serve_item` uses. **`serve_site` needs no scaffold-free hypothesis**,
  which is what made the lift a re-run rather than a rewrite: the movement arm, the renders
  and the ambient escape assert are all available at the mid-burst decomposition point, and
  the only thing that had to move is the STATE they are read against — `σP.built = σ.built`
  by the interior freeze, and `σ.scaf = ∅` from the atom. `sealingLive` excludes scaffold
  cells (`Conformance.lean:1617`), so the `.place` arm's `flatEscapes` assert is
  scaffold-blind and `esc` transports to the act's closing world unchanged; had it read
  `solidLive` the round would have stopped there.
- **How (p1)'s blocker was actually removed, and it was not the option (p1) expected.**
  (p1) priced it as "export `oPending rC`". The real obstruction was one level up: two
  theorems about the same burst produced their spans EXISTENTIALLY, so nothing let the atom's
  `mid`/`b` and the window's be identified. `burst_window_of_span` is `replay_burst_window`
  with the span handed IN rather than derived — the published statement is unchanged, byte
  for byte, and is now a five-line corollary at `oburst_span`'s own least span — and the
  missing `oPending rC` comes with it for free, as the frame the closing vanish carries onto
  the serve's post-state (`oPending rC = oPending rP'`, plus `oBegun rP' = begun'`, the arm
  `obody t (.place …) rP = .yield rP'` and `(oScaf rP).isEmpty = false`).
- **The backward direction, which the fold needs and nothing had.** A mid-burst placement
  does not name its own burst. `obody_scaf_grow` is the mirror of `obody_scaf_shrink` (only a
  `.scaffold` takes the scaffold set from empty to non-empty — the other six arms keep it or
  erase into it), and `last_flat_scaffold` walks the placement back to the GREATEST prefix at
  which the set is still empty, by a right-induction (`List.reverseRecOn`) over the prefix.
  Its third conjunct is the load-bearing one: the set never empties again before the walked
  list ends, which is what rules out a LATER burst's span and puts the placement inside the
  recovered one. `place_decomp_unique` then identifies the two decompositions — the atom
  proves the span carries exactly one placement, so any split of it at a placement is that
  split.
- **Non-vacuity, through the model's own definitions** (`logs/q1-foldprobe.log`, a temporary
  `Q1Probe.lean` deleted after the run, in the style of (m1)/(n1)/(o1)'s). Three accepted
  corpus traces — the same three the last three rounds used — walked through
  `Reflect.obody`/`oScaf`/`oBuilt`/`oPending`/`oWindow`/`oAnchor` and `mstep`/`mrun` rather
  than a re-implementation, reading every placement exactly as `replay_menu_folded` reads it:
  **55 placements, 25 FLAT and 30 BURST**, and for every one of the 55 the act opens
  scaffold-free, closes scaffold-free, has the ledger frozen across it, has the served cell
  UNBUILT at the opening state, grows the built set by exactly one, and has `(mrun σ₀ preO).scaf
  = ∅`. The recovered opening step is a `.scaffold` in 30/30 BURST acts and the placement
  itself in 25/25 FLAT ones, which is `last_flat_scaffold`'s claim measured rather than
  argued. The BURST acts are not degenerate rewrappings: `|mid₀| ∈ [2,4]` and `|mid₁| ∈ [1,5]`,
  both non-empty, where the FLAT acts have `|mid₀| = |mid₁| = 0` exactly. `post`'s two arms
  both fire (35 shrink the remainder, 20 leave it whole). The opening window has 0 to 7 cells,
  so `windowStep W b` is a genuine step in most and the empty-window case occurs too (each
  trace's first placement). What is NOT exercised on this sample, recorded rather than
  glossed: the router's `braidOk` is TRUE in 55/55, so `BlockItem`'s RETAINED row
  (`RetainedBlockConforming`) says nothing on these traces — the same gap (o1) recorded, and
  the three traces' own verdicts say `retained=0`. The acceptance premise's witness is
  unchanged and is the whole sweep: all 182,014 traces are in the `_of_pass` forms' domain.
- **The reserve tamper, delivered — and it could not have come from the corpus.** (p1) left
  one open item: `Data.reserveUntouchedOk` runs at every burst serve and was evaluated there
  on all 182,014 accepted traces, but nobody had watched it REJECT. `tamper/reserveburst` is
  the eighteenth case and it is that rejection: the post-(p1) binary FAILs it with the
  untouched-reserve message at `block (1,2,3) of slice 3`, a placement that sits between a
  `C 1 2 3` and its `U 1 2 3` and so is a burst's served block, and the pre-(p1) binary
  ACCEPTS the whole trace as a complete plan. Verified independently of the agent that built
  it: both binaries re-run over all eighteen cases, exactly two move PASS→FAIL between the
  pins — `entrysealburst` (p1's) and `reserveburst` (this round's) — and the other sixteen
  are unchanged in verdict AND in reason.
- **What (p1) had not named, and it is the reason its three corpus constructions all died.**
  (p1)'s structural conclusion is right — a violation needs a dangered ring whose surviving
  direct supports span two pending slices with both begun, because `reserveOk` (ungated at
  the same placement, at the PRE state) forces a second surviving support OUTSIDE the served
  slice — and the two escape hatches `reserveUntouchedOk` leaves open where `reserveOk`
  excludes (`iU == i`, `iR == i`) collapse by a level argument: gates sit at `lvl R - 1` and
  drains at `lvl R - 2`, so the drainer is never a gate owner. What kills every CORPUS
  candidate is a different conjunct, and it is the ENTRY SEAL. A support at `lvl R - 1`
  carries its own schematic gates at `lvl R - 2`; in Java's plans the ring's own DRAINER owns
  some of them, so `gatesOk` forces those cells built, hence the drainer BEGUN, and
  `entrySealOk` — which (p1) itself had just ungated — then refuses the second support's
  first serve while the drainer is begun and pending; wait for the drainer to complete and
  the drain clause dies with it. That is (p1)'s reported "deeper reason" with the conjunct
  that enforces it named. Breaking it is a SCHEMATIC property, not an ordering one, so no
  reordering of a real trace reaches the shape: `reserveburst` routes both supports' gates
  to slices that complete early (a `y = 0` plate and a one-cell step) and leaves the drainer
  owning nobody's gate. It is therefore a synthetic trace in the idiom of `entryseal` /
  `braidok` / `deliveryguard`, not a corpus edit, and the log says so.
- **What that settles, stated at the right strength.** The call site is NOT dead code and NOT
  unreachable in principle — a violating schedule exists, is exhibited, and is rejected
  exactly where (p1) made the checker ask. It IS unreachable on schedules Java emits, and the
  reason is now a mechanism rather than a census: the gating the fixture had to break by
  construction. The 182,014-trace evaluation and the fixture answer different questions and
  both are recorded (`logs/q1-reserve-tamper.log`).
- Boundary: `lake build` exit 0 (`Reflect` genuinely rebuilt); the build's warning set is 27
  entries, IDENTICAL content-for-content to (p1)'s (`diff` clean modulo line numbers — the
  new material adds none, and the two empty-line-inside-a-command warnings an intermediate
  paste introduced were fixed before recording). `lake env lean AxiomCheck.lean` exit 0
  twice, the two runs BYTE-IDENTICAL, **1212 axiom-dependent + 29 axiom-free** (1204 + 29
  before; 8 new `#print axioms` rows), standard three only (30 `[propext]`, 423
  `[propext, Quot.sound]`, 756 `[propext, Classical.choice, Quot.sound]`), 0 `sorryAx`, 0
  sorries, 0 `ofReduceBool`/native, no `partial` added. (p1)'s ENTIRE axiom log is a
  byte-identical PREFIX of this round's — all 1239 lines, with the 8 new rows appended — so
  no previously recorded declaration moved, `replay_burst_window` included, whose statement
  was verified byte-identical against `git show HEAD:` line for line after its proof became
  a corollary. All four frozen STATEMENTS verified present verbatim against
  `logs/frozen-statements.txt`. PURE-PROOF ROUND: `Conformance.lean` byte-frozen at the (p1)
  pin `f80450af2e22414ef8efe0d025563a33`, so no sweep and no unit run is owed and none was
  performed; the tamper work below runs the two binaries of record against a new fixture and
  moves no checker text. `Rules`/`Strategy`/`Progress`/`Interleave`/`Braid`/`Definitions`
  byte-untouched against `git show HEAD:`; no `.java` touched. Logs: `q1-build-full.log`,
  `q1-axiomcheck.log`, `q1-axiomcheck2.log`, `q1-foldprobe.log`, `q1-reserve-tamper.log`.
- NEXT TARGET, unchanged: acceptance completeness (every conforming run has an encoding the
  checker accepts). With the fold landed, the menu leg's soundness direction is complete for
  every act a trace can take — the remaining structural gap in the leg is `MenuSide`'s
  `Conforming` half, which still carries the scaffold-free gate inside its payload, so the
  POSITIONAL item is exported for a scaffold-free serve and not for a burst's; the burst's
  positional obligation is `PillarChoiceSide` at the commitment, and its `PillarOperational`
  residue is still judged at the mid-burst post-scaffold state the owner's ruling declares
  is not a state anything decides at.
