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
 * advanced by each placement. A freed slice with no support face at all is pillar-scaffolded where the geometry is a
 * gap or diagonal ({@link #scaffoldOnto}); bridging to disconnected footholds stays out of scope and fails loudly.
 */
public class Planner {

    /** One event of the finished plan. The player's position is implied by the preceding WALK_TO/RETURN_MANEUVER_TO. */
    public static final class PlanStep {

        public enum Type {
            /** Walk within the current component to {@link #pos} (a stance). */
            WALK_TO,
            /** Place a block at {@link #pos}, standing at the last walked-to stance; the player ends atop the block. */
            PLACE_AT,
            /** Jump-place a transient scaffold block at {@link #pos}, the player's own feet; the player ends atop it. */
            PLACE_SCAFFOLD_AT,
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
            // the bottommost slice must rest directly on the terrain (PLAN lim-margin: "the bottommost schematic block
            // sitting directly on the grass"). SliceManager's single-bottom check is terrain-blind - it only sees that
            // no *schematic* block gates this slice - so a slice floating one or more blocks above the floor still
            // passes it. Here, with the navmesh in hand, we reject it: a vertical gap between the ground and the first
            // course needs a structural scaffold column to reach the ground, which v0 does not have.
            if (!supportable(navmesh, block)) {
                throw new IllegalArgumentException("the bottommost slice does not rest on the terrain: " + block
                        + " has no solid face to place against at the start (floating above the floor; the gap down to"
                        + " the ground needs structural scaffolding, which v0 does not have)");
            }
            register(block);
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
            if (work.scaffold && navmesh.hasBlock(work.blockPos.up().up())) {
                // a committed scaffold's landing cell has been capped, so placing it would strand the player. This
                // should be impossible now that every scaffold is a slice on some slice's critical path: nothing an
                // independent slice builds may cap the maneuver cells, which stay clear until the slice the pillar
                // serves is done. Fail loudly rather than silently skip - if this fires, that invariant has a hole.
                throw new IllegalStateException("committed scaffold at " + work.blockPos + " has its landing capped by a"
                        + " block at " + work.blockPos.up().up() + " - the pillar was stranded, which should be impossible");
            }
            // scaffold pillar cells are fully-fledged works and run the SAME splitter gauntlet as schematic blocks -
            // there is one path for placing anything. A scaffold that would strand the player is a 2-splitter and
            // defers exactly like a prong tip (so a pillar's cells spread out into the combManyProngs schedule rather
            // than being rammed in immediately, which is what a bypass here would do - and a bypass could also ram in a
            // 3-splitter, violating the no-forced-3-split guarantee).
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
            plan.add(new PlanStep(work.scaffold ? PlanStep.Type.PLACE_SCAFFOLD_AT : PlanStep.Type.PLACE_AT, work.blockPos));
            playerSuperposition = work.blockPos.up(); // the player always ends atop the placed (or scaffold) block
            LongSet severedSeeds = navmesh.commit(work);
            navmesh.unlockWork(playerSuperposition); // the stub is the only newly standable cell a placement creates
            if (!work.scaffold) {
                placed.add(work.blockPos);
            }
            // gates first: completing this cell's slice unlocks its dependents, whose blocks over it are now supported.
            // scaffold cells are slices too (addScaffold), so this one uniform call drives blockPlaced for a scaffold
            // placement exactly as for a schematic one, and completing a schematic block here releases the scaffold
            // pillars gated on it (the open-sky protection - a pillar cannot climb through a pending block's airspace).
            admitUnlocks(sliceManager.blockPlaced(work.blockPos));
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
        return register(block, false);
    }

    /**
     * Turn a schematic block into imprinted/parked {@link Work}. {@code forceImprint} is set only for a peel-order
     * unlock, whose work is genuinely below the player and must imprint on its dead stance now so a reunion is minted
     * there; everywhere else a work with no live or promised stance parks and waits for adjacency, rather than welding
     * itself to a foreign scaffold pillar owed no return ({@link Navmesh#registerNewlyUnlockedWork}).
     */
    private Work register(BetterBlockPos block, boolean forceImprint) {
        if (!registered.add(block)) {
            return null;
        }
        Work work = new Work(block);
        navmesh.registerNewlyUnlockedWork(work, playerSuperposition, forceImprint);
        return work;
    }

    /**
     * Turn each newly unlocked slice into work. A scaffold slice ({@link SliceManager#addScaffold}) mints its transient
     * scaffold {@link Work} - a one-cell slice, enlivened now that nothing in its open-sky gate box is left to place. A
     * schematic slice registers its blocks against the support frontier and runs §7.3.e's proximity/peel handling.
     * Shared by the post-placement unlock sweep and {@link #scaffoldOnto}'s freshly inserted scaffold cells.
     */
    private void admitUnlocks(List<SliceManager.Unlock> unlocks) {
        for (SliceManager.Unlock freed : unlocks) {
            if (freed.scaffold) {
                for (BetterBlockPos cell : freed.blocks) {
                    navmesh.registerNewlyUnlockedWork(new Work(cell, true), playerSuperposition, true);
                }
                continue;
            }
            handleUnlockedSlice(freed);
        }
    }

    /**
     * Decide how a newly unlocked schematic slice is actually placed - PLAN §7.3.e. Two cases arrive tagged.
     * <p>
     * A slice freed by PROXIMITY (its last gating slice just finished) sits one or two levels above the surface. We ask
     * whether we can ACTUALLY unlock it now: does any of its blocks have a standable stance that is either connected to
     * the player's component or in one already owed a reunion? If so, enliven it - the reachable block imprints and the
     * 4-connected rest parks for in-slice adjacency (a promised imprint is delivered on its scheduled return). If NOT,
     * we cannot place it yet, and we decide that up front rather than enlivening it only to reach it some other way and
     * orphan our pillar: we pillar up to it ({@link #scaffoldOnto}) and re-lock it behind the pillar's top cell
     * ({@link SliceManager#dependSliceOnScaffold}), so it is reached only via that pillar and re-unlocks when the
     * pillar lands. What offers no pillar from a reachable base (a corner-diagonal seed, a disconnected foothold - the
     * bridging problem) fails loudly.
     * <p>
     * A slice freed by a PEEL ADVANCE (the deep drain above its baseline finished) lies back down at that baseline,
     * never above the player who just topped the interior out - level with the player's feet in the flattest case,
     * where the interior tip and the boundary's support top out on the same course; it is owed the §9.5 peel-unlock
     * obligation, a reunion promise at its work (unless the player is still connected to it, the one-course-sculpture
     * case, worked inline). A peel unlock above the player would violate the peel invariant outright: a return never
     * ascends.
     */
    private void handleUnlockedSlice(SliceManager.Unlock freed) {
        if (freed.peelAdvanced) {
            handlePeelUnlock(freed);
            return;
        }
        for (BetterBlockPos block : freed.blocks) {
            if (hasReachableStance(block)) {
                registerSliceBlocks(freed); // enliven: the reachable block imprints, the 4-connected rest parks
                return;
            }
        }
        // no block touches the player's component or one owed a reunion: we cannot ACTUALLY unlock this slice. commit
        // now to a pillar up to it, and keep it locked behind the pillar's top cell - it will re-unlock, imprintable,
        // when that scaffold is placed. deciding here (never enlivening first) is what keeps the pillar from being
        // orphaned by the slice getting reached another way.
        BetterBlockPos topScaffold = scaffoldOnto(freed);
        sliceManager.dependSliceOnScaffold(freed.blocks.get(0), topScaffold);
    }

    /** Register every supportable block of a proximity slice we have decided we can actually unlock now (forceImprint off). */
    private void registerSliceBlocks(SliceManager.Unlock freed) {
        for (BetterBlockPos block : freed.blocks) {
            if (supportable(navmesh, block)) {
                register(block, false);
            }
        }
    }

    /**
     * The peel-unlock obligation (PLAN §9.5): the slice is below the player, reached on a scheduled descent, so its
     * work dead-imprints now (forceImprint) and every piece not already owed a reunion is promised one - a re-imprint
     * is not implemented, so each imprint must be promised. The player-connected one-course-sculpture case is inline.
     */
    private void handlePeelUnlock(SliceManager.Unlock freed) {
        List<Work> registeredWorks = new ArrayList<>();
        for (BetterBlockPos block : freed.blocks) {
            if (supportable(navmesh, block)) {
                Work work = register(block, true);
                if (work != null) {
                    registeredWorks.add(work);
                }
            }
        }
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
        if (imprinted.isEmpty()) {
            throw new IllegalStateException("TODO: peel-unlocked slice " + freed.blocks
                    + " has no imprintable work at all - needs transient scaffolding");
        }
        for (Work work : imprinted) {
            if (navmesh.lookupRootNodeSummary(work.playerStance).hasReunionCell) {
                continue;
            }
            if (work.playerStance.y > playerSuperposition.y) {
                throw new IllegalStateException("peel-order unlock freed work at " + work.playerStance
                        + " which is above the player at " + playerSuperposition + " - the peel invariant is violated");
            }
            navmesh.promiseReunion(work.playerStance);
            promisedReunionCells.add(work.playerStance);
        }
    }

    /**
     * Decide the transient pillar that reaches a slice we cannot otherwise unlock, and insert it. We pillar only from a
     * base the player can actually get to: a gap straight below (one scaffold, the work jump-placed from atop it), or a
     * face-lateral diagonal one or two below (a one- or two-tall pillar, sneak-placed from atop). Every candidate is
     * ranked by {@link #pillarScore}, and the most reachable base wins; a base neither in the player's component nor in
     * one owed a reunion scores 0 and is no use - {@code bestScore} starts at 0, so a pillar is chosen only with a
     * strictly reachable base, and when none exists we fail loudly (a corner-diagonal seed or disconnected foothold is
     * the bridging problem, out of v0's scope). The cells are inserted bottom-up as their own scaffold slices, so an
     * upper cell gates on the one below and the pillar builds from the reachable base up. Returns the pillar's TOP
     * cell: the caller re-locks the slice to depend on it, so the slice is placed only once the pillar is in.
     */
    private BetterBlockPos scaffoldOnto(SliceManager.Unlock freed) {
        BetterBlockPos[] bestPillar = null;
        int bestScore = 0; // a dead base (score 0) is no use: demand a strictly reachable one (player = 2, reunion = 1)
        for (BetterBlockPos block : freed.blocks) {
            // straight below, one air between: one scaffold in the gap, and the work is jump-placed from atop it
            BetterBlockPos[] gap = {block.down()};
            int s = pillarScore(block.down().down(), gap);
            if (s > bestScore) {
                bestScore = s;
                bestPillar = gap;
            }
            for (Face face : Face.HORIZONTALS) {
                BetterBlockPos beside = block.offset(face.toMC());
                // face-lateral diagonal one below: a single scaffold beside the work, sneak-placed from atop it
                BetterBlockPos[] d1 = {beside};
                if ((s = pillarScore(beside.down(), d1)) > bestScore) {
                    bestScore = s;
                    bestPillar = d1;
                }
                // face-lateral diagonal two below: pillar two, the same sneak-place from atop
                BetterBlockPos[] d2 = {beside.down(), beside};
                if ((s = pillarScore(beside.down().down(), d2)) > bestScore) {
                    bestScore = s;
                    bestPillar = d2;
                }
            }
        }
        if (bestPillar == null) {
            throw new IllegalStateException("TODO: proximity-unlocked slice " + freed.blocks
                    + " offers no gap/diagonal pillar from a reachable base - needs transient (bridging) scaffolding");
        }
        // insert each pillar cell (bottom-up, so an upper cell sees the one below as a gate) as its own scaffold slice.
        // each becomes work the moment nothing in its open-sky gate box is left to place, after which the greedy places
        // it (jump-placed once the cell below is solid). the slice itself is re-locked onto the top cell by the caller.
        for (BetterBlockPos cell : bestPillar) {
            admitUnlocks(sliceManager.addScaffold(cell));
        }
        return bestPillar[bestPillar.length - 1];
    }

    /**
     * Rank a candidate pillar by how reachable its base cell is, the §7.3.e heuristic: prefer to pillar from where the
     * player can walk right now (2), else from a component already owed a reunion so the scheduled return services it
     * (1), else a dead component we would only orphan the scaffold in (0). {@code -1} means geometrically impossible -
     * no solid support, a pillar cell that is not clear air (never rise through a pending schematic cell), or a base
     * the player could not even stand on to jump-place. Picking the reachable base is what stops the pillar being
     * planted on an abandoned tower the player has already returned away from.
     */
    private int pillarScore(BetterBlockPos support, BetterBlockPos[] pillar) {
        if (!navmesh.hasBlock(support)) {
            return -1;
        }
        for (BetterBlockPos cell : pillar) {
            if (navmesh.hasBlock(cell) || schematic.contains(cell)) {
                return -1;
            }
        }
        BetterBlockPos base = pillar[0];
        if (!navmesh.canStand(base)) {
            return -1;
        }
        return stanceReach(base);
    }

    /**
     * How reachable a standable cell is: 2 if it is in the player's component right now, 1 if its component is already
     * owed a reunion (a scheduled return will service it), 0 otherwise (dead and unpromised).
     */
    private int stanceReach(BetterBlockPos stance) {
        if (navmesh.connected(stance, playerSuperposition)) {
            return 2;
        }
        Navmesh.SubtreeSummary summary = navmesh.lookupRootNodeSummary(stance);
        return summary != null && summary.hasReunionCell ? 1 : 0;
    }

    /**
     * True if this block can be placed right now from a stance the player can actually reach - standable and either
     * connected to the player's component or in one owed a reunion. This is the test for whether a proximity-unlocked
     * slice can be ACTUALLY unlocked (any one of its blocks reachable seeds the rest by in-slice adjacency); if no
     * block passes, the slice must be pillared up to instead ({@link #scaffoldOnto}).
     */
    private boolean hasReachableStance(BetterBlockPos block) {
        for (BetterBlockPos stance : new Work(block).potentialStances()) {
            if (navmesh.canStand(stance) && stanceReach(stance) > 0) {
                return true;
            }
        }
        return false;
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
