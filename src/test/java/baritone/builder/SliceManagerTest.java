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
import java.util.LinkedHashSet;
import java.util.List;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

/** Unit tests for {@link SliceManager}: flood-filled slices, direct-touch gates, and the v0 shape rejects. */
public class SliceManagerTest {

    @Test(expected = IllegalArgumentException.class)
    public void airGapBeneathASliceIsRejected() {
        // the upper block floats one above the lower: its real gate is the deferred y-2 dependency, so v0 rejects it
        new SliceManager(AsciiWorld.parse(
                "X",
                ".",
                "X",
                "#").schematic);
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
        LinkedHashSet<BetterBlockPos> unlocked = new LinkedHashSet<>();
        for (BetterBlockPos block : baseline) {
            unlocked.addAll(slices.blockPlaced(block));
        }
        assertEquals(3, unlocked.size());
        assertTrue(slices.isUnlocked(world.pos('A')));
        assertTrue(slices.isUnlocked(world.pos('M')));
        assertTrue(slices.isUnlocked(world.pos('B')));

        // each prong's tip waits on its own prong alone
        List<BetterBlockPos> afterA = slices.blockPlaced(world.pos('A'));
        assertEquals(1, afterA.size());
        assertEquals(world.pos('A').up(), afterA.get(0));
        assertFalse(slices.isUnlocked(world.pos('M').up()));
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
        assertEquals(3, slices.blockPlaced(lower.get(2)).size()); // completion is the gate-opening event
    }
}
