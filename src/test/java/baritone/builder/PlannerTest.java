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
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.function.Consumer;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

/**
 * End-to-end tests for the v0 {@link Planner}: build the terrain, run the greedy loop, then replay the finished plan
 * step by step against a fresh navmesh (the PLAN §13 validator posture: legality is re-derived from physics, never
 * trusted from the planner's own bookkeeping).
 */
public class PlannerTest {

    private static BetterBlockPos bp(int x, int y, int z) {
        return new BetterBlockPos(x, y, z);
    }

    private static Set<BetterBlockPos> schematic(BetterBlockPos... blocks) {
        return new LinkedHashSet<>(Arrays.asList(blocks));
    }

    private static void floor(Navmesh nav, int x0, int x1) {
        for (int x = x0; x <= x1; x++) {
            nav.testOnlyManualPlace(x, 0, 0);
        }
    }

    /** Run the planner on freshly built terrain, then replay its plan on a second fresh copy. */
    private static List<Planner.PlanStep> solveAndValidate(Consumer<Navmesh> terrain, Set<BetterBlockPos> schematic, BetterBlockPos start) {
        Navmesh nav = new Navmesh(20, 20, 20);
        terrain.accept(nav);
        List<Planner.PlanStep> plan = new Planner(nav, schematic, start).solve();

        Navmesh replay = new Navmesh(20, 20, 20);
        terrain.accept(replay);
        BetterBlockPos player = start;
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
        for (BetterBlockPos block : schematic) {
            assertTrue("schematic block " + block + " never placed", replay.hasBlock(block));
        }
        return plan;
    }

    private static long count(List<Planner.PlanStep> plan, Planner.PlanStep.Type type) {
        return plan.stream().filter(step -> step.type == type).count();
    }

    @Test
    public void flatRowPlacesEverythingWithoutReturns() {
        List<Planner.PlanStep> plan = solveAndValidate(
                nav -> floor(nav, 0, 9),
                schematic(bp(2, 1, 0), bp(3, 1, 0), bp(4, 1, 0)),
                bp(0, 1, 0));
        assertEquals(3, count(plan, Planner.PlanStep.Type.PLACE_AT));
        assertEquals(0, count(plan, Planner.PlanStep.Type.RETURN_MANEUVER_TO));
    }

    @Test
    public void pillarRisesOnItsOwnStubsAndAbandonsTheWorklessGround() {
        // each course registers only once the one below is placed (the support frontier), imprints on the stub the
        // player is standing on, and the ground left behind holds no work so no reunion is ever owed
        List<Planner.PlanStep> plan = solveAndValidate(
                nav -> floor(nav, 0, 9),
                schematic(bp(5, 1, 0), bp(5, 2, 0), bp(5, 3, 0)),
                bp(0, 1, 0));
        assertEquals(3, count(plan, Planner.PlanStep.Type.PLACE_AT));
        assertEquals(0, count(plan, Planner.PlanStep.Type.RETURN_MANEUVER_TO));
    }

    @Test
    public void twoSplittersDeferThenCommitWithOneReturn() {
        // caps around both placements make each a genuine 2-split (the stub cannot heal back). both defer once at
        // penalty 0; the far one commits first (nearest to the player), stranding the side that still holds the other
        // work - commit mints that side's promise, and the return maneuver services it.
        List<Planner.PlanStep> plan = solveAndValidate(
                nav -> {
                    floor(nav, 0, 9);
                    nav.testOnlyManualPlace(2, 3, 0);
                    nav.testOnlyManualPlace(4, 3, 0);
                    nav.testOnlyManualPlace(5, 3, 0);
                    nav.testOnlyManualPlace(7, 3, 0);
                },
                schematic(bp(3, 1, 0), bp(6, 1, 0)),
                bp(9, 1, 0));
        assertEquals(2, count(plan, Planner.PlanStep.Type.PLACE_AT));
        assertEquals(1, count(plan, Planner.PlanStep.Type.RETURN_MANEUVER_TO));
    }

    @Test
    public void tridentParksTheThreeSplitterUntilAWakeDowngradesIt() {
        // the §9.6 story end to end: the middle block, tried first (the player starts on its jump stance), would
        // strand live work on BOTH sides - a 3-splitter. it parks at penalty 2 with a deadness subscription on its
        // blade. the sides defer once each as 2-splitters, then commit; completing a side empties one of the middle's
        // prongs, and the commit's probe wakes it (penalty 1). it then commits as a mere 2-splitter, and the two
        // returns collect the pieces.
        List<Planner.PlanStep> plan = solveAndValidate(
                nav -> {
                    floor(nav, 0, 6);
                    nav.testOnlyManualPlace(2, 3, 0);
                    nav.testOnlyManualPlace(4, 3, 0);
                },
                schematic(bp(1, 1, 0), bp(3, 1, 0), bp(5, 1, 0)),
                bp(3, 1, 0));
        assertEquals(3, count(plan, Planner.PlanStep.Type.PLACE_AT));
        assertEquals(2, count(plan, Planner.PlanStep.Type.RETURN_MANEUVER_TO));
        // the cascade's signature: the middle is NOT placed first (it parked as a 3-splitter while a side went down),
        // and NOT last (the side's completion woke it, and it committed as a 2-splitter before the far side)
        List<BetterBlockPos> placeOrder = plan.stream()
                .filter(step -> step.type == Planner.PlanStep.Type.PLACE_AT)
                .map(step -> step.pos)
                .collect(java.util.stream.Collectors.toList());
        assertEquals(bp(3, 1, 0), placeOrder.get(1));
    }
}
