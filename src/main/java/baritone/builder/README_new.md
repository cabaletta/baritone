# Baritone Builder 2 — The Plan

This document supersedes the planning sections of `README.md`. The original README remains accurate on motivation (why the old `BuilderProcess` is unfixable), on the Minecraft-isolation strategy (`mc/` subpackage, `int` block states, `BlockStateCachedData`), on fixed-point arithmetic (`Blip`, 1/16 of a block), and on the preprocessing phases that are already implemented.

What the original README did not have was a credible answer to the central question: **how is a complete building plan generated without falling into an exponential search space?** This document is that answer. It has been through adversarial review; the strongest objections raised, and what became of them, are recorded in §11, because the answers are as load-bearing as the design itself.

A glossary is at the end (§16). Terms defined there are used freely throughout.

---

## 1. Why the old builder cannot be fixed

The old builder has no plan. Its strategy is "do whatever places I can from wherever I happen to be, and pathfind somewhere else when stuck." Every one of its failure modes traces back to that: it places a block, then breaks the same block, then places it again, forever — patched by a counter that forbids breaking for five ticks after a place. It boxes itself in — patched by only placing at or below foot level. It walks to the far side of the schematic, breaking a schematic block on the way because that's the only route, then walks all the way back to re-place that block, then repeats, in a loop whose period is half a minute and which no local patch can see.

The diagnosis, precisely: **in the old builder, heuristics carry correctness.** Every patch is load-bearing, so every patch is a potential deadlock, and the patches interact. There is no fixing this incrementally, because there is no underlying guarantee to repair back *to*.

## 2. Why the first rewrite attempt also failed

The first Builder 2 design said: fine, let's plan properly. A plan node was a player position plus a fingerprint of every block modified so far, and the planner was a best-first search over those nodes. This is *correct* — and hopeless. The number of distinct "sets of blocks modified so far" is two to the power of the schematic size. The search-based `GreedySolver` in this package stalled with every cost function stubbed out, and it stalled for an honest reason: the cost functions were unwritable, because the abstraction was wrong. You cannot tune your way out of an exponential state space.

The realization that unlocked the current design: **almost all of those two-to-the-n world states are interchangeable.** It does not matter exactly which blocks exist when you decide what to do next. What matters is much coarser: which *areas* can the player walk around in, and which work remains where. If the plan can be built so that no decision ever needs finer information than that, the state space collapses to something a greedy procedure can walk through directly — no search, no backtracking.

## 3. The big idea

> **A greedy procedure builds the plan front to back, one placement at a time, and never revises a decision. It is kept safe not by looking ahead, but by a small set of invariants that are cheap to check and provably sufficient. Heuristics affect only cost — how much scaffolding gets used and how far the player walks — never whether the build completes.**

Three consequences of this inversion:

- **A bad greedy choice never costs a re-plan and never costs un-placing prior work. At most it costs extra blocks and inconvenient walking.** Backtracking is converted into scaffolding. Blocks are cheap; search is exponential.
- Heuristics can be wrong, lazy, or entirely absent, and the build still finishes. They are quality knobs on a machine that is correct by construction. This is the exact opposite of the old builder.
- The planner's total work is **n × (a few dozen elementary steps)** for an n-block schematic — in notation, O(n log²n). This target is not negotiable: the block count of a build grows with its *interestingness* (roughly the square to the cube of its linear size), so anything with a per-decision cost proportional to build size dies on precisely the schematics people care about. A 128×128×128 build is two million blocks.

The plan that comes out is a flat list of steps: place this block; be in this area; place and later break this scaffold block; descend here. Executing it is a separate, much smaller problem (§10, P8).

### The player in superposition

A plan step does not say "the player stands at (x, y, z)." It says "the player is somewhere in *this connected walkable area*." We call this tracking the player **in superposition**. Exact standing spots, view angles, and clicks are resolved at execution time by the micro-executor, where a tiny bounded search over a handful of nearby cells is harmless — it can't blow up, and it carries no responsibility for the plan's success.

When a placement splits the walkable area in two, the superposition collapses: the plan records which side the player is on. The recorded claim must be *true* — keeping it true is the job of the bookkeeping machinery in §9.

---

## 4. Axioms

Decisions we have committed to. Each is load-bearing; changing one means re-deriving §6 and §7.

- **A1 — Bottom-up.** Construction proceeds in horizontal layers, bottom to top. The placement dependency graph never points downward. The player walks on top of the build as it is being made. (Rationale: the player is subject to gravity; the top of a partially complete bottom-up build is exactly the surface a walking agent can use.)
- **A2 — Clear area, with margin.** The build area starts empty, like a superflat world. The declared working area is the planner's whole universe and its border counts as "outside" — and it **must include a lateral margin of open ground around the schematic's footprint** (a few blocks is enough). The margin is where landing pads, fall lanes, and walk-around routes live. A wall built flush against the working-area border is treated as enclosing whatever is on its far side, because the planner has no rights beyond the border.
- **A3 — No breaking, except our own movement scaffolding, as a planned step.** We never break pre-existing terrain, never un-place schematic blocks, never un-place structural scaffolding. Ephemeral *movement* scaffolding (§8) is placed and broken by explicit steps in the plan. This does not re-open the old builder's place/break thrashing: that disease was never breaking as such — it was breaking decided *reactively, over and over*, by code with no memory. Here the planner decides once, in a linear plan, and the decision is final.
- **A4 — Scaffolding may pass through want-air cells, but only ephemerally.** A cell the schematic wants empty may temporarily hold a movement-scaffold block, because that block is later broken. Structural scaffolding (permanent, e.g. the column under a floating island) is added in preprocessing and from then on is treated as part of the schematic itself.
- **A5 — The admitted-impossible class.** Anything that must be mounted on the **underside** of its supporting block, and anything that requires the **player to be below** the placement, cannot be built by this strategy, and we admit this as a general failure of the strategy rather than patching around it. Concretely: hanging lanterns, chains, bells, anything placed against a ceiling (levers, torches, buttons on the underside of a block), and downward-facing pistons or dispensers (the game orients them toward the placer, who would have to be standing several levels below — but bottom-up construction means the player is never below). Detected in preprocessing; the schematic is rejected, or the blocks are skipped with a warning. §12 discusses what relaxing this would take and why we are not doing it now.
- **A6 — No floating point on any hot path.** Costs and player Y are fixed-point integers (`Blip`, denominator 16). Unchanged from the original design.

