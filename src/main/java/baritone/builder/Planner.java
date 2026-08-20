/*
 * This file is part of Baritone.
 *
 * Baritone is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * Baritone is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with Baritone.  If not, see <https://www.gnu.org/licenses/>.
 */

package baritone.builder;

import baritone.api.utils.BetterBlockPos;

import java.util.*;
import java.util.function.Predicate;

/**
 * The greedy planner of plan_pseudocode.txt: repeatedly place the nearest minimum-penalty work, deferring splitters
 * under the penalty regime (a 2-splitter waits until nothing better remains; a 3-splitter parks with a deadness
 * subscription and is woken by {@link Navmesh#commit}'s probes), and servicing abandoned work by returning to the
 * highest imprinted work remaining, anywhere on the mesh ({@link Navmesh#highestImprintedWork}) - highest-Y first, so
 * every return is a descent, landing low and walking up when the work itself sits above the launch roof.
 * <p>
 * This is the v0 cut: placeability is gated by {@link SliceManager} (the G-1 dilated gate box, single bottom slice,
 * and the G-4 peel order - interiors drain before the ring that would seal them)
 * plus a support-face frontier within the unlocked slices, seeded at each proximity unlock by the freed blocks in
 * direct contact with the just-completed slice ({@link #handleProximityUnlock} - the connection is forced from where
 * the player already stands, no reachability scoring) and advanced by each placement. A proximity slice with no
 * direct contact gets the pillar its diagonal gate-box contact dictates ({@link #offerDiagonalPillars}); a peel slice with
 * no imprintable stance runs the pillar search ({@link #scaffoldOnto}); bridging to disconnected footholds stays out
 * of scope and fails loudly.
 */
public class Planner {

    /**
     * One event of the finished plan. The player's position is implied by the preceding WALK_TO/RETURN_MANEUVER_TO.
     */
    public static final class PlanStep {

        public enum Type {
            /**
             * Walk within the current component to {@link #pos} (a stance).
             */
            WALK_TO,
            /**
             * Place a block at {@link #pos}, standing at the last walked-to stance; the player ends atop the block.
             */
            PLACE_AT,
            /**
             * Jump-place a transient scaffold block at {@link #pos}, the player's own feet; the player ends atop it.
             */
            PLACE_SCAFFOLD_AT,
            /**
             * The transient scaffold block at {@link #pos} stops existing. The cell leaves the navmesh immediately, so
             * no later route may claim it as footing; the physical break is deferred to whenever the player's body next
             * contacts the cell, which is always from a cardinally adjacent cell and therefore always in reach.
             */
            UNSCAFFOLD_AT,
            /**
             * The §8.5 return maneuver: leave this component and descend onto the reunion cell {@link #pos}.
             */
            RETURN_MANEUVER_TO,
        }

        public final Type type;
        public final BetterBlockPos pos;
        // RETURN_MANEUVER_TO only: the reunion is a jump-place work whose own (y,y+1) plane is NOT guaranteed clear, so
        // the maneuver travels the work's guaranteed-open (y+1,y+2) plane instead and drops its last block one level
        // down onto pos - the player ends standing at pos, ready to place the work. False = the flat (y,y+1) return.
        public final boolean descendOntoWork;
        // PLACE_AT / PLACE_SCAFFOLD_AT only: the superposition's honest feet level at this placement - the highest
        // plane the player is entitled to claim, max(the escape guarantee, the approach of the highest owed work).
        // The escape stance is walkable now; the highest owed work is attainable by the descent invariant (loop-top
        // check): descend to its component's landing and climb by connectivity. The conformance trace carries this so
        // the Lean checker judges its positional side-conditions at the superposition's level instead of modeling
        // feet as last-completed-slice + 1 (the player-Y delta axis, PLAN 13).
        public final int feetHint;
        // PLACE_AT / PLACE_SCAFFOLD_AT only: the witness chain that makes feetHint a verified fact rather than a
        // declaration - the Lean movement pass re-checks every link against the built world at this instant. Every
        // level claim is a (stance, bonus) pair, bonus in {0,1}: jumping and placing a block at your own feet (the
        // scaffold move, or the pending jump tip itself) stands you exactly one higher, so the bonus is always
        // physically available at a standable stance. Mode 1 (direct): {1, wx, wy, wz, j} - the stance W is
        // walk-reachable from the player right now, and feetHint = W.y + j. Mode 2 (maneuver):
        // {2, bx, by, bz, bj, cx, cy, cz, cf, wx, wy, wz, j} - walk to the exit stance B, whose plane at B.y + bj is
        // flat-open to the exterior; descend outside; enter at the landing C's corridor (level C.y + cf, at or below
        // the exit level, flat-open to the exterior); climb from C to W by walk connectivity.
        public final int[] escapeCert;
        // PLACE_AT / PLACE_SCAFFOLD_AT only: the escape guarantee at this placement - the stance the planner
        // maintains walkable and the plane its flat corridor covers. Emitted so the conformance checker's anchored
        // no-strand guard can judge COUNTERFACTUAL placements with Java's own escapeAfter rule: a candidate perch
        // retains this plane only while the stance stays climb-reachable from it, and re-bases to the perch's own
        // plane when the placement severs it (imagineDescentThreatIfPlacedAt's arithmetic). Verified by the
        // movement pass: the stance is standable and its corridor at escapeYAt is flat-open to the exterior.
        public final BetterBlockPos escapeStanceAt;
        public final int escapeYAt;
        // Pillar commitments made synchronously after this physical step. They are trace metadata,
        // not additional plan actions: PlanValidator dumps them at their true selection instant so
        // the Lean replay need not guess a historical scaffoldOnto choice from a later navmesh.
        public final List<PillarChoice> pillarChoicesAfter = new ArrayList<>();
        // Pillar commitments DROPPED synchronously after this step, same metadata role: a burst runs one
        // column and un-commits every other column rooted at the same base, and a replay that never hears
        // about that goes on believing the dropped column still locks the slice it was reaching for.
        public final List<PillarChoice> pillarAbandonsAfter = new ArrayList<>();

        PlanStep(Type type, BetterBlockPos pos) {
            this(type, pos, false, 0, null, null, 0);
        }

        PlanStep(Type type, BetterBlockPos pos, boolean descendOntoWork) {
            this(type, pos, descendOntoWork, 0, null, null, 0);
        }

        PlanStep(Type type, BetterBlockPos pos, int feetHint, int[] escapeCert, BetterBlockPos escapeStanceAt, int escapeYAt) {
            this(type, pos, false, feetHint, escapeCert, escapeStanceAt, escapeYAt);
        }

        private PlanStep(Type type, BetterBlockPos pos, boolean descendOntoWork, int feetHint, int[] escapeCert, BetterBlockPos escapeStanceAt, int escapeYAt) {
            this.type = type;
            this.pos = pos;
            this.descendOntoWork = descendOntoWork;
            this.feetHint = feetHint;
            this.escapeCert = escapeCert;
            this.escapeStanceAt = escapeStanceAt;
            this.escapeYAt = escapeYAt;
        }

        @Override
        public String toString() {
            return type + " " + pos + (descendOntoWork ? " (descend-onto)" : "");
        }
    }

    /**
     * One historical scaffold selection. {@code cells} is bottom-up and names the exact
     * {@code Shape.cells target} Java committed, before any of those cells is placed.
     */
    public static final class PillarChoice {
        public final BetterBlockPos target;
        public final String shape;
        public final List<BetterBlockPos> cells;
        public final boolean forced;

        PillarChoice(BetterBlockPos target, String shape, BetterBlockPos[] cells, boolean forced) {
            this.target = target;
            this.shape = shape;
            this.cells = Collections.unmodifiableList(Arrays.asList(cells.clone()));
            this.forced = forced;
        }
    }

    static final boolean TRACE = Boolean.getBoolean("planTrace"); // debug: -DplanTrace=true dumps the placement/defer/return schedule
    static final String UNLOCK_AUDIT = System.getProperty("builder.unlockAudit"); // experiment: census of unlock levels vs the completing placement's level
    // Witness mining: -Dbuilder.tripwire=<name> turns the named interesting-but-handled state into a throw, so
    // PlannerFuzzTest finds AND MINIMIZES a world exhibiting it. Names: pen0-strand (the descent guard fires on a
    // penalty-0 placement), guard-preempt (the guard's connected arm fires), guard-return (the guard's return arm
    // fires), rebase (a placement severs the escape guarantee and re-bases it).
    static final String TRIPWIRE = System.getProperty("builder.tripwire");

    private static boolean tripwire(String name) {
        return name.equals(TRIPWIRE);
    }

    private final Navmesh navmesh;
    private final Set<BetterBlockPos> schematic;
    private final SliceManager sliceManager;
    private final Map<BetterBlockPos, Work> registered = new LinkedHashMap<>(); // schematic blocks turned into Work (unlocked slices' support frontier)
    // The live pillar registry behind the bundled placement ({@link #placePillarBundle}). pillarsByBase is what the
    // bundle walks: selecting a pillar's BASE expands into the whole chain plus one block of every slice rooted there.
    // pillarByCell covers every cell, so an upper cell surfacing as a standalone selection is caught and named.
    private final Map<BetterBlockPos, PillarChoice> pillarByCell = new HashMap<>();
    private final Map<BetterBlockPos, List<PillarChoice>> pillarsByBase = new LinkedHashMap<>();
    // The menu handle of each committed base whose bundle can be run right now ({@link #refreshPillarHandles}): the
    // one Work a pillar puts on the menu. A base with no runnable column is STAGED - committed, but off the menu until
    // the schematic slice or reservation it waits on clears - and holds no handle in the meantime.
    private final Map<BetterBlockPos, Work> pillarHandles = new HashMap<>();
    // Non-null exactly while a pillar bundle is running. A peel release handled mid-bundle registers and imprints as
    // usual, but if it turns out to need A PILLAR SEARCH of its own, that waits here until the chain has vanished: the
    // search RANKS bases by reachability and reads the world the pillar will be built in, and with a chain still up it
    // reads a floor that is about to disappear or claims cells that chain still owns. Only the peel search defers - a
    // PROXIMITY pillar is forced from the cell the player is standing on this instant, and that instant is now.
    private List<SliceManager.Unlock> deferredPillars;
    // Forced (proximity) pillar bases committed by the unlock batch currently being admitted, checked live once the
    // whole batch is in - see handleProximityUnlock.
    private final List<BetterBlockPos> forcedBases = new ArrayList<>();
    private boolean admittingUnlocks; // admitUnlocks recurses; only the outermost call closes the batch
    private final Set<BetterBlockPos> placed = new LinkedHashSet<>();
    private final List<PlanStep> plan = new ArrayList<>();
    private int testOnlyParkedCount; // how many times the gauntlet parked a 3-splitter (any kind of work)
    // Non-null only in tests. This deliberately scans the component and ignores every
    // ordering/cost hint so the black-box menu contract is exercised independently.
    private final Random testOnlyArbitraryChoices;
    // Non-null only in tests, and a much milder intervention than the above: the production loop runs in full -
    // every guard, the splitter gauntlet, the forced phase - and ONLY the nearest-work selection is replaced by a
    // uniformly random work satisfying the very same predicate. Randomizes exactly the distance tie-break, nothing else.
    private final Random testOnlyRandomNearestWork;
    // The schematic's x/z bounds, the exit test of the audit's exterior flood. Immutable, so it is computed once here
    // instead of per flood - the flood runs per reunion work per step, and re-deriving it there made the audit O(n)
    // in the schematic on every single call.
    private final int[] testOnlyFloodBounds; // minX, maxX, minZ, maxZ - null outside the black-box audit
    // the player's superposition (Rule C-1) tracked by a representative: the most recent exact cell the player stood
    // on - easier than holding a handle into a slippery navmesh forest that itself changes constantly. any cell of the
    // component serves; the nearest-X queries just need a from-vertex.
    private BetterBlockPos playerSuperposition;
    private final BetterBlockPos start; // the open ground-margin cell the player begins on - always a legal descent landing
    // The residency escape guarantee: a stance whose flat (y,y+1) body plane is KNOWN open to the exterior, so a
    // return maneuver may launch from it. Seeded by each return's arrival, raised to every perch at or above it (the
    // ambient invariant just verified that perch's plane), and re-based to the current perch when a placement severs
    // the old guarantee from the player. Placements strictly below the guarantee cannot seal its plane - a seal needs
    // a block in the plane's own two rows, and placing one raises the guarantee to the even higher perch atop it.
    // The residency escape guarantee pair. ABSENT (stance null, escapeY meaningless) exactly inside the
    // maneuver->placement window: a descend-onto arrival proves the corridor one above the ARRIVAL as a
    // post-placement fact, not a pre-placement escape, so the window carries no claim at all (the owner's
    // null-window ruling; probed behaviorally identical across the suite - 104,017 window loop-tops and
    // 103,157 window veto judgments with zero divergences). Any placement closes the window by seeding
    // the pair fresh at its perch.
    private BetterBlockPos escapeStance;
    private int escapeY;
    private final StringBuilder unlockAudit = UNLOCK_AUDIT == null ? null : new StringBuilder();
    private BetterBlockPos auditCurrentPlacement; // the placement whose completion transitively produced the unlocks being admitted

