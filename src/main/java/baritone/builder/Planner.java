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
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.PriorityQueue;
import java.util.Set;

/**
 * The greedy planner of plan_pseudocode.txt: repeatedly place the nearest minimum-penalty work, deferring splitters
 * under the penalty regime (a 2-splitter waits until nothing better remains; a 3-splitter parks with a deadness
 * subscription and is woken by {@link Navmesh#commit}'s probes), and servicing abandoned components through the
 * promised-reunion schedule, highest-Y first so every return is a descent.
 * <p>
 * This is the v0 cut: placeability is gated by {@link SliceManager} (direct-touch dependencies, single bottom slice,
 * and the G-4 peel order - interiors drain before the ring that would seal them; the air-gap y-2 gate comes next)
 * plus a support-face frontier within the unlocked slices - a block registers as work once its slice is unlocked and
 * any of its six neighbours is solid, seeded when a slice unlocks (the completed slice below is the seed support) and
 * advanced by each placement. Floating parts (the scaffolder's job) are out of scope and fail loudly.
 */
public class Planner {

    /** One event of the finished plan. The player's position is implied by the preceding WALK_TO/RETURN_MANEUVER_TO. */
    public static final class PlanStep {

        public enum Type {
            /** Walk within the current component to {@link #pos} (a stance). */
            WALK_TO,
            /** Place a block at {@link #pos}, standing at the last walked-to stance; the player ends atop the block. */
            PLACE_AT,
            /** The §8.5 return maneuver: leave this component and descend onto the reunion cell {@link #pos}. */
            RETURN_MANEUVER_TO,
        }

        public final Type type;
        public final BetterBlockPos pos;

        PlanStep(Type type, BetterBlockPos pos) {
            this.type = type;
            this.pos = pos;
        }

        @Override
        public String toString() {
            return type + " " + pos;
        }
    }

    private final Navmesh navmesh;
    private final Set<BetterBlockPos> schematic;
    private final SliceManager sliceManager;
    private final Set<BetterBlockPos> registered = new LinkedHashSet<>(); // schematic blocks turned into Work (unlocked slices' support frontier)
    private final Set<BetterBlockPos> placed = new LinkedHashSet<>();
    // MAX-by-Y: returns must be serviced in decreasing Y so every fall is a descent (PLAN §8.5/§9.5). this queue is
    // only the schedule; the navmesh owns the promise marks, and stale entries are filtered lazily at poll below.
    private final PriorityQueue<BetterBlockPos> promisedReunionCells = new PriorityQueue<>(Comparator.comparingInt((BetterBlockPos p) -> p.y).reversed());
    private final List<PlanStep> plan = new ArrayList<>();
    // the player's superposition (Rule C-1) tracked by a representative: the most recent exact cell the player stood
    // on - easier than holding a handle into a slippery navmesh forest that itself changes constantly. any cell of the
    // component serves; the nearest-X queries just need a from-vertex.
    private BetterBlockPos playerSuperposition;

    public Planner(Navmesh navmesh, Set<BetterBlockPos> schematic, BetterBlockPos playerStart) {
        this.navmesh = navmesh;
        this.schematic = new LinkedHashSet<>(schematic);
        this.sliceManager = new SliceManager(this.schematic); // rejects air-gapped or multi-bottomed schematics
        this.playerSuperposition = playerStart;
        if (!navmesh.canStand(playerStart)) {
            throw new IllegalArgumentException("player start " + playerStart + " is not standable");
        }
    }

