# Stage 1 handoff — OQ2: narrow `wake`/`unseals` to the owed `Gates` form (owner ruled (c))

## Environment and process (binding)

- Work dir: `/mnt/data/Dropbox/baritone/src/main/java/baritone/builder/lean`
- Lean builds are Docker-ONLY (no lake/elan on host). Canonical invocations (run from the lean dir):
  ```sh
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/work \
    -v /var/tmp/baritone-lean/lake:/work/.lake -w /work builder-lean4 lake build Braid
  # boundary: SEPARATE invocations, in this order
  docker run --rm ... builder-lean4 lake build conformance
  docker run --rm ... builder-lean4 lake build
  ```
  For iteration `lake build Braid` (then `lake build Reflect`) is fastest. When in doubt delete
  `/var/tmp/baritone-lean/lake/build/lib/lean/Reflect.olean` and `.trace` before the full build.
  Before each build check no other builder-lean4 container is running:
  `docker ps --filter ancestor=builder-lean4 --format '{{.ID}}'` (an orchestrator AxiomCheck may
  still be running early on — wait for it).
- NEVER: `git commit`/`add`/`stash`; edit `Conformance.lean` (byte-frozen, md5 must stay
  `d49cf3b6239cd46636d17fd5c14ad85b` — verify before AND after your work), or
  `Definitions.lean`/`Rules.lean`/`Strategy.lean`/`Progress.lean`/`Interleave.lean` (byte-untouched).
  You may edit: `Braid.lean`, `Reflect.lean`, `AxiomCheck.lean` (append new entries only).
- No `sorry`, no `partial`, no `native_decide`, no tombstone comments ("used to", "previously",
  "no longer" narration). Delete removed code without a trace.
- FROZEN STATEMENTS (proof bodies may change, statement text byte-identical):
  `Builder.braid_buildable_on_foot` (Braid.lean ~16312), `BraidSched.complete_flat`
  (Braid.lean ~15324, statement through `:= by`), `replay_physics_complete` / `replay_physics_exact`
  (Reflect.lean ~10909 / ~10927).
- NO-WEAKENING RULE: if a hypothesis can't be discharged, or you feel pressure to narrow a
  conclusion or add a hypothesis to a landed theorem, STOP at a green tree and report the wall
  precisely. Never weaken silently.

## The ruling being implemented

OQ2 resolved (c): narrow the `wake` and `unseals` fields of the two block-tier menu items to the
owed `Gates` form that `guard` already carries. Java-faithful: `settle` structurally cannot wake a
live-locked slice (SliceManager.java:861-863); the release IS the throw-enforced column
continuation (Planner.java:652-658, 1080-1130); every path that hands a target back to generic
machinery operates on a dead lock, which the checker mirrors (`pillarHeldPre` false from the first
vanish). The PAUSE-grade flag (a lock target whose freeze is still live when its column lands makes
Java throw) is RESOLVED: the Java-side TOCTOU was proven reachable (39-block production crash) and
FIXED — burst-run selection is now freeze-aware. RECORDED REASON to cite (paraphrase faithfully) in
the field docs:

> the release assert is unreachable because burst-run selection is freeze-aware; a committed column
> is runnable only while every owner re-locked behind its top cell is not reserveFrozen, consulted
> by both the menu condition (chainFrozen) and the serving choice (pillarColumnRunnable) so they
> cannot disagree; the freeze cannot change between selection and landing because a burst's
> interior places only scaffold cells, which never move the ring conditions (unstartedDirectGates
> moves only at schematic first blocks, pendingLeavesByLevel only at leave completions); freeze
> onset against a live base withdraws it, and the thaw at the drain's completion re-emits it — no
> deadlock since a reserve is never a drain (bottom_thaw).

## The model diff (the 2-line diff, ×2 tiers)

Braid.lean:

1. `structure BraidConforming` (~4788): field `wake` (~4827):
   `Gates schematic σ.built T' →`  ⟶  `Gates schematic σ.built T' (owed T') σ.scaf →`
   field `unseals` (~4846-4848):
   `Gates schematic (insert b σ.built) T' →` ⟶ `Gates schematic (insert b σ.built) T' (owed T') σ.scaf →`
2. `structure RetainedBlockConforming` (~6419): same two changes (fields at ~6446 and ~6456-6458).
3. Update the structures' doc comments (the wake/unseals paragraphs) to record the narrowing and
   the recorded reason above; `guard`'s owed instantiation is the existing precedent (~4816).

## Consumer fixes (Braid.lean)

