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

import java.util.*;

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
 * courtyard floor's band even though its own level is all exterior. This is the physical premise of §8.5: standing on
 * a block at level Y the player's body fills Y+1 and Y+2, so a wall in that band must not close over the interior it
 * encloses before the interior is built - a return would be sealed in. A block at Y is therefore ranked twice over:
 * by the band of Y-1 for <i>reaching</i> it (placing it means standing beside it, body in {Y, Y+1}) and by the band
 * of Y itself for <i>leaving</i> it (having placed it means standing atop it, body in {Y+1, Y+2}) - in its own band
 * the slice does not obstruct the flood, it is ranked at the depth the flood walks its open columns, so a floating
 * ring one or two levels above a tower's tip still waits for the tip it would seal over. That makes the peel a strict
 * ordering: within a band, every deeper peel is built before every shallower one.
 * <p>
 * That ordering is enforced <b>globally per band</b> ({@link Band}), not per gate chain: a band tracks how many
 * incomplete slices sit at each peel, and its {@link Band#releasedFloor} is the deepest peel still unbuilt. A slice is
 * peel-eligible only where, in every band it belongs to, nothing deeper is outstanding - so an enclosing ring waits on
 * the interior it wraps even when the two are reached by disjoint gate chains and share no completing ancestor (a
 * tower whose top fans out into a ring over another tower's tip). Ties never hold: the round-d flood already routes
 * around every tied column, so rank-tied feet-row work beside a pending escape closes nothing the escape needs. What
 * a tie could smuggle in is not corridor blockage but gate fulfillment - completing a dangerously held ring's whole
 * support row at the tie (the seal shells of lean/fortress.py) - and that is {@link #reserveFrozen}'s
 * business, caught support by support, never a band-wide hold: forty-five pillars capping a ring defer one cap, not
 * forty-five. Charging is asymmetric: a slice counts toward a
 * floor only in its reach and leave bands, where its body-work lives; in the band one further down it is merely the
 * walls' upper half - held, never counted - since no work on it puts the body in that plane. Without the asymmetry,
 * two adjacent bands can impose opposite orders on the same two slices and deadlock (each deep in the view where the
 * other is shallow, both depths vacuous). The cost of "just peel numbers" is that two disjoint
 * courtyards serialise - both interiors before either wall - which is accepted: simple peel tiers over generic edges.
 * A full-slab floor neutralises its own band automatically (it blocks every column, so everything there reads peel 0),
 * so no baseline needs an owner and the floor is never held behind what it supports.
 * <p>
 * A band only sees two levels, but an enclosing ring must wait for the <i>whole</i> interior it wraps, however tall.
 * That is the <b>inheritance</b> ({@link #inheritCharges}): when a slice unlocks it takes on its gates' band-and-peel
 * ledger entries, so a tower's base keeps its deep charge alive up the entire column and the outer ring's floor does not
 * drop until the tip is built. A cell that <i>cannot</i> unlock - gated elsewhere, or peel-locked because it encloses
 * unbuilt interior of its own - never runs the inheritance, so the drain climbs only as far as it is actually buildable
 * and stops exactly where the planner stops (§7.3.d's arm; a ring over a not-yet-built tip). And because a tower
 * continuing up (a proximity unlock, its gate just finished) races a shallower ring coming free (a peel unlock, a floor
 * just dropped), the loop unlocks proximity before peel - deep before shallow - so the tower cell inherits and re-holds
 * the ring's band before the ring can release.
 * <p>
 * Eligibility consults only the two bands a slice's own body meets - its reach band and the rank-only one below it.
 * A slice's LEAVE band ranks it for other slices' floors (the departure it owes) but never holds the slice itself:
 * no work on it puts the body below its own level, so a deep leave rank is a fact about leaving, not about being
 * reached. This asymmetry (machine-checked in lean/Strategy.lean, {@code PeelSoundB}) is what dissolves
 * the proximity/peel cycle - a slice can no longer be held in its own leave band behind the very gate it rests on -
 * with no excuse machinery, while every corridor the returns need stays protected by the body-band charges alone.
 * Complementing it is the <b>direct-support reservation</b> ({@link #reserveFrozen}): a slice holding a dangerously
 * held ring's last unstarted DIRECT gate - a schematic support one level down, the surface the ring is served from -
 * is deferred, kept locked and claiming no altitude, until the ring's last drain completes, unless the ring is seeded
 * ({@link #seeded}) and re-enters on its own. Only direct supports carry reserves: a drain lives exactly two below
 * its ring, so a reserve (one below) is never a drain, freezes cannot cycle, and the bottom always thaws
 * (lean/Progress.lean {@code bottom_thaw} - the mutual fortresses of lean/fortress.py freeze each other's snakes
 * forever if depth-two gates may carry reserves). A new unlock is tagged
 * {@code peelAdvanced} iff its gates were already complete before the placement, so a floor drop alone freed it; when
 * one placement finishes the last gate and drains a floor in the same stroke, the slice reads proximity - the gate is
 * the surface at the player's hand, not a return owed.
 * <p>
 * Peel release is an event, not a continuously re-evaluated predicate. Once a slice
 * unlocks, completing other work cannot revoke its static gates/peel menu entry
 * (lean/Progress.lean {@code menu_mono}). The mutable Java floor can nevertheless rise
 * when an unlocked continuation inherits charges, and its aggregate cannot exclude a
 * deeper charge carried by the candidate itself. {@link Slice#peelReleased} records the
 * semantic release so a temporary scaffold gate or direct-support reserve never sends
 * the slice through that lossy aggregate test again. The reserve remains independently
 * rechecked; it suspends an already peel-released slice without revoking the release.
 * <p>
 * Still deferred (rejected or simplified, not wrong): more than one bottommost slice; a slice whose gates are all
 * air-gapped or diagonal still has nothing to place against, which now fails at plan time (unplaceable work) rather
 * than at construction; and G-7's walkability-modelled flood (ours is pure occupancy).
 * <p>
 * One risk we chased and ruled out: since each detour ({@link #dependSliceOnScaffold}) sheds only the re-locked
 * slice's OWN prerequisite-holding charges, could two detours whose kept charges each held the OTHER's pillar
 * prerequisite strand each other? The minimal (two-detour) form is provably impossible. The wait-for cycle is S1 ->
 * (pillar needs) Q1 -> (floor-held by) S2 -> (pillar needs) Q2 -> (floor-held by) S1; the level algebra (a prereq
 * sits strictly below its dangler, a floor-holder at most one level above what it holds) forces both danglers to one
 * level M, both prereqs to M-1, and both holds into the single band M-1 - the only band where a level-M slice props
 * a floor over a level-(M-1) slice (one further down it is rank-only and props nothing). In that one band each slice
 * has exactly one charge, so "S1 holds Q2 but not Q1" means peel(S1) > peel(Q2) and peel(S1) <= peel(Q1), and the
 * symmetric pair for S2 chains to peel(S1) > peel(Q2) >= peel(S2) > peel(Q1) >= peel(S1): a contradiction. The
 * single-charge-per-band fact that makes the selective shed correct is exactly what forbids keeping a cross-hold
 * while dropping the self-hold. Longer multi-slice cycles are not closed by this exact argument but resist it the
 * same way, and 5M random schematics produce zero scaffold-gated strands; treated as impossible, and it would surface
 * loudly as unplaced blocks if a case were ever found.
 */
public class SliceManager {

    private static final int NO_FLOOR = Integer.MIN_VALUE; // a band with nothing outstanding holds nobody

    private static final class Slice {
        final List<BetterBlockPos> blocks = new ArrayList<>();
        final List<Slice> gates = new ArrayList<>();
        final Set<Slice> dependents = new LinkedHashSet<>();
        // baseline level -> this slice's onion depth as that baseline's band flood sees it (0 touches the exterior,
        // deeper is higher). one peel per baseline that sees the slice - the one just below it, the one two below,
        // and (when enclosed there) its own level, whose band is the slice's escape plane - never a single global
        // integer: a fountain's upper course reads exterior at its OWN level but deep from the courtyard floor's
        // band, and that band is the one that ranks it.
        final Map<Integer, Integer> peelByBand = new HashMap<>();
        final Set<Integer> bands = new HashSet<>();        // baselines that rank this slice (empty for a scaffold)
        // (baseline,peel) ledger entries this slice holds: its own band memberships (direct), plus, once it unlocks,
        // the entries it inherits up the gate chain (a tower cell keeps its base's deep charge alive, so the ring waits
        // for the whole tower). Encoded by chargeKey. Drained on complete.
        final Set<Long> charges = new HashSet<>();
        int level;
        int gatesRemaining;
        // DIRECT gates (schematic gate slices one level down, the supports the player serves this slice FROM) with
        // no block placed yet: only these can carry a reserve (reserveFrozen). A direct reserve sits strictly above
        // every drain, so reserve freezes bottom out by level and can never cycle (lean/Progress.lean bottom_thaw).
        int unstartedDirectGates;
        int blocksRemaining;
        boolean unlocked;    // currently on the physical work menu: gates complete, peel-released, and not reserved
        boolean peelReleased; // peel admitted this slice once; scaffold and reserve re-locks do not revoke that fact
        boolean complete;
        boolean scaffold; // a transient pillar cell inserted at plan time (addPillar), not a schematic block
        // The pillar columns this cell is the BASE of, bottom-up (empty for anything that is not a pillar base). A
        // column is placed and broken inside the single placement it serves, so its base is only eligible while some
        // column rooted on it can be run start to finish - that is the question chainFrozen asks over this.
        final List<List<Slice>> columns = new ArrayList<>();
        boolean seeded;   // re-enters on its own when dangerously held (decided once from the band flood): no reserve
    }

    /**
     * One baseline's peel ledger over its body band (the two levels above it). {@link #outstanding} counts, per peel,
     * how many charges against it are still unbuilt - direct reach/leave entries plus inherited ones, never rank-only
     * upper-level members; {@link #releasedFloor} is the deepest such peel. A slice at peel p is peel-eligible here
     * iff no deeper peel is outstanding: {@code p >= releasedFloor}. Ties never hold: the round-d flood already
     * routes around every tied column, so rank-tied feet-row work beside a pending escape closes nothing the escape
     * needs - and what a tie could once smuggle in (completing a dangerously held ring's whole support row, the seal
     * shells of lean/fortress.py) is {@link #reserveFrozen}'s business, caught support by support, not the floor's.
     */
    private static final class Band {
        final int baseline;
        final Map<Integer, Integer> outstanding = new HashMap<>();
        int releasedFloor = NO_FLOOR;

        Band(int baseline) {
            this.baseline = baseline;
        }

        void recomputeFloor() {
            int floor = NO_FLOOR;
            for (Map.Entry<Integer, Integer> entry : outstanding.entrySet()) {
                if (entry.getValue() > 0 && entry.getKey() > floor) {
                    floor = entry.getKey();
                }
            }
            releasedFloor = floor;
        }
    }

    /**
     * One newly unlocked slice, tagged with which of §7.3.e's two unlock cases freed it: its last gating slice just
     * finished (proximity - the slice sits one or two levels above the surface the player is standing on; a slice
     * released early to break a proximity/peel cycle counts here too), or the peel advanced (a band floor dropped, the
     * deep drain genuinely finished - the freed slice is back down at its baseline, below the player). {@link #scaffold}
     * marks the slice as a transient pillar cell ({@link #addScaffold}) rather than a schematic block, so the planner
     * mints a scaffold {@link Work} for it instead of registering it against the support frontier.
     */
    public static final class Unlock {
        public final List<BetterBlockPos> blocks;
        public final boolean peelAdvanced;
        public final boolean scaffold;
        public final boolean seeded;

        Unlock(List<BetterBlockPos> blocks, boolean peelAdvanced, boolean scaffold, boolean seeded) {
            this.blocks = blocks;
            this.peelAdvanced = peelAdvanced;
            this.scaffold = scaffold;
            this.seeded = seeded;
        }
    }

    /**
     * The consequences of one placement ({@link #blockPlaced}): the newly unlocked slices, plus the blocks whose
     * already-minted works the planner must un-imprint - any reserve gate the state-bound direct-support freeze
     * re-locked in the same stroke ({@link #reserveFrozen}), and any pillar base whose committed column stopped being
     * deliverable when that freeze bound onto its pillar-locked target ({@link #columnRunnable}'s owner check). Both
     * re-emit their {@link Unlock} at the drain's thaw.
     */
    public static final class Placement {
        public final List<Unlock> unlocks;
        public final List<BetterBlockPos> retracted;

        Placement(List<Unlock> unlocks, List<BetterBlockPos> retracted) {
            this.unlocks = unlocks;
            this.retracted = retracted;
        }
    }

    private final Map<Long, Slice> sliceByBlock = new HashMap<>();
    private final List<Slice> allSlices = new ArrayList<>();
    private final Map<Integer, Band> bands = new HashMap<>();
    private final List<BetterBlockPos> initiallyUnlocked = new ArrayList<>();
    private final Set<BetterBlockPos> schematic;
    // level -> leave rank -> how many INCOMPLETE slices at that level still owe a leave of that depth across the band
    // above them: the dangerous-hold query (dangerousBeyond), kept current as slices complete
    private final Map<Integer, TreeMap<Integer, Integer>> pendingLeavesByLevel = new HashMap<>();

    public SliceManager(Set<BetterBlockPos> schematic) {
        this.schematic = schematic;
        Set<BetterBlockPos> seen = new HashSet<>();
        for (BetterBlockPos seed : schematic) {
            if (!seen.add(seed)) {
                continue;
            }
            Slice slice = new Slice();
            slice.level = seed.y;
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
            allSlices.add(slice);
        }
        for (Slice slice : allSlices) {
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
                if (gate.level == slice.level - 1) {
                    slice.unstartedDirectGates++;
                }
                gate.dependents.add(slice);
            }
        }
        Set<Integer> baselines = new TreeSet<>();
        for (Slice slice : allSlices) {
            baselines.add(slice.level - 1);
            baselines.add(slice.level - 2);
        }
        Map<Integer, Map<Long, Integer>> firstWalkByBaseline = new HashMap<>();
        for (int baseline : baselines) {
            List<Slice> band = new ArrayList<>();
            List<Slice> atBaseline = new ArrayList<>();
            for (Slice slice : allSlices) {
                if (slice.level == baseline + 1 || slice.level == baseline + 2) {
                    band.add(slice);
                } else if (slice.level == baseline) {
                    atBaseline.add(slice);
                }
            }
            firstWalkByBaseline.put(baseline, stampBandPeels(baseline, band, atBaseline));
        }
        // build the per-band ledgers from the stamped peels. A slice CHARGES a band (counts toward its floor) only
        // where its own body-work lives: its reach band (baseline level-1) and its leave band (baseline level). Its
        // membership one band further down (baseline level-2, where it is the walls' upper half) is rank-only: the
        // slice can be HELD there as a prospective wall piece, but it asserts no depth of its own - no work on a
        // level-Y block ever puts the body in {Y-1, Y}, so that fear is level Y-1's and dies with level Y-1's work,
        // while whatever depth the slice genuinely has re-asserts itself in the bands where it charges.
        for (int baseline : baselines) {
            bands.put(baseline, new Band(baseline));
        }
        for (Slice slice : allSlices) {
            for (Map.Entry<Integer, Integer> entry : slice.peelByBand.entrySet()) {
                int baseline = entry.getKey();
                int peel = entry.getValue();
                if (baseline != slice.level) {
                    // eligibility consults only the two bands the slice's own BODY meets (its reach band and the
                    // rank-only one below). Its leave band ranks it for other slices' floors - the departure it owes -
                    // but never holds it: no work on this slice ever puts the body below its own level, so a deep
                    // leave rank is a fact about leaving, not about being reached. Consulting it was the sole source
                    // of the proximity/peel cycle (a slice held in its own leave band behind the very gate it rests
                    // on), which forced the excuse machinery this design deletes.
                    slice.bands.add(baseline);
                }
                if (baseline == slice.level - 2) {
                    continue; // rank-only: held by this band's floor, never counted toward it
                }
                Band band = bands.get(baseline);
                band.outstanding.merge(peel, 1, Integer::sum);
                slice.charges.add(chargeKey(baseline, peel));
            }
        }
        for (Band band : bands.values()) {
            band.recomputeFloor();
        }
        for (Slice slice : allSlices) {
            Map<Long, Integer> firstWalk = firstWalkByBaseline.get(slice.level - 2);
            slice.seeded = firstWalk != null && seeded(slice, firstWalk);
            Integer leave = slice.peelByBand.get(slice.level);
            if (leave != null) {
                pendingLeavesByLevel.computeIfAbsent(slice.level, k -> new TreeMap<>()).merge(leave, 1, Integer::sum);
            }
        }
        List<Slice> bottoms = new ArrayList<>();
        for (Slice slice : allSlices) {
            if (slice.gatesRemaining == 0) {
                bottoms.add(slice);
            }
        }
        if (!allSlices.isEmpty() && bottoms.size() != 1) {
            throw new IllegalArgumentException("expected exactly one bottommost slice; found " + bottoms.size()
                    + " slices with no gate in the two levels beneath their plus-dilated footprint"
                    + " (out-of-proximity components need bridging scaffold, which v0 does not have; multiple ground features are deferred)");
        }
        for (Slice bottom : bottoms) {
            bottom.peelReleased = true;
            bottom.unlocked = true;
            initiallyUnlocked.addAll(bottom.blocks);
        }
    }

    /**
     * The G-7 flood for one baseline: a flat 2D pass over the baseline's body band (the two levels above it), from
     * the exterior of the padded bounding box inward. A column is walkable iff no remaining band slice has a block in
     * it (a body cell at either level blocks the walk); each slice is stamped with the current peel at first contact
     * and erased whole; the flood repeats one peel deeper until the band is consumed.
     * <p>
     * The band also ranks the slices AT the baseline ({@code atBaseline}), because it is their escape plane: a player
     * who has just placed a baseline block stands atop it, body filling exactly these two levels, so a band wall that
     * encloses that column must come strictly after the whole slice - it would seal the launch of the return that
     * placing the block owes. Such a slice never obstructs the walk (the player stands ON it, the plane above is
     * clear); it is ranked at the first depth at which the flood walks a column of its plus-dilated footprint -
     * first contact, exactly like the band slices' own peels ({@code Strategy.lean}'s {@code HasLeaveRank}) - the
     * pass past band exhaustion guaranteeing every column an entry. One step off the slice's open top onto the
     * touched column launches the escape; the slice's own columns and their covers never matter, because everything
     * directly above a pending slice is gated on it and stands only after it. Depth zero, never enclosed, is not
     * recorded.
     */
    private static Map<Long, Integer> stampBandPeels(int baseline, List<Slice> band, List<Slice> atBaseline) {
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
        for (Slice slice : atBaseline) {
            for (BetterBlockPos block : slice.blocks) {
                minX = Math.min(minX, block.x);
                maxX = Math.max(maxX, block.x);
                minZ = Math.min(minZ, block.z);
                maxZ = Math.max(maxZ, block.z);
            }
        }
        // per column, the first pass whose flood walks it - the one record everything downstream reads: the
        // atBaseline escape ranks below, and the seed decisions (a stance column open by the ring's own pass + 1)
        Map<Long, Integer> firstWalk = new HashMap<>();
        Set<Slice> remaining = new LinkedHashSet<>(band);
        int depth = 0;
        for (; !remaining.isEmpty(); depth++) {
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
                firstWalk.putIfAbsent(xz((int) x, (int) z), depth);
                frontier.push(new long[]{x + 1, z});
                frontier.push(new long[]{x - 1, z});
                frontier.push(new long[]{x, z + 1});
                frontier.push(new long[]{x, z - 1});
            }
            if (touched.isEmpty()) { // unreachable remainder (cannot arise from a real onion, but never spin)
                for (Slice slice : remaining) {
                    slice.peelByBand.put(baseline, depth);
                }
                remaining.clear();
            } else {
                for (Slice slice : touched) {
                    slice.peelByBand.put(baseline, depth);
                }
                remaining.removeAll(touched);
            }
        }
        // the pass after the last erasure: nothing blocks any longer, so the flood walks whatever the final peel
        // still covered - record those columns at this round rather than running the (now trivial) pass itself
        for (int x = minX - 1; x <= maxX + 1; x++) {
            for (int z = minZ - 1; z <= maxZ + 1; z++) {
                firstWalk.putIfAbsent(xz(x, z), depth);
            }
        }
        for (Slice slice : atBaseline) {
            int rank = Integer.MAX_VALUE;
            for (BetterBlockPos block : slice.blocks) {
                for (int[] d : PLUS) {
                    Integer walked = firstWalk.get(xz(block.x + d[0], block.z + d[1]));
                    if (walked != null && walked < rank) {
                        rank = walked;
                    }
                }
            }
            if (rank > 0 && rank < Integer.MAX_VALUE) {
                slice.peelByBand.put(baseline, rank);
            }
        }
        return firstWalk;
    }

    private static long xz(int x, int z) {
        return ((long) x << 32) ^ (z & 0xffffffffL);
    }

    /**
     * The blocks of the bottommost slice, buildable from the start.
     */
    public List<BetterBlockPos> initiallyUnlockedBlocks() {
        return Collections.unmodifiableList(initiallyUnlocked);
    }

    public boolean isUnlocked(BetterBlockPos block) {
        Slice slice = sliceByBlock.get(block.toLong());
        return slice != null && slice.unlocked;
    }

    /**
     * Is this pillar cell held back by nothing but {@link #chainFrozen} - its own gates all complete, and only the column
     * above it still waiting? Such a base is STAGED, not broken: it force-imprints the moment the column can be run, and
     * the planner distinguishes the two cases when it checks a forced pillar's rootedness.
     */
    public boolean pillarColumnFrozen(BetterBlockPos cell) {
        Slice slice = sliceByBlock.get(cell.toLong());
        return slice != null && slice.scaffold && !slice.complete && !slice.unlocked
                && slice.gatesRemaining == 0 && chainFrozen(slice);
    }

    /**
     * The two legitimate reasons a freshly selected pillar base is not yet on the menu: an unfinished SCHEMATIC slice in
     * its own downward gate box (the open-sky gate, {@code lean/Rules.lean}'s {@code hgate}), or the column above it
     * still waiting on one ({@link #chainFrozen}). Either way the base force-imprints when that prerequisite lands and
     * the return schedule brings the player back to it; anything else would be a base nothing will ever service.
     */
    boolean pillarBaseStaged(BetterBlockPos cell) {
        Slice slice = sliceByBlock.get(cell.toLong());
        if (slice == null || !slice.scaffold || slice.complete || slice.unlocked) {
            return false;
        }
        for (Slice gate : slice.gates) {
            if (!gate.complete && !gate.scaffold) {
                return true;
            }
        }
        return chainFrozen(slice);
    }

    /**
     * May this slice take a pillar re-lock right now ({@link #dependSliceOnScaffold}'s precondition, asked instead of
     * tripped)? A peel release whose pillar decision waited for a chain to come down can find itself re-locked in the
     * meantime - by a reserve freeze, or by another slice's detour - and a re-locked slice re-emits its own release when
     * that lock lifts, so there is nothing to decide yet.
     */
    public boolean readyForScaffoldRelock(BetterBlockPos block) {
        Slice slice = sliceByBlock.get(block.toLong());
        return slice != null && !slice.scaffold && slice.unlocked && slice.peelReleased && slice.gatesRemaining == 0;
    }

    /**
     * Every block of the slice {@code block} belongs to. The planner needs the whole slice when a vanished pillar leaves
     * it with no imprinted work anywhere and it has to be pillared to a second time ({@link Planner}).
     */
    public List<BetterBlockPos> sliceBlocks(BetterBlockPos block) {
        Slice slice = sliceByBlock.get(block.toLong());
        if (slice == null) {
            throw new IllegalStateException(block + " is in no slice");
        }
        return Collections.unmodifiableList(slice.blocks);
    }

    /**
     * True when {@code a} and {@code b} are blocks of the same slice (schematic or scaffold): the planner's contact
     * test against the slice a placement just completed ({@link Planner#handleProximityUnlock}).
     */
    public boolean sameSlice(BetterBlockPos a, BetterBlockPos b) {
        Slice slice = sliceByBlock.get(a.toLong());
        return slice != null && slice == sliceByBlock.get(b.toLong());
    }

    /**
     * Why this block's slice is still locked, for the planner's end-of-plan deadlock diagnosis.
     */
    String describeLock(BetterBlockPos block) {
        Slice slice = sliceByBlock.get(block.toLong());
        if (slice == null) {
            return "in no slice";
        }
        if (slice.unlocked) {
            return "unlocked";
        }
        StringBuilder sb = new StringBuilder();
        for (Slice gate : slice.gates) {
            if (!gate.complete) {
                sb.append(" gate ").append(gate.blocks.get(0)).append(gate.unlocked ? "(unlocked)" : "(locked)");
            }
        }
        for (int baseline : slice.bands) {
            int peel = slice.peelByBand.get(baseline);
            int floor = bands.get(baseline).releasedFloor;
            if (peel < floor) {
                sb.append(" held by band ").append(baseline).append(" (peel ").append(peel)
                        .append(" < floor ").append(floor).append(")");
            }
        }
        return sb.length() == 0 ? "eligible yet never unlocked" : sb.toString().trim();
    }

    /**
     * Every band whose floor still holds someone, with the incomplete slices charged at that floor - deadlock diagnosis.
     */
    String describeBands() {
        StringBuilder sb = new StringBuilder();
        for (Band band : bands.values()) {
            if (band.releasedFloor <= 0) {
                continue; // floor 0 (or empty) holds nobody
            }
            sb.append("\n  band ").append(band.baseline).append(" floor ").append(band.releasedFloor).append(" held by:");
            for (Slice slice : allSlices) {
                if (!slice.complete && slice.charges.contains(chargeKey(band.baseline, band.releasedFloor))) {
                    sb.append(" ").append(slice.blocks.get(0))
                            .append(slice.scaffold ? "(scaffold," : "(")
                            .append(slice.unlocked ? "unlocked" : "locked");
                    for (Slice gate : slice.gates) {
                        if (!gate.complete && gate.scaffold) {
                            sb.append(",gated on scaffold");
                            break;
                        }
                    }
                    sb.append(")");
                }
            }
        }
        return sb.toString();
    }

    /**
     * Test-only check of the exact semantic reason a pillar may stand outside the
     * static peel flood. The planner only commits a pillar for a schematic slice that
     * has already passed peel ordering and unlocked; re-locking adds the pillar top as
     * its one unfinished physical prerequisite without revoking that peel release. All
     * original gates stay complete. The independent direct-support reservation may
     * still hold the owner if it becomes active during the detour.
     */
    void auditPillarOwnerRelease() {
        for (Slice owner : allSlices) {
            if (owner.scaffold || owner.complete) {
                continue;
            }
            Slice pillarTop = null;
            Slice unfinishedOriginalGate = null;
            for (Slice gate : owner.gates) {
                if (gate.complete) {
                    continue;
                }
                if (!gate.scaffold) {
                    unfinishedOriginalGate = gate;
                    continue;
                }
                if (pillarTop != null && pillarTop != gate) {
                    throw new IllegalStateException("pillared slice " + owner.blocks
                            + " has multiple unfinished scaffold gates");
                }
                pillarTop = gate;
            }
            if (pillarTop == null) {
                continue;
            }
            if (unfinishedOriginalGate != null) {
                throw new IllegalStateException("pillared slice " + owner.blocks
                        + " is waiting on original gate " + unfinishedOriginalGate.blocks
                        + " as well as pillar " + pillarTop.blocks);
            }
            if (pillarTopRelation(owner, pillarTop.blocks.get(0)) == null) {
                throw new IllegalStateException("pillared slice " + owner.blocks
                        + " has non-contact pillar top " + pillarTop.blocks);
            }
            if (!owner.peelReleased) {
                throw new IllegalStateException("pillared slice " + owner.blocks
                        + " lost its peel release while waiting only for pillar "
                        + pillarTop.blocks);
            }
        }
        for (Slice scaffold : allSlices) {
            if (!scaffold.scaffold || scaffold.complete) {
                continue;
            }
            boolean reachesOwner = false;
            Set<Slice> seen = new HashSet<>();
            Deque<Slice> frontier = new ArrayDeque<>();
            frontier.add(scaffold);
            seen.add(scaffold);
            while (!frontier.isEmpty()) {
                Slice current = frontier.remove();
                for (Slice dependent : current.dependents) {
                    if (dependent.complete || !seen.add(dependent)) {
                        continue;
                    }
                    if (dependent.scaffold) {
                        frontier.add(dependent);
                    } else {
                        reachesOwner = true;
                    }
                }
            }
            if (!reachesOwner) {
                throw new IllegalStateException("unfinished scaffold " + scaffold.blocks
                        + " has no unfinished peel-released schematic owner");
            }
        }
    }

    /**
     * Test-only producer check for the live menu. Once a slice is literally unlocked,
     * Java must have minted at least one imprinted Work in that slice. For a newly
     * released slice this is established synchronously by Planner's unlock handlers;
     * for a begun schematic slice, same-level connectivity must keep advancing an
     * imprinted support frontier. Scaffold slices are one-cell and force-imprint.
     * <p>
     * If this holds, menu liveness does not need a second Java-specific blocker forest:
     * the slice ledger supplies an unlocked slice, and this producer invariant supplies
     * the corresponding physical Work.
     */
    void auditUnlockedSliceHasImprintedWork(Set<BetterBlockPos> imprintedBlocks) {
        boolean unfinishedSchematic = false;
        boolean hasUnlockedSlice = false;
        for (Slice slice : allSlices) {
            unfinishedSchematic |= !slice.scaffold && !slice.complete;
            hasUnlockedSlice |= !slice.complete && slice.unlocked;
            if (!slice.complete && slice.unlocked) {
                boolean found = false;
                for (BetterBlockPos block : slice.blocks) {
                    if (imprintedBlocks.contains(block)) {
                        found = true;
                        break;
                    }
                }
                if (!found) {
                    throw new IllegalStateException((slice.scaffold ? "scaffold" : "schematic")
                            + " slice " + slice.blocks
                            + " is unlocked and incomplete but has no imprinted Work");
                }
            }
        }
        if (unfinishedSchematic && !hasUnlockedSlice) {
            throw new IllegalStateException(
                    "unfinished schematic has no literally unlocked schematic or scaffold slice");
        }
    }

    /**
     * Full construction-time state - every slice's level, gates, peels, bands; every band's outstanding and floor.
     */
    String debugDump() {
        StringBuilder sb = new StringBuilder();
        for (Slice slice : allSlices) {
            sb.append(slice.scaffold ? "SCAFFOLD " : "slice ").append(slice.blocks.get(0))
                    .append(" level=").append(slice.level)
                    .append(" blocks=").append(slice.blocks)
                    .append(" peelByBand=").append(new TreeSet<>(slice.peelByBand.entrySet().stream().map(e -> e.getKey() + ":" + e.getValue()).collect(java.util.stream.Collectors.toList())))
                    .append(" gates=");
            for (Slice gate : slice.gates) {
                sb.append(gate.blocks.get(0)).append(" ");
            }
            sb.append("\n");
        }
        for (Band band : bands.values()) {
            sb.append("band ").append(band.baseline).append(" floor=").append(band.releasedFloor)
                    .append(" outstanding=").append(new java.util.TreeMap<>(band.outstanding)).append("\n");
        }
        return sb.toString();
    }

    /**
     * Record a placement. If it completes its slice, that slice drains out of every band it held, dropping those
     * bands' floors; then we settle - excusing any deep slice stuck behind a shallower-peel gate of its own band
     * (deleting one peel edge), and unlocking every slice whose gates are all done and whose bands are all drained
     * below it. Returns one {@link Unlock} per newly unlocked slice, tagged proximity vs peel (a floor drop freed it) -
     * the two need opposite handling by the caller.
     */
    public Placement blockPlaced(BetterBlockPos block) {
        Slice slice = sliceByBlock.get(block.toLong());
        if (slice == null) {
            throw new IllegalStateException("placed " + block + " which is in no slice");
        }
        if (!slice.unlocked) {
            throw new IllegalStateException("placed " + block + " while its slice is still locked");
        }
        List<BetterBlockPos> retracted = new ArrayList<>();
        List<Unlock> unlocks = new ArrayList<>();
        if (slice.blocksRemaining == slice.blocks.size() && !slice.scaffold) {
            // the slice's first block: no longer an unstarted direct gate, so each dependent one level up sees its
            // reserve count drop. The reservation binds by STATE, not by unlock timing: a dependent down to ONE
            // unstarted direct gate while dangerously held must hold that last gate frozen (reserveFrozen). That
            // predicate is asked only at unlock and never re-asked of an already-unlocked candidate, so when every
            // direct support came free in one settle the count reaches 1 with the last gate already unlocked, beyond
            // the freeze's reach - so re-lock it HERE, at the transition. A gate still locked binds at its own unlock
            // test as before (nothing to do); a seeded ring re-enters on its own (no reserve). The re-locked gate
            // sheds what it inherited (a slice frozen at unlock never inherits), claiming no altitude down the column
            // beneath it, and re-emits its Unlock at the drain's thaw, when reserveFrozen stops holding.
            Map<Integer, Integer> floorsBefore = null;
            boolean reserveBound = false;
            for (Slice dependent : slice.dependents) {
                if (dependent.level != slice.level + 1 || --dependent.unstartedDirectGates != 1
                        || dependent.complete || dependent.scaffold || dependent.seeded || !dangerousBeyond(dependent)) {
                    continue;
                }
                reserveBound = true;
                for (Slice gate : dependent.gates) {
                    // gate != slice: the slice being placed is the one starting NOW, so it is not the reserve - and it
                    // still reads wholly-unstarted here (its blocksRemaining is decremented below), so it must be
                    // excluded explicitly or it would be re-locked alongside the true last gate.
                    if (gate != slice && gate.level == dependent.level - 1 && !gate.scaffold && gate.unlocked
                            && gate.blocksRemaining == gate.blocks.size()) {
                        if (floorsBefore == null) {
                            floorsBefore = snapshotFloors();
                        }
                        gate.unlocked = false;
                        shedInherited(gate);
                        retracted.addAll(gate.blocks);
                    }
                }
            }
            if (reserveBound) {
                // A reservation just bound. When it bound onto a PILLAR-LOCKED target (skipped above: not unlocked),
                // the committed column serving that target is no longer deliverable ({@link #columnRunnable}'s owner
                // check), so a base already live on the menu must be withdrawn here, at the one event that can turn
                // the freeze on - exactly as extending a column un-elects a base ({@link #addPillar}). The base
                // re-emits at the drain's completion, whose settle re-asks {@link #chainFrozen}.
                for (Slice base : allSlices) {
                    if (base.scaffold && base.unlocked && !base.complete && chainFrozen(base)) {
                        base.unlocked = false;
                        retracted.addAll(base.blocks);
                    }
                }
            }
            if (floorsBefore != null) {
                // the shed moves floors with no completion behind it, so settle at the event (cf. dependSliceOnScaffold):
                // what it frees is a slice the reserve was merely sitting above, never the reserve itself (reserveFrozen).
                unlocks.addAll(settle(floorsBefore, Collections.emptySet()));
            }
        }
        if (--slice.blocksRemaining > 0) {
            return new Placement(unlocks, retracted);
        }
        Map<Integer, Integer> floorsBefore = snapshotFloors();
        slice.complete = true;
        drainCharges(slice);
        Integer leave = slice.peelByBand.get(slice.level);
        if (leave != null) {
            TreeMap<Integer, Integer> leaves = pendingLeavesByLevel.get(slice.level);
            if (leaves.merge(leave, -1, Integer::sum) == 0) {
                leaves.remove(leave);
            }
        }
        Set<Slice> gateJustCompleted = new HashSet<>();
        for (Slice dependent : slice.dependents) {
            if (--dependent.gatesRemaining == 0) {
                gateJustCompleted.add(dependent);
            }
        }
        unlocks.addAll(settle(floorsBefore, gateJustCompleted));
        return new Placement(unlocks, retracted);
    }

    /**
     * Re-run the unlock sweep after something other than a placement changed a FREEZE. Abandoning a pillar column
     * ({@link #abandonPillarColumn}) drops a {@link #chainFrozen} reason, and a base held only by that column becomes
     * eligible on the spot - with no floor moving and no slice completing, so nothing else would have looked. Same
     * discipline as the detour's charge shed: settle at the event, or what it frees strands eligible yet never unlocked.
     */
    public List<Unlock> resettle() {
        return settle(snapshotFloors(), Collections.emptySet());
    }

    private Map<Integer, Integer> snapshotFloors() {
        Map<Integer, Integer> floors = new HashMap<>();
        for (Map.Entry<Integer, Band> entry : bands.entrySet()) {
            floors.put(entry.getKey(), entry.getValue().releasedFloor);
        }
        return floors;
    }

    /**
     * The unlock sweep: break cycles, then unlock everything newly eligible, judging the deep-continuation race
     * against the floors as they stood before the mutation that triggered this settle. Runs after every event that
     * can move a floor: a slice completion ({@link #blockPlaced}) and a detour's charge shed
     * ({@link #dependSliceOnScaffold}) - a floor drop no settle observes strands what it freed, eligible yet never
     * unlocked. Peel release is sticky: a slice temporarily re-locked on a scaffold or direct-support reserve does
     * not compete against the aggregate floor again. That floor may have risen through charge inheritance, including
     * charges carried by the released slice itself; those do not semantically revoke a menu decision already made.
     */
    private List<Unlock> settle(Map<Integer, Integer> floorsBefore, Set<Slice> gateJustCompleted) {
        List<Unlock> newlyUnlocked = new ArrayList<>();
        boolean progress = true;
        while (progress) {
            progress = false;
            // unlock ONE eligible slice, then inherit its gate charges and loop: inheritance raises floors (the outer
            // ring must wait for the whole tower this cell continues), so the next candidate is judged against them.
            // A candidate that was already peel-eligible under the OLD floors is a deep continuation riding up; one only
            // now eligible is a shallower ring a floor drop just freed. Peel order is deep-before-shallow, so the
            // continuation wins the race: the tower cell inherits and re-holds the ring's band before the ring can
            // release - without this the ring races the tip and drains one level early. The §7.3.e tag is separate:
            // peelAdvanced iff the slice's gates were all complete BEFORE this placement, so a slice whose last gate
            // just finished reads proximity even when a band floor drained in the same stroke (the both-at-once case -
            // the gate is the surface at the player's hand, not a return owed).
            Slice next = null;
            int nextDepth = -1;
            for (Slice candidate : allSlices) {
                if (candidate.unlocked || candidate.gatesRemaining > 0 || reserveFrozen(candidate)
                        || chainFrozen(candidate)
                        || (!candidate.peelReleased && !peelEligible(candidate))) {
                    continue;
                }
                if (candidate.peelReleased) {
                    // A temporary gate just completed. The slice already won the peel
                    // race before the detour and must not enter that race again.
                    next = candidate;
                    break;
                }
                if (peelEligibleUnder(candidate, floorsBefore)) {
                    next = candidate; // a deep continuation: take it immediately
                    break;
                }
                // among floor-freed candidates the same deep-before-shallow applies: the deepest-ranked one's unlock
                // inherits its gates' charges and can re-hold a shallower candidate's band (an inner ring standing on
                // a drained interior re-holds the outer wall around it), never the other way round.
                int depth = 0;
                for (int peel : candidate.peelByBand.values()) {
                    depth = Math.max(depth, peel);
                }
                if (depth > nextDepth) {
                    next = candidate;
                    nextDepth = depth;
                }
            }
            if (next != null) {
                if (!next.scaffold) {
                    next.peelReleased = true;
                }
                next.unlocked = true;
                newlyUnlocked.add(new Unlock(Collections.unmodifiableList(next.blocks),
                        !gateJustCompleted.contains(next), next.scaffold, next.seeded));
                if (!next.scaffold) {
                    inheritCharges(next); // a scaffold never carries charges: it ranks in no band and holds no floor
                }
                progress = true;
            }
        }
        return newlyUnlocked;
    }

    /**
     * A completed slice stops counting toward every ledger entry it holds, dropping those bands' floors.
     */
    private void drainCharges(Slice slice) {
        for (long key : slice.charges) {
            Band band = bands.get(baselineOf(key));
            band.outstanding.merge(peelOf(key), -1, Integer::sum);
            band.recomputeFloor();
        }
    }

    /**
     * When a slice unlocks it inherits the ledger entries of its gates - the base of a tower keeps its deep charge
     * alive up the whole column, so the enclosing ring waits for the entire interior, not just the two levels its own
     * band sees. A cell that cannot unlock (gated elsewhere, or peel-locked because it encloses unbuilt interior) never
     * runs this, so the drain climbs only as far as it is actually buildable and stops there. The guard skips a charge
     * deeper than this slice's own peel in that band: such a slice is exterior to that peel (a wall transition), and
     * that peel has already drained relative to it, so re-holding it would be backwards.
     */
    private void inheritCharges(Slice slice) {
        for (Slice gate : slice.gates) {
            for (long inherited : gate.charges) {
                int baseline = baselineOf(inherited), peel = peelOf(inherited);
                Integer own = slice.peelByBand.get(baseline);
                if (own != null && own < peel) {
                    continue; // this slice is shallower than the inherited peel in that band: not its interior to hold
                }
                if (slice.charges.add(inherited)) {
                    Band band = bands.get(baseline);
                    band.outstanding.merge(peel, 1, Integer::sum);
                    band.recomputeFloor();
                }
            }
        }
    }

    /**
     * Undo a re-locked reserve's inheritance. A slice that unlocked took on its gates' ledger entries
     * ({@link #inheritCharges}) to keep the whole column's charge alive up to it; a slice the state-bound freeze
     * re-locks must instead hold exactly what it would have held had the freeze bound at its own unlock - only its
     * construction-time reach and leave charges, claiming no altitude down the column beneath it. Drop every
     * inherited entry (so a deep drain the reserve merely sits above is not held behind it), and let the caller
     * settle the floors this frees. The thaw re-runs {@link #inheritCharges} from scratch.
     */
    private void shedInherited(Slice slice) {
        Set<Long> own = new HashSet<>();
        for (Map.Entry<Integer, Integer> entry : slice.peelByBand.entrySet()) {
            if (entry.getKey() != slice.level - 2) { // level-2 is rank-only - never charged, so never a construction entry
                own.add(chargeKey(entry.getKey(), entry.getValue()));
            }
        }
        for (java.util.Iterator<Long> it = slice.charges.iterator(); it.hasNext(); ) {
            long key = it.next();
            if (own.contains(key)) {
                continue;
            }
            it.remove();
            Band band = bands.get(baselineOf(key));
            band.outstanding.merge(peelOf(key), -1, Integer::sum);
            band.recomputeFloor();
        }
    }

    private static long chargeKey(int baseline, int peel) {
        return ((long) baseline << 32) | (peel & 0xffffffffL);
    }

    private static int baselineOf(long chargeKey) {
        return (int) (chargeKey >> 32);
    }

    private static int peelOf(long chargeKey) {
        return (int) chargeKey;
    }

    /**
     * The direct-support reservation (the {@code horriblePeelAscendCounterexample} fix, sharpened by
     * {@code multiProngHorribleCounterexample}): {@code candidate} must stay locked while it is the last UNSTARTED
     * direct gate - a schematic support at the ring's own level minus one, the surface the ring is served from - of
     * a dangerously held ring that cannot serve itself. The reservation binds by STATE: this predicate is asked only
     * at unlock and never re-asked of an already-unlocked candidate, so when every direct support comes free in one
     * settle the count reaches 1 with the last gate already unlocked; {@link #blockPlaced} therefore re-locks that
     * gate at the {@code unstartedDirectGates}-to-1 transition, binding the freeze the same as if the gate had been
     * tested here still locked. A started slice is committed, its blocks will complete, so
     * only a wholly-unstarted gate can carry a ring's reserve; and only a DIRECT gate may: a drain lives exactly two
     * below its ring, so a direct reserve is never anyone's drain, freezes cannot chain into a cycle, and the bottom
     * always thaws (lean/Progress.lean {@code bottom_thaw}). The ring's other direct supports complete freely - of a
     * roof on forty-six pillars, one cap is deferred, not forty-six. When the last drain completes, the freeze ends -
     * the drain's landing plane is the candidate's own level, covering its approach - and the ring then unlocks by
     * proximity off the candidate itself, with the stance forced from where the player already stands. A seeded ring
     * re-enters on its own and needs no reserve.
     */
    private boolean reserveFrozen(Slice candidate) {
        if (candidate.scaffold || candidate.blocksRemaining != candidate.blocks.size()) {
            return false; // a started slice is committed - its blocks will complete - so it carries no reserve
        }
        for (Slice ring : candidate.dependents) {
            if (!ring.complete && !ring.scaffold && !ring.seeded && ring.unstartedDirectGates == 1
                    && candidate.level == ring.level - 1 && dangerousBeyond(ring)) {
                return true; // the candidate is the ring's one remaining reserve: hold it through the danger
            }
        }
        return false;
    }

    /**
     * Whether some incomplete slice still owes a leave across {@code ring}'s underside plane deeper than the ring's
     * own rank there - the dangerous hold: that drain's completion lands the player one level below the ring's
     * approach, so the ring must not come gates-complete while it stands. A drain is a slice two below the ring; the
     * reserve candidate sits one below, so it is never among the leavers it is held against (the foreign-drain
     * condition of lean/Strategy.lean's {@code Frozen}, automatic at the direct-support depth).
     */
    private boolean dangerousBeyond(Slice ring) {
        Integer rank = ring.peelByBand.get(ring.level - 2);
        TreeMap<Integer, Integer> leaves = pendingLeavesByLevel.get(ring.level - 2);
        return rank != null && leaves != null && !leaves.isEmpty() && leaves.lastKey() > rank;
    }

    /**
     * The seed exemption, decided once per slice from the same band flood that stamps the peels: the slice is seeded
     * iff some column of its blocks' plus-dilated footprint is free at stance height (one below the slice),
     * schematic-supported at two below, and walked by its underside band flood no later than one pass after the
     * slice's own rank - the slice erases whole at its first contact, so that pass walks through its own columns into
     * its interior. Such a slice, dangerously held, re-enters on its own at the drain's landing plane: the wake walks
     * the corridor to the reached column and jump-places up its stance (the gap directly below a block, or
     * {@link Planner#scaffoldOnto}'s pillar beside one - a schematic cell at slice level in the plus is a block of
     * this very slice by same-level closure, so the two shapes are one condition). The corridor's openness at wake
     * time is the peel discipline itself: while the drain owes its deeper leave, everything placeable in the band
     * ranks at or past the drain's charge, strictly past the slice's own rank.
     */
    private boolean seeded(Slice ring, Map<Long, Integer> firstWalk) {
        Integer rank = ring.peelByBand.get(ring.level - 2);
        if (rank == null) {
            return false;
        }
        for (BetterBlockPos block : ring.blocks) {
            for (int[] d : PLUS) {
                int x = block.x + d[0], z = block.z + d[1];
                Integer walked = firstWalk.get(xz(x, z));
                if (walked != null && walked <= rank + 1
                        && !schematic.contains(new BetterBlockPos(x, ring.level - 1, z))
                        && schematic.contains(new BetterBlockPos(x, ring.level - 2, z))) {
                    return true;
                }
            }
        }
        return false;
    }

    private static final int[][] PLUS = {{0, 0}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}};

    /**
     * A slice is peel-eligible when, in every band that ranks it, nothing deeper than it is still outstanding.
     */
    private boolean peelEligible(Slice slice) {
        for (int baseline : slice.bands) {
            if (slice.peelByBand.get(baseline) < bands.get(baseline).releasedFloor) {
                return false;
            }
        }
        return true;
    }

    /**
     * Peel eligibility judged against the floors as they stood before this placement: distinguishes a gate release from a floor drop.
     */
    private boolean peelEligibleUnder(Slice slice, Map<Integer, Integer> floorsBefore) {
        for (int baseline : slice.bands) {
            if (slice.peelByBand.get(baseline) < floorsBefore.get(baseline)) {
                return false;
            }
        }
        return true;
    }

    /**
     * The G-1 gate box positions beneath {@code block}: its plus-dilated footprint one and two levels down (corners excluded).
     */
    static List<BetterBlockPos> gateBoxBelow(BetterBlockPos block) {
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
     * The transposed G-1 box: the ten cells whose gate boxes contain {@code block}.
     */
    static List<BetterBlockPos> skyBoxAbove(BetterBlockPos block) {
        List<BetterBlockPos> box = new ArrayList<>(10);
        for (int dy = 1; dy <= 2; dy++) {
            for (int dx = -1; dx <= 1; dx++) {
                for (int dz = -1; dz <= 1; dz++) {
                    if (dx != 0 && dz != 0) {
                        continue;
                    }
                    box.add(new BetterBlockPos(block.x + dx, block.y + dy, block.z + dz));
                }
            }
        }
        return box;
    }

    /**
     * The two legal slice-to-pillar-top edge shapes ({@link #dependSliceOnScaffold}): {@code "vertical"} - the top cell
     * is directly beneath a block of the slice (the gap shape) - or {@code "sideways"} - it sits at the slice's own
     * level, cardinally beside a block of it (the one- and two-tall diagonal shapes, whose top cell is level with the
     * work). The anchor block is any block of the slice, not necessarily the representative passed in: the planner
     * ranks a pillar per block ({@link Planner#scaffoldOnto}) and re-locks the whole slice behind the winner. Null for
     * any other geometry - notably a cell diagonally BENEATH the slice, which no pillar shape can produce.
     */
    private static String pillarTopRelation(Slice slice, BetterBlockPos top) {
        for (BetterBlockPos block : slice.blocks) {
            if (top.equals(block.down())) {
                return "vertical";
            }
            if (top.y == block.y && Math.abs(top.x - block.x) + Math.abs(top.z - block.z) == 1) {
                return "sideways";
            }
        }
        return null;
    }

    /**
     * The block of {@code slice} nearest {@code cell}, so a broken-geometry throw can name the relation it found.
     */
    private static BetterBlockPos nearest(Slice slice, BetterBlockPos cell) {
        BetterBlockPos best = null;
        int bestDist = Integer.MAX_VALUE;
        for (BetterBlockPos block : slice.blocks) {
            int dist = Math.abs(cell.x - block.x) + Math.abs(cell.y - block.y) + Math.abs(cell.z - block.z);
            if (dist < bestDist) {
                bestDist = dist;
                best = block;
            }
        }
        return best;
    }

    /**
     * Where {@code cell} sits relative to {@code block}, in the vocabulary the pillar shapes are described in.
     */
    private static String relationTo(BetterBlockPos cell, BetterBlockPos block) {
        int dy = block.y - cell.y;
        int horizontal = Math.abs(cell.x - block.x) + Math.abs(cell.z - block.z);
        return (dy == 0 ? "at its level" : dy > 0 ? dy + " level(s) beneath it" : (-dy) + " level(s) above it")
                + ", " + horizontal + " cardinal step(s) away"
                + " (dx=" + (cell.x - block.x) + " dy=" + (cell.y - block.y) + " dz=" + (cell.z - block.z) + ")";
    }

    /**
     * Insert a transient pillar, bottom-up: one one-cell scaffold slice per cell, gated - PER CELL, at its own G-1 box -
     * by every incomplete SCHEMATIC slice beneath it, plus the one scaffold directly beneath. The schematic gates are
     * the open-sky protection, and they are not negotiable: they are the {@code hgate} side condition on the
     * {@code .scaffold} event itself in {@code lean/Rules.lean}, a fact about the STEP and not merely about the states a
     * block may be chosen at, so a jump-place over an unbuilt schematic block in its gate box is outside the model
     * however briefly the cell stands. The scaffold-beneath gate is the S2-on-S1 edge of a two-tall pillar: the pillar
     * builds bottom-up, which is a pillar cell's entire physics (jump-placed at the player's own feet, so it needs the
     * support directly below and clear headroom, nothing else).
     * <p>
     * Per cell, never pooled over the column. Pooling looks tempting - the column runs as one burst, so why should its
     * base be eligible before its top? - and it deadlocks: an upper cell's gate box routinely holds a slice that is
     * reached FROM the cell below it, so pooling makes the base wait for a slice that waits for the base. The column is
     * instead held as a whole by {@link #chainFrozen}, which asks the same question dynamically and excuses exactly
     * those gates the column itself builds.
     * <p>
     * A scaffold is a local, exterior pillar cell: it ranks in no band and never inherits charges, so it never holds a
     * floor and is never held by one - its ordering is entirely its gates. And it is never orphaned, so it cannot
     * deadlock: the planner only pillars up to a slice it then re-locks behind the pillar's top cell
     * ({@link #dependSliceOnScaffold}), so every scaffold sits on some slice's critical path.
     * <p>
     * The cells join {@link #sliceByBlock}, so they drive {@link #blockPlaced} when placed. Returns an {@link Unlock}
     * for each cell nothing holds back (mint its work now) and, in {@link Placement#retracted}, the blocks of any cell
     * this insertion just froze - extending a column can un-elect a base that was live a moment ago. Idempotent per
     * cell: one an earlier column already claimed keeps the gates it was inserted with.
     */
    public Placement addPillar(List<BetterBlockPos> cells) {
        List<Slice> chain = new ArrayList<>();
        List<Slice> fresh = new ArrayList<>();
        for (BetterBlockPos cell : cells) {
            Slice slice = sliceByBlock.get(cell.toLong());
            if (slice != null) {
                chain.add(slice);
                continue; // a cell a live pillar already claims keeps the gates it was inserted with
            }
            slice = new Slice();
            slice.scaffold = true;
            slice.blocks.add(cell);
            slice.level = cell.y;
            slice.blocksRemaining = 1;
            sliceByBlock.put(cell.toLong(), slice);
            allSlices.add(slice);
            Set<Slice> gates = new LinkedHashSet<>();
            for (BetterBlockPos beneathPos : gateBoxBelow(cell)) {
                Slice beneath = sliceByBlock.get(beneathPos.toLong());
                if (beneath == null || beneath.complete) {
                    continue;
                }
                // open-sky protection is about not sealing a pending SCHEMATIC block's stance airspace; a scaffold only
                // gates on another scaffold when it is the one DIRECTLY beneath (the S2-on-S1 stacking edge). Gating on
                // a sibling pillar elsewhere in the plus box is a spurious dependency between two unrelated transient
                // columns - it can force one whole pillar (and a descent to it) before the other, stranding the second
                // above the roof once the player has dropped down. This is safe ONLY because a scaffold is jump-placed
                // (Work.potentialStances gives it one vertical stance): its placement needs the support directly below
                // and clear headroom, so a diagonally-adjacent sibling never blocks it. A schematic block can be
                // side-placed off a plus-box neighbour, so a scaffold must still wait for pending schematic blocks
                // anywhere in the box. If scaffolds ever gain side-placement, revisit this.
                if (beneath.scaffold && !beneathPos.equals(cell.down())) {
                    continue;
                }
                gates.add(beneath);
            }
            for (Slice gate : gates) {
                // The S2-on-S1 stacking edge is the ONLY scaffold-to-scaffold dependency this graph ever carries, and it
                // is exactly the cell DIRECTLY BENEATH: a pillar builds bottom-up and orders nothing sideways or
                // diagonal (the skip above). Asserted, because the argument that two unrelated transient columns never
                // order each other rests on it - every OTHER gate a pillar cell takes is onto a pending SCHEMATIC slice
                // in its plus box, which is open-sky protection, not an ordering between pillars.
                if (gate.scaffold && !(gate.blocks.size() == 1 && gate.blocks.get(0).equals(cell.down()))) {
                    throw new IllegalStateException("scaffold " + cell + " gated on the scaffold " + gate.blocks
                            + " which is not the single cell directly beneath it (" + cell.down() + "): "
                            + relationTo(gate.blocks.get(0), cell));
                }
                gate.dependents.add(slice);
            }
            slice.gates.addAll(gates);
            slice.gatesRemaining = gates.size();
            chain.add(slice);
            fresh.add(slice);
        }
        chain.get(0).columns.add(chain);
        // Eligibility is decided only now, with the chain links in place, and re-decided for the cells that already
        // existed: extending a column can freeze a base that was live a moment ago, exactly as the direct-support
        // reserve can, and the same remedy applies - re-lock it and hand the caller its blocks to withdraw.
        List<Unlock> unlocks = new ArrayList<>();
        List<BetterBlockPos> retracted = new ArrayList<>();
        for (Slice slice : chain) {
            if (slice.complete) {
                continue;
            }
            boolean eligible = slice.gatesRemaining == 0 && !chainFrozen(slice);
            if (eligible && !slice.unlocked) {
                // fresh, or a base an earlier column had frozen and this one just gave a runnable route
                slice.unlocked = true;
                unlocks.add(new Unlock(Collections.unmodifiableList(slice.blocks), false, true, false));
            } else if (!eligible && slice.unlocked) {
                slice.unlocked = false;
                retracted.addAll(slice.blocks);
            }
        }
        return new Placement(unlocks, retracted);
    }

    /**
     * A pillar base stays locked while NO column rooted on it could be run start to finish AND DELIVER. The planner
     * places and breaks a column inside the single block placement it serves, and that run places nothing schematic
     * before its one served block - so nothing inside the run can satisfy a gate, and every cell's open-sky gate has
     * to be satisfied already; and the landing must be able to release the owner re-locked behind the top, so a
     * column whose target is currently reserve-frozen stages the base the same way ({@link #columnRunnable}'s owner
     * check). A base whose only column still waits on schematic work is therefore not eligible at all: placing it
     * would leave a pillar standing across a scheduler state, which is the one thing this discipline exists to
     * prevent.
     * <p>
     * Per column, not over their union, and that is what keeps it from deadlocking. Several columns share a base when
     * several slices pillar off the same cell, and a taller one routinely waits on a slice a shorter one reaches: as long
     * as SOME column can go, the base is live, the short column runs, and its served block is what eventually clears the
     * tall one's gate. Like {@link #reserveFrozen} this binds by STATE and is re-asked at every {@link #settle}, so the
     * thaw needs no bookkeeping of its own.
     */
    private boolean chainFrozen(Slice candidate) {
        if (!candidate.scaffold || candidate.columns.isEmpty()) {
            return false;
        }
        for (List<Slice> column : candidate.columns) {
            if (columnRunnable(column)) {
                return false;
            }
        }
        return true;
    }

    private boolean columnRunnable(List<Slice> column) {
        for (Slice cell : column) {
            if (cell.complete) {
                return false; // a cell already spent: this column is history, not a plan
            }
            for (Slice gate : cell.gates) {
                if (!gate.complete && !gate.scaffold) {
                    return false; // the stacking edges are the column's own doing; a schematic gate is not
                }
            }
        }
        // The landing must be able to RELEASE what the column was built for. The burst ends by completing the top
        // cell, and the settle that runs there refuses a re-locked owner exactly when {@link #reserveFrozen} holds -
        // the direct-support reservation migrates mid-detour ({@code unstartedDirectGates} is run-varying, and a later
        // placement can push a ring's reservation onto the pillar-locked, wholly-unstarted target, past the re-lock
        // scan in {@link #blockPlaced}, which only catches UNLOCKED gates). A burst's interior places only scaffold
        // cells, which never start a schematic slice and never complete a leave, so the freeze cannot change between
        // the state that selects the burst and the state that lands it: frozen here means frozen at the landing.
        // Deferring is a staging, not a refusal - the reservation ends at its drain's completion (a reserve is never
        // a drain, so this cannot cycle - lean/Progress.lean {@code bottom_thaw}), whose settle re-asks
        // {@link #chainFrozen} and re-emits the base.
        Slice top = column.get(column.size() - 1);
        for (Slice owner : top.dependents) {
            if (!owner.scaffold && !owner.complete && reserveFrozen(owner)) {
                return false;
            }
        }
        return true;
    }

    /**
     * {@link #chainFrozen}'s question about one named column, for the planner choosing which one to run.
     */
    public boolean pillarColumnRunnable(List<BetterBlockPos> cells) {
        List<Slice> column = new ArrayList<>(cells.size());
        for (BetterBlockPos cell : cells) {
            Slice slice = sliceByBlock.get(cell.toLong());
            if (slice == null || !slice.scaffold) {
                return false;
            }
            column.add(slice);
        }
        return columnRunnable(column);
    }

    /**
     * Un-commit a pillar column the planner decided not to run: drop every cell of it that was never placed, and put the
     * slices that were re-locked behind those cells back where {@link #dependSliceOnScaffold} found them - unlocked, peel
     * released, gates complete - so they can be pillared to again. Returns the cells it dropped, whose minted work the
     * caller owes a withdrawal: a cell of an abandoned column is about to lose the floor under it. Cells the run DID
     * place are already gone through {@link #forgetScaffold} and are skipped here.
     */
    List<BetterBlockPos> abandonPillarColumn(List<BetterBlockPos> cells) {
        List<BetterBlockPos> dropped = new ArrayList<>();
        for (int i = cells.size() - 1; i >= 0; i--) { // top-down: an upper cell's dependents go before its own base
            Slice slice = sliceByBlock.get(cells.get(i).toLong());
            if (slice == null || !slice.scaffold || slice.complete) {
                continue;
            }
            for (Slice dependent : new ArrayList<>(slice.dependents)) {
                if (!dependent.gates.remove(slice)) {
                    continue;
                }
                dependent.gatesRemaining--;
                if (!dependent.scaffold && !dependent.complete && dependent.gatesRemaining == 0
                        && dependent.peelReleased) {
                    dependent.unlocked = true;
                }
            }
            dropSlice(slice);
            dropped.add(slice.blocks.get(0));
        }
        return dropped;
    }

    /**
     * A completed pillar cell has been broken and its air is back ({@link Navmesh#unscaffold}): drop the slice entirely,
     * so a later pillar that wants the same cell inserts it fresh rather than re-locking its owner behind a gate that is
     * already complete and can never fire again. The cell was on nobody's critical path any more - it was complete, so
     * every dependent's {@code gatesRemaining} was decremented when it landed - which is exactly why the edges can go.
     */
    void forgetScaffold(BetterBlockPos cell) {
        Slice slice = sliceByBlock.get(cell.toLong());
        if (slice == null || !slice.scaffold) {
            throw new IllegalStateException("forgetting " + cell + " which is no scaffold slice");
        }
        if (!slice.complete) {
            throw new IllegalStateException("forgetting the unfinished scaffold " + cell);
        }
        for (Slice dependent : slice.dependents) {
            dependent.gates.remove(slice);
        }
        dropSlice(slice);
    }

    /**
     * Delete a pillar cell's slice and every edge and column that still names it.
     */
    private void dropSlice(Slice slice) {
        sliceByBlock.remove(slice.blocks.get(0).toLong());
        allSlices.remove(slice);
        for (Slice gate : slice.gates) {
            gate.dependents.remove(slice);
        }
        for (Slice other : allSlices) {
            for (java.util.Iterator<List<Slice>> it = other.columns.iterator(); it.hasNext(); ) {
                if (it.next().contains(slice)) {
                    it.remove(); // a column with a deleted cell holds nothing back any more
                }
            }
        }
    }

    /**
     * Re-lock a soft-unlocked slice behind the scaffold pillar chosen to reach it. When a slice's build dependencies
     * are all done but it has no immediately reachable stance, the planner pillars up to it
     * ({@link Planner#scaffoldOnto}) and calls this: the slice gains the top pillar cell as a new gate, so it is not
     * truly placeable - not "hard unlocked" - until that scaffold is in. This is what stops the slice being reached by
     * some other route and orphaning the pillar we committed to: the slice sits directly atop the scaffold, so the
     * scaffold is a genuine dependency of it. The slice re-emits its {@link Unlock} through {@link #blockPlaced} when
     * the scaffold completes.
     * <p>
     * The slice's charges are then weighed against the detour. A charge of its - inherited or its own direct rank -
     * that holds a floor over one of the pillar's transitive prerequisites (the incomplete slices the pillar chain is
     * gated on) is the proximity/peel contradiction again: the pillar cannot land until the prerequisite builds, and
     * the prerequisite cannot build while this slice's charge holds it. Proximity is physics and wins, so exactly
     * those charges are dropped; every other charge is KEPT through the detour, so the drains it holds stay honest -
     * an enclosing ring waits for this slice itself, never for a re-inheritance race against whatever a blanket shed
     * happened to free.
     * <p>
     * The shed moves floors with no completion behind it, so the same {@link #settle} that follows a placement runs
     * here, and what it frees - by construction, only the detour's own prerequisites - is returned for the caller to
     * admit. This is the one floor move taken outside {@link #blockPlaced}; settling at the event is what keeps a
     * slice from ever stranding eligible yet never unlocked.
     * <p>
     * The shed is dormant while a pillar's only prerequisite is the pillar cell beneath it ({@link #addPillar}): a
     * scaffold ranks in no band, so no charge of the owner's can hold a floor over one, and nothing is dropped. It is
     * kept because the argument is about pillar prerequisites in general, not about the gate set a pillar happens to
     * carry today; give a pillar cell a schematic gate again and the contradiction is back.
     */
    public List<Unlock> dependSliceOnScaffold(BetterBlockPos sliceBlock, BetterBlockPos scaffoldCell) {
        Slice slice = sliceByBlock.get(sliceBlock.toLong());
        Slice scaffold = sliceByBlock.get(scaffoldCell.toLong());
        if (slice == null || scaffold == null) {
            throw new IllegalStateException("dependSliceOnScaffold on unknown slice " + sliceBlock + " or scaffold " + scaffoldCell);
        }
        if (slice.scaffold || !scaffold.scaffold) {
            throw new IllegalStateException("dependSliceOnScaffold edge from " + slice.blocks + (slice.scaffold ? " (itself a scaffold)" : "")
                    + " onto " + scaffoldCell + (scaffold.scaffold ? "" : " (not a scaffold)")
                    + " - this edge re-locks a SCHEMATIC slice behind a PILLAR cell, nothing else");
        }
        if (!slice.unlocked || !slice.peelReleased || slice.gatesRemaining != 0) {
            throw new IllegalStateException("slice " + slice.blocks
                    + " was not peel-released with all gates complete immediately before its scaffold re-lock");
        }
        // The pillar geometry, asserted: the top cell we re-lock behind is either DIRECTLY BENEATH a block of the slice
        // (the gap shape - one scaffold in the gap, the work jump-placed from atop it) or at the slice's OWN LEVEL,
        // cardinally beside a block of it (the diagonal shapes, one or two tall - the pillar tops out level with the
        // work, which is sneak-placed from atop it). Never diagonally beneath, and never further away: the slice's own
        // edge onto its pillar is vertical or sideways, i.e. pure proximity - the plus-box (clear-sky) edges all live on
        // the pillar cells themselves ({@link #addScaffold}), never on this one.
        if (pillarTopRelation(slice, scaffoldCell) == null) {
            throw new IllegalStateException("slice " + slice.blocks + " (level " + slice.level + ") re-locked behind the pillar top "
                    + scaffoldCell + " which is neither directly beneath nor cardinally beside at its own level any of its"
                    + " blocks: nearest is " + nearest(slice, scaffoldCell) + ", " + relationTo(scaffoldCell, nearest(slice, scaffoldCell)));
        }
        Map<Integer, Integer> floorsBefore = snapshotFloors();
        slice.gates.add(scaffold);
        slice.gatesRemaining++;
        slice.unlocked = false;
        scaffold.dependents.add(slice);
        Set<Slice> prerequisites = new LinkedHashSet<>();
        Deque<Slice> frontier = new ArrayDeque<>();
        frontier.push(scaffold);
        while (!frontier.isEmpty()) {
            for (Slice gate : frontier.pop().gates) {
                if (!gate.complete && prerequisites.add(gate)) {
                    frontier.push(gate);
                }
            }
        }
        for (java.util.Iterator<Long> it = slice.charges.iterator(); it.hasNext(); ) {
            long key = it.next();
            int baseline = baselineOf(key), peel = peelOf(key);
            boolean holdsPrerequisite = false;
            for (Slice prerequisite : prerequisites) {
                Integer held = prerequisite.peelByBand.get(baseline);
                if (held != null && held < peel) {
                    holdsPrerequisite = true;
                    break;
                }
            }
            if (!holdsPrerequisite) {
                continue;
            }
            it.remove();
            Band band = bands.get(baseline);
            band.outstanding.merge(peel, -1, Integer::sum);
            band.recomputeFloor();
        }
        return settle(floorsBefore, Collections.emptySet());
    }
}