    public List<PlanStep> solve() {
        for (BetterBlockPos block : schematic) {
            if (navmesh.hasBlock(block)) {
                throw new IllegalArgumentException("schematic block " + block + " is already solid in the terrain");
            }
        }
        for (BetterBlockPos block : sliceManager.initiallyUnlockedBlocks()) {
            if (supportable(navmesh, block)) {
                register(block);
            }
        }
        while (true) {
            Navmesh.SubtreeSummary area = navmesh.lookupRootNodeSummary(playerSuperposition);
            if (area == null || !area.hasWork()) {
                // this area is topped out. service the highest owed return, or finish.
                if (!returnToNextPromise(area)) {
                    break;
                }
                continue;
            }
            int minPenalty = area.minPenalty;
            if (minPenalty > 1) {
                // Guarantee 1 (not_all_realThreeSplitters): while an area has work, it has a <=2-split work, and
                // <=2-split work sits at penalty <=1. a parked 3-splitter surfacing as the area MINIMUM therefore
                // means the deadness wake failed to downgrade it when its region died - fail at the first symptom.
                throw new IllegalStateException("area minimum penalty is " + minPenalty
                        + ": a parked splitter is the best remaining work, so a deadness wake was missed");
            }
            Work work = navmesh.nearestWork(playerSuperposition,
                    summary -> summary.hasWork() && summary.minPenalty == minPenalty);
            int surfaceCount = navmesh.imagineSurfaceCountIfPlacedAt(playerSuperposition, work.blockPos);
            if (surfaceCount >= 3) {
                // the dreaded 3-splitter: defer, never commit. park it with a deadness subscription on its blade;
                // a region dying beside it wakes it back to penalty 1 (Navmesh.fireDeadnessProbe).
                work.penalty += 2;
                if (work.subscribedBlade == null) { // a terminal resurface while still parked keeps its existing mark
                    navmesh.subscribeDeadness(work);
                }
                navmesh.propagateUpdatedAttachmentFrom(work);
                continue;
            }
            if (surfaceCount == 2 && work.penalty == 0) {
                // first sight of a 2-splitter: defer until all non-splitting work is done, then it commits as the min
                work.penalty++;
                navmesh.propagateUpdatedAttachmentFrom(work);
                continue;
            }
            plan.add(new PlanStep(PlanStep.Type.WALK_TO, work.playerStance));
            plan.add(new PlanStep(PlanStep.Type.PLACE_AT, work.blockPos));
            playerSuperposition = work.blockPos.up(); // the player always ends atop the placed block
            promisedReunionCells.addAll(navmesh.commit(work)); // schedule whatever reunions this placement now owes
            navmesh.unlockWork(playerSuperposition); // the stub is the only newly standable cell a placement creates
            placed.add(work.blockPos);
            // gates first: a completed slice unlocks its dependents, whose blocks over it are already supported
            for (BetterBlockPos unlocked : sliceManager.blockPlaced(work.blockPos)) {
                if (supportable(navmesh, unlocked)) {
                    register(unlocked);
                }
            }
            for (Face face : Face.VALUES) { // the placement is a new support face: admit newly placeable neighbours
                BetterBlockPos neighbor = work.blockPos.offset(face.toMC());
                if (schematic.contains(neighbor) && sliceManager.isUnlocked(neighbor)) {
                    register(neighbor);
                }
            }
        }
        if (placed.size() != schematic.size()) {
            Set<BetterBlockPos> remaining = new LinkedHashSet<>(schematic);
            remaining.removeAll(placed);
            throw new IllegalStateException("plan ended with " + remaining.size() + " blocks unplaced (floating, or gated beyond v0's reach): " + remaining);
        }
        return plan;
    }

    private void register(BetterBlockPos block) {
        if (registered.add(block)) {
            Work work = new Work(block);
            navmesh.registerNewlyUnlockedWork(work);
            // a peel advance can free work in a component the player is no longer on (PLAN §7.3.e's second unlock
            // case: the interior drain topped out with the player stranded above it, and the next ring out came
            // free). commit's repair only covers breakage from placements, so the reunion invariant must be restored
            // here, at the moment the foreign component gains its work: promise its imprinted stance and schedule it.
            // the max-Y queue then services it dead last - exactly §9.5's peel obligation keyed at the baseline's Y.
            if (work.playerStance != null && !navmesh.connected(work.playerStance, playerSuperposition)
                    && !navmesh.lookupRootNodeSummary(work.playerStance).hasReunionCell) {
                navmesh.promiseReunion(work.playerStance);
                promisedReunionCells.add(work.playerStance);
            }
        }
    }

    /**
     * Poll the reunion schedule down to the next live promise and emit the return: walk to the roof of the dead area,
     * so the ensuing maneuver is always a descent (a fall) onto the reunion cell, never an ascent (PLAN §8.5). The
     * roof walk is the sole consumer of {@link Navmesh.SubtreeSummary#maxY}, and its filter is existence-distributive
     * (a subtree hits the component max iff it contains a cell at that height), so nearestMatchingVertex can find it.
     * It uses {@link Navmesh#nearestStance} rather than nearestWork because the area is dead - there is no Work to
     * resolve down to, just a cell. Returns false when nothing is owed.
     */
    private boolean returnToNextPromise(Navmesh.SubtreeSummary area) {
        while (!promisedReunionCells.isEmpty()) {
            BetterBlockPos returnTo = promisedReunionCells.poll();
            if (!navmesh.isPromisedReunion(returnTo)) {
                continue; // stale: a later commit's repair deleted the mark
            }
            navmesh.unpromiseReunion(returnTo); // consuming (or discarding) either way; a re-split re-mints
            if (navmesh.connected(returnTo, playerSuperposition)) {
                continue; // moot: a bridge already reunited us with that component, no maneuver owed
            }
            if (area != null) {
                int roofY = area.maxY;
                BetterBlockPos roof = navmesh.nearestStance(playerSuperposition, summary -> summary.maxY == roofY);
                plan.add(new PlanStep(PlanStep.Type.WALK_TO, roof));
            }
            plan.add(new PlanStep(PlanStep.Type.RETURN_MANEUVER_TO, returnTo));
            playerSuperposition = returnTo;
            return true;
        }
        return false;
    }

    /** A block is placeable (v0) once any of its six neighbours is solid - something to place against. */
    static boolean supportable(Navmesh navmesh, BetterBlockPos block) {
        for (Face face : Face.VALUES) {
            if (navmesh.hasBlock(block.offset(face.toMC()))) {
                return true;
            }
        }
        return false;
    }
}