    public Planner(Navmesh navmesh, Set<BetterBlockPos> schematic, BetterBlockPos playerStart) {
        this(navmesh, schematic, playerStart, null, null);
    }

    static Planner testOnlyBlackBoxStrategy(Navmesh navmesh, Set<BetterBlockPos> schematic,
                                            BetterBlockPos playerStart, long seed) {
        return new Planner(navmesh, schematic, playerStart, new Random(seed), null);
    }

    static Planner testOnlyFuzzedNearestWork(Navmesh navmesh, Set<BetterBlockPos> schematic,
                                             BetterBlockPos playerStart, long seed) {
        return new Planner(navmesh, schematic, playerStart, null, new Random(seed));
    }

    private Planner(Navmesh navmesh, Set<BetterBlockPos> schematic, BetterBlockPos playerStart,
                    Random testOnlyArbitraryChoices, Random testOnlyRandomNearestWork) {
        this.navmesh = navmesh;
        this.schematic = new LinkedHashSet<>(schematic);
        this.sliceManager = new SliceManager(this.schematic); // rejects air-gapped or multi-bottomed schematics
        this.testOnlyArbitraryChoices = testOnlyArbitraryChoices;
        this.testOnlyRandomNearestWork = testOnlyRandomNearestWork;
        this.testOnlyFloodBounds = testOnlyArbitraryChoices == null ? null : xzBounds(this.schematic);
        this.playerSuperposition = playerStart;
        this.start = playerStart;
        this.escapeStance = playerStart; // the ground margin: open to the exterior by lim-margin
        this.escapeY = playerStart.y;
        if (!navmesh.canStand(playerStart)) {
            throw new IllegalArgumentException("player start " + playerStart + " is not standable");
        }
    }

    public List<PlanStep> testOnlyPlan() {
        return plan;
    }

    int testOnlyParkedCount() {
        return testOnlyParkedCount;
    }

    public List<PlanStep> solve() {
        for (BetterBlockPos block : schematic) {
            if (navmesh.hasBlock(block)) {
                throw new IllegalArgumentException("schematic block " + block + " is already solid in the terrain");
            }
        }
        for (BetterBlockPos block : sliceManager.initiallyUnlockedBlocks()) {
            // the bottommost slice must rest directly on the terrain (PLAN lim-margin: "the bottommost schematic block
            // sitting directly on the grass"). SliceManager's single-bottom check is terrain-blind - it only sees that
            // no *schematic* block gates this slice - so a slice floating one or more blocks above the floor still
            // passes it. Here, with the navmesh in hand, we reject it: a vertical gap between the ground and the first
            // course needs a structural scaffold column to reach the ground, which v0 does not have.
            if (!supportable(navmesh, block)) {
                throw new IllegalArgumentException("the bottommost slice does not rest on the terrain: " + block
                        + " has no solid face to place against at the start (floating above the floor; the gap down to"
                        + " the ground needs structural scaffolding, which v0 does not have)");
            }
            register(block);
        }
        while (true) {
            if (testOnlyArbitraryChoices != null) {
                auditBlackBoxMenu();
            }
            // Global escape sanity: the descent invariant, continuously and judged exactly as the return maneuver
            // will judge it ({@link Navmesh#descentThreat}). Whatever the schedule does next, the highest owed work
            // anywhere must keep a landing plane at or below the guaranteed escape. Fail at the first state that
            // breaks it, not at the return that trips over it.
            Work broken = escapeStance == null ? navmesh.descentThreat(playerSuperposition)
                    : navmesh.descentThreat(playerSuperposition, escapeY);
            if (broken != null) {
                throw new IllegalStateException((escapeStance == null
                        ? "inside the maneuver window (no escape guarantee)"
                        : "guaranteed escape " + escapeStance + " (level " + escapeY + ")")
                        + " covers no landing for the highest owed work " + broken.blockPos + " (stance "
                        + broken.playerStance + ") - the descent invariant broke");
            }
            Navmesh.SubtreeSummary area = navmesh.lookupRootNodeSummary(playerSuperposition);
            if (area == null || !area.hasWork()) {
                // this area is topped out. return to the highest work left anywhere, or finish.
                if (!returnToNextWork(area)) {
                    break;
                }
                continue;
            }
            int minPenalty = area.minPenalty;
            if (testOnlyArbitraryChoices == null && minPenalty > 1) {
                // Guarantee 1 (not_all_realThreeSplitters): while an area has work, it has a <=2-split work, and
                // <=2-split work sits at penalty <=1. The theorem covers this menu with bundle handles on it: a
                // handle enters it as its net block - one stance (the base), works counted by net block, blade = the
                // net block's blade, distinct blades by the frozen zone (lean/ThreeSplitters/README.md, "Pillar
                // bundles") - so the existence of a <=2-split work is proven for the mixed population, not only the
                // schematic one. What the theorem does NOT prove is this implementation's bookkeeping between states:
                // that every park recorded a genuine >=3 measurement of the work's CURRENT net block (a handle's net
                // block is pinned at mint, and refreshPillarHandles re-mints a handle whose bundle re-points, so a
                // parked handle never describes a stale column), and that every region death rides a probe-firing
                // placement (a retractWork withdrawal - a staged handle, a reserve re-lock - and an unscaffold's
                // stance re-home fire none; if the moved imprint was its region's last, that region dies unprobed).
                // Within those obligations, a
                // parked 3-splitter surfacing as the area MINIMUM means the deadness wake failed to downgrade it when
                // its region died - fail at the first symptom.
                throw new IllegalStateException("area minimum penalty is " + minPenalty
                        + ": a parked splitter is the best remaining work, so a deadness wake was missed");
            }
            Work work;
            if (testOnlyArbitraryChoices != null) {
                work = testOnlyArbitraryWork();
            } else if (minPenalty == 1) {
                // We are forced to place a splitter - EVERY remaining work in this area is a splitter. A splitter
                // abandons its area (that is what makes it a splitter), and every abandonment goes UPWARD. So place the
                // HIGHEST-block-Y splitter: abandoning from the very top means that whenever we later return down into
                // this area, we necessarily arrive ABOVE the remaining work, never below it - which is exactly the
                // geometry the return maneuver (a descent) needs. Fuzzing confirms this ordering is load-bearing:
                // abandoning lowest-Y-first, or in arbitrary order, both reintroduce sealed-reunion failures at 100k.
                int highestWorkY = area.maxWorkY;
                work = chooseWork(summary -> summary.maxWorkY == highestWorkY);
            } else {
                work = chooseWork(summary -> summary.hasWork() && summary.minPenalty == minPenalty);
            }
            if (work.pillarBase && navmesh.hasBlock(work.blockPos.up().up())) {
                // a committed pillar base's landing cell has been capped, so opening the bundle would strand the
                // player. Only the BASE of a pillar is ever selected, and nothing at all happens between that
                // selection and the whole chain vanishing again, so no independent slice gets a chance to cap the
                // maneuver cells mid-pillar: this can only be a cap laid before the base was ever eligible. Fail
                // loudly rather than silently skip.
                throw new IllegalStateException("committed pillar base " + work.blockPos + " has its landing capped by a"
                        + " block at " + work.blockPos.up().up() + " - the pillar was stranded, which should be impossible");
            }
            // The splitter gauntlet. A placement that would abandon a work-bearing piece of the player's surface defers
            // (a 2-splitter waits until nothing better remains) or parks with a deadness subscription (a 3-splitter,
            // never committed voluntarily), so the schedule spreads out - the combManyProngs shape - instead of
            // cornering itself.
            //
            // A pillar bundle runs the gauntlet as the one block it nets ({@link Work#netBlock}): the burst's net world
            // delta is the single block it serves - the column's cells are air on both sides of the act, and nothing
            // chooses mid-burst - and a block's blade does not care how the block is reached. So a bundle is judged,
            // deferred, parked and woken EXACTLY like a schematic block: the mark rides the net block's blade, where
            // every later placement's probes walk (a burst's interior cells fire commit's probe set themselves,
            // {@link Navmesh#placeScaffold}), and the 3-splitters proof covers the mixed menu verbatim
            // (lean/ThreeSplitters/README.md, "Pillar bundles").
            int surfaceCount = navmesh.imagineSurfaceCountIfPlacedAt(playerSuperposition, work);
            if (TRACE) System.err.println("SELECT " + (work.pillarBase ? "pillar   " : "block    ") + work.blockPos
                    + " stance=" + work.playerStance + " pen=" + work.penalty + " surf=" + surfaceCount
                    + " areaMinPen=" + minPenalty + " from=" + playerSuperposition);
            if (testOnlyArbitraryChoices == null) {
                if (surfaceCount >= 3) {
                    if (TRACE) System.err.println("  PARK 3split " + work.blockPos);
                    // the dreaded 3-splitter: defer, never commit. park it with a deadness subscription on its blade;
                    // a region dying beside it wakes it back to penalty 1 (Navmesh.fireDeadnessProbe).
                    work.penalty += 2;
                    testOnlyParkedCount++;
                    if (work.subscribedBlade == null) { // a terminal resurface while still parked keeps its existing mark
                        navmesh.subscribeDeadness(work);
                    }
                    navmesh.propagateUpdatedAttachmentFrom(work);
                    continue;
                }
                if (surfaceCount == 2 && work.penalty == 0) {
                    if (TRACE) System.err.println("  DEFER 2split " + work.blockPos);
                    // first sight of a 2-splitter: defer until all non-splitting work is done, then it commits as the min
                    work.penalty++;
                    navmesh.propagateUpdatedAttachmentFrom(work);
                    continue;
                }
            }
            // THE DESCENT GUARD: the loop-top step invariant, enforced preventively. Imagine the placement - the
            // escape guarantee raises to the new perch, survives while connected, or re-bases down to the perch when
            // the placement severs it - and the highest owed work anywhere must keep its reunion landing (the lowest
            // work of its component; the rest of the component rides on walk connectivity) at or below that escape. A
            // placement that would break this services the threatened work FIRST instead: walk to it while it is
            // still connected - it may be a parked splitter, and committing that split is safe (a split never seals
            // the player, it only costs a few extra returns) and beats stranding it - or return to it NOW, from the
            // altitude we still have. The guard is nearly pure backstop: a penalty-0 placement cannot split a
            // work-bearing piece off the player's surface (that IS a 2/3-split, deferred by definition), and the
            // forced phase abandons from the top, so the guard can fire only against work ABOVE the area's forced
            // choice - a parked splitter (parkedHighThreeSplitterIsCommittedBeforeTheDescentThatWouldStrandIt) or a
            // foreign-component work; fuzz witness-mining (-Dbuilder.tripwire) found no other firing shape.
            //
            // A pillar bundle is NOT exempt from this one, unlike the splitter gauntlet above. The guard is not about
            // splitting: it is about the escape guarantee dropping, and a transient pillar drops it HARDER than a block
            // does. The bundle ends with the player standing on the block it served and the chain under them gone - an
            // island as often as not - so the guarantee re-bases to that perch, and every owed work anywhere has to keep
            // a landing at or below it. What gets imagined is therefore the bundle's whole effect, not one cell of it
            // ({@link #imagineDescentThreat}).
            Work threatened = imagineDescentThreat(work);
            if (threatened != null) {
                if (tripwire("pen0-strand") && work.penalty == 0) {
                    // conjecture: a penalty-0 placement can never strand owed work. It cannot split a work-bearing
                    // piece off the player's surface (that is a 2/3-split, deferred by definition) - so it can only
                    // fire this guard by severing a WORKLESS piece holding the escape stance (an uncounted fragment),
                    // re-basing the escape below some foreign owed landing. A minimized witness would settle it.
                    throw new IllegalStateException("TRIPWIRE pen0-strand: penalty-0 " + work.blockPos
                            + " strands owed " + threatened.blockPos);
                }
                if (navmesh.connected(threatened.playerStance, playerSuperposition)) {
                    if (tripwire("guard-preempt")) {
                        throw new IllegalStateException("TRIPWIRE guard-preempt: " + work.blockPos
                                + " would strand connected owed " + threatened.blockPos);
                    }
                    if (TRACE)
                        System.err.println("  PREEMPT " + work.blockPos + " (would strand connected owed " + threatened.blockPos + ") -> place it first");
                    work = threatened;
                    // Self-justification (never a tripwire - this is the invariant's own induction step): servicing
                    // the highest owed work T ends atop it, at block(T)+1, and every other owed stance is at most
                    // stance(T), so every landing is at most stance(T)+1 - within the flat leap's reach of the new
                    // perch. If the preempting placement would ITSELF strand something, that argument is wrong: fail
                    // loudly so the fuzzer can find and minimize the refutation.
                    Work chained = imagineDescentThreat(work);
                    if (chained != null) {
                        throw new IllegalStateException("preempting with the highest owed work " + work.blockPos
                                + " would itself strand " + chained.blockPos + " - the self-justification argument broke");
                    }
                } else {
                    if (tripwire("guard-return")) {
                        throw new IllegalStateException("TRIPWIRE guard-return: " + work.blockPos
                                + " would strand severed owed " + threatened.blockPos);
                    }
                    if (TRACE)
                        System.err.println("  PREEMPT " + work.blockPos + " (would strand severed owed " + threatened.blockPos + ") -> return");
                    returnToNextWork(navmesh.lookupRootNodeSummary(playerSuperposition));
                    continue;
                }
            }
            if (work.pillarBase) {
                // THE BUNDLE: a pillar is not scheduled, it is EXECUTED. Selecting its base runs the whole chain and
                // the blocks it serves back to back and then vanishes every cell, so no scaffold stands at any point
                // where this loop chooses again.
                placePillarBundle(work);
            } else {
                placeWork(work);
            }
        }
        if (placed.size() != schematic.size()) {
            Set<BetterBlockPos> remaining = new LinkedHashSet<>(schematic);
            remaining.removeAll(placed);
            StringBuilder diagnosis = new StringBuilder();
            for (BetterBlockPos block : remaining) {
                Work work = registered.get(block);
                diagnosis.append("\n  ").append(block)
                        .append(!sliceManager.isUnlocked(block) ? " [locked: " + sliceManager.describeLock(block) + "]"
                                : work == null ? " [unlocked, unregistered]"
                                : work.playerStance == null ? " [unlocked, parked]"
                                : " [unlocked, imprinted at " + work.playerStance + ", penalty " + work.penalty + "]");
            }
            throw new IllegalStateException("plan ended with " + remaining.size()
                    + " blocks unplaced (floating, or gated beyond v0's reach):" + diagnosis + sliceManager.describeBands());
        }
        if (unlockAudit != null) {
            synchronized (Planner.class) {
                try (java.io.FileWriter w = new java.io.FileWriter(UNLOCK_AUDIT, true)) {
                    w.write(unlockAudit.toString());
                } catch (java.io.IOException ignored) {
                }
            }
        }
        return plan;
    }

