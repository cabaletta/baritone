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

package baritone.builder.utils.com.github.btrekkie.connectivity;

import org.junit.Test;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.OptionalLong;
import java.util.Random;
import java.util.Set;
import java.util.function.Predicate;

import static org.junit.Assert.assertEquals;

/**
 * Randomized validation of {@link ConnGraph#nearestMatchingVertex} against brute-force ground truth. Lives in the
 * library's package so it can read the actual Euler-tour order via the package-private {@link ConnGraph#tourVisitsFrom}.
 * <p>
 * This is the test that actually proves the hard parts: (1) the all-visits marking — a subscribed vertex is found via
 * its <i>nearest</i> visit, which only holds because {@link Augmentation#ancillaryVisitAugmentation} marks every visit;
 * and (2) that {@link EulerTourVertex#allVisits} stays in sync through the reroots and splices of addEdge/removeEdge,
 * so {@link ConnGraph#setVertexAugmentation} re-augments every visit's path. After every single graph mutation it
 * recomputes, for every vertex, the nearest forward-cyclic subscribed neighbor by scanning the real tour, and asserts
 * the fast query agrees.
 */
public class ConnGraphNearestMatchingFuzzTest {

    static final class Aug {
        final boolean subscribed;

        Aug(boolean subscribed) {
            this.subscribed = subscribed;
        }
    }

    static final Predicate<Object> SUBSCRIBED = o -> ((Aug) o).subscribed;

    /** OR-combined subscribe bit, marked at every Euler-tour visit. */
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

    private static long edgeKey(long a, long b) {
        long lo = Math.min(a, b);
        long hi = Math.max(a, b);
        return lo * 100000L + hi;
    }

    /**
     * Ground truth: the nearest subscribed vertex in forward-cyclic tour order from {@code v}'s canonical visit, the
     * start itself included, by scanning the actual Euler tour. {@code tourVisitsFrom} starts at v's canonical visit
     * (index 0), so index 0 is v itself (a distance-zero match when subscribed) and indices 1.. are the rest of the
     * forward-cyclic order, already wrapped.
     */
    private static OptionalLong bruteForce(ConnGraph g, long v, Set<Long> subscribed) {
        List<Long> visits = g.tourVisitsFrom(v);
        for (int i = 0; i < visits.size(); i++) {
            long id = visits.get(i);
            if (subscribed.contains(id)) {
                return OptionalLong.of(id);
            }
        }
        return OptionalLong.empty();
    }

    private static void checkAllVertices(ConnGraph g, int n, Set<Long> subscribed, String context) {
        for (long v = 0; v < n; v++) {
            assertEquals(
                    context + " — query for vertex " + v,
                    bruteForce(g, v, subscribed),
                    g.nearestMatchingVertex(v, SUBSCRIBED));
        }
    }

    @Test
    public void matchesBruteForceUnderRandomChurn() {
        for (int seed = 0; seed < 40; seed++) {
            Random rnd = new Random(seed);
            int n = 2 + rnd.nextInt(11); // 2..12 vertices

            ConnGraph g = new ConnGraph(new OrAug());
            Set<Long> subscribed = new HashSet<>();
            // All vertices present from the start, initially unsubscribed.
            for (long v = 0; v < n; v++) {
                g.setVertexAugmentation(v, new Aug(false));
            }
            Set<Long> edges = new HashSet<>();

            checkAllVertices(g, n, subscribed, "seed " + seed + " initial");

            int ops = 40 + rnd.nextInt(40);
            for (int op = 0; op < ops; op++) {
                int roll = rnd.nextInt(100);
                if (roll < 45) {
                    // Add a random edge (heavy: drives the spanning-forest reroots that churn allVisits).
                    long a = rnd.nextInt(n);
                    long b = rnd.nextInt(n);
                    if (a != b && edges.add(edgeKey(a, b))) {
                        g.addEdge(a, b);
                    }
                } else if (roll < 75) {
                    // Remove a random existing edge.
                    if (!edges.isEmpty()) {
                        List<Long> keys = new ArrayList<>(edges);
                        long key = keys.get(rnd.nextInt(keys.size()));
                        edges.remove(key);
                        long a = key / 100000L;
                        long b = key % 100000L;
                        g.removeEdge(a, b);
                    }
                } else {
                    // Flip a random vertex's subscription.
                    long v = rnd.nextInt(n);
                    boolean sub = rnd.nextBoolean();
                    g.setVertexAugmentation(v, new Aug(sub));
                    if (sub) {
                        subscribed.add(v);
                    } else {
                        subscribed.remove(v);
                    }
                }
                checkAllVertices(g, n, subscribed, "seed " + seed + " after op " + op);
            }
        }
    }

    /**
     * Exercises the remove-from-graph / re-add path (removeVertexAugmentation on an edgeless vertex drops it entirely;
     * setVertexAugmentation re-creates it with a fresh initial node), alongside churn.
     */
    @Test
    public void matchesBruteForceWithVertexRemoval() {
        for (int seed = 100; seed < 130; seed++) {
            Random rnd = new Random(seed);
            int n = 2 + rnd.nextInt(9);

            ConnGraph g = new ConnGraph(new OrAug());
            Set<Long> subscribed = new HashSet<>();
            Set<Long> edges = new HashSet<>();
            for (long v = 0; v < n; v++) {
                g.setVertexAugmentation(v, new Aug(false));
            }

            int ops = 50 + rnd.nextInt(40);
            for (int op = 0; op < ops; op++) {
                int roll = rnd.nextInt(100);
                if (roll < 40) {
                    long a = rnd.nextInt(n);
                    long b = rnd.nextInt(n);
                    if (a != b && edges.add(edgeKey(a, b))) {
                        g.addEdge(a, b); // addEdge auto-creates absent endpoints
                    }
                } else if (roll < 65) {
                    if (!edges.isEmpty()) {
                        List<Long> keys = new ArrayList<>(edges);
                        long key = keys.get(rnd.nextInt(keys.size()));
                        edges.remove(key);
                        g.removeEdge(key / 100000L, key % 100000L);
                    }
                } else if (roll < 85) {
                    long v = rnd.nextInt(n);
                    boolean sub = rnd.nextBoolean();
                    g.setVertexAugmentation(v, new Aug(sub));
                    if (sub) {
                        subscribed.add(v);
                    } else {
                        subscribed.remove(v);
                    }
                } else {
                    // Drop a vertex's augmentation. If it has no edges, this removes it from the graph entirely.
                    long v = rnd.nextInt(n);
                    g.removeVertexAugmentation(v);
                    subscribed.remove(v);
                }
                // Brute force only cares about subscribed vertices; absent/unsubscribed vertices never match, and an
                // absent start yields empty on both sides. So checking all n labels is sound.
                checkAllVertices(g, n, subscribed, "seed " + seed + " after op " + op);
            }
        }
    }
}
