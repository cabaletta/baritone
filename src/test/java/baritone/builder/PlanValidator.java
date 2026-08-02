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

import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Replays a finished {@link Planner} plan step by step against a fresh navmesh and re-derives its legality from
 * physics - the PLAN §13 validator posture: never trust the planner's own bookkeeping. Throws {@link AssertionError}
 * describing the first violation, else returns. Shared by {@link PlannerTest} (one drawn case at a time) and
 * {@link PlannerFuzzTest} (many generated ones) so the two can never drift.
 * <p>
 * When {@code BUILDER_TRACE_DUMP} (env) or {@code builder.traceDump} (system property) names a directory, every plan
 * that validates clean is also dumped there as a text trace (terrain, schematic, start, placements, pillar vanishings,
 * complete imprinted work-menu snapshots, and historical pillar commitments) - the PLAN §13 conformance-harness feed,
 * replayed by {@code lean/Conformance.lean}.
 */
final class PlanValidator {

    private PlanValidator() {
    }

    static void validate(AsciiWorld world, List<Planner.PlanStep> plan) {
        validateInner(world, plan);
        dumpTrace(world, plan);
    }

    static void validateWithoutTrace(AsciiWorld world, List<Planner.PlanStep> plan) {
        validateInner(world, plan);
    }

    private static void validateInner(AsciiWorld world, List<Planner.PlanStep> plan) {
        Navmesh replay = world.buildNavmesh();
        BetterBlockPos player = world.start;
        Set<BetterBlockPos> scaffolds = new HashSet<>();
        EscapeAudit audit = EscapeAudit.begin(world, plan);
        assertOpenSkyOverPendingSchematic(replay, world);
        for (Planner.PlanStep step : plan) {
            switch (step.type) {
                case WALK_TO:
                    check(replay.canStand(step.pos), "walk target " + step.pos + " not standable");
                    check(replay.connected(player, step.pos), "walk target " + step.pos + " not reachable from " + player);
                    player = step.pos;
                    break;
                case PLACE_AT:
                    check(!replay.hasBlock(step.pos), "placing into solid " + step.pos);
                    check(new Work(step.pos).potentialStances().contains(player), "player at " + player + " is not a stance of " + step.pos);
                    check(Planner.supportable(replay, step.pos), "no support face at " + step.pos);
                    replay.testOnlyManualPlace(step.pos);
                    player = step.pos.up();
                    check(replay.canStand(player), "player stranded unstandable atop " + step.pos);
                    assertGateBoxBelow(replay, world, step.pos);
                    assertOpenToTheOutside(replay, world, scaffolds, "ambiently never stuck", player);
                    if (audit != null) {
                        audit.onPlace(replay, world, scaffolds, player, false);
                    }
                    break;
                case PLACE_SCAFFOLD_AT:
                    check(!replay.hasBlock(step.pos), "scaffold into solid " + step.pos);
                    check(!world.schematic.contains(step.pos), "scaffold occupies a schematic cell " + step.pos);
                    check(player.equals(step.pos), "a scaffold is jump-placed at the player's own feet: player " + player + " vs " + step.pos);
                    replay.testOnlyManualPlace(step.pos);
                    scaffolds.add(step.pos);
                    player = step.pos.up();
                    check(replay.canStand(player), "player stranded unstandable atop scaffold " + step.pos);
                    // The gate box binds a scaffold exactly as it binds a schematic placement, and for a stronger
                    // reason: it is the hgate side condition on lean/Rules.lean's .scaffold EVENT, so a jump-place over
                    // an unbuilt schematic block in its own gate box is outside the model no matter how briefly the cell
                    // stands. Bundling buys nothing here.
                    assertGateBoxBelow(replay, world, step.pos);
                    assertOpenToTheOutside(replay, world, scaffolds, "ambiently never stuck", player);
                    if (audit != null) {
                        audit.onPlace(replay, world, scaffolds, player, true);
                    }
                    break;
                case UNSCAFFOLD_AT:
                    // Deliberately permissive for now: scaffolding may vanish anywhere, at any time, with no reach,
                    // position, or line-of-sight test. The physical break happens whenever the player's body next
                    // contacts the cell - always from a cardinally adjacent cell, so always in reach - and pinning
                    // exactly when that is belongs to the executor, not to a schedule's legality.
                    check(scaffolds.contains(step.pos), "unscaffolding " + step.pos + " which is no scaffold of ours");
                    replay.testOnlyManualRemove(step.pos);
                    scaffolds.remove(step.pos);
                    break;
                case RETURN_MANEUVER_TO:
                    // The scaffold-free scheduler state, stated where it bites hardest: a maneuver is the one action
                    // that abandons where the player stands, so a pillar left up across one is a pillar nothing will
                    // ever come back to break.
                    check(scaffolds.isEmpty(), "return maneuver to " + step.pos + " launches with scaffolding still"
                            + " standing at " + scaffolds);
                    check(replay.canStand(step.pos), "reunion cell " + step.pos + " not standable");
                    check(!replay.connected(player, step.pos), "return to " + step.pos + " is not a real return: still connected to " + player);
                    // A descend-onto return travels the work's (y+1,y+2) plane and drops its last block onto pos; a flat
                    // return travels pos's own (y,y+1) plane. The corridor is what must be a descent and stay open.
                    BetterBlockPos corridor = step.descendOntoWork ? step.pos.up() : step.pos;
                    check(corridor.y <= player.y, "return to " + step.pos + " would be an ascent from " + player + " (PLAN §8.5 forbids)");
                    assertOpenToTheOutside(replay, world, scaffolds, "escaping to exterior margin", player);
                    assertOpenToTheOutside(replay, world, scaffolds, "returning to reunion cell", corridor);
                    if (audit != null) {
                        audit.onLaunch(replay, world, scaffolds, player, corridor);
                    }
                    player = step.pos;
                    break;
            }
        }
        check(scaffolds.isEmpty(), "the finished plan leaves scaffolding standing at " + scaffolds);
        for (BetterBlockPos block : world.schematic) {
            check(replay.hasBlock(block), "schematic block " + block + " never placed");
        }
        if (audit != null) {
            audit.finish();
        }
    }

