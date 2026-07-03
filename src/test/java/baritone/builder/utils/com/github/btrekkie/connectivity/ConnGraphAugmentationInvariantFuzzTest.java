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

import it.unimi.dsi.fastutil.longs.Long2ObjectOpenHashMap;
import org.junit.Test;

import java.lang.reflect.Field;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.Set;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

/**
 * Verifies the low-level augmentation bookkeeping that public nearest-match tests can miss: after random graph churn,
 * recompute every cached Euler-tour subtree augmentation from the actual tree nodes, and compare it to the stored
 * fields. The test augmentation intentionally makes ancillary visits non-null and non-idempotent, so missing, duplicate,
 * or stale ancillary contributions change the exact cached value.
 */
public class ConnGraphAugmentationInvariantFuzzTest {

    private static final Field VERTEX_INFO_FIELD;

    static {
        try {
            VERTEX_INFO_FIELD = ConnGraph.class.getDeclaredField("vertexInfo");
            VERTEX_INFO_FIELD.setAccessible(true);
        } catch (NoSuchFieldException e) {
            throw new ExceptionInInitializerError(e);
        }
    }

    private static final class NonIdempotentVisitAug implements Augmentation {
        @Override
        public Object combine(Object value1, Object value2) {
            return (Integer) value1 + (Integer) value2;
        }

        @Override
        public Object ancillaryVisitAugmentation(Object fullAugmentation) {
            return 1000 + (Integer) fullAugmentation;
        }
    }

    private static final class Recomputed {
        boolean hasAugmentation;
        Object augmentation;
        int size;
    }

    @SuppressWarnings("unchecked")
    private static Long2ObjectOpenHashMap<VertexInfo> vertexInfo(ConnGraph graph) {
        try {
            return (Long2ObjectOpenHashMap<VertexInfo>) VERTEX_INFO_FIELD.get(graph);
        } catch (IllegalAccessException e) {
            throw new AssertionError(e);
        }
    }

    private static Set<EulerTourNode> identityNodeSet() {
        return Collections.newSetFromMap(new IdentityHashMap<EulerTourNode, Boolean>());
    }

    private static Object combine(Augmentation augmentation, Object value1, Object value2) {
        Object result = augmentation.combine(value1, value2);
        if (result == null) {
            throw new AssertionError("test augmentation returned null");
        }
        return result;
    }

    private static Recomputed recomputeAndAssert(EulerTourNode node, String context) {
        Recomputed result = new Recomputed();
        if (node.isLeaf()) {
            assertEquals(context + " leaf size", 0, node.size);
            assertEquals(context + " leaf hasAugmentation", false, node.hasAugmentation);
            assertEquals(context + " leaf augmentation", null, node.augmentation);
            return result;
        }

        Recomputed left = recomputeAndAssert(node.left, context);
        Recomputed right = recomputeAndAssert(node.right, context);
        result.size = left.size + right.size + 1;
        assertEquals(context + " node size", result.size, node.size);

        Augmentation augmentation = node.augmentationFunc;
        if (augmentation != null) {
            if (left.hasAugmentation) {
                result.hasAugmentation = true;
                result.augmentation = left.augmentation;
            }
            if (node.vertex.hasAugmentation) {
                Object own;
                boolean ownContributes;
                if (node.vertex.arbitraryVisit == node) {
                    own = node.vertex.augmentation;
                    ownContributes = true;
                } else {
                    own = augmentation.ancillaryVisitAugmentation(node.vertex.augmentation);
                    ownContributes = own != null;
                }
                if (ownContributes) {
                    if (result.hasAugmentation) {
                        result.augmentation = combine(augmentation, result.augmentation, own);
                    } else {
                        result.hasAugmentation = true;
                        result.augmentation = own;
                    }
                }
            }
            if (right.hasAugmentation) {
                if (result.hasAugmentation) {
                    result.augmentation = combine(augmentation, result.augmentation, right.augmentation);
                } else {
                    result.hasAugmentation = true;
                    result.augmentation = right.augmentation;
                }
            }
        }

        assertEquals(context + " node hasAugmentation", result.hasAugmentation, node.hasAugmentation);
        assertEquals(context + " node augmentation", result.augmentation, node.augmentation);
        return result;
    }

    private static void collectVisits(EulerTourNode node, Map<EulerTourVertex, Set<EulerTourNode>> visitsByVertex) {
        if (node.isLeaf()) {
            return;
        }
        collectVisits(node.left, visitsByVertex);
        if (node.augmentationFunc != null) {
            Set<EulerTourNode> visits = visitsByVertex.get(node.vertex);
            if (visits == null) {
                visits = identityNodeSet();
                visitsByVertex.put(node.vertex, visits);
            }
            visits.add(node);
        }
        collectVisits(node.right, visitsByVertex);
    }

    private static void assertAugmentationsAreFresh(ConnGraph graph, String context) {
        Long2ObjectOpenHashMap<VertexInfo> infos = vertexInfo(graph);
        Set<EulerTourNode> roots = identityNodeSet();
        Map<EulerTourVertex, Set<EulerTourNode>> actualVisits = new IdentityHashMap<>();

        for (VertexInfo info : infos.values()) {
            EulerTourNode root = info.vertex.arbitraryVisit.root();
            if (roots.add(root)) {
                recomputeAndAssert(root, context);
                collectVisits(root, actualVisits);
            }
        }

        for (VertexInfo info : infos.values()) {
            EulerTourVertex vertex = info.vertex;
            Set<EulerTourNode> expectedVisits = actualVisits.get(vertex);
            if (expectedVisits == null) {
                expectedVisits = Collections.emptySet();
            }
            Set<EulerTourNode> actualVisitList = identityNodeSet();
            actualVisitList.addAll(vertex.allVisits);
            assertEquals(context + " allVisits for " + vertex.connVertexId, expectedVisits, actualVisitList);
            assertTrue(context + " arbitraryVisit is registered for " + vertex.connVertexId,
                    actualVisitList.contains(vertex.arbitraryVisit));
        }
    }

    private static long edgeKey(long a, long b) {
        long lo = Math.min(a, b);
        long hi = Math.max(a, b);
        return lo * 1000L + hi;
    }

    @Test
    public void ancillaryVisitAugmentationsStayFreshUnderRandomChurn() {
        for (int seed = 0; seed < 50; seed++) {
            Random random = new Random(9000 + seed);
            ConnGraph graph = new ConnGraph(new NonIdempotentVisitAug());
            Set<Long> edges = new HashSet<>();
            int vertexCount = 20;

            for (int op = 0; op < 500; op++) {
                int action = random.nextInt(100);
                long a = random.nextInt(vertexCount);
                long b = random.nextInt(vertexCount);
                String context = "seed=" + seed + " op=" + op + " action=" + action;

                if (action < 30) {
                    if (a != b && edges.add(edgeKey(a, b))) {
                        graph.addEdge(a, b);
                    }
                } else if (action < 55) {
                    if (!edges.isEmpty()) {
                        List<Long> edgeList = new ArrayList<>(edges);
                        long key = edgeList.get(random.nextInt(edgeList.size()));
                        edges.remove(key);
                        graph.removeEdge(key / 1000L, key % 1000L);
                    }
                } else if (action < 80) {
                    graph.setVertexAugmentation(a, random.nextInt(25) + 1);
                } else if (action < 95) {
                    graph.removeVertexAugmentation(a);
                } else {
                    graph.optimize();
                }

                assertAugmentationsAreFresh(graph, context);
            }
        }
    }
}
