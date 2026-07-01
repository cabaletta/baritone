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

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertSame;
import static org.junit.Assert.assertTrue;

/**
 * Unit tests for the Work/planner layer of {@link Navmesh}: imprinting, the two-level nearestWork resolution, deadness
 * probes, and imagineIfIPlacedAt. Each test hand-builds a minimal deterministic geometry - {@link NavmeshPhysicsTest}
 * already covers the raw connectivity physics, so these focus on what happens on top of it.
 */
public class NavmeshWorkTest {

    private static BetterBlockPos bp(int x, int y, int z) {
        return new BetterBlockPos(x, y, z);
    }

    private static void floor(Navmesh nav, int x0, int x1, int z) {
        for (int x = x0; x <= x1; x++) {
            nav.testOnlyManualPlace(x, 0, z);
        }
    }

    @Test
    public void registerImprintsImmediatelyOnStandableStance() {
        // flat floor: a work's jump-place stance (blockPos itself) is standable right away, so it imprints on registration
        Navmesh nav = new Navmesh(20, 20, 20);
        floor(nav, 0, 9, 0);

        Work work = new Work(bp(5, 1, 0));
        nav.registerNewlyUnlockedWork(work);

        assertEquals(bp(5, 1, 0), work.playerStance);
        assertTrue(nav.lookupRootNodeSummary(bp(0, 1, 0)).hasWork());
        assertSame(work, nav.nearestWork(bp(0, 1, 0), summary -> summary.hasWork()));
    }

    @Test
    public void parkedWorkImprintsOnlyOnceItsStanceBecomesStandable() {
        Navmesh nav = new Navmesh(20, 20, 20);
        floor(nav, 0, 3, 0);

        // nothing under (10,4,0) yet, so none of this work's five stances are standable: it parks, unimprinted
        Work work = new Work(bp(10, 5, 0));
        nav.registerNewlyUnlockedWork(work);
        assertNull(work.playerStance);

        // give its jump-place stance a floor, then announce it - now it imprints
        nav.testOnlyManualPlace(10, 4, 0);
        assertFalse(nav.lookupRootNodeSummary(bp(10, 5, 0)).hasWork());
        nav.unlockWork(bp(10, 5, 0));

        assertEquals(bp(10, 5, 0), work.playerStance);
        assertTrue(nav.lookupRootNodeSummary(bp(10, 5, 0)).hasWork());
        assertSame(work, nav.nearestWork(bp(10, 5, 0), summary -> summary.hasWork()));
    }

    @Test
    public void nearestWorkResolvesAmongCoLocatedWorks() {
        // a pillar at (5,1,0) makes (5,2,0) standable; two works end up sharing it as their stance
        Navmesh nav = new Navmesh(20, 20, 20);
        nav.testOnlyManualPlace(5, 1, 0);
        floor(nav, 6, 8, 0);

        Work jump = new Work(bp(5, 2, 0)); // jump-places from (5,2,0) itself
        jump.penalty = 5;
        nav.registerNewlyUnlockedWork(jump);
        assertEquals(bp(5, 2, 0), jump.playerStance);

        Work side = new Work(bp(4, 1, 0)); // no floor under (4,1,0), so it side-places from the perch (5,2,0)
        side.penalty = 2;
        nav.registerNewlyUnlockedWork(side);
        assertEquals(bp(5, 2, 0), side.playerStance);

        // both live at (5,2,0); the min-penalty query must return the penalty-2 one, not merely the first at that stance
        int min = nav.lookupRootNodeSummary(bp(8, 1, 0)).minPenalty;
        assertEquals(2, min);
        Work found = nav.nearestWork(bp(8, 1, 0), summary -> summary.hasWork() && summary.minPenalty <= min);
        assertSame(side, found);
    }

    @Test
    public void placingWorkFiresDeadnessProbeThatWakesASubscribedListener() {
        // 1-wide floor line; a parked-splitter listener sits to the right, a placement happens in the middle
        Navmesh nav = new Navmesh(20, 20, 20);
        floor(nav, 0, 9, 0);

        Work listener = new Work(bp(8, 1, 0));
        listener.penalty = 5;
        listener.deadnessListener = true;
        nav.registerNewlyUnlockedWork(listener);

        Work toPlace = new Work(bp(5, 1, 0));
        nav.registerNewlyUnlockedWork(toPlace);

        // jump-place: the stance IS the removed blade, so the stance probe no-ops and a CUT probe (from the right severed
        // neighbour, which reaches the listener on the still-fragmented graph) is what wakes it
        nav.commit(toPlace);

        assertEquals(1, listener.penalty);
        assertFalse(listener.deadnessListener);
    }

