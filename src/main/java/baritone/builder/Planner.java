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
import it.unimi.dsi.fastutil.longs.LongSet;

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
 * This is the v0 cut: placeability is gated by {@link SliceManager} (the G-1 dilated gate box, single bottom slice,
 * and the G-4 peel order - interiors drain before the ring that would seal them)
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
            LongSet severedSeeds = navmesh.commit(work);
            navmesh.unlockWork(playerSuperposition); // the stub is the only newly standable cell a placement creates
            placed.add(work.blockPos);
            // gates first: a completed slice unlocks its dependents, whose blocks over it are already supported
            for (SliceManager.Unlock freed : sliceManager.blockPlaced(work.blockPos)) {
                List<Work> registeredWorks = new ArrayList<>();
                for (BetterBlockPos block : freed.blocks) {
                    if (supportable(navmesh, block)) {
                        Work registeredWork = register(block);
                        if (registeredWork != null) {
                            registeredWorks.add(registeredWork);
                        }
                    }
                }
                handleUnlockedSlice(freed, registeredWorks);
            }
            for (Face face : Face.VALUES) { // the placement is a new support face: admit newly placeable neighbours
                BetterBlockPos neighbor = work.blockPos.offset(face.toMC());
                if (schematic.contains(neighbor) && sliceManager.isUnlocked(neighbor)) {
                    register(neighbor);
                }
            }
            // the reunion repair runs LAST, after this placement's registrations have imprinted their work: the
            // repair judges severed pieces by liveness, and a piece whose only work arrived via the loops above
            // (the neighbour advance imprints without minting a promise) must read workful - run earlier, the repair
            // would skip its mint, or worse, orphan-delete a promise the piece still needs.
            promisedReunionCells.addAll(navmesh.repairReunionPromises(work.blockPos, severedSeeds));
        }
        if (placed.size() != schematic.size()) {
            Set<BetterBlockPos> remaining = new LinkedHashSet<>(schematic);
            remaining.removeAll(placed);
            throw new IllegalStateException("plan ended with " + remaining.size() + " blocks unplaced (floating, or gated beyond v0's reach): " + remaining);
        }
        return plan;
    }

    private Work register(BetterBlockPos block) {
        if (!registered.add(block)) {
            return null;
        }
        Work work = new Work(block);
        navmesh.registerNewlyUnlockedWork(work);
        return work;
    }

    /**
     * PLAN §7.3.e's two unlock cases need opposite handling, so they arrive tagged. A slice freed by PROXIMITY - its
     * last gating slice just finished - sits one or two levels above the surface the player stands on, and its work
     * imprints right there; if none of it attaches to the player's component but every imprint landed in a component
     * already owed a return, the slice simply waits - the scheduled descent services that component's whole area,
     * this work included. If some of it attaches to neither (a cap whose only seed is an abandoned workless stub, or
     * an air-gapped/diagonal slice with no seed at all), reaching it needs transient scaffolding, which is not
     * implemented: fail at the unlock, by name. A slice freed by a PEEL ADVANCE - the deep drain above its baseline
     * finished - lies back down at that baseline, necessarily BELOW the player who just topped the interior out; it
     * is owed the §9.5 peel-unlock obligation, a reunion promise at its work (unless the player is still connected to
     * it, the one-course-sculpture case, where it is simply worked inline). A peel unlock at or above the player
     * would violate the peel invariant outright.
     */
    private void handleUnlockedSlice(SliceManager.Unlock freed, List<Work> registeredWorks) {
        List<Work> imprinted = new ArrayList<>();
        for (Work work : registeredWorks) {
            if (work.playerStance == null) {
                continue; // no stance yet: delivered by in-slice adjacency as its neighbours are placed
            }
            if (navmesh.connected(work.playerStance, playerSuperposition)) {
                return; // attached to the player's navmesh: worked inline, nothing owed
            }
            imprinted.add(work);
        }
        if (!freed.peelAdvanced) {
            boolean allPromised = !imprinted.isEmpty();
            // every single imprinted work must be reachable, *because* it has imprinted onto that specific stance: we
            // have decided to place it from exactly there. theoretically we could change our minds on the imprinted
            // stance, and in that world ANY one promised imprint would do (an entire slice is placeable from any one
            // of its blocks as a seed!) - but re-imprinting is not (yet) implemented, so ALL imprints must be promised.
            for (Work work : imprinted) {
                allPromised &= navmesh.lookupRootNodeSummary(work.playerStance).hasReunionCell;
            }
            if (!allPromised) {
                throw new IllegalStateException("TODO: proximity-unlocked slice " + freed.blocks
                        + " does not attach to the player's navmesh (too high up, or diagonal) - needs transient scaffolding");
            }
            return; // every imprint is in a promised component: delivered on its scheduled return
        }
        if (imprinted.isEmpty()) {
            throw new IllegalStateException("TODO: peel-unlocked slice " + freed.blocks
                    + " has no imprintable work at all - needs transient scaffolding");
        }
        for (Work work : imprinted) {
            if (navmesh.lookupRootNodeSummary(work.playerStance).hasReunionCell) {
                continue;
            }
            if (work.playerStance.y >= playerSuperposition.y) {
                throw new IllegalStateException("peel-order unlock freed work at " + work.playerStance
                        + " which is not below the player at " + playerSuperposition + " - the peel invariant is violated");
            }
            navmesh.promiseReunion(work.playerStance);
            promisedReunionCells.add(work.playerStance);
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
                if (returnTo.y > roof.y) {
                    // §8.5: returns are descents, full stop - the retired move is exactly this climb. a promise above
                    // every roof we can reach means the work needs stance scaffold, which v0 does not have: refuse
                    // rather than emit an unexecutable plan.
                    throw new IllegalStateException("return to " + returnTo + " from roof " + roof
                            + " would be an ascent - unreachable without scaffold");
                }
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
