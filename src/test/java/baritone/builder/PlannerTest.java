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
import org.junit.Test;

import java.util.List;
import java.util.stream.Collectors;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;
import static org.junit.Assert.fail;

/**
 * End-to-end tests for the v0 {@link Planner} on {@link AsciiWorld} cross-sections: build the terrain, run the greedy
 * loop, then replay the finished plan step by step against a fresh navmesh (the PLAN §13 validator posture: legality
 * is re-derived from physics, never trusted from the planner's own bookkeeping).
 */
public class PlannerTest {

    /** Run the planner on the drawn world, then replay its plan on an independent copy. */
    private static List<Planner.PlanStep> solveAndValidate(AsciiWorld world) {
        List<Planner.PlanStep> plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();

        Navmesh replay = world.buildNavmesh();
        BetterBlockPos player = world.start;
        for (Planner.PlanStep step : plan) {
            switch (step.type) {
                case WALK_TO:
                    assertTrue("walk target " + step.pos + " not standable", replay.canStand(step.pos));
                    assertTrue("walk target " + step.pos + " not reachable from " + player, replay.connected(player, step.pos));
                    player = step.pos;
                    break;
                case PLACE_AT:
                    assertFalse("placing into solid " + step.pos, replay.hasBlock(step.pos));
                    assertTrue("player at " + player + " is not a stance of " + step.pos, new Work(step.pos).potentialStances().contains(player));
                    assertTrue("no support face at " + step.pos, Planner.supportable(replay, step.pos));
                    replay.testOnlyManualPlace(step.pos);
                    player = step.pos.up();
                    assertTrue("player stranded unstandable atop " + step.pos, replay.canStand(player));
                    break;
                case PLACE_SCAFFOLD_AT:
                    assertFalse("scaffold into solid " + step.pos, replay.hasBlock(step.pos));
                    assertFalse("scaffold occupies a schematic cell " + step.pos, world.schematic.contains(step.pos));
                    assertEquals("a scaffold is jump-placed at the player's own feet", player, step.pos);
                    replay.testOnlyManualPlace(step.pos);
                    player = step.pos.up();
                    assertTrue("player stranded unstandable atop scaffold " + step.pos, replay.canStand(player));
                    break;
                case RETURN_MANEUVER_TO:
                    assertTrue("reunion cell " + step.pos + " not standable", replay.canStand(step.pos));
                    assertFalse("return to " + step.pos + " is not a real return: still connected to " + player, replay.connected(player, step.pos));
                    assertTrue("return to " + step.pos + " would be an ascent from " + player + " (PLAN §8.5 forbids)", step.pos.y <= player.y);
                    // the openness invariant, §8.5's physical premise: the launch must bridge out flat to the margin,
                    // and the fall's landing must be walkable in flat - both ends open to the outside at their own Y
                    assertOpenToTheOutside(replay, world, "return launch", player);
                    assertOpenToTheOutside(replay, world, "reunion cell", step.pos);
                    player = step.pos;
                    break;
            }
        }
        for (BetterBlockPos block : world.schematic) {
            assertTrue("schematic block " + block + " never placed", replay.hasBlock(block));
        }
        return plan;
    }

