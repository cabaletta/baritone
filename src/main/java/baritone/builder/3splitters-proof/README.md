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
- the final contradiction once concrete tree-level splitter data has been built;
- injectivity of the chosen fragment witnesses from one-stance-per-work,
  distinct blades, and disjoint minimal fragments;
- contradiction from decomposed tree-level splitter semantics.

Remaining non-local proof obligation:

- There is no project-specific Lean `axiom`.
- `SplitterTreeBridge` is an explicit premise for the still-unformalized graph
  reduction: construct the normalized blade graph, block-cut tree,
  component/subtree correspondence, stub over-count, minimal abandoned-fragment
  disjointness, contracted-fragment leaves, and branch/short-work semantic data
  from the concrete conservative component splitter definition.  A separate
  planner-facing theorem still has to show the real post-commit splitter count
  is bounded by this conservative blade-cut count.
