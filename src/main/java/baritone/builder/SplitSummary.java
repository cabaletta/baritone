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

import java.util.List;

/**
 * The outcome of speculatively imagining a placement: how it would fragment the player's own navmesh, plus whether it
 * incidentally severs a disjoint lower mesh. Produced by {@link Navmesh#imagineIfIPlacedAt}.
 */
public class SplitSummary {

    /**
     * The number of pieces the player's own component splits into, counting only pieces that contain work or the player
     * (empty fragments are ignored). 1 means the placement does not disconnect the player's surface.
     */
    public final int surfaceCount;

    private final BetterBlockPos reunionCell; // an (arbitrary) cell abandoned by a 2-split of the player's component, else null

    private final List<BetterBlockPos> lowerSplitReunionCells; // reunion cells from a severed disjoint lower mesh, possibly empty

    public SplitSummary(int surfaceCount, BetterBlockPos reunionCell, List<BetterBlockPos> lowerSplitReunionCells) {
        this.surfaceCount = surfaceCount;
        this.reunionCell = reunionCell;
        this.lowerSplitReunionCells = lowerSplitReunionCells;
    }

    /**
     * A cell that would be abandoned (left off the navmesh the player ends up on), to be promised for re-reaching later.
     * There is no "closest" to pick: with no 3-splitters the abandoned side is a single mesh, reached through the blade's
     * immediate neighbours - all equidistant - so any one of them serves. Only meaningful when {@link #surfaceCount} is 2.
     */
    public BetterBlockPos getReunionCell() {
        return reunionCell;
    }

    public boolean causedALowerSplit() {
        return !lowerSplitReunionCells.isEmpty();
    }

    public List<BetterBlockPos> lowerSplitReunionCells() {
        return lowerSplitReunionCells;
    }
}
