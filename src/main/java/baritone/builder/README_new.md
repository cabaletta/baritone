# Baritone Builder 2 — The Plan

This document supersedes the planning sections of `README.md`. The original README remains accurate on motivation (why the old `BuilderProcess` is unfixable), on the Minecraft-isolation strategy (`mc/` subpackage, `int` block states, `BlockStateCachedData`), on fixed-point arithmetic (`Blip`, 1/16 block), and on the preprocessing phases that are already implemented. What it did *not* have was a credible answer to the central question: **how is the plan actually generated without falling into an exponential search space?** This document is that answer.

---

## 1. Core thesis

The old builder failed because **heuristics carried correctness load**: every patch ("don't break for 5 ticks after placing", "only place at or below foot level") was load-bearing, so every patch was a potential deadlock. The original Builder 2 design (A* over nodes identified by player position × Zobrist hash of world modifications) fixed the "no plan" problem but replaced it with an O(2^blocks) state space. That was probably always a bad idea.

The actual design is:

> **A greedy constructive algorithm that maintains a small set of invariants, consulting an augmented dynamic-connectivity structure to check them in polylog time per candidate. No search. No backtracking. Heuristics affect only cost, never correctness.**

The foundational claim, argued in §6, is that monotone-placement building admits an **exchange argument**: deferring work never destroys its feasibility, *except* at sealing events — and sealing events are statically computable from the schematic and handled by ordering. Therefore greedy is complete, and the exponential state space was an illusion: we never needed to distinguish 2^n world states, because almost all of them are interchangeable with respect to what remains possible.

Consequences of this inversion:

- **A suboptimal greedy choice never costs a search and never costs un-placing prior work. At most it costs scaffolding and inconvenient walking.** Backtracking is converted into blocks, and blocks are cheap.
- Heuristics (slice tiebreaks, pad placement, fill order) can be wrong, lazy, or absent, and the build still finishes. They are pure quality knobs on a system that is correct by construction.
- The complexity target is **O(n polylog n) plan-time** for n blocks. This matters because the block count of a build scales with its *interestingness* — somewhere between the square and cube of its linear dimension — so anything with a linear-time-per-action term dies at realistic schematic sizes (128³ ≈ 2M blocks).

---

## 2. Axioms

Decisions we have committed to. Each one is load-bearing; changing one requires re-deriving §6.

- **A1 — Bottom-up.** Construction proceeds in Y-level slices, bottom to top. The dependency graph never points downward. The player walks on top of the build as it is being made.
- **A2 — Clear area.** The build area starts empty (superflat-style). The working universe ends at the border of the declared build area; that border counts as "outside."
- **A3 — No breaking, except own movement scaffolding, as a planned step.** We never break pre-existing terrain and never un-place schematic blocks or structural scaffolding. Ephemeral *movement* scaffolding (bridges, pillars, landing pads — see §7) is placed and broken by explicit plan steps. This does not resurrect the old builder's place/break oscillation: the disease was never breaking per se, it was *unplanned* breaking re-derived reactively every tick. Here the planner decides once, in a linear plan.
- **A4 — Scaffolding is permitted in want-air cells, but only ephemerally.** Movement scaffolding may transit through cells the schematic wants to be air, because it is cleaned up (§7). Structural scaffolding (Phase 3) is permanent and is merged into the schematic before ordering.
- **A5 — The accepted-impossible class.** A small set of block states cannot be built bottom-up and are rejected (or skipped with a warning) at analysis time. Canonical example: a downward-facing piston or dispenser, which can only be placed by a player standing well below it — a vantage that never exists when you are standing on top of what you are building. We are okay with this.
- **A6 — No floating point on any hot path.** Costs and player Y are fixed-point (`Blip`, denominator 16). Unchanged from the original design.

---

## 3. Pipeline

