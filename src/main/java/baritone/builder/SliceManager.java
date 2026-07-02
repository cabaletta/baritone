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
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;

/**
 * V0 slicing: a slice is a maximal 4-connected chunk of same-level schematic blocks, found by plain flood fill -
 * everything is assumed placeable against everything, so the against-face refinement (PLAN §7) collapses to plain
 * connectivity. Dependencies are direct touch, bottom to top: a slice's gates are the distinct slices directly beneath
 * its blocks, and it may unlock only when every gate is complete. The bottommost slice starts unlocked.
 * <p>
 * On top of the gates sits the <b>peel order</b> (Rule G-4, PLAN §7.3): each slice carries a peel number - its onion
 * depth at its own level, computed by a flat 2D flood from the exterior inward (0 touches the outside; deeper is
 * higher). When a completed slice's dependents span more than one peel, it opens a {@link Barrier}: only the deepest
 * peel unlocks, and the next peel out is held until the deep drain is exhausted. "Exhausted" is counted, not searched
 * (§7.3.e's satisfiability-gated drain): every slice, when it unlocks, is charged to the open barriers it is under -
 * its gates' barriers plus their inherited charges, so a courtyard fountain's whole tower counts against the courtyard
 * baseline's barrier - and every completion decrements them; a barrier at zero releases its next peel. A dependent
 * still gated elsewhere (§7.3.d's arm, waiting on the wall) never unlocks during the drain, so it is never counted and
 * never deadlocks the advance: it simply builds after the shallower peel satisfies its other gate. When one completion
 * zeroes several nested barriers at once, the innermost (most recently opened) advances first - its released slices
 * re-charge the outer barriers, which correctly stay held until the inner ladder fully drains.
 * <p>
 * Still deferred (rejected or simplified, not wrong): a slice with an air gap beneath it (the y-2 gate), more than one
 * bottommost slice, per-baseline peel bands (we stamp one peel per slice at its own level, which matches while gates
 * are direct-touch), and G-7's walkability-modelled flood (ours is pure occupancy).
 */
public class SliceManager {

    private static final class Slice {
        final List<BetterBlockPos> blocks = new ArrayList<>();
        final List<Slice> gates = new ArrayList<>();
        final Set<Slice> dependents = new LinkedHashSet<>();
        int gatesRemaining;
        int blocksRemaining;
        int peel; // onion depth at this slice's own level: 0 touches the exterior, deeper is higher
        boolean unlocked;
        Barrier barrier; // opened when this slice completes with dependents spanning >1 peel
        List<Barrier> charges = Collections.emptyList(); // open barriers this slice counts toward, recorded at unlock
    }

    /** Holds a completed slice's shallower-peel dependents until the deeper drain's charge count hits zero. */
    private static final class Barrier {
        final Slice owner;
        final int seq; // creation order: barriers opened later are never outside earlier ones, so advance highest-first
        final Deque<Integer> unreleasedPeels; // distinct dependent peels, deepest first; head of ladder = next release
        int releasedFloor; // peels >= this are released
        int outstanding; // unlocked-but-incomplete slices charged to this barrier

        Barrier(Slice owner, int seq, TreeSet<Integer> peels) {
            this.owner = owner;
            this.seq = seq;
            this.unreleasedPeels = new ArrayDeque<>(peels.descendingSet());
            this.releasedFloor = this.unreleasedPeels.pop(); // the deepest peel releases immediately
        }

        boolean admits(int peel) {
            return peel >= releasedFloor;
        }
    }

    private final Map<Long, Slice> sliceByBlock = new HashMap<>();
    private final List<BetterBlockPos> initiallyUnlocked = new ArrayList<>();
    private final List<Barrier> openBarriers = new ArrayList<>();
    private int barrierSeq;