    /**
     * Gate order at a fresh placement - which is also, by transposition, the whole open-sky invariant "no pending
     * schematic block has anything solid in its sky box". Because {@code b} is in {@link SliceManager#skyBoxAbove}
     * {@code (a)} exactly when {@code a} is in {@link SliceManager#gateBoxBelow}{@code (b)}, that invariant over all
     * pairs is literally "no solid cell has a pending schematic block in its gate box". A step only ever turns ONE
     * more cell solid, and placing a block only shrinks the pending side, so the ten gate cells beneath the cell just
     * placed are the entire new obligation: {@link #assertOpenSkyOverPendingSchematic} states it for the untouched
     * terrain and this carries it, unweakened, to every later state - no per-step sweep of the schematic.
     */
    private static void assertGateBoxBelow(Navmesh replay, AsciiWorld world, BetterBlockPos placed) {
        for (BetterBlockPos gate : SliceManager.gateBoxBelow(placed)) {
            check(!world.schematic.contains(gate) || replay.hasBlock(gate),
                    "placed work " + placed + " precedes schematic gate " + gate);
        }
    }

    /** The open-sky invariant's base case: the bare terrain stands in no pending schematic block's airspace. */
    private static void assertOpenSkyOverPendingSchematic(Navmesh replay, AsciiWorld world) {
        for (BetterBlockPos pending : world.schematic) {
            if (replay.hasBlock(pending)) {
                continue;
            }
            for (BetterBlockPos sky : SliceManager.skyBoxAbove(pending)) {
                check(!replay.hasBlock(sky), "pending schematic block " + pending
                        + " has solid work airspace at " + sky);
            }
        }
    }

