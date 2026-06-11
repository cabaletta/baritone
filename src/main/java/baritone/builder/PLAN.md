# Baritone Builder 2 — The Plan

This document supersedes the planning sections of `README.md`. The original README remains accurate on motivation (why the old `BuilderProcess` is unfixable), on the Minecraft-isolation strategy (`mc/` subpackage, `int` block states, and the cached-per-state block data it describes — see that file if you need those details; this document does not depend on them), and on fixed-point arithmetic (`Blip`, 1/16 of a block).

What the original README did not have was a credible answer to the central question: **how is a complete building plan generated without falling into an exponential search space?** This document is that answer. It has been through adversarial review four times — twice against earlier drafts, twice against this one — and the strongest objections raised, with what became of them, are recorded in §11, because the answers are as load-bearing as the design itself.

A glossary is at the end (§16). Terms defined there are used freely throughout.

---

## 1. Why the old builder cannot be fixed

The old builder has no plan. Its strategy is "do whatever places I can from wherever I happen to be, and pathfind somewhere else when stuck." Every one of its failure modes traces back to that: it places a block, then breaks the same block, then places it again, forever — patched by a counter that forbids breaking for five ticks after a place. It boxes itself in — patched by only placing at or below foot level. It walks to the far side of the schematic, breaking a schematic block on the way because that's the only route, then walks all the way back to re-place that block, then repeats, in a loop whose period is half a minute and which no local patch can see.

The diagnosis, precisely: **in the old builder, heuristics carry correctness.** Every patch is load-bearing, so every patch is a potential deadlock, and the patches interact. There is no fixing this incrementally, because there is no underlying guarantee to repair back *to*.

## 2. Why the first rewrite attempt also failed

The first Builder 2 design said: fine, let's plan properly. A plan node was a player position plus a hash identifying every block modified so far, and the planner was a best-first search over those nodes. This is *correct* — and hopeless. The number of distinct "sets of blocks modified so far" is two to the power of the schematic size. The best-first searcher in this package (confusingly named `GreedySolver` — it is *not* the greedy procedure this document proposes) stalled in development with every cost function still stubbed out, and it stalled for an honest reason: the cost functions were unwritable, because the abstraction was wrong. You cannot tune your way out of an exponential state space.

The realization that unlocked the current design: **almost all of those two-to-the-n world states are interchangeable.** It does not matter exactly which blocks exist when you decide what to do next. What matters is much coarser: which *areas* can the player walk around in, and which work remains where. If the plan can be built so that no decision ever needs finer information than that, the state space collapses to something a greedy procedure can walk through directly — no search, no backtracking.

## 3. The big idea

> **A greedy procedure builds the plan front to back, one placement at a time, and never revises a decision. It is kept safe not by looking ahead, but by a small set of invariants that are cheap to check and provably sufficient. Heuristics affect only cost — how much scaffolding gets used and how far the player walks — never whether the build completes.**

Three consequences of this inversion:

- **A bad greedy choice never costs a re-plan and never costs un-placing prior work. At most it costs extra blocks and inconvenient walking.** Backtracking is converted into scaffolding. Blocks are cheap; search is exponential.
- Heuristics can be wrong, lazy, or entirely absent, and the build still finishes. They are quality knobs on a machine that is correct by construction. This is the exact opposite of the old builder.
- The planner's total work is **n × (a few hundred elementary steps)** for an n-block plan — n counting schematic blocks *plus scaffold placements*, a well-defined total because no coordinate ever receives a second scaffold placement (§8.2's one-shot rule), so the plan's own movement infrastructure is inside the budget, not smuggled out of it (well-defined is not *bounded*: that scaffold count stays proportional to schematic size is a conjecture — argued in §8.2, held open in §14.2; the per-step cost is what's unconditional). In notation, O(n log²n); the log² factor comes from the connectivity bookkeeping (§9) and works out to a few hundred at millions of blocks. The essential property is that the per-decision cost grows only logarithmically with build size. This target is not negotiable: the block count of a build grows with its *interestingness* (roughly the square to the cube of its linear size), and any check that costs linear time per placement costs **O(n²) total** over n placements — which dies on precisely the schematics people care about. A 128×128×128 build is two million blocks.

The plan that comes out is a flat list of steps: place this block; be in this area; place and later break this scaffold block; descend here. Executing it is a separate, much smaller problem (§10, P8).

### The player in superposition

A plan step does not say "the player stands at (x, y, z)." It says "the player is somewhere in *this connected walkable area*." We call this tracking the player **in superposition**. Exact standing spots, view angles, and clicks are resolved at execution time by the micro-executor, where a tiny bounded search over a handful of nearby cells is harmless — it can't blow up, and it carries no responsibility for the plan's success.

When a placement splits the walkable area in two, the superposition collapses: the plan records which side the player is on. The recorded claim must be *true* — keeping it true is the job of the bookkeeping machinery in §9.

---

## 4. Axioms

Decisions we have committed to. Each is load-bearing; changing one means re-deriving §6 and §7.

- **A1 — Bottom-up.** Construction proceeds in horizontal layers, bottom to top. The placement dependency graph never points downward. The player walks on top of the build as it is being made. (Rationale: the player is subject to gravity; the top of a partially complete bottom-up build is exactly the surface a walking agent can use.)
- **A2 — Clear area, with margin.** The build area starts empty, like a superflat world. The declared working area is the planner's whole universe, and beyond its border is off-limits — for enclosure purposes the border behaves like a wall, never like an escape route. The working area **must include a lateral margin of open ground around the schematic's footprint** (a few blocks is enough). The margin is where landing pads, fall lanes, and walk-around routes live.
- **A3 — No breaking, except our own movement scaffolding, as a planned step.** We never break pre-existing terrain, never un-place schematic blocks, never un-place structural scaffolding. Ephemeral *movement* scaffolding (§8) is placed and broken by explicit steps in the plan. This does not re-open the old builder's place/break thrashing: that disease was never breaking as such — it was breaking decided *reactively, over and over*, by code with no memory. Here the planner decides once, in a linear plan, and the decision is final.
- **A4 — Scaffolding may pass through want-air cells, but only ephemerally.** A cell the schematic wants empty may temporarily hold a movement-scaffold block, because that block is later broken. Structural scaffolding (permanent, e.g. the column under a floating island) is added in preprocessing and from then on is treated as part of the schematic itself.
- **A5 — The admitted-impossible class.** Anything that must be mounted on the **underside** of its supporting block, and anything that requires the **player to be below** the placement, cannot be built by this strategy, and we admit this as a general failure of the strategy rather than patching around it. Concretely: hanging lanterns, chains, bells, anything placed against a ceiling (levers, torches, buttons on the underside of a block), and downward-facing pistons or dispensers (the game orients them toward the placer, who would have to be standing several levels below — but bottom-up construction means the player is never below). Detected in preprocessing; the schematic is rejected, or the blocks are skipped with a warning. §12 discusses what relaxing this would take and why we are not doing it now.
- **A6 — No floating point on any hot path.** Costs and player Y are fixed-point integers (`Blip`, denominator 16). Unchanged from the original design.

---

## 5. The shape of the problem: what can actually go wrong

Before stating the invariants, it is worth listing, exhaustively, the ways a naive bottom-up builder can ruin a build. Everything in this design exists to kill one of these.

