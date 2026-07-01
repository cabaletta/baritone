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
import it.unimi.dsi.fastutil.longs.LongOpenHashSet;
import it.unimi.dsi.fastutil.longs.LongSet;

import java.util.ArrayList;
import java.util.BitSet;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.OptionalInt;
import java.util.OptionalLong;
import java.util.function.Consumer;
import java.util.function.Predicate;

/**
 * The navigable surface: a ConnGraph over the player positions ({@link #canStand stances}) reachable on the current
 * build, wrapped with everything Baritone 2's greedy planner needs on top - the {@link Work} placeable from each stance,
 * their penalties, and the deadness listeners. Connectivity, the Euler-tour augmentation, and the physics all live here;
 * the physics section stays deliberately free of any Work/penalty concept so it remains as auditable as a standalone core.
 */
public class Navmesh {

    private final CuboidBounds bounds;

    private final BitSet blocks;

    private final ConnGraph connGraph;

    private final Map<Long, List<Work>> worksByStance = new HashMap<>(); // works whose chosen stance is this key; drives the summary

    private final Map<Long, List<Work>> pendingByStance = new HashMap<>(); // unlocked, not-yet-on-mesh works, listed under each of their potential stances

    private final Map<Long, Work> listenerByBlade = new HashMap<>(); // parked splitters' deadness subscriptions, keyed by the BLADE cell that carries the mark (one work per blade: the frozen zone keeps blades distinct)

    public Navmesh(int x, int y, int z) {
        this.bounds = new CuboidBounds(x, y, z);
        this.blocks = new BitSet(bounds.volume());
        this.connGraph = new ConnGraph(AUGMENTATION);
    }

    // ==================== the Euler-tour augmentation ====================

    /**
     * What each stance contributes to its Euler-tour subtree. {@link #surfaceSize} is additive (a headcount of stances);
     * {@link #maxY} and {@link #minPenalty} are idempotent aggregates over the work at the subtree's stances, and
     * {@link #anyDeadnessListener} ORs the subscription marks carried by the subtree's blade cells
     * ({@link #subscribeDeadness}) - it is a property of the cell, not of the work imprinted there.
     */
    public static final class SubtreeSummary {

        public final int surfaceSize;
        public final int maxY;
        public final Integer minPenalty; // null when there is no work
        public final boolean anyDeadnessListener;

        public SubtreeSummary(int surfaceSize, int maxY, Integer minPenalty, boolean anyDeadnessListener) {
            this.surfaceSize = surfaceSize;
            this.maxY = maxY;
            this.minPenalty = minPenalty;
            this.anyDeadnessListener = anyDeadnessListener;
        }

        public boolean hasWork() {
            return minPenalty != null;
        }

        @Override
        public boolean equals(Object o) { // used by RedBlackNode to skip re-augmenting unchanged attachments
            if (this == o) {
                return true;
            }
            if (!(o instanceof SubtreeSummary)) {
                return false;
            }
            SubtreeSummary that = (SubtreeSummary) o;
            return surfaceSize == that.surfaceSize
                    && maxY == that.maxY
                    && anyDeadnessListener == that.anyDeadnessListener
                    && (minPenalty == null ? that.minPenalty == null : minPenalty.equals(that.minPenalty));
        }

        @Override
        public int hashCode() {
            int result = surfaceSize;
            result = 31 * result + maxY;
            result = 31 * result + (minPenalty == null ? 0 : minPenalty);
            result = 31 * result + (anyDeadnessListener ? 1 : 0);
            return result;
        }
    }

    private static final Augmentation AUGMENTATION = new Augmentation() {
        @Override
        public Object combine(Object value1, Object value2) {
            SubtreeSummary a = (SubtreeSummary) value1;
            SubtreeSummary b = (SubtreeSummary) value2;
            return new SubtreeSummary(
                    a.surfaceSize + b.surfaceSize,
                    Math.max(a.maxY, b.maxY),
                    nullableMin(a.minPenalty, b.minPenalty),
                    a.anyDeadnessListener || b.anyDeadnessListener);
        }

        @Override
        public Object ancillaryVisitAugmentation(Object fullAugmentation) {
            // visible at EVERY tour visit so nearestMatchingVertex can find the idempotent flags; the additive
            // surfaceSize drops to its identity (0) so it is still only counted once, at the canonical visit.
            SubtreeSummary s = (SubtreeSummary) fullAugmentation;
            return new SubtreeSummary(0, s.maxY, s.minPenalty, s.anyDeadnessListener);
        }
    };