    /**
     * Place one work and carry its whole aftermath: walk to the stance, emit the placement with its escape certificate,
     * commit the block (which fires the deadness wake probes), refresh or re-base the escape guarantee onto the fresh
     * perch, drive the slice ledger, withdraw whatever the ledger re-locked, and admit every unlock and newly supported
     * neighbour. Called once per iteration of the main loop, and - back to back, with no choice in between - for every
     * cell of a pillar and every block it serves ({@link #placePillarBundle}).
     */
    private void placeWork(Work work) {
        placeWork(work, null);
    }

    /**
     * {@code burstClaim} is non-null for every placement of a pillar burst: the claim taken where the burst was chosen.
     */
    private void placeWork(Work work, Claim burstClaim) {
        if (TRACE)
            System.err.println("  PLACE block    " + work.blockPos + " -> player " + work.blockPos.up());
        if (!work.playerStance.equals(playerSuperposition)) { // a walk to where the feet already are is no step at all
            plan.add(new PlanStep(PlanStep.Type.WALK_TO, work.playerStance));
        }
        PlanStep place = placementStep(work, burstClaim == null ? claimNow() : burstClaim);
        plan.add(place);
        playerSuperposition = work.blockPos.up(); // the player always ends atop the placed block
        navmesh.commit(work);
        navmesh.unlockWork(playerSuperposition); // the stub is the only newly standable cell a placement creates
        if (escapeStance == null || playerSuperposition.y >= escapeY) {
            // the fresh perch refreshes the escape guarantee: its plane is open (the ambient invariant), and any
            // later placement that could seal it must land in the plane's two rows, refreshing higher still.
            // An absent pair (the maneuver window) seeds fresh here - any placement closes the window.
            escapeStance = playerSuperposition;
            escapeY = playerSuperposition.y;
        } else if (burstClaim == null && !navmesh.connected(escapeStance, playerSuperposition)) {
            if (tripwire("rebase")) {
                throw new IllegalStateException("TRIPWIRE rebase: placing " + work.blockPos + " severed the escape"
                        + " guarantee " + escapeStance + " (level " + escapeY + "), re-basing to " + playerSuperposition);
            }
            // this placement severed us from the guarantee stance: re-base to the perch we actually stand on.
            // Judged at scheduler states only (burstClaim == null). A burst's interior placements perch on transient
            // cells, so the guarantee stance can read disconnected for exactly as long as the column stands - and a
            // re-base is a ratchet: taken mid-act, it outlives the vanishing that reconnects the stance, and the
            // loop-top descent check then judges the highest owed work against a floor nobody ever chose to descend
            // to. The burst therefore asks the question ONCE, at its closing scaffold-free state
            // ({@link #placePillarBundle}'s vanish aftermath asks it verbatim) - the same world the imagined
            // threading judges ({@link Navmesh#imagineDescentThreatIfPlacedAt} keeps the consumed cells air). A
            // genuine severance still re-bases there, one act later, at a state something actually chooses at.
            escapeStance = playerSuperposition;
            escapeY = playerSuperposition.y;
        }
        placed.add(work.blockPos);
        // gates first: completing this block's slice unlocks its dependents, whose blocks over it are now supported.
        auditCurrentPlacement = work.blockPos;
        SliceManager.Placement placement = sliceManager.blockPlaced(work.blockPos);
        for (BetterBlockPos block : placement.retracted) {
            // the state-bound direct-support freeze re-locked a reserve gate that had already unlocked and minted its
            // work: withdraw that imprint now (the planner is synchronous - safe at this placement boundary) so it is
            // not selected or returned to, and so the thaw mints a fresh work at the drain.
            Work stale = registered.remove(block);
            if (stale != null) {
                navmesh.retractWork(stale);
            }
        }
        // the freeze and thaw bind on committed bundles by state: a placement can complete a pillar cell's gate-box
        // slice or a drain (minting a base's handle), or migrate a reservation onto a pillared target (withdrawing
        // it) - re-read every commitment at the one boundary those facts change.
        refreshPillarHandles();
        admitUnlocks(placement.unlocks, work.blockPos);
        for (Face face : Face.VALUES) { // the placement is a new support face: admit newly placeable neighbours
            BetterBlockPos neighbor = work.blockPos.offset(face.toMC());
            if (schematic.contains(neighbor) && sliceManager.isUnlocked(neighbor)) {
                register(neighbor);
            }
        }
        if (TRACE) {
            String[] pc0 = System.getProperty("probeCell", "6,6,8").split(",");
            BetterBlockPos probe = new BetterBlockPos(Integer.parseInt(pc0[0]), Integer.parseInt(pc0[1]), Integer.parseInt(pc0[2]));
            boolean stand = navmesh.canStand(probe);
            Navmesh.SubtreeSummary pc = navmesh.lookupRootNodeSummary(playerSuperposition);
            System.err.println("    after " + work.blockPos + " (player " + playerSuperposition + " reachMaxY=" + (pc == null ? "?" : pc.maxY)
                    + "): " + probe + " stand=" + stand + " connToPlayer=" + (stand && navmesh.connected(probe, playerSuperposition)));
        }
    }

    /**
     * The descent guard's question for one candidate: what would selecting this work leave behind? For a schematic block
     * that is the block itself. For a pillar base it is the ONE block its bundle serves, judged with the column's cells
     * spent - the cells are air on both sides of the bundle, and what the guard has to see is precisely that the player
     * ends standing on the served block with the pillar gone, which is often an island. Modelling the base alone would
     * miss that entirely: the base always looks connected, because the player walks to it.
     */
    private Work imagineDescentThreat(Work work) {
        if (!work.pillarBase) {
            return navmesh.imagineDescentThreatIfPlacedAt(
                    Collections.singletonList(work.blockPos), Collections.<BetterBlockPos>emptyList(),
                    escapeStance, escapeY);
        }
        PillarChoice serving = bundleServing(work);
        if (serving == null) {
            throw new IllegalStateException("pillar base " + work.blockPos + " is on the menu with no column that can be"
                    + " run in one stroke - " + describeBundleHold(work.blockPos));
        }
        return navmesh.imagineDescentThreatIfPlacedAt(
                Collections.singletonList(serving.target), serving.cells, escapeStance, escapeY);
    }

    private List<PillarChoice> bundleChoices(Work base) {
        List<PillarChoice> choices = pillarsByBase.get(base.blockPos);
        if (choices == null) {
            PillarChoice owner = pillarByCell.get(base.blockPos);
            throw new IllegalStateException("pillar handle " + base.blockPos + " was selected but its cell is "
                    + (owner == null ? "not a cell of any committed pillar"
                    : "an upper cell of the pillar " + owner.cells + " serving " + owner.target
                    + " - an upper cell is only ever placed inside its base's bundle"));
        }
        return choices;
    }

    /**
     * Which of the columns rooted at this base the bundle will run - the shortest one that can be run start to finish
     * right now, so the burst places and vanishes as few cells as it can. Null when none can, which
     * {@link #refreshPillarHandles} is supposed to have made unreachable: a base with no runnable column holds no
     * handle and is not on the menu at all. The receipt here is the handle's pin: everything judged about the handle
     * (penalty, deadness mark) is about {@link Work#netBlock}, so the column actually run must serve exactly that
     * block - {@link #refreshPillarHandles} re-mints the handle whenever the shortest runnable column re-points.
     */
    private PillarChoice bundleServing(Work base) {
        PillarChoice serving = shortestRunnableChoice(bundleChoices(base));
        if (serving != null && !serving.target.equals(base.netBlock)) {
            throw new IllegalStateException("pillar handle " + base.blockPos + " nets " + base.netBlock
                    + " but its bundle would run the column serving " + serving.target
                    + " - the handle was not re-minted onto the column it now denotes");
        }
        return serving;
    }

    private PillarChoice shortestRunnableChoice(List<PillarChoice> choices) {
        PillarChoice serving = null;
        for (PillarChoice choice : choices) {
            if (!columnRunnable(choice)) {
                continue;
            }
            if (serving == null || choice.cells.size() < serving.cells.size()) {
                serving = choice;
            }
        }
        return serving;
    }

    /**
     * May this committed column be run start to finish AND DELIVER right now? The burst places and breaks the column
     * inside the single block placement it serves, and that run places nothing schematic before its one served block -
     * so nothing inside the run can satisfy a gate, and every cell's open-sky gate box has to be clear already
     * ({@link SliceManager#cellGateBoxClear}); and the landing must be able to release the pillared target, so a
     * column whose target is currently reserve-frozen is staged the same way ({@link SliceManager#reserveFrozenAt}) -
     * the direct-support reservation migrates mid-detour, and the landing settle would refuse the release. A burst's
     * interior places only scaffold cells, which never start a schematic slice and never complete a leave, so the
     * freeze cannot change between the state that selects the burst and the state that lands it. Staging is not a
     * refusal: the reservation ends at its drain's completion and the gate-box slices complete, either of which
     * re-mints the handle ({@link #refreshPillarHandles}).
     */
    private boolean columnRunnable(PillarChoice choice) {
        for (BetterBlockPos cell : choice.cells) {
            if (!sliceManager.cellGateBoxClear(cell)) {
                return false;
            }
        }
        return !sliceManager.reserveFrozenAt(choice.target);
    }

    /**
     * Why a committed base is off the menu (or on it with nothing runnable, the impossible case) - diagnosis text.
     */
    private String describeBundleHold(BetterBlockPos base) {
        List<PillarChoice> choices = pillarsByBase.get(base);
        if (choices == null) {
            return "no committed column is rooted at " + base;
        }
        StringBuilder sb = new StringBuilder();
        for (PillarChoice choice : choices) {
            sb.append(" [column ").append(choice.cells).append(" serving ").append(choice.target).append(":");
            for (BetterBlockPos cell : choice.cells) {
                if (!sliceManager.cellGateBoxClear(cell)) {
                    sb.append(" cell ").append(cell).append(" has an incomplete slice in its gate box;");
                }
            }
            if (sliceManager.reserveFrozenAt(choice.target)) {
                sb.append(" target is reserve-frozen;");
            }
            sb.append("]");
        }
        return sb.toString();
    }

