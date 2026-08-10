# Stage 2 handoff — OQ3: decouple the `esc` plane (owner ruled (c3))

## Environment and process (binding — identical to stage 1)

- Work dir: `/mnt/data/Dropbox/baritone/src/main/java/baritone/builder/lean`
- Docker-only builds:
  ```sh
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/work \
    -v /var/tmp/baritone-lean/lake:/work/.lake -w /work builder-lean4 lake build Braid
  # boundary, in order, SEPARATE invocations:
  docker run --rm ... builder-lean4 lake build conformance
  docker run --rm ... builder-lean4 lake build
  ```
  Iterate with `lake build Braid` then `lake build Reflect`. When in doubt delete
  `/var/tmp/baritone-lean/lake/build/lib/lean/Reflect.olean` + `.trace` before the full build.
  Before each build: `docker ps --filter ancestor=builder-lean4 --format '{{.ID}}'` must be empty
  (an orchestrator AxiomCheck may be running when you start — wait it out).
- NEVER: git commit/add/stash; edit Conformance.lean (md5 `d49cf3b6239cd46636d17fd5c14ad85b`,
  verify before and after) or Definitions/Rules/Strategy/Progress/Interleave. Editable:
  Braid.lean, Reflect.lean, AxiomCheck.lean (append only).
- No sorry/partial/native_decide/tombstone comments.
- FROZEN STATEMENTS byte-identical (bodies may change): `braid_buildable_on_foot`
  (Braid.lean, end of file), `BraidSched.complete_flat` statement — NOTE it spells
  `BraidSched Ext schematic slices remaining W atop atop σ owed`, so **BraidSched must not gain
  or reorder parameters**; `replay_physics_complete`/`replay_physics_exact` (Reflect.lean
  ~10909/~10927).
- NO-WEAKENING RULE: if a wall resurfaces (a hypothesis suppliers can't discharge, pressure to
  narrow a frozen statement), stop at a GREEN tree and report precisely.
- Stage 1 (OQ2) has LANDED: `wake`/`unseals` in both block tiers now take the owed `Gates` form;
  Reflect gained the `OLockInv` section (~line 12622). Build is green at your start; verify with
  `git diff --stat` (expect Braid.lean/Reflect.lean/AxiomCheck.lean modified) before you begin.

## The ruling being implemented

OQ3 resolved (c3): decouple the `esc` field's plane model-side — `esc` is judged at a COVERED
plane (the perch-covered `b.y + 2`, or a carried guarantee plane if the proofs prefer it) while
the delivery families (`guard`/`wake`/`unseals`) STAY at the item's `certY` (the checker's
`deliveryPlane`). Read the brief first: Reflect.lean, the "OQ round" section (search for
"OQ3 — the esc plane: adjudication, recommendation (c3)"), and the wall record in the
boundary-stop section (search "OQ3 — `esc`'s certY against the ratcheted hint"). The measured
facts that force this: the exit's coverage of `certY = deliveryPlane` is FALSE at real accepted
instants (~100 unreachable-stance instants + 2-3 bj=1 pairs per corpus), while the perch — the
`.place` arm's closing ambient assert — covers every plane up to `feet.y + 1 = b.y + 2`
unconditionally. The decoupled plane's shortfall vs deliveryPlane is bounded by one except at 4
anchor-dominated instants per corpus.

## The model diff (Braid.lean)

1. `structure BraidConforming` — field `esc` (search `esc : ResidentCert`):
   currently `ResidentCert Ext schematic slices remaining' (windowStep W b) (b.y + 1) certY
   ⟨insert b σ.built, σ.scaf, b.up⟩`. Change the PLANE argument `certY` → `(b.y + 2)`.
2. `structure RetainedBlockConforming` — field `esc`: currently
   `ResidentCert Ext schematic slices remaining' W atop certY ⟨insert b σ.built, σ.scaf, b.up⟩`.
   Change `certY` → `(b.y + 2)`. (`atop` rides free per row — the landed covered witness's doc
   says exactly this.)
