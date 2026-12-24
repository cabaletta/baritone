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

package baritone.utils.pathing;

import net.minecraft.SharedConstants;
import net.minecraft.server.Bootstrap;
import net.minecraft.world.level.border.WorldBorder;
import org.junit.BeforeClass;
import org.junit.Test;

import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

public class BetterWorldBorderTest {

    @BeforeClass
    public static void bootstrap() {
        SharedConstants.tryDetectVersion();
        Bootstrap.bootStrap();
    }

    private static BetterWorldBorder border(double centerX, double centerZ, double size) {
        WorldBorder border = new WorldBorder();
        border.setCenter(centerX, centerZ);
        border.setSize(size);
        return new BetterWorldBorder(border);
    }

    @Test
    public void fractionalEdgesContainOnlyBlocksThatAreEntirelyInside() {
        // size 999 around the origin: the edges are at -499.5 and 499.5
        BetterWorldBorder border = border(0, 0, 999);
        // block -500 spans [-500, -499], so it sticks out past -499.5
        assertFalse("block -500 is not entirely inside the border", border.entirelyContains(-500, 0));
        assertTrue("block -499 is entirely inside the border", border.entirelyContains(-499, 0));
        // block 499 spans [499, 500], so it sticks out past 499.5
        assertFalse("block 499 is not entirely inside the border", border.entirelyContains(499, 0));
        assertTrue("block 498 is entirely inside the border", border.entirelyContains(498, 0));
        // and the same on z
        assertFalse(border.entirelyContains(0, -500));
        assertFalse(border.entirelyContains(0, 499));
        assertTrue(border.entirelyContains(0, -499));
        assertTrue(border.entirelyContains(0, 498));
    }

    @Test
    public void integerEdgesAreUnchanged() {
        BetterWorldBorder border = border(0, 0, 1000);
        assertFalse(border.entirelyContains(-501, 0));
        assertTrue(border.entirelyContains(-500, 0));
        assertTrue(border.entirelyContains(499, 0));
        assertFalse(border.entirelyContains(500, 0));
    }

    @Test
    public void fractionalCenterIsRespected() {
        // center 0.5, size 10: the edges are at -4.5 and 5.5
        BetterWorldBorder border = border(0.5, 0.5, 10);
        assertFalse(border.entirelyContains(-5, 0));
        assertTrue(border.entirelyContains(-4, 0));
        assertFalse(border.entirelyContains(5, 0));
        assertTrue(border.entirelyContains(4, 0));
    }
}
