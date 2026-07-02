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
import java.util.List;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

/** Unit tests for {@link SliceManager}: flood-filled slices, direct-touch gates, and the v0 shape rejects. */
public class SliceManagerTest {

    @Test
    public void airGapBeneathASliceIsGatedByTheYMinusTwoDependency() {
        // the upper block floats one above the lower: the G-1 gate box spans two levels, so this is a legal gating
        // (unlock on the lower block's completion), not a construction reject - though the unlocked block still has
        // nothing to place against or stand on, which is the planner's does-not-attach throw, not ours
        AsciiWorld world = AsciiWorld.parse(
                "A",
                ".",
                "B",
                "#");
        SliceManager slices = new SliceManager(world.schematic);
        assertFalse(slices.isUnlocked(world.pos('A')));
        List<SliceManager.Unlock> afterB = slices.blockPlaced(world.pos('B'));
        assertEquals(1, afterB.size());
        assertEquals(world.pos('A'), afterB.get(0).blocks.get(0));
        assertFalse(afterB.get(0).peelAdvanced); // a proximity unlock: its last gating slice just finished
    }

    @Test(expected = IllegalArgumentException.class)
    public void twoBottommostSlicesAreRejected() {
        new SliceManager(AsciiWorld.parse(
                "X..X",
                "####").schematic);
    }

    @Test
    public void tridentUnlocksBaselineThenProngsThenTips() {
        AsciiWorld world = AsciiWorld.parse(
                "X.X.X",
                "A.M.B",
                "XXXXX",
                "#####");
        SliceManager slices = new SliceManager(world.schematic);

        // only the baseline (the single bottommost slice) is buildable at the start
        List<BetterBlockPos> baseline = new ArrayList<>(slices.initiallyUnlockedBlocks());
        assertEquals(5, baseline.size());
        for (BetterBlockPos block : baseline) {
            assertEquals(1, block.y);
        }
        assertFalse(slices.isUnlocked(world.pos('M')));

        // nothing unlocks until the baseline's LAST block lands; then all three prong slices open at once
        List<SliceManager.Unlock> unlocked = new ArrayList<>();
        for (BetterBlockPos block : baseline) {
            unlocked.addAll(slices.blockPlaced(block));
        }
        assertEquals(3, unlocked.size());
        assertTrue(slices.isUnlocked(world.pos('A')));
        assertTrue(slices.isUnlocked(world.pos('M')));
        assertTrue(slices.isUnlocked(world.pos('B')));

        // each prong's tip waits on its own prong alone
        List<SliceManager.Unlock> afterA = slices.blockPlaced(world.pos('A'));
        assertEquals(1, afterA.size());
        assertEquals(world.pos('A').up(), afterA.get(0).blocks.get(0));
        assertFalse(slices.isUnlocked(world.pos('M').up()));
    }

    @Test
    public void peelBarrierHoldsTheRingUntilTheFountainStackDrains() {
        // the floor slab's dependents span two peels: the fountain A (deep, released alone) and the ring B (shallow,
        // held). the fountain's whole two-block stack is charged to the barrier - only its LAST completion releases
        // the ring
        // (the air ring between fountain and wall matters: without it they touch, fuse into one slice, and share a
        // peel - the §7.3.d chimera rule)
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "XXXXX",
                        "XXXXX",
                        "XXXXX",
                        "XXXXX",
                        "XXXXX"},
                new String[]{
                        "BBBBB",
                        "B...B",
                        "B.A.B",
                        "B...B",
                        "BBBBB"},
                new String[]{
                        ".....",
                        ".....",
                        "..F..",
                        ".....",
                        "....."});
        SliceManager slices = new SliceManager(world.schematic);
        List<SliceManager.Unlock> unlocked = new ArrayList<>();
        for (BetterBlockPos block : slices.initiallyUnlockedBlocks()) {
            unlocked.addAll(slices.blockPlaced(block));
        }
        assertEquals(1, unlocked.size()); // only the fountain bottom: the ring is a shallower peel
        assertTrue(slices.isUnlocked(world.pos('A')));
        assertFalse(slices.isUnlocked(world.pos('F')));

        List<SliceManager.Unlock> afterA = slices.blockPlaced(world.pos('A'));
        assertEquals(1, afterA.size()); // the fountain's second course: still inside the drain, ring still held
        assertEquals(world.pos('F'), afterA.get(0).blocks.get(0));
        assertFalse(afterA.get(0).peelAdvanced); // gate satisfaction, not a peel release

        List<SliceManager.Unlock> afterF = slices.blockPlaced(world.pos('F'));
        assertEquals(1, afterF.size()); // the drain hit zero: the whole ring releases as one slice
        assertTrue(afterF.get(0).peelAdvanced); // and it is a PEEL unlock: the planner owes it a reunion
        assertEquals(16, afterF.get(0).blocks.size());
        for (BetterBlockPos ring : afterF.get(0).blocks) {
            assertEquals('B', world.letterAt(ring));
        }
    }

    @Test
    public void armGatedThroughTheRingDoesNotDeadlockTheDrain() {
        // §7.3.d: the arm level D (ring, arm, and pillar cell fused into one slice) is gated on the pillar AND the
        // ring beneath it. it cannot unlock during the deep drain, so it is never charged to the barrier - the pillar
        // tops out at the arm and the ring releases anyway
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "XXXXX",
                        "XXXXX",
                        "XXXXX",
                        "XXXXX",
                        "XXXXX"},
                new String[]{
                        "CCCCC",
                        "C...C",
                        "C.A.C",
                        "C...C",
                        "CCCCC"},
                new String[]{
                        "DDDDD",
                        "D...D",
                        "D.DDD",
                        "D...D",
                        "DDDDD"});
        SliceManager slices = new SliceManager(world.schematic);
        List<SliceManager.Unlock> unlocked = new ArrayList<>();
        for (BetterBlockPos block : slices.initiallyUnlockedBlocks()) {
            unlocked.addAll(slices.blockPlaced(block));
        }
        assertEquals(1, unlocked.size()); // just the pillar bottom A, deep inside the ring
        // placing A tops out the pillar: the arm level stays locked (ring gate unmet), the ring releases
        List<SliceManager.Unlock> afterA = slices.blockPlaced(world.pos('A'));
        assertEquals(1, afterA.size());
        assertTrue(afterA.get(0).peelAdvanced);
        assertEquals(16, afterA.get(0).blocks.size());
        for (BetterBlockPos freed : afterA.get(0).blocks) {
            assertEquals('C', world.letterAt(freed));
        }
        for (BetterBlockPos armLevel : world.schematic) {
            if (world.letterAt(armLevel) == 'D') {
                assertFalse(slices.isUnlocked(armLevel));
            }
        }
    }

    @Test
    public void intermediatePlacementsUnlockNothing() {
        AsciiWorld world = AsciiWorld.parse(
                ".XXX.",
                "@XXX.",
                "#####");
        SliceManager slices = new SliceManager(world.schematic);
        List<BetterBlockPos> lower = new ArrayList<>(slices.initiallyUnlockedBlocks());
        assertEquals(3, lower.size());
        assertTrue(slices.blockPlaced(lower.get(0)).isEmpty());
        assertTrue(slices.blockPlaced(lower.get(1)).isEmpty());
        assertEquals(1, slices.blockPlaced(lower.get(2)).size()); // completion is the gate-opening event: one freed slice
    }
}