    /**
     * Execute a committed pillar as ONE indivisible act: every cell of ONE column bottom-up, then the single block that
     * column was built to reach, then every cell vanished again ({@link PlanStep.Type#UNSCAFFOLD_AT}).
     * <p>
     * One column and exactly one block, and both halves of that are forced by the same fact. A scheduler step in
     * {@code lean/Braid.lean} ({@code BraidSched.step}) grows {@code built} by one block and ends with the scaffold set
     * it began with, so a burst that lays two blocks is neither one step (two blocks) nor two steps (the pillar is still
     * standing between them, so the scaffold set differs across the seam). A burst that lays one, with the column raised
     * and broken inside it, is exactly one step - what {@code ShapeFits.placeEntryBlock} emits.
     * <p>
     * One block also needs no more than one: the player ends standing on the block just placed, so the rest of its slice
     * is an ordinary side-place off a neighbour from that very stance and goes back to the greedy, pillar-free. Columns
     * rooted at this base that are NOT run are un-committed and pillared to again later; a column that could not be run
     * start to finish right now would not have been selectable at all ({@link #columnRunnable}).
     */
    private void placePillarBundle(Work base) {
        List<PillarChoice> choices = bundleChoices(base);
        PillarChoice serving = bundleServing(base);
        if (serving == null) {
            throw new IllegalStateException("pillar base " + base.blockPos + " was selected with no column that can be"
                    + " run in one stroke: " + choices.size() + " committed, none runnable");
        }
        for (PillarChoice abandoned : choices) {
            if (abandoned != serving) {
                recordPillarAbandon(abandoned);
            }
        }
        pillarsByBase.remove(base.blockPos);
        pillarHandles.remove(base.blockPos);
        deferredPillars = new ArrayList<>();
        // Taken HERE, at the state that chose the burst, and carried by every placement in it. This is a scheduler
        // state: the loop-top descent check has just passed on it, so the witness is constructible, and the plane it
        // names is the one the player is actually entitled to. The mid-burst states are not states anything chooses at,
        // and a claim taken there reads back a plane the player merely happens to be standing on - lower than the
        // truth, and low enough that the order pass judges the rest of the menu from a floor nobody ever descended to.
        Claim burstClaim = claimNow();
        navmesh.retractWork(base); // the handle is spent: the act it stood for is running right now
        int builtBefore = placed.size();
        for (BetterBlockPos cell : serving.cells) {
            placeScaffoldCell(cell, burstClaim);
        }
        // The landing lifts the pillared mark and re-admits the target through the ordinary settle. The release is
        // guaranteed by the burst-run selection gate, not by luck of the schedule: a column is runnable only while its
        // target is releasable ({@link #columnRunnable}'s reserveFrozen check - a base whose target carries a migrated
        // direct-support reservation is STAGED off the menu until the drain completes), and the burst's interior
        // places only scaffold cells, which can neither start a schematic slice nor complete a leave - so the freeze
        // state at the landing is the freeze state at selection. This assert is the gate's receipt.
        admitUnlocks(sliceManager.pillarLanded(serving.target), serving.cells.get(serving.cells.size() - 1));
        Work served = registered.get(serving.target);
        if (served == null || served.playerStance == null) {
            throw new IllegalStateException("the column " + serving.cells + " landed but the block it serves, "
                    + serving.target + ", is " + (served == null ? "unregistered" : "parked")
                    + " - the landing did not release it onto the pillar we just built");
        }
        if (!served.playerStance.equals(playerSuperposition)) {
            // A running burst serves from the stance its own column just created - the cell the player is standing
            // on. Any other stance means the target could be served without the column, which is exactly the
            // staleness retireStaleCommitments retires at every placement boundary before a burst can select.
            throw new IllegalStateException("the landing released " + serving.target + " onto stance "
                    + served.playerStance + " but the column's own stance is " + playerSuperposition
                    + " - a stale commitment survived to its burst");
        }
        placeWork(served, burstClaim);
        // Un-commit every other column rooted here BEFORE the cells vanish: a second served block would be a second
        // unit of build growth inside one step, so the sibling's target goes back on the menu and is pillared to
        // afresh below, at the scaffold-free state.
        for (PillarChoice abandoned : choices) {
            if (abandoned == serving) {
                continue;
            }
            for (BetterBlockPos cell : abandoned.cells) {
                pillarByCell.remove(cell);
            }
            sliceManager.pillarAbandoned(abandoned.target);
        }
        List<Work> orphaned = new ArrayList<>();
        for (int i = serving.cells.size() - 1; i >= 0; i--) {
            // top-down, the way a body actually breaks a column it is standing beside
            BetterBlockPos cell = serving.cells.get(i);
            plan.add(new PlanStep(PlanStep.Type.UNSCAFFOLD_AT, cell));
            orphaned.addAll(navmesh.unscaffold(cell, playerSuperposition));
            pillarByCell.remove(cell);
        }
        if (placed.size() - builtBefore != 1) {
            throw new IllegalStateException("the bundle for " + serving.cells + " grew the build by "
                    + (placed.size() - builtBefore) + " blocks - a bundle places EXACTLY ONE, because one block is the"
                    + " unit a scheduler step grows by (lean/Braid.lean's BraidSched.step also brings the scaffold set"
                    + " back unchanged), and a burst that lays two decomposes into neither one step nor two");
        }
        // with the cells air again, the abandoned columns are pillared to afresh - the same rebuild-rather-than-reuse
        // discipline a vanished cell already imposes on everyone else
        for (PillarChoice abandoned : choices) {
            if (abandoned != serving) {
                pillarUpTo(sliceManager.sliceBlocks(abandoned.target));
            }
        }
        // the scaffold-free state is here: now the releases this bundle produced may be handled, and the pillars they
        // commit are read against the world the next choice actually faces
        List<SliceManager.Unlock> pending = deferredPillars;
        deferredPillars = null;
        for (SliceManager.Unlock freed : pending) {
            pillarUpTo(freed.blocks);
        }
        repillarStrandedSlices(orphaned);
        if (escapeStance == null || (!escapeStance.equals(playerSuperposition)
                && (!navmesh.canStand(escapeStance) || !navmesh.connected(escapeStance, playerSuperposition)))) {
            // every cell of the pillar raised the guarantee as it was climbed, so the stance it names can be a perch
            // the vanishing just took away. Re-base it to the block the player actually stands on - the served
            // placement verified that perch's plane ambiently, exactly as the severance re-base in placeWork relies on.
            // This is also the burst's ONE severance judgment: placeWork defers it across the interior (a mid-act
            // world can disconnect the stance for exactly as long as the column stands), so a stance out of reach
            // HERE, at the closing world, is a genuine severance and re-bases exactly as a scheduler-state placement
            // would.
            escapeStance = playerSuperposition;
            escapeY = playerSuperposition.y;
        }
    }

    /**
     * One interior move of a running burst: jump-place a transient scaffold cell at the player's own feet. The cell is
     * no Work and no slice - the bundle is one act, so nothing between its placements is a state the scheduler (or the
     * ledger) chooses at - but it is a physical placement, so it carries {@link #placeWork}'s physics aftermath: the
     * probes fire, the fresh stub imprints pending works and upgrades neighbours, the escape guarantee climbs with the
     * column (the severance judgment is deferred to the burst's closing state), and a schematic neighbour it just gave
     * a support face registers against the frontier.
     */
    private void placeScaffoldCell(BetterBlockPos cell, Claim burstClaim) {
        if (TRACE)
            System.err.println("  PLACE scaffold " + cell + " -> player " + cell.up());
        if (!navmesh.canStand(cell)) {
            throw new IllegalStateException("pillar cell " + cell + " is not standable at its jump-place instant"
                    + " - the column cannot be run in one stroke");
        }
        if (!cell.equals(playerSuperposition)) { // a walk to where the feet already are is no step at all
            plan.add(new PlanStep(PlanStep.Type.WALK_TO, cell));
        }
        plan.add(new PlanStep(PlanStep.Type.PLACE_SCAFFOLD_AT, cell,
                burstClaim.feet, burstClaim.cert, burstClaim.escapeStance, burstClaim.escapeY));
        playerSuperposition = cell.up(); // the player always ends atop the placed cell
        navmesh.placeScaffold(cell);
        navmesh.unlockWork(playerSuperposition);
        if (escapeStance == null || playerSuperposition.y >= escapeY) {
            escapeStance = playerSuperposition;
            escapeY = playerSuperposition.y;
        }
        for (Face face : Face.VALUES) { // the cell is a new support face: admit newly placeable neighbours
            BetterBlockPos neighbor = cell.offset(face.toMC());
            if (schematic.contains(neighbor) && sliceManager.isUnlocked(neighbor)) {
                register(neighbor);
            }
        }
    }

    /**
     * A pillar that vanishes takes its perches with it, and a slice can have been standing entirely on those: the block
     * that reached it did so from atop the pillar, and once the pillar is air again nothing anywhere is imprinted in that
     * slice, so no return can be scheduled to it. This is not a stranding to prevent - the slice was placeable ONLY off
     * the pillar (that is why {@link #supportable} counted the pillar cell as its support face) - it is a slice that must
     * be pillared to a SECOND time. So run the pillar search again over its unplaced blocks and suspend it behind the
     * fresh commitment, exactly as its first release did; the bundle that eventually selects that pillar serves one
     * more of its blocks, so this terminates whatever the slice's shape.
     * <p>
     * A pillar cell of some OTHER chain cannot be orphaned this way: its stance is its own cell, floored on the cell it
     * stacks on, and a chain is placed bottom-up inside one bundle - so nothing above a vanished cell is still owed.
     */
    private void repillarStrandedSlices(List<Work> orphaned) {
        for (Work work : orphaned) {
            if (work.pillarBase) {
                throw new IllegalStateException("vanishing a pillar orphaned the pillar handle at " + work.blockPos
                        + " - a base never perches on another pillar (the search refuses scaffold-rooted bases)");
            }
            pillarUpTo(sliceManager.sliceBlocks(work.blockPos));
        }
    }

    /**
     * The strategy's work selection: the nearest work satisfying {@code menu}. The predicate IS the menu - distance
     * is only the tie-break among its members - so the fuzzed mode swaps the tie-break for a uniformly random member
     * and everything downstream must still hold.
     */
    private Work chooseWork(Predicate<Navmesh.SubtreeSummary> menu) {
        if (testOnlyRandomNearestWork == null) {
            return navmesh.nearestWork(playerSuperposition, menu);
        }
        List<Work> choices = navmesh.testOnlyAllMatchingWorks(playerSuperposition, menu);
        if (choices.isEmpty()) {
            throw new IllegalStateException("current area reports work but no reachable work satisfied the menu predicate");
        }
        return choices.get(testOnlyRandomNearestWork.nextInt(choices.size()));
    }

    /**
     * Test-only arbitrary nomination from the current component. This is intentionally
     * O(n): it is an experiment that removes the Euler-tour ordering, penalties, and
     * splitter deferral from the correctness story, not an alternative production policy.
     */
    private Work testOnlyArbitraryWork() {
        List<Work> choices = new ArrayList<>();
        for (Work work : navmesh.testOnlyImprintedWorks()) {
            if (navmesh.connected(work.playerStance, playerSuperposition)) {
                choices.add(work);
            }
        }
        if (choices.isEmpty()) {
            throw new IllegalStateException("current area reports work but the black-box menu found none");
        }
        return choices.get(testOnlyArbitraryChoices.nextInt(choices.size()));
    }

