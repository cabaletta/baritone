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
        int lastLower = -1, firstUpper = Integer.MAX_VALUE;
        for (int i = 0; i < order.size(); i++) {
            if (order.get(i).y == lowerY) {
                lastLower = Math.max(lastLower, i);
            }
            if (order.get(i).y == upperY) {
                firstUpper = Math.min(firstUpper, i);
            }
        }
        assertTrue("a y=" + upperY + " block was placed before y=" + lowerY + " completed: " + order, lastLower < firstUpper);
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
    public void tridentParksTheThreeSplitterUntilAWakeDowngradesIt() {
        // the PLAN §9.7 trident. the baseline slice goes down first (its completion unlocks all three prong slices at
        // once). the middle prong's FIRST course M splits nothing - its own stub heals the walkway, both sides ascend
        // onto it - which is exactly PLAN §9.7's sharpening: "the player's stub is live at a split exactly when the
        // splitting block is not its feature's last; the center prong splits on its second course". so the 3-splitter
        // is the second course T: tried while both side prongs still hold work, it strands them BOTH and parks at
        // penalty 2 with a deadness subscription. one whole side prong dying (its tip L or R placed) wakes T, which
        // then commits as a mere 2-splitter, and the returns collect the stranded pieces.
        AsciiWorld world = AsciiWorld.parse(
                "..L.T.R..",
                "..A.M.B..",
                "@.XXXXX..",
                "#########");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertEquals(11, count(plan, Planner.PlanStep.Type.PLACE_AT));
        List<BetterBlockPos> order = placeOrder(plan);
        assertLevelBefore(order, 1, 2); // the whole baseline before any prong bottom
        assertLevelBefore(order, 1, 3);
        // T parks while any penalty-0 work remains, so both side bottoms land first...
        assertTrue("T was not deferred past the left prong bottom", order.indexOf(world.pos('T')) > order.indexOf(world.pos('A')));
        assertTrue("T was not deferred past the right prong bottom", order.indexOf(world.pos('T')) > order.indexOf(world.pos('B')));
        // ...and it stays parked until a whole side is dead: some side's tip precedes it (that death is its wake)
        assertTrue("T committed before either side prong died - the park/wake never happened",
                order.indexOf(world.pos('T')) > Math.min(order.indexOf(world.pos('L')), order.indexOf(world.pos('R'))));
        assertTrue("prong tips must strand the player at least once", count(plan, Planner.PlanStep.Type.RETURN_MANEUVER_TO) >= 1);
    }
}