    private SubtreeSummary vertexAugmentation(BetterBlockPos stance) {
        return summarize(stance, worksByStance.get(stance.toLong()), listenerByBlade.containsKey(stance.toLong()));
    }

    /** Fold the works at a stance into its summary through {@link #AUGMENTATION}, so the reduction lives in exactly one place. */
    private static SubtreeSummary summarize(BetterBlockPos stance, List<Work> works, boolean bladeMark) {
        SubtreeSummary summary = new SubtreeSummary(1, stance.y, null, bladeMark); // the bare cell: one surface cell, plus the blade mark if a subscribed splitter's blade sits here
        if (works != null) {
            for (Work work : works) {
                summary = (SubtreeSummary) AUGMENTATION.combine(summary, workContribution(work, stance.y));
            }
        }
        return summary;
    }

    /**
     * One work's contribution to its stance's summary: no surface cell of its own (the stance counted that), just its
     * work-fields. The deadness mark is not among them - it rides the work's blade cell, not its stance
     * ({@link #subscribeDeadness}).
     */
    private static SubtreeSummary workContribution(Work work, int y) {
        return new SubtreeSummary(0, y, work.penalty, false);
    }

    private static Integer nullableMin(Integer a, Integer b) {
        if (a == null) {
            return b;
        }
        if (b == null) {
            return a;
        }
        return Math.min(a, b);
    }

    // ==================== physics / topology (no Work concept below this line) ====================

    /**
     * Flip a block, then update the graph in three phases so a caller can observe the surface while it is fragmented:
     * (1) recompute standability for the affected stances, (2) remove every move that no longer exists, (3) [callback],
     * (4) add every move that now exists. The callback fires after the cut but before the reconnect - the only moment the
     * severed pieces are actually disjoint.
     */
    private void setBlock(BetterBlockPos where, boolean solid, Consumer<LongSet> betweenCutAndReconnect) {
        if (hasBlock(where) == solid) {
            return; // already the case
        }
        blocks.set(bounds.toIndex(where.x, where.y, where.z), solid);
        // changing `where` can flip standability at the columns one above, level with, and one below it
        for (int dy = -1; dy <= 1; dy++) {
            refreshVertexAugmentation(where.up(dy));
        }
        // phase 1: cut every move that should no longer exist, remembering the surviving endpoint of each severed edge
        LongSet severedNeighbors = new LongOpenHashSet();
        for (int dy = -2; dy <= 1; dy++) {
            cutStaleMoves(where.up(dy), severedNeighbors);
        }
        if (betweenCutAndReconnect != null) {
            betweenCutAndReconnect.accept(severedNeighbors);
        }
        // phase 2: reconnect every move that should now exist
        for (int dy = -2; dy <= 1; dy++) {
            addNewMoves(where.up(dy));
        }
    }

    private boolean canStand(BetterBlockPos where) {
        return hasBlock(where.down()) && !hasBlock(where) && !hasBlock(where.up());
    }

    private void cutStaleMoves(BetterBlockPos feet, LongSet severedNeighbors) {
        boolean standable = canStand(feet);
        for (int[] move : MOVES) {
            BetterBlockPos dest = new BetterBlockPos(feet.x + move[0], feet.y + move[1], feet.z + move[2]);
            if (moveAllowed(feet, dest, move, standable)) {
                continue;
            }
            if (connGraph.removeEdge(feet.toLong(), dest.toLong())) {
                // record whichever endpoint survives as a standing cell - the blade itself is gone, so a probe fires from its neighbour
                if (canStand(feet)) {
                    severedNeighbors.add(feet.toLong());
                }
                if (canStand(dest)) {
                    severedNeighbors.add(dest.toLong());
                }
            }
        }
    }

    private void addNewMoves(BetterBlockPos feet) {
        boolean standable = canStand(feet);
        for (int[] move : MOVES) {
            BetterBlockPos dest = new BetterBlockPos(feet.x + move[0], feet.y + move[1], feet.z + move[2]);
            if (moveAllowed(feet, dest, move, standable)) {
                connGraph.addEdge(feet.toLong(), dest.toLong());
            }
        }
    }