---

## 5. The shape of the problem: what can actually go wrong

Before stating the invariants, it is worth listing, exhaustively, the ways a naive bottom-up builder can ruin a build. Everything in this design exists to kill one of these.

1. **Sealing.** You enclose a space completely (walls and roof) while work inside it is unfinished. A3 means you can never get back in. *Permanently fatal.* — handled by ordering (§7).
2. **Stranding work behind you.** You move upward past a spot whose work isn't done (a torch halfway up a wall), and by the time that work comes due, the places you could do it from are long abandoned. *Expensive at best, fatal at worst.* — handled by the layer invariant (§6.1).
3. **Blinding yourself.** You place blocks that block the line of sight to a face that some later placement needs to click. *Permanently fatal if the last sight-line dies.* — handled by the open-sky lemma (§6.2) plus A5.
4. **Cutting yourself off.** You place a block that splits the walkable surface and you're on the wrong side, or the work is. *Expensive (walk/build around), or a symptom of 1.* — handled by the bookkeeping machine (§9) for cost, and by §7 for the fatal case.
5. **Getting stuck somewhere with no clean exit.** Down in a courtyard, on top of a spire, under an overhang. *Expensive, or residue-producing.* — handled by the movement repertoire and escape guarantee (§8).

Notice that 1 and 3 are the only *permanently fatal* ones, and both turn out to be statically detectable from the schematic before building starts. That is the deepest fact about this problem and the reason a no-backtracking planner can exist at all: **in a world where blocks are only ever added, everything that can become impossible can be seen coming from the final shape alone.**

---

## 6. The two load-bearing invariants

### 6.1 The layer invariant

> **No part of the build may rise to level Y+1 above a spot until everything the schematic wants at level Y around that spot — blocks *and* the fixtures attached to them — is finished.**

"Around that spot" is not a fixed radius. The natural unit is the **slice**: a connected same-level chunk of the schematic (these are exactly what the existing Tarjan preprocessing computes). The precise rule: *a slice at level Y+1 may not receive its first block until every level-Y slice whose footprint touches its own (dilated by a couple of cells) is complete.* Two separate towers don't gate each other — their slices don't touch. A wall and the decorative row sticking out of it do gate the next course — they're one connected slice.

**Fixtures belong to the layer of the block they are attached to**, and are placed at the moment their supporting block is placed. A torch occupies a cell, but it is not independent work — it is fused to its wall block. (This rule also avoids a subtle trap: defining "everything beneath" to include fixtures *by the cell they occupy* would deadlock on a fixture that hangs below its support — the support waits for the fixture, the fixture needs the support. Fixtures-by-support-layer makes the definition well-founded. Under A5 hanging fixtures are excluded anyway, but the definition should not depend on that.)

**Why this invariant exists — the stranded-torch story.** Suppose a courtyard wall is ten courses tall with a torch on its inner face at course five, and there were no layer invariant. The wall goes up; at course two the courtyard floor becomes a separate walkable area; nothing objects, because at that moment no unfinished work is *inside* (the torch isn't placeable yet — course five doesn't exist). The wall finishes from the outside. Now the torch comes due, attached to an inner face whose inside was abandoned eight courses ago. The plan is reduced to expensive repair work — and the bookkeeping that was supposed to prevent exactly this never fired, because the torch became *visible* as work only after the abandonment. The general lesson: **checks that fire at decision time cannot protect work that only becomes visible later.** The layer invariant closes the gap structurally: course six of the wall cannot begin until course five *including its torch* is done, so work behind the frontier simply never exists.

**Why slice granularity and not a fixed margin.** Consider a decorative row of blocks sticking three deep out of a wall at course five, with nothing above them:

```
side view                         W = wall (continues many courses up)
                                  B = corbel row, air above and below it
course 6+   W
course 5    W  B1 B2 B3
course 4    W
```

A fixed "two blocks to the side" margin would let the wall rise while B3 is pending — recreating the stranded-torch problem one notch further out. But B1–B3 are connected to the wall at the same level, so they are *part of the course-five slice*, and course six waits for the whole slice. The slice **is** the right closure, automatically, at any depth of chaining.

**What the invariant costs.** Flexibility. You cannot run a wall up ten courses in one pleasant vertical run if course five has a fixture; you do the fixture when you pass it. In exchange, work never becomes available *behind* the frontier — which is what makes everything else in this document provable.

### 6.2 The open-sky lemma