    /**
     * A strictly flat flood from these feet - a cell is passable iff its two body cells are air (floors don't matter:
     * a gap is one-block-bridgeable, PLAN's return-maneuver fact (i)) - must be able to leave the schematic's x/z
     * bounds. This is the openness invariant: no end of a return maneuver may be sealed inside the build.
     */
    private static void assertOpenToTheOutside(Navmesh replay, AsciiWorld world, String role, BetterBlockPos feet) {
        int minX = Integer.MAX_VALUE, maxX = Integer.MIN_VALUE, minZ = Integer.MAX_VALUE, maxZ = Integer.MIN_VALUE;
        for (BetterBlockPos block : world.schematic) {
            minX = Math.min(minX, block.x);
            maxX = Math.max(maxX, block.x);
            minZ = Math.min(minZ, block.z);
            maxZ = Math.max(maxZ, block.z);
        }
        java.util.ArrayDeque<BetterBlockPos> frontier = new java.util.ArrayDeque<>();
        java.util.Set<Long> seen = new java.util.HashSet<>();
        frontier.push(feet);
        seen.add(feet.toLong());
        while (!frontier.isEmpty()) {
            BetterBlockPos cell = frontier.pop();
            if (replay.hasBlock(cell) || replay.hasBlock(cell.up())) {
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

    private static long count(List<Planner.PlanStep> plan, Planner.PlanStep.Type type) {
        return plan.stream().filter(step -> step.type == type).count();
    }

    /**
     * The whole schedule as a string: the drawn letters of the schematic blocks in the order placed, with a '.' for
     * each scaffold placement and a '-' for each return maneuver - one string pins the letters, the scaffolds, and
     * every abandonment, exactly where they happen. Blocks whose relative order is a don't-care share a letter - all
     * prong bottoms 'A', symmetric prongs lettered identically - so every acceptable schedule collapses to ONE exact
     * string. If a world admits two spellings, the letters are wrong, not the assertion: encode the symmetry in the
     * letter choice.
     */
    private static void assertPlacementOrder(AsciiWorld world, List<Planner.PlanStep> plan, String expected) {
        StringBuilder order = new StringBuilder();
        for (Planner.PlanStep step : plan) {
            if (step.type == Planner.PlanStep.Type.PLACE_AT) {
                order.append(world.letterAt(step.pos));
            }
            if (step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT) {
                order.append(".");
            }
            if (step.type == Planner.PlanStep.Type.RETURN_MANEUVER_TO) {
                order.append("-");
            }
        }
        assertEquals(expected, order.toString());
    }

    @Test
    public void flatRowPlacesEverythingWithoutReturns() {
        List<Planner.PlanStep> plan = solveAndValidate(AsciiWorld.parse(
                "@.XXX.....",
                "##########"));
        assertEquals(3, count(plan, Planner.PlanStep.Type.PLACE_AT));
        assertEquals(0, count(plan, Planner.PlanStep.Type.RETURN_MANEUVER_TO));
    }

    @Test
    public void pillarRisesOnItsOwnStubsAndAbandonsTheWorklessGround() {
        // three one-block slices, each unlocking as the one below completes; the player rides its own stubs up, and
        // the ground left behind holds no work so no reunion is ever owed
        List<Planner.PlanStep> plan = solveAndValidate(AsciiWorld.parse(
                ".....X....",
                ".....X....",
                "@....X....",
                "##########"));
        assertEquals(3, count(plan, Planner.PlanStep.Type.PLACE_AT));
        assertEquals(0, count(plan, Planner.PlanStep.Type.RETURN_MANEUVER_TO));
    }

    @Test
    public void wallCoursesGoUpStrictlyInSliceOrder() {
        // the upper course is one slice gated on the lower course being COMPLETE - without the gate, the support
        // frontier alone would happily stack the second course onto a half-finished first
        AsciiWorld world = AsciiWorld.parse(
                ".BBB.",
                "@AAA.",
                "#####");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertEquals(6, count(plan, Planner.PlanStep.Type.PLACE_AT));
        assertPlacementOrder(world, plan, "AAABBB");
    }

    @Test
    public void tridentBuildsBottomsThenProngByProngWithTheMiddleParked() {
        // the PLAN §9.7 trident, prongs three tall. the baseline goes down first; then every prong's bottom course
        // (all drawn 'A': their own stubs heal the walkway, so they commit freely and their relative order is a
        // don't-care). above that the build is TRANSPOSED - prong by prong, never level by level: a prong's second
        // course strands the player on it, and its slice unlocks keep feeding work at the player's feet until the tip.
        // the middle prong's second course D is the 3-splitter (its cut strands BOTH sides): it parks at penalty 2
        // with a deadness subscription until the first side prong dies; that wake, plus the return landing on the
        // severed seed beside it, puts the middle prong strictly between the two side prongs. which side goes first
        // is a don't-care, so the two side prongs share their letters and the schedule is exactly one string.
        AsciiWorld world = AsciiWorld.parse(
                "C E C",
                "B D B",
                "A A A",
                "XXXXX@",
                "######");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXAAABC-DE-BC");
    }

    @Test
    public void cappedTridentDrainsEachProngThenBridgesTheCap() {
        // the trident again, now carrying a cap slice Z gated on all three prong tips. same schedule as above, and
        // only then the cap: its two over-air blocks imprint on side stances atop their placed neighbours
        // (sneak-places with lower blades) as the row bridges across the top.
        AsciiWorld world = AsciiWorld.parse(
                "WYZYW",
                "C E C",
                "B D B",
                "A A A",
                "XXXXX@",
                "######");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXAAABC-DE-BCWYZYW");
    }

    private static String letters(char c, int n) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < n; i++) {
            sb.append(c);
        }
        return sb.toString();
    }

    @Test
    public void courtyardBuildsTheFountainBeforeTheWalls() {
        // the PLAN §7.3.a castle rule: the fountain A is the deepest peel over the courtyard floor, so it is the ONLY
        // thing the floor's completion unlocks; the ring B - without the peel barrier the greedy would start on it,
        // it's nearer - stays locked until the fountain drain is exhausted, whole sculpture then whole wall
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######"},
                new String[]{
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."},
                new String[]{
                        ".......",
                        ".BBBBB.",
                        ".B...B.",
                        ".B.A.B.",
                        ".B...B.",
                        ".BBBBB.",
                        "......."},
                new String[]{
                        ".......",
                        ".BBBBB.",
                        ".B...B.",
                        ".B...B.",
                        ".B...B.",
                        ".BBBBB.",
                        "......."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, letters('X', 25) + "A" + letters('B', 32));
    }

    @Test
    public void nonMonotonicColumnBuildsInTwoPassesHingedOnTheArm() {
        // the PLAN §7.3.d figure: a pillar A,B interior to a ring C, throwing an arm out to the ring one level up -
        // the arm level D is ONE slice (ring, arm, and pillar cell fused), gated on both the pillar beneath and the
        // ring beside. the deep drain builds the pillar and tops out AT the arm (gated elsewhere, so never counted by
        // the barrier); the ring C releases and rises; the ring satisfies the arm level's second gate and it builds;
        // then the level above re-runs the whole story in miniature - pillar tip E deep inside ring G, a second
        // barrier owned by the arm slice itself. the placement that tops out the pillar is the same cut that strands
        // the player above the floor AND peel-unlocks the ring below: handleUnlockedSlice mints the ring's reunion
        // promise at its freshly imprinted stance in the severed floor piece, and the repair, running after, finds
        // that piece already promised and leaves it alone.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######"},
                new String[]{
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."},
                new String[]{
                        ".......",
                        ".CCCCC.",
                        ".C...C.",
                        ".C.A.C.",
                        ".C...C.",
                        ".CCCCC.",
                        "......."},
                new String[]{
                        ".......",
                        ".CCCCC.",
                        ".C...C.",
                        ".C.B.C.",
                        ".C...C.",
                        ".CCCCC.",
                        "......."},
                new String[]{
                        ".......",
                        ".DDDDD.",
                        ".D...D.",
                        ".D.DDD.",
                        ".D...D.",
                        ".DDDDD.",
                        "......."},
                new String[]{
                        ".......",
                        ".GGGGG.",
                        ".G...G.",
                        ".G.E.G.",
                        ".G...G.",
                        ".GGGGG.",
                        "......."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan,
                letters('X', 25) + "AB-" + letters('C', 32) + letters('D', 18) + "E" + letters('G', 16));
    }

    @Test
    public void fracturedCourtyardBuildsFragmentsThenFountainThenRing() {
        // the fractured courtyard, end to end: the pad's completion charges the deep fountain D, which is gated on
        // BOTH floor fragments (all drawn 'A': they unlock together, exempted from the peel hold because the charged
        // fountain rests on them, and their interleaving is a don't-care) - proximity beats peel, but only one
        // proximity-radius wide: the ring C stays held through the fragments AND the fountain, and releases only when
        // the drain truly finishes. without the charge-at-release fix the barrier would advance vacuously at the pad
        // and start the ring before the fountain - the snowglobe seed. D hovers over the seam (a fountain sitting ON
        // one fragment could never plus-gate on the disjoint sibling), so placing it takes the gap pillar: one
        // scaffold up from the pad through the seam column.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "#########",
                        "#########",
                        "#########",
                        "#########",
                        "#########",
                        "#########",
                        "#########",
                        "#########",
                        "#########"},
                new String[]{
                        "@........",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        "........."},
                new String[]{
                        ".........",
                        ".AAAA.AA.",
                        ".AAAA.AA.",
                        ".AAAA.AA.",
                        ".AAA.AAA.",
                        ".AAA.AAA.",
                        ".AAA.AAA.",
                        ".AAA.AAA.",
                        "........."},
                new String[]{
                        ".........",
                        ".CCCCCCC.",
                        ".C.....C.",
                        ".C.....C.",
                        ".C..D..C.",
                        ".C.....C.",
                        ".C.....C.",
                        ".CCCCCCC.",
                        "........."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, letters('X', 49) + letters('A', 42) + ".D" + letters('C', 24));
        assertEquals(world.pos('D').down(), scaffoldPositions(plan).get(0)); // through the seam, up from the pad
    }

    @Test
    public void floatingCapIsPillaredFromTheLastSideProng() {
        // the cap touches only the middle prong, and the dilated gate box (3x2x3 below each block, G-1) rightly makes
        // it wait for ALL prongs. its one real seed imprints on the abandoned middle-prong stub, which no return is
        // owed - but the cap end diagonally neighbours the just-finished side prong under the player's feet, so one
        // scaffold pillared there lets the cap sneak-place on and bridge across, toward whichever side went first
        // (a don't-care: the side prongs share the letter B, so the schedule is exactly one string)
        AsciiWorld world = AsciiWorld.parse(
                " YZY ",
                "B C B",
                "A A A",
                "XXXXX@",
                "######");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXAAAB-C-B.YZY");
    }

    @Test
    public void oneAirGapIsPillaredWithOneScaffold() {
        // the y-2 gate makes the floating block's ordering legal, and the gap shape is now resolved rather than
        // refused: one scaffold jump-placed into the gap (guaranteed air - it is inside A's open-sky box and below
        // B's), and B is jump-placed from atop it
        AsciiWorld world = AsciiWorld.parse(
                "B.",
                "..",
                "A@",
                "##");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "A.B");
        assertEquals(world.pos('A').up(), scaffoldPositions(plan).get(0)); // in the gap, directly beneath B
    }

    @Test
    public void diagonalOneUpIsSneakPlacedFromAOneBlockPillar() {
        // C rests only diagonally on the wall top B: no face support anywhere, so one scaffold is pillared atop B
        // and C is sneak-placed from atop it - the same side stance the trident cap uses
        AsciiWorld world = AsciiWorld.parse(
                ".C",
                "B.",
                "A@",
                "##");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "AB.C");
        assertEquals(world.pos('B').up(), scaffoldPositions(plan).get(0)); // atop the wall, beside C
    }

