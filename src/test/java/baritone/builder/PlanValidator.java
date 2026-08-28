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
import java.util.*;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Replays a finished {@link Planner} plan step by step against a fresh navmesh and re-derives its legality from
 * physics - the PLAN §13 validator posture: never trust the planner's own bookkeeping. Throws {@link AssertionError}
 * describing the first violation, else returns. Shared by {@link PlannerTest} (one drawn case at a time) and
 * {@link PlannerFuzzTest} (many generated ones) so the two can never drift.
 * <p>
 * When {@code BUILDER_TRACE_DUMP} (env) or {@code builder.traceDump} (system property) names a directory, every plan
 * that validates clean is also dumped there as a text trace (terrain, schematic, start, placements, pillar vanishings,
 * and historical pillar commitments) - the PLAN §13 conformance-harness feed, replayed by
 * {@code lean/Conformance.lean}. Alongside the actions and the world the trace does carry planner claims - the feet
 * hint, the escape stance and plane, the escape certificate, and the pillar commitments - but never as evidence: the
 * checker re-derives every one of them from the world it replays, and a claim it took on Java's word would not be
 * soundness.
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
        check(replay.canStand(player), "start stance " + player + " is not standable - standing holds from step zero");
        assertOpenSkyOverPendingSchematic(replay, world);
        Set<BetterBlockPos> scaffolds = new HashSet<>();
        // Burst discipline: scaffolding exists only inside the atomic burst, whose exact step shape is
        // S [S] P U [U] with nothing interleaved - one or two scaffold cells jump-placed back to back, the
        // one block they serve, then every cell broken again before anything else happens. This is the shape
        // placePillarBundle emits (walks to where the feet already are are not emitted at all), and the rule
        // that forbids inchworming altitude out of scaffolding: outside a burst the scaffold set is empty.
        // 0 = idle (no scaffolding standing); 1..2 = raising, counts cells; 3 = block placed, draining.
        int burstPhase = 0;
        for (Planner.PlanStep step : plan) {
            switch (burstPhase) {
                case 0:
                    if (step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT) {
                        burstPhase = 1;
                    }
                    break;
                case 1:
                case 2:
                    if (step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT) {
                        check(burstPhase == 1, "burst discipline: a third scaffold cell " + step.pos
                                + " - a burst raises at most two");
                        burstPhase = 2;
                    } else if (step.type == Planner.PlanStep.Type.PLACE_AT) {
                        burstPhase = 3;
                    } else {
                        check(false, "burst discipline: " + step.type + " " + step.pos + " interrupts a raising"
                                + " burst - a scaffold is followed by its burst's second cell or its block, nothing else");
                    }
                    break;
                case 3:
                    check(step.type == Planner.PlanStep.Type.UNSCAFFOLD_AT, "burst discipline: " + step.type
                            + " " + step.pos + " interrupts a draining burst - after the burst's block, its cells"
                            + " vanish before anything else happens");
                    break;
            }
            switch (step.type) {
                case WALK_TO:
                    check(replay.canStand(step.pos), "walk target " + step.pos + " not standable");
                    check(replay.connected(player, step.pos), "walk target " + step.pos + " not reachable from " + player);
                    player = step.pos;
                    break;
                case PLACE_AT:
                    check(!replay.hasBlock(step.pos), "placing into solid " + step.pos);
                    check(new Work(step.pos).potentialStances().contains(player), "player at " + player + " is not a stance of " + step.pos);
                    check(Planner.supportable(replay, step.pos), "no support face at " + step.pos); // (this is basically redundant to the ^ stance check)
                    if (!scaffolds.isEmpty()) {
                        // mid-burst placement: the pillar exists because this block's whole slice offered no stance,
                        // and the sight-lines of the unscaffolds below lean on exactly that - a placed slice-mate
                        // would be a solid cell cardinally beside the block the player is about to stand on
                        for (BetterBlockPos mate : sameLevelSlice(world, step.pos)) {
                            check(!replay.hasBlock(mate), "burst-served " + step.pos
                                    + " already has a placed slice-mate " + mate);
                        }
                    }
                    replay.testOnlyManualPlace(step.pos);
                    player = step.pos.up();
                    check(replay.canStand(player), "player stranded unstandable atop " + step.pos);
                    assertGateBoxBelow(replay, world, step.pos);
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
                    // The gate box binds a scaffold exactly as it binds a schematic placement, and for a stronger
                    // reason: it is the hgate side condition on lean/Rules.lean's .scaffold EVENT, so a jump-place over
                    // an unbuilt schematic block in its own gate box is outside the model no matter how briefly the cell
                    // stands. Bundling buys nothing here.
                    assertGateBoxBelow(replay, world, step.pos);
                    assertOpenToTheOutside(replay, world, scaffolds, "ambiently never stuck", player);
                    break;
                case UNSCAFFOLD_AT:
                    check(scaffolds.contains(step.pos), "unscaffolding " + step.pos + " which is no scaffold of ours");
                    assertUnscaffoldSight(replay, player, step.pos);
                    replay.testOnlyManualRemove(step.pos);
                    scaffolds.remove(step.pos);
                    check(replay.canStand(player), "unscaffolding " + step.pos + " broke the player's own stance at " + player);
                    if (scaffolds.isEmpty()) {
                        burstPhase = 0; // the burst's cells are all down: the world is scaffold-free again
                    }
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
                    player = step.pos;
                    break;
            }
        }
        check(scaffolds.isEmpty(), "the finished plan leaves scaffolding standing at " + scaffolds);
        for (BetterBlockPos block : world.schematic) {
            check(replay.hasBlock(block), "schematic block " + block + " never placed");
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

    /**
     * The in-game reach model for breaking a scaffold cell. The player stands at {@code feet} - a burst breaks its
     * column right after serving its block, standing atop that block - and may break exactly three cells relative
     * to those feet, each with a concrete line of sight:
     * <ul>
     * <li>{@code feet.dir.down} - look down over the edge; needs {@code feet.dir} and {@code feet.dir.up} open;</li>
     * <li>{@code feet.dir.down.down} - the same look one deeper; additionally needs {@code feet.dir.down} open,
     * which is why a two-tall column must vanish top cell first;</li>
     * <li>{@code feet.down.down} - sneak off any edge and look under the very block being stood on; needs some
     * cardinal direction open at all four of {@code feet.dir}, {@code feet.dir.up}, {@code feet.dir.down},
     * {@code feet.dir.down.down}.</li>
     * </ul>
     * Any other cell, or a whitelisted cell without its sight-line, is out of reach and fails the plan.
     */
    private static void assertUnscaffoldSight(Navmesh replay, BetterBlockPos feet, BetterBlockPos target) {
        if (target.equals(feet.down().down())) {
            for (Face face : Face.HORIZONTALS) {
                BetterBlockPos side = feet.offset(face.toMC());
                if (!replay.hasBlock(side) && !replay.hasBlock(side.up())
                        && !replay.hasBlock(side.down()) && !replay.hasBlock(side.down().down())) {
                    return;
                }
            }
            throw new AssertionError("unscaffold " + target + " directly under the player at " + feet
                    + " with no sneak-peek direction: every cardinal side occludes one of its four sight cells");
        }
        for (Face face : Face.HORIZONTALS) {
            BetterBlockPos side = feet.offset(face.toMC());
            if (target.equals(side.down())) {
                check(!replay.hasBlock(side) && !replay.hasBlock(side.up()),
                        "unscaffold " + target + " beside-below the player at " + feet + " without sight: "
                                + side + " or " + side.up() + " is solid");
                return;
            }
            if (target.equals(side.down().down())) {
                check(!replay.hasBlock(side) && !replay.hasBlock(side.up()) && !replay.hasBlock(side.down()),
                        "unscaffold " + target + " beside-two-below the player at " + feet + " without sight: one of "
                                + side + ", " + side.up() + ", " + side.down() + " is solid");
                return;
            }
        }
        throw new AssertionError("unscaffold " + target + " is outside the reach whitelist from feet " + feet
                + " (feet.dir.down, feet.dir.down.down, or feet.down.down)");
    }

    /**
     * The same-level 4-connected schematic component of {@code block} - the slice, recomputed from geometry alone,
     * because the validator trusts no {@link SliceManager} bookkeeping.
     */
    private static Set<BetterBlockPos> sameLevelSlice(AsciiWorld world, BetterBlockPos block) {
        Set<BetterBlockPos> slice = new HashSet<>();
        Deque<BetterBlockPos> frontier = new ArrayDeque<>();
        slice.add(block);
        frontier.push(block);
        while (!frontier.isEmpty()) {
            BetterBlockPos cur = frontier.pop();
            for (Face face : Face.HORIZONTALS) {
                BetterBlockPos next = cur.offset(face.toMC());
                if (world.schematic.contains(next) && slice.add(next)) {
                    frontier.push(next);
                }
            }
        }
        return slice;
    }

    /**
     * The open-sky invariant's base case: the bare terrain stands in no pending schematic block's airspace.
     */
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

    /**
     * Dump a validated plan as a conformance trace, if a dump directory is configured. Never throws.
     */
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
                    sb.append(step.type == Planner.PlanStep.Type.PLACE_AT ? "P " : "C ")
                            .append(step.pos.x).append(' ').append(step.pos.y).append(' ').append(step.pos.z)
                            .append(' ').append(step.feetHint);
                    if (step.escapeStanceAt == null) {
                        // the maneuver window: no escape guarantee to record. The canonical absent quadruple -
                        // no real stance has y < 0, so this can never collide with a present pair.
                        sb.append(" 0 -1 0 -1");
                    } else {
                        sb.append(' ').append(step.escapeStanceAt.x).append(' ').append(step.escapeStanceAt.y)
                                .append(' ').append(step.escapeStanceAt.z).append(' ').append(step.escapeYAt);
                    }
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

    /**
     * The outermost test-class frame on the stack, skipping helpers such as solveAndValidate.
     */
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
}