    /**
     * A strictly flat flood from these feet - a cell is passable iff its two body cells are air (floors don't matter:
     * a gap is one-block-bridgeable, PLAN's return-maneuver fact (i)) - must be able to leave the schematic's x/z
     * bounds. This is the openness invariant: no end of a return maneuver, and no rest atop a fresh placement, may be
     * sealed inside the build. Scaffold cells read as air: scaffolding is temporary and ours to break, so the maneuver
     * phases through it, breaking as it goes - only schematic blocks (and terrain) can seal.
     */
    private static void assertOpenToTheOutside(Navmesh replay, AsciiWorld world, Set<BetterBlockPos> scaffolds, String role, BetterBlockPos feet) {
        if (!openToTheOutside(replay, world, scaffolds, feet)) {
            throw new AssertionError(role + " " + feet + " cannot walk flat out of the schematic bounds - sealed in");
        }
    }

    private static boolean openToTheOutside(Navmesh replay, AsciiWorld world, Set<BetterBlockPos> scaffolds, BetterBlockPos feet) {
        int minX = world.schematicMinX, maxX = world.schematicMaxX, minZ = world.schematicMinZ, maxZ = world.schematicMaxZ;
        ArrayDeque<BetterBlockPos> frontier = new ArrayDeque<>();
        Set<Long> seen = new HashSet<>();
        frontier.push(feet);
        seen.add(feet.toLong());
        while (!frontier.isEmpty()) {
            BetterBlockPos cell = frontier.pop();
            if ((replay.hasBlock(cell) && !scaffolds.contains(cell)) || (replay.hasBlock(cell.up()) && !scaffolds.contains(cell.up()))) {
                continue; // body blocked: not walkable through
            }
            if (cell.x < minX || cell.x > maxX || cell.z < minZ || cell.z > maxZ) {
                return true; // escaped the schematic's bounds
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

    private static void check(boolean condition, String message) {
        if (!condition) {
            throw new AssertionError(message);
        }
    }

    private static final AtomicInteger TRACE_COUNTER = new AtomicInteger();

    /** Dump a validated plan as a conformance trace, if a dump directory is configured. Never throws. */
    private static void dumpTrace(AsciiWorld world, List<Planner.PlanStep> plan) {
        String dir = System.getenv("BUILDER_TRACE_DUMP");
        if (dir == null) {
            dir = System.getProperty("builder.traceDump");
        }
        if (dir == null) {
            return;
        }
        StringBuilder sb = new StringBuilder();
        sb.append("NAME ").append(testName()).append('\n');
        sb.append("START ").append(world.start.x).append(' ').append(world.start.y).append(' ').append(world.start.z).append('\n');
        for (BetterBlockPos t : world.terrain) {
            sb.append("T ").append(t.x).append(' ').append(t.y).append(' ').append(t.z).append('\n');
        }
        for (BetterBlockPos s : world.schematic) {
            sb.append("S ").append(s.x).append(' ').append(s.y).append(' ').append(s.z).append('\n');
        }
        for (Planner.PlanStep step : plan) {
            switch (step.type) {
                case WALK_TO:
                    sb.append("W ").append(step.pos.x).append(' ').append(step.pos.y).append(' ').append(step.pos.z).append('\n');
                    break;
                case UNSCAFFOLD_AT:
                    sb.append("U ").append(step.pos.x).append(' ').append(step.pos.y).append(' ').append(step.pos.z).append('\n');
                    break;
                case RETURN_MANEUVER_TO:
                    sb.append("R ").append(step.pos.x).append(' ').append(step.pos.y).append(' ').append(step.pos.z)
                            .append(' ').append(step.descendOntoWork ? 1 : 0).append('\n');
                    break;
                case PLACE_AT:
                case PLACE_SCAFFOLD_AT:
                    sb.append("M ").append(step.workMenuBefore.size());
                    for (Planner.ImprintedWorkSnapshot work : step.workMenuBefore) {
                        sb.append(' ').append(work.scaffold ? 1 : 0)
                                .append(' ').append(work.block.x).append(' ').append(work.block.y)
                                .append(' ').append(work.block.z)
                                .append(' ').append(work.stance.x).append(' ').append(work.stance.y)
                                .append(' ').append(work.stance.z);
                    }
                    sb.append('\n');
                    sb.append(step.type == Planner.PlanStep.Type.PLACE_AT ? "P " : "C ")
                            .append(step.pos.x).append(' ').append(step.pos.y).append(' ').append(step.pos.z)
                            .append(' ').append(step.feetHint)
                            .append(' ').append(step.escapeStanceAt.x).append(' ').append(step.escapeStanceAt.y)
                            .append(' ').append(step.escapeStanceAt.z).append(' ').append(step.escapeYAt);
                    for (int v : step.escapeCert) {
                        sb.append(' ').append(v);
                    }
                    sb.append('\n');
                    break;
            }
            // Uniformly, whatever the step was, and commitments before abandonments: a burst drops the columns
            // it will not run at its own START, which is this step, and the columns it drops were routinely
            // committed by this very step's unlock sweep. The replay therefore hears every commitment, then
            // which of them is not the one about to be run - in time to attribute the cells it watches go up.
            for (Planner.PillarChoice choice : step.pillarChoicesAfter) {
                appendPillarChoice(sb, 'K', choice);
            }
            for (Planner.PillarChoice choice : step.pillarAbandonsAfter) {
                appendPillarChoice(sb, 'A', choice);
            }
        }
        File out = new File(dir, "trace-" + System.nanoTime() + "-" + TRACE_COUNTER.getAndIncrement() + ".txt");
        try (FileWriter w = new FileWriter(out)) {
            w.write(sb.toString());
        } catch (IOException ignored) {
        }
    }

    private static void appendPillarChoice(StringBuilder sb, char tag, Planner.PillarChoice choice) {
        sb.append(tag).append(' ').append(choice.target.x).append(' ')
                .append(choice.target.y).append(' ').append(choice.target.z)
                .append(' ').append(choice.shape)
                .append(' ').append(choice.forced ? 1 : 0)
                .append(' ').append(choice.cells.size());
        for (BetterBlockPos cell : choice.cells) {
            sb.append(' ').append(cell.x).append(' ').append(cell.y).append(' ').append(cell.z);
        }
        sb.append('\n');
    }

    /** The outermost test-class frame on the stack, skipping helpers such as solveAndValidate. */
    private static String testName() {
        String candidate = null;
        for (StackTraceElement e : Thread.currentThread().getStackTrace()) {
            String c = e.getClassName();
            if (c.endsWith("Test")) {
                candidate = c.substring(c.lastIndexOf('.') + 1) + "." + e.getMethodName();
            }
        }
        return candidate == null ? "unknown" : candidate;
    }

    /**
     * EXPERIMENT (-Dbuilder.escapeAudit=file): probe the openness invariants behind the return maneuver's launch. The
     * hypothesis under test is the residency guarantee: the stance atop the highest placement since the last return
     * ("escY"/"escStance") carries a flat corridor to the exterior, only a placement into that corridor's own two rows
     * can seal it, and any such placement raises the guarantee to its own (higher) stance - so at every launch the
     * roof the planner walks to should be covered by the guarantee. When a placement severs the guarantee stance from
     * the player, the guarantee re-bases to the player's fresh stance (logged RESEED). Also monitored: the pending
     * plane claim (every future return's arrival corridor stays flat-open from unlock to landing - approximated as
     * from plan start), and the roof openness of the component holding the NEXT return corridor (the foreign roof -
     * where the raw-maxY story is expected to break). One line per event; a python script aggregates.
     */
    private static final class EscapeAudit {

        private static final AtomicInteger PLAN_COUNTER = new AtomicInteger();
        private static final int MAX_EVENT_LINES = 40;

        private final AsciiWorld world;
        private final int planId = PLAN_COUNTER.getAndIncrement();
        private final StringBuilder buf = new StringBuilder();
        private final List<BetterBlockPos> futureCorridors = new ArrayList<>(); // corridor of each RETURN, plan order
        private BetterBlockPos escStance;
        private int escY;
        private char escSetBy; // 'I' initial start, 'B' block, 'S' scaffold, 'R' return arrival corridor, 'X' severance re-base
        private BetterBlockPos lastPlaceStance;
        private int places, launches, roofClosedSteps, escClosedSteps, reseeds, pendingClosedSteps, foreignRoofClosedSteps, eventLines;

        static EscapeAudit begin(AsciiWorld world, List<Planner.PlanStep> plan) {
            return System.getProperty("builder.escapeAudit") == null ? null : new EscapeAudit(world, plan);
        }

        private EscapeAudit(AsciiWorld world, List<Planner.PlanStep> plan) {
            this.world = world;
            this.escStance = world.start;
            this.escY = world.start.y;
            this.escSetBy = 'I';
            for (Planner.PlanStep step : plan) {
                if (step.type == Planner.PlanStep.Type.RETURN_MANEUVER_TO) {
                    futureCorridors.add(step.descendOntoWork ? step.pos.up() : step.pos);
                }
            }
        }

        void onPlace(Navmesh replay, AsciiWorld world, Set<BetterBlockPos> scaffolds, BetterBlockPos playerNow, boolean scaffold) {
            places++;
            lastPlaceStance = playerNow;
            if (playerNow.y >= escY) {
                escY = playerNow.y;
                escStance = playerNow;
                escSetBy = scaffold ? 'S' : 'B';
                if (scaffold && !openToTheOutside(replay, world, scaffolds, playerNow)) {
                    // block placements already asserted open ("ambiently never stuck"); scaffolds are not, so a
                    // scaffold-set guarantee born closed would poison the story silently - flag it at the source
                    event("ESC_SET_CLOSED plan=" + planId + " stance=" + terse(playerNow));
                }
            } else if (!replay.connected(escStance, playerNow)) {
                // the placement just severed the player from the guarantee stance: the old guarantee is unreachable,
                // so re-base to the fresh stance atop this placement (open by the ambient assert). The launch checks
                // tell whether the descent invariant survives the drop.
                reseeds++;
                event("RESEED plan=" + planId + " oldEsc=" + terse(escStance) + " oldEscY=" + escY + " newEsc=" + terse(playerNow));
                escY = playerNow.y;
                escStance = playerNow;
                escSetBy = 'X';
            }
            Navmesh.SubtreeSummary summary = replay.lookupRootNodeSummary(playerNow);
            if (summary != null) {
                int roofY = summary.maxY;
                BetterBlockPos roofStance = replay.nearestStance(playerNow, s -> s.maxY == roofY);
                if (roofStance != null && !openToTheOutside(replay, world, scaffolds, roofStance)) {
                    roofClosedSteps++;
                    event("STEP_ROOF_CLOSED plan=" + planId + " roof=" + terse(roofStance) + " player=" + terse(playerNow));
                }
            }
            boolean escOpen = openToTheOutside(replay, world, scaffolds, escStance);
            if (!escOpen) {
                escClosedSteps++;
                event("ESC_CORRIDOR_CLOSED plan=" + planId + " esc=" + terse(escStance) + " by=" + escSetBy
                        + " player=" + terse(playerNow) + " placedScaffold=" + scaffold);
            }
            check(escOpen, "retained escape corridor " + escStance + " closed after "
                    + (scaffold ? "scaffold" : "schematic") + " placement at " + playerNow.down());
            for (int i = 0; i < futureCorridors.size(); i++) {
                BetterBlockPos corridor = futureCorridors.get(i);
                boolean corridorOpen = openToTheOutside(replay, world, scaffolds, corridor);
                if (!corridorOpen) {
                    pendingClosedSteps++;
                    event("PENDING_CORRIDOR_CLOSED plan=" + planId + " corridor=" + terse(corridor) + " returnsAway=" + (i + 1)
                            + " player=" + terse(playerNow));
                }
                check(corridorOpen, "future return corridor " + corridor + " closed "
                        + (i + 1) + " return(s) early after "
                        + (scaffold ? "scaffold" : "schematic") + " placement at " + playerNow.down());
            }
            if (!futureCorridors.isEmpty()) {
                BetterBlockPos next = futureCorridors.get(0);
                Navmesh.SubtreeSummary foreign = replay.lookupRootNodeSummary(next);
                if (foreign != null && !replay.connected(next, playerNow)) {
                    int foreignRoofY = foreign.maxY;
                    BetterBlockPos foreignRoof = replay.nearestStance(next, s -> s.maxY == foreignRoofY);
                    if (foreignRoof != null && !openToTheOutside(replay, world, scaffolds, foreignRoof)) {
                        foreignRoofClosedSteps++;
                        event("FOREIGN_ROOF_CLOSED plan=" + planId + " roof=" + terse(foreignRoof) + " corridor=" + terse(next));
                    }
                }
            }
        }

        void onLaunch(Navmesh replay, AsciiWorld world, Set<BetterBlockPos> scaffolds, BetterBlockPos playerAtRoof, BetterBlockPos corridor) {
            launches++;
            boolean escOpen = openToTheOutside(replay, world, scaffolds, escStance);
            boolean escConn = replay.connected(escStance, playerAtRoof) || escStance.equals(playerAtRoof);
            event("LAUNCH plan=" + planId
                    + " roofY=" + playerAtRoof.y
                    + " escY=" + escY
                    + " by=" + escSetBy
                    + " corrY=" + corridor.y
                    + " atEsc=" + b(playerAtRoof.equals(escStance))
                    + " roofIsLast=" + b(playerAtRoof.equals(lastPlaceStance))
                    + " roofLeEsc=" + b(playerAtRoof.y <= escY)
                    + " corrLeEsc=" + b(corridor.y <= escY)
                    + " escOpen=" + b(escOpen)
                    + " escConn=" + b(escConn));
            check(playerAtRoof.y <= escY, "return launch " + playerAtRoof
                    + " is above retained escape plane " + escY);
            check(corridor.y <= escY, "return corridor " + corridor
                    + " is above retained escape plane " + escY);
            check(escOpen, "retained escape corridor " + escStance + " is closed at return launch");
            check(escConn, "return launch " + playerAtRoof
                    + " is disconnected from retained escape stance " + escStance);
            if (!futureCorridors.isEmpty()) {
                futureCorridors.remove(0);
            }
            escStance = corridor; // the arrival corridor was just flood-checked open: the new residency's seed guarantee
            escY = corridor.y;
            escSetBy = 'R';
            lastPlaceStance = null;
        }

        void finish() {
            String zext = (world.schematicMaxZ - world.schematicMinZ + 1) + "x" + (world.schematicMaxX - world.schematicMinX + 1);
            buf.insert(0, "PLAN plan=" + planId + " name=" + testName() + " blocks=" + world.schematic.size()
                    + " zxext=" + zext + " places=" + places + " launches=" + launches
                    + " roofClosedSteps=" + roofClosedSteps + " escClosedSteps=" + escClosedSteps
                    + " reseeds=" + reseeds + " pendingClosedSteps=" + pendingClosedSteps
                    + " foreignRoofClosedSteps=" + foreignRoofClosedSteps + "\n");
            String file = System.getProperty("builder.escapeAudit");
            synchronized (PlanValidator.class) {
                try (FileWriter w = new FileWriter(file, true)) {
                    w.write(buf.toString());
                } catch (IOException ignored) {
                }
            }
        }

        private void event(String line) {
            if (eventLines++ < MAX_EVENT_LINES) {
                buf.append(line).append('\n');
            }
        }

        private static String terse(BetterBlockPos p) {
            return p.x + "," + p.y + "," + p.z;
        }

        private static char b(boolean v) {
            return v ? '1' : '0';
        }
    }
}