    @Test
    public void diagonalTwoUpIsSneakPlacedFromATwoBlockPillar() {
        // the far corner of the G-1 box: C is two up and one over from its only gate B, so the pillar is two
        // scaffolds tall - its top beside C - and C is sneak-placed from atop it
        AsciiWorld world = AsciiWorld.parse(
                ".C",
                "..",
                "B.",
                "A@",
                "##");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "AB..C");
        assertEquals(world.pos('B').up(), scaffoldPositions(plan).get(0));
        assertEquals(world.pos('B').up().up(), scaffoldPositions(plan).get(1));
    }

    @Test
    public void courtyardWithADiagonalFountainPillarsUpAndRidesInAfterTheRing() {
        // the proximity/peel cycle end to end: fountain B rests only diagonally on ring A, which the peel holds. rather
        // than exempting the ring to build B mid-drain, we delete just the "B before A" peel edge - so the ring releases
        // on the normal peel advance and B, still gated on it, rides in after it. B has no support face, so the planner
        // walks into the courtyard, pillars one scaffold up from the floor, and jump-places B atop it. The parapet C no
        // longer waits on the fountain: both rest on the ring and unlock together, so B and C interleave freely after
        // the ring, with the scaffold '.' landing wherever the Euler-tour nearest reaches B's pillar - an unpinnable
        // point, so we assert validity and the pillar cell, not a placement string.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######"},
                new String[]{
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."},
                new String[]{
                        ".......",
                        ".AAAAA.",
                        ".A...A.",
                        ".A...A.",
                        ".A...A.",
                        ".AAAAA.",
                        "......."},
                new String[]{
                        ".......",
                        "...CCC.",
                        "..B..C.",
                        ".C...C.",
                        ".C...C.",
                        ".CCCCC.",
                        "......."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertEquals(world.pos('B').down(), scaffoldPositions(plan).get(0)); // pillared up from the courtyard floor
    }

    @Test
    public void courtyardPyramid() {
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######"},
                new String[]{
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."},
                new String[]{
                        ".......",
                        ".AAAAA.",
                        ".A...A.",
                        ".A...A.",
                        ".A...A.",
                        ".AAAAA.",
                        "......."},
                new String[]{
                        ".......",
                        ".......",
                        "..BBB..",
                        "..B.B..",
                        "..BBB..",
                        ".......",
                        "......."},
                new String[]{
                        ".......",
                        ".......",
                        ".......",
                        "...C...",
                        ".......",
                        ".......",
                        "......."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, letters('X', 25) + letters('A', 16) + "." + letters('B', 8) + "." + letters('C', 1));
    }

    private static List<BetterBlockPos> scaffoldPositions(List<Planner.PlanStep> plan) {
        return plan.stream()
                .filter(step -> step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT)
                .map(step -> step.pos)
                .collect(Collectors.toList());
    }

    @Test
    public void onionOfOneHighRingsDrainsStrictlyInsideOut() {
        // a four-peel onion in a single band: three concentric rings and a center block, every one of them ONE block
        // high. nothing here ever strands the player - each course tops out one step above the slab and is walked
        // over freely - and indeed the plan needs zero returns. the order is still forced strictly inside-out,
        // because what the peel guards is not this build's actual walking but the RETURN PATH MODEL: a return lands
        // at slab-top level and must walk flat out of the build at that strict Y (G-7/§8.5), and to that flat walk
        // even a one-block ring is a wall. the barrier ladder pops three times, each ring releasing only when
        // everything inside it is genuinely built.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############",
                        "###############"},
                new String[]{
                        "@..............",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        "..............."},
                new String[]{
                        "...............",
                        ".DDDDDDDDDDDDD.",
                        ".D...........D.",
                        ".D.CCCCCCCCC.D.",
                        ".D.C.......C.D.",
                        ".D.C.BBBBB.C.D.",
                        ".D.C.B...B.C.D.",
                        ".D.C.B.A.B.C.D.",
                        ".D.C.B...B.C.D.",
                        ".D.C.BBBBB.C.D.",
                        ".D.C.......C.D.",
                        ".D.CCCCCCCCC.D.",
                        ".D...........D.",
                        ".DDDDDDDDDDDDD.",
                        "..............."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan,
                letters('X', 169) + "A" + letters('B', 16) + letters('C', 32) + letters('D', 48));
    }

    @Test
    public void nestedCourtyardsRechargeTheOuterBarrier() {
        // truly nested barriers: an outer courtyard (slab, one-high ring D) whose deep interior is a raised platform
        // A carrying its own courtyard (ring C, two-course tower B). the slab's barrier opens first and holds D; the
        // platform's completion opens a SECOND barrier inside it, holding C for the tower drain. the tower's upper
        // course unlocks above both bands and is charged to BOTH open barriers by inheritance - the re-charge that
        // keeps the outer ladder held until the inner one fully drains, advanced innermost-first when it tops out.
        // the plan carries exactly two returns, both descents: the two-course tower strands the player, so the inner
        // ring C arrives as a peel unlock with a reunion promise; and leaving the finished inner courtyard for the
        // slab is itself a return - platform plus ring-top stand two above the slab, more than a walkable step. the
        // one-high D never hinders either return (it sits below both walk planes), which is precisely why the peel
        // holds it at slab level until everything above is done.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########"},
                new String[]{
                        "@..........",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        "..........."},
                new String[]{
                        "...........",
                        ".DDDDDDDDD.",
                        ".D.......D.",
                        ".D.AAAAA.D.",
                        ".D.AAAAA.D.",
                        ".D.AAAAA.D.",
                        ".D.AAAAA.D.",
                        ".D.AAAAA.D.",
                        ".D.......D.",
                        ".DDDDDDDDD.",
                        "..........."},
                new String[]{
                        "...........",
                        "...........",
                        "...........",
                        "...CCCCC...",
                        "...C...C...",
                        "...C.B.C...",
                        "...C...C...",
                        "...CCCCC...",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....B.....",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan,
                letters('X', 81) + letters('A', 25) + "BB-" + letters('C', 16) + "-" + letters('D', 32));
    }

    @Test
    public void capSeededAtopASpireIsPillaredAtTheLastColumn() {
        // the full-width cap gates on the spire and both outer columns; its only real seed imprints on the abandoned
        // spire top, but the cap's outer end sits exactly one air above the just-finished outer column - the vertical
        // gap - so one scaffold fills it, the cap jump-places atop it and bridges across
        AsciiWorld world = AsciiWorld.parse(
                "WYZYW",
                "  D  ",
                "B C B",
                "A A A",
                "XXXXX@",
                "######");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXAAAB-CD-B.WYZYW");

        // the narrow cap doesn't reach over the outer columns, so no gap exists anywhere beneath it: the pillar is
        // the two-tall dy2-lateral shape instead, rising beside the cap's end from the last column's top
        world = AsciiWorld.parse(
                " YZY ",
                "  D  ",
                "B C B",
                "A A A",
                "XXXXX@",
                "######");
        plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXAAAB-CD-B..YZY");
    }

    @Test
    public void cornerDiagonalIsOutOfProximityAndRejectedUpFront() {
        // a corner touch (offset in x AND z) is no interaction at all - movement, stances, and the flood are all
        // cardinal - so W and the pillar are just two disconnected components. the planner bridges floating pieces
        // only within immediate proximity (the gap and diagonal pillars), and the plus-shaped gate box is that
        // definition narrowed to exactly what it can service: W is out of proximity, needs bridging scaffold, and
        // fails the one-bottom check before planning starts.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "###",
                        "###",
                        "###"},
                new String[]{
                        "X..",
                        "...",
                        "..@"},
                new String[]{
                        "X..",
                        "...",
                        "..."},
                new String[]{
                        "...",
                        ".W.",
                        "..."});
        try {
            new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            fail("expected the multiple-bottoms reject");
        } catch (IllegalArgumentException e) {
            assertTrue(e.getMessage(), e.getMessage().contains("bottommost"));
        }
    }

    @Test
    public void tridentWithOverhang() {
        // this world exercises the suffocate-and-re-mint pair in the reunion repair (verified by tracing both mint
        // sites): the first side prong strands the player and mints its promise at the seed right beside the prong;
        // the overhang then grows over that very cell, and each overhang placement SUFFOCATES the promised cell and
        // the same placement's repair re-mints it at the surviving seed one column further out - the promise is
        // nudged along ahead of the build. it happens three times here: once under the first side prong's overhang,
        // twice under the middle head's overhangs on its still-live side. the middle's other overhangs, and the whole
        // last prong, grow over already-dead area - nothing there to nudge.
        AsciiWorld world = AsciiWorld.parse(
                "BC FEDEF CB",
                "A    A    A",
                "XXXXXXXXXXX@",
                "############");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXXXXXXXAAABC-DEFEF-BC");
    }

    @Test
    public void combManyProngs() {
        AsciiWorld world = AsciiWorld.parse(
                "B C D E F E D C B",
                "A A A A A A A A A",
                "XXXXXXXXXXXXXXXXX@",
                "##################");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXXXXXXXXXXXXXAAAAAAAAAB-C-D-E-F-E-D-C-B");
    }


    @Test
    public void vCanyonKeepsTwoReunionsAliveAndReturnsHighestFirst() {
        // a V canyon whose arms each carry TWO tower prongs (C base, D tip). the chokepoint B is part of the y3
        // course itself, so the towers are gate-blocked on it - B is a structural prerequisite, not a scheduling
        // accident - and B is a 2-splitter (placing it severs the arm's surface from the valley), so the whole arm
        // dance starts only when the penalty tier opens. per arm: B severs the valley and mints its promise; the C's
        // go up; the first D tip strands the player and mints a SECOND promise for the arm surface still owing the
        // other tip - two reunions alive at once, and the return schedule services them strictly highest-first: back
        // onto the arm (y4) for the other D, only then down to the valley (y2) for the mirror arm. a min-Y-first
        // schedule would spell the tail BCCD..BCCDD..D instead; the exact string is what pins the queue discipline.
        AsciiWorld world = AsciiWorld.parse(
                "D D       D D",
                "C C       C C",
                "AAAAB   BAAAA",
                "AAAAA   AAAAA",
                "AAAAAAAAAAAAA@",
                "##############");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, letters('A', 31) + "BCCD-D-BCCD-D");
    }

    @Test
    public void twoGaps() {
        // two blocks floating over gaps, each reachable only by a two-tall diagonal pillar. The pillar cells are plain
        // scaffold works, so both bottom cells go down first (penalty 0, they don't strand), then each upper cell is a
        // 2-splitter that strands the player onto the block it seats - exactly a prong tip - so it defers and commits
        // with its block: bottoms, then B, return, then the last upper + B.
        AsciiWorld world = AsciiWorld.parse(
                "B   B ",
                "      ",
                " XXX @",
                "######");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXX...B-.B");
    }

    @Test
    public void manyGaps() {
        // the comb of gaps: every prong is a floating block over a gap, reached by a scaffold pillar rather than a
        // schematic bottom course. Because scaffold cells are ordinary works, the schedule is combManyProngs' twin -
        // all the non-stranding scaffold cells go down first, then the stranding uppers and the prong tips spill out
        // one at a time with a return between each.
        AsciiWorld world = AsciiWorld.parse(
                "B  C D E F E D C  B",
                "                   ",
                " XXXXXXXXXXXXXXXXX @",
                "####################");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, letters('X', 17) + "..........B-C-D-E-F-E-D-C-.B");
    }

    @Test
    public void verticalGaps() {
        AsciiWorld world = AsciiWorld.parse(
                " C ",
                "B B",
                "   ",
                " X @",
                "####");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "X..BBC"); // C cannot come before B, because the jump place abandons the scaffolding, making B unreachable

        world = AsciiWorld.parse(
                " C ",
                "   ",
                "B B",
                "   ",
                " X @",
                "####");
        plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "X..BB.C"); // same here, guaranteeing BB.C

        world = AsciiWorld.parse(
                "  D",
                "C  ",
                " B ",
                "@ X ",
                "####");
        plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "X.B.C.D");
    }

    @Test
    public void scaffoldSliceGatingReachesAHighDiagonalBlock() {
        // a rare fuzzer find (~1 in 100k). the lone top block is reachable only by a scaffold stacked directly above
        // the block one diagonal step below it; that scaffold cell lies in the lower block's open-sky gate box, so as
        // a slice it waits for that block rather than sealing its stance out. before scaffolds became gated slices
        // this deadlocked - a redundant lower pillar (kept as a slice) gated the very cell the top block needed, and
        // the greedy stranded it. we assert only that a valid, replayable plan exists: the order is not forced (the
        // nearest-work tie-break rides the Euler-tour forest), so a pinned placement string would be brittle.
        solveAndValidate(AsciiWorld.parse(
                "...X..",
                "X.X...",
                ".....X",
                ".XX...",
                "@XXXX.",
                "######"));
    }

    @Test
    public void scaffoldSliceGatingReachesATwoBlockRoof() {
        // a rare fuzzer find (~1 in 100k). the two-block roof at the top is reached by a scaffold pillar climbing a
        // diagonal staircase; each pillar cell is a slice gated by the schematic beneath it, so the climb never seals
        // a pending block's airspace, and the leftover arm is serviced by a return. the same class of bug as above,
        // and the same validity-only assertion, for the same reason.
        solveAndValidate(AsciiWorld.parse(
                ".XX..",
                "....X",
                "..X..",
                "X..X.",
                "..X.X",
                "XXXX@",
                "#####"));
    }

    @Test
    public void enclosedPillarThenRingThenTheStragglerRestingOnIt() {
        // suggestion.txt end to end - the proximity/peel cycle in its purest form, with a genuine drain to hold the
        // ring. A is fully enclosed by ring C, so the peel drains it first; B rests diagonally on A, so it pillars up
        // and rides the interior drain right after A. Only once that interior (A then B) is built does the ring C
        // release. D rests diagonally on the ring: the peel would rank it deep (it is interior, enclosed by C), which
        // would demand "D before C" - but D is gated on C by proximity, so we delete exactly that one peel edge. D is
        // NOT ungated; it stays gated on C and rides in last, pillared off the finished ring. Every other order holds:
        // A before B before the ring before D, the ring never built early to reach D.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "########",
                        "########",
                        "########",
                        "########",
                        "########",
                        "########",
                        "########"},
                new String[]{
                        "@.......",
                        ".XXXXXX.",
                        ".XXXXXX.",
                        ".XXXXXX.",
                        ".XXXXXX.",
                        ".XXXXXX.",
                        "........"},
                new String[]{
                        "........",
                        ".CCCCCC.",
                        ".C....C.",
                        ".C..A.C.",
                        ".C....C.",
                        ".CCCCCC.",
                        "........"},
                new String[]{
                        "........",
                        "........",
                        "........",
                        "...B.D..",
                        "........",
                        "........",
                        "........"});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, letters('X', 30) + "A.B" + letters('C', 18) + ".D");
    }

    @Test
    public void singleBlockUnderARingIsHeldWithTheWall() {
        // the flood is inherently two levels deep (a standing player fills its feet and head), so y2 and y3 are judged
        // together: the lone B at y2 sits directly under the y3 ring's wall, and that column is part of the enclosing
        // boundary even though B alone encloses nothing - what matters is y2+y3 together, which does enclose. So B is
        // held with the wall, not built as interior: the centre A (the genuine interior) goes first, then B, then the
        // ring C that rests on it. ABC.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=0 terrain
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######",
                        "#######"},
                new String[]{ // y=1 floor
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."},
                new String[]{ // y=2  B under the ring's north wall, A at the centre
                        ".......",
                        "...B...",
                        ".......",
                        "...A...",
                        ".......",
                        ".......",
                        "......."},
                new String[]{ // y=3  the enclosing ring, one course high
                        ".......",
                        ".CCCCC.",
                        ".C...C.",
                        ".C...C.",
                        ".C...C.",
                        ".CCCCC.",
                        "......."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, letters('X', 25) + "AB" + letters('C', 16));
    }

    /**
     * suggestion2.txt: two towers two apart (no proximity, related only by peel) that wrap each other across height. At
     * y2 the B ring encloses the A column; the A column rises and fans into a one-course ring (y6, drawn C) that
     * encloses the B column's tip - the enclosure inverts. An outer ground ring Z wraps the whole thing, an air gap
     * keeping it a distinct peel. The y5 A-cell is drawn C: it sits under the top ring's wall, and y5+y6 together
     * enclose, so it is boundary, built with the ring. Fresh arrays each call, so {@link #suggestion2} may mutate them.
     */
    private static String[][] suggestion2Levels() {
        return new String[][]{
                new String[]{ // y=0 terrain
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########",
                        "###########"},
                new String[]{ // y=1 floor
                        "@..........",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        "..........."},
                new String[]{ // y=2  outer Z ring -- air gap -- B ring around the A column
                        "...........",
                        ".ZZZZZZZZZ.",
                        ".Z.......Z.",
                        ".Z.BBBBB.Z.",
                        ".Z.B...B.Z.",
                        ".Z.B.A.B.Z.",
                        ".Z.B...B.Z.",
                        ".Z.BBBBB.Z.",
                        ".Z.......Z.",
                        ".ZZZZZZZZZ.",
                        "..........."},
                new String[]{ // y=3  A column, B column - two apart, no proximity
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....A.B...",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=4  the columns continue
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....A.B...",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=5  A column tops out into boundary (drawn C); B column continues
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....C.B...",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=6  A fans into a one-course ring (C) enclosing B's tip
                        "...........",
                        "...........",
                        "...........",
                        ".....CCCCC.",
                        ".....C...C.",
                        ".....C.B.C.",
                        ".....C...C.",
                        ".....CCCCC.",
                        "...........",
                        "...........",
                        "..........."}};
    }

    /** The suggestion2 world with the given cells cleared to air; each triple is (y, x, z). */
    private static AsciiWorld suggestion2(int... clears) {
        String[][] levels = suggestion2Levels();
        for (int i = 0; i < clears.length; i += 3) {
            int y = clears[i], x = clears[i + 1], z = clears[i + 2];
            char[] row = levels[y][z].toCharArray();
            row[x] = '.';
            levels[y][z] = new String(row);
        }
        return AsciiWorld.parseLevels(levels);
    }

    @Test
    public void wrappingWallsBuildEachInteriorBeforeItsEnclosingWall() {
        // interior-to-exterior at BOTH inverted bands, though the enclosing ring and the tip it wraps share no gating
        // ancestor (disjoint chains): the A column base first (interior of the B ring at y2), then the whole B tower
        // (interior of the top ring), then the top ring C, then the outer ground ring Z last. This is the peel drain
        // climbing only as far as it can build - it stops below the top ring, which is peel-locked behind the unbuilt B
        // tip - while each enclosing ring waits for the ENTIRE interior it wraps (charge inherited up the whole tower),
        // not merely the two levels its own band sees. C and Z have no hard order between them: both come free once the
        // tower is built, and the highest-Y-first return schedule takes C (y5) before Z (y2).
        AsciiWorld world = suggestion2();
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan,
                letters('X', 81) + "AAA-" + letters('B', 20) + "-" + letters('C', 17) + "-" + letters('Z', 32));
    }

    @Test
    public void breakingOrLoweringTheTopEnclosureReordersTheTower() {
        // puncture the top ring (clear the C at y6,x7,z3): with nothing enclosed it is no longer peel-locked behind B,
        // so the A column and its now-open ring build straight up as one interior, then B, then Z - ACB.
        AsciiWorld world = suggestion2(6, 7, 3);
        assertPlacementOrder(world, solveAndValidate(world),
                letters('X', 81) + "AAA" + letters('C', 16) + "-" + letters('B', 20) + "-" + letters('Z', 32));

        // ring intact but B's tip removed (clear the B at y6,x7,z5): the ring still encloses B's remaining column within
        // its own two-level band (the y5 course), so the interior-first order holds - ABC, one B course shorter.
        world = suggestion2(6, 7, 5);
        assertPlacementOrder(world, solveAndValidate(world),
                letters('X', 81) + "AAA-" + letters('B', 19) + "-" + letters('C', 17) + "-" + letters('Z', 32));

        // retract B one more course (clear y6 and y5): B now tops out at y4, below the ring's own band - but a player
        // who has just placed that tip stands atop it, body filling y5+y6, exactly the plane the ring encloses. The tip
        // is ranked in its own escape plane (the band of its own level), so the ring still waits for it - still ABC.
        world = suggestion2(6, 7, 5, 5, 7, 5);
        assertPlacementOrder(world, solveAndValidate(world),
                letters('X', 81) + "AAA-" + letters('B', 18) + "-" + letters('C', 17) + "-" + letters('Z', 32));

        // retract B down to y3 (clear y6/y5/y4): the ring now stands wholly clear - above even the head of a player
        // standing atop B's tip - so it encloses nothing left to build and reorders to ACB.
        world = suggestion2(6, 7, 5, 5, 7, 5, 4, 7, 5);
        assertPlacementOrder(world, solveAndValidate(world),
                letters('X', 81) + "AAA" + letters('C', 17) + "-" + letters('B', 17) + letters('Z', 32));
    }
}

