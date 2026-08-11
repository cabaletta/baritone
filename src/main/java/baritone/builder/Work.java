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

    // The handle of a committed pillar bundle rather than a schematic block: blockPos is the BASE cell of the column,
    // and selecting this work executes the whole bundle - every pillar cell, the one block it serves, and the
    // vanishing - as a single act (Planner.placePillarBundle). It rides the nearest-work greedy and the reunion
    // machinery like any other work, so the bundle runs when the player can reach the base (or is returned to it),
    // never assumed runnable "right now".
    public final boolean pillarBase;

    // The one block committing this work adds to the world: a schematic work's own cell, or the block a bundle
    // serves. A burst's net world delta is exactly its served block - the transient column is air on both sides of
    // the act, and nothing chooses mid-burst - so for every judgment about the surface the next choice faces
    // (the splitter gauntlet, the deadness blade), committing the handle IS placing this block. Pinned at mint: a
    // handle whose bundle would now serve a different block is retracted and minted afresh
    // (Planner.refreshPillarHandles), so the pin never goes stale.
    public final BetterBlockPos netBlock;

    public int penalty;

    public BetterBlockPos subscribedBlade; // null unless parked as a splitter with a deadness subscription; the cell carrying the mark, maintained by Navmesh.subscribeDeadness/unsubscribeDeadness

    public BetterBlockPos playerStance; // null until a potential stance becomes standable and this work imprints on it

    public Work(BetterBlockPos blockPos) {
        this.blockPos = blockPos;
        this.pillarBase = false;
        this.netBlock = blockPos;
    }

    /**
     * A pillar-bundle handle: {@code blockPos} is the column's base cell, {@code serves} the one schematic block the
     * burst nets.
     */
    public Work(BetterBlockPos blockPos, BetterBlockPos serves) {
        this.blockPos = blockPos;
        this.pillarBase = true;
        this.netBlock = serves;
    }

    /**
     * The player feet positions this block can be placed from. A pillar-bundle handle has exactly one: the jump-place
     * at the base cell itself (stand on the cell below, jump, place at your feet, land on top - the bundle's opening
     * move). A schematic block has up to five: that jump-place (stance == blockPos - the only option for the first
     * block of a slice, before any same-level neighbor exists), or one of four side-places from a cardinal perch one
     * level up (stance == blockPos.up().offset(dir)), whose floor is a same-level neighbor. Either way the player ends
     * standing on blockPos.up().
     */
    public List<BetterBlockPos> potentialStances() {
        List<BetterBlockPos> stances = new ArrayList<>(pillarBase ? 1 : 5);
        stances.add(blockPos); // jump-place
        if (pillarBase) {
            return stances;
        }
        BetterBlockPos above = blockPos.up();
        for (Face face : Face.HORIZONTALS) {
            stances.add(above.offset(face.toMC())); // side-place
        }
        return stances;
    }
}
