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
import java.util.TreeSet;

/**
 * V0 slicing: a slice is a maximal 4-connected chunk of same-level schematic blocks, found by plain flood fill -
 * everything is assumed placeable against everything, so the against-face refinement (PLAN §7) collapses to plain
 * connectivity. A slice's gates are G-1's gate box: every slice one or two levels beneath its dilated (3x3) footprint
 * - the directly-touching slice below is the support gate, and the rest is the open-sky box protection, since a block
 * one or two above within lateral one of a pending block would intrude on its 3x2x3 clear box. A slice may unlock
 * only when every gate is complete; the bottommost slice starts unlocked.
 * <p>
 * On top of the gates sits the <b>peel order</b> (Rule G-4, PLAN §7.3): the G-7 flood runs per baseline over its body
 * band (the two levels above it), from the exterior inward, stamping each slice it touches with a peel and erasing it
 * whole - so a slice carries one peel per baseline that sees it, and a fountain's upper course reads deep from the
 * courtyard floor's band even though its own level is all exterior. When a completed slice's dependents span more
 * than one peel of its band, it opens a {@link Barrier}: only the deepest peel unlocks, and the next peel out is held
 * until the deep drain is exhausted. "Exhausted" is counted, not searched (§7.3.e's satisfiability-gated drain):
 * every slice, when it unlocks, is charged to the open barriers it is under - its gates' barriers plus their
 * inherited charges, so a courtyard fountain's whole tower counts against the courtyard baseline's barrier - and
 * every completion decrements them; a barrier at zero releases its next peel. A dependent still gated elsewhere
 * (§7.3.d's arm, waiting on the wall) never unlocks during the drain, so it is never counted and never deadlocks the
 * advance: it simply builds after the shallower peel satisfies its other gate. When one completion zeroes several
 * nested barriers at once, the innermost (most recently opened) advances first - its released slices re-charge the
 * outer barriers, which correctly stay held until the inner ladder fully drains.
 * <p>
 * Still deferred (rejected or simplified, not wrong): more than one bottommost slice; a slice whose gates are all
 * air-gapped or diagonal still has nothing to place against, which now fails at plan time (unplaceable work) rather
 * than at construction; and G-7's walkability-modelled flood (ours is pure occupancy).
 */
public class SliceManager {

    private static final class Slice {
        final List<BetterBlockPos> blocks = new ArrayList<>();
        final List<Slice> gates = new ArrayList<>();
        final Set<Slice> dependents = new LinkedHashSet<>();
        // baseline level -> this slice's onion depth as that baseline's band flood sees it (0 touches the exterior,
        // deeper is higher). one peel per baseline that sees the slice - the one just below it and the one two below -
        // never a single global integer: a fountain's upper course reads exterior at its OWN level but deep from the
        // courtyard floor's band, and the floor's band is the one its barrier ranks by.
        final Map<Integer, Integer> peelFromBaseline = new HashMap<>();
        int level;
        int gatesRemaining;
        int blocksRemaining;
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

        boolean admits(Slice dependent) {
            return dependent.peelFromBaseline.get(owner.level) >= releasedFloor;
        }
    }

    /**
     * One newly unlocked slice, tagged with which of §7.3.e's two unlock cases freed it: its last gating slice just
     * finished (proximity - the slice sits one or two levels above the surface the player is standing on), or the
     * peel advanced (the deep drain finished - the freed slice is back down at its baseline, below the player).
     */
    public static final class Unlock {
        public final List<BetterBlockPos> blocks;
        public final boolean peelAdvanced;

        Unlock(List<BetterBlockPos> blocks, boolean peelAdvanced) {
            this.blocks = blocks;
            this.peelAdvanced = peelAdvanced;
        }
    }