    public SliceManager(Set<BetterBlockPos> schematic) {
        List<Slice> slices = new ArrayList<>();
        Map<Integer, List<Slice>> slicesByLevel = new LinkedHashMap<>();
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
            slicesByLevel.computeIfAbsent(seed.y, k -> new ArrayList<>()).add(slice);
        }
        for (Slice slice : slices) {
            Set<Slice> gates = new LinkedHashSet<>();
            for (BetterBlockPos block : slice.blocks) {
                Slice below = sliceByBlock.get(block.down().toLong());
                if (below != null) {
                    gates.add(below);
                }
            }
            slice.gates.addAll(gates);
            slice.gatesRemaining = gates.size();
            for (Slice gate : gates) {
                gate.dependents.add(slice);
            }
        }
        for (List<Slice> level : slicesByLevel.values()) {
            stampPeels(level);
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

    /**
     * The per-level onion: flood from outside the level's padded bounding box through unoccupied cells; slices the
     * flood touches get the current peel and are erased; repeat one peel deeper until the level is consumed.
     */
    private static void stampPeels(List<Slice> level) {
        Map<Long, Slice> occupied = new HashMap<>();
        int minX = Integer.MAX_VALUE, maxX = Integer.MIN_VALUE, minZ = Integer.MAX_VALUE, maxZ = Integer.MIN_VALUE;
        for (Slice slice : level) {
            for (BetterBlockPos block : slice.blocks) {
                occupied.put(xz(block.x, block.z), slice);
                minX = Math.min(minX, block.x);
                maxX = Math.max(maxX, block.x);
                minZ = Math.min(minZ, block.z);
                maxZ = Math.max(maxZ, block.z);
            }
        }
        Set<Slice> remaining = new LinkedHashSet<>(level);
        for (int depth = 0; !remaining.isEmpty(); depth++) {
            Set<Slice> touched = new LinkedHashSet<>();
            Set<Long> flooded = new HashSet<>();
            Deque<long[]> frontier = new ArrayDeque<>();
            for (int x = minX - 1; x <= maxX + 1; x++) {
                frontier.push(new long[]{x, minZ - 1});
                frontier.push(new long[]{x, maxZ + 1});
            }
            for (int z = minZ - 1; z <= maxZ + 1; z++) {
                frontier.push(new long[]{minX - 1, z});
                frontier.push(new long[]{maxX + 1, z});
            }
            while (!frontier.isEmpty()) {
                long[] cell = frontier.pop();
                long x = cell[0], z = cell[1];
                if (x < minX - 1 || x > maxX + 1 || z < minZ - 1 || z > maxZ + 1 || !flooded.add(xz((int) x, (int) z))) {
                    continue;
                }
                Slice at = occupied.get(xz((int) x, (int) z));
                if (at != null) {
                    if (remaining.contains(at)) {
                        touched.add(at); // stamped at first contact, never entered: the flood erodes one peel per pass
                    }
                    continue;
                }
                frontier.push(new long[]{x + 1, z});
                frontier.push(new long[]{x - 1, z});
                frontier.push(new long[]{x, z + 1});
                frontier.push(new long[]{x, z - 1});
            }
            for (Slice slice : touched) {
                slice.peel = depth;
                for (BetterBlockPos block : slice.blocks) {
                    occupied.remove(xz(block.x, block.z)); // erased whole: next pass floods through where it stood
                }
            }
            remaining.removeAll(touched);
        }
    }

    private static long xz(int x, int z) {
        return ((long) x << 32) ^ (z & 0xffffffffL);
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
     * Record a placement. If it completes its slice, dependents unlock as their gates and peel barriers allow, the
     * completed slice's own barrier charges are released, and any barrier drained to zero advances one peel out
     * (innermost barriers first); the blocks of every newly unlocked slice are returned for the planner to admit.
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
        TreeSet<Integer> dependentPeels = new TreeSet<>();
        for (Slice dependent : slice.dependents) {
            dependent.gatesRemaining--;
            dependentPeels.add(dependent.peel);
        }
        if (dependentPeels.size() > 1) {
            slice.barrier = new Barrier(slice, barrierSeq++, dependentPeels);
            openBarriers.add(slice.barrier);
        }
        for (Slice dependent : slice.dependents) {
            tryUnlock(dependent, newlyUnlocked); // charge the deep drain BEFORE this slice's own charges release
        }
        for (Barrier charged : slice.charges) {
            charged.outstanding--;
        }
        advanceDrainedBarriers(newlyUnlocked);
        return newlyUnlocked;
    }

    /** Advance every zero-count barrier one peel out, innermost (highest seq) first, until none is drained. */
    private void advanceDrainedBarriers(List<BetterBlockPos> newlyUnlocked) {
        while (true) {
            Barrier drained = null;
            for (Barrier barrier : openBarriers) {
                if (barrier.outstanding == 0 && (drained == null || barrier.seq > drained.seq)) {
                    drained = barrier;
                }
            }
            if (drained == null) {
                return;
            }
            drained.releasedFloor = drained.unreleasedPeels.pop();
            if (drained.unreleasedPeels.isEmpty()) {
                openBarriers.remove(drained); // fully released: it admits everything and holds nothing
            }
            for (Slice dependent : drained.owner.dependents) {
                tryUnlock(dependent, newlyUnlocked);
            }
        }
    }

    private void tryUnlock(Slice slice, List<BetterBlockPos> newlyUnlocked) {
        if (slice.unlocked || slice.gatesRemaining > 0) {
            return;
        }
        for (Slice gate : slice.gates) {
            if (gate.barrier != null && openBarriers.contains(gate.barrier) && !gate.barrier.admits(slice.peel)) {
                return;
            }
        }
        slice.unlocked = true;
        // charge every open barrier this slice is under: its gates' own barriers, plus the charges they inherited -
        // this is what makes a courtyard's whole interior tower count against the courtyard baseline's barrier
        Set<Barrier> charges = new LinkedHashSet<>();
        for (Slice gate : slice.gates) {
            for (Barrier inherited : gate.charges) {
                if (openBarriers.contains(inherited)) {
                    charges.add(inherited);
                }
            }
            if (gate.barrier != null && openBarriers.contains(gate.barrier)) {
                charges.add(gate.barrier);
            }
        }
        slice.charges = new ArrayList<>(charges);
        for (Barrier charged : slice.charges) {
            charged.outstanding++;
        }
        newlyUnlocked.addAll(slice.blocks);
    }
}