> **While a layer is being worked, everything above it (within its slice's dilated footprint) is open sky — the next layer hasn't started, by the layer invariant. A player standing on the finished layer below has eyes 0.62 blocks above the tops of the course being placed. Therefore every block of the working course can be seen and placed from beside or above it, and filling a layer can never deadlock.**

The geometry: blocks are 1 tall; player eyes are 1.62 above their feet. Standing on the layer below, eyes clear the working course by 0.62. Standing on already-placed blocks of the working course itself, eyes clear it by 1.62. Either way, every side face of every cell in the working course is visible from the adjacent open cell or from above, by a short, steep, unobstructed sight line — the cell being placed into is itself air, and there is nothing overhead.

This is what defeats the most seductive class of objection (see §11.2 for the full version): "placing blocks destroys sight lines, so a legal order can wall off a face before its block is placed." Within a layer, it cannot — the working course is one block tall and your eyes are above it. The trap only closes when the *next* layer roofs it over, and the layer invariant gates the next layer on the completion of this one. Sight-line loss is thereby pushed entirely into one residual class — faces that can only be seen from *underneath* a roof — and that class is exactly A5, rejected statically.

Orientation-sensitive blocks (stairs, pistons, glazed terracotta, where the game aims the block based on where the player stands) were checked against the actual placement-rule code (`BlockStatePlacementOption.directionOk`): within-layer stances satisfying the facing constraints exist in the standard cases, e.g. a sideways-facing piston whose approach floor is already filled is still placeable standing on the fill a couple of blocks back. What remains is covered by stance scaffolding (§8) or rejected (A5).

**One caveat the lemma does not cover:** a stance cell must also have something to stand *on*. The first stair of a roof eave overhangs open air — every legal standing spot for placing it is an air cell with no floor (the classic villager-house roof). The fix is not exotic — a temporary scaffold block to stand on, placed and broken as a planned step — but *detecting* the need is real work and is an open engineering item (§14.1).

### 6.3 What the two invariants buy, together

Going layer by layer (6.1), every layer is completable when its turn comes (6.2), and nothing fatal can hide in the future because the two fatal failure modes — sealing and sight-line loss — are both statically visible (§7 and A5 respectively). This replaces the earlier, vaguer foundation ("deferring work never destroys feasibility") that did not survive adversarial review: it was true only *because of* these two invariants, and stating them outright is both stronger and simpler. Completeness is now an induction a careful reader can actually check:

1. The ground layer is completable (open sky above flat ground).
2. If every layer below is complete, the working layer is completable (open-sky lemma — every block has a stance and a sight line; fixtures fused at support time; stance-over-air patched by scaffold steps).
3. The order in which slices are taken respects sealing (§7), so no completable-in-principle work ever becomes unreachable-in-fact.
4. The player can always move between worksites at bounded cost with no lasting residue (§8).

---

## 7. Ordering: slices, pockets, and the courtyard rule

The layer invariant orders work vertically. This section is about the *horizontal* and *topological* order: when there are several places work could continue, which comes first?

### 7.1 The slice graph

Preprocessing (P1–P2, implemented) turns the schematic into slices and the placement dependencies between them: a directed graph with no cycles, one root at the bottom. The greedy walks this graph. Most ordering freedom is genuine freedom — two towers can be built in either order. The rest of this section is about the freedom that is *not* genuine.

### 7.2 Pockets — the hard constraint

A **pocket** is an air region that, in the finished build, a player cannot enter from outside (walls and roof, no player-sized way in). Once the build progresses far enough to close it, A3 makes it permanent.

```
section view of a "snowglobe":          # = schematic block, . = interior air
        # # # # #
      # . . . . . #
      # . statue . #          the statue must be finished before the
      # . . . . . #           shell's last player-sized opening closes
        # # # # #
```

**Rule: all work inside a pocket is ordered before the placements that close it.** These are *hard* edges added to the slice graph in preprocessing.

Why this can be computed before building starts: blocks are only ever added (A3), so a region sealed at any moment during construction is still sealed in the final shape. Every possible seal is visible in the finished schematic. (Movement scaffolding could in principle create a temporary seal of its own, but it is sparse, short-lived, and the planner controls its whole lifetime; it never roofs anything.)

**The closing itself is never a problem.** We always cap a pocket from on top of its own roof, standing outside, placing at or below our feet — never by bricking up a doorway from inside. So there is no "how do I get out after sealing" issue; the player is never inside at sealing time. The only residual is A5: if the final roof block could only be placed from underneath, that schematic was already rejected.

**The seal test must be pessimistic.** Deciding "can a player still get in there" has to err toward *no*: any passage the analysis is not sure a player fits through counts as impassable, so the ordering edge gets added. Erring the other way is not safe — a missed seal is an unbuildable interior, not a cost. This is not hypothetical; the obvious-but-wrong way to check passability (look at each horizontal level separately, see if the free cells connect) misses real seals:

```
side view of a 1-wide corridor, player travels →     # = block, . = air

level 3    #  #  .  .        ← open only above the raised floor
level 2    .  .  .  .        ← free at this level the whole way across!
level 1    .  .  #  #        ← floor steps up by one
level 0    #  #  #  #
           A  B  C  D
```

Level-by-level, the free space looks connected (level 2 is open from A to D). But a player at B cannot step up onto C: jumping a 1-block step needs head clearance above the *lower* position, and level 3 above B is solid. A room behind this corridor is sealed in reality and invisible to the lazy test. So the passability test inside the seal sweep must be the same physics used everywhere else (`PlayerPhysics`-grade: body height, jump clearance), pessimistic where uncertain.

### 7.3 Courtyards — the soft constraint

A **courtyard** is enclosure without a roof: at some level, a region of floor becomes ringed by walls too tall to jump (anything two or more courses above the floor), while staying open to the sky.

```
plan view of the castle floor      W = future wall footprint
                                   F = fountain, . = courtyard floor
W W W W W W
W . . . . W
W . F F . W        rule: everything inside the ring is scheduled
W . F F . W        before the ring rises above jump height
W . . . . W
W W W W W W
```

**Rule: the castle wall is always built after the sculpture in the courtyard.** Otherwise every visit to the interior pays a climb over the wall, possibly several times. Precisely: at each level, *interior cells before ring cells* — note this is per-level interleaving, not "the whole courtyard subtree before the whole wall subtree." It cannot be subtree-strict, because some interior work (that torch on the wall's inner face) depends on the wall existing; per-level interleaving plus fixtures-at-support-time handles it: place the wall's course-five block, place its torch in the same breath, continue.

These ordering edges are **soft**: violating one is never fatal (§8's movement repertoire can climb anything at a cost), it is just slow and ugly. Soft edges are nonetheless always honored by the planner — "soft" describes the failure mode, not an intention to skip them.

Three facts that make this rule well-behaved, established under adversarial probing:

- **Inside/outside is always well-defined, at every level.** Walled-off regions at a level nest like rings within rings; innermost-to-outermost is always a valid order. Crossing walls, spiral walls, figure-eight shared walls — none of these break it. (Spirals never enclose: the channel stays walkable. Crossing walls partition the area into regions all touching the border: order free.) The analysis runs **per level**, not just at ground: a roof garden with its own walls on a platform ten levels up is a courtyard *at that level*, and is found there.
- **The border is a wall.** A wall flush against the working-area border encloses its far side (A2): the planner has no rights outside the declared area, so "walk around" doesn't exist there.
- **Both kinds of enclosure come from one sweep.** The preprocessing pass goes level by level over the finished schematic's player-passable free space, tracking regions; a region losing its sideways connection to the outside is a courtyard event (soft edge); a region losing its upward continuation is a capping event (hard edge). One pass, near-linear, both edge types.

---

## 8. Movement, scaffolding, and the escape guarantee

The plan moves the player between worksites without flying, without breaking the build, and — this matters for the final result — without littering the build with leftover scaffold blocks.

### 8.1 Scaffolding taxonomy

| Kind | When decided | Lifetime | Example |
|---|---|---|---|
| **Structural** | preprocessing (P3) | permanent; becomes part of the schematic | column under a floating island |
| **Movement** | plan construction (P5/P6) | placed and broken by plan steps | bridges, staircases, landing pads |
| **Stance** | plan construction / micro | placed, used for one placement, broken | block to stand on for a roof eave; cycle-breaking between mutually-facing blocks |

### 8.2 What can be cleaned up, exactly

The full repertoire of cleanable movement, each with its consumption trick:

- **Bridges (horizontal):** walk forward, break the block behind you — it is always within reach. Consumed in the direction of travel.
- **Descents (falling):** free. Stage tall falls in hops (or land in water placed-and-scooped by the executor) so that no single fall is lethal; fall *height limits* are the plan's job, the water trick is the executor's.
- **Staircases, descending:** walk down consuming behind you, or dig down through your own column, falling one block per break.
- **Staircases, ascending:** **also cleanable** — break the step you just left; it is below and behind you, within reach. An ascending staircase consumes itself as it rises, leaving only the last step or two, removable from the destination. (This was a correction from review: the first draft claimed ascents were never cleanable, which is wrong and matters — it is what makes pits, recessed ledges, and walls all escapable with zero residue.)
- **The one non-cleanable move:** riding up a 1×1 pillar placed directly underneath yourself. The blocks end up under your feet, unreachable. The planner simply never needs this move — a staircase fits anywhere a pillar fits, given one extra cell of room.

A scaffold block shared by several future trips is broken after its **last** use — computable because the plan is one linear sequence.

### 8.3 The escape guarantee

> **From on top of anything — arbitrarily complicated overhangs, caps, and spires — the player can return to any worksite that is still open to the outside, at a cost bounded by the size of the structure, leaving zero scaffold residue.**

Procedure: walk or bridge to the structure's edge (consuming the bridge behind you, taking the last block with you by digging down through it); descend by staged falls or a consumed staircase; cross at ground level through the margin (A2); if the worksite is elevated or tucked under an overhang where no fall can land, ascend to it by a consumed staircase. Each piece is from §8.2; each is residue-free.

Two facts make the *pre-placed landing pad* version of this work, which is the cheap common case:

- **Openness (H1):** while a region of the build still has pending work, the levels at and below that work remain reachable from outside — because anything that would close them off is, by §7's ordering, scheduled after that work completes.
- **Pads can be placed in the past (the "time travel" trick).** The plan is a list under construction, not something being executed. If, at step 4000, the planner wants a landing pad that should have been placed back when the player was last down at the baseline (step 700), it inserts the placement at step 700. Validity is checkable: the pad's cell must just stay untouched between insertion and use, which it does — it sits in the margin or in territory scheduled later, while the player is up on the branch the whole time. Time travel is strictly an optimization (it converts a long climb-down into a short fall); the escape guarantee never depends on it.

### 8.4 The walkable-surface model

The walkable surface used by all of this bookkeeping is deliberately conservative: a connection between two standing spots exists only if the player can make the move **and undo it** (implemented: `PlayerPhysics.bidirectionalPlayerTravel` — a drop counts only if it is small enough to jump back up). "Connected" therefore means *mutually* reachable, which is the right meaning for a safety predicate. One-way moves (big falls) are real and useful, but they live in the escape procedure above, not in the connectivity model — an asymmetric "connected" that secretly means "can get in but maybe not out" is how a planner strands its player.

---

## 9. The bookkeeping machine: what the connectivity structure is for

The planner maintains the walkable surface in a **dynamic connectivity structure** (`NavigableSurface` over the vendored `ConnGraph`; updates and queries cost on the order of log² of the surface size — a few dozen steps even at millions of blocks). Each walkable area carries an attached running summary — at minimum, the lowest level at which that area still has pending work nearby (maintained by `CountingSurface`-style attachments).

Honesty about its role, sharpened by review (§11.9): **completeness does not rest on this structure.** Completeness rests on the static layer — the two invariants of §6 and the ordering edges of §7, all computed before the first block is placed. What the structure does is keep the *plan itself* true and cheap:

1. **It keeps the superposition honest.** Every "the player is in this area" claim in the plan must be a fact. When a placement splits the surface, the structure detects it *as part of its own update* and the plan records the side. Without this, the plan would contain claims nobody verified, and the executor would discover the lies mid-build — which is the one failure mode this whole project exists to eliminate.
2. **It is the cost oracle.** "If I place this now, the area over there is cut off — does it still have work?" Answered in logarithmic time from the attached summaries, for every candidate considered, so the greedy avoids abandonments that would later cost a tower-climb to repair. Wrong answers here cost blocks, not the build — but cheap right answers are what let the greedy stay simple.
3. **It announces decision points.** "Your working areas just became two separate areas" is not something the planner has to go looking for — the structure *emits* it, with each side's summary attached, at the exact update that caused it. Detecting this by re-scanning would cost time proportional to the build per check.

**Why not just flood-fill / BFS when needed?** Because the expensive queries are exactly the ones that matter. A connectivity check by walking outward from both ends is fast when the answer is "still connected" — i.e., when nothing interesting is happening — and costs time proportional to a whole region when the surface actually splits or when you need a *count* of remaining work (counting has no early exit; you must visit everything you count). A mountain never pays that cost; a castle with courtyards and towers pays it at every interesting moment. Per-action costs proportional to build size, on builds whose size grows with their interestingness, is the n² death this project keeps refusing.

Bookkeeping details that review forced into the open:

- **Work summaries point at the buildable frontier**, not at all future work: each surface spot's attachment reflects currently-placeable blocks within reach. Work higher up is represented by the work below it that must come first — and the layer invariant guarantees that chain of "must come first" never skips past the frontier (no late orphans; that was the §6.1 torch story).
- **Deferred candidates are re-armed by events, not polling.** When the greedy defers a placement ("would cut off pending work"), the deferral is parked against the thing that blocked it, and reconsidered when that side's summary changes — an event the structure already emits. Nothing re-scans.
- **Speculative checks are do/undo updates** on the structure. Per-operation costs are amortized (fast on average, occasionally slower); the constants here are an acknowledged engineering risk (§14.3), not a correctness risk.

---

## 10. The pipeline

```
schematic
   ▼
[P1] Placement dependencies            (implemented)
       PlaceOrderDependencyGraph: per block, which faces it can be placed against.
       DependencyGraphAnalyzer: everything placeable; A5 screening.
   ▼
[P2] Slicing                           (implemented)
       TarjansAlgorithm + DependencyGraphScaffoldingOverlay:
       connected same-level chunks, dependency edges, no cycles.
   ▼
[P3] Structural scaffolding            (implemented; faster variant in progress)
       Scaffolder/DijkstraScaffolder: permanent supports so everything is
       reachable bottom-up from one root. Output merged into "the schematic."
   ▼
[P4] Enclosure sweep                   (designed — §7)
       One bottom-up pass over the finished shape's player-passable free space,
       physics-grade and pessimistic. Emits hard edges (pockets: interior
       before cap) and soft edges (courtyards: inside before ring).
   ▼
[P5] Greedy plan construction          (designed — §3, §6, §9)
       Walks the slice graph under the layer invariant and the ordering edges.
       Player in superposition; every candidate checked against the surface
       bookkeeping; fixtures fused to supports; stance scaffolds scheduled.
       Output: linear plan of placements, area-moves, scaffold place/break steps.
   ▼
[P6] Plan post-processing              (designed — §8)
       Time-travel pad insertion, last-use cleanup scheduling, fall staging;
       eventually inventory chunking (§14.4).
   ▼
[P7] Validation                        (build FIRST — §13)
       Independent dumb replay of the plan against full PlayerPhysics.
   ▼
[P8] Execution                         (future)
       Micro-executor: stances, looks, clicks, water-bucket landings; bounded
       local search, no global responsibility.
```

---

## 11. Objections and answers

This design was submitted to adversarial review twice — once cold, once after the rebuttals below were formulated. These are the strongest objections that emerged, in roughly the order they were raised, with their resolutions. Three of them (11.3, 11.7, 11.8) forced real changes, recorded in the decision log (§15).

### 11.1 "Greedy without search must paint itself into corners. You've just hidden the search."

The classes of corner are enumerable (§5), and each is killed by a named mechanism: sealing by static ordering, stranding by the layer invariant, sight-line loss by the open-sky lemma plus A5, cut-offs and bad walks by the cost bookkeeping and the escape guarantee. The completeness induction is four steps a reader can check (§6.3). What's *actually* hidden in the design is not search but conservatism: the planner refuses some orders a clever human would find acceptable, and pays in scaffolding and walking instead of in thinking.

### 11.2 "Placement is anti-monotone: every block you place can destroy sight lines and stances for blocks not yet placed. Your 'blocks are only added, so nothing becomes impossible invisibly' story is backwards."

This was the strongest single objection raised against the first draft, with a concrete killer: a lever mounted at the back of a bent one-cell-wide cavity. Place the cavity's bend walls first — a perfectly legal order — and no eye position can ever see the lever's mounting face again.

The resolution is the layer invariant plus the open-sky lemma, and it is worth seeing exactly how the counterexample dies. During the layer that contains the lever, the "cavity" is not a cavity — it is a roofless trench:

```
plan view of the working layer, mid-construction      # = placed, L = lever cell
# # # #
# . . #        ← the "bend"
# # . #
    # L #      ← dead-end cell; lever mounts on its far wall
    # # #
```

Stand *in* the dead-end cell (the floor below is complete; the sky above is open). Your eyes are above the one-block-high walls of the trench. The mounting face is half a block away, in your own cell's airspace. The bend is irrelevant — sight lines dip over it. The cavity only becomes a sealed tube when the *next* layer roofs it, and the next layer is gated (layer invariant) on this one being finished, lever included.

The reviewer, on re-examination, conceded the general claim and narrowed the surviving failure to faces visible only from *underneath* a roof — which is A5, rejected statically (see 11.3). Their revised statement, which we endorse: *under the layer invariant, the events that can destroy feasibility are pocket seals and underside-mounted work; both are statically computable from the final schematic.*

### 11.3 "A lever on the ceiling of a finished room. Open sky does nothing for a face that points down into a pocket — the eye must be below the face, i.e., inside, and your scheduling never puts the player inside."

Correct, and conceded without repair: this is the same failure as the downward-facing piston, and we admit it as a general failure of the strategy (A5). The honest framing: **this strategy cannot build anything that must be worked from below**, whether the reason is block orientation (downward piston) or mounting face (ceiling lever, hanging lantern). It is one class, it is detected in preprocessing from the dependency data, and the schematic is rejected or the blocks skipped with a warning. What relaxing it would take is sketched in §12 — and notably for a one-cell-wide dead-end shaft with a ceiling fixture, *no* strategy without block-breaking can succeed, so part of this class is impossible outright, not just impossible for us.

### 11.4 "Your enclosure analysis only sees roofed pockets. An unroofed courtyard generates no constraint at all, so a legal schedule builds the castle wall before the courtyard sculpture — and your own document calls that the canonical mistake."

True of the first draft, which had slimmed the enclosure sweep down to capping events only. The courtyard rule (§7.3) is now an explicit output of the sweep: soft edges, per level, inside before ring. Two further sharpenings from this exchange survived into the design: the analysis must run at *every* level (a roof garden ten floors up is a courtyard at its own level), and "interior before wall" must be per-level interleaving rather than subtree-strict, since inner-face fixtures depend on the wall itself.

It is also true — and fine — that even a *violated* courtyard ordering is recoverable: with cleanable ascending staircases (§8.2), climbing into and out of a finished courtyard costs blocks and time, not the build. Soft edge, honored for cost reasons, with a bounded worst case behind it.

### 11.5 "A torch at course five of the wall becomes work attached to a region you abandoned at course two. Your aggregate checks fire at cut time and the torch wasn't work yet; your 'chains of dependencies keep work visible' induction is false — chains cross the cut."

This was a genuine hole in the first draft and is the *reason the layer invariant exists* (§6.1 tells this story at length). With the invariant plus fixtures-fused-to-supports, the scenario cannot be scheduled at all: course six of the wall cannot begin while the course-five torch pends, and the torch is placed in the same breath as its wall block. The reviewer conceded the repair, contributing two corrections we adopted: fixtures belong to their *support's* layer (avoids a definitional deadlock with under-hung fixtures), and the gate must be slice-granular rather than fixed-radius (the corbel example, §6.1).

### 11.6 "Per-level connected-region analysis over-connects: it misses seals that real player physics enforces. 'Conservative is safe' is claimed in the direction that is *unsafe* for you."

Conceded in full; the stepped-corridor example and the rule it forces (the seal test must use real movement physics, pessimistically) are now §7.2. This finding is what pinned down the exact sense in which the sweep must be conservative: over-detecting seals costs ordering flexibility; under-detecting them costs buildability. The two directions are not symmetric and the first draft had them backwards.

### 11.7 "Your cleanability claim ('ascents always leave residue') is false — and false in your favor. Break the step you just left: ascending staircases self-consume."

Conceded happily; §8.2 is rewritten around it. This correction strengthens the escape guarantee from "descents are clean" to "everything is clean except riding a 1×1 pillar, which is never necessary," and it is what demotes every form of unroofed enclosure to a soft constraint. It also rescued a case the first draft's escape procedure outright failed: a worksite recessed under an overhang, which no fall can reach — now reachable by consumed staircase from below.

### 11.8 "If every non-sealing cut is recoverable by a staircase, then your 'stranding invariant' forbids nothing that the seal edges don't already forbid. You've built an elaborate exact data structure to enforce a constraint that no longer carries the build's correctness — your §6 calls it 'exact or the disease returns,' which is now rhetoric."

The sharpest structural observation either review produced, and we accept it: the connectivity structure is **not** the completeness mechanism — the static layer is. §9 now states its real three jobs (keep the superposition claims true; price abandonments before making them; announce splits with summaries attached). All three remain per-candidate, high-frequency queries with no cheap substitute (counting has no early exit; split-detection by scanning is linear per check), so the structure stays — with an honest job description. The practical difference between a "cost oracle" and a "correctness oracle" here is small in code and large in proofs: failures of the former cost blocks, and the proofs in §6–§7 never cite it.

### 11.9 "Your complexity claims hide constants: do/undo speculation has no per-operation bound, attachment updates fan out over reach-sized neighborhoods, and you never say when a deferred candidate gets re-examined."

Owned, with one design answer and one risk acknowledgment. The design answer: deferred candidates are parked against the blocking area and re-armed by that area's summary-change events (which the structure emits anyway); nothing polls, nothing re-scans. The risk acknowledgment: per-placement constants (a placement touches a few dozen surface edges; an attachment update touches a reach-sized neighborhood) are real and measured in the hundreds-to-thousands of elementary operations, not tens. That is an engineering margin question — §14.3 — not an asymptotic one; the per-action cost is still independent of build size, which is the property that matters at two million blocks.

### 11.10 "The built result is not the schematic: structural scaffolding stays. You define the deviation away by calling it 'part of the schematic.'"

Fair. The honest statement: with no block-breaking (A3), a floating island ships with its support column; the planner's output is *schematic plus declared permanent supports*, and the user is told exactly what was added and where. Most support blocks are only needed at placement time (most blocks don't fall when their neighbor is removed), so a post-build removal pass — walking the supports in reverse with the same movement machinery — is mechanically plausible *future* work; it is out of scope for v1 and noted in the decision log as a choice, not a necessity.

### 11.11 "Your validator can't independently check the plan: 'the player is in this area' steps require synthesizing a stance to verify a placement, which is the same unsolved problem the planner has."

The validator may be slow: it can brute-force every standing cell in the claimed area against every aim point on the target face, with the real raytracer. Offline, per placement, over a bounded area, that is entirely affordable — and *because* it is exhaustive, a validator failure is unambiguous: the plan is wrong, not the checker. Independence is restored precisely by refusing to make the validator clever.

### 11.12 Withdrawn objections, recorded so they stay withdrawn

- *"Inside/outside might not be well-orderable at a junction"* — it is; walled regions at a level nest like rings, which always admit an inside-first order; probed with crossing walls, spirals, shared-wall figure-eights (§7.3).
- *"Within-layer fills can deadlock on facing-constrained blocks"* — checked against the placement-rule code; stances exist or stance scaffolding covers it (§6.2).
- *"Escape can't recover from pits/spires"* — it can, with consumed staircases (§8.3), at bounded cost and zero residue.

---

## 12. What this strategy cannot build (and what it would take)

Stated plainly, because pretending otherwise is how the old builder got its reputation:

- **Anything worked from below** (A5): underside mounts (hanging lanterns, chains, bells, ceiling levers/torches/buttons) and player-below orientations (downward pistons, downward dispensers). Detected in P1; reject or skip-with-warning.
- **Anything inside a pocket too small to enter** that cannot be finished through its closing hole from above — degenerate cases of A5's logic.
- **Lava, water features, and anything whose placement has side effects** — out of scope for the macro planner; the micro/execution layer may grow support case by case.

What relaxing A5 would take, for the record (we are not doing this now): a "finish from inside" maneuver — enter a pocket through a hole left in its roof, place the under-mounted work from inside, exit by consumed staircase (needs a 2×2 floor to turn on), seal the hole from on top. It is a planned, bounded maneuver, not a search — but it adds a player-inside-a-pocket regime that every invariant in §6–§8 currently assumes away, so the price is re-proving those sections, not just writing code. A one-cell-wide dead-end shaft with a ceiling fixture remains impossible even then; that part of A5 is not ours to relax — no placement-only strategy can do it.

---

## 13. Validation strategy

**Build the validator before the planner.** A dumb, slow, exhaustive replayer (P7): walk the plan step by step against full `PlayerPhysics`; check every movement is traversable, every placement has a brute-forced stance and raytrace, every scaffold break is reachable, every invariant of §6–§8 holds at every step; at the end, check the world equals schematic-plus-declared-supports exactly, with zero movement-scaffold residue. Every design mistake in P4–P6 then becomes a failing test instead of a stuck bot.

Property-fuzz targets (the style of `NavigableSurfaceTest.fillSurfaceInOrderMaintainingConnection` is the template):

- Layer invariant: no placement above an incomplete touching slice, ever.
- No late orphans: at every step, all pending work is at or above the working frontier of its region.
- Openness: every region with pending work has an outside route at validation of every step (H1).
- Seal ordering: randomized pocket-bearing schematics; interiors complete before caps close.
- Cleanup: terminal world exact; residue zero.
- The connectivity bookkeeping agrees with brute-force recomputation on randomized small worlds (the structure itself is already heavily fuzzed: `ConnGraphFuzzTest`, `RedBlackNodeFuzzTest`).

---

## 14. Open problems

What remains genuinely unsolved, ranked by how much thinking (vs. typing) is left. The list is shorter than it was; review moved several former members into §6–§7 as solved.

1. **Stance-over-air detection.** The open-sky lemma guarantees a *sight line*, not a *floor*. Placements whose every legal standing cell is over air (roof eaves, overhang undersides-adjacent work) need a stance-scaffold step scheduled; detecting them needs placement-rule geometry (`BlockStatePlacementOption`, `PlayerReachSphere`) evaluated against "what's standable at that moment." Design the detector's contract precisely: it may over-trigger (wasted scaffold block) but must never under-trigger.
2. **Side-aware cost summaries.** When a split is coming, "which side should the player be on" wants the work summaries to know not just *where* work is but *from which side it is placeable* (a north-facing stair is work for the north side). Pure cost — wrong answers mean climbs, not failures — but it is the difference between elegant and embarrassing plans. Candidate mechanism: a second connectivity instance over the intended-but-unplaced blocks themselves (the "ghost graph"), tracking which frontier each pending cluster is anchored to. Unvalidated.
3. **Constants engineering.** Per-placement surface updates (~dozens of edge operations), attachment fan-out (reach-sized neighborhoods), do/undo speculation costs, event-driven re-arming. Nothing here threatens the asymptotics; all of it threatens the difference between "plans a 2M-block build in seconds" and "in hours." Measure early, against the P7 validator's step counts.
4. **Inventory and recovery.** 36 slots vs. large palettes; restock trips as plan steps (P6 chunking); shulkers/ender chests; resuming after deviation (creeper knock-off) by diffing the world against the plan and re-entering the greedy at the recomputed frontier. The blocks-only-added property makes resume-by-diff plausible; none of it is designed.
5. **The heuristic suite.** Slice tiebreaks, pad siting, serpentine fill orders, time-travel profitability, walk-distance shaping. Infinite polish, zero correctness load — by construction, and that's the whole point.

---

## 15. Decision log

Alternatives rejected, with reasons — so the temptations don't recur. Entries marked ⊕ were added or reversed by adversarial review.

- **Best-first search over (player position × world fingerprint).** Exponential; cost functions unwritable because the abstraction was wrong. Survives only as the micro-executor's bounded local stance search.
- **Flood-fill/BFS instead of maintained connectivity.** The load-bearing queries (work counts on a side; split announcements) have no early exit and cost a region-walk per check; cost lands exactly on interesting builds at interesting moments. See §9.
- **Permanent movement scaffolding.** Replaced by ephemeral + the consumption repertoire (§8.2); permanence survives only for structural supports (and see §11.10 for the honesty about those).
- **Runtime enclosure veto ("you can't place that, it would seal the interior").** Wrong altitude: a block-time check whose only remedy is slice-level replanning. Seal constraints are static edges from P4. A debug assertion may remain; a control mechanism may not.
- **Single-snapshot 2D enclosure analysis at branch time.** Misses roof-seals (they happen levels later) and overhang pockets (no footprint at the baseline). Replaced by the full bottom-up sweep (§7).
- **Modeling one-way drops as walkable-surface connections.** An asymmetric "connected" strands players; one-way moves belong to the escape procedure, not the connectivity model (§8.4).
- ⊕ **The "exchange argument" as the completeness foundation** ("deferring work never destroys feasibility except at seals"). False as stated — sight-line and stance destruction are real (§11.2, §11.3). Replaced by the layer invariant + open-sky lemma (§6), from which the true version is *derived*.
- ⊕ **"Ascents always leave residue."** False; ascending staircases self-consume (§11.7). The corrected rule: only 1×1 self-pillaring is dirty, and it is never needed.
- ⊕ **Fixed metric margin (1–2 blocks) for the layer invariant's "beneath."** Defeated by chained protrusions (corbels); the slice is the correct closure (§6.1).
- ⊕ **Fixtures gated by the cell they occupy.** Deadlocks against under-hung fixtures; fixtures belong to their support's layer (§6.1).
- ⊕ **"The stranding check is the correctness lynchpin."** Demoted: completeness is static; the connectivity machinery keeps the plan true and cheap (§9, §11.8).
- ⊕ **Level-by-level free-cell connectivity as the seal test.** Under-detects seals (stepped corridor, §7.2); the test must be physics-grade and pessimistic.
- ⊕ **Ceiling-mounted and player-below work.** Admitted as a general failure of the strategy (A5, §11.3, §12) — the same failure as the downward piston, not a patchable edge case.

---

## 16. Glossary

Plain-language definitions; bold marks the term as used in this document.

- **Attachment / fixture** — a block with no collision box that mounts on another block: torches, levers, buttons. Fused to its supporting block: placed the moment the support is placed, belongs to the support's layer.
- **Baseline** — the finished floor the player stands on when deciding which branch of the build to do next.
- **Blip** — 1/16 of a block; the fixed-point unit for player height and costs (`Blip.java`).
- **Cap / capping event** — the placements that close a pocket's roof; the moment an air region loses its last player-sized way in.
- **Consumed staircase** — a temporary staircase that is broken step-by-step by the player walking it (in either direction), leaving nothing behind.
- **Courtyard** — a floor region ringed by walls too tall to jump but open to the sky. Soft ordering: inside before ring, per level (§7.3).
- **Dilated footprint** — a slice's plan-view outline, fattened by a couple of cells; used to decide which lower slices gate it.
- **Frontier** — the set of blocks that are placeable right now (their support exists, their layer is the working layer).
- **Hard / soft edge** — an ordering constraint whose violation is fatal (hard: pocket seals) vs. merely expensive (soft: courtyards).
- **Landing pad** — a temporary scaffold block (or two) placed at the bottom of a planned fall, broken after stepping off.
- **Layer invariant** — §6.1: nothing rises above a slice until that slice, fixtures included, is complete.
- **Micro-executor** — the execution-time component that turns "place these blocks from somewhere in this area" into stances, aims, and clicks; allowed a tiny bounded search; carries no responsibility for plan completeness.
- **Open-sky lemma** — §6.2: while a layer is being worked, nothing exists above it, so every block in it can be seen and placed from beside or above.
- **Plan validity** — the property that every claim in the plan ("player is in this area," "this face is visible from there") is true when its step is reached. Guarded by the bookkeeping machine (§9).
- **Pocket** — an air region of the finished build that a player cannot enter from outside. Hard ordering: interior before cap (§7.2).
- **Slice** — a connected chunk of same-level schematic blocks; the unit of scheduling and of the layer invariant. Computed by the Tarjan preprocessing (P2).
- **Stance** — a standing position plus eye position from which a particular placement can be made (reach, sight line, facing all satisfied).
- **Stranding** — leaving pending work in a place the player can no longer cheaply (or at all) get to. The layer invariant prevents the fatal version; the cost oracle prevents the embarrassing version.
- **Structural scaffolding** — permanent support blocks added in preprocessing (P3) so every part of the schematic is reachable bottom-up; becomes part of the schematic.
- **Superposition** — tracking the player as "somewhere in this connected walkable area" instead of exact coordinates (§3).
- **Time travel** — inserting a step (usually a landing-pad placement) at an earlier point in the not-yet-executed plan. An optimization, never a correctness mechanism (§8.3).
- **Working layer / working course** — the layer currently receiving blocks; everything above it (locally) is open sky by the layer invariant.
