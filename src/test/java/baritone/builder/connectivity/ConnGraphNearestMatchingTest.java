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

package baritone.builder.connectivity;

import baritone.builder.utils.com.github.btrekkie.connectivity.Augmentation;
import baritone.builder.utils.com.github.btrekkie.connectivity.ConnGraph;
import org.junit.Test;

import java.util.HashSet;
import java.util.OptionalLong;
import java.util.Set;
import java.util.function.Predicate;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

/**
 * Contract tests for {@link ConnGraph#nearestMatchingNeighbor} — the Euler-tour walk that finds, in one tour direction
 * (wrapping at the ends), the nearest OTHER vertex whose augmentation satisfies a filter. This is the one library
 * extension the builder's "deadness hint" needs (see PLAN.md §9.6).
 * <p>
 * These assert the contract through the public API only. Which vertex is "nearest" depends on internal tour order, so
 * where more than one match exists these assert membership/presence rather than a specific vertex; the exact
 * nearest-vs-ground-truth check (and the all-visits-marking guarantee) lives in the randomized
 * {@code ConnGraphNearestMatchingFuzzTest}, which can read the tour order.
 */
public class ConnGraphNearestMatchingTest {

    /** A minimal augmentation: a single boolean. */
    static final class Aug {
        final boolean subscribed;

        Aug(boolean subscribed) {
            this.subscribed = subscribed;
        }
    }

    /**
     * ORs the subscribed bit (so the filter is existence-distributive) AND marks the bit at every Euler-tour visit by
     * returning the value unchanged from {@link Augmentation#ancillaryVisitAugmentation} — the opt-in the deadness hint
     * relies on. Sound because OR is idempotent across a vertex's repeated visits.
     */
    static final class OrAug implements Augmentation {
        @Override
        public Object combine(Object a, Object b) {
            return new Aug(((Aug) a).subscribed || ((Aug) b).subscribed);
        }

        @Override
        public Object ancillaryVisitAugmentation(Object full) {
            return full;
        }
    }

    static final Predicate<Object> SUBSCRIBED = o -> ((Aug) o).subscribed;

    static ConnGraph orGraph() {
        return new ConnGraph(new OrAug());
    }

    /** Build the path 0-1-2-...-(n-1); the given vertices are subscribed, the rest are augmented-but-unsubscribed. */
    static ConnGraph buildPath(int n, Set<Long> subscribed) {
        ConnGraph g = orGraph();
        for (long i = 0; i < n; i++) {
            g.setVertexAugmentation(i, new Aug(subscribed.contains(i)));
        }
        for (long i = 0; i + 1 < n; i++) {
            g.addEdge(i, i + 1);
        }
        return g;
    }

    static Set<Long> set(long... xs) {
        Set<Long> s = new HashSet<>();
        for (long x : xs) {
            s.add(x);
        }
        return s;
    }

    @Test
    public void singleSubscriber_foundExactly() {
        // Only one possible answer, so the result is fully determined regardless of tour order.
        ConnGraph g = buildPath(7, set(5));
        assertEquals(OptionalLong.of(5), g.nearestMatchingNeighbor(2, SUBSCRIBED));
        assertEquals(OptionalLong.of(5), g.nearestMatchingNeighbor(0, SUBSCRIBED));
        assertEquals(OptionalLong.of(5), g.nearestMatchingNeighbor(6, SUBSCRIBED));
    }

    @Test
    public void noSubscribers_empty() {
        ConnGraph g = buildPath(7, set());
        assertFalse(g.nearestMatchingNeighbor(3, SUBSCRIBED).isPresent());
    }

    @Test
    public void twoSubscribers_returnsOneOfThem() {
        ConnGraph g = buildPath(7, set(1, 5));
        OptionalLong r = g.nearestMatchingNeighbor(3, SUBSCRIBED);
        assertTrue(r.isPresent());
        assertTrue(r.getAsLong() == 1 || r.getAsLong() == 5);
    }

