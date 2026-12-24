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

package baritone.pathing.goals;

import baritone.api.pathing.goals.GoalNear;
import net.minecraft.core.BlockPos;
import org.junit.Test;

import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

public class GoalNearTest {

    @Test
    public void farPositionsAreNotInGoal() {
        GoalNear goal = new GoalNear(new BlockPos(0, 64, 0), 3);
        // the squared distance to a node this far away does not fit in an int
        assertFalse("65536 * 65536 is 0 as an int", goal.isInGoal(65536, 64, 0));
        assertFalse("65536 * 65536 is 0 as an int", goal.isInGoal(0, 64, -65536));
        assertFalse("46341 * 46341 is negative as an int", goal.isInGoal(46341, 64, 0));
        assertFalse("two wrapped squares can cancel", goal.isInGoal(46341, 64, 46340));
    }

    @Test
    public void rangeIsInclusive() {
        GoalNear goal = new GoalNear(new BlockPos(10, 64, -10), 3);
        assertTrue(goal.isInGoal(10, 64, -10));
        assertTrue(goal.isInGoal(13, 64, -10)); // 3^2
        assertTrue(goal.isInGoal(12, 66, -9)); // 2^2 + 2^2 + 1^2
        assertFalse(goal.isInGoal(13, 64, -9)); // 3^2 + 1^2
        assertFalse(goal.isInGoal(12, 66, -8)); // 2^2 + 2^2 + 2^2
    }
}
