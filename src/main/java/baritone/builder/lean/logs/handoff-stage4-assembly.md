# Stage 4 handoff — the serve-item master lemma, then `replay_menu`

You are a FRESH worker on the final assembly of a long-running Lean 4 verification program.
Everything that used to block this stage is landed. Your job is threading, not discovery.

## Environment and process (BINDING)

- Work dir: `/mnt/data/Dropbox/baritone/src/main/java/baritone/builder/lean` (absolute paths only).
- Builds are DOCKER-ONLY. Run them as commands you WAIT ON inside a turn — a background
  build launched by an agent dies at the turn boundary.
  ```sh
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp \
    -v /mnt/data/Dropbox/baritone/src/main/java/baritone/builder/lean:/work \
    -v /var/tmp/baritone-lean/lake:/work/.lake -w /work builder-lean4 lake build Reflect
  ```
  Iterate with `lake build Reflect` (~90 s). `lake build Braid` is ~30 s.
- THE OLEAN TRAP: at a boundary run `lake build conformance` and `lake build` as SEPARATE
  invocations, and first delete
  `/var/tmp/baritone-lean/lake/build/lib/lean/Reflect.olean` + `.olean.hash` + `.trace`
  (Reflect's module trace does not record Conformance as a dependency).
- AxiomCheck: `lake env lean AxiomCheck.lean` (same docker wrapper). Must exit 0 with every
  entry on a subset of {propext, Classical.choice, Quot.sound}.
- NEVER `git commit`/`add`/`stash`. NEVER edit `Conformance.lean` (byte-frozen, md5
  `d49cf3b6239cd46636d17fd5c14ad85b` — verify before and after every boundary), nor
  `Rules.lean`/`Strategy.lean`/`Progress.lean`/`Interleave.lean`. You may edit
  `Reflect.lean` and `AxiomCheck.lean`. `Braid.lean` only if a genuine gap demands it, and
  that is a STOP-AND-REPORT, not a silent edit.
- No `sorry`, no `partial`, no `native_decide`, no tombstone comments ("used to",
  "previously", "no longer"). Delete removed code without a trace.
- FROZEN STATEMENTS, must stay byte-identical: `Builder.braid_buildable_on_foot`,
  `Builder.BraidSched.complete_flat` (statement), `Reflect.replay_physics_complete`,
  `Reflect.replay_physics_exact`.
- **NO-WEAKENING RULE, absolute.** If a wall resurfaces — a hypothesis the suppliers cannot
  discharge, a conclusion that must narrow, pressure on a frozen statement, or a needed
  `Braid.lean`/`Conformance.lean` change — STOP at the last green boundary and REPORT
  precisely what and why. Never buy a theorem with a weakening. A headline with scope
  caveats is worse than no headline.
- Green boundary after each stage: `lake build conformance` exit 0, `lake build` exit 0,
  AxiomCheck exit 0, 0 sorries, pin verified, `git diff --stat` limited to
  Reflect/AxiomCheck (+ logs/).

## Where the truth is written

`Reflect.lean`'s dated closing handoff sections at the END of the file. Read the last three
in full before starting:
- "The certified-plane round CLOSED" (the FINAL pin, the supplier map),
- "`replay_menu`: the threading landed, the assembly BOUNDARY-STOPPED" — **the CONSUMPTION
  TEMPLATE is here, and it is your recipe**,
- "The final assembly round: OQ1 LANDED, and the esc POPULATION seam MEASURED" — the
  field-by-field supplier audit.

## What has just landed (this is why you are unblocked)

1. **OQ1's Finset bridge** — `oplace_post_arms` IS the `post` field verbatim at one accepted
   `.place`. Helpers `sdiff_eq_empty_of_all_built`, `sdiff_nonempty_of_unbuilt`,
   `pendingMap_filter`. `OStep`'s pending disjunct is now sharp on both sides.
2. **The PLANE SPLIT (owner ruled (e1))** — `ResidentCert` gained a TRAILING OPTIONAL plane
   `(delY : ℤ := atop)`: the EXIT conjunct stays at the perch-covered `certY`, the
   POPULATION arms (S1/M1/M2) are judged at `delY`. Every `esc`/`escape`/`residency`/`post`
   field now passes its own `certY` as `delY`; the flat driver (where `certY = atop`) reads
   exactly as before. `ResidencyPost`/`WorkPost` carry the same trailing parameter.
   `resident_of_exit`, `residentCert_of_flatEscapes`, `residentCert_of_flatEscapes_covered`
   and `EscapeCert.resident_of_noscaf` all take `hpm` at `delY` now.
   **Why this matters to you:** `BraidConforming.esc` is
   `ResidentCert Ext schematic slices remaining' (windowStep W b) (b.y+1) (b.y+2) σ' certY`,
   so its `hpm` is owed at `certY` — the checker's `deliveryPlane` — which is exactly what
   `delivered_sound` gives. Judging it at the anchor was REFUTED at 213 accepted instants
   per corpus (evidence `/var/tmp/esc-pop-2026-08-07/`); all 213 dissolve at `certY`.
3. **`route`** — `placedRun_of_mbody` gives `PlacedRun Ext schematic σ (toPos p)` from an
   accepted movement `.place` arm, at any `Ext` above the checker's `OutOfBounds` (via
   `walk_extMono`/`maneuver_extMono`/`justified_extMono`/`walkRun_extMono`).