    private final Map<Long, Slice> sliceByBlock = new HashMap<>();
    private final List<BetterBlockPos> initiallyUnlocked = new ArrayList<>();
    private final List<Barrier> openBarriers = new ArrayList<>();
    private int barrierSeq;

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
            slice.level = slice.blocks.get(0).y;
            Set<Slice> gates = new LinkedHashSet<>();
            for (BetterBlockPos block : slice.blocks) {
                // G-1's gate box: every slice one or two levels beneath the block's dilated (3x3) footprint.
                // dy=1, dx=dz=0 is the direct-touch support gate; the rest is the open-sky box protection - a block
                // one or two above, within lateral one, of a pending block would intrude on its 3x2x3 clear box, so
                // it must come strictly later (PLAN line 126, §229's box argument).
                for (int dy = 1; dy <= 2; dy++) {
                    for (int dx = -1; dx <= 1; dx++) {
                        for (int dz = -1; dz <= 1; dz++) {
                            Slice beneath = sliceByBlock.get(new BetterBlockPos(block.x + dx, block.y - dy, block.z + dz).toLong());
                            if (beneath != null) {
                                gates.add(beneath);
                            }
                        }
                    }
                }
            }
            slice.gates.addAll(gates);
            slice.gatesRemaining = gates.size();
            for (Slice gate : gates) {
                gate.dependents.add(slice);
            }
        }
        Set<Integer> baselines = new TreeSet<>();
        for (Slice slice : slices) {
            baselines.add(slice.level - 1);
            baselines.add(slice.level - 2);
        }
        for (int baseline : baselines) {
            List<Slice> band = new ArrayList<>();
            for (Slice slice : slices) {
                if (slice.level == baseline + 1 || slice.level == baseline + 2) {
                    band.add(slice);
                }
            }
            stampBandPeels(baseline, band);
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
     * The G-7 flood for one baseline: a flat 2D pass over the baseline's body band (the two levels above it), from
     * the exterior of the padded bounding box inward. A column is walkable iff no remaining band slice has a block in
     * it (a body cell at either level blocks the walk); each slice is stamped with the current peel at first contact
     * and erased whole; the flood repeats one peel deeper until the band is consumed.
     */
    private static void stampBandPeels(int baseline, List<Slice> band) {
        Map<Long, List<Slice>> columns = new HashMap<>();
        int minX = Integer.MAX_VALUE, maxX = Integer.MIN_VALUE, minZ = Integer.MAX_VALUE, maxZ = Integer.MIN_VALUE;
        for (Slice slice : band) {
            for (BetterBlockPos block : slice.blocks) {
                columns.computeIfAbsent(xz(block.x, block.z), k -> new ArrayList<>()).add(slice);
                minX = Math.min(minX, block.x);
                maxX = Math.max(maxX, block.x);
                minZ = Math.min(minZ, block.z);
                maxZ = Math.max(maxZ, block.z);
            }
        }
        Set<Slice> remaining = new LinkedHashSet<>(band);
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
                boolean blocked = false;
                for (Slice owner : columns.getOrDefault(xz((int) x, (int) z), Collections.emptyList())) {
                    if (remaining.contains(owner)) {
                        blocked = true;
                        touched.add(owner); // stamped at first contact, never entered: the flood erodes one peel per pass
                    }
                }
                if (blocked) {
                    continue;
                }
                frontier.push(new long[]{x + 1, z});
                frontier.push(new long[]{x - 1, z});
                frontier.push(new long[]{x, z + 1});
                frontier.push(new long[]{x, z - 1});
            }
            if (touched.isEmpty()) { // unreachable remainder (cannot arise from a real onion, but never spin)
                for (Slice slice : remaining) {
                    slice.peelFromBaseline.put(baseline, depth);
                }
                return;
            }
            for (Slice slice : touched) {
                slice.peelFromBaseline.put(baseline, depth);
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
     * (innermost barriers first). Returns one {@link Unlock} per newly unlocked slice, tagged proximity vs peel -
     * the two need opposite handling by the caller.
     */
    public List<Unlock> blockPlaced(BetterBlockPos block) {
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
        List<Unlock> newlyUnlocked = new ArrayList<>();
        TreeSet<Integer> dependentPeels = new TreeSet<>();
        for (Slice dependent : slice.dependents) {
            dependent.gatesRemaining--;
            dependentPeels.add(dependent.peelFromBaseline.get(slice.level)); // ranked by THIS baseline's band flood
        }
        if (dependentPeels.size() > 1) {
            slice.barrier = new Barrier(slice, barrierSeq++, dependentPeels);
            openBarriers.add(slice.barrier);
        }
        for (Slice dependent : slice.dependents) {
            tryUnlock(dependent, newlyUnlocked, false); // charge the deep drain BEFORE this slice's own charges release
        }
        for (Barrier charged : slice.charges) {
            charged.outstanding--;
        }
        advanceDrainedBarriers(newlyUnlocked);
        return newlyUnlocked;
    }

    /** Advance every zero-count barrier one peel out, innermost (highest seq) first, until none is drained. */
    private void advanceDrainedBarriers(List<Unlock> newlyUnlocked) {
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
                tryUnlock(dependent, newlyUnlocked, true);
            }
        }
    }

    private void tryUnlock(Slice slice, List<Unlock> newlyUnlocked, boolean peelAdvanced) {
        if (slice.unlocked || slice.gatesRemaining > 0) {
            return;
        }
        for (Slice gate : slice.gates) {
            if (gate.barrier != null && openBarriers.contains(gate.barrier) && !gate.barrier.admits(slice)) {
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
        newlyUnlocked.add(new Unlock(Collections.unmodifiableList(slice.blocks), peelAdvanced));
    }
}