    @Test
    public void startItselfSubscribed_isExcluded_returnsOther() {
        // The start vertex matches, but "nearest neighbor" excludes the start itself; the other subscriber is returned.
        ConnGraph g = buildPath(7, set(2, 5));
        assertEquals(OptionalLong.of(5), g.nearestMatchingNeighbor(2, SUBSCRIBED));
    }

    @Test
    public void onlyStartSubscribed_empty() {
        // The only match is the start; excluding it leaves nothing.
        ConnGraph g = buildPath(7, set(2));
        assertFalse(g.nearestMatchingNeighbor(2, SUBSCRIBED).isPresent());
    }

    @Test
    public void vertexNotInGraph_empty() {
        ConnGraph g = buildPath(7, set(1));
        assertFalse(g.nearestMatchingNeighbor(999, SUBSCRIBED).isPresent());
    }

    @Test
    public void subscriberInOtherComponent_notFound() {
        // The probe is confined to the start's own component; a subscriber across a cut is invisible.
        ConnGraph g = orGraph();
        for (long i = 0; i < 6; i++) {
            g.setVertexAugmentation(i, new Aug(i == 5));
        }
        g.addEdge(0, 1);
        g.addEdge(1, 2); // component {0,1,2}
        g.addEdge(3, 4);
        g.addEdge(4, 5); // component {3,4,5}, 5 subscribed
        assertFalse(g.nearestMatchingNeighbor(0, SUBSCRIBED).isPresent());
        assertEquals(OptionalLong.of(5), g.nearestMatchingNeighbor(3, SUBSCRIBED));
    }

    @Test
    public void highDegreeSubscriber_foundFromEveryArm() {
        // Center vertex 0 has degree 4 — it is visited several times in the Euler tour, and ALL visits are marked.
        // It is the sole subscriber, so every arm tip must find it.
        ConnGraph g = orGraph();
        long[] arms = {1, 10, 20, 30};
        g.setVertexAugmentation(0, new Aug(true));
        for (long arm : arms) {
            for (long k = 0; k < 3; k++) {
                g.setVertexAugmentation(arm + k, new Aug(false));
            }
            g.addEdge(0, arm);
            g.addEdge(arm, arm + 1);
            g.addEdge(arm + 1, arm + 2);
        }
        for (long arm : arms) {
            assertEquals("from arm " + arm, OptionalLong.of(0), g.nearestMatchingNeighbor(arm + 2, SUBSCRIBED));
        }
    }

    @Test
    public void findsAcrossA2dGrid() {
        // A non-path component, so the Euler tour is a real tree walk rather than a back-and-forth line.
        ConnGraph g = orGraph();
        int side = 5;
        for (long x = 0; x < side; x++) {
            for (long y = 0; y < side; y++) {
                long v = x * 100 + y;
                g.setVertexAugmentation(v, new Aug(v == 404)); // only corner (4,4) subscribed
            }
        }
        for (long x = 0; x < side; x++) {
            for (long y = 0; y < side; y++) {
                long v = x * 100 + y;
                if (x + 1 < side) {
                    g.addEdge(v, (x + 1) * 100 + y);
                }
                if (y + 1 < side) {
                    g.addEdge(v, x * 100 + (y + 1));
                }
            }
        }
        assertEquals(OptionalLong.of(404), g.nearestMatchingNeighbor(202, SUBSCRIBED));
    }

    @Test(expected = RuntimeException.class)
    public void nonDistributiveCombiner_throws() {
        // A combiner that lies: it reports subscribed=true for a combination of two unsubscribed values, and marks
        // every visit. The walk descends into a subtree the combiner claims contains a match, finds none, and must
        // throw rather than return a wrong answer.
        ConnGraph g = new ConnGraph(new Augmentation() {
            @Override
            public Object combine(Object a, Object b) {
                return new Aug(true);
            }

            @Override
            public Object ancillaryVisitAugmentation(Object full) {
                return full;
            }
        });
        for (long i = 0; i < 6; i++) {
            g.setVertexAugmentation(i, new Aug(false));
        }
        for (long i = 0; i + 1 < 6; i++) {
            g.addEdge(i, i + 1);
        }
        g.nearestMatchingNeighbor(3, SUBSCRIBED);
    }
}
