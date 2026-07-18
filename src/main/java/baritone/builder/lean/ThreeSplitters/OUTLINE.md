# A tour of `Proof3Splitters.lean`

This is the map for reading the proof. [`README.md`](README.md) states *what* is
assumed and *what* is guaranteed, in planner terms, with no mechanics. This
document walks the Lean file top to bottom and explains *how* each piece does its
job and why it is shaped the way it is. Landmarks are named in `code font` so you
can grep for them.

The whole file is `import Mathlib` and lives in `namespace Proof3Splitters`. It builds
in ~10s (`lake build Proof3Splitters`, from the [`lean/`](../) project root);
`AxiomCheck.lean` prints the axiom set of every headline theorem (all
`[propext, Classical.choice, Quot.sound]`).

## The strategy in one breath

The proof works in **two layers**, and the join between them is the recurring
theme of the file:

1. an **abstract layer** that proves the real combinatorics on a finite *tree*
   (counting branch vertices, betweenness, fragment nesting); and
2. a **grounding layer** that constructs that tree out of the real air/solid
   navmesh and shows the abstract hypotheses are genuine navmesh facts — so the
   abstract conclusions land on the actual planner graph.

Two devices recur. The **conservative cut** (`cutGraph`) deletes *all* edges at a
blade, an over-approximation of the real commit (`committedGraph`); it is proved
to delete a superset, so "safe under the cut" ⟹ "safe under the real commit"
(the safe direction). And the **gadget graph** turns the navmesh into a graph
whose blades are genuine cut vertices, so a *block-cut tree* exists by
construction rather than by assumption.

---

## 1. The input model — grounding the navmesh in air/solid (lines 109–796)

These sections turn the Minecraft primitives into the `OriginalState` API and,
crucially, derive navmesh adjacency rather than assume it.

- **`Coordinates`, `World`, valid positions** (`Pos`, `World.Valid`): integer
  grid, air/solid cells, a valid player position is feet+head air over solid
  support.
- **`Movement graph grounded in air/solid`** (`World.moveGraph`,
  lines 502–647): the navmesh is the *symmetric closure* of the primitive move
  relation `World.Step` — a flat step to a cardinal neighbour, or a one-block
  ascend to `up (horiz p d)` when the headroom `up (up p)` is air, with both
  endpoints valid. From this single relation the file *derives* the
  horizontal-slot structure (`moveGraph_adj_slot`, `moveGraph_slot_unique`) and
  hence **degree ≤ 4** — the four cardinal directions, no diagonals — and shows an
  edge's air footprint is exactly its `AirReadByEndpoint` cells
  (`step_air_footprint`). Degree-≤4 is a theorem here, not an input.
- **Which edges a placement cuts** (lines 648–796): `World.place C` flips one
  cell to solid. `moveGraph_place_adj` shows an edge survives unless an endpoint
  *reads* `C` as air; `moveGraph_place_cut_reads_air` is the contrapositive. The
  payoff is `place_headroom_cuts_ascend_only`: placing at the headroom cell
  `D.up.up` cuts exactly `D`'s **ascend** edges and leaves `D` itself valid with
  its flat/descend edges intact — the `S = D.up.up` case that the gadget later
  normalises (`ascend_cut`).
- **`BladeCandidate`** (line 244): `D = S ∨ D = S.down ∨ D = S.down2` — the blade
  is the placed cell, one below, or two below (L1).
- **The frozen rule** (lines 298–354): `FrozenInvariant` (no two eligible works
  conflict in a blade column) implies `VerticalUnlockInvariant` (at most one
  eligible work per blade column), which gives `same_blade_same_work`: **distinct
  eligible works have distinct blades.** This is the single fact the frozen rule
  is consumed for.

---

## 2. `OriginalState`, the conservative cut, and the real-vs-conservative bridge (lines 1327–1650)

`OriginalState` (line 1336) packages the inputs (field meanings are in the
README). Two graphs model a commit:

- **`cutGraph w := graph.deleteIncidenceSet (blade w)`** — the conservative cut,
  deleting *all* of the blade's edges.
- **`committedGraph w := comap pos (world.place (block w)).moveGraph`** — the
  *real* post-commit navmesh, the world with the block placed, pulled back along
  the embedding.

`cutGraph_le_committedGraph` (line 1460) proves `cutGraph w ≤ committedGraph w`:
every edge surviving the conservative cut survives the real commit (an edge dies
only if an endpoint reads the block as air, and the unique such endpoint *is* the
blade). Splitter predicates come in both flavours — `isThreeSplitter`
(conservative, line 1569) and `realThreeSplitter` (against `committedGraph`,
line 1633) — and `isThreeSplitter_of_real` (line 1645) transfers a real splitter
to a conservative one via the refinement lemma `GraphThreeSplitter.mono_le`. So a
*conservative* contradiction refutes a *real* one. Supporting:
`componentLive` / `abandonedComponent` / `keptComponent`, and
`abandonedComponent_unique_of_not_isThreeSplitter` (line 1620): a placement
the planner would actually make — not a 3-splitter — strands **≤ 1** abandoned
live region, so "the severed region" is well defined later.

**The keep-upper sublayer** (lines 1424–1537) lives here too, used only by the
§9.5 optimization: `blade_y_le_block` / `blade_y_le_stance` (the blade sits at or
below its block, hence — given P-1 — at or below the stance), `upper_edge_survives_cut`
and `upper_reachable_survives_cut` (a route staying strictly above the block
survives the cut), and the abstraction `UpperReachable` /
`cutGraph_reachable_of_upper`.

---

## 3. The finite-tree counting obstruction (lines 797–936)

The arithmetic engine, straight from mathlib's `SimpleGraph.IsTree` API:
`tree_branch_count_bound` (line 877) — a finite tree with `k` leaves has at most
`k − 2` vertices of degree ≥ 3 — together with `degree_ge_three_of_three_neighbors`
and the summation `branch_count_obstruction` (line 806). This is the
"too few branch points" fact the whole avoidability argument is driving toward.

---

## 4. Abstract counterexample scaffolding (lines 937–1326)

A chain of "no counterexample exists" structures, each thinner than the last,
that the later tree work discharges: `AbstractCounterexample` /
`no_abstract_counterexample`, `TreeCounterexample` / `no_tree_counterexample`,
and `TreeSplitterSemantics` (line 1117) — whose fields used to be *assumed* and
are now *proved* by §§5–6. The section closes with the **component-level splitter
vocabulary** (lines 1242–1326): `GraphComponentLive`, `GraphAbandonedComponent`,
`GraphThreeSplitter`, and the refinement-transfer lemma `GraphThreeSplitter.mono_le`
that powers the real→conservative bridge above.

---

## 5. Tree betweenness — the combinatorial heart (lines 1651–1933)

`namespace TreeBetween` builds a `Between`/`Side` calculus on the *unique* path of
a finite tree (`treeWalk_unique`):

- **`Between T a b c`** — `b` lies on the `a`–`c` tree path; with `between_symm`,
  `between_split`, `between_trans1`.
- **`cutReach_iff_not_between`** (line 1743) — the bridge between graph
  reachability after deleting a vertex and tree betweenness: `a` reaches `c`
  avoiding `b` iff `b` is *not* between them.
- **`Side T a r`** — the component of `T − blade` on `a`'s side, with
  `mem_side_iff_not_between`, `self_mem_side`, `blade_notMem_side`,
  `side_convex` (a side is path-convex), `side_eq_of_mem`.
- **the nesting lemma** `side_nest` / `between_nest` (line 1792): for cuts `v, u`
  with `u` in component `A` of `T − v`, every component of `T − u` except the one
  holding `v` is `⊆ A`. (Sides of *different* cut vertices can cross, so this — and
  the minimal-fragment disjointness it powers — is a real argument, not laminarity.)
