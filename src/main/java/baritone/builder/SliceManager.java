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

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Deque;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * V0 slicing: a slice is a maximal 4-connected chunk of same-level schematic blocks, found by plain flood fill -
 * everything is assumed placeable against everything, so the against-face refinement (PLAN §7) collapses to plain
 * connectivity. Dependencies are direct touch, bottom to top: a slice's gates are the distinct slices directly beneath
 * its blocks, and it unlocks only when every gate is complete. The bottommost slice starts unlocked.
 * <p>
 * Two schematic shapes are rejected for now (deferred, not wrong): a slice with an air gap beneath it (the real gate
 * spans two levels, G-1's y-1/y-2 dependency), and more than one bottommost slice. Together: exactly one slice may
 * lack a slice directly beneath it. Peel order (G-4) comes next.
 */
public class SliceManager {

    private static final class Slice {
        final List<BetterBlockPos> blocks = new ArrayList<>();
        final Set<Slice> dependents = new LinkedHashSet<>();
        int gatesRemaining;
        int blocksRemaining;
        boolean unlocked;
    }

    private final Map<Long, Slice> sliceByBlock = new HashMap<>();
    private final List<BetterBlockPos> initiallyUnlocked = new ArrayList<>();

    public SliceManager(Set<BetterBlockPos> schematic) {
        List<Slice> slices = new ArrayList<>();
        Set<BetterBlockPos> seen = new HashSet<>();
        for (BetterBlockPos seed : schematic) {
            if (!seen.add(seed)) {
                continue;
            }
            Slice slice = new Slice();
            Deque<BetterBlockPos> frontier = new ArrayDeque<>();
            frontier.push(seed);
            while (!frontier.isEmpty()) {
                BetterBlockPos block = frontier.pop();
                slice.blocks.add(block);
                sliceByBlock.put(block.toLong(), slice);
                for (Face face : Face.HORIZONTALS) {
                    BetterBlockPos neighbor = block.offset(face.toMC());
                    if (schematic.contains(neighbor) && seen.add(neighbor)) {
                        frontier.push(neighbor);
                    }
                }
            }
            slice.blocksRemaining = slice.blocks.size();
            slices.add(slice);
        }
        for (Slice slice : slices) {
            Set<Slice> gates = new LinkedHashSet<>();
            for (BetterBlockPos block : slice.blocks) {
                Slice below = sliceByBlock.get(block.down().toLong());
                if (below != null) {
                    gates.add(below);
                }
            }
            slice.gatesRemaining = gates.size();
            for (Slice gate : gates) {
                gate.dependents.add(slice);
            }
        }
        List<Slice> bottoms = new ArrayList<>();
        for (Slice slice : slices) {
            if (slice.gatesRemaining == 0) {
                bottoms.add(slice);
            }
        }
        if (!slices.isEmpty() && bottoms.size() != 1) {
            throw new IllegalArgumentException("expected exactly one bottommost slice; found " + bottoms.size()
                    + " slices with no slice directly beneath them (air-gapped support and multiple ground features are deferred)");
        }
        for (Slice bottom : bottoms) {
            bottom.unlocked = true;
            initiallyUnlocked.addAll(bottom.blocks);
        }
    }

    /** The blocks of the bottommost slice, buildable from the start. */
    public List<BetterBlockPos> initiallyUnlockedBlocks() {
        return Collections.unmodifiableList(initiallyUnlocked);
    }

    public boolean isUnlocked(BetterBlockPos block) {
        Slice slice = sliceByBlock.get(block.toLong());
        return slice != null && slice.unlocked;
    }

    /**
     * Record a placement. If it completes its slice, every dependent slice whose gates are now all complete unlocks,
     * and their blocks are returned for the planner to admit as work.
     */
    public List<BetterBlockPos> blockPlaced(BetterBlockPos block) {
        Slice slice = sliceByBlock.get(block.toLong());
        if (slice == null) {
            throw new IllegalStateException("placed " + block + " which is in no slice");
        }
        if (!slice.unlocked) {
            throw new IllegalStateException("placed " + block + " while its slice is still locked");
        }
        if (--slice.blocksRemaining > 0) {
            return Collections.emptyList();
        }
        List<BetterBlockPos> newlyUnlocked = new ArrayList<>();
        for (Slice dependent : slice.dependents) {
            if (--dependent.gatesRemaining == 0) {
                dependent.unlocked = true;
                newlyUnlocked.addAll(dependent.blocks);
            }
        }
        return newlyUnlocked;
    }
}