1. **Sealing.** You enclose a space while work inside it is unfinished — walls and roof, or walls alone around an interior too tight to climb out of ("enclosed" is judged by §8.4's bidirectional standard, so an open-sky shaft you can only fall into counts). A3 means you can never get back in — or never cleanly back out. *Permanently fatal.* — handled by ordering (§7).
2. **Stranding work behind you.** You move upward past a spot whose work isn't done (a torch halfway up a wall), and by the time that work comes due, the places you could do it from are long abandoned. *Expensive at best; fatal only when it decays into 1 or 3.* — handled by the layer invariant (§6.1).
3. **Killing a stance.** You place blocks that block the line of sight to a face some later placement needs to click — or that take away the *standing room* (head clearance) every legal placing position for it would need. *Permanently fatal if the last stance dies.* — handled by the layer invariant plus the open-sky lemma (§6), with the player-must-be-below remainder rejected statically (A5).
4. **Cutting yourself off.** You place a block that splits the walkable surface and you're on the wrong side, or the work is. *Expensive (walk/build around), or a symptom of 1.* — handled by the bookkeeping machine (§9) for cost, and by §7 for the fatal case.
5. **Getting stuck somewhere with no clean exit.** Down in a courtyard, on top of a spire, under an overhang. *Expensive, or residue-producing.* — handled by the movement repertoire and escape guarantee (§8).

Notice that 1 and 3 are the only *permanently fatal* ones, and both turn out to be preventable using only the schematic's final shape — 1 by ordering edges computed in preprocessing, 3 by an ordering invariant enforced during planning. That is the deepest fact about this problem and the reason a no-backtracking planner can exist at all: **in a world where blocks are only ever added, everything that can become impossible can be seen coming.**

---

## 6. The two load-bearing invariants

### 6.1 The layer invariant

> **Nothing is ever built close above unfinished work. Precisely: a slice may not receive its first block until every slice one or two levels beneath its dilated footprint — blocks and fixtures alike — is complete. Two levels, because that is the player's headroom: content three or more levels up leaves the player fully able to work beneath it.**

Some definitions doing quiet work there. A **slice** is a connected chunk of same-level schematic blocks — the unit of scheduling. (Preprocessing computes placement-dependency components with Tarjan's algorithm, P2; those components can be *finer* than spatial connectivity — a chain of blocks each placeable only one way splits into many components — so the scheduling slice is the spatially connected union of the components that touch at a level.) The **dilated footprint** is the slice's plan-view outline fattened by two cells — the declared lateral radius of the local form below — so that a course overhanging its support slightly is still gated by it. Two separate towers don't gate each other — their footprints are disjoint. A wall and the decorative row sticking out of it do gate the next course — they're one connected slice.

**Why the gate must reach two levels down — and why exactly two.** An earlier draft gated each slice only on the slices *one level below* it. Adversarial review produced this, which we keep as the canonical warning:

```
side view                 T = tower, C = canopy slice growing out of it
                          P = platform top course (pending), ★ = upward-facing piston
level Y+2   T  C  C  C  C
level Y+1   T  .  .  .  .     ← a single block of schematic air
level Y     T  P  P  ★  P
```

Under one-level gating, the canopy at Y+2 waits only for level Y+1 — which is air, nothing to wait for — so "tower, then canopy, then platform top" is a legal order. And then the piston is dead forever: the game points a piston at its placer, and it only points *up* when the placer's eyes are more than two blocks above the bottom of its cell — a full block above its top (`BlockStatePlacementOption.directionOk`, mirroring vanilla). Under the canopy there are only two blocks of headroom, so eyes max out 0.38 of a block too low — *no stance exists anywhere in the finished shape*, no scaffold can help (standing one block higher would put the player's head inside the canopy), and A3 forbids breaking the canopy back out. One-block gaps under overhangs are bread-and-butter Minecraft (pistons under floors), not exotica. Two-level gating closes this: the canopy at Y+2 gates on level Y, platform top and piston included.

Why stop at two? Because two clear levels above the working course is exactly the player's headroom, and a ceiling *three* levels up leaves every within-layer stance intact — check the numbers. Working level Y, ceiling bottom at Y+3: standing **on** the working course puts the head at 2.8 above the lower floor (fits under 3.0) and the eyes at 2.62 (clears the 2.0 that even an upward-facing piston demands); hopping up onto the course needs 3.0 of head-room over the lower floor (passes, exactly — the same jump arithmetic as the stepped corridor in §7.2). So the general principle, which is the real content of the invariant: **two slices at different levels are independent exactly when the player fits between them.** Gating *deeper* than that — making every span wait for everything in its shadow, all the way down — was the first repair we tried, and it is overkill: it forbids finishing a high walkway before the plaza thirty levels beneath it, an order that is perfectly safe (the plaza work has all the headroom in the world) and often cheaper (you are already up there). Shadow-first ordering buys no safety and pays for it in climb-down, climb-back-up scaffold trips.

**Fixtures belong to the layer of the block they are attached to**, and are placed in the same layer-step as their support — usually the very next click, occasionally from a different stance on the support's far side, which the plan schedules and records like any other move. A torch occupies a cell, but it is not independent work; it is fused to its wall block. (Defining "everything beneath" by the cell a fixture *occupies* would be circular for a fixture hanging below its support — the support would wait for the fixture, which needs the support. Fixtures-by-support-layer keeps the definition non-circular. Under A5, hanging fixtures are excluded anyway, but the definition should not depend on that.)

**Why this invariant exists — the stranded-torch story.** Suppose a courtyard wall is ten courses tall with a torch on its inner face at course five, and there were no layer invariant. The wall goes up; at course two the courtyard floor becomes a separate walkable area; nothing objects, because at that moment no unfinished work is *inside* (the torch isn't placeable yet — course five doesn't exist). The wall finishes from the outside. Now the torch comes due, attached to an inner face whose inside was abandoned eight courses ago. The plan is reduced to expensive repair work — and the bookkeeping that was supposed to prevent exactly this never fired, because the torch became *visible* as work only after the abandonment. The general lesson: **checks that fire at decision time cannot protect work that only becomes visible later.** The layer invariant closes the gap structurally: course six of the wall cannot begin until course five *including its torch* is done, so work behind the frontier simply never exists.

**Why slice granularity and not a fixed margin.** Consider a corbel row (in masonry terms — a decorative row of blocks sticking three deep out of a wall) at course five, with nothing above it:

```
side view                         W = wall (continues many courses up)
                                  B1–B3 = corbel row, air above and below it
course 6+   W
course 5    W  B1 B2 B3
course 4    W
```

A fixed "two blocks to the side" margin would let the wall rise while B3 is pending — recreating the stranded-torch problem one notch further out. But B1–B3 connect to the wall at the same level, so they are *part of the course-five slice*, and course six waits for the whole slice. The connected chunk is the right closure, automatically, at any depth of chaining — which is exactly why the scheduling slice must be the spatial chunk and not the (sometimes finer) dependency component.

**The local form: how the gate is actually computed.** Everything above is the spec; the constructive form is pleasingly dumb. Besides its placement dependencies proper (P1: there must be a face to place against), every block contributes a handful of **proximity edges**: the block at (x, y, z) waits on every schematic block in the box **x−2…x+2, z−2…z+2, y−2…y−1** — five wide, five deep, two down; declared once, not tunable. Each edge is then **lifted to slice level**: an edge into any block of a slice waits on that *whole slice*. The lift is not optional — per-block edges alone re-open the corbel above (the wall's course-six block sees B1, one cell away, but never B3), and the slice closure is what restores the chain at any depth. Local edges generate the gate; slice closure completes it.

Two properties make this the right form:

- **It is local, so preprocessing stays linear and dumb.** Each block consults a constant-size neighborhood — no global geometric reasoning, no pairwise slice comparisons. And the lateral reach is what catches slices that are *close but not touching*: a course overhanging its supporting wall by a cell, a cornice ending one cell shy of a free-standing pillar's top. No footprint-overlap test sees those, and they are exactly the near-miss geometry §11.12 warned "lives in the seams."
- **Over-approximating is cheap; under-approximating is invisible and fatal.** The declared radius does couple some honestly independent slices — two buildings one block apart will rise in near-lockstep, neither climbing more than a couple of courses past the other, the player hopping the one-block gap (or dropping a single scaffold block across it) once per layer. That is the entire worst case, and it is nothing. Miss an interaction in the other direction and a slice quietly roofs pending work — no error, no event, just a stance that fails to exist when its block comes due. This is the same asymmetry as the seal test (§7.2), resolved the same way: be conservative in the direction whose cost is blocks, not builds — which is why the box is declared at the outer envelope of everything the proofs touch.

**Why two, laterally — the derivation.** Vertically the box is the player's headroom. Laterally it is the envelope of three requirements. *Movement:* a column-only rule (just x, z, y−2…y−1, no sideways reach) cannot even protect a staircase. Climbing one step needs three blocks of clearance over the lower floor (§7.2's jump arithmetic), and that clearance hangs partly over the *adjacent* column — so a block one cell to the side and two up, which no column rule gates, pinches the jump arc and makes the staircase unclimbable mid-build. The player is a constrained, two-block-tall thing that moves diagonally; its working room is always wider than any one column. *Stances:* the open-sky lemma's stances stand beside the target — one cell out, head cells one and two up — and the orientation bands of §6.2 reach about two cells out. *And a stopping argument:* the stances the completeness proof relies on never sit farther out than the protection reaches. A stance more than two cells from its target is *necessary* only when every nearer stance is excluded, and — checked against the placement rules — that happens only when the game's entity-facing geometry demands standing well back, behind intervening cells at course level. If those intervening cells are filled, they touch the target's course and are part of its slice, so the slice's footprint extends out under the stance and the dilation travels with the footprint — the gate's protection follows the need. If they are air, the far stance was never necessary: the nearer cells over the gap are legal stances (eyes at floor level satisfy every facing the rules permit from beside; A5 took the rest), with floors complete-or-scaffoldable inside the box. One thing is genuinely outside the protection, and genuinely fine: stances on *separate* structures across a gap — standing on one platform to place on another — are real, are unprotected by the target's gate, and are never load-bearing, because in every case above a protected near stance coexists with them; losing the far one costs nothing while the near one survives. Beyond two, protection is supplied by slice closure or not needed at all, so the lateral requirement genuinely runs out. Two is not a tuned constant; it is where the geometry stops.

And the principle that generates every such edge, stated once so the knob has a criterion: **if slice X being built — or not yet being built — affects what the player can do while building slice Y, there must be an ordering edge between them.** Every interaction the invariants depend on is short-range: headroom is two blocks, and the stances the completeness proof actually uses are beside or above the target (§6.2), within a cell or two. (A block five cells away can shadow some *optional* stance inside the reach sphere; that costs convenience, never completability.) The only genuinely long-range interaction between slices is enclosure — being walled in or roofed over is a property of whole regions — and enclosure gets its own edges from the dedicated sweep (§7). Between the two, stateful interaction between slices is closed off *as a class*: anything slice X can do to slice Y is either inside the proximity radius or is an enclosure event, so the slice graph plus the sweep's edges really is the whole truth about ordering.

**What the invariant costs.** Flexibility. You cannot run a wall up ten courses in one pleasant vertical run if course five has a fixture; you do the fixture when you pass it. Low overhangs — anything within two levels of what they cover — wait for it. In exchange, work never becomes available *behind* the frontier, and nothing is ever roofed over closely while it still needs headroom — which is what makes everything else in this document provable.

### 6.2 The open-sky lemma

> **While a slice is being worked, the two levels above its dilated footprint are clear — by the layer invariant, nothing that close has started — and that is all the sky the player ever needs. A player standing on the finished level below has eyes 0.62 blocks above the tops of the course being placed. Therefore every block of the working course can be seen and placed from beside or above it, and filling a layer can never deadlock.**

The geometry: blocks are 1 tall; player eyes are 1.62 above their feet. Standing on the level below, eyes clear the working course by 0.62. Standing on already-placed blocks of the working course itself, eyes clear it by 1.62. Either way, every side face of every cell in the working course is visible from the adjacent open cell or from above, by a short, steep, unobstructed sight line — the cell being placed into is itself air, and there is nothing overhead.

This is what defeats the most seductive class of objection (§11.2 has the full version): "placing blocks destroys sight lines, so a legal order can wall off a face before its block is placed." Within a layer, it cannot — the working course is one block tall and your eyes are above it. The trap only closes when something roofs the spot over *within the player's headroom*, and the layer invariant gates exactly that — anything within two levels above the footprint waits for this slice, and anything higher leaves every stance intact (§6.1's arithmetic). Stance loss is thereby pushed entirely into one residual class: faces that can only be worked from *underneath*. That class is A5, rejected statically.

Orientation-sensitive blocks (stairs, pistons, glazed terracotta, where the game aims the block based on where the player stands) were checked against the actual placement-rule code (`BlockStatePlacementOption.directionOk`): within-layer stances satisfying the facing constraints exist in the standard cases — e.g. a sideways-facing piston whose approach floor is already filled is still placeable standing on the fill a couple of blocks back — standing, note, on the slice's own footprint, which is why such stances stay protected however far back they sit (§6.1's stopping argument). What remains is covered by stance scaffolding (§8) or rejected (A5).

**One caveat the lemma does not cover:** a stance cell must also have something to stand *on*. The first stair of a roof eave overhangs open air — every legal standing spot for placing it is an air cell with no floor (the classic villager-house roof). The patch is a stance scaffold, and the reason to believe one always *exists* is that everything it needs is already supplied by machinery proved above: the stance cell sits inside the working slice's protected zone, so its headroom and sight line are clear (the gate); the level beneath it is complete-or-air (the gate again) — complete means stand on it directly, air means the cell may carry an ephemeral block (A4); and the scaffold is built as a bridge grown sideways from the slice's own support — every working-course block is, transitively, placed against something (P1/P3), and the scaffold row anchors to that same structure, one sneak-backplace per cell — then consumed on the walk back, §8.2's standard trick. Honesty about the status of that argument: it is a construction sketch, not a theorem. It covers the stance sets the proofs actually use — beside the target at floor level; atop the course or a course-level scaffold one cell out — and it has not been exhaustively checked against every orientation-constrained placement rule. That makes it the design's largest unproved lemma; §14.1 carries both halves of the residual work, proving the coverage and *detecting* the need. The saving grace is the failure mode: stance synthesis happens at plan time, so a geometry that defeats the sketch is a loud planning-time rejection of that schematic — the A5 tier — never a player stranded mid-build against a claim the plan asserted.

### 6.3 What the two invariants buy, together

Going strictly bottom-up under each footprint (6.1), every slice is completable when its turn comes (6.2), and nothing fatal can hide in the future, because the two fatal failure modes are both prevented ahead of time — sealing by ordering edges computed from the final shape (§7), stance loss by the gate plus A5 screening. Completeness is an induction a careful reader can actually check:

1. The ground layer is completable (open sky above flat ground).
2. When a slice's gate is satisfied, the two levels above it are still clear (anything that close is gated on *it*), so the slice is completable (open-sky lemma — every block has a stance and a sight line; fixtures fused at support time; stance-over-air patched by scaffold steps — that last patch being the one step of this induction that rests on §6.2's construction sketch rather than a proved lemma; §14.1 carries it, and its failure mode is plan-time rejection, never mid-build discovery).
3. The order in which slices are taken respects the seal edges (§7), so no completable-in-principle work ever becomes unreachable-in-fact.
4. The player can always move between worksites at bounded cost with no lasting residue (§8).

This replaces the first draft's vaguer foundation ("deferring work never destroys feasibility") which did not survive adversarial review: it was true only *because of* these two invariants, and stating them outright is both stronger and simpler.

---

## 7. Ordering: slices, pockets, and the courtyard rule

The layer invariant orders work vertically. This section is about the *horizontal* and *topological* order: when there are several places work could continue, which comes first?

### 7.1 The slice graph

Preprocessing (P1–P2, implemented) turns the schematic into slices and the placement dependencies between them: a directed graph with no cycles, one root at the bottom. The greedy walks this graph. Most ordering freedom is genuine freedom — two towers can be built in either order. The rest of this section is about the freedom that is *not* genuine.

### 7.2 Pockets — the hard constraint

A **pocket** is an air region that, in the finished build, a player cannot enter from outside *and leave again* — passability is §8.4's bidirectional standard throughout. Usually that means walls and a roof. But it also means a deep 1×1 shaft, open to the sky, is a pocket: the fall in is real, and the residue-free way back out does not exist (the only ascent in a 1×1 column is the pillar ride — §8.2's one non-cleanable move; a consumed staircase needs a free adjacent column, and turning needs 2×2). Once the build progresses far enough to close a pocket, A3 makes it permanent.

```
section view of a "snowglobe":          # = schematic block, . = interior air
        # # # # #
      # . . . . . #
      # . statue . #          the statue must be finished before the
      # . . . . . #           shell's last player-sized opening closes
        # # # # #
```