```
schematic
   │
   ▼
[P1] Placement dependency analysis        (implemented)
   │     PlaceOrderDependencyGraph: 6 bits/block — which faces it can be placed against.
   │     DependencyGraphAnalyzer: every block placeable, placeable-route from exterior.
   ▼
[P2] Slicing                              (implemented)
   │     TarjansAlgorithm: SCCs of the dependency graph collapse into a DAG.
   │     In practice: connected same-Y chunks ("slices"). DependencyGraphScaffoldingOverlay
   │     maintains the collapsed DAG incrementally as scaffolding is added.
   ▼
[P3] Structural scaffolding               (implemented: DijkstraScaffolder; in progress: simultaneous)
   │     Scaffolder adds permanent support scaffolding until the slice DAG has a single
   │     root at the bottom. Output is merged into the schematic: from here on,
   │     "the schematic" means schematic ∪ structural scaffolding.
   ▼
[P4] Seal analysis                        (designed, not implemented — see §5)
   │     Bottom-up sweep over the final schematic's player-fat air space.
   │     Output: the pocket forest (which air regions get capped, and their nesting)
   │     expressed as additional ordering edges in the slice DAG: interior before cap.
   ▼
[P5] Greedy plan construction             (designed, not implemented — the core, see §4–§6)
   │     Walks the slice DAG bottom-up, innermost-first. Player tracked in superposition
   │     (component identity, not coordinates). Every candidate placement is checked
   │     against the stranding invariant via the augmented connectivity structure.
   │     Output: a linear plan — placements, movements-between-components,
   │     scaffold place/break steps.
   ▼
[P6] Plan post-processing                 (designed, not implemented)
   │     Time-travel pad insertion (§7), cleanup scheduling at last-use,
   │     eventually inventory chunking (§9).
   ▼
[P7] Validation                           (not implemented — build this FIRST, see §8)
   │     Dumb simulator replays the plan against full PlayerPhysics: every movement
   │     traversable, every placement raytrace-legal. Independent of the planner.
   ▼
[P8] Execution                            (future)
         The micro-executor turns "place these blocks from somewhere in this
         component" into stances, looks, and clicks. Bounded local search is
         acceptable here — it is O(1)-sized and carries no global correctness load.
```

---

## 4. The player in superposition

A plan node is **not** "player at (x, y, z)". The player is tracked as *somewhere within a connected component of the navigable surface*. We plan which component the player occupies, and we order block placements so that:

1. The current component always contains (or can be extended by scaffolding to reach) placeable work, and
2. No placement ever cuts off a component that still contains pending work — unless we choose to be on the side that lets us continue (and the abandoned side is *finished*).

This is the correct quotient of the state space. Exact stances, looks, and within-component walking are resolved by the micro-executor at execution time, where small bounded search is harmless.

When a placement splits the surface, the superposition collapses: the plan records which side the player is on. The side-choice is constrained by the stranding invariant (never choose a side whose complement still has pending work) and is otherwise a cost heuristic.

### 4.1 The navigable surface

