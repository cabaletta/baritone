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

import baritone.builder.utils.com.github.btrekkie.connectivity.ConnGraph;
import org.junit.Test;

import java.util.HashSet;
import java.util.Set;
import java.util.function.Predicate;

import static org.junit.Assert.assertEquals;

/**
 * Tests {@link ConnGraph#nearestMatchingNeighbors} — the Euler-tour walk that finds, in each direction (wrapping at the
 * ends), the nearest vertex whose augmentation satisfies a filter. This is the one library extension the builder's
 * "deadness hint" needs (see PLAN.md §9.6).
 */
public class ConnGraphNearestMatchingTest {

    /** A minimal augmentation: a single boolean, OR-combined. */
    static final class Aug {
        final boolean subscribed;

        Aug(boolean subscribed) {
            this.subscribed = subscribed;
        }
    }

    /** The filter the deadness hint uses. Existence-distributive given the OR combiner below. */
    static final Predicate<Object> SUBSCRIBED = o -> ((Aug) o).subscribed;

    /** A graph whose combiner ORs the subscribed bit (so the filter is existence-distributive). */
    static ConnGraph orGraph() {
        return new ConnGraph((a, b) -> new Aug(((Aug) a).subscribed || ((Aug) b).subscribed));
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

    static Set<Long> resultSet(long[] arr) {
        Set<Long> s = new HashSet<>();
        for (long x : arr) {
            s.add(x);
        }
        return s;
    }

    @Test
    public void twoSubscribers_findsBothFromBetween() {
        // Exactly two marks split the tour cycle into two arcs; the start sits in one, so the two directions reach the
        // two distinct marks.
        ConnGraph g = buildPath(7, set(1, 5));
        assertEquals(set(1, 5), resultSet(g.nearestMatchingNeighbors(3, SUBSCRIBED)));
    }

    @Test
    public void singleSubscriber_foundFromBothSides_dedupedToOne() {
        // One mark: one direction reaches it directly, the other only by wrapping around the cut. Both land on it, so
        // the result dedupes to a single vertex. This is the wraparound case.
        ConnGraph g = buildPath(7, set(5));
        long[] r = g.nearestMatchingNeighbors(2, SUBSCRIBED);
        assertEquals(set(5), resultSet(r));
        assertEquals(1, r.length);
    }

    @Test
    public void noSubscribers_empty() {
        ConnGraph g = buildPath(7, set());
        assertEquals(0, g.nearestMatchingNeighbors(3, SUBSCRIBED).length);
    }

    @Test
    public void startItselfSubscribed_isExcluded() {
        // The start vertex is a match, but "nearest neighbor" excludes the start itself.
        ConnGraph g = buildPath(7, set(2, 5));
        assertEquals(set(5), resultSet(g.nearestMatchingNeighbors(2, SUBSCRIBED)));
    }

    @Test
    public void onlyStartSubscribed_empty() {
        // The only match is the start; excluding it leaves nothing.
        ConnGraph g = buildPath(7, set(2));
        assertEquals(0, g.nearestMatchingNeighbors(2, SUBSCRIBED).length);
    }

    @Test
    public void vertexNotInGraph_empty() {
        ConnGraph g = buildPath(7, set(1));
        assertEquals(0, g.nearestMatchingNeighbors(999, SUBSCRIBED).length);
    }

    @Test
    public void findsAcrossA2dGrid() {
        // A non-path component, so the Euler tour is a real tree walk rather than a back-and-forth line.
        ConnGraph g = orGraph();
        int side = 5;
        for (long x = 0; x < side; x++) {
            for (long y = 0; y < side; y++) {
                long v = x * 100 + y;
                g.setVertexAugmentation(v, new Aug(v == 0 || v == 404)); // corners (0,0) and (4,4) subscribed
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
        assertEquals(set(0L, 404L), resultSet(g.nearestMatchingNeighbors(202, SUBSCRIBED)));
    }

    @Test(expected = RuntimeException.class)
    public void nonDistributiveCombiner_throws() {
        // A combiner that lies: it reports subscribed=true for a combination of two unsubscribed values. The walk
        // descends into a subtree the combiner claims contains a match, finds none, and must throw rather than return
        // a wrong answer.
        ConnGraph g = new ConnGraph((a, b) -> new Aug(true));
        for (long i = 0; i < 6; i++) {
            g.setVertexAugmentation(i, new Aug(false));
        }
        for (long i = 0; i + 1 < 6; i++) {
            g.addEdge(i, i + 1);
        }
        g.nearestMatchingNeighbors(3, SUBSCRIBED);
    }
}