**Rule: all work inside a pocket is ordered before the placements that close it.** ("Inside" means work whose stances are inside: a fixture high on a shaft's inner wall, placeable from the rim looking down, is rim work, not interior work — it is ordered with the rim, and no dependency cycle arises.) These are *hard* edges added to the slice graph in preprocessing.

Why this can be computed before building starts — stated carefully, because the obvious version of the argument is wrong. "Blocks are only added (A3), so a region sealed mid-build stays sealed" is true of raw air-space connectivity but **false of walking**: added blocks create floors, steps, and bridges, so a region no player can walk into today may be walkable in the finished shape — a stair built later reaches a high opening. The argument survives because the sweep's standard was never walking — it is the movement repertoire's passability (§8.2, §8.4): can a player get in *and back out*, residue-free, scaffold allowed? Under that standard the future stair is irrelevant — a consumed staircase already climbs any wall the stair would climb, at cost, today. What the repertoire cannot do is pass a roof, fit through a too-small hole, or ascend without *room* (a free column, 2×2 to turn) — and those are all **room predicates over free space**: adding a block never opens a roof, never raises a ceiling, never creates room. Repertoire-passability only ever shrinks as blocks are added, so a region repertoire-sealed at any moment during construction is repertoire-sealed in the final shape, and every possible seal is visible in the finished schematic. (Walk-unreachability that a later stair would cure is a climb — the cost tier — not a seal; and this is also why §7.3's courtyard taxonomy keys on ascent room, never on wall height.) One loose end has to be pinned for the argument to be airtight: temporary scaffolding must not create seals of its own. That is an explicit planner rule with a checking mechanism (§8.4's physical-truth contract), not a hopeful observation — movement scaffolding is routed over open ground and along walls, one block high, and is never placed where it would close the last player-sized opening of an unfinished region, nor within two levels above unfinished schematic content (the same headroom discipline the layer invariant imposes on the schematic itself).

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

The layer invariant is silent here, and a reader fresh from §6 should notice why: the fountain and the wall are separate slices whose footprints never touch, so neither gates the other. Without additional edges, "walls to full height first, fountain later" is a legal order. Hence:

**Rule: the castle wall is always built after the sculpture in the courtyard.** Otherwise every visit to the interior pays a climb over the wall, possibly several times. Precisely: at each level, *interior cells before ring cells* — per-level interleaving, not "finish everything in the courtyard before any wall block." It cannot be that strict, because some interior work (that torch on the wall's inner face) depends on the wall existing; per-level interleaving plus fixtures-at-support-time handles it: place the wall's course-five block, place its torch as the fused next step, continue.

Two clarifications that keep this rule honest. First, it is not a preference the planner weighs: the courtyard floor *is* a baseline slice, every slice inside the ring is interior to that baseline, and the ring is exterior to all of them — so interior-to-exterior is simply the order the planner walks in, and the wall-before-sculpture plan is never generated, not merely disfavored. Second, the soft classification is itself checked, not assumed: "soft" is earned by the recovery route existing, and the sweep verifies pessimistically that the ringed interior leaves room for a residue-free ascent (a consumed staircase needs a free adjacent column, and turning needs 2×2 of floor). An interior too tight for that has no clean exit at all and is no courtyard — it is bidirectionally sealed despite its open sky, and §7.2 already classified it as a pocket, with hard edges.

These ordering edges are **soft**: violating one is never fatal (§8's movement repertoire can climb anything at a cost), just slow and ugly. Soft edges are nonetheless always honored by the planner — "soft" describes the failure mode, not an intention to skip them.

Three facts that make this rule well-behaved, established under adversarial probing:

- **Inside/outside is always well-defined, at every level.** Walled-off regions at a level nest like rings within rings, so "innermost first" is always a valid order. Geometries that look like trouble aren't: a spiral wall never encloses anything, because its channel stays walkable to the outside; crossing walls partition the floor into quadrants that each touch the border, so they can be done in any order. The analysis runs **per level**, not just at ground: a roof garden with its own walls on a platform ten levels up is a courtyard *at that level*, and is found there.
- **The border is a wall (A2).** A wall flush against the working-area border encloses whatever it traps against the border: the planner has no rights outside the declared area, so "walk around" does not exist there.
- **Both kinds of enclosure come from one sweep.** The preprocessing pass goes level by level over the finished schematic's player-passable free space, tracking regions. A region whose last player-passable connection to the outside world disappears is a **pocket** (hard edges; given the cap-from-above practice this is normally its roof closing — a carport on pillars never fires it, because its sides stay open). A region that keeps sky access but loses its *walkable* connection to outside at its own level is a **courtyard** (soft edges). One pass, near-linear, both edge types.

---

## 8. Movement, scaffolding, and the escape guarantee

The plan moves the player between worksites without flying, without breaking the build, and — this matters for the final result — without littering the build with leftover scaffold blocks.

### 8.1 Scaffolding taxonomy

| Kind | When decided | Lifetime | Example |
|---|---|---|---|
| **Structural** | preprocessing (P3) | permanent; becomes part of the schematic | column under a floating island |
| **Movement** | plan construction (P5/P6) | placed and broken by plan steps; invisible to the surface bookkeeping (§8.4) | bridges, staircases, landing pads |
| **Stance** | plan construction / micro | placed, used for one placement, broken | block to stand on for a roof eave; cycle-breaking between mutually-facing blocks |

### 8.2 What can be cleaned up, exactly

The full repertoire of cleanable movement, each with its consumption trick:

- **Bridges (horizontal):** walk forward, break the block behind you — it is always within reach. Consumed in the direction of travel. One placement per cell of travel.
- **Descents (falling):** free. Stage tall falls in hops (or land in water placed-and-scooped by the executor) so that no single fall is lethal; fall *height limits* are the plan's job, the water trick is the executor's.
- **Staircases, descending:** walk down consuming behind you, or dig down through your own column, falling one block per break.
- **Staircases, ascending:** **also cleanable** — break the step you just left; it is below and behind you, within reach. An ascending staircase consumes itself as it rises, leaving only the last step or two, removable from the destination. (This was a correction from review: an earlier draft claimed ascents were never cleanable, which is wrong and matters — it is what makes pits, recessed ledges, and walls all escapable with zero residue.) One honesty note on cost, also from review: a block can only be placed against an existing block, and successive steps of a staircase touch only diagonally. Along an existing wall each new step is placed against the wall — one block per step of rise. In open ground each step takes **two** placements (a side block at your own level placed against the block you stand on, then its cap at the next level), both broken within reach as you continue. So free-standing ascent costs roughly two blocks per block of height, all recovered.
- **The one non-cleanable move:** riding up a 1×1 pillar placed directly underneath yourself. The blocks end up under your feet, unreachable. The planner simply never needs this move — a staircase fits wherever a pillar fits plus one adjacent cell, at the open-ground cost above.

A scaffold block shared by several future trips is broken after its **last** use — computable because the plan is one linear sequence.

A companion rule with bookkeeping teeth: **no coordinate ever receives a second scaffold placement.** Needing a route twice means the scaffold *stays* until the later use — retention, never place-break-place — and where retention is impossible, the second route simply uses neighboring cells, which are not scarce in the margin. The rule is trivially checked over the finished plan (one counter per touched cell), and it is what makes "plan length" a well-defined quantity: total steps are bounded by schematic blocks plus scaffold cells plus their breaks. The complexity budget of §3 counts scaffold placements inside its n for exactly this reason — the bound covers the whole plan, movement infrastructure included, not just the schematic.

What the rule does **not** do by itself is bound plan length against schematic size — well-defined is not bounded, and the honest status of "scaffold placements stay proportional to schematic blocks" is a conjecture with named mechanisms, not a theorem. The mechanisms: consumption pays as it travels (a bridge costs the trip already being taken, its cells broken behind the walker); repetition amortizes through retention (the one-shot rule *forces* a reused route to stay, so the staircase serving every level of a rising wall is extended a step per level, never rebuilt per level); and "use neighboring cells" leans on A2's margin exactly where routes are long, while inside tight geometry interior-first ordering (§7.3) makes visits single, so second routes are rare precisely where neighbors are scarce. A schematic adversarial enough to beat all three mechanisms would inflate its plan — paying blocks and planning time, the tier where every heuristic failure already lives — but never correctness, and the validator's per-coordinate counter certifies the rule held regardless. §14.2 keeps the open question.

### 8.3 The escape guarantee

> **From on top of anything — arbitrarily complicated overhangs, caps, and spires — the player can return to any worksite that is not sealed, at a cost bounded by the size of the structure, leaving zero scaffold residue.**

Procedure: walk or bridge to the structure's edge (consuming the bridge behind you, taking the last block with you by digging down through it); descend by staged falls or a consumed staircase; cross at ground level through the margin (A2); if the worksite is elevated or tucked under an overhang where no fall can land, ascend to it by a consumed staircase. Each piece is from §8.2; each is residue-free.

Two supporting facts:

- **Openness (H1)** *(named so the validation suite, §13, can cite it)*: while a region of the build has pending work, it is never *sealed* — a player-passable route to it always exists — because anything that would seal it is, by §7's hard edges, scheduled after that work completes. Note carefully what is and is not promised: the route may require the movement repertoire above. A dispenser on a courtyard wall's inner face, six courses up, is placed from a consumed staircase *inside* the ring — at that moment the interior is reachable only by climbing, and that is fine. H1 promises "never sealed," not "always a stroll"; the climbs are cost, and the soft edges of §7.3 exist to keep them rare.
- **Landing pads can be placed in the past (the "time travel" trick).** The plan is a list under construction, not something being executed. If, at step 4000, the planner wants a landing pad that should have been placed back when the player was last down at the baseline (step 700), it inserts the placement at step 700. Retroactive edits sound alarming — the inserted block changes the world for every subsequent step, so in principle every recorded claim from step 700 to step 4000 needs re-verification, and replaying the plan per pad is the quadratic shape this design exists to avoid (worse: the surface *as of step 700* no longer exists in the bookkeeping structure to check against). Two fences make the insertion safe with no replay at all. The first is definitional: a pad is navigation scaffolding, and navigation scaffolding is **invisible to the bookkeeping** (§8.4) — no vertex, no edge, no effect on any area. No recorded claim mentions it, so no insertion can falsify one; even a pad dropped into a one-cell slot between two finished rims merges nothing *on the books*, because the books never carried it. The second fence is physical, because invisibility cuts both ways — the graph must also not assert standing room that the pad's body destroys. Hence the form: a pad is **scaffolding, never schematic**; it **replaces air**; it **extends the baseline slice the player will return to — same level, one block out from the rim, placed against it** — so under and beyond it is air (a drop being the point of a pad) and it deletes no standing cell or head-room the model asserts; and its cell and the air around it must go untouched between insertion and use — interior-to-exterior order (§7.3) makes the rim's outboard cells late-scheduled, and the check is a lookup against the plan's scheduled cells, pessimistic as always. Legality is decided by the form, not by re-checking history — and the form is a special case of §8.4's physical-truth contract, the general rule for every block the books ignore. (Defense in depth regardless: the validator replays the *final* plan in order, pads in place, so a bad insertion surfaces as a physically false claim — §13.) Hop pads for staged falls follow the same rules at any height — an anchor face that exists from the insertion point on, air around, untouched until use; where no such spot exists, the descent is a consumed staircase instead. Time travel is strictly an optimization (it converts a long climb-down into a short fall); the escape guarantee never depends on it.

### 8.4 The walkable-surface model

The walkable surface used by all of this bookkeeping is deliberately conservative: a connection between two standing spots exists only if the player can make the move **and undo it** (implemented: `PlayerPhysics.bidirectionalPlayerTravel` — a drop counts only if it is small enough to jump back up). "Connected" therefore means *mutually* reachable, which is the right meaning for a safety predicate. One-way moves (big falls) are real and useful, but they live in the escape procedure above, not in the connectivity model — an asymmetric "connected" that secretly means "can get in but maybe not out" is how a planner strands its player.

The model is also deliberately selective about **membership**. It contains the durable surface: schematic blocks placed so far, structural scaffolding, the ground. It does **not** contain navigation-only scaffolding — bridges, landing pads, consumed staircases, anything that exists only to be walked on. Those get no vertex and no edge; placing one changes no area, no summary, no recorded claim. The criterion is dependency, not material: a scaffold block joins the bookkeeping the moment something must be *placed against it* (blocks cannot be placed in thin air, so a block that placements lean on is load-bearing state — it enters the dependency graph and is scheduled like work), and structural scaffolding is simply permanent. But a block that exists only so the player can stand on it for a moment is part of a *move*, not part of the world model — the same doctrine that keeps one-way falls out of the graph. Its traversability is the plan step's business and the validator's replay, not the connectivity structure's. While mid-move on such scaffold the player is briefly in no area at all; the plan brackets every repertoire move with the area claims at its endpoints. This membership rule is also what makes time travel safe (§8.3).

**Invisibility is bought, not free — the physical-truth contract.** A block the books ignore is still physically in the world, and what it could do to the books has a precise, one-directional shape. Everything an invisible block *creates* — its own standable top, a new route — is merely missing from the books, which thereby err conservative: no recorded claim is falsified by a connection that exists uncounted (the cost oracle misprices it; that is the cost tier). Everything it *destroys* is the danger: a solid body can eat the head-room of a standing cell beneath it, clip the clearance a step-up needs, occupy a cell some stance stands in — and any of those would make a books-asserted fact physically false. Hence the contract: **a movement-scaffold block must not, at any moment of its lifetime, falsify a standability or connection the books assert.** Two facts make this a constant-size check rather than a replay. First, a block's physical influence on the walkable surface is a fixed local window — the few columns whose standing room or jump arc it intersects, the same window `NavigableSurface.setBlock` already updates — so the check at scaffold-placement time is a handful of reads against the structure. Second, the same check runs symmetrically at every durable placement: the planner keeps the small set of currently-live scaffold cells, and a schematic or structural block whose books-update window touches a live scaffold cell forces that scaffold's break to be scheduled first — always legal, since breaking early just costs re-routing through neighboring cells (one-shot rule: never the same cell twice). Bridges and consumed staircases satisfy the contract trivially: they exist only inside their own bracketed repertoire move, and no claims are minted mid-move. The contract has teeth exactly for the long-lived forms — retained scaffolds awaiting a later trip, pads awaiting their fall — and the strict §8.3 pad form is a sufficient condition of it; the window check is the general rule the form specializes. The lifetime version of the headroom discipline falls out for free: a slice unlocking beneath a live retained scaffold announces itself as a window conflict at its first placement, and the break gets scheduled ahead of it.

---

## 9. The bookkeeping machine: what the connectivity structure is for, and what it buys

The planner maintains the walkable surface in a **dynamic connectivity structure** — a data structure that answers "can the player walk from here to there, right now?" and updates that answer cheaply as blocks appear and disappear (implemented: `NavigableSurface` over the vendored `ConnGraph`; updates and queries cost on the order of log² of the surface size — a few hundred elementary steps at millions of blocks, growing only logarithmically with build size).

Honesty about its role first, sharpened by review (§11.8): **completeness does not rest on this structure.** Completeness rests on the static layer — the two invariants of §6 and the ordering edges of §7. So why does a fairly exotic data structure deserve a central place at all? Because without it, the plan-construction loop falls apart — not into wrongness, but into a swamp of quadratic costs and bespoke patches, with no real way out. This section is the argument in full, because the temptation to "just code the checks directly" will recur for as long as this project exists.

### 9.1 An add-only world with a fully dynamic surface

The non-obvious root fact: **the world only ever gains blocks (A3), but the walkable surface both gains and loses connections on every placement.** A placed block occupies head-room, kills gaps, and deletes standing cells, even as it creates a new standable top. So the surface graph takes interleaved insertions *and deletions*, in an order the planner itself is choosing online.

That single fact locks out every simple structure. If updates were insert-only, union-find would answer everything in near-constant time. If they were delete-only with a known order, you could run time backwards and use union-find again. Mixed, online, and adversarial is the **fully dynamic connectivity problem** — by definition, not by analogy.

### 9.2 The whack-a-mole ladder

Suppose we refused the structure and coded each need directly. Every individual symptom has a clever patch — and the patches converge, rung by rung, on a bad reimplementation of the thing we refused:

1. **Areas merging** (new standable cells joining up): union-find. Whacked, cheaply.
2. **Area identities under splits**: relabel the smaller side; a classic argument bounds total relabeling over the whole build at O(n log n). Whacked — *if* you knew where the splits were.
3. **Per-area work counts**: counters, plus recount-the-smaller-side on splits. Whacked — same caveat.
4. **Knowing where the splits are**: now every placement is a suspect. Patch: maintain a spanning forest — deleting a non-tree connection can't split anything, answered in O(1), and that clears most placements. Whacked, mostly.
5. **Tree-edge deletions**: the surviving suspects need a *replacement search* — does some other route reconnect the two sides? Here there is no trick left. Unpatched, this costs time proportional to the detour area, and the placements that trigger it are exactly the near-splits: wall courses, courtyard closings, bridge gaps. A spanning forest plus a clever amortized replacement search **is** the Holm–de Lichtenberg–Thorup structure — at this rung you are no longer patching, you are implementing the vendored `ConnGraph` badly, spread across five hand-rolled mechanisms whose mutual consistency is now your problem.

There is a theorem-shaped reason the last mole cannot be whacked: fully dynamic connectivity in polylogarithmic time was an open problem until 1998. If a simple fix existed, it would not have taken the field that long to find one.

### 9.3 The two queries with no escape hatch

Even setting the ladder aside, two of the planner's load-bearing queries have no shortcut in any geometry, friendly or not:

- **Proving absence.** "Safe to abandon this side" means *zero* pending work over there, and proving a negative scans the entire region — early exit only helps when the answer is "there's work," which is the answer you don't act on. Every branch-completion decision pays a full region walk.
- **Confirming survival after a deletion.** A connectivity check by searching outward from both ends is fast when nothing interesting is happening, and pays the full detour when something is — each course of a long wall pays a search around the remaining gap.

Both costs are anti-correlated with boringness: a mountain never pays; a castle pays at every decision point. And the shape of the failure deserves to be named in notation, because it is the whole argument: **linear time per placement, times n placements, is O(n²) total.** At target scale that is two million blocks, a surface of 10⁵–10⁶ cells, hence 10¹⁰–10¹² elementary steps — *before* multiplying by the several candidates the greedy weighs per committed placement. That is not "slow"; it is a different complexity class than the §3 budget (O(n log²n) vs O(n²)), landing on exactly the builds people care about. With the structure, the same queries come off maintained summaries in logarithmic time, unconditionally — indifferent to how interesting the input is, which is the right property for a system whose input distribution is "things humans found interesting enough to build."

### 9.4 Its three jobs in the planner

What the structure does, step to step, is keep the *plan itself* true and cheap:

1. **It keeps the superposition honest.** Every "the player is in this area" claim in the plan must be a fact. When a placement splits the surface, the structure detects it *as part of its own update* and the plan records the side. Without this, the plan would contain claims nobody verified, and the executor would discover the lies mid-build — which is the one failure mode this whole project exists to eliminate.
2. **It is the cost oracle.** "If I place this now, the area over there is cut off — does it still have work?" Answered from the summaries in logarithmic time, for every candidate considered, so the greedy avoids abandonments that would later cost a tower-climb to repair. Wrong answers here cost blocks, not the build — but cheap right answers are what let the greedy stay simple.
3. **It announces decision points.** "Your working areas just became two separate areas" is not something the planner has to go looking for — the structure *emits* it, with each side's summary attached, at the exact update that caused it. Detecting this by re-scanning would cost time proportional to the build per check.

### 9.5 Summaries: the scheduler hiding inside the tree

Under the hood, each connected area's cells are stored in a balanced tree (an **Euler tour tree**). The trick that turns the structure from a yes/no oracle into the planner's workhorse: attach a small **summary** to every tree node, plus a **combiner** — a rule for merging two summaries into one. Each node's summary then covers its whole subtree, the root's summary covers the entire area, and every update repairs only the one root-to-leaf path it touched. Log-time maintenance, free at query time. (The data-structures literature calls these *augmentations* or *attachments*; this document says *summary* so the word doesn't collide with torch-style attachments. `CountingSurface` already demonstrates the mechanism with a simple per-area cell count.)

What to attach is a design space we have only begun to explore; everything in this subsection is speculation in the good sense. The first summary we intend: **of all the blocks we intend to place next, an arbitrary one with the lowest Y — combiner: min by Y.** That one little attachment turns the structure into the scheduler. The greedy's main loop, in the common case, becomes a single read:

```
place(areaOf(player).root.summary.nextBlock)     // log-time
```

No candidate scanning, no separate priority queue over the frontier — the priority queue *is* the tree, maintained as a side effect of updates that were happening anyway. And the combiner is the policy: min-by-Y literally *is* "build bottom-up"; swap the combiner and the build order changes without touching the algorithm. The fast path runs until the update it causes announces a split, or the cost oracle defers the candidate (§9.4) — the rare, interesting moments, and exactly the moments the structure announces on its own.

**Splits are taken on purpose, standing on the side with work.** Two placement policies complete the loop. Both are cost-tier — violating them strands no build, the escape repertoire recovers — but honoring them is what makes the fast path's common case common. *Split last:* prefer placements that do not disconnect the player's area. *Stay with the work:* when a split does commit, the side the plan records (the superposition collapse of §3) is a side that still has pending work — chosen by the ordering rules (inside before outside, §7.3) and the cost oracle when both sides qualify. A placement can shear off more than two pieces (a crossroads cell); unchosen pieces with pending work are not lost — H1 keeps them unsealed, and each becomes a pending branch with a baseline of its own.

Stated baldly, split-last contradicts the fast path — review caught this. "Disconnect only when *every* remaining placement disconnects" is a universal claim over the whole frontier, and no min-by-Y summary proves a universal in log time. The resolution has two parts, and the first is a demotion: **correctness never needed the universal.** Completability is the static layer's job (§6–§7); a split costs an escape — bounded, residue-free — never the build; and the topping-out argument below leans only on *stay with the work*, which is a choice made at commit time, not a search. The planner could place brazenly and nothing in §6–§8 would break. And the planner never splits *unknowingly* under any policy, because the update that commits a placement is the very thing that detects the split — the only open question is how hard it tries to split *rarely*.

The second part is the mechanism that makes trying-hard cheap: the **penalty summary**. Each pending block's summary entry carries a deferral count alongside its coordinates, and the combiner becomes lexicographic — min by penalty, then by Y. The loop: read the root's suggestion; speculate it (do/undo, budgeted below); if it would split — or the cost oracle declines it — walk from the root down to the leaf that contributed the suggestion, bump its penalty, and let the change bubble back up: logarithmic, and the root now offers the next-best candidate. The commit rule closes the loop: **when the surfaced suggestion already carries penalty ≥ 1, that is the certificate — read off the root in constant time — that everything still available has been observed to split.** Mind the tense: *observed*, in the past. Whether a placement splits the surface is a constantly changing question — every added block re-asks it — so the certificate is historical, never current, and the planner treats it that way: even the "last resort" placement goes through the fresh per-commit check, and if the surfaced candidate no longer splits (something placed since un-split it), it is simply placed and the moment passes with no split at all. Only if it still splits does the planner commit the branch, on the work side. What the mechanism enforces is therefore exactly "never split while a candidate *not yet observed* to split remains" — a sound weakening of the literal policy, in which a stale penalty costs at most an avoidable split (cost, like everything else in this tier), never a wrong claim and never a forbidden placement. The accounting holds the budget: every bump is a 0→1 transition (once the surfaced minimum is already ≥ 1, the planner commits rather than bumps), so there are at most n bumps over the whole build, each a root-to-leaf walk, times the reach-cell fan-out constant already on the books (§14.4). In practice the machinery should sit nearly idle: placements that cut the surface are rare — the last block of a wall course, the closing of a ring — and min-by-Y already steers toward the broad, well-connected low ground, so penalty-zero suggestions succeed overwhelmingly and the penalty path activates exactly at the moments the structure was going to announce anyway. (Deferral, below, remains a preference, never a veto: the certificate is the moment the planner stops deferring.)

**Do splitters stay splitters?** Mostly — but not always, and the exceptions are classifiable. Routes at a given level only ever close as blocks arrive; new connections come from exactly two sources: floors rising (a drop of two becomes a hoppable step of one as a depression fills), and new crossings forming (a gatehouse's steps turning a wall into a stile; an independent span over the barrier — though our own gates constrain that one: a span within two levels of the barrier's top, or supports within two cells of it laterally, gate on the barrier's own slice and so cannot precede its splitter). One locality fact disciplines both sources: by the time a block is a candidate, everything one and two below its dilated footprint is complete — that is the gate — so **a splitter's own floor can never rise; a retreat never comes from beneath**. It comes from *remote* changes the splitter's box doesn't see (a depression filling somewhere else along the divide, a crossing forming far away) or from same-level work in its own slice (gates look only down, so a terrace step one cell over is not frozen). Split status is global topology; the gate is local — that mismatch is exactly why the property can change under a frozen neighborhood. A corollary in our favor: min-by-Y does remote low fills early, so a transient splitter's dissolving event has often already happened before the splitter is first observed. The principle underneath: a splitter retreats **exactly when the schematic itself supplies a second bidirectional crossing between its two sides, buildable before it.** If the finished shape keeps the sides apart at that level, the split is genuine — a real branch point, the courtyard-closing kind — and nothing will dissolve it. The penalty scheme harvests this distinction without computing it: penalizing a splitter defers it, the deferral window fills with the area's remaining same-level work — including whatever alternative crossing the schematic provides — and when the candidate resurfaces, the fresh check either finds the crossing built (transient splitter: placed without a split, lazily achieving "close the barrier after its alternatives exist") or finds the sides still apart (genuine splitter: branch deliberately). The common direction of travel is the other one, for what it's worth: non-splitters become splitters all the time, as a level's crossings close one by one toward the last gap.

**When the count hits zero: topping out.** Under *stay with the work* — split-last only makes the moment rarer — the root summary's work count reaching zero never means "the planner stranded itself on the wrong side." It has exactly one meaning: everything completable from this area is complete — the region has **topped out**. Schematic work still geometrically *within* the area, if any, is gated work, and a gate's opener always lies below or inside it (layer edges point down, enclosure edges point inward), in territory the return procedure reaches. The bridge between two towers is the worked example: the deck at level 20 gates (§6.1) on the far tower's courses 18–19 beneath its landing, so topping out tower A with tower B unstarted leaves the deck out of the frontier — and the only response the plan allows is the right one: return to the baseline, raise B, and let the deferred deck re-arm off B's summary events. Count-zero is therefore not an error state; it is the event that fires the return procedure (§8.3). Baselines nest — a courtyard interior tops out into the ground around it, a branch tops out into the fork that spawned it — and the return targets the innermost baseline with pending work. The one thing per-area summaries cannot answer is "which area next": that takes a small global index of area roots (kept current by the same split and merge events), ordered by, say, lowest pending Y. Min-by-Y inside each area plus min-by-Y across the index is "build bottom-up," globally. When the index is empty, the build is done.

Other summaries worth speculating about, same mechanism, freely composable: a pending-work count (the safe-to-abandon test becomes `count == 0` at the root); the lowest pending slice (the direction signal of §6); side-aware work tallies (§14.3's open problem); a "touches the outside" flag for the escape machinery (§8.3).

### 9.6 The second-order enabler

If every check cost time proportional to the surface, nobody would pay it per candidate. The checks would get batched, cached, sampled, approximated — and every one of those mitigations is a heuristic with a failure mode, every failure mode is a stranding, and a heuristic that quietly carries correctness load is the old builder's disease (§1) reborn in data-structure form. The log² price is what permits checking the invariant on *every single candidate*, and that promiscuity is what permits the greedy to stay simple. The structure doesn't just make the planner fast — it is what allows the planner to remain stupid, which, in this design, is the entire point.

Bookkeeping details that review forced into the open:

- **Work summaries point at the buildable frontier**, not at all future work: each surface spot's summary reflects currently-placeable blocks within reach. Work higher up is represented by the work below it that must come first — and the layer invariant guarantees that chain of "must come first" never skips past the frontier (no late orphans; that was the §6.1 torch story). Frontier membership moves at two granularities, deliberately different. Scheduling gates are **slice-by-slice**: placing one block of a lower slice unlocks nothing above it — the slice above waits for the lower slice to be *complete* (the lift of §6.1, which is what the corbel demanded), so the last block of a slice is a gate-opening event that admits a whole batch of candidates at once. Physical placeability is **block-by-block**: within an unlocked slice, a block joins the frontier the moment it has a face to place against, so placing (x+1, y−1, z) can be precisely what makes (x, y, z) placeable — when its gate was already open and only support was missing. Both kinds of entry are events that touch the summaries of the surface cells within reach of the newly placeable block (the reach-sized fan-out of §11.9), and since placeability is monotone — gates stay open, support faces accumulate — each block enters the frontier exactly once. A useful side effect of the slice gate: candidates appear only over completed lower slices, where the surface is broad and settled, which is much of why "was once observed to split" stays a serviceable proxy for "still splits."
- **Deferred candidates are re-armed by events, not polling.** When the greedy defers a placement ("would cut off pending work"), the deferral is parked against the area that blocked it, and reconsidered when that area's summary changes — an event the structure already emits. Nothing re-scans.
- **Speculative checks are do/undo updates** on the structure. Per-operation costs are amortized (fast on average, occasionally slower); the constants here are an acknowledged engineering risk (§14.4), not a correctness risk.

---

## 10. The pipeline

```
schematic
   ▼
[P1] Placement dependencies            (implemented)
       PlaceOrderDependencyGraph: per block, which faces it can be placed against.
       DependencyGraphAnalyzer: everything placeable; A5 screening.
   ▼
[P2] Slicing                           (implemented; proximity edges designed)
       TarjansAlgorithm + DependencyGraphScaffoldingOverlay: Tarjan's algorithm
       collapses cyclic placement dependencies (blocks that could each be placed
       against the other) into a DAG of components — maintained incrementally,
       on purpose, because P3 is about to add blocks to it. Slices (touching
       same-level components grouped) and proximity edges — the layer
       invariant's local form (§6.1): per block, constant-size neighborhood,
       lifted to slice level — are finalized over P3's output, not before it.
   ▼
[P3] Structural scaffolding            (implemented; faster variant in progress)
       Scaffolder/DijkstraScaffolder: permanent supports so everything is
       reachable bottom-up from one root. Consumes P2's component structure to
       find what floats; every support it adds is pushed back through the
       overlay, which updates the dependency graph and its components in place
       (DependencyGraphScaffoldingOverlay.enable — implemented). From here on
       "the schematic" means schematic plus supports: slice finalization, the
       enclosure sweep, and the greedy all see the augmented shape.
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
       eventually inventory chunking (§14.5).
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

This design was submitted to adversarial review four times — twice against earlier drafts (11.1–11.11), twice against the present one (11.12–11.15, then 11.16–11.18). These are the strongest objections raised, with their resolutions. Several forced real changes — most consequentially 11.5 (which produced the layer invariant), 11.7 (cleanable ascents), 11.8 (the demotion of the connectivity structure), and 11.12 (the two-level gate) — all recorded as ⊕ entries in the decision log (§15).

### 11.1 "Greedy without search must paint itself into corners. You've just hidden the search."

The classes of corner are enumerable (§5), and each is killed by a named mechanism: sealing by static ordering, stranding by the layer invariant, stance loss by the gate and the open-sky lemma plus A5, cut-offs and bad walks by the cost bookkeeping and the escape guarantee. The completeness induction is four steps a reader can check (§6.3). What's *actually* hidden in the design is not search but conservatism: the planner refuses some orders a clever human would find acceptable, and pays in scaffolding and walking instead of in thinking.

### 11.2 "Placement is anti-monotone (placements can remove options, not only add them): every block you place can destroy sight lines and stances for blocks not yet placed. Your 'blocks are only added, so nothing becomes impossible invisibly' story is backwards."

This was the strongest objection against the first draft, with a concrete killer: a lever mounted at the back of a bent one-cell-wide cavity. Place the cavity's bend walls first — a perfectly legal order — and no eye position can ever see the lever's mounting face again.

The resolution is the layer invariant plus the open-sky lemma, and it is worth seeing exactly how the counterexample dies. During the layer that contains the lever, the "cavity" is not a cavity — it is a roofless trench:

```
plan view of the working layer, mid-construction      # = placed, L = lever cell
# # # #
# . . #
# # . #
  # L #      ← dead-end cell of the bent trench; lever mounts on its far wall
  # # #
```

Stand *in* the dead-end cell (the floor below is complete; the sky above is open). Your eyes are above the one-block-high walls of the trench. The mounting face is half a block away, in your own cell's airspace. The bend is irrelevant — sight lines dip over it. The cavity only becomes a sealed tube when something roofs it within the player's headroom, and anything that close above its footprint is gated (layer invariant) on this layer being finished, lever included.

The reviewer, on re-examination, conceded the general claim and narrowed the surviving failure to faces that can only be worked from *underneath* — which is A5, rejected statically (see 11.3). A later review against *this* draft found that the narrowing was still too generous in one direction — see 11.12, which is why the gate now reaches two levels down instead of one.

### 11.3 "A lever on the ceiling of a finished room. Open sky does nothing for a face that points down into a pocket — the eye must be below the face, i.e., inside, and your scheduling never puts the player inside."

Correct, and conceded without repair: this is the same failure as the downward-facing piston, and we admit it as a general failure of the strategy (A5). The honest framing: **this strategy cannot build anything that must be worked from below**, whether the reason is block orientation (downward piston) or mounting face (ceiling lever, hanging lantern). It is one class, it is detected in preprocessing from the dependency data, and the schematic is rejected or the blocks skipped with a warning. What relaxing it would take is sketched in §12 — and notably, for a one-cell-wide dead-end shaft with a ceiling fixture, *no* strategy without block-breaking can succeed, so part of this class is impossible outright, not just impossible for us.

### 11.4 "Your enclosure analysis only sees roofed pockets. An unroofed courtyard generates no constraint at all, so a legal schedule builds the castle wall before the courtyard sculpture — and your own document calls that the canonical mistake."

True of the first draft, which had slimmed the enclosure sweep down to capping events only. The courtyard rule (§7.3) is now an explicit output of the sweep: soft edges, per level, inside before ring. Two further sharpenings from this exchange survived into the design: the analysis must run at *every* level (a roof garden ten floors up is a courtyard at its own level), and "interior before wall" must be per-level interleaving, since inner-face fixtures depend on the wall itself.

It is also true — and fine — that even a *violated* courtyard ordering is recoverable, **where the interior leaves room for a consumed staircase** (a free adjacent column; 2×2 to turn): climbing into and out of a finished courtyard costs blocks and time, not the build. That qualifier was missing from an earlier draft and matters — an interior too tight to climb out of cleanly (the 1×1 open-sky shaft is the extreme) has *no* residue-free exit, which is exactly why the sweep classifies such interiors as pockets under the bidirectional standard (§7.2) and hardens their edges. With that promotion, the taxonomy is honest: soft edges are soft because recovery exists, and geometries where recovery doesn't exist were never soft. Soft edge, honored always, with a bounded worst case behind it — and a hard edge wherever the worst case would be unbounded.

### 11.5 "A torch at course five of the wall becomes work attached to a region you abandoned at course two. Your aggregate checks fire at cut time and the torch wasn't work yet; your 'chains of dependencies keep work visible' induction is false — chains cross the cut."

This was a genuine hole in the first draft, and it is the reason the layer invariant exists — §6.1 tells the story at length, so here only the concessions: the reviewer agreed the invariant kills the scenario, and contributed two corrections we adopted — fixtures belong to their *support's* layer (avoiding a definitional circle with under-hung fixtures), and the gate must be slice-granular rather than fixed-radius (the corbel example).

### 11.6 "Per-level connected-region analysis over-connects: it misses seals that real player physics enforces. 'Conservative is safe' is claimed in the direction that is *unsafe* for you."

Conceded in full; the stepped-corridor example and the rule it forces (the seal test must use real movement physics, pessimistically) are now §7.2. This finding pinned down the exact sense in which the sweep must be conservative: over-detecting seals costs ordering flexibility; under-detecting them costs buildability. The two directions are not symmetric, and the first draft had them backwards.

### 11.7 "Your cleanability claim ('ascents always leave residue') is false — and false in your favor. Break the step you just left: ascending staircases self-consume."

Conceded happily; §8.2 is rewritten around it. This correction strengthens the escape guarantee from "descents are clean" to "everything is clean except riding a 1×1 pillar, which is never necessary," and it is what demotes every form of unroofed enclosure to a soft constraint. It also rescued a case the first draft's escape procedure outright failed: a worksite recessed under an overhang, which no fall can reach — now reachable by consumed staircase from below. (A later review found the staircase itself needed its placement geometry spelled out — see 11.14.)

### 11.8 "If every non-sealing cut is recoverable by a staircase, then your 'stranding invariant' forbids nothing that the seal edges don't already forbid. You've built an elaborate exact data structure to enforce a constraint that no longer carries the build's correctness — the draft under review called it 'exact or the disease returns,' which is now rhetoric."

The sharpest structural observation of the early reviews, and we accept it: the connectivity structure is **not** the completeness mechanism — the static layer is. §9 now states its real three jobs (keep the superposition claims true; price abandonments before making them; announce splits with summaries attached). All three remain per-candidate, high-frequency queries with no cheap substitute (§9 explains why flood-fill can't provide them), so the structure stays — with an honest job description. The practical difference between a "cost oracle" and a "correctness oracle" here is small in code and large in proofs: failures of the former cost blocks, and the proofs in §6–§7 never cite it.

### 11.9 "Your complexity claims hide constants: do/undo speculation has no per-operation bound, attachment updates fan out over reach-sized neighborhoods, and you never say when a deferred candidate gets re-examined."

Owned, with one design answer and one risk acknowledgment. The design answer: deferred candidates are parked against the blocking area and re-armed by that area's summary-change events (which the structure emits anyway); nothing polls, nothing re-scans. The risk acknowledgment: per-placement constants (a placement touches a few dozen surface edges; a summary update touches a reach-sized neighborhood) are real and measured in the hundreds-to-thousands of elementary operations. That is an engineering margin question — §14.4 — not an asymptotic one; the per-action cost grows only logarithmically with build size, which is the property that matters at two million blocks. (This finding is also why §3 and §9 say "a few hundred" and not the flattering "a few dozen" an earlier draft used.)

### 11.10 "The built result is not the schematic: structural scaffolding stays. You define the deviation away by calling it 'part of the schematic.'"

Fair. The honest statement: with no block-breaking (A3), a floating island ships with its support column; the planner's output is *schematic plus declared permanent supports*, and the user is told exactly what was added and where. Most support blocks are only needed at placement time (most blocks don't fall when their neighbor is removed), so a post-build removal pass — walking the supports in reverse with the same movement machinery — is mechanically plausible *future* work; it is out of scope for v1 and noted in the decision log as a choice, not a necessity.

### 11.11 "Your validator can't independently check the plan: 'the player is in this area' steps require synthesizing a stance to verify a placement, which is the same unsolved problem the planner has."

The validator may be slow, but it may not be naive — a later review (of this draft) correctly attacked the original answer's arithmetic, so here is the repaired version. For each placement, candidate stances are bounded by *reach*, not by the claimed area: only standing cells within ~5 blocks of the target can possibly work, a few hundred cells, each brute-forced against the real raytracer. The area claims themselves are checked incrementally by the validator's own (simple, slow, obviously-correct) region tracking, not by re-flooding the world per step. *Because* the stance check is exhaustive within reach, a validator failure is unambiguous: the plan is wrong, not the checker. Independence is preserved precisely by refusing to make the validator clever — only bounded.

### 11.12 *(raised against this draft)* "Your layer invariant gates one level down, so it does not imply your open-sky lemma. A canopy two levels up, with a one-block air gap, is gated by nothing — and it permanently kills an upward-facing piston below it, with no seal, no A5 violation, and no invariant firing. Your 'only seals and underside work are fatal' endorsement is false."

The most serious finding against this draft, and conceded in full: an earlier formalization gated each slice only on the slices one level below, and the counterexample is exactly right — the gap layer is air, nothing gates, the canopy roofs the pending piston, and the required stance (eyes more than two blocks above the piston cell's bottom) does not exist in the finished shape at all, scaffold or no scaffold. The repair is in §6.1: the gate reaches **two levels down** — the player's headroom — so the canopy at Y+2 gates on level Y, and the counterexample's only legal order is the correct one (platform top, piston included, before canopy). A first repair attempt gated on *everything* below the footprint, all the way down; the author rejected it as overkill, and rightly: once two clear levels separate the work, the player fits between, every stance survives (§6.1's arithmetic), and shadow-first ordering would buy no safety while costing climb-down, climb-back-up scaffold trips. The adopted principle: **vertical independence = the player fits between.** The reviewer's deeper framing is still worth preserving verbatim: *the invariants quantify over adjacent layers and walkable regions, and the geometry that hurts them lives in the seams — one-block gaps and constrained-height stances — that neither layer adjacency nor passable-region sweeps can see.* The two-level gate exists because of that sentence.

### 11.13 *(raised against this draft)* "H1 says regions with pending work 'remain reachable from outside,' but your own canonical castle generates a plan where the pending inner-face dispenser is reachable only by climbing a scaffold inside the ring. A validator implementing H1 literally would reject correct plans; implementing it loosely makes it vacuous."

Conceded: H1 equivocated on "reachable." It is now stated (§8.3) as exactly what it can promise — **never sealed** — with the climb explicitly acknowledged as the cost-tier reality and the example embedded in the statement itself. The §13 validation property is worded against the hard version ("never sealed"), which is checkable and non-vacuous; walk-cost regressions are the cost suite's job, not a correctness property.

### 11.14 *(raised against this draft)* "Your consumed ascending staircase cannot even be placed in open air — successive steps touch only diagonally, and blocks must be placed against faces. 'A staircase fits anywhere a pillar fits, given one extra cell of room' was asserted, not constructed."

Conceded; §8.2 now gives the construction and its true cost: along a wall, one placement per step (placed against the wall face); in open ground, two placements per step (side block at your own level against your support, then its cap), all recovered on the way. The shape of the guarantee is unchanged — residue-free ascent exists wherever there is a free adjacent column — but the cost is double what the earlier text implied, and the earlier comparison to pillars is replaced by the honest one. A fair meta-point from the reviewer stands: a correction adopted *from* review (11.7) deserved the same scrutiny as the error it replaced.

### 11.15 *(raised against this draft)* "Your glossary's 'slice' is not what the code computes — Tarjan components can be finer than spatial chunks (one-way placeable chains split), and your corbel argument is a connectivity argument that breaks under the finer definition."

Conceded and folded into §6.1: the scheduling slice is now defined as the spatially connected union of same-level dependency components, with the distinction stated rather than blurred. The corbel closure argument is restored by construction — it is precisely *why* the scheduling unit must be the spatial chunk.

### 11.16 *(fourth review)* "'Blocks are only added, so every possible seal is visible in the finished schematic' is false under your own physics-grade passability: added blocks create floors, steps, and bridges, so player-passability can *increase* mid-build. A high opening served by a later stair reads 'open' in the final shape while a mid-build moment is sealed."

Conceded as stated, and the repair sharpened the sweep's *standard* rather than the schedule (§7.2): the monotone argument never held for walking — it holds for the movement repertoire's **room-based** passability, under which the future stair is irrelevant (a consumed staircase already climbs whatever the stair climbs, at cost, today) and the only binding facts — roofs, hole sizes, ascent room — are free-space predicates that additions can only shrink. Walk-unreachability that a later stair would cure is a climb, the cost tier, not a seal; H1's "never sealed" was already the repertoire-grade claim (§11.13). What the finding forced is that the standard be *declared*: the sweep judges repertoire-passability, pessimistically, and judging anything weaker would be unsound — in both directions, since plain walking is simultaneously too strong (it calls climbable courtyards sealed) and non-monotone (it misses nothing today that exists tomorrow, the reviewer's stair).

### 11.17 *(fourth review)* "Your completeness induction cites 'stance-over-air patched by scaffold steps,' but §14.1 calls detecting those cases an open problem. Without a proved construction for legal, cleanable stance scaffolds, the open-sky lemma proves sight lines, not placeability."

Half conceded. The two halves were entangled and are now separated (§6.2, §14.1). *Existence* of the stance scaffold has a construction sketch resting entirely on machinery already proved — the gate clears the stance's headroom and sight line, the gate completes-or-frees its floor, A4 carries the ephemeral block, and the scaffold grows as a bridge from the slice's own support, consumed on the walk back. *Detection* is the engineering item. What is honestly conceded: the sketch covers the stance sets the proofs use and has not been exhaustively checked against every orientation-constrained placement rule; it is the design's largest unproved lemma, and §6.3's induction now says so at the step that uses it. The mitigation is structural, not hopeful: synthesis runs at plan time, so a geometry that defeats the sketch rejects the schematic loudly — the A5 tier — and never strands a player against a claim the plan asserted.

### 11.18 *(fourth review)* "Invisible movement scaffolding is physically visible to the world: it consumes air, kills headroom, blocks stances, merges areas, can close a last opening — and the rules preventing this are asserted, never integrated into the proof, especially for retained scaffolds kept until last use."

Conceded, and the integration now exists as the **physical-truth contract** (§8.4). The key observation that makes it cheap: invisibility fails in only one direction. A scaffold's *creations* (its standable top, new routes) are harmlessly missing from books that only err conservative — merging needed no fence at all, since an under-connected book falsifies no recorded claim, it only misprices. Its *destructions* (head-room, jump clearance, occupied stance cells) are the danger, and a block's physical influence on the surface is a fixed local window — so every scaffold placement is checked against the books in constant size, and symmetrically, every durable placement is checked against the small set of live scaffold cells, with conflicts resolved by scheduling the scaffold's break first. Bridges and consumed staircases pass trivially (they live inside one bracketed move); the contract has teeth exactly where the reviewer aimed — retained scaffolds and pads — whose §8.3 forms are now stated as sufficient conditions of a general rule rather than as the rule itself.

### 11.19 Withdrawn objections, recorded so they stay withdrawn

- *"Inside/outside might not be well-orderable at a junction"* — it is; walled regions at a level nest like rings, which always admit an inside-first order; probed with crossing walls, spirals, shared-wall figure-eights (§7.3).
- *"Within-layer fills can deadlock on facing-constrained blocks"* — checked against the placement-rule code; stances exist or stance scaffolding covers it (§6.2).
- *"Escape can't recover from pits/spires"* — it can, with consumed staircases (§8.3), at bounded cost and zero residue.

---

## 12. What this strategy cannot build (and what it would take)

Stated plainly, because pretending otherwise is how the old builder got its reputation:

- **Anything worked from below** (A5): underside mounts (hanging lanterns, chains, bells, ceiling levers/torches/buttons) and player-below orientations (downward pistons, downward dispensers). Detected in P1; reject or skip-with-warning.
- **Anything inside a pocket too small to enter** that cannot be finished through its closing hole from above — degenerate cases of A5's logic. (With §7.2's bidirectional standard this includes open-sky shafts: inner-wall work that cannot be placed from the rim looking down.)
- **Lava, water features, and anything whose placement has side effects** — out of scope for the macro planner; the micro/execution layer may grow support case by case.

Low-clearance geometry (the §11.12 canopy) is deliberately *not* on this list: it is buildable, in the right order, and the two-level layer invariant produces that order. The list above is what no order can save.

What relaxing A5 would take, for the record (we are not doing this now): a "finish from inside" maneuver — enter a pocket through a hole left in its roof, place the under-mounted work from inside, exit by consumed staircase (needs a 2×2 floor to turn on), seal the hole from on top. It is a planned, bounded maneuver, not a search — but it adds a player-inside-a-pocket regime that every invariant in §6–§8 currently assumes away, so the price is re-proving those sections, not just writing code. A one-cell-wide dead-end shaft with a ceiling fixture remains impossible even then; that part of A5 is not ours to relax — no placement-only strategy can do it.

---

## 13. Validation strategy

**Build the validator before the planner.** A dumb, slow, exhaustive replayer (P7): walk the plan step by step against full `PlayerPhysics`; check every movement is traversable, every placement has a stance (brute-forced within reach of the target, against the real raytracer — see §11.11), every scaffold break is reachable, every invariant of §6–§8 holds at every step; at the end, check the world equals schematic-plus-declared-supports exactly, with zero movement-scaffold residue. Every design mistake in P4–P6 then becomes a failing test instead of a stuck bot.

Property-fuzz targets (the style of `NavigableSurfaceTest.fillSurfaceInOrderMaintainingConnection` is the template):

- Layer invariant: no placement ever occurs within two levels above unfinished schematic content inside its dilated footprint.
- No late orphans: at every step, no pending work sits below the working layer of its region.
- Openness (H1): no region with pending work is ever sealed — sealed in §7.2's repertoire sense; walk-unreachability with a climbable route is cost, not a violation — checked at every step.
- Seal ordering: randomized pocket-bearing schematics; interiors complete before caps close.
- Cleanup: terminal world exact; residue zero; no coordinate ever receives a second scaffold placement (§8.2's one-shot rule); no live scaffold cell ever intersects the books-update window of a durable placement (§8.4's physical-truth contract).
- Policy compliance *(regression tier: violations cost blocks, not builds — but the planner promises them)*: courtyard soft edges honored (inside before ring, per level); the player's area never splits while a candidate not yet observed to split was available — the penalty certificate (§9.5) — and the recorded side has pending work; every time-travel insertion matches the §8.3 pad form.
- The connectivity bookkeeping agrees with brute-force recomputation on randomized small worlds (the structure itself is already heavily fuzzed: `ConnGraphFuzzTest`, `RedBlackNodeFuzzTest`).

---

## 14. Open problems

What remains genuinely unsolved, ranked by how much thinking (vs. typing) is left. The list is shorter than it was; review moved several former members into §6–§8 as solved.

1. **Stance synthesis: coverage and detection.** The open-sky lemma guarantees a *sight line*, not a *floor*. Placements whose every legal standing cell is over air (roof eaves, work beside deep overhangs) need a stance-scaffold step — sometimes a short consumed staircase — scheduled in the plan. Two halves remain. *Coverage:* §6.2's existence sketch (gate-protected stance cell, bridge grown from the slice's own support, consumed on the walk back) covers the stance sets the proofs use; turning it into a checked enumeration over the orientation-constrained placement rules (`BlockStatePlacementOption`) is the design's largest outstanding proof obligation — §6.3's induction cites it by name. *Detection:* recognizing the need takes placement-rule geometry (`BlockStatePlacementOption`, `PlayerReachSphere`) evaluated against "what is standable at that moment"; the detector may over-trigger (a wasted scaffold block) but must never under-trigger. Both halves run at plan time, so every failure here is a loud schematic rejection, never a stranded player.
2. **The scaffold-count bound.** Plan length n is well-defined (the one-shot rule) but not bounded against schematic size: "scaffold placements = O(schematic blocks)" is a conjecture resting on consumption-pays-as-it-travels, retention amortizing repeated routes, and interior-first making tight-space visits single (§8.2). Either find the adversarial schematic that forces super-linear scaffolding or prove it can't exist. Stakes: planning time and block budget on pathological inputs — never correctness.
3. **Side-aware cost summaries.** When a split is coming, "which side should the player be on" wants the work summaries to know not just *where* work is but *from which side it is placeable* (a north-facing stair is work for the north side). Pure cost — wrong answers mean climbs, not failures — but it is the difference between elegant and embarrassing plans. Candidate mechanism: a second connectivity instance over the intended-but-unplaced blocks themselves (the "ghost graph"), tracking which frontier each pending cluster is anchored to. Unvalidated.
4. **Constants engineering.** Per-placement surface updates (~dozens of edge operations), summary fan-out (reach-sized neighborhoods), do/undo speculation costs, event-driven re-arming. Nothing here threatens the asymptotics; all of it threatens the difference between "plans a 2M-block build in seconds" and "in hours." Measure early, against the P7 validator's step counts.
5. **Inventory and recovery.** 36 slots vs. large palettes; restock trips as plan steps (P6 chunking); shulkers/ender chests; resuming after deviation (creeper knock-off) by diffing the world against the plan and re-entering the greedy at the recomputed frontier. The blocks-only-added property makes resume-by-diff plausible; none of it is designed.
6. **The heuristic suite.** Slice tiebreaks, pad siting, serpentine fill orders, time-travel profitability, walk-distance shaping. Infinite polish, zero correctness load — by construction, and that's the whole point.

---

## 15. Decision log

Alternatives rejected, with reasons — so the temptations don't recur. Entries marked ⊕ were added or reversed by adversarial review.

- **Best-first search over (player position × world fingerprint).** Exponential; cost functions unwritable because the abstraction was wrong. Survives only as the micro-executor's bounded local stance search.
- **Flood-fill/BFS instead of maintained connectivity.** The load-bearing queries (work counts on a side; split announcements) have no early exit and cost a region-walk per check; the cost lands exactly on interesting builds at interesting moments (§9).
- **Permanent movement scaffolding.** Replaced by ephemeral + the consumption repertoire (§8.2); permanence survives only for structural supports (and see §11.10 for the honesty about those).
- **Runtime enclosure veto ("you can't place that, it would seal the interior").** Wrong level of abstraction: a block-time check whose only remedy is slice-level replanning. Seal constraints are static edges from P4. A debug assertion may remain; a control mechanism may not.
- **Single-snapshot 2D enclosure analysis at branch time.** Misses roof-seals (they happen levels later) and overhang pockets (no footprint at the baseline). Replaced by the full bottom-up sweep (§7).
- **Modeling one-way drops as walkable-surface connections.** An asymmetric "connected" strands players; one-way moves belong to the escape procedure, not the connectivity model (§8.4).
- **Unrestricted time-travel insertions.** Verifying an arbitrary retroactive edit means replaying every intervening step against a past surface that no longer exists to query — O(plan) per pad, the quadratic shape again. Replaced by two fences (§8.3): navigation scaffolding is invisible to the bookkeeping (§8.4), so no insertion can falsify a recorded claim, and the pad form keeps the physical surface true. Zero replay.
- **Navigation scaffolding as surface vertices.** Rejected: every ephemeral walk-on block would become a potential claim-changer, and retroactive insertion unverifiable. A scaffold block joins the bookkeeping only if something is placed against it, or it is permanent (§8.4).
- **The dilation radius as a tuning knob.** Retired: the box is declared — x±2, z±2, y−2…y−1 — derived from headroom, climb clearance, and the stance set the proofs use, with a stopping argument for why it ends at two (§6.1). A knob invites setting it to 1, and 1 loses staircases.
- **Complexity counted over schematic blocks only.** Quietly excluded the plan's own movement steps. Restated: n counts schematic plus scaffold placements, made well-defined by the one-shot scaffold rule — no coordinate ever receives a second scaffold placement (§3, §8.2).
- **Literal split-last ("prove every remaining placement disconnects").** A universal over the frontier — not provable in log time from a min summary, and never needed for correctness. Replaced by the penalty summary's observed version, "never split while a candidate not yet observed to split remains," with the certificate read off the root (§9.5).
- ⊕ **The "exchange argument" as the completeness foundation** ("deferring work never destroys feasibility except at seals"). False as stated — stance destruction is real (§11.2, §11.3, §11.12). Replaced by the layer invariant + open-sky lemma (§6), from which the true version is *derived*.
- ⊕ **Adjacent-level gating** (a slice waits only for the level directly beneath it). Defeated by the canopy-over-a-gap counterexample (§11.12).
- ⊕ **Full-shadow gating** (a slice waits for everything anywhere beneath it) — the first repair for the above, rejected as overkill: once two clear levels separate the work, the player fits between and every stance survives, so shadow-first ordering buys no safety and costs climb-down/climb-up scaffold trips. The rule is two levels — the player's headroom (§6.1).
- ⊕ **"Ascents always leave residue."** False; ascending staircases self-consume (§11.7) — at one placement per step along walls, two in open ground (§11.14).
- ⊕ **Fixed metric margin (1–2 blocks) for the layer invariant's "beneath."** Defeated by chained protrusions (corbels); the connected slice is the correct closure (§6.1). The margin survives demoted, as the *generator*: per-block proximity edges at that radius, lifted to whole slices — the lift is what the bare margin was missing (§6.1, the local form).
- ⊕ **Fixtures gated by the cell they occupy.** Circular against under-hung fixtures; fixtures belong to their support's layer (§6.1).
- ⊕ **"The stranding check is the correctness lynchpin."** Demoted: completeness is static; the connectivity machinery keeps the plan true and cheap (§9, §11.8).
- ⊕ **Level-by-level free-cell connectivity as the seal test.** Under-detects seals (stepped corridor, §7.2); the test must be physics-grade and pessimistic.
- ⊕ **"Slice = what Tarjan computes," verbatim.** Dependency components can be finer than spatial chunks; the scheduling unit is the spatially connected union (§11.15).
- ⊕ **H1 as plain walkable reachability.** Equivocated; restated as "never sealed," with climbs acknowledged as cost (§11.13).
- ⊕ **Ceiling-mounted and player-below work.** Admitted as a general failure of the strategy (A5, §11.3, §12) — the same failure as the downward piston, not a patchable edge case.
- ⊕ **Walking-passability as the seal sweep's standard** (with "blocks are only added, so seals are monotone" as the justification). False for walking — added blocks create floors and steps, so walk-reachability can grow mid-build (a later stair reaches a high opening). The monotone theorem holds for the repertoire's room-based passability — roofs, holes, and ascent room only ever shrink — and that is now the declared standard (§7.2, §11.16).

---

## 16. Glossary

Plain-language definitions; bold marks the term as used in this document.

- **Attachment / fixture** — a block with no collision box that mounts on another block: torches, levers, buttons. Fused to its supporting block: placed in the same layer-step as the support, belongs to the support's layer. (Not to be confused with the per-area **summary** below.)
- **Baseline** — a low finished surface the player returns to between branches of the build; the reference point for "go do the other tower now." Baselines nest (a courtyard interior tops out into the ground around it); the return procedure targets the innermost one with pending work (§9.5).
- **Blip** — 1/16 of a block; the fixed-point unit for player height and costs (`Blip.java`).
- **Cap / capping event** — the placements that close a pocket's roof; in the enclosure sweep, the moment a free-space region loses its last player-passable connection to the outside (see §7.2 — capping always happens from on top).
- **Combiner** — the rule that merges two summaries into one (e.g., min by Y); choosing the combiner chooses the build-order policy (§9.5).
- **Consumed staircase** — a temporary staircase broken step-by-step by the player walking it (in either direction), leaving nothing behind. One placement per step along a wall, two per step in open ground (§8.2).
- **Corbel** — masonry term for a block course protruding sideways from a wall; used here as the canonical chained-protrusion example (§6.1).
- **Courtyard** — a floor region ringed by walls too tall to jump but open to the sky, with room inside for a residue-free ascent; interiors too tight for that are pockets instead (§7.3). Soft ordering: inside before ring, per level.
- **Dilated footprint** — a slice's plan-view outline, fattened by two cells (the declared lateral radius, §6.1) so that slight overhangs are still gated by what they shadow.
- **Dynamic connectivity structure** — a data structure answering "can the player walk from here to there, right now?" with cheap updates as the surface changes; the core of §9 (`NavigableSurface`, `ConnGraph`).
- **Euler tour tree (ET-tree)** — the balanced tree inside the connectivity structure that stores the cells of one walkable area; the thing summaries attach to (§9.5).
- **Frontier** — the set of blocks placeable right now (support exists, layer invariant satisfied); gates open slice-by-slice, support arrives block-by-block (§9.6). "Below the frontier" means at a level lower than the working layer of the region in question.
- **Hard / soft edge** — an ordering constraint whose violation is fatal (hard: pocket seals) vs. merely expensive (soft: courtyards).
- **H1 / openness** — the guarantee that a region with pending work is never sealed (§8.3); named for citation from the validation suite (§13).
- **Landing pad** — a temporary scaffold block (or two, side by side) at the bottom of a planned fall: always a same-level extension of a baseline's rim over air, inserted retroactively under the strict form of §8.3, invisible to the connectivity bookkeeping (§8.4), broken after stepping off.
- **Layer invariant** — §6.1: a slice waits until every slice one or two levels beneath its dilated footprint, fixtures included, is complete — two levels being the player's headroom.
- **Micro-executor** — the execution-time component that turns "place these blocks from somewhere in this area" into stances, aims, and clicks; allowed a tiny bounded search; carries no responsibility for plan completeness.
- **Open-sky lemma** — §6.2: while a slice is being worked, the two levels above its footprint are clear — all the sky the player ever needs — so every block in it can be seen and placed from beside or above.
- **Penalty** — a deferral count carried per pending block in the summaries; the combiner is lexicographic min by (penalty, then Y). A root suggestion already carrying penalty ≥ 1 is a constant-time certificate that every available placement has been observed to split (§9.5).
- **Physical-truth contract** — the rule that a movement-scaffold block, invisible to the books, may never falsify a standability or connection the books assert; checked in a constant-size window at the scaffold's placement and at every durable placement near a live scaffold cell (§8.4).
- **Plan validity** — the property that every claim in the plan ("player is in this area," "this face is visible from there") is true when its step is reached. Guarded by the bookkeeping machine (§9).
- **Pocket** — an air region of the finished build that a player cannot enter from outside *and leave again* (bidirectional, §8.4) — including open-sky shafts too tight to climb out of. Hard ordering: interior before cap (§7.2).
- **Proximity edges** — the layer invariant's local form (§6.1): per-block ordering edges into the declared box x±2, z±2, y−2…y−1, lifted to slice granularity. Over-approximating costs lockstep layers; under-approximating breaks the open-sky guarantee invisibly.
- **Residue** — scaffold blocks left behind after the build completes. The movement repertoire is designed so that planned residue is zero (§8).
- **Schematic** — the blueprint: the exact set of blocks, by position and type, that the user wants built.
- **Slice** — a connected chunk of same-level schematic blocks; the unit of scheduling and of the layer invariant. Formed by grouping the placement-dependency components (Tarjan, P2) that touch at a level; the dependency components themselves can be finer (§11.15).
- **Stance** — a standing position plus eye position from which a particular placement can be made (reach, sight line, facing all satisfied).
- **Stranding** — leaving pending work in a place the player can no longer cheaply (or at all) get to. The layer invariant prevents the fatal version; the cost oracle prevents the embarrassing version.
- **Structural scaffolding** — permanent support blocks added in preprocessing (P3) so every part of the schematic is reachable bottom-up; becomes part of the schematic.
- **Summary** — a small value attached to every node of an area's tree and merged upward by a combiner, so the root automatically holds it for the whole area (§9.5): work counts, the next block to place, the lowest pending level. The literature calls these augmentations or attachments; `CountingSurface` demonstrates the mechanism.
- **Superposition** — tracking the player as "somewhere in this connected walkable area" instead of exact coordinates (§3).
- **Time travel** — inserting a step (usually a landing-pad placement) at an earlier point in the not-yet-executed plan. Legal only in the claim-neutral pad form of §8.3. An optimization, never a correctness mechanism.
- **Topped out** — the player's area's pending-work count reaching zero: everything completable from there is complete, and the return procedure fires (§9.5). A signal, never an error.
- **Working layer / working course** — the layer currently receiving blocks; the two levels above it (within its footprint) are guaranteed clear by the layer invariant.