    private boolean moveAllowed(BetterBlockPos feet, BetterBlockPos dest, int[] move, boolean feetStandable) {
        if (!feetStandable || !canStand(dest)) {
            return false;
        }
        if (move[1] == -1 && hasBlock(dest.up(2))) {
            return false; // descending moves the head down through one extra block, so the destination must be 3 tall
        }
        if (move[1] == 1 && hasBlock(feet.up(2))) {
            return false; // ascending needs the same extra clearance, above the starting stance
        }
        return true;
    }

    private void refreshVertexAugmentation(BetterBlockPos stance) {
        if (canStand(stance)) {
            connGraph.setVertexAugmentation(stance.toLong(), vertexAugmentation(stance));
        } else {
            connGraph.removeVertexAugmentation(stance.toLong());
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

    // ==================== test-only manual mutation ====================

    // The planner drives all real topology through commit(Work); nothing else should flip a block directly. These exist
    // only so tests can hand-build geometry. Package-private fences them off from other modules - but the planner shares
    // this package, so the testOnly name is what actually warns an in-package reader off the dumb path.
    void testOnlyManualPlace(BetterBlockPos where) {
        setBlock(where, true, null);
    }

    void testOnlyManualPlace(int x, int y, int z) {
        testOnlyManualPlace(new BetterBlockPos(x, y, z));
    }

    void testOnlyManualRemove(BetterBlockPos where) {
        setBlock(where, false, null);
    }

    void testOnlyManualRemove(int x, int y, int z) {
        testOnlyManualRemove(new BetterBlockPos(x, y, z));
    }

    void testOnlyImprint(Work work, BetterBlockPos stance) {
        if (!work.potentialStances().contains(stance)) {
            throw new IllegalArgumentException("test tried to imprint " + work.blockPos + " on impossible stance " + stance);
        }
        if (!canStand(stance)) {
            throw new IllegalArgumentException("test tried to imprint " + work.blockPos + " on non-standable stance " + stance);
        }
        imprint(work, stance);
    }

    void testOnlyRemoveImprintedWorksAt(BetterBlockPos blockPos) {
        removeImprintedWorksAt(blockPos);
    }

    public OptionalInt surfaceSize(BetterBlockPos pos) {
        SubtreeSummary summary = lookupRootNodeSummary(pos);
        return summary == null ? OptionalInt.empty() : OptionalInt.of(summary.surfaceSize);
    }

    public int requireSurfaceSize(int x, int y, int z) {
        return surfaceSize(new BetterBlockPos(x, y, z)).getAsInt();
    }

    // ==================== planner surface ====================

    public SubtreeSummary lookupRootNodeSummary(BetterBlockPos pos) {
        return (SubtreeSummary) connGraph.getComponentAugmentation(pos.toLong());
    }

    /**
     * The nearest stance (player position) reachable from {@code from} whose subtree summary satisfies {@code filter},
     * or null if none. A thin wrapper over {@link ConnGraph#nearestMatchingVertex}: {@code filter} must be existence-
     * distributive (that method's combined-augmentation contract) or it throws. Used by the return maneuver to find the
     * highest cell of a now-dead area, where there is no Work to resolve down to.
     */
    public BetterBlockPos nearestStance(BetterBlockPos from, Predicate<SubtreeSummary> filter) {
        OptionalLong stance = connGraph.nearestMatchingVertex(from.toLong(), o -> filter.test((SubtreeSummary) o));
        return stance.isPresent() ? BetterBlockPos.fromLong(stance.getAsLong()) : null;
    }

    /**
     * The nearest work reachable from {@code from} whose contribution satisfies {@code filter}, over the work-fields
     * published at stances (penalty and the like - the deadness mark is not one of them; it resolves through
     * {@link #nearestSubscriber}). {@link #nearestStance} finds the closest matching stance; because a stance can host
     * several works, we then pick the one there that actually carries the matched property. For any existence-
     * distributive filter (the class nearestStance already requires) such a witness must exist, so the trailing throw is
     * unreachable in correct use.
     */
    public Work nearestWork(BetterBlockPos from, Predicate<SubtreeSummary> filter) {
        BetterBlockPos stancePos = nearestStance(from, filter);
        if (stancePos == null) {
            return null;
        }
        List<Work> works = worksByStance.get(stancePos.toLong());
        if (works != null) {
            for (Work work : works) {
                if (filter.test(summarize(stancePos, java.util.Collections.singletonList(work), false))) {
                    return work;
                }
            }
        }
        throw new IllegalStateException("nearestMatchingVertex matched stance " + stancePos + " but no single work there satisfied the filter");
    }

    /** Re-publish a work's stance summary after its penalty changed (no block moved). */
    public void propagateUpdatedAttachmentFrom(Work work) {
        refreshVertexAugmentation(work.playerStance);
    }

    /**
     * Park a splitter's deadness subscription: mark the tour visits of its BLADE - the standing cell its own placement
     * would sever, i.e. the gate joining the regions it would strand - so a probe walking a freshly-dead region meets the
     * mark at that region's own boundary, ahead of any other subscriber (the proof's receiver: {@code downgrade_woken}
     * orders the tour by blade positions). The work's stance is the wrong home for the mark: it carries the penalty key,
     * but nothing ties it to the dying region - it can land in a different post-cut fragment, where no probe can walk to
     * it. The blade key is unique (two works sharing a blade would violate the frozen zone) and a parked work's blade
     * never re-seats (candidate standability depends only on its own column, which the frozen zone locks while it is
     * pending), so the mark is seated exactly once, here.
     */
    public void subscribeDeadness(Work work) {
        if (work.subscribedBlade != null) {
            throw new IllegalStateException("work at " + work.blockPos + " is already subscribed at blade " + work.subscribedBlade);
        }
        BetterBlockPos blade = bladeCell(work.blockPos);
        if (blade == null) {
            throw new IllegalStateException("subscribing work at " + work.blockPos + " whose placement severs nothing - it cannot be a splitter");
        }
        Work prior = listenerByBlade.putIfAbsent(blade.toLong(), work);
        if (prior != null) {
            throw new IllegalStateException("blade " + blade + " already carries the subscription of the work at " + prior.blockPos);
        }
        work.subscribedBlade = blade;
        refreshVertexAugmentation(blade);
    }

    /** Consume a deadness subscription - a fired wake, or the work being committed: clear its blade mark. */
    public void unsubscribeDeadness(Work work) {
        if (work.subscribedBlade == null) {
            return;
        }
        listenerByBlade.remove(work.subscribedBlade.toLong());
        refreshVertexAugmentation(work.subscribedBlade);
        work.subscribedBlade = null;
    }

    /** The subscribed splitter whose blade mark is tour-nearest to {@code from}, or null if its piece carries none. */
    public Work nearestSubscriber(BetterBlockPos from) {
        BetterBlockPos blade = nearestStance(from, summary -> summary.anyDeadnessListener);
        if (blade == null) {
            return null;
        }
        Work subscriber = listenerByBlade.get(blade.toLong());
        if (subscriber == null) {
            throw new IllegalStateException("deadness mark at " + blade + " with no subscription behind it");
        }
        return subscriber;
    }

    /**
     * Commit a placement. Both downgrade mechanisms fire while the surface is still fragmented - after the cut, before
     * block.up() reconnects:
     * <ul>
     * <li>the &le;4 CUT probes, from the severed neighbours: wake a 3-splitter that lost a prong to the cut;
     * <li>one STANCE probe, from the pre-placement stance: wake a parked 3-splitter whose last live work was this one.
     * </ul>
     * The stance probe fires from {@code work.playerStance}, never from the freshly-wired {@code block.up()} (which could
     * reach blindly into a separate navmesh we just bridged onto). For a side-place, playerStance is a surviving perch,
     * so this is a real probe. For a jump-place, playerStance IS the block cell - the blade we just removed - so the
     * probe harmlessly finds nothing, and the cut probes above carry the work-completion wake. The 3-splitters proof
     * relies on exactly this: downgrade_woken's blade==stance branch (placement_trichotomy) is covered by a cut probe.
     * The receivers these probes walk to are the subscribed splitters' BLADE marks ({@link #subscribeDeadness}).
     */
    public void commit(Work work) {
        unsubscribeDeadness(work); // a terminally-surfaced subscriber: its own mark must not catch this commit's probes
        setBlock(work.blockPos, true, severedNeighbors -> {
            for (long neighbor : severedNeighbors) {
                fireDeadnessProbe(BetterBlockPos.fromLong(neighbor));
            }
            fireDeadnessProbe(work.playerStance);
        });
        consume(work);
    }

    private void fireDeadnessProbe(BetterBlockPos from) {
        Work dreaded = nearestSubscriber(from);
        if (dreaded != null) {
            dreaded.penalty = 1; // not 0: still probably a splitter, but worth another genuine look
            unsubscribeDeadness(dreaded);
            propagateUpdatedAttachmentFrom(dreaded); // the penalty rides the stance summary
        }
    }

    private void consume(Work work) {
        if (work.playerStance == null) {
            return;
        }
        List<Work> works = worksByStance.get(work.playerStance.toLong());
        if (works != null) {
            works.remove(work);
            if (works.isEmpty()) {
                worksByStance.remove(work.playerStance.toLong());
            }
        }
        refreshVertexAugmentation(work.playerStance);
    }

    /** A stance just became standable: imprint any pending work that can be placed from it. */
    public void unlockWork(BetterBlockPos stance) {
        List<Work> pending = pendingByStance.get(stance.toLong());
        if (pending == null) {
            return;
        }
        for (Work work : new ArrayList<>(pending)) {
            if (work.playerStance == null) {
                imprint(work, stance);
            }
        }
    }

    /** Register newly unlocked work: imprint immediately if any potential stance is already standable, else park it. */
    public void registerNewlyUnlockedWork(Work work) {
        for (BetterBlockPos stance : work.potentialStances()) {
            if (canStand(stance)) {
                imprint(work, stance);
                return;
            }
        }
        for (BetterBlockPos stance : work.potentialStances()) {
            pendingByStance.computeIfAbsent(stance.toLong(), k -> new ArrayList<>()).add(work);
        }
    }

    private void imprint(Work work, BetterBlockPos stance) {
        work.playerStance = stance;
        worksByStance.computeIfAbsent(stance.toLong(), k -> new ArrayList<>()).add(work);
        for (BetterBlockPos other : work.potentialStances()) { // drop it from every pending key it was parked under
            List<Work> parked = pendingByStance.get(other.toLong());
            if (parked != null) {
                parked.remove(work);
                if (parked.isEmpty()) {
                    pendingByStance.remove(other.toLong());
                }
            }
        }
        refreshVertexAugmentation(stance);
    }

    private static final class RemovedWorks {
        final long stanceKey;
        final BetterBlockPos stance;
        final List<Work> originalWorks;

        RemovedWorks(long stanceKey, BetterBlockPos stance, List<Work> originalWorks) {
            this.stanceKey = stanceKey;
            this.stance = stance;
            this.originalWorks = originalWorks;
        }
    }

    private List<RemovedWorks> removeImprintedWorksAt(BetterBlockPos blockPos) {
        List<RemovedWorks> removed = new ArrayList<>();
        for (Map.Entry<Long, List<Work>> entry : new ArrayList<>(worksByStance.entrySet())) {
            List<Work> original = entry.getValue();
            List<Work> kept = new ArrayList<>(original.size());
            boolean removedAny = false;
            for (Work work : original) {
                if (work.blockPos.equals(blockPos)) {
                    removedAny = true;
                } else {
                    kept.add(work);
                }
            }
            if (removedAny) {
                long stanceKey = entry.getKey();
                BetterBlockPos stance = BetterBlockPos.fromLong(stanceKey);
                removed.add(new RemovedWorks(stanceKey, stance, original));
                if (kept.isEmpty()) {
                    worksByStance.remove(stanceKey);
                } else {
                    worksByStance.put(stanceKey, kept);
                }
                refreshVertexAugmentation(stance);
            }
        }
        return removed;
    }

    private void restoreImprintedWorks(List<RemovedWorks> removed) {
        for (RemovedWorks snapshot : removed) {
            worksByStance.put(snapshot.stanceKey, snapshot.originalWorks);
            refreshVertexAugmentation(snapshot.stance);
        }
    }

    /**
     * Speculatively evaluate placing at {@code placeAt} while the player stands in {@code playerPos}'s component, without
     * committing: place the block, measure how the surface fragments around the blade, then roll the placement back.
     * Because the speculative place passes no probe callback it has no side effects for the rollback to miss.
     */
    public SplitSummary imagineIfIPlacedAt(BetterBlockPos playerPos, BetterBlockPos placeAt) {
        BetterBlockPos blade = bladeCell(placeAt);
        boolean bladeInPlayerComponent = blade != null && connGraph.connected(blade.toLong(), playerPos.toLong());
        List<RemovedWorks> removedCompletedWorks = removeImprintedWorksAt(placeAt);

        // seed the prongs from the ACTUAL severed edges (the surviving endpoint of each), captured during the simulated
        // place - robust to where the cut lands, including clearance cuts down at the blade's own upward moves
        LongSet seeds = new LongOpenHashSet();
        boolean placed = !hasBlock(placeAt); // only roll back a mutation we actually made (imagining an already-solid cell is a no-op)
        try {
            setBlock(placeAt, true, severed -> seeds.addAll(severed));
            BetterBlockPos playerEnds = placeAt.up();

            int surfaceCount;
            BetterBlockPos reunionCell = null;
            List<BetterBlockPos> lowerSplitReunionCells = new ArrayList<>();
            if (!bladeInPlayerComponent) {
                // the player's own surface is untouched; any fragmentation is down in a disjoint mesh the player is not on
                surfaceCount = 1;
                List<BetterBlockPos> pieces = distinctComponentReps(seeds); // ehhhhh
                // do we need a new augmentaiton for "has a reunion cell"?
                if (pieces.size() >= 2) { //ehhhhhhhhh
                    lowerSplitReunionCells.addAll(pieces); //ehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh i doubt this is correct...
                }
            } else {
                // the placement splits the player's own component; count the prongs that still hold work or the player
                seeds.add(playerEnds.toLong());
                List<BetterBlockPos> prongs = distinctComponentReps(seeds);
                surfaceCount = 0;
                for (BetterBlockPos prong : prongs) {
                    boolean isPlayers = connGraph.connected(prong.toLong(), playerEnds.toLong());
                    boolean hasWork = lookupRootNodeSummary(prong).hasWork();
                    if (isPlayers || hasWork) {
                        surfaceCount++;
                    }
                    if (!isPlayers && hasWork && reunionCell == null) {
                        // no 3-splitters => at most one abandoned work-bearing piece, all one mesh, so pick any of its cells
                        reunionCell = prong;
                    }
                }
            }
            return new SplitSummary(surfaceCount, reunionCell, lowerSplitReunionCells);
        } finally {
            // leave no trace, even if a query above threw: the rollback is the whole contract of "imagine"
            if (placed) {
                setBlock(placeAt, false, null);
            }
            restoreImprintedWorks(removedCompletedWorks);
        }
    }

    /**
     * The single cell whose player-moves a placement at {@code placeAt} severs - the proof's blade, in
     * {S, S.down, S.down2}. Filling S can, mutually exclusively: fill the feet of a stance at S (destroys it); fill the
     * head of a stance at S.down (destroys it); or fill the jump/step clearance two above a stance at S.down2 (leaves it
     * standable but severs its upward moves). They are mutually exclusive because each needs a different solidity of the
     * cells between. Returns null when the placement severs nothing (it only adds the new standing cell on top).
     */
    private BetterBlockPos bladeCell(BetterBlockPos placeAt) {
        if (canStand(placeAt)) {
            return placeAt;
        }
        if (canStand(placeAt.down())) {
            return placeAt.down();
        }
        if (canStand(placeAt.down(2))) {
            return placeAt.down(2);
        }
        return null;
    }

    /** One representative stance per distinct connected component among the given (post-placement) stances. */
    private List<BetterBlockPos> distinctComponentReps(LongSet stances) {
        List<BetterBlockPos> reps = new ArrayList<>();
        for (long stance : stances) {
            BetterBlockPos pos = BetterBlockPos.fromLong(stance);
            if (!canStand(pos)) {
                continue; // the blade itself, no longer a vertex
            }
            boolean merged = false;
            for (BetterBlockPos rep : reps) {
                if (connGraph.connected(stance, rep.toLong())) {
                    merged = true;
                    break;
                }
            }
            if (!merged) {
                reps.add(pos);
            }
        }
        return reps;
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
