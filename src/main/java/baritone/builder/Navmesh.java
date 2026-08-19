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

import java.util.*;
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

    private final Map<Long, List<Work>> worksByStance = new HashMap<>(); // works whose chosen stance is this key; drives the summary. one stance can host up to 5 works (in practice 4, by slice unlock order)

    private final Map<Long, List<Work>> pendingByStance = new HashMap<>(); // unlocked, not-yet-on-mesh works, listed under each of their potential stances

    private final Map<Long, Work> listenerByBlade = new HashMap<>(); // parked splitters' deadness subscriptions, keyed by the BLADE cell that carries the mark (one work per blade: the frozen zone keeps blades distinct)

    // the transient pillar cells solid RIGHT NOW: everything placed by a running bundle and not yet vanished. Solidity
    // alone cannot tell them apart from schematic and terrain, and the difference is load-bearing - a cell that is about
    // to stop existing is no floor to build a plan on ({@link Planner}'s pillar search refuses to root on one).
    private final LongSet standingScaffold = new LongOpenHashSet();

    // every imprinted work, ordered by stance height (ties broken by the work's own cell, which is unique): the return
    // schedule services the HIGHEST remaining work first, so every maneuver is a descent (§8.5/§9.5). The stance moves
    // only via {@link #reimprint} (a bottom-place upgraded to a side-place when a neighbour opens one), which removes
    // the work from this set BEFORE changing its stance and re-adds after, so the sort key never shifts under the set;
    // consume deletes exactly. This set IS the reunion bookkeeping: the peel order already keeps every pending work's
    // plane flat-open until it is placed, so there is no promise mark to mint, repair, or invalidate - just work to walk back to.
    private final java.util.TreeSet<Work> imprintedByHeight = new java.util.TreeSet<>(
            java.util.Comparator.comparingInt((Work work) -> work.playerStance.y)
                    .thenComparingInt(work -> work.blockPos.x)
                    .thenComparingInt(work -> work.blockPos.y)
                    .thenComparingInt(work -> work.blockPos.z));

    public Navmesh(int x, int y, int z) {
        this.bounds = new CuboidBounds(x, y, z);
        this.blocks = new BitSet(bounds.volume());
        this.connGraph = new ConnGraph(AUGMENTATION);
    }

    // ==================== the Euler-tour augmentation ====================

    /**
     * What each stance contributes to its Euler-tour subtree. {@link #surfaceSize} is additive (a headcount of stances);
     * {@link #maxY}, {@link #minY}, and {@link #minPenalty} are idempotent aggregates over the subtree's stances and
     * their work, and {@link #anyDeadnessListener} ORs the blade marks carried by the subtree's cells
     * ({@link #subscribeDeadness}) - a property of the cell, not of the work imprinted there.
     */
    public static final class SubtreeSummary {

        public final int surfaceSize;
        public final int maxY;
        public final int minY;
        public final Integer minPenalty; // null when there is no work
        public final int maxWorkY; // highest block Y among PLACEABLE works (penalty <= 1); Integer.MIN_VALUE when none - the "abandon from the top" placement selector
        public final int minWorkY; // lowest block Y among ALL owed works (any penalty); Integer.MAX_VALUE when none - the Type-B "reunite at the bottom of the component" landing (a reunion does not bind us to place there next, so a parked splitter is a fine landing)
        public final boolean anyDeadnessListener;

        public SubtreeSummary(int surfaceSize, int maxY, int minY, Integer minPenalty, int maxWorkY, int minWorkY, boolean anyDeadnessListener) {
            this.surfaceSize = surfaceSize;
            this.maxY = maxY;
            this.minY = minY;
            this.minPenalty = minPenalty;
            this.maxWorkY = maxWorkY;
            this.minWorkY = minWorkY;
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
                    && minY == that.minY
                    && maxWorkY == that.maxWorkY
                    && minWorkY == that.minWorkY
                    && anyDeadnessListener == that.anyDeadnessListener
                    && (minPenalty == null ? that.minPenalty == null : minPenalty.equals(that.minPenalty));
        }

        @Override
        public int hashCode() {
            int result = surfaceSize;
            result = 31 * result + maxY;
            result = 31 * result + minY;
            result = 31 * result + (minPenalty == null ? 0 : minPenalty);
            result = 31 * result + maxWorkY;
            result = 31 * result + minWorkY;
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
                    Math.min(a.minY, b.minY),
                    nullableMin(a.minPenalty, b.minPenalty),
                    Math.max(a.maxWorkY, b.maxWorkY),
                    Math.min(a.minWorkY, b.minWorkY),
                    a.anyDeadnessListener || b.anyDeadnessListener);
        }

        @Override
        public Object ancillaryVisitAugmentation(Object fullAugmentation) {
            // visible at EVERY tour visit so nearestMatchingVertex can find the idempotent flags; the additive
            // surfaceSize drops to its identity (0) so it is still only counted once, at the canonical visit.
            SubtreeSummary s = (SubtreeSummary) fullAugmentation;
            return new SubtreeSummary(0, s.maxY, s.minY, s.minPenalty, s.maxWorkY, s.minWorkY, s.anyDeadnessListener);
        }
    };

    private SubtreeSummary vertexAugmentation(BetterBlockPos stance) {
        return summarize(stance, worksByStance.get(stance.toLong()), listenerByBlade.containsKey(stance.toLong()));
    }

    /**
     * Fold the works at a stance into its summary through {@link #AUGMENTATION}, so the reduction lives in exactly one place.
     */
    private static SubtreeSummary summarize(BetterBlockPos stance, List<Work> works, boolean bladeMark) {
        SubtreeSummary summary = new SubtreeSummary(1, stance.y, stance.y, null, Integer.MIN_VALUE, Integer.MAX_VALUE, bladeMark); // the bare cell: one surface cell, no work, plus whatever marks sit here
        if (works != null) {
            for (Work work : works) {
                summary = (SubtreeSummary) AUGMENTATION.combine(summary, workContribution(work, stance.y));
            }
        }
        return summary;
    }

    /**
     * One work's contribution to its stance's summary: no surface cell of its own (the stance counted that), just its
     * work-fields. {@link SubtreeSummary#maxWorkY}/{@link SubtreeSummary#minWorkY} carry the work's own block Y (not the
     * stance Y). maxWorkY counts only a PLACEABLE work (penalty <= 1) so a parked 3-splitter can never be the "abandon
     * from the top" placement target; minWorkY counts EVERY owed work, because it only names a reunion landing (we
     * descend onto it and the main loop re-decides) and does not bind us to place there, so a parked work is fine. The
     * deadness mark is not among the fields - it rides a cell, not a work ({@link #subscribeDeadness}).
     */
    private static SubtreeSummary workContribution(Work work, int stanceY) {
        int placeableWorkY = work.penalty <= 1 ? work.blockPos.y : Integer.MIN_VALUE;
        return new SubtreeSummary(0, stanceY, stanceY, work.penalty, placeableWorkY, work.blockPos.y, false);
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

    public boolean canStand(BetterBlockPos where) {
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

    /**
     * The complete set {@link #nearestWork} resolves the nearest member of: every work reachable from {@code from}
     * whose own singleton summary satisfies {@code filter}, judged exactly as nearestWork's per-work resolution
     * judges it. O(works) by design - it exists so a fuzz test can substitute a uniformly random member for the
     * nearest one without touching the predicate.
     */
    List<Work> testOnlyAllMatchingWorks(BetterBlockPos from, Predicate<SubtreeSummary> filter) {
        List<Work> matching = new ArrayList<>();
        for (Work work : testOnlyImprintedWorks()) {
            if (connected(work.playerStance, from)
                    && filter.test(summarize(work.playerStance, Collections.singletonList(work), false))) {
                matching.add(work);
            }
        }
        return matching;
    }

    /**
     * Re-publish a work's stance summary after its penalty changed (no block moved).
     */
    public void propagateUpdatedAttachmentFrom(Work work) {
        refreshVertexAugmentation(work.playerStance);
    }

    /**
     * Park a splitter's deadness subscription: mark the tour visits of its BLADE - the standing cell its own placement
     * (of {@link Work#netBlock}, the one block the work nets; for a bundle handle that is the served block, not the
     * base) would sever, i.e. the gate joining the regions it would strand - so a probe walking a freshly-dead region
     * meets the mark at that region's own boundary, ahead of any other subscriber (the proof's receiver:
     * {@code downgrade_woken} orders the tour by blade positions). The work's stance is the wrong home for the mark: it
     * carries the penalty key, but nothing ties it to the dying region - it can land in a different post-cut fragment,
     * where no probe can walk to it. The blade key is unique (two works netting blocks in one blade column would
     * violate the frozen zone) and a parked work's blade never re-seats (candidate standability depends only on the net
     * block's own column, which the frozen zone locks while it is pending; a handle re-pointed onto a different served
     * block is retracted - unsubscribing it - and minted afresh), so the mark is seated exactly once, here.
     */
    public void subscribeDeadness(Work work) {
        if (work.subscribedBlade != null) {
            throw new IllegalStateException("work at " + work.blockPos + " is already subscribed at blade " + work.subscribedBlade);
        }
        BetterBlockPos blade = bladeCell(work.netBlock);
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

    /**
     * Consume a deadness subscription - a fired wake, or the work being committed: clear its blade mark.
     */
    public void unsubscribeDeadness(Work work) {
        if (work.subscribedBlade == null) {
            return;
        }
        listenerByBlade.remove(work.subscribedBlade.toLong());
        refreshVertexAugmentation(work.subscribedBlade);
        work.subscribedBlade = null;
    }

    /**
     * The subscribed splitter whose blade mark is tour-nearest to {@code from}, or null if its piece carries none.
     */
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
     * The imprinted work with the highest stance anywhere on the mesh, or null - the head of §9.5's return schedule.
     */
    public Work highestImprintedWork() {
        return imprintedByHeight.isEmpty() ? null : imprintedByHeight.last();
    }

    /**
     * Debug: every imprinted work, for tracing the return schedule and reachability.
     */
    public java.util.List<Work> testOnlyImprintedWorks() {
        return new java.util.ArrayList<>(imprintedByHeight);
    }

    /**
     * Commit a placement. Both downgrade mechanisms fire while the surface is still fragmented - after the cut, before
     * block.up() reconnects:
     * <ul>
     * <li>the &le;4 CUT probes, from the severed neighbours: wake a 3-splitter that lost a prong to the cut. A
     * placement affects exactly one standing cell (the blade, {@link #bladeCell}), so it cuts at most that blade's
     * &le;4 movement edges - a hard physics cap. The severed endpoints can land in ANY resulting piece, the side the
     * player keeps or a disjoint lower mesh the player was never on, so this one sweep covers subscribers everywhere
     * and no separate lower sweep exists (Lean: cutProbe_wakes);
     * <li>one STANCE probe, from the pre-placement stance: wake a parked 3-splitter whose prong just lost its LAST
     * live work, namely this block - a downgrade the cut probes cannot see, because that prong dies from work running
     * out, not from a severed edge (Lean: stanceProbe_wakes).
     * </ul>
     * So a placement fires at most 5 pings (Lean: probeOrigins_ncard_le_five). False wakes - pinging a subscriber
     * whose prong did not actually die - are fine, the loser just re-checks and re-parks on its next surface, and they
     * are bounded by one per cut edge: linear over the build, never PLAN §11.46's O(p&sup2;).
     * The stance probe fires from {@code work.playerStance}, never from the freshly-wired {@code block.up()} (which could
     * reach blindly into a separate navmesh we just bridged onto). For a side-place, playerStance is a surviving perch,
     * so this is a real probe. For a jump-place, playerStance IS the block cell - the blade we just removed - so the
     * probe harmlessly finds nothing, and the cut probes above carry the work-completion wake. The 3-splitters proof
     * relies on exactly this: downgrade_woken's blade==stance branch (placement_trichotomy) is covered by a cut probe.
     * The receivers these probes walk to are the subscribed splitters' BLADE marks ({@link #subscribeDeadness}).
     * <p>
     * No reunion bookkeeping happens here or anywhere: a severed piece that still holds work needs no mark, because
     * {@link #highestImprintedWork} finds its work wherever it lands - the peel order keeps every pending work's plane
     * flat-open until it is placed, so the return schedule can always walk back to it (§9.5).
     */
    public void commit(Work work) {
        requireAir(work.blockPos);
        unsubscribeDeadness(work); // a terminally-surfaced subscriber: its own mark must not catch this commit's probes
        setBlock(work.blockPos, true, severedNeighbors -> {
            for (long neighbor : severedNeighbors) {
                fireDeadnessProbe(BetterBlockPos.fromLong(neighbor));
            }
            fireDeadnessProbe(work.playerStance);
        });
        consume(work);
    }

    /**
     * A pillar bundle jump-places a transient scaffold cell at the player's own feet: {@link #commit}'s physics and
     * probes for a cell that is no Work of its own - the bundle is one act, so its interior cells never appear on the
     * menu. The stance probe fires from the cell itself (the jump stance), which the placement just removed, so like
     * every jump-place it harmlessly finds nothing and the cut probes carry the wake.
     */
    public void placeScaffold(BetterBlockPos cell) {
        requireAir(cell);
        setBlock(cell, true, severedNeighbors -> {
            for (long neighbor : severedNeighbors) {
                fireDeadnessProbe(BetterBlockPos.fromLong(neighbor));
            }
            fireDeadnessProbe(cell);
        });
        standingScaffold.add(cell.toLong());
    }

    /**
     * Is this cell solid only because a pillar currently in progress put it there? Such a cell is not a support anything
     * may be planned against: it is gone by the end of the placement it serves.
     */
    public boolean isStandingScaffold(BetterBlockPos cell) {
        return standingScaffold.contains(cell.toLong());
    }

    /**
     * The mirror of {@link #commit} for a transient pillar cell: the scaffold at {@code cell} stops existing. The
     * physical break is deferred to whenever the player's body next contacts the cell (always from a cardinally
     * adjacent cell, so always in reach), but the MESH loses it right now, so nothing the planner decides afterwards
     * can claim it as footing.
     * <p>
     * Removing a block only ever ADDS standability - at the cell itself, whose feet it was filling, and at the one
     * below, whose head clearance it was filling - with exactly one exception: the cell directly ABOVE, whose floor it
     * WAS. So that single stance is the entire repair surface. A work imprinted there loses its perch and is re-homed
     * exactly as a fresh unlock is homed ({@link #registerNewlyUnlockedWork}: the player's component, else a component
     * a scheduled return already visits, else any standable stance, else parked until adjacency opens one), and
     * symmetrically the two cells that regain standability admit whatever was parked under them.
     */
    public List<Work> unscaffold(BetterBlockPos cell, BetterBlockPos playerPos) {
        if (!hasBlock(cell)) {
            throw new IllegalStateException("unscaffolding " + cell + " which is not solid");
        }
        setBlock(cell, false, null);
        standingScaffold.remove(cell.toLong());
        List<Work> orphaned = reseatWorksAt(cell.up(), playerPos);
        for (int dy = 0; dy >= -1; dy--) {
            BetterBlockPos freed = cell.up(dy);
            if (canStand(freed)) {
                imprintPendingAt(freed);
            }
        }
        return orphaned;
    }

    /**
     * A stance stopped being standable with work still imprinted on it: those works give up the perch and re-home, or
     * park if nothing standable is left. Each work leaves {@link #imprintedByHeight} while its own key is still intact,
     * so the sort key never shifts under the set - and no half-cleared work is ever left in it for the comparator to
     * trip over. Returns the ones that found nowhere to go: the caller owes them a route (a slice with no imprinted work
     * anywhere is a slice the return schedule cannot reach).
     */
    private List<Work> reseatWorksAt(BetterBlockPos deadStance, BetterBlockPos playerPos) {
        List<Work> stranded = worksByStance.remove(deadStance.toLong());
        if (stranded == null) {
            return Collections.emptyList();
        }
        for (Work work : stranded) {
            imprintedByHeight.remove(work);
            work.playerStance = null;
        }
        refreshVertexAugmentation(deadStance);
        List<Work> orphaned = new ArrayList<>();
        for (Work work : stranded) {
            registerNewlyUnlockedWork(work, playerPos, true);
            if (work.playerStance == null) {
                orphaned.add(work);
            }
        }
        return orphaned;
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
        imprintedByHeight.remove(work);
        List<Work> works = worksByStance.get(work.playerStance.toLong());
        if (works != null) {
            works.remove(work);
            if (works.isEmpty()) {
                worksByStance.remove(work.playerStance.toLong());
            }
        }
        refreshVertexAugmentation(work.playerStance);
    }

    /**
     * Withdraw a work without placing its block: the direct-support reservation ({@link SliceManager#reserveFrozen})
     * re-locked its slice by state, so the imprint its unlock minted must be undone until the ring's drain thaws it and
     * a fresh work is minted. Clears every trace - the deadness subscription, the imprint (height set and stance list),
     * or the pending-stance parkings - so nothing selects it or returns to it in the meantime.
     */
    public void retractWork(Work work) {
        unsubscribeDeadness(work);
        if (work.playerStance != null) {
            consume(work);
            return;
        }
        for (BetterBlockPos stance : work.potentialStances()) {
            List<Work> parked = pendingByStance.get(stance.toLong());
            if (parked != null) {
                parked.remove(work);
                if (parked.isEmpty()) {
                    pendingByStance.remove(stance.toLong());
                }
            }
        }
    }

    /**
     * A block was just placed and the cell atop it ({@code stance}) became standable. Two things happen there: any
     * pending (unimprinted) work whose stance this is gets imprinted, and - the bottom-to-side upgrade - any same-level
     * neighbour still imprinted on its own jump-place stance is moved to this side-place atop the block we just laid.
     * <p>
     * A jump-place stands in the block's own cell; a later slice can wall that cell into a pocket, so the return
     * scheduled to it lands sealed (the §9.5 seal-in). A side-place stands ATOP a placed neighbour, and every
     * placement leaves free flat escape from atop it (the openness invariant the validator checks), so a side-place
     * can never seal in. The neighbour touch is what makes this always available and always safe: the block sits one
     * cardinal step from the one just placed, so the side-place exists (a non-touching block would be a peel-order
     * case, handled by the band floors, not this). So: bottom -> side the moment a neighbour opens a side-place.
     */
    public void unlockWork(BetterBlockPos stance) {
        imprintPendingAt(stance);
        if (!canStand(stance)) {
            return;
        }
        BetterBlockPos placed = stance.down();
        for (Face face : Face.HORIZONTALS) {
            List<Work> atNeighbourJump = worksByStance.get(placed.offset(face.toMC()).toLong());
            if (atNeighbourJump == null) {
                continue;
            }
            for (Work work : new ArrayList<>(atNeighbourJump)) {
                if (!work.pillarBase && work.playerStance.equals(work.blockPos)) { // imprinted on its jump-place; a bundle handle keeps the base stance its act opens from
                    reimprint(work, stance);
                }
            }
        }
    }

    /**
     * Collapse every work parked on this stance onto it. Shared by {@link #unlockWork} (a placement gave the cell a
     * floor) and {@link #unscaffold} (a removal gave the cell back its feet or its headroom).
     */
    private void imprintPendingAt(BetterBlockPos stance) {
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

    /**
     * Move an imprinted work off its jump-place onto a side-place - see {@link #unlockWork}. Order matters: the work
     * leaves {@link #imprintedByHeight} while its key is still the old stance, then re-enters under the new one.
     */
    private void reimprint(Work work, BetterBlockPos newStance) {
        BetterBlockPos oldStance = work.playerStance;
        imprintedByHeight.remove(work);
        List<Work> old = worksByStance.get(oldStance.toLong());
        if (old != null) {
            old.remove(work);
            if (old.isEmpty()) {
                worksByStance.remove(oldStance.toLong());
            }
        }
        imprint(work, newStance);
        refreshVertexAugmentation(oldStance);
    }

    /**
     * Register newly unlocked work with no player context: force-imprint the first standable stance, else park.
     */
    public void registerNewlyUnlockedWork(Work work) {
        registerNewlyUnlockedWork(work, null, true);
    }

    /**
     * Register newly unlocked work, choosing where it is enlivened (Rule C-7). Preference: a stance connected to the
     * player's component (build it inline), else a stance in a component that already holds imprinted work (the return
     * schedule will visit it - §7.3.e's point-4 escape), else - only when {@code forceImprint} - the first standable
     * stance, else park for a later stance to open.
     * <p>
     * The park-vs-dead-imprint split is the fix for a real orphaning bug. A block can become placeable with its only
     * standable stance atop a <b>foreign scaffold pillar</b> built for a different slice - a dead component holding no
     * work. Welding it there strands it if that stance is its jump-place, because its own slice's live stance only
     * opens once an in-slice neighbour is placed. So a proximity unlock <b>parks</b> such a work and lets adjacency
     * deliver a live stance. A <b>peel</b> unlock is the opposite: the work is genuinely below the player and there is
     * no live stance coming - it must dead-imprint now so the return schedule can find it, so the caller passes
     * {@code forceImprint} there. Either way, once a same-level neighbour is placed the dead jump-place is upgraded to
     * the neighbour's side-place ({@link #unlockWork}'s bottom-to-side move), so the work is never left standing in a
     * cell a later slice can seal around it.
     */
    public void registerNewlyUnlockedWork(Work work, BetterBlockPos playerPos, boolean forceImprint) {
        BetterBlockPos connectedStance = null, promisedStance = null, anyStance = null;
        for (BetterBlockPos stance : work.potentialStances()) {
            if (!canStand(stance)) {
                continue;
            }
            if (anyStance == null) {
                anyStance = stance;
            }
            if (playerPos != null && connected(stance, playerPos)) {
                if (stance.equals(playerPos)) {
                    // the player is standing AT a stance of this work: the inline serve with no walk at all -
                    // a pillar burst's landing registers its target from exactly here, atop its own column
                    connectedStance = stance;
                    break;
                }
                if (connectedStance == null) {
                    connectedStance = stance;
                }
            } else if (promisedStance == null && lookupRootNodeSummary(stance).hasWork()) {
                promisedStance = stance;
            }
        }
        BetterBlockPos chosen = connectedStance != null ? connectedStance
                : promisedStance != null ? promisedStance
                : forceImprint ? anyStance : null;
        if (chosen != null) {
            imprint(work, chosen);
            return;
        }
        for (BetterBlockPos stance : work.potentialStances()) {
            pendingByStance.computeIfAbsent(stance.toLong(), k -> new ArrayList<>()).add(work);
        }
    }

    private void imprint(Work work, BetterBlockPos stance) {
        work.playerStance = stance;
        worksByStance.computeIfAbsent(stance.toLong(), k -> new ArrayList<>()).add(work);
        imprintedByHeight.add(work);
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
     * The splitter judgment for committing {@code work} - one judgment for every kind of work. It happens at the
     * work's {@link Work#netBlock}: its own cell for a schematic block, the one served block for a pillar bundle. A
     * burst's net world delta is exactly that block - the transient column is air on both sides of the act, and
     * nothing chooses mid-burst - so the surface the next choice faces is this one plus that block, and the judgment
     * needs no notion of the column at all. The work's own imprint is spent first, the way its commit would spend it;
     * the spend matters for a bundle handle, whose imprint sits at the base rather than at the judged block, and
     * without it the handle would count itself a live fragment.
     */
    public int imagineSurfaceCountIfPlacedAt(BetterBlockPos playerPos, Work work) {
        List<RemovedWorks> spent = removeImprintedWorksAt(work.blockPos);
        try {
            return imagineSurfaceCountIfPlacedAt(playerPos, work.netBlock);
        } finally {
            restoreImprintedWorks(spent);
        }
    }

    /**
     * Speculatively evaluate placing at {@code placeAt} while the player stands in {@code playerPos}'s component, without
     * committing: place the block, measure what the act leaves behind, then roll the placement back. Because the
     * speculative place passes no probe callback it has no side effects for the rollback to miss.
     * <p>
     * Returns the number of pieces the act leaves, counting only pieces that contain work or the ending player (empty
     * fragments are ignored): the pieces the blade's cut severs, the perch the player ends on, and the surface the
     * player LEAVES ({@code playerPos}'s piece). The departure seed is redundant for any placement the player walks to
     * - the player's piece always borders the blade, so a severed endpoint already seeds it - but a pillar bundle
     * TELEPORTS: the act can end the player on an island while its net block severed nothing near the surface it rose
     * from, and that abandoned surface is a piece the schedule must weigh (it is what spreads the twoGaps/manyGaps
     * bursts out). One rule covers both, so no caller distinguishes.
     * <p>
     * 1 means the act leaves the player's surface whole - including when the blade lies in a disjoint mesh the player
     * is not on, whose severance cannot touch the player's surface (a placement affects exactly one standing cell,
     * which lives in one component; such a cut is not counted for anyone). This is deliberately the whole report: any
     * promise fallout, on the player's mesh or a lower one, is {@link #commit}'s repair, not a speculation's.
     */
    public int imagineSurfaceCountIfPlacedAt(BetterBlockPos playerPos, BetterBlockPos placeAt) {
        requireAir(placeAt);
        BetterBlockPos blade = bladeCell(placeAt);
        boolean bladeInPlayerComponent = blade != null && connGraph.connected(blade.toLong(), playerPos.toLong());
        List<RemovedWorks> removedCompletedWorks = removeImprintedWorksAt(placeAt);

        // seed the prongs from the ACTUAL severed edges (the surviving endpoint of each), captured during the simulated
        // place - robust to where the cut lands, including clearance cuts down at the blade's own upward moves
        LongSet seeds = new LongOpenHashSet();
        try {
            setBlock(placeAt, true, severed -> seeds.addAll(severed));
            BetterBlockPos playerEnds = placeAt.up();

            if (!bladeInPlayerComponent) {
                seeds.clear(); // any cut happened in a disjoint mesh the player is not on: not this report's to count
            }
            seeds.add(playerEnds.toLong());
            seeds.add(playerPos.toLong()); // the departure - the surface the act leaves behind
            List<BetterBlockPos> prongs = distinctComponentReps(seeds);
            int surfaceCount = 0;
            for (BetterBlockPos prong : prongs) {
                boolean isPlayers = connGraph.connected(prong.toLong(), playerEnds.toLong());
                boolean hasWork = lookupRootNodeSummary(prong).hasWork();
                if (isPlayers || hasWork) {
                    surfaceCount++;
                }
            }
            return surfaceCount;
        } finally {
            // leave no trace, even if a query above threw: the rollback is the whole contract of "imagine"
            setBlock(placeAt, false, null);
            restoreImprintedWorks(removedCompletedWorks);
        }
    }

    /**
     * The descent invariant, judged exactly as the return maneuver will: the highest owed work anywhere is either
     * connected to the player (walkable - no maneuver, so no landing owed; the placement that would disconnect it is
     * exactly what {@link #imagineDescentThreatIfPlacedAt} judges) or must offer a landing whose plane sits at or
     * below the escape - directly at its own stance, at the LOWEST work of its component (the reunion; the rest of
     * the component rides on walk connectivity), or by the flat leap onto a jump-place exactly at the escape level.
     * Landings are STANCE planes, not block levels: a down-beside work is approached one above its block, a
     * descend-onto one above its stance. The flat-leap arm is load-bearing at the exact-equality seam
     * (PlannerTest.flatLeapLandsOnAJumpTipExactlyAtTheEscape pins a world whose legality rests on it). Returns the
     * highest owed work when no landing exists - the work to service FIRST, while the altitude still covers it - or
     * null when the invariant holds (including when there is no owed work at all).
     */
    /**
     * The no-claim form: inside the maneuver->placement window there IS no escape guarantee (the owner's null-window
     * ruling: the descend-onto plane is a post-placement fact, not a pre-placement escape), so the invariant rests on
     * connectivity alone. Probed behaviorally identical to the old anticipatory value across the whole suite:
     * 104,017 window loop-tops, zero divergences.
     */
    public Work descentThreat(BetterBlockPos player) {
        return descentThreat(player, false, 0);
    }

    public Work descentThreat(BetterBlockPos player, int escapeY) {
        return descentThreat(player, true, escapeY);
    }

    private Work descentThreat(BetterBlockPos player, boolean hasEscape, int escapeY) {
        Work highest = highestImprintedWork();
        if (highest == null) {
            return null;
        }
        SubtreeSummary component = lookupRootNodeSummary(highest.playerStance);
        if (component == null) {
            // only reachable mid-speculation: the imagined placement destroys the highest work's own stance, which
            // dies only within one cell of the placed block - the work sits beside the very perch being created,
            // commit's repair re-imprints it there, and the loop-top check re-judges the real post-commit state
            return null;
        }
        if (connGraph.connected(highest.playerStance.toLong(), player.toLong())) {
            return null;
        }
        if (!hasEscape) {
            // no guarantee to descend on: connectivity was the whole invariant, and it just failed
            return highest;
        }
        if (approachOf(highest) <= escapeY) {
            return null;
        }
        if (highest.playerStance.equals(highest.blockPos) && escapeY == highest.blockPos.y) {
            // the flat leap. Checked before the reunion arm - both are accepts, so the order is semantically
            // free - so that the counter below witnesses every state whose landing is the leap itself, even
            // when a low reunion landing happens to exist too (PlannerTest.flatLeapLandsOnAJumpTipExactlyAtTheEscape
            // pins the arm through the counter; the string alone cannot, exactly because of that shadowing).
            testOnlyFlatLeapAccepts++;
            return null;
        }
        int lowestWorkY = component.minWorkY;
        Work low = nearestWork(highest.playerStance, summary -> summary.minWorkY == lowestWorkY);
        if (approachOf(low) <= escapeY) {
            return null;
        }
        return highest;
    }

    private int testOnlyFlatLeapAccepts;

    int testOnlyFlatLeapAccepts() {
        return testOnlyFlatLeapAccepts;
    }

    static int approachOf(Work work) {
        return work.playerStance.equals(work.blockPos) ? work.playerStance.y + 1 : work.playerStance.y;
    }

    /**
     * Speculatively place at {@code placeAt} (the player ends atop it) and judge {@link #descentThreat} against the
     * escape guarantee that placement would leave behind: the guarantee raises to the new perch when the perch is at
     * or above it, survives while it stays connected, and re-bases down to the perch when the placement severs it.
     * Rolled back either way; the speculative place passes no probe callback, so there is nothing for the rollback
     * to miss.
     */
    public Work imagineDescentThreatIfPlacedAt(BetterBlockPos placeAt, BetterBlockPos escapeStance, int escapeY) {
        return imagineDescentThreatIfPlacedAt(
                Collections.singletonList(placeAt), Collections.<BetterBlockPos>emptyList(), escapeStance, escapeY);
    }

    /**
     * The same judgement over a RUN of placements made back to back with no choice between them - a pillar bundle
     * ({@link Planner}). Two lists, because a bundle does two different things to the world:
     * <ul>
     * <li>{@code placements} - the blocks it leaves behind, in placement order. The pillar's own cells are NOT among
     * them: they are air before the bundle and air again after it, so they change nothing the next choice can see.
     * <li>{@code consumed} - the pillar's cells. They change no geometry, but their WORKS are spent, and a pillar work
     * is a landing like any other: a component whose lowest owed work was the pillar cell loses that landing when the
     * pillar is built. Under a persistent pillar the landing survived the placement; under a transient one the whole
     * point is that it does not, and the guard has to see the difference.
     * </ul>
     * The escape guarantee is threaded through the placements exactly as the real ones thread it, and the threat is
     * judged from the last perch - which, the pillar having vanished, may well be an island, and that is precisely what
     * needs judging.
     */
    public Work imagineDescentThreatIfPlacedAt(List<BetterBlockPos> placements, List<BetterBlockPos> consumed,
                                               BetterBlockPos escapeStance, int escapeY) {
        List<List<RemovedWorks>> removed = new ArrayList<>(placements.size() + consumed.size());
        List<BetterBlockPos> laid = new ArrayList<>(placements.size());
        try {
            for (BetterBlockPos cell : consumed) {
                removed.add(removeImprintedWorksAt(cell));
            }
            BetterBlockPos perch = null;
            for (BetterBlockPos placeAt : placements) {
                requireAir(placeAt);
                removed.add(removeImprintedWorksAt(placeAt));
                setBlock(placeAt, true, null);
                laid.add(placeAt);
                perch = placeAt.up();
                if (escapeStance == null || perch.y >= escapeY) {
                    // an absent guarantee (the null window) seeds fresh at the first speculative perch,
                    // exactly as the real placement's refresh will
                    escapeStance = perch;
                    escapeY = perch.y;
                } else if (!connGraph.connected(escapeStance.toLong(), perch.toLong())) {
                    escapeStance = perch;
                    escapeY = perch.y;
                }
            }
            return escapeStance == null ? descentThreat(perch) : descentThreat(perch, escapeY);
        } finally {
            for (int i = laid.size() - 1; i >= 0; i--) {
                setBlock(laid.get(i), false, null);
            }
            for (int i = removed.size() - 1; i >= 0; i--) {
                restoreImprintedWorks(removed.get(i));
            }
        }
    }

    /**
     * A placement target must be air: a pending work's cell is unplaced by definition, so solid means a stale Work.
     */
    private void requireAir(BetterBlockPos placeAt) {
        if (hasBlock(placeAt)) {
            throw new IllegalStateException("placement at " + placeAt + " which is already solid");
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

    /**
     * One representative stance per distinct connected component among the given (post-placement) stances.
     */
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