    /**
     * Test-only census of the strategy-independent menu facts intended for Lean.
     * It scans freely; none of this work is permitted on the production complexity path.
     */
    private void auditBlackBoxMenu() {
        Map<BetterBlockPos, BetterBlockPos> committedTargets = new LinkedHashMap<>();
        for (List<PillarChoice> choices : pillarsByBase.values()) {
            for (PillarChoice choice : choices) {
                BetterBlockPos top = choice.cells.get(choice.cells.size() - 1);
                if (committedTargets.put(choice.target, top) != null) {
                    throw new IllegalStateException("two committed pillars serve the same target " + choice.target);
                }
            }
        }
        sliceManager.auditPillared(committedTargets);
        List<Work> works = navmesh.testOnlyImprintedWorks();
        Set<BetterBlockPos> blocks = new HashSet<>();
        Set<BetterBlockPos> netBlocks = new HashSet<>();
        boolean connectedWork = false;
        for (Work work : works) {
            if (work.playerStance == null) {
                throw new IllegalStateException("imprinted work " + work.blockPos + " has no stance");
            }
            if (!blocks.add(work.blockPos)) {
                throw new IllegalStateException("two imprinted works occupy " + work.blockPos);
            }
            if (!netBlocks.add(work.netBlock)) {
                // the proof's "works counted by block" input, on the mixed menu: work -> net block is injective
                throw new IllegalStateException("two imprinted works net the same block " + work.netBlock);
            }
            if (!work.potentialStances().contains(work.playerStance)) {
                throw new IllegalStateException("work " + work.blockPos + " has impossible stance " + work.playerStance);
            }
            if (!navmesh.canStand(work.playerStance)) {
                throw new IllegalStateException("work " + work.blockPos + " has non-standable stance " + work.playerStance);
            }
            if (navmesh.hasBlock(work.blockPos)) {
                throw new IllegalStateException("imprinted work " + work.blockPos + " is already solid");
            }
            if (!work.pillarBase && !sliceManager.isUnlocked(work.blockPos)) {
                throw new IllegalStateException("imprinted work " + work.blockPos + " belongs to a locked slice");
            }
            if (!Planner.supportable(navmesh, work.blockPos)) {
                throw new IllegalStateException("imprinted work " + work.blockPos + " has no placement support");
            }
            if (navmesh.hasBlock(work.blockPos.up()) || navmesh.hasBlock(work.blockPos.up().up())) {
                throw new IllegalStateException("work " + work.blockPos + " has a blocked landing column");
            }
            if (work.pillarBase) {
                if (schematic.contains(work.blockPos)) {
                    throw new IllegalStateException("pillar handle occupies schematic cell " + work.blockPos);
                }
                if (!schematic.contains(work.netBlock)) {
                    throw new IllegalStateException("pillar handle " + work.blockPos + " nets non-schematic block " + work.netBlock);
                }
                if (pillarHandles.get(work.blockPos) != work) {
                    throw new IllegalStateException("pillar handle " + work.blockPos + " has stale registry provenance");
                }
                if (bundleServing(work) == null) { // also receipts the pin: the runnable column serves netBlock
                    throw new IllegalStateException("pillar handle " + work.blockPos + " is on the menu with no runnable column");
                }
            } else if (registered.get(work.blockPos) != work || !schematic.contains(work.blockPos)) {
                throw new IllegalStateException("schematic work " + work.blockPos + " has stale registry provenance");
            }
            for (BetterBlockPos gate : SliceManager.gateBoxBelow(work.blockPos)) {
                if (schematic.contains(gate) && !placed.contains(gate)) {
                    throw new IllegalStateException("work " + work.blockPos + " is live above unplaced gate " + gate);
                }
            }
            connectedWork |= navmesh.connected(work.playerStance, playerSuperposition);
        }
        sliceManager.auditUnlockedSliceHasImprintedWork(blocks);
        for (Work work : works) {
            Navmesh.SubtreeSummary component = navmesh.lookupRootNodeSummary(work.playerStance);
            if (component != null && work.blockPos.y == component.minWorkY) {
                BetterBlockPos corridor = new BetterBlockPos(
                        work.playerStance.x, Navmesh.approachOf(work), work.playerStance.z);
                if (!testOnlySchematicCorridorOpen(corridor)) {
                    throw new IllegalStateException((work.pillarBase ? "pillar" : "schematic")
                            + " reunion work " + work.blockPos + " at stance " + work.playerStance
                            + " has no exterior-open schematic corridor at " + corridor);
                }
            }
        }
        Navmesh.SubtreeSummary area = navmesh.lookupRootNodeSummary(playerSuperposition);
        boolean areaHasWork = area != null && area.hasWork();
        if (areaHasWork != connectedWork) {
            throw new IllegalStateException("component work summary disagrees with the imprinted registry");
        }
        if (placed.size() != schematic.size()) {
            if (works.isEmpty()) {
                throw new IllegalStateException("unfinished schematic has an empty imprinted-work menu");
            }
            // Highest stance is only an existence witness for the common menu. The
            // arbitrary test policy below remains free to nominate any connected work.
            Work witness = navmesh.highestImprintedWork();
            if (navmesh.imagineDescentThreatIfPlacedAt(
                    witness.blockPos, escapeStance, escapeY) != null) {
                throw new IllegalStateException("the common descent filter rejected every imprinted work");
            }
        }
        for (BetterBlockPos pending : schematic) {
            if (placed.contains(pending)) {
                continue;
            }
            for (BetterBlockPos sky : SliceManager.skyBoxAbove(pending)) {
                if (navmesh.hasBlock(sky)) {
                    throw new IllegalStateException("pending schematic block " + pending
                            + " has solid work airspace at " + sky);
                }
            }
        }
    }

    /**
     * The validator's flat exterior flood, specialized to the current schematic-only
     * world. Transient scaffolds are breakable return-maneuver material and therefore
     * do not block this audit.
     */
    private boolean testOnlySchematicCorridorOpen(BetterBlockPos start) {
        int minX = testOnlyFloodBounds[0];
        int maxX = testOnlyFloodBounds[1];
        int minZ = testOnlyFloodBounds[2];
        int maxZ = testOnlyFloodBounds[3];
        Deque<BetterBlockPos> frontier = new ArrayDeque<>();
        Set<Long> seen = new HashSet<>();
        frontier.push(start);
        seen.add(start.toLong());
        while (!frontier.isEmpty()) {
            BetterBlockPos cell = frontier.pop();
            if (placed.contains(cell) || placed.contains(cell.up())) {
                continue;
            }
            if (cell.x < minX || cell.x > maxX || cell.z < minZ || cell.z > maxZ) {
                return true;
            }
            for (Face face : Face.HORIZONTALS) {
                BetterBlockPos next = cell.offset(face.toMC());
                if (seen.add(next.toLong())) {
                    frontier.push(next);
                }
            }
        }
        return false;
    }

    private static int[] xzBounds(Set<BetterBlockPos> cells) {
        int[] bounds = {Integer.MAX_VALUE, Integer.MIN_VALUE, Integer.MAX_VALUE, Integer.MIN_VALUE};
        for (BetterBlockPos cell : cells) {
            bounds[0] = Math.min(bounds[0], cell.x);
            bounds[1] = Math.max(bounds[1], cell.x);
            bounds[2] = Math.min(bounds[2], cell.z);
            bounds[3] = Math.max(bounds[3], cell.z);
        }
        return bounds;
    }

    /**
     * The placement step with its feet hint and escape certificate ({@link PlanStep#escapeCert}), from a {@link Claim}
     * taken at the state that CHOSE this placement. The claimed plane
     * is max(the escape guarantee, the approach of the highest owed work), and the certificate is the witness chain
     * the Lean movement pass verifies link by link. The chain mirrors what the return machinery would actually do:
     * the highest owed work is walk-connected (mode 1), or reached by exiting at the escape stance, descending
     * outside, entering at the lowest work of its component (mode 2), or - the exact-equality seam - flat-leaping
     * onto its own jump stance at the escape level. The descent invariant (the loop-top check that just ran on this
     * very state) guarantees one of these witnesses exists; failing to build one is an invariant break.
     */
    private PlanStep placementStep(Work work, Claim claim) {
        return new PlanStep(PlanStep.Type.PLACE_AT,
                work.blockPos, claim.feet, claim.cert, claim.escapeStance, claim.escapeY);
    }

    /**
     * What a placement publishes about the player: the feet plane they are entitled to, the witness chain for it, and
     * the escape guarantee behind it. Taken once per SCHEDULER STATE and reused by every placement of a burst - the
     * player's entitlement does not shrink because a pillar of their own is standing, and a burst's intermediate states
     * are not states anything chooses at.
     */
    private static final class Claim {
        final int feet;
        final int[] cert;
        final BetterBlockPos escapeStance;
        final int escapeY;

        Claim(int feet, int[] cert, BetterBlockPos escapeStance, int escapeY) {
            this.feet = feet;
            this.cert = cert;
            this.escapeStance = escapeStance;
            this.escapeY = escapeY;
        }
    }

    private Claim claimNow() {
        Work owedTop = navmesh.highestImprintedWork();
        if (escapeStance == null) {
            // the maneuver window: no guarantee to cite, so the claim rests on connectivity - which the window's
            // loop-top guard just verified for the highest owed work (probed at every one of 104,017 window tops)
            if (owedTop == null) {
                throw new IllegalStateException("a maneuver window with no owed work - the maneuver had a target");
            }
            BetterBlockPos w = owedTop.playerStance;
            int j = w.equals(owedTop.blockPos) ? 1 : 0;
            if (!navmesh.connected(w, playerSuperposition)) {
                throw new IllegalStateException("mid-window claim for owed " + owedTop.blockPos
                        + " with no connectivity and no escape guarantee - the window invariant broke");
            }
            return new Claim(Navmesh.approachOf(owedTop), new int[]{1, w.x, w.y, w.z, j}, null, -1);
        }
        int bj = escapeY - escapeStance.y; // always 0 under the null window: present pairs are flat
        if (owedTop == null || Navmesh.approachOf(owedTop) <= escapeY) {
            return new Claim(escapeY,
                    new int[]{1, escapeStance.x, escapeStance.y, escapeStance.z, bj}, escapeStance, escapeY);
        }
        int feetHint = Navmesh.approachOf(owedTop);
        BetterBlockPos w = owedTop.playerStance;
        int j = w.equals(owedTop.blockPos) ? 1 : 0;
        if (navmesh.connected(w, playerSuperposition)) {
            return new Claim(feetHint, new int[]{1, w.x, w.y, w.z, j}, escapeStance, escapeY);
        }
        Navmesh.SubtreeSummary component = navmesh.lookupRootNodeSummary(w);
        int lowestWorkY = component.minWorkY;
        Work low = navmesh.nearestWork(w, s -> s.minWorkY == lowestWorkY);
        BetterBlockPos c = low.playerStance;
        int cf = c.equals(low.blockPos) ? 1 : 0;
        if (c.y + cf > escapeY) {
            if (j != 1 || owedTop.blockPos.y != escapeY) {
                throw new IllegalStateException("no escape certificate for owed " + owedTop.blockPos
                        + " from escape " + escapeStance + " - the descent invariant broke");
            }
            c = w; // the flat leap: land flat on the jump tip's own stance, exactly at the escape level
            cf = 0;
        }
        return new Claim(feetHint, new int[]{2,
                escapeStance.x, escapeStance.y, escapeStance.z, bj, c.x, c.y, c.z, cf, w.x, w.y, w.z, j},
                escapeStance, escapeY);
    }

    private Work register(BetterBlockPos block) {
        return register(block, false);
    }

    /**
     * Turn a schematic block into imprinted/parked {@link Work}. {@code forceImprint} is set only for a peel-order
     * unlock, whose work lies back at its baseline and must imprint on its dead stance now so the return schedule can
     * find it; everywhere else a work with no live or workful stance parks and waits for adjacency, rather than
     * welding itself to a foreign scaffold pillar no return will visit ({@link Navmesh#registerNewlyUnlockedWork}).
     */
    private Work register(BetterBlockPos block, boolean forceImprint) {
        if (registered.containsKey(block)) {
            return null;
        }
        Work work = new Work(block);
        registered.put(block, work);
        navmesh.registerNewlyUnlockedWork(work, playerSuperposition, forceImprint);
        return work;
    }

    /**
     * Turn each newly unlocked slice into work: register its blocks against the support frontier and run §7.3.e's
     * proximity/peel handling. Shared by the post-placement unlock sweep and a bundle's landing re-admission
     * ({@link SliceManager#pillarLanded}). {@code justCompleted} is a block of the slice - or the pillar top cell -
     * whose completion produced these unlocks, null when they come from a settle with no completion behind it
     * ({@link SliceManager#pillarCommitted}'s charge shed, all peel-tagged) - a proximity unlock only ever arrives
     * from a completion, and {@link #handleProximityUnlock} forces its connection from that surface.
     */
    private void admitUnlocks(List<SliceManager.Unlock> unlocks, BetterBlockPos justCompleted) {
        boolean outermost = !admittingUnlocks;
        admittingUnlocks = true;
        try {
            admitUnlocksInner(unlocks, justCompleted, outermost);
        } finally {
            if (outermost) {
                admittingUnlocks = false;
                forcedBases.clear();
            }
        }
    }

