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
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertSame;
import static org.junit.Assert.assertTrue;

/**
 * Unit tests for the Work/planner layer of {@link Navmesh}: imprinting, the two-level nearestWork resolution, deadness
 * probes, reunion promises, and imagineSurfaceCountIfPlacedAt. Each test hand-builds a minimal deterministic geometry - {@link NavmeshPhysicsTest}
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

    private static int layer(Navmesh nav, int y, String... rows) {
        int placed = 0;
        for (int z = 0; z < rows.length; z++) {
            for (int x = 0; x < rows[z].length(); x++) {
                if (rows[z].charAt(x) == 'X') {
                    nav.testOnlyManualPlace(x, y, z);
                    placed++;
                }
            }
        }
        return placed;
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
        nav.registerNewlyUnlockedWork(listener);
        nav.subscribeDeadness(listener);
        assertEquals(bp(8, 1, 0), listener.subscribedBlade); // jump-place geometry: its blade is its own cell

        Work toPlace = new Work(bp(5, 1, 0));
        nav.registerNewlyUnlockedWork(toPlace);

        // jump-place: the stance IS the removed blade, so the stance probe no-ops and a CUT probe (from the right severed
        // neighbour, which reaches the listener's blade mark on the still-fragmented graph) is what wakes it
        nav.commit(toPlace);

        assertEquals(1, listener.penalty);
        assertNull(listener.subscribedBlade);
    }

    @Test
    public void imagineNonSplittingPlacementReportsOneSurface() {
        Navmesh nav = new Navmesh(20, 20, 20);
        floor(nav, 0, 9, 0);

        assertEquals(1, nav.imagineSurfaceCountIfPlacedAt(bp(0, 1, 0), bp(5, 1, 0)));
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

        assertEquals(2, nav.imagineSurfaceCountIfPlacedAt(bp(1, 2, 0), bp(0, 3, 0)));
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

        // the player's own mesh is untouched: the severing is entirely within the disjoint lower mesh, and any promise
        // fallout there is commit's repair, not the speculation's to report
        assertEquals(1, nav.imagineSurfaceCountIfPlacedAt(bp(0, 10, 0), bp(0, 3, 0)));
    }

    /**
     * The scissors-interlock courtyard (counterexample.txt): two lower-blade works A=(2,3,2) and B=(5,3,5), blades on the
     * courtyard floor at (2,1,2)/(5,1,5), side stances up on the walls; each work's two ascend prongs carry the OTHER
     * work's stances. Returns the number of blocks placed (= the connected surface's size).
     */
    private static int buildScissorsCourtyard(Navmesh nav) {
        int placedBlocks = 0;
        placedBlocks += layer(nav, 3,
                "..XXXXXX",
                "..X....X",
                "XX...X.X",
                "X....X.X",
                "X....X.X",
                "X.XXX...",
                "X.......",
                "XXXXX...");
        placedBlocks += layer(nav, 2,
                "........",
                "........",
                "....X...",
                "........",
                "..X.....",
                ".......X",
                "........",
                ".....X..");
        placedBlocks += layer(nav, 1,
                "........",
                "........",
                "...X....",
                "..X.....",
                "........",
                "......X.",
                ".....X..",
                "........");
        placedBlocks += layer(nav, 0,
                "..XXXX..",
                "..X..X..",
                "XXX..X..",
                "X....X..",
                "X....X..",
                "XXXXXX..",
                "........",
                "........");
        return placedBlocks;
    }

    @Test
    public void multiStanceWorksCanBothBeThreeSplitters() {
        Navmesh nav = new Navmesh(8, 8, 8);
        int placedBlocks = buildScissorsCourtyard(nav);

        BetterBlockPos aWork = bp(2, 3, 2);
        BetterBlockPos bWork = bp(5, 3, 5);
        BetterBlockPos aStance1 = bp(2, 4, 1);
        BetterBlockPos aStance2 = bp(1, 4, 2);
        BetterBlockPos bStance1 = bp(5, 4, 4);
        BetterBlockPos bStance2 = bp(4, 4, 5);
        assertEquals(placedBlocks, nav.requireSurfaceSize(aStance1.x, aStance1.y, aStance1.z));

        Work aAtStance1 = new Work(aWork);
        Work aAtStance2 = new Work(aWork);
        Work bAtStance1 = new Work(bWork);
        Work bAtStance2 = new Work(bWork);
        nav.testOnlyImprint(aAtStance1, aStance1);
        nav.testOnlyImprint(aAtStance2, aStance2);
        nav.testOnlyImprint(bAtStance1, bStance1);
        nav.testOnlyImprint(bAtStance2, bStance2);

        assertEquals(3, nav.imagineSurfaceCountIfPlacedAt(aStance1, aWork));
        assertEquals(3, nav.imagineSurfaceCountIfPlacedAt(bStance1, bWork));

        nav.testOnlyManualPlace(aWork);
        assertFalse(nav.connected(aWork.up(), bStance1));
        assertFalse(nav.connected(aWork.up(), bStance2));
        assertFalse(nav.connected(bStance1, bStance2));
        nav.testOnlyManualRemove(aWork);

        nav.testOnlyManualPlace(bWork);
        assertFalse(nav.connected(bWork.up(), aStance1));
        assertFalse(nav.connected(bWork.up(), aStance2));
        assertFalse(nav.connected(aStance1, aStance2));
        nav.testOnlyManualRemove(bWork);
    }

    @Test
    public void nearestListenerIsTourNearest_monotonicOutThenWrap() {
        // a 1D line of stances (x,1,0), connected only left<->right, so the Euler tour is a single path. every cell
        // carries a subscribed blade mark (jump-place geometry: blade == block cell). firing repeatedly from the middle
        // consumes them in tour order: outward in the tour's (arbitrary) direction to one end, then wrapping through the
        // far end to sweep the other side near->far.
        // NOT euclidean-nearest per ping (it would never be 5,4,6,3,...) - it is exactly one of two monotonic sweeps.
        Navmesh nav = new Navmesh(20, 20, 20);
        floor(nav, 0, 9, 0);
        for (int x = 0; x <= 9; x++) {
            Work w = new Work(bp(x, 1, 0));
            w.penalty = 10;
            nav.registerNewlyUnlockedWork(w);
            nav.subscribeDeadness(w);
        }

        List<Integer> wakeOrder = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            Work woken = nav.nearestSubscriber(bp(5, 1, 0));
            wakeOrder.add(woken.blockPos.x);
            nav.unsubscribeDeadness(woken); // consume, exactly as a fired probe would
        }

        List<Integer> sweepUpThenWrap = Arrays.asList(5, 6, 7, 8, 9, 4, 3, 2, 1, 0);
        List<Integer> sweepDownThenWrap = Arrays.asList(5, 4, 3, 2, 1, 0, 6, 7, 8, 9);
        assertTrue("wake order was " + wakeOrder + ", expected " + sweepUpThenWrap + " or " + sweepDownThenWrap,
                wakeOrder.equals(sweepUpThenWrap) || wakeOrder.equals(sweepDownThenWrap));
    }

    @Test
    public void deadnessWakeReachesAGateWhoseStanceIsStrandedInAnotherFragment() {
        // the receiver-location case the comb never exercises (there, stance == blade): A is a lower-blade splitter whose
        // blade (2,1,2) sits on the courtyard floor while its imprinted stance (2,4,1) sits up on the north wall.
        // committing B consumes the last work of A's east prong (B itself) and strands the wall run holding A's stance in
        // a different fragment from A's blade. the wake lands via a kept-fragment probe meeting A's BLADE mark - the blade
        // borders the dying region, so it shares a fragment with a probe origin no matter how the cut shatters the tour,
        // which is exactly what a stance mark cannot promise. the wake owes nothing to where the stance landed.
        Navmesh nav = new Navmesh(8, 8, 8);
        buildScissorsCourtyard(nav);

        Work a = new Work(bp(2, 3, 2));
        nav.testOnlyImprint(a, bp(2, 4, 1)); // Rule C-7: credited to this single stance
        a.penalty = 2;
        nav.propagateUpdatedAttachmentFrom(a);
        nav.subscribeDeadness(a);
        assertEquals(bp(2, 1, 2), a.subscribedBlade); // the lower blade, two below the block and far from the stance

        Work b = new Work(bp(5, 3, 5));
        nav.testOnlyImprint(b, bp(5, 4, 4));
        assertTrue(nav.connected(bp(2, 1, 2), bp(2, 4, 1)));

        List<BetterBlockPos> minted = nav.repairReunionPromises(b.blockPos, nav.commit(b));

        assertFalse(nav.connected(bp(2, 1, 2), bp(2, 4, 1))); // A's stance really is severed from A's blade now
        assertEquals(1, a.penalty);
        assertNull(a.subscribedBlade);

        // the reunion invariant after the same commit: of the two stranded wall runs, only the one holding A's stance
        // is workful, and it gets exactly one fresh promise; the workless run gets none
        assertEquals(1, minted.size());
        assertTrue(nav.connected(minted.get(0), bp(2, 4, 1)));
        assertTrue(nav.lookupRootNodeSummary(bp(2, 4, 1)).hasReunionCell);
        assertFalse(nav.lookupRootNodeSummary(bp(1, 4, 2)).hasReunionCell);
    }

    @Test
    public void workCompletionStanceProbeWakesTheGateThroughItsBladeMark() {
        // the pure work-completion mechanism: E's block at (4,3,3) severs nothing (no standing cell in its column below,
        // so it has no blade), so committing it fires NO cut probes - only the single stance probe from E's pre-placement
        // perch (5,4,3). that perch sits in A's east prong, and E was that prong's last work, so the probe must wake A:
        // it walks from the just-emptied region and meets A's blade mark at (2,1,2), the gate at the region's boundary.
        Navmesh nav = new Navmesh(8, 8, 8);
        buildScissorsCourtyard(nav);

        Work a = new Work(bp(2, 3, 2));
        nav.testOnlyImprint(a, bp(2, 4, 1));
        a.penalty = 2;
        nav.propagateUpdatedAttachmentFrom(a);
        nav.subscribeDeadness(a);

        Work e = new Work(bp(4, 3, 3));
        nav.testOnlyImprint(e, bp(5, 4, 3));

        assertTrue(nav.repairReunionPromises(e.blockPos, nav.commit(e)).isEmpty()); // severs nothing, so it abandons nothing and owes no promises

        assertEquals(1, a.penalty);
        assertNull(a.subscribedBlade);
    }

    @Test
    public void committedTwoSplitMintsAPromiseInTheAbandonedPiece() {
        // floor line with a cap at (4,3,0), so placing (5,1,0) leaves the left side severed: the stub reconnects only
        // rightward (the left ascend needs the capped clearance). the left piece still holds work, so commit must mint
        // exactly one promise there, at the severed seed - the cell the player was last connected to it from.
        Navmesh nav = new Navmesh(20, 20, 20);
        floor(nav, 0, 9, 0);
        nav.testOnlyManualPlace(4, 3, 0);

        Work left = new Work(bp(2, 1, 0));
        nav.registerNewlyUnlockedWork(left);
        Work toPlace = new Work(bp(5, 1, 0));
        nav.registerNewlyUnlockedWork(toPlace);

        List<BetterBlockPos> minted = nav.repairReunionPromises(toPlace.blockPos, nav.commit(toPlace));

        assertFalse(nav.connected(bp(4, 1, 0), bp(5, 2, 0))); // left side really is abandoned
        assertEquals(1, minted.size());
        assertEquals(bp(4, 1, 0), minted.get(0));
        assertTrue(nav.isPromisedReunion(bp(4, 1, 0)));
        assertTrue(nav.lookupRootNodeSummary(bp(2, 1, 0)).hasReunionCell);
    }

    @Test
    public void suffocatedPromiseIsReplacedWithinItsPiece() {
        // the overhang case: the lower mesh (0..2,1,0) carries work at (0,1,0) and a promise at (2,1,0). the committed
        // block at (2,2,0) - placed from the perch (3,3,0) above - steals the promised cell's head (blade = S.down).
        // the promise dies with the cell, and since the surviving piece still has work, a replacement is minted at the
        // severed seed (1,1,0).
        Navmesh nav = new Navmesh(20, 20, 20);
        nav.testOnlyManualPlace(0, 0, 0);
        nav.testOnlyManualPlace(1, 0, 0);
        nav.testOnlyManualPlace(2, 0, 0);
        nav.testOnlyManualPlace(3, 2, 0); // floor for the perch (3,3,0); also solid, so (2,1,0) has no ascend east

        Work lowWork = new Work(bp(0, 1, 0));
        nav.registerNewlyUnlockedWork(lowWork);
        nav.promiseReunion(bp(2, 1, 0));

        Work t = new Work(bp(2, 2, 0));
        nav.testOnlyImprint(t, bp(3, 3, 0));
        assertFalse(nav.connected(bp(2, 1, 0), bp(3, 3, 0))); // the perch mesh and the lower mesh are already disjoint

        List<BetterBlockPos> minted = nav.repairReunionPromises(t.blockPos, nav.commit(t));

        assertFalse(nav.isPromisedReunion(bp(2, 1, 0))); // suffocated with its cell
        assertEquals(1, minted.size());
        assertEquals(bp(1, 1, 0), minted.get(0));
        assertTrue(nav.lookupRootNodeSummary(bp(0, 1, 0)).hasReunionCell);
        assertTrue(nav.connected(bp(2, 3, 0), bp(3, 3, 0))); // and the stub healed onto the player's perch, not the lower mesh
    }

    @Test
    public void orphanedPromiseIsDeletedAndTheWorkfulPieceGetsItsOwn() {
        // a ground stretch with work steps up to a ledge holding the promise. the committed block at (2,3,0) has a
        // lower blade at (2,1,0) (only its ascends die), splitting ground from ledge: the promise at (5,2,0) now sits
        // in a workless piece - deleted - and the workful ground piece gets a fresh promise at its severed seed.
        Navmesh nav = new Navmesh(20, 20, 20);
        nav.testOnlyManualPlace(0, 0, 0);
        nav.testOnlyManualPlace(1, 0, 0);
        nav.testOnlyManualPlace(2, 0, 0);
        nav.testOnlyManualPlace(3, 1, 0); // the ledge floor: cells (3..5,2,0)
        nav.testOnlyManualPlace(4, 1, 0);
        nav.testOnlyManualPlace(5, 1, 0);
        nav.testOnlyManualPlace(2, 3, 1); // floor for the committed work's perch (2,4,1)

        Work groundWork = new Work(bp(0, 1, 0));
        nav.registerNewlyUnlockedWork(groundWork);
        nav.promiseReunion(bp(5, 2, 0));
        assertTrue(nav.connected(bp(0, 1, 0), bp(5, 2, 0))); // one mesh, up the step

        Work e = new Work(bp(2, 3, 0));
        nav.testOnlyImprint(e, bp(2, 4, 1));

        List<BetterBlockPos> minted = nav.repairReunionPromises(e.blockPos, nav.commit(e));

        assertFalse(nav.connected(bp(2, 1, 0), bp(3, 2, 0))); // the step ascend is severed
        assertFalse(nav.isPromisedReunion(bp(5, 2, 0))); // orphaned: its piece has nothing to return for
        assertEquals(1, minted.size());
        assertEquals(bp(2, 1, 0), minted.get(0));
        assertTrue(nav.lookupRootNodeSummary(bp(0, 1, 0)).hasReunionCell);
    }
}