3. `structure BraidSched` — field `escape : ResidentCert Ext schematic slices remaining W atop
   certY σ`. This must move OFF `certY` (the items can no longer re-establish it there). The
   orchestrator's analysis, which you should verify and may override if the proofs prefer
   another covered plane:
   - `escape : ResidentCert Ext schematic slices remaining W atop (σ.feet.y + 1) σ` is the
     candidate: after EVERY step (block or pillar) the new feet are the landing's up, so both
     item rows supply exactly `(row's atop', b.y + 2) = (atop', feet'.y + 1)`; the perch witness
     (`Climb.refl` at the feet) always satisfies the exit conjunct `feet.y + 1 ≤ e.y + 1`.
   - `atop + 1` does NOT work: retained rows keep a high `atop` the perch cannot cover — that is
     the measured seam; do not try it.
   - DO NOT add a parameter to BraidSched or ResidentCert's argument list in a way that changes
     the frozen `complete_flat` statement. Changing the escape field's plane EXPRESSION is fine.
4. Also check the other menu-item structures whose `esc`-like residency fields feed the same
   sched re-establishment (PillarOperational / StagedDiag2Conforming / RetainedPillarOperational
   / RetainedPillarConforming and the scaffold arms' `ResidencyPost`/`WorkPost` wrappers,
   `BraidConforming.residencyPost` ~4870): every site that supplies the post-sched `escape` must
   supply the new plane; every wrapper stating `ResidencyPost ... certY` may need its plane
   argument adjusted at the call. Follow the build errors — do not redesign the wrappers beyond
   the plane.

## Expected fallout and the machinery

- `BraidSched.step` fills the new sched's escape from `hc.esc` (search `hc.esc,` inside the big
  anonymous-constructor `refine`); with feet' = b.up the types should line up definitionally
  once the field planes agree. Same for `stepBlockRetained` (`hp.esc`/`hc.esc` at ~6765/~7004/
  ~7428 pre-stage-1 numbering; re-locate by content).
- Consumers that DESTRUCTURE `hW.escape` and use its `DeliveredB … certY` population arms now
  get them at `σ.feet.y + 1`: sites near old lines 5522, 9831, 10846, 11303, 14034, 14809,
  15032. `WalkReach.le` promotes the WalkReach arm upward (h ≤ h'); the anchor-near arms
  (`lvl T ≤ atop + 1`) are plane-free. In `complete_flat`'s world certY = atop and feet.y should
  relate to atop by the class discipline — check what each site actually needs before reaching
  for transports.
- The flat-driver item CONSTRUCTIONS prove `esc` at the new plane (sites near old 11932, 13345,
  13482, 13627): they build ResidentCert at the post state whose feet are the landing — the
  perch form. The exit conjunct is free there; the population arms move up one plane, where
  `WalkReach.le` covers the WalkReach form and the mint/ContB forms may need their existing
  lemmas re-keyed (`mint_arm_of_gates`, `pillared_split_low`, the `enterable_delivered` family).
- `ResidentCert.toEscapeCert`, `resident_step`-style filter lemmas (~3600, ~3732), and
  `EscapeCert.resident_of_noscaf`/`retainedGuard_of_preemptOk` are parametric in certY — they
  instantiate at the new plane unchanged.
- Reflect side: the landed covered suppliers are `resident_of_exit` and
  `residentCert_of_flatEscapes_covered` (Reflect.lean ~13758/~13784) — they already produce
  ResidentCert at any `certY ≤ feet.y + 1` with `atop` riding free. The plain
  `residentCert_of_flatEscapes` (~13727) stays for whoever still wants the `atop = certY` form.
  If Reflect consumers of the item's `esc` field exist yet (search `\.esc` in Reflect.lean, site
  ~12080 constructs a pillar-tier item), fix their planes the same way.

## Boundary and report

- Green boundary: `lake build conformance` + `lake build` exit 0, no sorries; Conformance md5
  unchanged; frozen statements byte-identical; append key new/changed lemmas to AxiomCheck.lean
  if any new ones were added (plane changes to existing lemmas need no new entries).
- Report (final message, NO report files): the exact new field types (quote them), the sched
  escape plane you landed (and why, if not `σ.feet.y + 1`), per-site fixes for the consumers and
  constructions, per-file line deltas, deviations with reasons, anything the stage-4 assembly
  worker must know about supplying `esc` from the covered witness. If a wall resurfaces
  (a consumer genuinely NEEDS the exit to cover `certY` — i.e. the coupling was load-bearing
  somewhere), STOP at green and report the site verbatim.
- If you hit context capacity mid-stage: leave the tree GREEN, write succession notes to
  logs/succession-stage2.md (exact state, what compiled last, what remains).
