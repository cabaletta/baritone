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

import java.util.ArrayList;
import java.util.List;

/**
 * A pending placement: a block that is unlocked and eligible to be placed. Until one of its potential stances is on the
 * navmesh, it floats unimprinted; the moment a stance becomes standable it collapses onto that single {@link #playerStance}.
 */
public class Work {

    public final BetterBlockPos blockPos;

    // A transient movement-scaffold pillar cell rather than a schematic block: placed with PLACE_SCAFFOLD_AT, never
    // counted in the schematic, and only ever jump-placed. Otherwise scheduled exactly like a real work - it rides the
    // nearest-work greedy and the reunion machinery, so the pillar is reached when the player can reach it (or serviced
    // on a return), never assumed placeable "right now" (Planner.scaffoldOnto).
    public final boolean scaffold;

    public int penalty;

    public BetterBlockPos subscribedBlade; // null unless parked as a splitter with a deadness subscription; the cell carrying the mark, maintained by Navmesh.subscribeDeadness/unsubscribeDeadness

    public BetterBlockPos playerStance; // null until a potential stance becomes standable and this work imprints on it

    public Work(BetterBlockPos blockPos) {
        this(blockPos, false);
    }

    public Work(BetterBlockPos blockPos, boolean scaffold) {
        this.blockPos = blockPos;
        this.scaffold = scaffold;
    }

    /**
     * The player feet positions this block can be placed from. A scaffold has exactly one: the jump-place at its own
     * cell (stand on the cell below, jump, place at your feet, land on top). A schematic block has up to five: that
     * jump-place (stance == blockPos - the only option for the first block of a slice, before any same-level neighbor
     * exists), or one of four side-places from a cardinal perch one level up (stance == blockPos.up().offset(dir)),
     * whose floor is a same-level neighbor. Either way the player ends standing on blockPos.up().
     */
    public List<BetterBlockPos> potentialStances() {
        List<BetterBlockPos> stances = new ArrayList<>(scaffold ? 1 : 5);
        stances.add(blockPos); // jump-place
        if (scaffold) {
            return stances;
        }
        BetterBlockPos above = blockPos.up();
        for (Face face : Face.HORIZONTALS) {
            stances.add(above.offset(face.toMC())); // side-place
        }
        return stances;
    }
}
