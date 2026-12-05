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

package baritone.pathing.path;

import org.junit.Test;

import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

public class PathExecutorTest {

    private static final double LENIENCY = 2.0D;

    @Test
    public void traversalWithinPathToleranceIsNotOffPath() {
        assertFalse(PathExecutor.isPossiblyOffPath(1.5D, LENIENCY, false, 0.0D, true));
    }

    @Test
    public void traversalBeyondPathToleranceIsOffPath() {
        assertTrue(PathExecutor.isPossiblyOffPath(2.1D, LENIENCY, false, 0.0D, true));
    }

    @Test
    public void distanceExactlyAtToleranceIsNotOffPath() {
        assertFalse(PathExecutor.isPossiblyOffPath(LENIENCY, LENIENCY, false, 0.0D, true));
    }

    @Test
    public void fallUsesHorizontalDistanceToDestination() {
        // A fall remains on-path when horizontally aligned with its destination,
        // even if its 3D distance from the path is greater than the tolerance.
        assertFalse(PathExecutor.isPossiblyOffPath(3.0D, LENIENCY, true, 1.0D, true));
    }

    @Test
    public void fallWithLargeHorizontalDeviationIsOffPath() {
        assertTrue(PathExecutor.isPossiblyOffPath(3.0D, LENIENCY, true, 2.0D, true));
    }

    @Test
    public void stalePathPositionIsOffPathWhenOutsideTolerance() {
        assertTrue(PathExecutor.isPossiblyOffPath(3.0D, LENIENCY, false, 0.0D, false));
    }
}