## Your target

### 4a. The serve-item master lemma (do this first, take a green boundary)

At one accepted scaffold-free schematic `.place` of an accepted trace, conclude the
braidOk-keyed disjunction:

- `braidOk = true`  ⇒ `BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b`
- `braidOk = false` ⇒ `RetainedBlockConforming Ext schematic slices remaining remaining' owed W atop certY σ T b`

with the instantiation
- `Ext := extOf (SchemOf (t.blocks.map (oSh t)))`, `schematic := SchemOf (t.blocks.map (oSh t))`,
  `slices := theSlices (SchemOf (t.blocks.map (oSh t)))`
- `remaining := (oPending r).map (TofOf (oW t))`, `remaining' := (oPending r').map (TofOf (oW t))`
- `T := TofOf (oW t) i`, `b := toPos (oSh t p)`, `σ` the `ORender`-related PRE state
- `owed` := the rendering of the live pillar commitments (the OQ2 narrowing's map — see
  `lock_refutes_owed_gates`, `olockInv_not_held`, and the `OLockInv` section)
- `W` := the rendered tracked window, `atop := oAnchor r`,
  `certY := Conformance.deliveryPlane (oAnchor r') dfeet` with `dfeet := f - oShift t`.

**Field-by-field supplier map** (all landed; search Reflect.lean by name):
| field | supplier |
|---|---|
| `mem` | `place_menu_item` + `List.mem_map` |
| `block` | `mkWld_sliceOf_mem` |
| `unbuilt` | `oplace_fresh` |
| `gates` | `LedgerStep.gates`; the owed conjunct from `lock_refutes_owed_gates` |
| `elig` | `LedgerStep.elig` |
| `post` | `oplace_post_arms` |
| `sep` | `reserveUntouchedOk_sound` off the dossier's post-state row |
| `braid` | `braidOk_sound` (TRUE side) |
| `heldAbove` | `braidOk_false_heldAbove` (FALSE side, retained row) |
| `entrySeal` | `entrySealOk_sound` off the dossier's first-serve discriminator (non-first serve: the `¬ Begun σ T` premise is contradicted) |
| `nf` | `reserveOk_not_frozen` |
| `route` | `placedRun_of_mbody` (second disjunct) |
| `certLe` | definitional: `le_max_left` on `deliveryPlane` at the re-based landing |
| `guard`/`wake`/`unseals` | `deliv_discharged` + `deliveryViolation_none_guard`/`_unseal` + `delivered_sound`, with `gwFilter_of_hyps`/`eligPair_of_hyps`/`uPost_of_hyps`, the membership rows `deliveryDomains_mem_gw`/`_mem_u`, the `begunPre` recovery (`begunPre_first`/`begunPre_begun`), the seal domain via `not_sealedOn_iff_checker`, and the lock exclusion via `lock_refutes_owed_gates` + `olockInv_not_held` |
| `cont` | `frontier_reach` + `WalkReach.le` (`lvl T + 1 ≤ b.y + 1 ≤ certY`) — recorded, do not re-derive |
| `esc` | `residentCert_of_flatEscapes_covered` at the perch (`mbody_place_ambient` supplies `hflat`/`hseal`/the player), `hpm` at `delY := certY` discharged from the SAME guard-family machinery as `guard` |

