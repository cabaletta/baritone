# Stage 3 handoff — OQ1 payload's Finset bridge ("one membership send away")

## Environment and process (binding — identical to stages 1-2)

- Work dir: `/mnt/data/Dropbox/baritone/src/main/java/baritone/builder/lean`
- Docker-only builds (iterate `lake build Reflect`; boundary = `lake build conformance` then
  `lake build`, separate invocations):
  ```sh
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/work \
    -v /var/tmp/baritone-lean/lake:/work/.lake -w /work builder-lean4 lake build Reflect
  ```
  When in doubt delete `/var/tmp/baritone-lean/lake/build/lib/lean/Reflect.olean` + `.trace`.
  Before each build: `docker ps --filter ancestor=builder-lean4` must be empty.
- NEVER: git commit/add/stash; edit Conformance.lean (md5 `d49cf3b6239cd46636d17fd5c14ad85b`,
  verify before/after) or Definitions/Rules/Strategy/Progress/Interleave. Editable: Reflect.lean,
  AxiomCheck.lean (append), Braid.lean only if genuinely needed (unlikely for this stage).
- No sorry/partial/native_decide/tombstones. Frozen statements byte-identical
  (braid_buildable_on_foot, BraidSched.complete_flat statement, replay_physics_complete/_exact).
- NO-WEAKENING RULE: wall ⇒ stop at green and report precisely.
- Stages 1-2 have landed (OQ2 narrowing + OLockInv section; OQ3 esc-plane decoupling). Tree is
  green at your start; verify `git diff --stat` shows only Braid/Reflect/AxiomCheck + logs/.

## The task

The OQ1 payload landed count EXACTNESS in checker terms; the assembly needs it in Finset terms —
the `post` field's two arms of the block-tier menu items:

```
post : ((T \ insert b σ.built).Nonempty ∧ remaining' = remaining) ∨
  (T \ insert b σ.built = ∅ ∧ remaining' = remaining.filter (· ≠ T))
```

Landed suppliers (Reflect.lean, search by name): `oplace_count_arms` (~14717 pre-stage-1
numbering) — at an accepted `.place` with `OFull`/`OCntE` at pre, the written `(oRem r')[i]!` is
zero → every `q ∈ (oW t).slices[i]!` has `(oBuilt r').contains q = true`, and nonzero → some
`q` has `contains q = false`; `CountSide`/`countAlong_of_pass` thread this to every step of an
accepted run (`Along (CountSide t) (obody t) t.steps.toList (oinit t)`).

Deliverable: the bridge lemma(s) taking the checker-term arms to the model-side Finset facts at
the rendered state — from `∀ q ∈ (oW t).slices[i]!, (oBuilt r').contains q = true` conclude
`TofOf (oW t) i \ insert b σ.built = ∅` (b the placed cell's `toPos`-rendering,
`σ` the ORender-related pre state), and from `∃ q …, contains q = false` conclude
`(TofOf (oW t) i \ insert b σ.built).Nonempty`. Route through `ORender` (the built-set rendering:
find the existing lemmas relating `(oBuilt r).contains` to `σ.built` membership — search
`ORender`, `TofOf`, `mem_TofOf`, `oBuilt`-rendering lemmas; the handoff section at Reflect.lean's
count-exactness block (search "The count-exactness payload") says the bridge is "the assembly's,
through ORender, not owed here" — you are the assembly's opening move). Also mind: `oBuilt r'` is
the POST built set = pre + the placed cell; the placed cell renders to `b`; slice cells render
through `oSh t`/`toPos`. State the lemma(s) in the form the stage-4 master lemma will consume —
i.e. producing EXACTLY the `post` field's disjunction shape given the checker's rem-write and the
routing fact `remaining'` (if stating the full disjunction is premature because `remaining'` is
the checker's pending-list rendering, produce the two Finset facts and leave the `remaining'`
equalities to stage 4; look at how `ofull_yield` reads the pending-list write — the completion
arm removes the slice from pending exactly when rem hits zero — and expose that reading too if
cheap).

Where to put it: right after `countAlong_of_pass` in Reflect.lean, same section. Add the key
lemma(s) to AxiomCheck.lean.

## Boundary and report

Green boundary: `lake build conformance` + `lake build` exit 0; pin verified; no sorries.
Report (final message, no report files): lemma names with statements (verbatim), how the
membership send works (which ORender/TofOf lemmas carried it), per-file deltas, deviations, and
the exact invocation shape stage 4 should use. If capacity: green tree + logs/succession-stage3.md.
