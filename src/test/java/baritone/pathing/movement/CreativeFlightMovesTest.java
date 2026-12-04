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

import org.junit.Test;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

public class CreativeFlightMovesTest {

    @Test
    public void creativeFlightMovesAreSixAxisAlignedSteps() {
        int count = 0;
        for (Moves move : Moves.values()) {
            if (move.isCreativeFlightMovement()) {
                count++;
                int manhattanOffset = Math.abs(move.xOffset) + Math.abs(move.yOffset) + Math.abs(move.zOffset);
                assertEquals(1, manhattanOffset);
            }
        }
        assertEquals(6, count);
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