    private void admitUnlocksInner(List<SliceManager.Unlock> unlocks, BetterBlockPos justCompleted, boolean outermost) {
        if (unlockAudit != null && auditCurrentPlacement != null) {
            for (SliceManager.Unlock freed : unlocks) {
                int level = freed.blocks.get(0).y;
                unlockAudit.append("UNLOCK kind=").append(freed.peelAdvanced ? 'P' : 'X')
                        .append(" level=").append(level)
                        .append(" placedY=").append(auditCurrentPlacement.y)
                        .append(" delta=").append(level - auditCurrentPlacement.y)
                        .append(" playerY=").append(playerSuperposition.y).append('\n');
                if (freed.peelAdvanced && level - auditCurrentPlacement.y >= 2) {
                    unlockAudit.append("P2WORLD freed=").append(freed.blocks.get(0)).append(" placed=").append(auditCurrentPlacement);
                    for (BetterBlockPos b : schematic) {
                        unlockAudit.append(' ').append(b.x).append(',').append(b.y).append(',').append(b.z);
                    }
                    unlockAudit.append('\n');
                }
            }
        }
        for (SliceManager.Unlock freed : unlocks) {
            if (freed.peelAdvanced) {
                handlePeelUnlock(freed);
            } else {
                handleProximityUnlock(freed, justCompleted);
            }
        }
        if (outermost) {
            for (BetterBlockPos base : forcedBases) {
                // The base cell must be the surface the player is standing on - that is what "forced" means, and it is
                // geometry, so it holds whatever the ledger says. What the ledger may add is a STAGED column: an upper
                // cell of this pillar still waiting on schematic work elsewhere, which holds the base back until the
                // whole column can be run in one stroke ({@link #columnRunnable}). That is not a broken forcing - the
                // base's handle mints at the thaw and the return schedule brings the player back to it, exactly as a
                // scored pillar's staged base does. Anything else is.
                if (!navmesh.connected(base, playerSuperposition)) {
                    throw new IllegalStateException("forced pillar base " + base
                            + " is not connected to the player at " + playerSuperposition
                            + " - the pillar does not rise from the surface the player is standing on");
                }
                if (!pillarHandles.containsKey(base) && !sliceManager.cellGateBoxClear(base)) {
                    throw new IllegalStateException("forced pillar base " + base + " neither live on the menu nor"
                            + " staged behind its own column - " + describeBundleHold(base));
                }
            }
            forcedBases.clear();
        }
    }

    /**
     * A slice freed by PROXIMITY (its last gating slice just finished) sits one or two levels above the just-completed
     * slice, and the player is standing atop that slice right now. So the connection is FORCED from there, with zero
     * heuristics - no reachability scoring, no pillar ranking - and asserted: a proximity unlock must leave the player
     * connected to an imprinted stance of the freed slice itself, or of the pillar base that builds up to it, never
     * "reached eventually" by some other route. First, every freed block in direct face contact with the completed
     * slice registers - resting on it, or cardinally beside its top cell when the completed slice is the pillar that
     * re-unlocked this one - and imprints on a stance over the completed surface the player already walks, live by
     * construction. Only when no block touches directly does the slice sit diagonal or gapped in the gate box; then
     * the FIRST diagonal contact, in fixed scan order, gets the one- or two-tall pillar up from the completed slice
     * ({@link #offerDiagonalPillars}), and the slice suspends behind the commitment
     * ({@link SliceManager#pillarCommitted}), re-admitted - in direct contact this time - when the pillar
     * lands. Anything else - no contact at all, a touching block that fails to imprint connected, a pillar base that
     * does not come up connected - is a broken forcing and fails loudly.
     */
    private void handleProximityUnlock(SliceManager.Unlock freed, BetterBlockPos justCompleted) {
        if (justCompleted == null) {
            throw new IllegalStateException("proximity unlock of " + freed.blocks + " arrived outside a slice completion");
        }
        boolean touched = false, imprintedConnected = false;
        for (BetterBlockPos block : freed.blocks) {
            if (placed.contains(block) || !touchesSlice(block, justCompleted)) {
                continue; // a re-pillared slice re-emits its whole block list, placed blocks and all
            }
            touched = true;
            Work work = register(block);
            if (work == null) {
                // the block was registered by an earlier release of this slice and has been sitting parked or imprinted
                // ever since (a re-pillared slice: its first pillar vanished under it). The imprint that matters is
                // whatever it holds NOW - the pillar's own landing already collapsed it onto the fresh perch.
                work = registered.get(block);
            }
            if (work != null && work.playerStance != null && navmesh.connected(work.playerStance, playerSuperposition)) {
                imprintedConnected = true;
            }
        }
        if (imprintedConnected) {
            return;
        }
        if (touched) {
            throw new IllegalStateException("proximity-unlocked slice " + freed.blocks + " touches the just-completed"
                    + " slice at " + justCompleted + " but no touching block imprinted on a stance connected to the"
                    + " player at " + playerSuperposition);
        }
        // every shortest viable contact, in discovery order: production commits to the first, and the fuzzed mode
        // picks uniformly - the contact-with-justCompleted requirement and the shortest-column rank are the rule,
        // WHICH qualifying block carries the pillar is not
        List<BetterBlockPos[]> tiedPillars = new ArrayList<>();
        List<BetterBlockPos> tiedBlocks = new ArrayList<>();
        for (BetterBlockPos block : freed.blocks) {
            offerDiagonalPillars(block, justCompleted, tiedPillars, tiedBlocks);
        }
        if (tiedPillars.isEmpty()) {
            throw new IllegalStateException("proximity-unlocked slice " + freed.blocks + " has no direct or diagonal"
                    + " contact with the just-completed slice at " + justCompleted + " to force a connection from");
        }
        int pick = testOnlyRandomNearestWork == null ? 0 : testOnlyRandomNearestWork.nextInt(tiedPillars.size());
        BetterBlockPos[] pillar = tiedPillars.get(pick);
        BetterBlockPos pillaredBlock = tiedBlocks.get(pick);
        if (TRACE)
            System.err.println("SCAFFOLD-ONTO " + freed.blocks + " via forced pillar " + java.util.Arrays.toString(pillar) + " onto " + justCompleted);
        recordPillarChoice(pillaredBlock, pillarShape(pillaredBlock, pillar), pillar, true);
        List<SliceManager.Unlock> shed = sliceManager.pillarCommitted(freed.blocks.get(0), Arrays.asList(pillar));
        refreshPillarHandles();
        admitUnlocks(shed, null);
        // The base must be live: its handle minted (nothing outstanding anywhere in its column) and its cell
        // connected to the player - the pillar rises from the completed surface the player stands on, not from
        // some cell serviced eventually, and the whole column runs from here in one stroke. Checked at the END of
        // the batch, not here: a sibling slice freed by the same completion is routinely what an upper cell of
        // this very column waits for, and until ITS pillar choice lands (a later turn of this same loop) that
        // wait reads as an outsider hold on the base. The forcing is a fact about the batch, so judge it there.
        forcedBases.add(pillar[0]);
    }

    /**
     * Direct face contact with the just-completed surface: resting on it, or - when {@code justCompleted} is the top
     * cell of the pillar that re-admitted this slice ({@link SliceManager#pillarLanded}) - cardinally beside it. A
     * schematic completion only ever offers the resting contact (its gates sit strictly below), so the lateral test
     * fires solely for the diagonal pillar shapes' top cells, which live in no slice and match by the cell itself.
     */
    private boolean touchesSlice(BetterBlockPos block, BetterBlockPos justCompleted) {
        if (block.down().equals(justCompleted) || sliceManager.sameSlice(justCompleted, block.down())) {
            return true;
        }
        for (Face face : Face.HORIZONTALS) {
            if (block.offset(face.toMC()).equals(justCompleted)) {
                return true;
            }
        }
        return false;
    }

    /**
     * The gate-box contact geometries that need a pillar, offered to the forced-pillar tie: a gap straight below
     * (one scaffold in the gap, the work jump-placed from atop it), then per cardinal face a diagonal one below
     * (one scaffold beside the work, sneak-placed from atop) or two below (the same, atop a two-tall pillar). The
     * support must be a block of the just-completed slice; the pillar cells must be clear (never rise through solid
     * terrain or a schematic cell, placed or pending) and the base standable for the jump-place that starts it.
     * Like {@link #offerPillarCandidate}, a shorter column outranks and equals join the tie.
     */
    private void offerDiagonalPillars(BetterBlockPos block, BetterBlockPos justCompleted,
                                      List<BetterBlockPos[]> tiedPillars, List<BetterBlockPos> tiedBlocks) {
        BetterBlockPos[] gap = {block.down()};
        if (sliceManager.sameSlice(justCompleted, block.down().down()) && pillarViable(gap)) {
            offerForcedPillar(gap, block, tiedPillars, tiedBlocks);
        }
        for (Face face : Face.HORIZONTALS) {
            BetterBlockPos beside = block.offset(face.toMC());
            BetterBlockPos[] d1 = {beside};
            if (sliceManager.sameSlice(justCompleted, beside.down()) && pillarViable(d1)) {
                offerForcedPillar(d1, block, tiedPillars, tiedBlocks);
            }
            BetterBlockPos[] d2 = {beside.down(), beside};
            if (sliceManager.sameSlice(justCompleted, beside.down().down()) && pillarViable(d2)) {
                offerForcedPillar(d2, block, tiedPillars, tiedBlocks);
            }
        }
    }

    private static void offerForcedPillar(BetterBlockPos[] pillar, BetterBlockPos block,
                                          List<BetterBlockPos[]> tiedPillars, List<BetterBlockPos> tiedBlocks) {
        if (!tiedPillars.isEmpty() && pillar.length > tiedPillars.get(0).length) {
            return;
        }
        if (!tiedPillars.isEmpty() && pillar.length < tiedPillars.get(0).length) {
            tiedPillars.clear();
            tiedBlocks.clear();
        }
        tiedPillars.add(pillar);
        tiedBlocks.add(block);
    }

    private boolean pillarViable(BetterBlockPos[] pillar) {
        for (BetterBlockPos cell : pillar) {
            if (solidWhenScaffoldFree(cell) || schematic.contains(cell)) {
                return false;
            }
        }
        return standableWhenScaffoldFree(pillar[0]);
    }

    /**
     * The world the pillar search must reason about, which is not quite the world right now: a cell a bundle is
     * currently standing on reads as AIR, because that is what it will be by the next scheduler state - and the next
     * scheduler state is when this pillar gets built. Two consequences, both wanted. A pillar never ROOTS on another
     * pillar (the floor would be gone under its base before it ran), and a pillar may freely reuse the cells of one
     * still standing (it will rebuild them itself - see
     * aTransientPillarCellIsRebuiltRatherThanReusedAsTheNextPillarsBase). Reading solidity as it stands instead gives
     * the opposite of both, and the opposite of both is wrong.
     */
    private boolean solidWhenScaffoldFree(BetterBlockPos cell) {
        return navmesh.hasBlock(cell) && !navmesh.isStandingScaffold(cell);
    }

    private boolean standableWhenScaffoldFree(BetterBlockPos cell) {
        return solidWhenScaffoldFree(cell.down())
                && !solidWhenScaffoldFree(cell) && !solidWhenScaffoldFree(cell.up());
    }

    private static String pillarShape(BetterBlockPos block, BetterBlockPos[] pillar) {
        if (pillar.length == 1 && pillar[0].equals(block.down())) {
            return "gap";
        }
        if (pillar.length == 1 && pillar[0].y == block.y
                && Math.abs(pillar[0].x - block.x) + Math.abs(pillar[0].z - block.z) == 1) {
            return "diag1";
        }
        if (pillar.length == 2 && pillar[1].y == block.y && pillar[0].equals(pillar[1].down())
                && Math.abs(pillar[1].x - block.x) + Math.abs(pillar[1].z - block.z) == 1) {
            return "diag2";
        }
        throw new IllegalStateException("pillar " + Arrays.toString(pillar)
                + " is not a gap/diag1/diag2 shape for " + block);
    }

    /**
     * Trace metadata for a commitment the burst is not going to run - the inverse of
     * {@link #recordPillarChoice}, and it must be recorded BEFORE the burst starts. Several columns can share a base and
     * therefore their first cells, so a replay told only afterwards which ones were dropped cannot tell which column the
     * cells it just watched go up belonged to. Said first, it can.
     */
    private void recordPillarAbandon(PillarChoice choice) {
        PlanStep trigger = plan.get(plan.size() - 1);
        if (trigger.type == PlanStep.Type.WALK_TO) {
            throw new IllegalStateException("pillar abandonment for " + choice.target
                    + " was not made at a physical step boundary");
        }
        trigger.pillarAbandonsAfter.add(choice);
    }

    private PillarChoice recordPillarChoice(BetterBlockPos target, String shape,
                                            BetterBlockPos[] cells, boolean forced) {
        if (plan.isEmpty()) {
            throw new IllegalStateException("pillar choice for " + target + " predates every plan step");
        }
        PlanStep trigger = plan.get(plan.size() - 1);
        if (trigger.type != PlanStep.Type.PLACE_AT
                && trigger.type != PlanStep.Type.PLACE_SCAFFOLD_AT
                && trigger.type != PlanStep.Type.UNSCAFFOLD_AT) {
            throw new IllegalStateException("pillar choice for " + target
                    + " was not made synchronously after a placement or a vanishing");
        }
        if (sliceManager.begunAt(target)) {
            throw new IllegalStateException("pillar commitment would re-lock begun slice at " + target
                    + "; begun work must remain on its permanent same-level frontier");
        }
        PillarChoice choice = new PillarChoice(target, shape, cells, forced);
        trigger.pillarChoicesAfter.add(choice);
        // the live half of the record: the chain the bundle will execute, indexed by its base (what the greedy selects)
        // and by every cell (so a cell surfacing outside its bundle can be named). A cell two slices share keeps the
        // later choice in pillarByCell; pillarsByBase keeps both, so both served slices are still delivered.
        for (BetterBlockPos cell : choice.cells) {
            pillarByCell.put(cell, choice);
        }
        pillarsByBase.computeIfAbsent(choice.cells.get(0), k -> new ArrayList<>()).add(choice);
        return choice;
    }