- **`side_ne_of_separated`** (line 1854) — separated stances sit in different
  sides; the lift used to read a graph 3-splitter as a tree configuration.

---

## 6. The tree-level theorem and the Steiner branch count (lines 1934–2724)

`namespace FragmentTree.Config` is the formal tree-level finish (minimal
fragments disjoint → some fragment holds a short work → contradiction):

- **`minimal_disjoint`** (line 2031) — *minimal abandoned fragments are pairwise
  disjoint*, from nesting + minimality.
- **`short_contradiction`** (line 1993) — the finish: no minimal fragment
  can contain any work's blade.
- **the branch-count data** — `chosenWork` (a witnessing work per minimal
  fragment), `chosenWork_injective` (disjointness ⟹ distinct works),
  `chosenBlade_injective` (distinct works ⟹ distinct blades),
  `chosenBlade_notMem` (each chosen blade lies outside every minimal fragment),
  and `chosenBlade_separates` (line 2354) — the degree-≥3 evidence: `b(w_A)`
  separates `A` from two *other* minimal fragments.
- **the Steiner construction** (lines 2150–2571) — `SteinerSupport` /
  `steinerGraph` / `steiner_isTree` build the rooted subtree spanning one terminal
  per minimal fragment; `chosenBlade_steiner_degree_ge_three` and
  `steiner_leaf_terminal` feed `tree_branch_count_bound` to give
  `false_of_branchCount`. This replaced the former assumed `SplitterTreeBridge`
  branch-count premise.

---

## 7. The block-cut-tree bridge — the gadget graph (lines 2725–3034)

The one place the prior prose proofs *assumed* a structure (the block-cut tree —
"the blades form a tree") — here it is **constructed**.

`namespace NavmeshTreeEmbedding` (`structure NavmeshTreeEmbedding`, line 2750)
and the concrete `gGraph` (line 2867) build a graph on nodes **`Vertex ⊕ Work`**:
each blade vertex's navmesh edges are rerouted through a fresh blade node
`Sum.inr w`, leaving the old position `Sum.inl (blade w)` as a pendant. Its facts
hold outright:

- node distinctness is just `Sum.inl ≠ Sum.inr`;
- **`gConnected`** (line 2931) — the gadget is connected, so it has a spanning
  tree (`spanningTree_isTree`, line 2786);
- **`gFaithful`** (line 2975) — a path avoiding the blade *node* projects to a
  navmesh path avoiding the blade *vertex* (forward faithfulness);
- **`gCoFaithful`** (line 3004) — the **reverse** lift: `cutGraph`-reachability
  lifts back into gadget reachability avoiding the blade node. This is what a
  fixed tree could not supply (a tree over-separates), and it is what later lets
  "still reachable after the cut" be a usable fact;
- **`gProj_ne_blade`** (line 2941) — needs *distinct works to have distinct blade
  vertices*, which is exactly where the frozen rule is consumed in the final
  theorem.

`toConfig` turns the spanning tree into a `FragmentTree.Config` (via
`side_ne_of_separated`), and **`not_all_realThreeSplitters`** (line 3064) falls
out: assuming every work is a real 3-splitter feeds a nonempty configuration into
`false_of_branchCount`. The only premise is `Nonempty Work` (logically
necessary). **This is Guarantee 1.**

---

## 8. The §9.6 liveness-hint engine, abstract (lines 3069–3317)

`namespace LivenessHint` proves the deadness-hint *inductive step* on the spanning
tree. `structure Scenario` carries the tree, the committed work, its blade and the
cut. Liveness comes in two tenses:

- **`LiveBefore`** — pre-placement (committed still counts, no cut);
- **`LiveAfterIn o`** — liveness within the probe's after-component `Side T cut o`:
  a side holds a still-pending work whose stance *survives the cut from `o`*
  (`survivesCut`, an abstract relation grounded later to navmesh reachability
  avoiding the committed blade).

