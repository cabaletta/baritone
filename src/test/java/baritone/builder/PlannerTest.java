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

import java.util.Arrays;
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

    private static List<BetterBlockPos> placeOrder(List<Planner.PlanStep> plan) {
        return plan.stream()
                .filter(step -> step.type == Planner.PlanStep.Type.PLACE_AT)
                .map(step -> step.pos)
                .collect(Collectors.toList());
    }

    /** Every placement at height {@code lowerY} must precede every placement at {@code upperY} (the slice gate). */
    private static void assertLevelBefore(List<BetterBlockPos> order, int lowerY, int upperY) {
        assertTrue("a y=" + upperY + " block was placed before y=" + lowerY + " completed: " + order,
                lastIndexAtY(order, lowerY) < firstIndexAtY(order, upperY));
    }

    private static int firstIndexAtY(List<BetterBlockPos> order, int y) {
        for (int i = 0; i < order.size(); i++) {
            if (order.get(i).y == y) {
                return i;
            }
        }
        return Integer.MAX_VALUE;
    }

    private static int lastIndexAtY(List<BetterBlockPos> order, int y) {
        int last = -1;
        for (int i = 0; i < order.size(); i++) {
            if (order.get(i).y == y) {
                last = i;
            }
        }
        return last;
    }

    /**
     * The whole schedule as a string: the drawn letters of the schematic blocks, in the order placed. Blocks whose
     * relative order is a don't-care share a letter (all prong bottoms 'A'), so every acceptable schedule collapses to
     * a small set of exact strings.
     */
    private static void assertPlacementOrder(AsciiWorld world, List<Planner.PlanStep> plan, String... acceptable) {
        StringBuilder order = new StringBuilder();
        for (Planner.PlanStep step : plan) {
            if (step.type == Planner.PlanStep.Type.PLACE_AT) {
                order.append(world.letterAt(step.pos));
            }
        }
        assertTrue("placement order was " + order + ", expected one of " + Arrays.asList(acceptable),
                Arrays.asList(acceptable).contains(order.toString()));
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
        List<Planner.PlanStep> plan = solveAndValidate(AsciiWorld.parse(
                ".XXX.",
                "@XXX.",
                "#####"));
        assertEquals(6, count(plan, Planner.PlanStep.Type.PLACE_AT));
        assertLevelBefore(placeOrder(plan), 1, 2);
    }

    @Test
    public void tridentBuildsBottomsThenProngByProngWithTheMiddleParked() {
        // the PLAN §9.7 trident, prongs three tall. the baseline goes down first; then every prong's bottom course
        // (all drawn 'A': their own stubs heal the walkway, so they commit freely and their relative order is a
        // don't-care). above that the build is TRANSPOSED - prong by prong, never level by level: a prong's second
        // course strands the player on it, and its slice unlocks keep feeding work at the player's feet until the tip.
        // the middle prong's second course D is the 3-splitter (its cut strands BOTH sides): it parks at penalty 2
        // with a deadness subscription until the first side prong dies; that wake, plus the return landing on the
        // severed seed beside it, puts the middle prong strictly between the two side prongs. so the schedule is
        // exactly one of two strings, by which side prong goes first.
        AsciiWorld world = AsciiWorld.parse(
                "C E G",
                "B D F",
                "A A A",
                "XXXXX@",
                "######");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXAAABCDEFG", "XXXXXAAAFGDEBC");
    }

    @Test
    public void cappedTridentDrainsEachProngThenBridgesTheCap() {
        // the trident again, now carrying a cap slice Z gated on all three prong tips. same schedule as above, and
        // only then the cap: its two over-air blocks imprint on side stances atop their placed neighbours
        // (sneak-places with lower blades) as the row bridges across the top.
        AsciiWorld world = AsciiWorld.parse(
                "ZZZZZ",
                "C E G",
                "B D F",
                "A A A",
                "XXXXX@",
                "######");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXAAABCDEFGZZZZZ", "XXXXXAAAFGDEBCZZZZZ");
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
                letters('X', 25) + "AB" + letters('C', 32) + letters('D', 18) + "E" + letters('G', 16));
    }

    @Test
    public void fracturedCourtyardBuildsFragmentsThenFountainThenRing() {
        // the fractured courtyard, end to end: the pad's completion charges the deep fountain D, which rests on BOTH
        // floor fragments (all drawn 'A': they unlock together, exempted from the peel hold because the charged
        // fountain is gated on them, and their interleaving is a don't-care) - proximity beats peel, but only one
        // proximity-radius wide: the ring C stays held through the fragments AND the fountain, and releases only when
        // the drain truly finishes. without the charge-at-release fix the barrier would advance vacuously at the pad
        // and start the ring before the fountain - the snowglobe seed.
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
                        ".C..D..C.",
                        ".C.....C.",
                        ".C.....C.",
                        ".C.....C.",
                        ".CCCCCCC.",
                        "........."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, letters('X', 49) + letters('A', 42) + "D" + letters('C', 24));
    }

    @Test
    public void floatingCapThatAttachesNowhereNeedsScaffolding() {
        // the cap touches only the middle prong, and the dilated gate box (3x2x3 below each block, G-1) rightly makes
        // it wait for ALL prongs - without that gate it would go up early, inside the pending side prongs' open-sky
        // boxes. this is a PROXIMITY unlock (no peel is involved: nothing encloses here), so no reunion machinery
        // applies; its one seed imprints on the abandoned middle-prong stub, none of its work attaches to the
        // player's navmesh, and reaching it needs transient scaffolding - not implemented, fail by name.
        AsciiWorld world = AsciiWorld.parse(
                " ZZZ",
                "B C D",
                "A A A",
                "XXXXX@",
                "######");
        try {
            new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            fail("expected the does-not-attach check to fire");
        } catch (IllegalStateException e) {
            assertTrue(e.getMessage(), e.getMessage().contains("needs transient scaffolding"));
        }
    }

    @Test
    public void oneAirGapIsGatedButNeedsScaffolding() {
        // the y-2 gate makes the floating block's ordering legal, but nothing gives it a support face or a stance -
        // the same does-not-attach category as the caps, caught eagerly at its (proximity) unlock
        AsciiWorld world = AsciiWorld.parse(
                "X.",
                "..",
                "X@",
                "##");
        try {
            new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            fail("expected the does-not-attach check to fire");
        } catch (IllegalStateException e) {
            assertTrue(e.getMessage(), e.getMessage().contains("needs transient scaffolding"));
        }
    }

    @Test
    public void capSeededOnlyAtopASpireNeedsScaffolding() {
        // same failure, taller: the full-width cap gates on all prongs (a proximity unlock - no peel anywhere), its
        // only support seed is the abandoned spire top, and nothing attaches to the player's navmesh.
        AsciiWorld world = AsciiWorld.parse(
                "XXXXX",
                "  X",
                "X X X",
                "X X X",
                "XXXXX@",
                "######");
        try {
            new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            fail("expected the does-not-attach check to fire");
        } catch (IllegalStateException e) {
            assertTrue(e.getMessage(), e.getMessage().contains("needs transient scaffolding"));
        }
    }
}