    @Test
    public void imagineNonSplittingPlacementReportsOneSurface() {
        Navmesh nav = new Navmesh(20, 20, 20);
        floor(nav, 0, 9, 0);

        SplitSummary split = nav.imagineIfIPlacedAt(bp(0, 1, 0), bp(5, 1, 0));

        assertEquals(1, split.surfaceCount);
        assertFalse(split.causedALowerSplit());
    }

    @Test
    public void imagineClearanceCutTwoBelowSplitsThePlayersOwnSurface() {
        // regression for the S.down2 blade: placing high at (0,3,0) severs the ascend edge (0,1,0)->(1,2,0) two below.
        // cap (0,4,0)'s head so the player's new perch is not itself a spurious third piece.
        Navmesh nav = new Navmesh(20, 20, 20);
        nav.testOnlyManualPlace(0, 0, 0); // floor for stance (0,1,0)
        nav.testOnlyManualPlace(1, 1, 0); // floor for stance (1,2,0)
        nav.testOnlyManualPlace(0, 5, 0); // caps the head of (0,4,0)

        Work low = new Work(bp(0, 1, 0));
        nav.registerNewlyUnlockedWork(low);
        Work high = new Work(bp(1, 2, 0));
        nav.registerNewlyUnlockedWork(high);
        assertEquals(bp(0, 1, 0), low.playerStance);
        assertEquals(bp(1, 2, 0), high.playerStance);
        assertTrue(nav.connected(bp(0, 1, 0), bp(1, 2, 0)));

        SplitSummary split = nav.imagineIfIPlacedAt(bp(1, 2, 0), bp(0, 3, 0));

        assertEquals(2, split.surfaceCount);
        assertNotNull(split.getReunionCell());
        assertFalse(split.causedALowerSplit());
    }

    @Test
    public void imagineClearanceCutSeversADisjointLowerMesh() {
        // regression for the S.down2 blade in the lower-mesh case: the player is on a separate high perch, and the
        // placement severs a two-part lower mesh it is not standing on
        Navmesh nav = new Navmesh(20, 20, 20);
        nav.testOnlyManualPlace(0, 0, 0); // floor for lower stance (0,1,0)
        nav.testOnlyManualPlace(1, 1, 0); // floor for lower stance (1,2,0)
        nav.testOnlyManualPlace(0, 9, 0); // floor for the player's isolated high stance (0,10,0)

        Work a = new Work(bp(0, 1, 0));
        nav.registerNewlyUnlockedWork(a);
        Work b = new Work(bp(1, 2, 0));
        nav.registerNewlyUnlockedWork(b);
        assertTrue(nav.connected(bp(0, 1, 0), bp(1, 2, 0)));
        assertFalse(nav.connected(bp(0, 1, 0), bp(0, 10, 0)));

        SplitSummary split = nav.imagineIfIPlacedAt(bp(0, 10, 0), bp(0, 3, 0));

        assertEquals(1, split.surfaceCount); // the player's own mesh is untouched
        assertTrue(split.causedALowerSplit());
        assertEquals(2, split.lowerSplitReunionCells().size());
    }

    @Test
    public void nearestListenerIsTourNearest_monotonicOutThenWrap() {
        // a 1D line of stances (x,1,0), connected only left<->right, so the Euler tour is a single path. every stance
        // hosts a subscribed listener. firing repeatedly from the middle consumes them in tour order: outward in the
        // tour's (arbitrary) direction to one end, then wrapping through the far end to sweep the other side near->far.
        // NOT euclidean-nearest per ping (it would never be 5,4,6,3,...) - it is exactly one of two monotonic sweeps.
        Navmesh nav = new Navmesh(20, 20, 20);
        floor(nav, 0, 9, 0);
        for (int x = 0; x <= 9; x++) {
            Work w = new Work(bp(x, 1, 0));
            w.penalty = 10;
            w.deadnessListener = true;
            nav.registerNewlyUnlockedWork(w);
        }

        List<Integer> wakeOrder = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            Work woken = nav.nearestWork(bp(5, 1, 0), summary -> summary.anyDeadnessListener);
            wakeOrder.add(woken.blockPos.x);
            woken.deadnessListener = false; // consume, exactly as a fired probe would
            nav.propagateUpdatedAttachmentFrom(woken);
        }

        List<Integer> sweepUpThenWrap = Arrays.asList(5, 6, 7, 8, 9, 4, 3, 2, 1, 0);
        List<Integer> sweepDownThenWrap = Arrays.asList(5, 4, 3, 2, 1, 0, 6, 7, 8, 9);
        assertTrue("wake order was " + wakeOrder + ", expected " + sweepUpThenWrap + " or " + sweepDownThenWrap,
                wakeOrder.equals(sweepUpThenWrap) || wakeOrder.equals(sweepDownThenWrap));
    }
}