**The consumption template** (verbatim from the handoff section — follow it):
decompose the accepted run at a scaffold-free `.place` with `orderReplay_pass` +
`accepted_at` (the list is `(t.steps.push (.walk t.start)).toList`); read the dossier with
`obody_place_dossier`; the discharge verdict is `deliv_discharged` at the post-state `r'`
(`hacc` from `accepted_at`'s second component, the slot from `obody_yield_slot`, the pairing
from the dossier's `oHeld`/`oDeliv` rows, `(oScaf r').isEmpty` from `obody_place_scaf`),
instantiated at the dossier's `dd` and `dfeet = f - oShift t`, judged at the POST
anchor/window — the braidOk routing row says which pair that is. Then per member:
`deliveryViolation_none_guard`/`_unseal` → `delivered_sound` with the membership rows and
the `_of_hyps` lemmas. The `Along` payloads (`MenuSide`/`BurstSide`/`PendingSide`, hence
`place_menu_item`/`place_burst_item`/`scaffold_opens_burst_item`) reach the same
decomposition point through `along_decompose` on `menuBurstPendingAlong_of_pass`; the
two-loop facts (`oplace_fresh`, `oplace_pending`, `CountSide`, `OrderSide`/`MStand` for
`route`) through `OFull` exactly as `pendingAlong_of_pass` runs it. Compose the `Along`s
with `along_and`, including `lockInvAlong_of_pass` and `countAlong_of_pass`.

### 4b. `replay_menu`

Accepted trace ⇒ every scaffold-free schematic serve is a `BraidConforming` item (braidOk
true) or a `RetainedBlockConforming` item (braidOk false), and every burst is the pillar
item (`place_burst_item` / `scaffold_opens_burst_item`), each at its discharge instant (for
a burst: the closing world and perch).

**Hypotheses must be INGESTION FACTS ONLY** — the render construction (including the
filled-half-space corpus assumption for `oSolid`'s full equality) and the ring bounds into
`extOf`, i.e. the same shape `replay_physics_complete` carries plus what `ORender` needs.
`hexit` and `hstand` are DEAD and must not reappear. `hey` is the retained guarantee's plane
fact — if it cannot be discharged from the `ResidentCert` row, that is a boundary-stop, not
a hypothesis to hang on the headline.

### 4c. AxiomCheck + the closing handoff section

Add the new declarations to `AxiomCheck.lean` and verify the standard three. Then write a
dated closing section at the END of `Reflect.lean` (before `end Reflect`) containing:
- the `replay_menu` statement VERBATIM,
- a full hypothesis audit, each hypothesis classified ingestion-shaped / physics-supplied /
  definitional,
- the PROGRAM SUMMARY — the Dream pair in one place: `braid_buildable_on_foot` /
  `complete_flat` (the strategy always succeeds under the Rules) + `replay_physics_complete`
  / `_exact` + `replay_menu` (an accepted trace is a legal run building exactly the
  schematic, every action on the proven menu), with files and hypothesis lists,
- the acceptance-completeness direction ("every conforming run has a faithful encoding the
  checker accepts") recorded as the owner's NEXT CANDIDATE TARGET, **not started**.

A previous round already drafted a program summary and a next-target paragraph in the
section "The final assembly round: OQ1 LANDED…" — supersede it cleanly (no tombstones): the
esc wall it records is now CLOSED by the plane split, so rewrite that section's verdict and
carry its measurement forward as the JUSTIFICATION for the split, not as an open seam.

## Reporting

Report in your final message (no report .md files): per-stage deltas and lemma names, the
`replay_menu` statement verbatim with its hypothesis audit, the AxiomCheck tally for the new
declarations, deviations with reasons — or the precise boundary-stop record.
