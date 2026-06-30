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
import baritone.builder.utils.com.github.btrekkie.connectivity.Augmentation;
import baritone.builder.utils.com.github.btrekkie.connectivity.ConnGraph;

import java.util.BitSet;
import java.util.function.Function;

public class NavigableSurface {

    private final CuboidBounds bounds;

    private final BitSet blocks;

    private final ConnGraph connGraph;

    private final Function<BetterBlockPos, Object> genVertexAugmentation;

    public NavigableSurface(int x, int y, int z, Augmentation augmentation, Function<BetterBlockPos, Object> genVertexAugmentation) {
        this.bounds = new CuboidBounds(x, y, z);
        this.blocks = new BitSet(bounds.volume());
        this.genVertexAugmentation = genVertexAugmentation;
        this.connGraph = new ConnGraph(augmentation);

        if (!genVertexAugmentation.apply(new BetterBlockPos(0, 0, 0)).equals(genVertexAugmentation.apply(new BetterBlockPos(0, 0, 0)))) {
            throw new IllegalStateException("RedBlackNode optimization requires correct impl of .equals on the attachment, to avoid percolating up spurious augmentation non-updates");
        }
    }

    // as blocks are added and removed, maintain where the player can stand and which of those stances connect to each other
    protected void setBlock(BetterBlockPos where, boolean solid) {
        if (hasBlock(where) == solid) {
            return; // already the case
        }
        blocks.set(bounds.toIndex(where.x, where.y, where.z), solid);
        // changing `where` can flip standability at the columns one above, level with, and one below it
        for (int dy = -1; dy <= 1; dy++) {
            BetterBlockPos stance = where.up(dy);
            if (canStand(stance)) {
                connGraph.setVertexAugmentation(stance.toLong(), genVertexAugmentation.apply(stance));
            } else {
                connGraph.removeVertexAugmentation(stance.toLong());
            }
        }
        // and it can change the moves leaving any column from two below (an ascent into `where`-1 clears its head through `where`) up to one above
        for (int dy = -2; dy <= 1; dy++) {
            recomputeMoves(where.up(dy));
        }
    }

    private boolean canStand(BetterBlockPos where) {
        return hasBlock(where.down()) && !hasBlock(where) && !hasBlock(where.up());
    }

    private void recomputeMoves(BetterBlockPos feet) {
        boolean standable = canStand(feet);
        // even when every move fails we still have to remove the stale edges, so don't bail early
        for (int[] move : MOVES) {
            BetterBlockPos dest = new BetterBlockPos(feet.x + move[0], feet.y + move[1], feet.z + move[2]);
            boolean ok = standable && canStand(dest);
            if (move[1] == -1) {
                // descending moves the head down through one extra block, so the destination must be 3 tall
                ok &= !hasBlock(dest.up(2));
            }
            if (move[1] == 1) {
                // ascending needs the same extra clearance, above the starting stance
                ok &= !hasBlock(feet.up(2));
            }
            if (ok) {
                connGraph.addEdge(feet.toLong(), dest.toLong());
            } else {
                connGraph.removeEdge(feet.toLong(), dest.toLong());
            }
        }
    }

    public CuboidBounds bounds() {
        return bounds;
    }

    public boolean hasBlock(BetterBlockPos where) {
        if (!bounds.inRange(where.x, where.y, where.z)) {
            return false; // outside the build region reads as air
        }
        return blocks.get(bounds.toIndex(where.x, where.y, where.z));
    }

    public boolean connected(BetterBlockPos a, BetterBlockPos b) {
        return connGraph.connected(a.toLong(), b.toLong());
    }

    public Object getComponentAugmentation(BetterBlockPos pos) { // maybe should be protected? subclass defines it anyway
        return connGraph.getComponentAugmentation(pos.toLong());
    }

    private static final int[][] MOVES = {
            {1, -1, 0},
            {-1, -1, 0},
            {0, -1, 1},
            {0, -1, -1},

            {1, 0, 0},
            {-1, 0, 0},
            {0, 0, 1},
            {0, 0, -1},

            {1, 1, 0},
            {-1, 1, 0},
            {0, 1, 1},
            {0, 1, -1},
    };
}