Known consumption sites (re-locate by content; the file moves):
- `BraidSched.step`: `hc.unseals` at ~5290, `hc.wake` at ~5348.
- A second step-like proof (stack/retained tier): `hc.unseals` ~7624, `hc.wake` ~7667.
- Construction sites (completeness side) get a STRONGER hypothesis — strictly easier; expect at
  most unused-variable lint. Sites: ~11932, ~13345, ~13482, ~13627 area (braid_frontier /
  braid_entry / flat-driver constructions), plus any `refine ⟨...⟩` constructions.

Design intent for the consumption sites (the owner's reading): a live-locked slice — one whose
owed-form `Gates` fails — owes NO wake/unseal delivery; its delivery is its column's continuation,
dispatched to the deliv disjunction's pillar arm. Machinery already in-tree:
`Gates.toPlain`, `BraidSched.gates_owed_of_le` (~4463), `gates_owed_of_flat` (~4473),
`gates_owed_of_not_relocked` (~4483), `gates_begun` (~4494), `owedLive` (field),
`committed` (field), `deliv_pure` (~4522), `gates_locked_of_committed` (~1939),
`pillared_split_low`, `mint_arm_of_gates`, `frozen_thaw_sharp` (~3457). Note the flat driver
(`complete_flat`, σ.scaf = ∅ throughout) sees owed = ∅ (`owedFlat`), where the owed form and the
plain form coincide — the narrowing must be invisible there.

ADJUDICATION FLAG (1), verify during implementation: the completeness-side consumers
(`progress_topped` at ~14619 et al.) must not NEED `wake`/`unseals` for locked slices. If one
does, get the tree green if possible without weakening anything, STOP, and report the exact site.

ADJUDICATION FLAG (3), audit and report (no code needed unless it fails): live sibling columns
sharing a next cell cannot coexist with a running burst (`advancePillar` advances the first only,
Conformance.lean:1299-1303 — read-only).

## The Reflect side (~150-300 lines): the lock-discharge invariant

Purpose: give the stage-4 assembly (the serve-item master lemma, a later worker) what it needs to
prove the NARROWED wake/unseals fields from checker facts. The checker's W/U delivery domains
exclude pillar-locked slices (`pillarHeldPre` filter inside `Data.deliveryDomains`,
Conformance.lean — read-only). The narrowing makes the model excuse exactly the live-locked
slices, PROVIDED the assembly's `owed` instantiation renders every checker live lock. Deliverables
(OBurstInv-pattern: def + `_init` + `_yield`/preservation + an `Along`-style reading; mimic how
`OCntE`/`ocntE_init`/`ocntE_yield` at Reflect.lean ~10738-10761 and the OBurstInv machinery are
threaded):

1. A run invariant over `oChoices r ++ oAband r` (accessors at Reflect.lean ~8796-8805): every
   live lock's target slice is ELIGIBLE — `eligible` is a `pending.all` over static charge data
   (Conformance.lean:391-395), tested at commitment (`checkPillarChoice`, Conformance.lean:713,
   715 tests `eligible` AND `!frozen`), preserved because `pending` only shrinks
   (Conformance.lean:~1843).
2. The payload: at any reachable state, a live lock's target is not `Held` — via
   `not_held_iff_elig` (Progress.lean:4809), `Held.mono` (Progress.lean:4800),
   `eligible_iff_end` (Reflect.lean:4291). This is "the Held disjunct dies by pure proof".
3. The geometry bridge the assembly will need (state it consumably; exact shape is yours): from a
   slice's `pillarHeldPre`-exclusion facts (as `deliveryDomains` computes them), produce the
   model-side refutation of `Gates schematic built T' (owed T') σ.scaf` at scaffold-free states —
   i.e. a committed unplaced cell of the live choice lies in the target's pillarBox, so the owed
   instantiation `owed T' := (live choice cells targeting T')` fails the owed conjunct at
   `σ.scaf = ∅`. Read the brief at Reflect.lean 16363-16400 (the OQ2 adjudication paragraph) and
   the walls record at 16284-16315 before designing.

If the invariant resists in a way that smells like a wall (a hypothesis no supplier can discharge),
boundary-stop at green and report — do not weaken.

## Boundary and report

- Green boundary: `lake build conformance` then `lake build`, both exit 0, no sorries; verify
  Conformance.lean md5 unchanged; append your key new lemmas to AxiomCheck.lean (standard three
  axioms expected: propext, Classical.choice, Quot.sound).
- Report (final message text, NO report files): per-file deltas, every new/renamed lemma with a
  one-line statement summary, the consumption-site fixes chosen (which machinery discharged the
  locked case at each site), adjudication flags (1) and (3) findings, deviations with reasons, and
  anything a successor must know. If you hit context capacity mid-stage, leave the tree GREEN if at
  all possible and write succession notes to logs/succession-stage1.md (exact state, what's done,
  what's next).