    /**
     * The peel-unlock obligation (PLAN §9.5): the slice lies back at its baseline, so its work dead-imprints now
     * (forceImprint) - the stance may be in a dead component, and the height-ordered work set is what brings the
     * player back to it on a scheduled descent. A slice with no imprintable work at all - a dangler whose only solid
     * neighbour is above it, its unlock delayed past its gate's completion by a band that read its column as enclosed -
     * cannot be returned to; it is pillared up to and suspended behind the commitment
     * ({@link #scaffoldOnto} / {@link SliceManager#pillarCommitted}).
     * <p>
     * The MINT INVARIANT: work is never minted above the player's feet. A slice released above them (its supports all
     * sit two levels down - the gap/diagonal geometry, so no direct dependency existed for a danger hold to delay)
     * never takes the register path, even if some block of it happens to touch something solid: it is always pillared
     * and re-locked, so the work that actually mints is the pillar's base, at or below the feet. Every work is
     * therefore born with its approach plane inside the escape plane the placement just verified.
     */
    private void handlePeelUnlock(SliceManager.Unlock freed) {
        int releaseY = freed.blocks.get(0).y;
        if (releaseY > playerSuperposition.y) {
            assert releaseY == playerSuperposition.y + 1
                    : "peel release " + freed.blocks + " is more than one level above player " + playerSuperposition;
            assert freed.seeded
                    : "unseeded peel release " + freed.blocks + " escaped its direct-support reservation above player "
                    + playerSuperposition;
        }
        boolean anyImprinted = false;
        if (releaseY <= playerSuperposition.y) {
            for (BetterBlockPos block : freed.blocks) {
                if (supportable(navmesh, block)) {
                    Work work = register(block, true);
                    if (work != null && work.playerStance != null) {
                        anyImprinted = true;
                    }
                }
            }
        }
        if (!anyImprinted) {
            if (deferredPillars != null) {
                deferredPillars.add(freed); // decide the pillar once the chain overhead is gone
                return;
            }
            pillarUpTo(freed.blocks);
        }
    }

    /**
     * Run the pillar search for a slice with no imprintable stance and suspend it behind the chosen commitment. Two
     * things are re-asked rather than assumed, because this can run a moment after the release that provoked it (a
     * bundle's chain had to come down first): the slice may have gained a live stance from ordinary adjacency in the
     * meantime, and it may have been re-locked - by a reserve freeze - in which case its own re-emission will bring it
     * back and there is nothing to decide. Blocks placed in the meantime are dropped from the search: a pillar is
     * built to reach what is still owed.
     */
    private void pillarUpTo(List<BetterBlockPos> sliceBlocks) {
        List<BetterBlockPos> unplaced = new ArrayList<>();
        for (BetterBlockPos block : sliceBlocks) {
            if (placed.contains(block)) {
                continue;
            }
            Work work = registered.get(block);
            if (work != null && work.playerStance != null) {
                return;
            }
            unplaced.add(block);
        }
        if (unplaced.isEmpty() || !sliceManager.readyForPillarCommit(unplaced.get(0))) {
            return;
        }
        for (BetterBlockPos block : unplaced) {
            // the retire criterion, asked before committing rather than repaired after: a block whose stance the
            // ordinary serve can use right now ({@link Navmesh#registerNewlyUnlockedWork}'s connected class) needs
            // no pillar - register it and let the menu have it. Same test as retireStaleCommitments, so a fresh
            // commitment is never stale at birth.
            if (new Work(block).potentialStances().stream()
                    .anyMatch(s -> navmesh.canStand(s) && navmesh.connected(s, playerSuperposition))) {
                Work existing = registered.get(block);
                if (existing != null) {
                    // a parked work (register no-ops on it): wake it onto the connected stance it just gained
                    navmesh.registerNewlyUnlockedWork(existing, playerSuperposition, false);
                } else {
                    register(block);
                }
                return;
            }
        }
        scaffoldOnto(unplaced);
    }

    /**
     * Decide the transient pillar that reaches a peel slice with no imprintable stance, and commit to it. We pillar
     * from a gap straight below (one scaffold, the work jump-placed from atop it), or a face-lateral diagonal one or
     * two below (a one- or two-tall pillar, sneak-placed from atop). Every candidate is ranked by {@link #pillarScore},
     * and the most reachable base wins: the player's component (2), else one the return schedule already visits (1),
     * else any standable base (0) - a dead base is a last resort, not a refusal. Equally reachable candidates rank
     * by shortest column; which of the remaining equals carries the pillar is a plain tie, broken by discovery
     * order (and randomized by the fuzzed mode, which must spell the same order strings without it). A base whose column can run
     * immediately mints its handle now; one staged behind an unfinished schematic slice - in its own open-sky gate
     * box, or in the box of a cell higher up its column - mints when that lands ({@link #refreshPillarHandles}).
     * Only a base that is geometrically impossible everywhere (-1: a corner-diagonal seed over a void, the bridging
     * problem) fails loudly. In every case the slice is suspended behind the commitment
     * ({@link SliceManager#pillarCommitted}), retained by the bundle until it is serviced.
     */
    private void scaffoldOnto(List<BetterBlockPos> blocks) {
        // every maximal-score candidate, in discovery order: production commits to the first (a deterministic
        // tie-break, like nearest-work), and the fuzzed mode picks uniformly among them - the score classes are
        // the rule, WHICH equal-score base carries the pillar is not
        List<BetterBlockPos[]> tiedPillars = new ArrayList<>();
        List<BetterBlockPos> tiedBlocks = new ArrayList<>();
        List<String> tiedShapes = new ArrayList<>();
        int bestScore = -1; // -1 is geometrically impossible; a standable dead base (0) is the last resort
        for (BetterBlockPos block : blocks) {
            // straight below, one air between: one scaffold in the gap, and the work is jump-placed from atop it -
            // but only when the buried cell can be broken again ({@link #gapEverBreakable})
            BetterBlockPos[] gap = {block.down()};
            if (gapEverBreakable(block)) {
                bestScore = offerPillarCandidate(pillarScore(block.down().down(), gap), bestScore,
                        gap, block, "gap", tiedPillars, tiedBlocks, tiedShapes);
            }
            for (Face face : Face.HORIZONTALS) {
                BetterBlockPos beside = block.offset(face.toMC());
                // face-lateral diagonal one below: a single scaffold beside the work, sneak-placed from atop it. The
                // MINT INVARIANT bounds it: this base mints as work at insertion (its gate box is already clear), so
                // it may not sit above the player's feet - only a stale scaffold at the freed slice's level-1 could
                // even offer such a rooting, and the gap/d2 shapes (bases strictly below the slice) cover it instead.
                BetterBlockPos[] d1 = {beside};
                if (beside.y <= playerSuperposition.y) {
                    bestScore = offerPillarCandidate(pillarScore(beside.down(), d1), bestScore,
                            d1, block, "diag1", tiedPillars, tiedBlocks, tiedShapes);
                }
                // face-lateral diagonal two below: pillar two, the same sneak-place from atop
                BetterBlockPos[] d2 = {beside.down(), beside};
                bestScore = offerPillarCandidate(pillarScore(beside.down().down(), d2), bestScore,
                        d2, block, "diag2", tiedPillars, tiedBlocks, tiedShapes);
            }
        }
        if (tiedPillars.isEmpty()) {
            // Unreachable by the seed dichotomy. An above-feet release (the one case that suppresses diag1) fires
            // at the placement completing its last gate slice, at level-2 under some block's plus - the seeded
            // wake's landing. The column of that gate cell holds nothing schematic at level-1: a level-1 gate over
            // it would still be waiting, slice-granularly, on the slice just completed. If the column is a block's
            // own, that block's gap is standable there and gapEverBreakable passes (a full side-down ring would
            // likewise still be waiting on this slice); if it is a side column with air at slice level, the
            // two-tall diagonal rises through it. Foot-level releases keep every shape, diag1 included.
            throw new IllegalStateException("SANITY: slice " + blocks
                    + " offers no gap/diagonal pillar from any standable base. This exception is thought to be unreachable?");
        }
        int pick = testOnlyRandomNearestWork == null ? 0 : testOnlyRandomNearestWork.nextInt(tiedPillars.size());
        BetterBlockPos[] bestPillar = tiedPillars.get(pick);
        BetterBlockPos bestBlock = tiedBlocks.get(pick);
        String bestShape = tiedShapes.get(pick);
        if (TRACE)
            System.err.println("SCAFFOLD-ONTO " + blocks + " via pillar " + java.util.Arrays.toString(bestPillar) + " score=" + bestScore);
        PillarChoice committed = recordPillarChoice(bestBlock, bestShape, bestPillar, false);
        List<SliceManager.Unlock> shed = sliceManager.pillarCommitted(blocks.get(0), Arrays.asList(bestPillar));
        refreshPillarHandles();
        BetterBlockPos base = bestPillar[0];
        assert base.y <= playerSuperposition.y
                : "pillar base " + base + " minted above player " + playerSuperposition;
        if (pillarHandles.containsKey(base)) {
            assert navmesh.testOnlyImprintedWorks().stream()
                    .anyMatch(work -> work.pillarBase && work.blockPos.equals(base))
                    : "live pillar base " + base + " did not force-imprint its handle";
        } else {
            assert !columnRunnable(committed)
                    : "committed pillar base " + base + " has a runnable column but no live handle";
        }
        admitUnlocks(shed, null);
    }

    /**
     * May a gap scaffold under {@code block} ever be broken again? The burst buries it - the served block lands on
     * top of it and its base is solid below - so its only exposed faces are the four sides at the block's level-1,
     * and the breaking stance is atop the block: a sneak off some edge, which needs one cardinal direction fully
     * air at the block's side and at that side's down. Both cells are decidable at commit time: a same-level
     * schematic side is a slice-mate of the block (unplaced for as long as the burst runs), anything solid now
     * stays solid, and a schematic side-down sits in the block's own gate box, so it is BUILT by the time the block
     * places. A gap with no such direction would be entombed the instant it is stood on, so it is not offered at
     * all, and the diagonal shapes carry the slice instead.
     */
    private boolean gapEverBreakable(BetterBlockPos block) {
        for (Face face : Face.HORIZONTALS) {
            BetterBlockPos side = block.offset(face.toMC());
            if (!navmesh.hasBlock(side) && !navmesh.hasBlock(side.down()) && !schematic.contains(side.down())) {
                return true;
            }
        }
        return false;
    }

    /**
     * One candidate offered to {@link #scaffoldOnto}'s selection, ranked by (score, then FEWEST cells - the
     * shortest column, the same preference {@link #shortestRunnableChoice} applies at serve time): a strictly
     * better candidate restarts the tie list, an equal one joins it, a worse one is dropped. Returns the running
     * best score.
     */
    private static int offerPillarCandidate(int score, int bestScore, BetterBlockPos[] pillar, BetterBlockPos block,
                                            String shape, List<BetterBlockPos[]> tiedPillars,
                                            List<BetterBlockPos> tiedBlocks, List<String> tiedShapes) {
        if (score < 0 || score < bestScore) {
            return bestScore;
        }
        if (score == bestScore && pillar.length > tiedPillars.get(0).length) {
            return bestScore;
        }
        if (score > bestScore || pillar.length < tiedPillars.get(0).length) {
            tiedPillars.clear();
            tiedBlocks.clear();
            tiedShapes.clear();
        }
        tiedPillars.add(pillar);
        tiedBlocks.add(block);
        tiedShapes.add(shape);
        return score;
    }

