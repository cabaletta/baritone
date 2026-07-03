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

/** Unit tests for {@link SliceManager}: flood-filled slices, G-1 gate boxes, peel barriers, and the v0 shape rejects. */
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
    public void diagonalRestOnTheHeldRingRidesInAfterIt() {
        // the proximity/peel cycle, resolved by deleting exactly one peel edge (never by exempting the gate): fountain
        // B is the deep peel over the floor, but it RESTS (diagonally, at the corner) on ring A, which the peel order
        // holds. proximity is physics and wins, so the "B before A" peel edge is deleted: B is uncharged from the drain
        // so the ring releases on the normal peel advance, but B stays gated on the ring and rides in AFTER it, once the
        // surface it rests on exists. Nothing else changes - when the ring completes, the fountain B and the parapet C
        // unlock together (both rest on the ring), and the parapet no longer waits on the fountain (a free don't-care).
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "XXXXX",
                        "XXXXX",
                        "XXXXX",
                        "XXXXX",
                        "XXXXX"},
                new String[]{
                        "AAAAA",
                        "A...A",
                        "A...A",
                        "A...A",
                        "AAAAA"},
                new String[]{
                        "..CCC",
                        ".B..C",
                        "C...C",
                        "C...C",
                        "CCCCC"});
        SliceManager slices = new SliceManager(world.schematic);
        List<SliceManager.Unlock> afterFloor = new ArrayList<>();
        for (BetterBlockPos block : slices.initiallyUnlockedBlocks()) {
            afterFloor.addAll(slices.blockPlaced(block));
        }
        assertEquals(1, afterFloor.size());
        assertTrue(afterFloor.get(0).peelAdvanced); // the ring: the fountain's "B before A" edge deleted, so the drain advances to it
        assertEquals(16, afterFloor.get(0).blocks.size());
        for (BetterBlockPos ring : afterFloor.get(0).blocks) {
            assertEquals('A', world.letterAt(ring));
        }
        assertFalse(slices.isUnlocked(world.pos('B'))); // the fountain waits for the ring it rests on
        for (BetterBlockPos held : world.schematic) {
            if (world.letterAt(held) == 'C') {
                assertFalse(slices.isUnlocked(held)); // the parapet rests on the ring too: it waits for it as well
            }
        }

        List<SliceManager.Unlock> afterRing = new ArrayList<>();
        for (BetterBlockPos block : afterFloor.get(0).blocks) {
            afterRing.addAll(slices.blockPlaced(block));
        }
        // the ring done, the fountain and the parapet both unlock - both rest on it, both plain proximity unlocks
        assertEquals(2, afterRing.size());
        int bCount = 0, cCount = 0;
        for (SliceManager.Unlock freed : afterRing) {
            assertFalse(freed.peelAdvanced);
            char letter = world.letterAt(freed.blocks.get(0));
            if (letter == 'B') {
                bCount++;
                assertEquals(1, freed.blocks.size());
            }
            if (letter == 'C') {
                cCount++;
                assertEquals(13, freed.blocks.size());
            }
        }
        assertEquals(1, bCount);
        assertEquals(1, cCount);
    }

    @Test
    public void fracturedFloorHoldsTheDrainAcrossTheOtherFragment() {
        // the fractured courtyard: the fountain D is the deep peel over the pad, gated on BOTH floor fragments (A
        // left, B right, split by an air seam; D hovers over the seam, one fragment under each arm of its plus - a
        // fountain face-supported ON a fragment could never plus-gate on the disjoint sibling, since the plus cells
        // are exactly the support cell's own neighbours). D is a proximity/peel cycle against both peel-held fragments,
        // so the "D before fragment" peel edge is deleted: D is uncharged from the drain (rather than the fragments
        // being exempted). With the deep drain gone the pad's barrier advances at once and both fragments release on the
        // normal peel advance. D stays gated on BOTH and rides in after them: after the FIRST fragment completes,
        // nothing unlocks - D's other gate is still unbuilt - and only when the second lands does D unlock. Its own
        // completion releases the ring.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "XXXXXXX",
                        "XXXXXXX",
                        "XXXXXXX",
                        "XXXXXXX",
                        "XXXXXXX",
                        "XXXXXXX",
                        "XXXXXXX"},
                new String[]{
                        "AAAA.BB",
                        "AAAA.BB",
                        "AAAA.BB",
                        "AAA.BBB",
                        "AAA.BBB",
                        "AAA.BBB",
                        "AAA.BBB"},
                new String[]{
                        "CCCCCCC",
                        "C.....C",
                        "C.....C",
                        "C..D..C",
                        "C.....C",
                        "C.....C",
                        "CCCCCCC"});
        SliceManager slices = new SliceManager(world.schematic);
        List<SliceManager.Unlock> afterPad = new ArrayList<>();
        for (BetterBlockPos block : slices.initiallyUnlockedBlocks()) {
            afterPad.addAll(slices.blockPlaced(block));
        }
        assertEquals(2, afterPad.size()); // both fragments release: the fountain's peel edge to them deleted, drain advances
        for (SliceManager.Unlock fragment : afterPad) {
            assertTrue(fragment.peelAdvanced);
            char letter = world.letterAt(fragment.blocks.get(0));
            assertTrue(letter == 'A' || letter == 'B');
        }
        assertFalse(slices.isUnlocked(world.pos('D')));

        List<SliceManager.Unlock> afterLeft = new ArrayList<>();
        for (BetterBlockPos block : world.schematic) {
            if (world.letterAt(block) == 'A') {
                afterLeft.addAll(slices.blockPlaced(block));
            }
        }
        assertTrue(afterLeft.isEmpty()); // the hold: the fountain still waits on the sibling fragment, the ring on the drain

        List<SliceManager.Unlock> afterRight = new ArrayList<>();
        for (BetterBlockPos block : world.schematic) {
            if (world.letterAt(block) == 'B') {
                afterRight.addAll(slices.blockPlaced(block));
            }
        }
        assertEquals(1, afterRight.size());
        assertFalse(afterRight.get(0).peelAdvanced); // the fountain: its last gating fragment just finished
        assertEquals(world.pos('D'), afterRight.get(0).blocks.get(0));

        List<SliceManager.Unlock> afterFountain = slices.blockPlaced(world.pos('D'));
        assertEquals(1, afterFountain.size());
        assertTrue(afterFountain.get(0).peelAdvanced); // the whole drain is done: the ring releases
        assertEquals(24, afterFountain.get(0).blocks.size());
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
