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

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

public class AsciiWorldTest {

    @Test
    public void suppliesAnImplicitBuildplateAtYZero() {
        AsciiWorld world = AsciiWorld.parse("@.");

        assertEquals(new BetterBlockPos(0, 1, 0), world.start);
        assertTrue(world.buildNavmesh().hasBlock(new BetterBlockPos(0, 0, 0)));
        assertTrue(world.buildNavmesh().hasBlock(new BetterBlockPos(1, 0, 0)));
    }

    @Test
    public void threeDimensionalLevelsRunTopToBottom() {
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{"A"},
                new String[]{"B"},
                new String[]{"@"});

        assertEquals(new BetterBlockPos(0, 3, 0), world.pos('A'));
        assertEquals(new BetterBlockPos(0, 2, 0), world.pos('B'));
        assertEquals(new BetterBlockPos(0, 1, 0), world.start);
        assertEquals(Arrays.asList(world.pos('A'), world.pos('B')), new ArrayList<>(world.schematic));
    }

    @Test(expected = IllegalArgumentException.class)
    public void rejectsExplicitTerrain() {
        AsciiWorld.parse("#");
    }

    @Test(expected = IllegalArgumentException.class)
    public void rejectsMissingPlayerStart() {
        AsciiWorld.parse("A");
    }

    @Test
    public void replaceRedrawsImmutably() {
        AsciiWorld world = AsciiWorld.parse(
                "..B",
                "@AB");

        AsciiWorld deleted = world.replace('A', '.');
        assertEquals(2, deleted.schematic.size());
        assertTrue(!deleted.schematic.contains(world.pos('A')));

        AsciiWorld merged = world.replace('A', 'B'); // merging into a letter in use loosens the grouping
        assertEquals('B', merged.letterAt(world.pos('A')));
        assertEquals(3, merged.schematic.size());

        assertEquals('A', world.letterAt(world.pos('A'))); // the original is untouched
        assertEquals(new ArrayList<>(world.schematic), new ArrayList<>(merged.schematic)); // block order carries over
        assertEquals(world.start, deleted.start);
        assertTrue(deleted.buildNavmesh().hasBlock(new BetterBlockPos(2, 0, 0))); // buildplate carries over verbatim
    }

    @Test(expected = IllegalArgumentException.class)
    public void replaceRefusesALetterNotDrawn() {
        AsciiWorld.parse("@A").replace('B', '.');
    }
}
