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

package baritone.pathing.movement;

import baritone.api.utils.BetterBlockPos;
import baritone.pathing.movement.movements.MovementFly;
import org.junit.Test;

import java.util.HashSet;
import java.util.Set;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

public class CreativeFlightMovesTest {

    @Test
    public void creativeFlightMovesCoverAllTwentySixNeighborOffsets() {
        int count = 0;
        Set<String> offsets = new HashSet<>();
        for (Moves move : Moves.values()) {
            if (move.isCreativeFlightMovement()) {
                count++;
                int manhattanOffset = Math.abs(move.xOffset) + Math.abs(move.yOffset) + Math.abs(move.zOffset);
                assertTrue(Math.abs(move.xOffset) <= 1);
                assertTrue(Math.abs(move.yOffset) <= 1);
                assertTrue(Math.abs(move.zOffset) <= 1);
                assertTrue(manhattanOffset >= 1 && manhattanOffset <= 3);
                assertTrue(offsets.add(move.xOffset + "," + move.yOffset + "," + move.zOffset));
            }
        }
        assertEquals(26, count);
        assertEquals(26, offsets.size());
    }


    @Test
    public void diagonalFlightAcceptsEveryIntermediateBlockPosition() {
        BetterBlockPos src = new BetterBlockPos(0, 64, 0);
        BetterBlockPos dest = new BetterBlockPos(1, 65, 1);
        Set<BetterBlockPos> valid = MovementFly.validPositions(src, dest);

        assertEquals(8, valid.size());
        for (int x = 0; x <= 1; x++) {
            for (int y = 64; y <= 65; y++) {
                for (int z = 0; z <= 1; z++) {
                    assertTrue(valid.contains(new BetterBlockPos(x, y, z)));
                }
            }
        }
    }

    @Test
    public void movementAvailabilityStaysWithinTheActiveMode() {
        assertFalse(Moves.TRAVERSE_NORTH.isAvailable(true));
        assertTrue(Moves.TRAVERSE_NORTH.isAvailable(false));
        assertTrue(Moves.FLY_NORTH.isAvailable(true));
        assertFalse(Moves.FLY_NORTH.isAvailable(false));
    }

    @Test
    public void ordinaryMovementsAreNotMarkedAsCreativeFlight() {
        assertFalse(Moves.TRAVERSE_NORTH.isCreativeFlightMovement());
        assertFalse(Moves.PILLAR.isCreativeFlightMovement());
        assertTrue(Moves.FLY_UP.isCreativeFlightMovement());
        assertTrue(Moves.FLY_DOWN.isCreativeFlightMovement());
    }
}
