# Lean 4 proof sandbox

This directory is an isolated Lean 4 + mathlib project for formalizing the
abstract tree/counting core of `../proof_codex.md`.

Run it through Docker:

```sh
docker build -t proof-3splitters-lean4 .
docker run --rm -v "$PWD":/work proof-3splitters-lean4 lake build
```

The current Lean file is organized into three layers.

Original-style inputs:

- integer coordinates and valid player-position semantics;
- movement air-footprint over-approximation;
- one stance per work, represented by `stanceVertex : Work -> Vertex`;
- one normalized blade vertex per work, with a proof that it is one of the
  local blade candidates for the work's block;
- finite connected navmesh graph embedded into coordinates;
- edge-slot facts: every edge occupies one horizontal cardinal slot, and each
  vertex has at most one neighbor per slot;
- works counted by block position;
- frozen/proximity rule forbidding eligible conflicts.

Proven facts:

- the finite injection/counting contradiction;
- the degree-sum form of the finite tree leaf/branch bound;
- a `SimpleGraph.IsTree` wrapper for that leaf/branch bound;
- local coordinate facts: vertical-near valid positions are unique, affected
  edges are incident to the unique blade, frozen ordering gives distinct
  blades, side stances are flat-neighbor geometry to the stub, an up neighbor
  in a slot excludes flat/down neighbors in that same slot, and cardinal slots
  give degree at most four;
- a generic graph-level 3-splitter definition: a post-commit graph has at least
  two distinct non-kept connected components containing another work's
  representative stance;
- a concrete conservative `OriginalState.isThreeSplitter` specialization:
  deleting the blade's incident old edges leaves such two abandoned live
  components;
- injectivity of the chosen fragment witnesses from one-stance-per-work,
  distinct blades, and disjoint minimal fragments.

Newly proven combinatorial core (`Tree betweenness`, `Tree-level 3-splitter
configuration`), formalizing `proof_codex.md` §4-§6 / `proof_claude.md`
§12.3-§12.5 on a finite tree:

- a `Between`/`Side` calculus for the unique tree path, including the cut/path
  reachability bridge (`reachable in T - a` iff the path avoids `a`);
- the **nesting lemma** `side_nest` (codex Lemma 2 / proof_claude L2): every
  component of `T - u` other than the one holding `v` lies inside the `v`-side
  fragment that holds `u`;
- **Lemma A**, `Config.minimal_disjoint` (codex Lemma 7 / proof_claude Lemma A):
  distinct inclusion-minimal abandoned fragments are disjoint -- the markdown's
  explicitly flagged non-laminar subtlety, here machine-checked;
- the **§12.5 finish**, `Config.short_contradiction`: a work short in a minimal
  fragment strands a strictly smaller abandoned fragment;
- the tree-level theorem `Config.false_of_lemma8`, contradicting the residual
  Lemma 8 with the finish.

These three (disjointness, the finish, and the nesting they rest on) were
previously *assumed* as fields of `TreeSplitterSemantics`; they are now theorems,
and the final `not_all_threeSplitters` provably depends on them.  `#print axioms`
reports only `propext, Classical.choice, Quot.sound` -- no `sorry`, no
project-specific axiom.

Remaining non-local proof obligation:

- There is no project-specific Lean `axiom`.
- `SplitterTreeBridge` is now reduced to two pieces:
  - `config`: the block-cut tree construction -- build the normalized blade
    graph `H`, its block-cut tree, the component/subtree correspondence, and the
    conservative stub over-count, packaged as a `FragmentTree.Config` whenever
    every work is a conservative 3-splitter (codex Lemma 6 / §12.1-12.2);
  - `lemma8`: codex Lemma 8, the branch-vertex count producing a short work in
    some minimal fragment, stated so it may consume the *proved* disjointness, so
    only the tree branch-count surgery (the contracted Steiner tree) is left open.
- A separate planner-facing theorem still has to show the real post-commit
  splitter count is bounded by this conservative blade-cut count.
