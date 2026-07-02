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
                    player = step.pos;
                    break;
            }
        }
        for (BetterBlockPos block : world.schematic) {
            assertTrue("schematic block " + block + " never placed", replay.hasBlock(block));
        }
        return plan;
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
}
