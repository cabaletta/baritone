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

package baritone.api.cache;

import baritone.api.utils.BetterBlockPos;
import org.junit.Test;

import java.util.HashSet;
import java.util.Set;

import static org.junit.Assert.assertEquals;

public class WaypointTest {

    private static final BetterBlockPos POS = new BetterBlockPos(1, 64, -2);

    @Test
    public void hashCodeIsConsistentWithEquals() {
        IWaypoint first = new Waypoint("base", IWaypoint.Tag.HOME, POS, 1234L);
        IWaypoint later = new Waypoint("base", IWaypoint.Tag.HOME, POS, 5678L);

        assertEquals(first, later);
        assertEquals(first.hashCode(), later.hashCode());
    }

    @Test
    public void setKeepsOneWaypointPerNameTagAndLocation() {
        Set<IWaypoint> waypoints = new HashSet<>();
        waypoints.add(new Waypoint("base", IWaypoint.Tag.HOME, POS, 1234L));
        waypoints.add(new Waypoint("base", IWaypoint.Tag.HOME, POS, 5678L));

        assertEquals(1, waypoints.size());
    }
}
