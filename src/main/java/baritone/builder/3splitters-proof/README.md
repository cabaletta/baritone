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
- one stance per work, represented by `stanceVertex : Work -> Vertex`;
- one normalized blade vertex per work, with a proof that it is one of the
  local blade candidates for the work's block;
- finite connected navmesh graph embedded into coordinates, **grounded** in the
  air/solid predicate (an edge is a primitive move; see below);
- works counted by block position;
- frozen/proximity rule forbidding eligible conflicts.

Movement graph grounded in air/solid (`World.moveGraph`):

- `graph.Adj` is the symmetric closure of the primitive move `World.Step`: flat
  to a cardinal neighbor, or ascend to `up (horiz p d)` when the headroom
  `up (up p)` is air, both endpoints valid player positions;
- from this we **derive** the edge-slot facts (`moveGraph_adj_slot` = every edge
  occupies one horizontal cardinal slot; `moveGraph_slot_unique` = at most one
  neighbor per slot), hence degree at most four;
- the air-footprint of an edge is exactly its `AirReadByEndpoint` cells
  (`step_air_footprint`): if placing a block at `C` cuts an edge then `C` is one
  of `{p, p.up, p.up.up}` / `{q, q.up}`;
- **which edges a placement cuts** (`place_headroom_cuts_ascend_only`): committing
  a block at the headroom cell `D.up.up` keeps `D` valid and preserves every flat
  and descend move out of `D`, yet destroys every ascend move out of `D` -- it
  cuts *some but not all* of `D`'s edges (the `D = S.down.down` subtlety);
- `OriginalState` now carries a `grounded` field tying its `graph` to `moveGraph`,
  so `edge_slot`/`edge_slot_unique` are theorems rather than assumptions.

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
  reachability bridge (`reachable in T - a` iff the path avoids `a`) and the
  path-convexity of a side (`side_convex`, `side_subset_of_notMem`: a component
  of `T - c` is a subtree, and lies in a single component of `T - d` for external
  `d`);
- the **nesting lemma** `side_nest` (codex Lemma 2 / proof_claude L2): every
  component of `T - u` other than the one holding `v` lies inside the `v`-side
  fragment that holds `u`;
- **Lemma A**, `Config.minimal_disjoint` (codex Lemma 7 / proof_claude Lemma A):
  distinct inclusion-minimal abandoned fragments are disjoint -- the markdown's
  explicitly flagged non-laminar subtlety, here machine-checked;
- the **§12.5 finish** (strong form), `Config.short_contradiction`: no minimal
  fragment contains any work's blade (so the "short work" case is impossible);
- the **codex §12.4 branch data**: a chosen abandoning witness work per minimal
  fragment (`chosenWork`), with the **injective** branch map `A ↦ b(w_A)`
  (`chosenBlade_injective`, resting on the proved Lemma A), each `b(w_A)` lying
  outside every minimal fragment (`chosenBlade_notMem`), and -- on a finite vertex
  set -- `b(w_A)` **separating `A` from two distinct other minimal fragments**
  (`chosenBlade_separates`, the degree-≥3 evidence, descending to minimal
  fragments via finiteness);
- the tree-level theorem `Config.false_of_branchCount`, deriving the contradiction
  from the residual contracted-tree count via the *proved* injective branch map
  and the *proved* `branch_count_obstruction`.

The disjointness, the finish, the nesting they rest on, and now the injective
branch map were previously *assumed* as fields of `TreeSplitterSemantics`; they
are now theorems, and the final `not_all_threeSplitters` provably depends on
them.  `#print axioms` reports only `propext, Classical.choice, Quot.sound` -- no
`sorry`, no project-specific axiom.

Remaining non-local proof obligation:

- There is no project-specific Lean `axiom`.
- `SplitterTreeBridge` is now reduced to two pieces:
  - `config`: the block-cut tree construction -- build the normalized blade
    graph `H`, its block-cut tree, the component/subtree correspondence, and the
    conservative stub over-count, packaged as a `FragmentTree.Config` whenever
    every work is a conservative 3-splitter (codex Lemma 6 / §12.1-12.2);
  - `branchCount`: the contracted-tree branch count (codex §12.4) -- a finite set
    of branch vertices of the Steiner tree `K` spanning the contracted minimal
    fragments, the realization of each `b(w_A)` among them, and the leaf/branch
    inequality.  Its injective consumption of the chosen branch vertices is now
    *proved* (Lemma A); only the contraction-and-count (graph contraction, absent
    from mathlib) is left open.  The geometric content behind it -- that each
    `b(w_A)` is a degree-≥3 branch separating three minimal fragments -- is the
    *proved* `chosenBlade_separates`.
- A separate planner-facing theorem still has to show the real post-commit
  splitter count is bounded by this conservative blade-cut count.