`NavigableSurface` maintains the walkable graph over a dynamic-connectivity structure (`ConnGraph`, vendored Holm–de Lichtenberg–Thorup: O(log²n) amortized edge update, O(log n) connectivity query). Critical modeling decision: **edges exist only for movements the player can do AND undo** (`PlayerPhysics.bidirectionalPlayerTravel` — falls count only if ≤ jump height, 1.25 blocks). "Connected" therefore means *mutually* reachable. This makes undirected connectivity sound for a safety predicate in a world whose real movement graph is directed (you can fall 20, you can't jump 2). The price is conservatism: one-way descents are invisible to this layer. They are recovered at the planning layer by the escape procedure (§6.2), not by the connectivity layer.

### 4.2 The augmentation: where the structure earns its keep

Plain connectivity ("are A and B still connected?") could in principle be approximated by early-exit bidirectional BFS, which is fast *when the answer is yes*. We rejected that approach for two reasons, recorded here because the temptation will recur:

1. **The queries that matter have no early exit.** "How much pending work is on the side I'm about to abandon" and "what is the lowest pending slice over there" are aggregates; counting requires visiting the entire component unless maintained incrementally. BFS cost is **anti-correlated with boringness**: free on a mountain whose slices stay simply connected forever, Θ(component) at exactly the load-bearing moments — branch points, abandonment decisions — of exactly the builds people care about. The augmented structure is indifferent to interestingness: unconditional polylog.
2. **Branch points are emitted, not detected.** Detecting "your slices have just become disconnected components — this is a decision point" is itself linear-per-check if done by search. With the connectivity structure, the placement that splits the surface surfaces the split *as part of its own bookkeeping*, and the two sides arrive with their aggregates already attached. The hardest analysis problem in the planner dissolves into a stream of certified events.

The attachment design (current best plan):

- **Assignment is frontier-targeted, not proximity-targeted.** Each surface vertex's attachment reflects *currently-placeable* blocks (the bottoms of pending dependency chains) within reach (~5 blocks, cf. `PlayerReachSphere`) — not all pending work. Rationale: high-up pending work has no surface near it yet, but it cannot be stranded without its chain-bottom (which IS visible to a reach-scan, by induction up the dependency chain) being stranded too. Since structural scaffolding is merged into the work set, every pending chain bottoms out within reach of current-or-potential surface.
- **Attachment: min pending slice ID. Combiner: min.** The stranding check only needs existence (null-coalesce would do), but min costs the same single int and additionally answers "what's next over here" — the bottom-up greedy's natural direction signal. Upgrade to small-bitset union only if direction-finding proves to need it.
- **Update cost per placement:** a placement removes itself from the frontier and admits at most its neighbors; vertices needing attachment recomputation are those within reach of a handful of cells — constant-bounded work, then O(log n) percolation, with the `equals` early-cutoff (cf. `CountingSurface.Attachment`) stopping unchanged paths.

**Open hardening (the one remaining conceptual hole — see §9.1):** reach-distance is necessary but not sufficient for placeability. The assignment must eventually be *stance-aware* (§9.1), or it can over-promise and break the invariant.

**Speculative direction:** "work remaining" may itself want to be a second dynamic-connectivity instance over the *ghostly intended blocks* — tracking whether each pending cluster retains any connection to "reality" (the buildable frontier), so that no decision can orphan a region of intended-but-unplaced work. Unvalidated; recorded here as a candidate mechanism for the stance-awareness problem.

---

## 5. Seal analysis: the one hard constraint

**The snowglobe rule.** When a set of placements fully encloses a region (player-fat: a 1×2 body cannot pass), anything pending inside is lost forever — A3 means we can never break back in. This is the **only** hard ordering constraint in the entire system. Everything else — courtyards, spires, overhangs, arbitrary hairballs — is a cost problem, handled unconditionally by the escape procedure (§6.2).

**Why it's static.** The schematic-plus-structural-scaffolding block set is fixed after P3 and grows monotonically during construction (movement scaffolding is ephemeral and its seals are self-inflicted and removable). Monotonicity gives: any region sealed at time t is sealed in the final state. Therefore all possible seals are visible in a single preprocessing pass over the *final* block set.

**The sweep.** Because the agent is a gravity-bound walker on top of a monotone bottom-up build, 3D enclosure reduces to the evolution of 2D cross-sections: sweep slices bottom-up, maintain connected regions of player-fat free space per level (full-cube assumption for hypothetical scaffolding makes the 1×2 fatness check trivial), and track **capping events** — a free region with no player-fat continuation upward or outward. The output is a pocket forest with innermost-to-outermost nesting, emitted as ordering edges into the slice DAG: *all work inside a pocket precedes the slices that cap it*. This is the same kind of object as the placement dependency edges from P1 — mobility-dependencies alongside placement-dependencies, feeding the same ordering machinery.

**Doors dissolve into capping.** We never seal a pocket sideways. By A1 we are always standing on top of a partially complete roof, placing its remaining blocks at or below our feet, from outside, with the rest of the world still open behind us. So there is no door-selection problem in the general case — the "door" is simply the last part of the cap, and the constraint is purely the ordering edge above. (Residual: the final cap blocks must be placeable from above per their dependency bits — blocks that can only be placed from below fall into the accepted-impossible class A5, caught in P1.)

**Conservatism is safe.** An over-approximate seal analysis (treating a reach-through-able aperture as sealed, say) only adds ordering edges — cost, not incorrectness. Exactness (reach halos through small holes, etc.) is a quality refinement, not a launch requirement.

**A block-time veto is the wrong altitude — do not reintroduce one.** An online check that says "you can't place this, it would seal off the interior!" discovers a slice-level constraint at block granularity, forcing slice-level abandonment and replanning — the old builder's disease in formal clothing. The constraint lives in the DAG, where the ordering decision is made. If any runtime air-side check survives at all, it is a debug *assertion* that preprocessing was right, never a control mechanism.

---

## 6. The completeness argument

This is the "it works" foundation on which all heuristics rest. Written as a procedure plus invariants, deliberately, so that each can become a fuzz-test assertion.

### 6.1 Invariants

- **S (stranding).** No placement is committed if it would disconnect a surface component whose pending-work aggregate is nonzero — unless the player's chosen side retains a route (possibly via future scaffolding) to that work. Checked per candidate in O(log n) via the augmentation. This invariant is *exact*, not heuristic: any approximation here reintroduces "oops, stranded" — i.e., backtracking — which is the disease this design exists to cure. The cheapness of the check is what permits checking it promiscuously, on every candidate; an O(n) check would invite batching/caching/approximation, and complexity would creep back. **The data structure's speed is what allows the algorithm to stay simple.**
- **H1 (openness).** Every baseline (a completed surface from which un-built branches rise) with pending work above it remains air-open at its own Y level until its subtree completes. Preserved by innermost-first ordering: the only structures that could close a baseline are, by definition of the pocket forest, ordered after its subtree.
- **H2 (return).** From atop any completed work, any open baseline is reachable by: walk/scaffold-bridge to the edge of the (finite) structure, fall, land on a pre-placed pad (or water). Cost: O(structure diameter) walking, O(1) net blocks. H1 is exactly what guarantees the pad was placeable when we were last at the baseline.
- **Ordering rule.** Children of a branchpoint are scheduled innermost-to-outermost per the pocket forest (the castle wall is always built *after* the sculpture in the courtyard), and pocket interiors complete before their caps. Sealed pockets are the hard tier; lateral encirclement is only a cost tier (the escape procedure handles it regardless).

### 6.2 The universal escape procedure

From the top of anything — arbitrarily complicated hairball of caps, overhangs, and strange shapes — return to any open baseline:

1. Bridge/walk to the structure's lateral edge, **breaking the bridge behind you** as you go (each step, the block behind your previous position is within reach).
2. Consume the final block by **digging down through it** — you fall with it.
3. Fall (water bucket / pad), landing on a pad pre-placed at baseline level, outside the structure's footprint — placeable back when we were last at the baseline, by H1.
4. Step off, break the pad.

Net scaffolding residue: **zero**. This procedure requires no analysis of the geometry being escaped — only finiteness and H1. This is why encirclement never rises to a correctness constraint.

### 6.3 Cleanability lemma

A movement-scaffolding block is cleanable exactly when its **last traversal is non-ascending**: bridges are consumed in reverse, pillars are consumed by digging down through them, but a pillar ascended and left below you necessarily remains. Bottom-up construction makes ascent happen *by building the schematic itself*; the only invariant-exercising movements are descents and laterals — precisely the cleanable class. Mid-build revisits (e.g., a torch on a finished wall) use tower-up → place → dig-back-down: zero residue. Cleanability is thus a *corollary of correct ordering*, not an independent assumption. The exception class: a pocket whose only exit forces an ascent (snowglobe with a high window) strands a pillar inside; the ordering should prevent late re-entry into pockets, making this pathological rather than routine.

### 6.4 Termination

The greedy loop is: pick the best candidate from the unlocked frontier; if S permits, place; else defer. Deferral always points at the work that must come first (the aggregate on the would-be-stranded side), so one-way conflicts make progress. Mutual conflicts exist at micro scale — two blocks where each one's only stance is destroyed by the other (stairs facing into each other, mutually-pointing shulker boxes, a decorative piston floor with internal dependency cycles). These are resolved by **stance synthesis**: place a temporary scaffold block, place the first target, break the scaffold, place the second. This is a first-class (bounded, local, O(1)-sized) move of the planner. With it, every deferral either points to doable-first work or is resolved locally; no defer-cycle survives. Intra-slice dependency cycles do not rise to the macro level.

### 6.5 What this buys

Total plan-time: every placement costs polylog (S-check, augmentation update, event handling), preprocessing is near-linear, so **O(n polylog n)** overall. In-game walking from escapes is plan *quality*, bounded by O(diameter) per return, and is what heuristics shave. The build always finishes; heuristics only decide how elegantly.

---

## 7. Scaffolding taxonomy

Three kinds, with different lifetimes and different owners:

| Kind | Owner | Lifetime | Example |
|---|---|---|---|
| **Structural** | P3 Scaffolder | Permanent (merged into schematic) | Support column under a floating island |
| **Movement** | P5 greedy / P6 post-processing | Ephemeral; broken at last use | Escape bridges, pillars, landing pads |
| **Stance** | P5 micro-resolution / P8 executor | Momentary (place → use → break) | Block to stand on to place the first roof stair; cycle-breaking for mutually-dependent directional blocks |

**Movement scaffolding bookkeeping.** The plan is a linear sequence, so every scaffold block's last use is computable; its break-step is scheduled there, and the descent that uses it last visits it anyway (cleanup is self-financing). A pad shared by two future descents is broken after the second.

**Time-travel pads.** Retroactive insertion of a pad earlier in the plan ("place this at the baseline, before ascending, so the later fall has a target") is an *optimization, never a correctness mechanism*: if the planner is sealed off from nothing (H1), a route exists without the pad — possibly a long climb. So the core algorithm needs no plan-history surgery; P6 inserts pads where profitable. Validity condition: the pad's cell must be quiet during [placement, landing] — free to satisfy, since the pad sits in territory whose work is either done (inner) or scheduled later (outer), and during the window we are up on the branch.

**Preemptive stance scaffolding for directional blocks.** Some placements require the player to stand "roughly over there-ish" — and over-there is air in the schematic (the villager-house roof: nowhere to stand when placing the first eave stairs). P1/P5 must detect placements whose every valid stance is air and schedule stance scaffolding preemptively. A1 softens this considerably: going in Y-slices, there is almost always an above-and-to-the-side stance. What survives detection as truly stanceless under bottom-up order is the accepted-impossible class (A5).

---

## 8. Validation strategy

**Build the validator before the greedy.** A dumb simulator that replays a finished plan against full `PlayerPhysics` — every movement traversable, every placement raytrace-legal (`Raytracer`), inventory of invariant assertions checked at every step — is completely independent of the planner's cleverness, and converts every design mistake into a failing test instead of a stuck bot. The property-test style of `NavigableSurfaceTest` (`fillSurfaceInOrderMaintainingConnection`) is the template; point the fuzzing at:

- "No component with nonzero pending aggregate is ever abandoned" (invariant S, the product-bookkeeping killer).
- H1 across randomized pocket-bearing schematics.
- Cleanup completeness: at plan end, world == schematic exactly (zero movement-scaffolding residue except documented pathological pockets).
- Replay determinism of the connectivity structure itself (already heavily fuzzed: `ConnGraphFuzzTest`, `RedBlackNodeFuzzTest`).

There will be tons of bugs. They will live in the frontier↔component bookkeeping (the update protocol of §4.2), which is exactly where machine-checkable invariants are cheapest to enforce.

---

## 9. Open problems

Ranked by how much thinking (vs. typing) remains.

### 9.1 Stance-aware work assignment — the one conceptual hole

Reach-distance is necessary but not sufficient for placeability: line-of-sight, required horizontal facing (stairs, glazed terracotta), Y-hit constraints (trapdoors, pistons). A north-facing stair can be reach-close to the south-side component while placeable only from the north; a distance-based aggregate would bless abandoning the north side. Stranded; invariant S violated. The assignment must become a sound *conservative* per-component summary of stance feasibility — allowed to under-promise, never over-promise — cheap to maintain as the surface evolves. Ingredients exist (`Raytracer`, `BlockStatePlacementOption`, `PlayerReachSphere`, `ReachabilityCache`); the summary's design does not. The "ghost graph" idea (§4.2) is one candidate. **Solve on paper before writing the greedy.**

### 9.2 Seal-analysis exactness

The fat-erosion sweep with full-cube scaffolding assumption is simple; reach-through-aperture halos and partial-block fatness (fences, trapdoors) are fiddly. Conservative is safe (over-ordering, not incorrectness) — ship rough, refine for cost.

### 9.3 The update protocol for frontier × components

Pure engineering, but it is where the bugs live: attachments recomputed in reach-sized neighborhoods on every placement, percolation, split/merge event handling, side-choice recording. Defended by §8, not by cleverness.

### 9.4 Inventory and execution reality

36 slots, palettes larger than that, shulkers, ender chests, restock trips as plan steps (P6 chunking), deviation recovery (creeper knocks you off mid-plan → diff world against plan, recompute frontier, re-enter greedy — the monotone design makes resume-by-diff plausible but it is undesigned). All deferred; none of it threatens the foundation.

### 9.5 Quality heuristics — deferred by design

Branch tiebreaks, pad siting, serpentine slice fills, time-travel profitability, encirclement-aware cost ordering, residue minimization. Zero correctness load, infinite polish potential.

---

## 10. Decision log (rejected alternatives)

Recorded so the temptations don't recur.

- **A* over (position × world-Zobrist).** Rejected: O(2^n) state space; cost functions were unwritable because the abstraction was wrong (the stub graveyard in `GreedySolver` is the fossil record). Survives only as the micro-executor's bounded local search.
- **BFS / flood-fill instead of dynamic connectivity.** Rejected: the load-bearing queries are aggregates (no early exit) and disconnection-confirmations (Θ(smaller side) — and at branch points the smaller side is a whole branch). Cost anti-correlated with boringness; dies at n ≈ 10⁶–10⁷. See §4.2.
- **Permanent movement scaffolding.** Rejected in favor of ephemeral + cleanability lemma (§6.3); permanence survives only for structural scaffolding.
- **Runtime enclosure veto (dynamic air-graph connectivity).** Rejected as a control mechanism — wrong altitude (§5); seal constraints are static DAG edges. May survive as a debug assertion.
- **Single-snapshot 2D interior/exterior analysis at branchpoints.** Upgraded to the bottom-up sweep (§5): a snapshot misses roof-seals (events that happen slices later) and overhang pockets (no footprint on the baseline).
- **Directed connectivity (modeling one-way falls as edges).** Rejected: dynamic strong connectivity has no known polylog algorithm; bidirectional-only edges keep the structure sound, and one-way descents are recovered by the escape procedure at the planning layer.

---

## 11. Glossary

- **Slice** — a strongly connected component of the placement dependency graph, collapsed to a DAG node; in practice, a connected same-Y chunk of the build.
- **Baseline** — the completed surface the player stands on at a branching decision; the reference for interior/exterior ordering and for H1/H2.
- **Pocket** — an air region that becomes player-fat-disconnected from outside at some point during construction; computed by the seal sweep; carries the only hard ordering constraint.
- **Cap** — the placements that close a pocket from above. Always made standing on top, from outside.
- **Frontier** — the currently-placeable blocks (bottoms of pending dependency chains).
- **Superposition** — tracking the player as a component identity rather than coordinates.
- **Stranding** — cutting off a surface component that still has pending work; forbidden by invariant S.
- **Escape procedure** — the universal zero-residue return route: bridge-out-breaking-behind, dig-down-through-the-last-block, fall, pad (§6.2).
- **Time travel** — inserting scaffolding placements at an earlier point of the (not yet executed) linear plan; an optimization only.
- **Blip** — 1/16 of a block; the fixed-point unit for player Y and costs.