    /**
     * A pillar is committed only while its target has no stance, and the suspension it imposes blinds the ordinary
     * neighbor-sweep registration - so a placement that gives a suspended target a real stance would otherwise go
     * unnoticed, and the burst would later raise cells nobody needs and serve from a foreign stance. Retire such
     * commitments at the same boundary that re-reads everything else: any committed column whose target now has a
     * standable stance is abandoned, and the target goes back to the ordinary serve path (registered on the stance
     * it just gained). This is what pins the burst to its column: a bundle that actually runs raises cells whose
     * top IS the serve stance, one or two cells, the block, the cells vanished - never a walk inside.
     */
    private void retireStaleCommitments() {
        List<PillarChoice> stale = new ArrayList<>();
        for (List<PillarChoice> choices : pillarsByBase.values()) {
            for (PillarChoice choice : choices) {
                // the ordinary serve's own preference class ({@link Navmesh#registerNewlyUnlockedWork}: a stance
                // connected to the player is built inline) - a standable-but-disconnected stance still needs its
                // pillar, so only a connected one makes the commitment stale
                if (new Work(choice.target).potentialStances().stream()
                        .anyMatch(s -> navmesh.canStand(s) && navmesh.connected(s, playerSuperposition))) {
                    stale.add(choice);
                }
            }
        }
        for (PillarChoice choice : stale) {
            BetterBlockPos base = choice.cells.get(0);
            List<PillarChoice> choices = pillarsByBase.get(base);
            choices.remove(choice);
            if (choices.isEmpty()) {
                pillarsByBase.remove(base);
                Work handle = pillarHandles.remove(base);
                if (handle != null) {
                    navmesh.retractWork(handle);
                }
            }
            for (BetterBlockPos cell : choice.cells) {
                pillarByCell.remove(cell);
            }
            recordPillarAbandon(choice);
            sliceManager.pillarAbandoned(choice.target);
            for (BetterBlockPos block : sliceManager.sliceBlocks(choice.target)) {
                if (placed.contains(block) || !supportable(navmesh, block)) {
                    continue;
                }
                Work existing = registered.get(block);
                if (existing != null) {
                    if (existing.playerStance == null) {
                        // a parked work (register no-ops on it): wake it onto the stance it just gained
                        navmesh.registerNewlyUnlockedWork(existing, playerSuperposition, false);
                    }
                } else {
                    register(block);
                }
            }
        }
    }

    /**
     * Re-read every committed bundle against the ledger and put exactly the runnable ones on the menu, each handle
     * pinned to the column its selection would run: a base whose shortest runnable column ({@link #columnRunnable})
     * serves the handle's {@link Work#netBlock} keeps it; a base with no runnable column is STAGED - its handle, if
     * any, is withdrawn so nothing selects or returns to it while the bundle cannot run; and a base whose shortest
     * runnable column now serves a DIFFERENT block is withdrawn the same way and minted afresh, because everything
     * judged about the handle - imprint, penalty, deadness mark - described the old net block (a reserve freeze
     * migrating onto the served block, or a shorter column thawing, can re-point a base between placements). Like the
     * direct-support reservation this binds by STATE and is re-read at every placement boundary ({@link #placeWork})
     * and at every commitment, so the thaw needs no bookkeeping of its own: the placement that completes a cell's
     * gate-box slice or a frozen target's drain is the boundary whose refresh mints the handle back.
     */
    private void refreshPillarHandles() {
        retireStaleCommitments();
        for (Map.Entry<BetterBlockPos, List<PillarChoice>> entry : pillarsByBase.entrySet()) {
            BetterBlockPos base = entry.getKey();
            PillarChoice serving = shortestRunnableChoice(entry.getValue());
            Work handle = pillarHandles.get(base);
            if (handle != null && (serving == null || !serving.target.equals(handle.netBlock))) {
                pillarHandles.remove(base);
                navmesh.retractWork(handle);
                handle = null;
            }
            if (serving != null && handle == null) {
                handle = new Work(base, serving.target);
                pillarHandles.put(base, handle);
                navmesh.registerNewlyUnlockedWork(handle, playerSuperposition, true);
            }
        }
    }

    /**
     * Rank a candidate pillar by how reachable its base cell is, the §7.3.e heuristic: prefer to pillar from where the
     * player can walk right now (2), else from a component already holding work so a scheduled return services it (1),
     * else a dead component (0) - usable as a last resort, since a gate-clean base force-imprints there immediately,
     * while a gated base stays on its released owner's critical path until it force-imprints. {@code -1} means
     * geometrically impossible - no solid support, a pillar
     * cell that is not clear air (never rise through a pending schematic cell), or a base the player could not even
     * stand on to jump-place. Preferring the reachable base is what stops the pillar being planted on an abandoned
     * tower the player has already returned away from when a nearer footing exists.
     */
    private int pillarScore(BetterBlockPos support, BetterBlockPos[] pillar) {
        if (!solidWhenScaffoldFree(support)) {
            return -1;
        }
        for (BetterBlockPos cell : pillar) {
            if (solidWhenScaffoldFree(cell) || schematic.contains(cell)) {
                return -1;
            }
        }
        BetterBlockPos base = pillar[0];
        if (!standableWhenScaffoldFree(base)) {
            return -1;
        }
        return stanceReach(base);
    }

    /**
     * How reachable a standable cell is: 2 if it is in the player's component right now, 1 if its component already
     * holds imprinted work (a scheduled return will visit it), 0 otherwise (dead and empty).
     */
    private int stanceReach(BetterBlockPos stance) {
        if (!navmesh.canStand(stance)) {
            return 0; // a cell a bundle is standing on right now: no vertex to ask about, and dead is the safe reading
        }
        if (navmesh.connected(stance, playerSuperposition)) {
            return 2;
        }
        Navmesh.SubtreeSummary summary = navmesh.lookupRootNodeSummary(stance);
        return summary != null && summary.hasWork() ? 1 : 0;
    }

    /**
     * The return maneuver to the highest imprinted work left anywhere on the mesh (§9.5's schedule, read straight off
     * the navmesh's height-ordered work set - no promise marks to mint, repair, or invalidate, because the peel order
     * already keeps every pending work's plane flat-open until it is placed). Walk to the {@link #escapeStance escape
     * guarantee} first and launch from there, so the maneuver is always a descent (a fall), never an ascent (PLAN
     * §8.5), from a plane KNOWN open to the exterior - usually the same cell as the component's raw maxY roof, but
     * carrying the openness guarantee that an arbitrary high stance (pre-existing structure welded into the component)
     * does not. When the target's own stance sits higher than the guarantee (Type B), reunite at the LOWEST work of
     * its component instead and let ordinary walking climb the rest - a work stance is guaranteed escapable, so it is
     * a safe reunion where an arbitrary transit cell is not. Only when even the lowest work sits above the guarantee
     * (no work is a reachable landing) do we fall back to the flat leap onto a jump-place exactly at the guarantee
     * level; a component with nothing at or below either genuinely needs scaffold, which v0 does not have: refuse
     * rather than emit an unexecutable plan. The reunion searches consume
     * {@link Navmesh.SubtreeSummary#minWorkY}, existence-distributive so nearestMatchingVertex can find it. Returns
     * false when no work is owed anywhere.
     */
    private boolean returnToNextWork(Navmesh.SubtreeSummary area) {
        if (escapeStance == null) {
            // a maneuver never starts inside another maneuver's window: the window closes at a placement, and the
            // scheduler only returns from placement-bearing iterations (probed: zero mid-window returns suite-wide)
            throw new IllegalStateException("returnToNextWork inside the maneuver window - no escape guarantee");
        }
        Work target = navmesh.highestImprintedWork();
        if (target == null) {
            return false;
        }
        if (TRACE) {
            System.err.println("RETURN player=" + playerSuperposition + " roof=" + (area == null ? "n/a" : area.maxY)
                    + " esc=" + escapeStance + " target=" + target.blockPos + " stance=" + target.playerStance + " pillar=" + target.pillarBase);
            for (Work w : navmesh.testOnlyImprintedWorks()) {
                System.err.println("   owed " + (w.pillarBase ? "pillar   " : "block    ") + w.blockPos + " stance=" + w.playerStance
                        + " connToTarget=" + navmesh.connected(w.playerStance, target.playerStance)
                        + " connToPlayer=" + navmesh.connected(w.playerStance, playerSuperposition));
            }
            Navmesh.SubtreeSummary gc = navmesh.lookupRootNodeSummary(start);
            System.err.println("   groundComp(start=" + start + ") maxY=" + (gc == null ? "-" : gc.maxY)
                    + " connToPlayer=" + navmesh.connected(start, playerSuperposition));
        }
        BetterBlockPos arrival = target.playerStance;
        // A jump-place target's stance IS its own cell, whose (y,y+1) plane the peel order does not keep clear (only
        // (y+1,y+2) above the work is guaranteed open). So descend onto it: travel the guaranteed-open (y+1,y+2) plane
        // and drop the last block down onto the work's cell. A side-place target already stands in the open plane.
        boolean descendOntoWork = arrival.equals(target.blockPos);
        if (navmesh.connected(arrival, playerSuperposition)) {
            throw new IllegalStateException("the player's area reads workless but the work at " + target.blockPos
                    + " is imprinted at " + arrival + " in the same component");
        }
        if (area != null) {
            if (!escapeStance.equals(playerSuperposition) && !navmesh.connected(escapeStance, playerSuperposition)) {
                throw new IllegalStateException("the escape guarantee stance " + escapeStance
                        + " is unreachable from " + playerSuperposition + " at launch - the severance re-base missed a cut");
            }
            int approachY = descendOntoWork ? arrival.y + 1 : arrival.y; // a descend-onto approach travels one level up
            if (approachY > escapeY) {
                // The target sits above the guarantee. The descent guard rules out one cause (descending PAST
                // an owed work), but not the other: a PEEL-UNLOCK-born-above work - a ring whose slice unlocks above
                // the player only after the interior it wraps drains (Rule G-4). The player is necessarily low then
                // (it just drained the interior), so this is by design, reached by returning to the unsealed floor,
                // not a stranding to prevent. Reunite at the LOWEST work of the target's component (a work stance is
                // guaranteed escapable - the peel order keeps its plane open); let ordinary walking climb to the top.
                Navmesh.SubtreeSummary component = navmesh.lookupRootNodeSummary(target.playerStance);
                int lowestWorkY = component.minWorkY;
                Work low = navmesh.nearestWork(target.playerStance, summary -> summary.minWorkY == lowestWorkY);
                arrival = low.playerStance;
                descendOntoWork = arrival.equals(low.blockPos);
                approachY = descendOntoWork ? arrival.y + 1 : arrival.y;
            }
            if (approachY > escapeY) {
                // Even the lowest work is above the guarantee. The one benign reason for that: the highest work is a
                // jump-place sitting EXACTLY at the guarantee level, and descend-onto's +1 is the ONLY thing that put
                // its approach above (a level leap from one pillar to the adjacent one). A plain FLAT return to its
                // own stance lands at the guarantee level - no altitude bump - and the peel order keeps that plane open.
                if (target.playerStance.equals(target.blockPos) && escapeY == target.blockPos.y) {
                    arrival = target.playerStance;
                    descendOntoWork = false;
                } else {
                    // Unreachable under the descent invariant (the loop-top check plus the commit-time guard keep the
                    // lowest work of every highest-owed component at or below the escape), EXCEPT one residual edge
                    // the invariant's block-level comparison does not close: a jump-form lowest work sitting EXACTLY
                    // at the escape level in a component whose highest work is above it - its descend-onto corridor
                    // is one above the escape, and the flat leap covers only the target itself. No corpus witness
                    // reaches it; if one ever does, the fix is generalizing the flat leap to the reunion landing, not
                    // weakening this refusal: an arbitrary transit cell carries no openness guarantee to land on.
                    throw new IllegalStateException("work at " + target.blockPos + " sits above the escape guarantee "
                            + escapeStance + " and its component offers no landing at or below it - the descent"
                            + " invariant admits no such state except the jump-form-at-escape-level edge");
                }
            }
            int corridorY = descendOntoWork ? arrival.y + 1 : arrival.y;
            if (corridorY > escapeY) {
                throw new IllegalStateException("return corridor " + arrival + " (level " + corridorY
                        + ") is not covered by the escape guarantee " + escapeStance + " - the descent invariant broke");
            }
            if (!escapeStance.equals(playerSuperposition)) { // a walk to where the feet already are is no step at all
                plan.add(new PlanStep(PlanStep.Type.WALK_TO, escapeStance));
            }
        }
        plan.add(new PlanStep(PlanStep.Type.RETURN_MANEUVER_TO, arrival, descendOntoWork));
        playerSuperposition = arrival;
        if (descendOntoWork) {
            // the null window: the corridor the maneuver walked sits one above the arrival and becomes a real
            // escape plane only once the arrival's work is placed and the player stands on it. Until a placement
            // seeds the pair fresh, there is NO escape guarantee - the loop-top guard and the veto run on
            // connectivity alone (probed identical across every window in the suite).
            escapeStance = null;
            escapeY = Integer.MIN_VALUE;
        } else {
            escapeStance = arrival; // the new residency's seed: the landing stance at its own plane, flat
            escapeY = arrival.y;
        }
        return true;
    }

    /**
     * A block is placeable (v0) once any of its six neighbours is solid - something to place against.
     */
    static boolean supportable(Navmesh navmesh, BetterBlockPos block) {
        for (Face face : Face.VALUES) {
            if (navmesh.hasBlock(block.offset(face.toMC()))) {
                return true;
            }
        }
        return false;
    }
}
