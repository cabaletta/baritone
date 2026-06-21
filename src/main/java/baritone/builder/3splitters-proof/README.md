# Lean 4 proof: "no reachable state forces a 3-way split"

An isolated Lean 4 + mathlib project that machine-checks the counting core of
PLAN.md §9.7 / Rule C-7 (equivalently `../proof_codex.md` / `../proof_claude.md`).

```sh
docker build -t proof-3splitters-lean4 .
docker run --rm -v "$PWD":/work proof-3splitters-lean4 lake build
```

This README documents only the **interface** between PLAN.md and the Lean proof:
what is proved, and what is taken on faith.  The proof itself lives in
`Proof3Splitters.lean`.

## What it proves

`not_all_realThreeSplitters` is the machine-checked form of PLAN.md's
**"no reachable state forces a 3-way split"** (§9.7, secured by Rule C-7): there
is no reachable state in which *every* available work is a 3-splitter -- the
existence-livelock cannot arise.

A **3-splitter** is a placement whose blade cut leaves at least two live fragments
*besides* the player's own.  This matches PLAN's "three live fragments -- the stub
and both baselines": the player's (kept) fragment is **always** counted alive (it
is structurally excluded from the count and never tested for work), so the
threshold is two *other* live fragments.  A fragment is **live** iff it holds the
single stance some other work is credited to (Rule C-7).

Axiom report is clean: `#print axioms` gives only `propext, Classical.choice,
Quot.sound` -- no `sorry`, no project-specific axiom.

## What the proof assumes about the world (the API)

Each `OriginalState` field is an input taken on faith from PLAN.md.  Everything
between these inputs and the theorem is proved in Lean.

| Lean input | PLAN.md source |
|---|---|
| `world`, `Valid` (floor solid, body + head air) | player-position physics (§4) |
| `grounded`: navmesh edge = symmetrized primitive move `Step` | bidirectional surface graph, restricted repertoire (§8.4) |
| `blade_candidate`: blade is the placed cell, or one/two below | L1 (two-below cuts only ascend edges) |
| `stanceVertex : Work -> Vertex`; live = holds that stance | **Rule C-7** (load-bearing: the theorem is *false* without it) |
| `block` injective (`work_ext`) | work counted by block position |
| `frozen` (<=1 eligible work per column within `dy <= 2`) | frozen-zone ordering => distinct blades |
| `graph_connected` | the current navmesh is one area |

## The one open obligation

`SplitterTreeBridge` is a **premise, not a Lean `axiom`** -- a structure the
theorem takes as input.  It packages the only non-trivial thing the proof does not
yet build: the block-cut tree construction and the contracted-tree branch count
(PLAN §12.1-12.4 / codex Lemma 6 + §12.4).  The injective consumption of the branch
vertices is already proved; what remains is the graph contraction itself, which is
absent from mathlib.

## Honest scope

- **`frozen` is currently inert in the proved core.**  Its consequence (distinct
  blades) is consumed only inside the assumed `SplitterTreeBridge`, so the proved
  part never spends it.  Its necessity is real but lives in the open obligation.
- **`committedGraph` ignores positions a placement creates** (e.g. standing atop
  the newly placed block): it uses the real placed-world edges but the pre-existing
  vertex set.  New vertices can only *merge* fragments, so this over-counts
  splitters -- the safe direction (a non-splitter here is genuinely safe).
- **Out of scope** (separate obligations, not weaknesses of this theorem):
  keep-the-upper-side (§9.5), the return/abandonment machinery (§8.5), and the
  frontier-vs-pending distinction (§9.6).  A *quantitative* splitter bound, and a
  proof that a real planner produces these `OriginalState` inputs, are also outside
  the abstract core.