Deadness is **derived, not assumed**, by either mechanism:

- **`before_not_after_cause`** (line 3169) — a side live before but dead after lost
  a witness that *either is the committed work* (work-completion) *or was stranded
  beyond the cut* (disconnection). Exactly §9.6's two mechanisms.
- **`downgrade_kills_side`** (line 3242) — a downgrade forces one abandoned side
  dead.

The locality turns on one engine lemma:

- **`not_threeSplitterAfter_of_blade_in_deadAfter`** (line 3210) — *no
  still-3-splitter's blade lies inside a dead side*: at most one of its still-live
  sides reaches out through the gate; the rest nest inside the dead region, and a
  3-splitter needs two.

From it: **`wake_downgraded_from`** / `no_threeSplitterAfter_before_gate`
(lines 3264, 3282) — a probe fired from *anywhere* in a freshly-dead side reaches
the downgraded gate before any surviving 3-splitter. And **`gate_between_survivor`**
(line 3300) *derives* the betweenness (rather than assuming an order): a survivor's
blade sits strictly beyond the gate, so any path out to it crosses the gate first.
This is the order-independence that makes the planner's single one-directional tour
walk correct — the former `hbtw` interface assumption is gone.

---

## 9. Grounding the engine in the real navmesh (lines 3340–3658)

`probeScenario e` builds a `Scenario` from a real `OriginalState`, reusing the
gadget embedding so `blade`, `stance`, the spanning tree and the cut are genuine
navmesh objects (and `stance ≠ blade` for free, being `inl`/`inr`). The three
abstract hypotheses become navmesh facts:

- **subscriber** — `threeSplitterBefore_of_isThreeSplitter` (line 3389): a real
  conservative 3-splitter is a tree-level `ThreeSplitterBefore` (`side_ne_of_separated`
  + `gFaithful`).
- **survivor** — `threeSplitterAfter_of_survivors` (line 3419): a still-splitting
  work whose witnesses survive lifts to `ThreeSplitterAfter`, using the reverse
  lift `gCoFaithful` for the "still reachable" direction.
- **dead side** — `notLiveAfterIn_of_real_dead` (line 3456): the §9.6 trigger as a
  navmesh condition — no still-pending `v ≠ e` reaches the probe origin both
  avoiding `w`'s blade and `e`'s blade (the region went work-free).

These compose into **`wake_downgraded_grounded`** (line 3478) — the inductive step
with navmesh hypotheses in and bookkeeping-tour betweenness out. The two probe
origins (`probeOrigins`, line 3490: the stance, or a blade-neighbour) give the two
wakes, each closed end to end:

- **cut wake** — `cutProbe_covers` (line 3501, via the general graph fact
  `severed_has_boundary`: a severed walk must exit a still-reachable neighbour of
  the cut) and `cutProbe_wakes` (line 3545);
- **work-disappearing wake** — `stanceProbe_wakes` (line 3522), fired from the
  stance region `e` just emptied;
- **`stanceProbe_wakes_concrete`** (line 3572) — the same step with *only* navmesh
  notions in its signature (no `Scenario` predicate leaks out).

`hdead_region_indep` (line 3604) shows the dead-region condition is
origin-independent — so **one ping per dead region** suffices. `cutPing_redundant`
/ `cutPing_redundant_of_upper` (lines 3625, 3646) are the §9.5 optimization: if the
cut-ping origin shares the dead region with the stance (discharged to the
above-block route via `cutGraph_reachable_of_upper`), the stance ping already wakes
the gate, so the ≤4 cut pings are redundant.

---

## 10. The mechanism dichotomy and the capstone (lines 3659–3804)

*Why* is a dead region always one of the two wakes? Because a placement that is
**not itself a 3-splitter** affects connectivity in exactly three ways:

- **`placement_trichotomy`** (line 3696) — severs no live work; or severs with
  blade = stance; or severs with blade ≠ stance. (The two severing cases share
  one coverage argument: `severs_abandonedComponent` +
  `abandonedComponent_unique_of_not_isThreeSplitter` make the stranded live
  fragment unique, so the D=S/D≠S split governs only the *number* of pings.)
- **`downgrade_mechanism`** (line 3727) — the grounded `before_not_after_cause`:
  whatever lost work downgrades a gate, the cause is exhaustively *consumption*
  (`v = e`) or *severing* (`v ≠ e`, reachable before by connectivity, not after).
- **`severed_fires_probe`** / **`mechanism_fires_probe`** (lines 3741, 3756) — feed
  the severing branch into `cutProbe_covers`; every cause is the consumed `e` (→
  stance probe) or a fired cut probe (→ cut probe), no third possibility.

**`downgrade_woken`** (line 3788) is the capstone — both mechanisms fused, **no
geometric residual**. Inputs: `o ≠ blade e` (the dead region has a real
representative) and a region-level `hdead`. The proof is a single case split —
*does the dead region still reach the stance?*

- **yes** → fire the *stance* probe (`hdead` transfers to `stanceVertex e` for
  free, it sits in the region);
- **no** → the region is stranded, so by graph connectivity the stance reached `o`
  before the cut, and `cutProbe_covers` fires a surviving blade-neighbour *inside*
  the stranded region.

Either way it yields a genuinely *fired* origin `o'` reaching `o`, with
`∀ w', ThreeSplitterAfter o' w' → Between o' (gate) w'`. Neither branch is vacuous,
and there is no co-location hypothesis — firing the cut probe into a stranded
region needs none. **This is Guarantee 2.** This split (which probe to fire) is the
coverage-relevant complement of `downgrade_mechanism`'s split (why the region
died).

**The probe-count bound** (lines 3805–3856) closes the section: `graph_degree_le_four`
packages the derived degree bound at the `OriginalState` level (apply
`degree_le_four_of_unique_cardinal_slots` to the grounded slot lemmas);
`cutProbe_count_le_four` is its corollary at the blade — the cut-probe origins (the
second `probeOrigins` disjunct) are the blade's neighbours, ≤ 4; and
`probeOrigins_ncard_le_five` bounds the whole origin set (`{stanceVertex e} ∪
neighbours`) by 5. So a placement fires at most five probes, the constant the
§9.6/§11.46 `O(n)` accounting needs.

---

## 11. What stays an input, and what is only an optimization

- **`frozen` is load-bearing** in the proved core (via `gProj_ne_blade`); the final
  theorem provably depends on it.
- **The over-count is the safe direction** (`cutGraph_le_committedGraph`;
  `committedGraph` over the pre-existing vertex set): a non-splitter is genuinely
  safe.
- **The keep-upper §9.5 layer is an optimization, not correctness.**
  `cutPing_redundant_of_upper` reduces the "one stance ping instead of ≤4 cut
  pings" claim to a single residual: that the dead region sits on a route *above
  the placed block* (`UpperReachable`). That route's existence is a fact about a
  concrete world's horizontal layout, which this abstract model does not carry, so
  it is left as a clean hypothesis. Guarantee 2 itself (`downgrade_woken`) fires
  whatever probe reaches the region and needs none of this.
- **Out of scope** (separate obligations): the return/abandonment machinery (§8.5),
  the frontier-vs-pending distinction (§9.6), a quantitative splitter bound, and a
  proof that a real planner produces these `OriginalState` inputs.

---

## 12. Axiom audit

`AxiomCheck.lean` `#print axioms` on every headline theorem —
`not_all_realThreeSplitters`, `downgrade_woken`, the two wakes, the dichotomy
chain, and the keep-upper discharge. All report exactly
`[propext, Classical.choice, Quot.sound]`: no `sorry`, no project axiom.
