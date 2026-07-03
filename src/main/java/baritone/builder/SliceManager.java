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
 * connectivity. A slice's gates are G-1's gate box: every slice one or two levels beneath its plus-dilated footprint
 * (the four cardinals; corners excluded, because movement, stances, and the flood are all cardinal, so corner-down
 * slices don't interact at all) - the directly-touching slice below is the support gate, and the rest is the open-sky
 * protection, since a block there would intrude on a pending block's stance set. A slice may unlock only when every
 * gate is complete; the bottommost slice starts unlocked.
 * <p>
 * On top of the gates sits the <b>peel order</b> (Rule G-4, PLAN §7.3): the G-7 flood runs per baseline over its body
 * band (the two levels above it), from the exterior inward, stamping each slice it touches with a peel and erasing it
 * whole - so a slice carries one peel per baseline that sees it, and a fountain's upper course reads deep from the
 * courtyard floor's band even though its own level is all exterior. When a completed slice's dependents span more
 * than one peel of its band, it opens a {@link Barrier}: only the deepest peel releases, and the next peel out is
 * held until the deep drain is exhausted. "Exhausted" is counted, not searched: a released peel's slices are charged
 * to the barrier immediately - unlockable right now or not - and slices unlocking above the band are charged to the
 * open barriers their gates are under (gates' barriers plus inherited charges), so a courtyard fountain's whole tower
 * counts against the courtyard baseline's barrier; every completion decrements, and a barrier at zero has genuinely
 * built everything inside, so it releases its next peel. A charged slice still gated elsewhere holds the advance
 * until the other route completes it - the drain waits, and the planner meanwhile services its return schedule. The
 * one exception is a proximity/peel cycle, where a charged slice's blocking gate is itself held behind this same
 * barrier: proximity wins over peel, and we delete exactly that one peel edge - the slice is uncharged from this
 * barrier ({@link #dropPeelEdgeAcrossCycle}) so the gate releases on the normal drain, but the slice stays gated on
 * it and rides in one peel later, and every other peel order it is under is untouched. A dependent gated elsewhere in the
 * outermost peel (§7.3.d's arm, waiting on the wall) never holds anything: the final release dissolves the barrier
 * and the arm simply unlocks when the wall completes. When one completion zeroes several nested barriers at once, the
 * innermost (most recently opened) advances first - its released slices re-charge the outer barriers, which correctly
 * stay held until the inner ladder fully drains.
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
        boolean scaffold; // a transient pillar cell inserted at plan time (addScaffold), not a schematic block
        Barrier barrier; // opened when this slice completes with dependents spanning >1 peel
        List<Barrier> charges = Collections.emptyList(); // open barriers this slice counts toward, recorded at unlock
    }

    /** Holds a completed slice's shallower-peel dependents until the deeper drain's charge count hits zero. */
    private static final class Barrier {
        final Slice owner;
        final int seq; // creation order: barriers opened later are never outside earlier ones, so advance highest-first
        final Deque<Integer> unreleasedPeels; // distinct dependent peels, deepest first; head of ladder = next release
        int releasedFloor; // peels >= this are released
        int outstanding; // charged-but-incomplete slices this barrier waits on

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
     * finished (proximity - the slice sits one or two levels above the surface the player is standing on; a slice
     * released early to break a proximity/peel cycle counts here too), or the peel advanced (the deep drain genuinely
     * finished - the freed slice is back down at its baseline, below the player). {@link #scaffold} marks the slice as
     * a transient pillar cell ({@link #addScaffold}) rather than a schematic block, so the planner mints a scaffold
     * {@link Work} for it instead of registering it against the support frontier.
     */
    public static final class Unlock {
        public final List<BetterBlockPos> blocks;
        public final boolean peelAdvanced;
        public final boolean scaffold;

        Unlock(List<BetterBlockPos> blocks, boolean peelAdvanced, boolean scaffold) {
            this.blocks = blocks;
            this.peelAdvanced = peelAdvanced;
            this.scaffold = scaffold;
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
                // G-1's gate box: every slice one or two levels beneath the block's plus-dilated footprint. dy=1,
                // dx=dz=0 is the direct-touch support gate; the cardinal rest is the open-sky protection - a block
                // there would intrude on the pending block's stance set (jump headroom up the centre, side-stance
                // feet one up, side-stance heads two up), so it must come strictly later. corners are skipped:
                // movement, stances, and the G-7 flood are all cardinal, so corner-diagonal slices don't interact
                // in either order - the box IS the planner's definition of "immediate proximity", the only distance
                // it can bridge without real scaffolding, and a corner touch is out of proximity, i.e. plain floating.
                for (BetterBlockPos beneathPos : gateBoxBelow(block)) {
                    Slice beneath = sliceByBlock.get(beneathPos.toLong());
                    if (beneath != null) {
                        gates.add(beneath);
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
                    + " slices with no gate in the two levels beneath their plus-dilated footprint"
                    + " (out-of-proximity components need bridging scaffold, which v0 does not have; multiple ground features are deferred)");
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
            releasePeel(slice.barrier, false, newlyUnlocked); // charge the deep drain BEFORE this slice's own charges release
        } else {
            for (Slice dependent : slice.dependents) {
                tryUnlock(dependent, newlyUnlocked, false);
            }
        }
        for (Barrier charged : slice.charges) {
            charged.outstanding--;
        }
        advanceDrainedBarriers(newlyUnlocked);
        return newlyUnlocked;
    }

    /** The G-1 gate box positions beneath {@code block}: its plus-dilated footprint one and two levels down (corners excluded). */
    private static List<BetterBlockPos> gateBoxBelow(BetterBlockPos block) {
        List<BetterBlockPos> box = new ArrayList<>(10);
        for (int dy = 1; dy <= 2; dy++) {
            for (int dx = -1; dx <= 1; dx++) {
                for (int dz = -1; dz <= 1; dz++) {
                    if (dx != 0 && dz != 0) {
                        continue;
                    }
                    box.add(new BetterBlockPos(block.x + dx, block.y - dy, block.z + dz));
                }
            }
        }
        return box;
    }

    /**
     * Insert a transient scaffold cell as its own one-block slice, gated - exactly like a schematic slice - by every
     * incomplete slice (schematic or scaffold) in its G-1 gate box. This is what makes a pillar obey the open-sky
     * protection: a scaffold cell in the plus box above a block still to be placed becomes that block's dependent and
     * cannot be placed until it is done, so a pillar never climbs through - and seals off - a pending block's stance
     * airspace. Gating on the scaffold beneath is the S2-on-S1 edge of a two-tall pillar: the pillar builds bottom-up.
     * <p>
     * A scaffold is never orphaned, so this cannot deadlock: the planner only pillars up to a slice it then re-locks
     * behind the pillar's top cell ({@link #dependSliceOnScaffold}), so every scaffold sits on some slice's critical
     * path and is always eventually placed - it never lingers incomplete gating a cell a later slice needs.
     * <p>
     * The cell joins {@link #sliceByBlock}, so it drives {@link #blockPlaced} when placed. Returns the scaffold's own
     * {@link Unlock} when nothing gates it (mint the work now), else nothing - it unlocks later, on the placement that
     * finishes its last gate. Idempotent: a cell already inserted (a pillar cell two slices share) returns nothing.
     */
    public List<Unlock> addScaffold(BetterBlockPos cell) {
        if (sliceByBlock.containsKey(cell.toLong())) {
            return Collections.emptyList();
        }
        Slice slice = new Slice();
        slice.scaffold = true;
        slice.blocks.add(cell);
        slice.level = cell.y;
        slice.blocksRemaining = 1;
        sliceByBlock.put(cell.toLong(), slice);
        Set<Slice> gates = new LinkedHashSet<>();
        for (BetterBlockPos beneathPos : gateBoxBelow(cell)) {
            Slice beneath = sliceByBlock.get(beneathPos.toLong());
            if (beneath != null && beneath.blocksRemaining > 0) {
                gates.add(beneath);
            }
        }
        for (Slice gate : gates) {
            gate.dependents.add(slice);
            // a scaffold is a local pillar, always in the exterior peel; a peel entry per gate level keeps
            // blockPlaced's peel read (dependent.peelFromBaseline.get(gate.level)) total for this dependent.
            slice.peelFromBaseline.put(gate.level, 0);
        }
        slice.gates.addAll(gates);
        slice.gatesRemaining = gates.size();
        List<Unlock> newlyUnlocked = new ArrayList<>();
        tryUnlock(slice, newlyUnlocked, false);
        return newlyUnlocked;
    }

    /**
     * Re-lock a soft-unlocked slice behind the scaffold pillar chosen to reach it. When a slice's build dependencies
     * are all done but it has no immediately reachable stance, the planner pillars up to it
     * ({@link Planner#scaffoldOnto}) and calls this: the slice gains the top pillar cell as a new gate, so it is not
     * truly placeable - not "hard unlocked" - until that scaffold is in. This is what stops the slice being reached by
     * some other route and orphaning the pillar we committed to: the slice sits directly atop the scaffold, so the
     * scaffold is a genuine dependency of it. The slice re-emits its {@link Unlock} through {@link #blockPlaced} when
     * the scaffold completes.
     */
    public void dependSliceOnScaffold(BetterBlockPos sliceBlock, BetterBlockPos scaffoldCell) {
        Slice slice = sliceByBlock.get(sliceBlock.toLong());
        Slice scaffold = sliceByBlock.get(scaffoldCell.toLong());
        if (slice == null || scaffold == null) {
            throw new IllegalStateException("dependSliceOnScaffold on unknown slice " + sliceBlock + " or scaffold " + scaffoldCell);
        }
        slice.gates.add(scaffold);
        slice.gatesRemaining++;
        slice.unlocked = false;
        scaffold.dependents.add(slice);
        // the scaffold is within the slice's own G-1 gate box (one or two below, or beside at the same level for a
        // diagonal pillar). the same-level case is the only one with no baseline entry in the slice's peel map, so
        // seed it: scaffolds are exterior/local, peel 0 - 2D-safe (the peel/barrier interaction with scaffolds is a
        // 3D concern, deferred), and it keeps blockPlaced's peel read total when the scaffold completes.
        slice.peelFromBaseline.putIfAbsent(scaffold.level, 0);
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
                openBarriers.remove(drained); // fully released: it admits everything, holds nothing, waits on nothing
                for (Slice dependent : drained.owner.dependents) {
                    tryUnlock(dependent, newlyUnlocked, true);
                }
            } else {
                releasePeel(drained, true, newlyUnlocked);
            }
        }
    }

    /**
     * Release the peel at the barrier's current floor: charge every one of its slices immediately - unlockable right
     * now or not, so the barrier cannot advance past work that has not actually been built - then unlock whatever the
     * gates and the other barriers allow, and finally drop the single peel edge behind any proximity/peel cycle among
     * the still-locked charges.
     */
    private void releasePeel(Barrier barrier, boolean peelAdvanced, List<Unlock> newlyUnlocked) {
        for (Slice dependent : barrier.owner.dependents) {
            if (dependent.peelFromBaseline.get(barrier.owner.level) == barrier.releasedFloor) {
                charge(dependent, barrier);
            }
        }
        for (Slice dependent : barrier.owner.dependents) {
            tryUnlock(dependent, newlyUnlocked, peelAdvanced);
        }
        for (Slice dependent : barrier.owner.dependents) {
            if (dependent.peelFromBaseline.get(barrier.owner.level) == barrier.releasedFloor && !dependent.unlocked) {
                dropPeelEdgeAcrossCycle(barrier, dependent);
            }
        }
    }

    /**
     * A charged slice of the drain that cannot unlock is waiting on an incomplete gate. If that gate is held behind
     * THIS barrier's unreleased peels, the two orders conflict: the gate must precede the slice (proximity - physics,
     * inviolable), while the peel would place the slice first (it drains deeper). We delete exactly that one peel edge
     * and nothing more: the slice is uncharged from this barrier, so the barrier no longer waits on it and advances to
     * release the gate on the normal drain. The slice is NOT ungated - it stays gated on that gate by physics, so it is
     * still built strictly after it, one peel late, from the gate's immediate vicinity. Every OTHER peel order the
     * slice is under is untouched: it keeps its other charges, and when it finally unlocks (on the gate's completion)
     * {@link #tryUnlock} re-charges it to whatever barriers the gate is under, so an outer wall enclosing both this
     * slice and its gate is still built strictly after both. This is why the gate itself is never released early:
     * releasing the gate ahead of its own peel would be a blanket exemption of a wall or ring fused across a whole
     * peel, sealing off the interior siblings the peel order exists to protect. A gate that is incomplete but NOT held
     * here is simply waited for - another route builds it, the return schedule keeps the planner busy meanwhile - and
     * the slice stays charged: inner barriers drain first, so there is no cross-barrier deadlock to break.
     */
    private void dropPeelEdgeAcrossCycle(Barrier barrier, Slice stuck) {
        for (Slice gate : stuck.gates) {
            if (gate.blocksRemaining == 0 || gate.unlocked) {
                continue; // complete or already in progress: not what stalls the drain
            }
            Integer peel = gate.peelFromBaseline.get(barrier.owner.level);
            if (peel == null || peel >= barrier.releasedFloor || !barrier.owner.dependents.contains(gate)) {
                continue; // already in the drain, or held elsewhere entirely: wait for it, staying charged
            }
            uncharge(stuck, barrier); // proximity/peel cycle: delete the "stuck before gate" edge, keeping all others
            return;
        }
    }

    /** Charge {@code slice} to {@code barrier} exactly once: its completion decrement must match one increment. */
    private static void charge(Slice slice, Barrier barrier) {
        if (slice.charges.contains(barrier)) {
            return;
        }
        if (slice.charges.isEmpty()) {
            slice.charges = new ArrayList<>();
        }
        slice.charges.add(barrier);
        barrier.outstanding++;
    }

    /** Undo a {@link #charge}: the slice drops out of the barrier's drain count (its one peel edge across a cycle deleted). */
    private static void uncharge(Slice slice, Barrier barrier) {
        if (slice.charges.remove(barrier)) {
            barrier.outstanding--;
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
        // this is what makes a courtyard's whole interior tower count against the courtyard baseline's barrier.
        // charge() dedupes, so a slice already charged at its peel's release is not double-counted here.
        for (Slice gate : slice.gates) {
            for (Barrier inherited : gate.charges) {
                if (openBarriers.contains(inherited)) {
                    charge(slice, inherited);
                }
            }
            if (gate.barrier != null && openBarriers.contains(gate.barrier)) {
                charge(slice, gate.barrier);
            }
        }
        newlyUnlocked.add(new Unlock(Collections.unmodifiableList(slice.blocks), peelAdvanced, slice.scaffold));
    }
}
