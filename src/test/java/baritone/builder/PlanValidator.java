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
 * that validates clean is also dumped there as a text trace (terrain, schematic, start, and the placement sequence) -
 * the PLAN §13 conformance-harness feed, replayed by {@code lean/Conformance.lean} against the proven conforming menu.
 */
final class PlanValidator {

    private PlanValidator() {
    }

    static void validate(AsciiWorld world, List<Planner.PlanStep> plan) {
        validateInner(world, plan);
        dumpTrace(world, plan);
    }

    private static void validateInner(AsciiWorld world, List<Planner.PlanStep> plan) {
        Navmesh replay = world.buildNavmesh();
        BetterBlockPos player = world.start;
        Set<BetterBlockPos> scaffolds = new HashSet<>();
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
                    assertOpenToTheOutside(replay, world, scaffolds, "ambiently never stuck", player);
                    break;
                case PLACE_SCAFFOLD_AT:
                    check(!replay.hasBlock(step.pos), "scaffold into solid " + step.pos);
                    check(!world.schematic.contains(step.pos), "scaffold occupies a schematic cell " + step.pos);
                    check(player.equals(step.pos), "a scaffold is jump-placed at the player's own feet: player " + player + " vs " + step.pos);
                    replay.testOnlyManualPlace(step.pos);
                    scaffolds.add(step.pos);
                    player = step.pos.up();
                    check(replay.canStand(player), "player stranded unstandable atop scaffold " + step.pos);
                    break;
                case RETURN_MANEUVER_TO:
                    check(replay.canStand(step.pos), "reunion cell " + step.pos + " not standable");
                    check(!replay.connected(player, step.pos), "return to " + step.pos + " is not a real return: still connected to " + player);
                    // A descend-onto return travels the work's (y+1,y+2) plane and drops its last block onto pos; a flat
                    // return travels pos's own (y,y+1) plane. The corridor is what must be a descent and stay open.
                    BetterBlockPos corridor = step.descendOntoWork ? step.pos.up() : step.pos;
                    check(corridor.y <= player.y, "return to " + step.pos + " would be an ascent from " + player + " (PLAN §8.5 forbids)");
                    assertOpenToTheOutside(replay, world, scaffolds, "escaping to exterior margin", player);
                    assertOpenToTheOutside(replay, world, scaffolds, "returning to reunion cell", corridor);
                    player = step.pos;
                    break;
            }
        }
        for (BetterBlockPos block : world.schematic) {
            check(replay.hasBlock(block), "schematic block " + block + " never placed");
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
                return; // escaped the schematic's bounds
            }
            for (Face face : Face.HORIZONTALS) {
                BetterBlockPos next = cell.offset(face.toMC());
                if (seen.add(next.toLong())) {
                    frontier.push(next);
                }
            }
        }
        throw new AssertionError(role + " " + feet + " cannot walk flat out of the schematic bounds - sealed in");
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
                case PLACE_AT:
                    sb.append("P ").append(step.pos.x).append(' ').append(step.pos.y).append(' ').append(step.pos.z).append('\n');
                    break;
                case PLACE_SCAFFOLD_AT:
                    sb.append("C ").append(step.pos.x).append(' ').append(step.pos.y).append(' ').append(step.pos.z).append('\n');
                    break;
                default:
                    break;
            }
        }
        File out = new File(dir, "trace-" + System.nanoTime() + "-" + TRACE_COUNTER.getAndIncrement() + ".txt");
        try (FileWriter w = new FileWriter(out)) {
            w.write(sb.toString());
        } catch (IOException ignored) {
        }
    }

    /** The innermost test-class frame on the stack, for trace naming. */
    private static String testName() {
        for (StackTraceElement e : Thread.currentThread().getStackTrace()) {
            String c = e.getClassName();
            if (c.endsWith("Test")) {
                return c.substring(c.lastIndexOf('.') + 1) + "." + e.getMethodName();
            }
        }
        return "unknown";
    }
}
