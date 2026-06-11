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
import it.unimi.dsi.fastutil.longs.LongSet;
import org.junit.Test;

import java.util.*;

import static org.junit.Assert.*;

/**
 * Fuzz stress test for ConnGraph. Performs random sequences of addEdge, removeEdge, connected,
 * componentSize, adjacentVertices, setVertexAugmentation, removeVertexAugmentation,
 * getComponentAugmentation, optimize, and clear operations, validating against a naive
 * reference implementation (union-find with adjacency tracking).
 */
public class ConnGraphFuzzTest {

    /**
     * Naive reference graph using adjacency sets and BFS for connectivity queries.
     * Used as the oracle to validate ConnGraph behavior.
     */
    private static class ReferenceGraph {
        private final Map<Long, Set<Long>> adj = new HashMap<>();
        private final Map<Long, Integer> augmentations = new HashMap<>();
        private final boolean hasAugmentation;

        ReferenceGraph(boolean hasAugmentation) {
            this.hasAugmentation = hasAugmentation;
        }

        private void ensureVertex(long v) {
            adj.computeIfAbsent(v, k -> new HashSet<>());
        }

        boolean addEdge(long v1, long v2) {
            ensureVertex(v1);
            ensureVertex(v2);
            if (adj.get(v1).contains(v2)) {
                return false;
            }
            adj.get(v1).add(v2);
            adj.get(v2).add(v1);
            return true;
        }

        boolean removeEdge(long v1, long v2) {
            Set<Long> a1 = adj.get(v1);
            if (a1 == null || !a1.contains(v2)) {
                return false;
            }
            a1.remove(v2);
            adj.get(v2).remove(v1);
            // Clean up vertices with no edges and no augmentation
            maybeRemove(v1);
            maybeRemove(v2);
            return true;
        }

        private void maybeRemove(long v) {
            Set<Long> neighbors = adj.get(v);
            if (neighbors != null && neighbors.isEmpty() && !augmentations.containsKey(v)) {
                adj.remove(v);
            }
        }

        boolean connected(long v1, long v2) {
            if (v1 == v2) return true;
            if (!adj.containsKey(v1) || !adj.containsKey(v2)) return false;
            // BFS
            Set<Long> visited = new HashSet<>();
            Queue<Long> queue = new ArrayDeque<>();
            visited.add(v1);
            queue.add(v1);
            while (!queue.isEmpty()) {
                long cur = queue.poll();
                if (cur == v2) return true;
                for (long neighbor : adj.getOrDefault(cur, Collections.emptySet())) {
                    if (visited.add(neighbor)) {
                        queue.add(neighbor);
                    }
                }
            }
            return false;
        }

        int componentSize(long v) {
            if (!adj.containsKey(v)) return 1; // isolated vertex
            Set<Long> visited = new HashSet<>();
            Queue<Long> queue = new ArrayDeque<>();
            visited.add(v);
            queue.add(v);
            while (!queue.isEmpty()) {
                long cur = queue.poll();
                for (long neighbor : adj.getOrDefault(cur, Collections.emptySet())) {
                    if (visited.add(neighbor)) {
                        queue.add(neighbor);
                    }
                }
            }
            return visited.size();
        }

        Set<Long> adjacentVertices(long v) {
            Set<Long> neighbors = adj.get(v);
            if (neighbors == null) return Collections.emptySet();
            return new HashSet<>(neighbors);
        }

        Integer setAugmentation(long v, int value) {
            ensureVertex(v);
            return augmentations.put(v, value);
        }

        Integer removeAugmentation(long v) {
            Integer old = augmentations.remove(v);
            maybeRemove(v);
            return old;
        }

        Integer getComponentAugmentationSum(long v) {
            // Find all vertices in the component, sum their augmentations
            Set<Long> component = getComponent(v);
            int sum = 0;
            boolean any = false;
            for (long member : component) {
                Integer aug = augmentations.get(member);
                if (aug != null) {
                    sum += aug;
                    any = true;
                }
            }
            return any ? sum : null;
        }

        private Set<Long> getComponent(long v) {
            Set<Long> visited = new HashSet<>();
            if (!adj.containsKey(v)) {
                visited.add(v);
                return visited;
            }
            Queue<Long> queue = new ArrayDeque<>();
            visited.add(v);
            queue.add(v);
            while (!queue.isEmpty()) {
                long cur = queue.poll();
                for (long neighbor : adj.getOrDefault(cur, Collections.emptySet())) {
                    if (visited.add(neighbor)) {
                        queue.add(neighbor);
                    }
                }
            }
            return visited;
        }

        void clear() {
            adj.clear();
            augmentations.clear();
        }
    }

    /**
     * Core fuzz test: random operations on a small vertex set, validated against naive reference.
     */
    @Test
    public void testFuzzBasicConnectivity() {
        for (long seed = 0; seed < 50; seed++) {
            Random random = new Random(seed);
            ConnGraph graph = new ConnGraph();
            ReferenceGraph ref = new ReferenceGraph(false);

            int numVertices = 20;

            for (int op = 0; op < 2000; op++) {
                int action = random.nextInt(7);
                long v1 = random.nextInt(numVertices);
                long v2 = random.nextInt(numVertices);

                switch (action) {
                    case 0: // addEdge
                    case 1: {
                        if (v1 == v2) break;
                        boolean expected = ref.addEdge(v1, v2);
                        boolean actual = graph.addEdge(v1, v2);
                        assertEquals("seed=" + seed + " op=" + op + " addEdge(" + v1 + "," + v2 + ")",
                                expected, actual);
                        break;
                    }
                    case 2: // removeEdge
                    case 3: {
                        if (v1 == v2) break;
                        boolean expected = ref.removeEdge(v1, v2);
                        boolean actual = graph.removeEdge(v1, v2);
                        assertEquals("seed=" + seed + " op=" + op + " removeEdge(" + v1 + "," + v2 + ")",
                                expected, actual);
                        break;
                    }
                    case 4: { // connected
                        boolean expected = ref.connected(v1, v2);
                        boolean actual = graph.connected(v1, v2);
                        assertEquals("seed=" + seed + " op=" + op + " connected(" + v1 + "," + v2 + ")",
                                expected, actual);
                        break;
                    }
                    case 5: { // componentSize
                        int expected = ref.componentSize(v1);
                        int actual = graph.componentSize(v1);
                        assertEquals("seed=" + seed + " op=" + op + " componentSize(" + v1 + ")",
                                expected, actual);
                        break;
                    }
                    case 6: { // adjacentVertices
                        Set<Long> expectedAdj = ref.adjacentVertices(v1);
                        LongSet actualAdj = graph.adjacentVertices(v1);
                        Set<Long> actualSet = new HashSet<>();
                        for (long l : actualAdj) actualSet.add(l);
                        assertEquals("seed=" + seed + " op=" + op + " adjacentVertices(" + v1 + ")",
                                expectedAdj, actualSet);
                        break;
                    }
                }
            }
        }
    }

    /**
     * Fuzz test with augmentation: random add/remove edges interleaved with set/remove augmentation,
     * validated against naive sum-based reference.
     */
    @Test
    public void testFuzzWithAugmentation() {
        Augmentation sumAug = (a, b) -> (Integer) a + (Integer) b;

        for (long seed = 0; seed < 50; seed++) {
            Random random = new Random(seed + 1000);
            ConnGraph graph = new ConnGraph(sumAug);
            ReferenceGraph ref = new ReferenceGraph(true);

            int numVertices = 15;

            for (int op = 0; op < 1500; op++) {
                int action = random.nextInt(9);
                long v1 = random.nextInt(numVertices);
                long v2 = random.nextInt(numVertices);

                switch (action) {
                    case 0:
                    case 1: { // addEdge
                        if (v1 == v2) break;
                        boolean expected = ref.addEdge(v1, v2);
                        boolean actual = graph.addEdge(v1, v2);
                        assertEquals("seed=" + seed + " op=" + op + " addEdge(" + v1 + "," + v2 + ")",
                                expected, actual);
                        break;
                    }
                    case 2: { // removeEdge
                        if (v1 == v2) break;
                        boolean expected = ref.removeEdge(v1, v2);
                        boolean actual = graph.removeEdge(v1, v2);
                        assertEquals("seed=" + seed + " op=" + op + " removeEdge(" + v1 + "," + v2 + ")",
                                expected, actual);
                        break;
                    }
                    case 3: { // connected
                        boolean expected = ref.connected(v1, v2);
                        boolean actual = graph.connected(v1, v2);
                        assertEquals("seed=" + seed + " op=" + op + " connected(" + v1 + "," + v2 + ")",
                                expected, actual);
                        break;
                    }
                    case 4: { // setVertexAugmentation
                        int value = random.nextInt(201) - 100;
                        Integer expectedOld = ref.setAugmentation(v1, value);
                        Object actualOld = graph.setVertexAugmentation(v1, value);
                        assertEquals("seed=" + seed + " op=" + op + " setAug(" + v1 + "," + value + ")",
                                expectedOld, actualOld);
                        break;
                    }
                    case 5: { // removeVertexAugmentation
                        Integer expectedOld = ref.removeAugmentation(v1);
                        Object actualOld = graph.removeVertexAugmentation(v1);
                        assertEquals("seed=" + seed + " op=" + op + " removeAug(" + v1 + ")",
                                expectedOld, actualOld);
                        break;
                    }
                    case 6: { // getComponentAugmentation
                        Integer expected = ref.getComponentAugmentationSum(v1);
                        Object actual = graph.getComponentAugmentation(v1);
                        assertEquals("seed=" + seed + " op=" + op + " getCompAug(" + v1 + ")",
                                expected, actual);
                        break;
                    }
                    case 7: { // componentSize
                        int expected = ref.componentSize(v1);
                        int actual = graph.componentSize(v1);
                        assertEquals("seed=" + seed + " op=" + op + " componentSize(" + v1 + ")",
                                expected, actual);
                        break;
                    }
                    case 8: { // optimize (no-op for correctness, but exercises internal restructuring)
                        graph.optimize();
                        break;
                    }
                }
            }
        }
    }

    /**
     * Stress test: larger graph with many edges added and removed in waves.
     * Validates connectivity after each wave.
     */
    @Test
    public void testFuzzWaveStress() {
        for (long seed = 0; seed < 10; seed++) {
            Random random = new Random(seed + 2000);
            ConnGraph graph = new ConnGraph();
            ReferenceGraph ref = new ReferenceGraph(false);

            int numVertices = 50;

            for (int wave = 0; wave < 20; wave++) {
                // Add a bunch of random edges
                int addCount = 20 + random.nextInt(30);
                for (int i = 0; i < addCount; i++) {
                    long v1 = random.nextInt(numVertices);
                    long v2 = random.nextInt(numVertices);
                    if (v1 == v2) continue;
                    boolean expected = ref.addEdge(v1, v2);
                    boolean actual = graph.addEdge(v1, v2);
                    assertEquals("seed=" + seed + " wave=" + wave + " add(" + v1 + "," + v2 + ")",
                            expected, actual);
                }

                // Validate connectivity for random pairs
                for (int i = 0; i < 30; i++) {
                    long v1 = random.nextInt(numVertices);
                    long v2 = random.nextInt(numVertices);
                    boolean expected = ref.connected(v1, v2);
                    boolean actual = graph.connected(v1, v2);
                    assertEquals("seed=" + seed + " wave=" + wave + " connected(" + v1 + "," + v2 + ")",
                            expected, actual);
                }

                // Remove some edges
                int removeCount = 10 + random.nextInt(20);
                for (int i = 0; i < removeCount; i++) {
                    long v1 = random.nextInt(numVertices);
                    long v2 = random.nextInt(numVertices);
                    if (v1 == v2) continue;
                    boolean expected = ref.removeEdge(v1, v2);
                    boolean actual = graph.removeEdge(v1, v2);
                    assertEquals("seed=" + seed + " wave=" + wave + " remove(" + v1 + "," + v2 + ")",
                            expected, actual);
                }

                // Validate connectivity again
                for (int i = 0; i < 30; i++) {
                    long v1 = random.nextInt(numVertices);
                    long v2 = random.nextInt(numVertices);
                    boolean expected = ref.connected(v1, v2);
                    boolean actual = graph.connected(v1, v2);
                    assertEquals("seed=" + seed + " wave=" + wave + " connected2(" + v1 + "," + v2 + ")",
                            expected, actual);
                }

                // Occasionally optimize or validate componentSize
                if (wave % 5 == 0) {
                    graph.optimize();
                }
                for (int i = 0; i < 10; i++) {
                    long v = random.nextInt(numVertices);
                    int expected = ref.componentSize(v);
                    int actual = graph.componentSize(v);
                    assertEquals("seed=" + seed + " wave=" + wave + " componentSize(" + v + ")",
                            expected, actual);
                }
            }
        }
    }

    /**
     * Fuzz test with clear(): exercises the clear operation at random points and
     * verifies the graph is properly reset.
     */
    @Test
    public void testFuzzWithClear() {
        for (long seed = 0; seed < 20; seed++) {
            Random random = new Random(seed + 3000);
            ConnGraph graph = new ConnGraph();
            ReferenceGraph ref = new ReferenceGraph(false);

            int numVertices = 15;

            for (int op = 0; op < 1000; op++) {
                int action = random.nextInt(10);

                if (action == 9) {
                    graph.clear();
                    ref.clear();
                    // Verify everything is disconnected
                    for (int i = 0; i < numVertices; i++) {
                        for (int j = i + 1; j < numVertices; j++) {
                            assertFalse("seed=" + seed + " op=" + op + " post-clear connected(" + i + "," + j + ")",
                                    graph.connected(i, j));
                        }
                    }
                    continue;
                }

                long v1 = random.nextInt(numVertices);
                long v2 = random.nextInt(numVertices);

                switch (action) {
                    case 0:
                    case 1:
                    case 2: { // addEdge (biased towards adding)
                        if (v1 == v2) break;
                        boolean expected = ref.addEdge(v1, v2);
                        boolean actual = graph.addEdge(v1, v2);
                        assertEquals("seed=" + seed + " op=" + op + " addEdge(" + v1 + "," + v2 + ")",
                                expected, actual);
                        break;
                    }
                    case 3:
                    case 4: { // removeEdge
                        if (v1 == v2) break;
                        boolean expected = ref.removeEdge(v1, v2);
                        boolean actual = graph.removeEdge(v1, v2);
                        assertEquals("seed=" + seed + " op=" + op + " removeEdge(" + v1 + "," + v2 + ")",
                                expected, actual);
                        break;
                    }
                    case 5:
                    case 6:
                    case 7: { // connected
                        boolean expected = ref.connected(v1, v2);
                        boolean actual = graph.connected(v1, v2);
                        assertEquals("seed=" + seed + " op=" + op + " connected(" + v1 + "," + v2 + ")",
                                expected, actual);
                        break;
                    }
                    case 8: { // optimize
                        graph.optimize();
                        break;
                    }
                }
            }
        }
    }

    /**
     * Targeted stress test: build a complete graph, then tear it down edge by edge,
     * verifying connectivity at each step.
     */
    @Test
    public void testFuzzBuildAndTeardown() {
        for (long seed = 0; seed < 10; seed++) {
            Random random = new Random(seed + 4000);
            ConnGraph graph = new ConnGraph();
            ReferenceGraph ref = new ReferenceGraph(false);

            int n = 30;

            // Build up edges in random order
            List<long[]> allEdges = new ArrayList<>();
            for (int i = 0; i < n; i++) {
                for (int j = i + 1; j < n; j++) {
                    allEdges.add(new long[]{i, j});
                }
            }
            Collections.shuffle(allEdges, random);

            // Add all edges
            for (long[] edge : allEdges) {
                assertTrue(ref.addEdge(edge[0], edge[1]));
                assertTrue(graph.addEdge(edge[0], edge[1]));
            }

            // Everything should be connected
            for (int i = 0; i < 50; i++) {
                long v1 = random.nextInt(n);
                long v2 = random.nextInt(n);
                assertTrue(graph.connected(v1, v2));
            }
            assertEquals(n, graph.componentSize(0));

            // Shuffle edges again for removal order
            Collections.shuffle(allEdges, random);

            // Remove edges one by one, checking connectivity
            for (int i = 0; i < allEdges.size(); i++) {
                long[] edge = allEdges.get(i);
                assertTrue(ref.removeEdge(edge[0], edge[1]));
                assertTrue(graph.removeEdge(edge[0], edge[1]));

                // Spot check connectivity
                if (i % 20 == 0) {
                    for (int j = 0; j < 20; j++) {
                        long v1 = random.nextInt(n);
                        long v2 = random.nextInt(n);
                        boolean expected = ref.connected(v1, v2);
                        boolean actual = graph.connected(v1, v2);
                        assertEquals("seed=" + seed + " step=" + i + " connected(" + v1 + "," + v2 + ")",
                                expected, actual);
                    }
                }
            }
        }
    }

    /**
     * Fuzz test targeting the rebuild path: rapidly grow and shrink the graph to trigger
     * internal rebuild operations.
     */
    @Test
    public void testFuzzRebuildTrigger() {
        for (long seed = 0; seed < 20; seed++) {
            Random random = new Random(seed + 5000);
            ConnGraph graph = new ConnGraph();
            ReferenceGraph ref = new ReferenceGraph(false);

            for (int cycle = 0; cycle < 15; cycle++) {
                int numVertices = 10 + random.nextInt(40);
                // Build a random spanning tree to ensure full connectivity
                for (int v = 1; v < numVertices; v++) {
                    int parent = random.nextInt(v);
                    ref.addEdge(v, parent);
                    graph.addEdge(v, parent);
                }
                // Add some extra random edges
                for (int i = 0; i < numVertices; i++) {
                    int v1 = random.nextInt(numVertices);
                    int v2 = random.nextInt(numVertices);
                    if (v1 == v2) continue;
                    boolean expected = ref.addEdge(v1, v2);
                    boolean actual = graph.addEdge(v1, v2);
                    assertEquals(expected, actual);
                }

                // Verify all connected
                for (int i = 0; i < 10; i++) {
                    long v1 = random.nextInt(numVertices);
                    long v2 = random.nextInt(numVertices);
                    assertTrue(graph.connected(v1, v2));
                }

                // Now tear it all down (triggers rebuild due to vertex count shrink)
                graph.clear();
                ref.clear();

                // Verify disconnected
                assertFalse(graph.connected(0, 1));
            }
        }
    }

    /**
     * Fuzz test with dense graph modifications: many parallel edges between same vertex groups,
     * stressing the multi-level forest structure.
     */
    @Test
    public void testFuzzDenseModifications() {
        for (long seed = 0; seed < 30; seed++) {
            Random random = new Random(seed + 6000);
            ConnGraph graph = new ConnGraph();
            ReferenceGraph ref = new ReferenceGraph(false);

            int numVertices = 12;

            // Phase 1: make it dense
            for (int i = 0; i < numVertices; i++) {
                for (int j = i + 1; j < numVertices; j++) {
                    if (random.nextInt(3) != 0) { // ~67% edge probability
                        ref.addEdge(i, j);
                        graph.addEdge(i, j);
                    }
                }
            }

            // Phase 2: random flips
            for (int op = 0; op < 500; op++) {
                int v1 = random.nextInt(numVertices);
                int v2 = random.nextInt(numVertices);
                if (v1 == v2) continue;

                // Try to remove; if absent, add
                boolean removed = ref.removeEdge(v1, v2);
                boolean actualRemoved = graph.removeEdge(v1, v2);
                assertEquals(removed, actualRemoved);
                if (!removed) {
                    boolean added = ref.addEdge(v1, v2);
                    boolean actualAdded = graph.addEdge(v1, v2);
                    assertEquals(added, actualAdded);
                }

                // Periodic full connectivity validation
                if (op % 50 == 0) {
                    for (int i = 0; i < numVertices; i++) {
                        for (int j = i + 1; j < numVertices; j++) {
                            assertEquals(
                                    "seed=" + seed + " op=" + op + " connected(" + i + "," + j + ")",
                                    ref.connected(i, j), graph.connected(i, j));
                        }
                    }
                }
            }
        }
    }

    /**
     * Fuzz test targeting augmentation with optimize interleaved.
     * Verifies that optimize does not corrupt augmentation state.
     */
    @Test
    public void testFuzzAugmentationWithOptimize() {
        Augmentation sumAug = (a, b) -> (Integer) a + (Integer) b;

        for (long seed = 0; seed < 20; seed++) {
            Random random = new Random(seed + 7000);
            ConnGraph graph = new ConnGraph(sumAug);
            ReferenceGraph ref = new ReferenceGraph(true);

            int numVertices = 20;

            for (int op = 0; op < 1000; op++) {
                int action = random.nextInt(10);
                long v1 = random.nextInt(numVertices);
                long v2 = random.nextInt(numVertices);

                switch (action) {
                    case 0:
                    case 1: { // addEdge
                        if (v1 == v2) break;
                        assertEquals(ref.addEdge(v1, v2), graph.addEdge(v1, v2));
                        break;
                    }
                    case 2: { // removeEdge
                        if (v1 == v2) break;
                        assertEquals(ref.removeEdge(v1, v2), graph.removeEdge(v1, v2));
                        break;
                    }
                    case 3: { // setVertexAugmentation
                        int value = random.nextInt(100);
                        assertEquals(ref.setAugmentation(v1, value), graph.setVertexAugmentation(v1, value));
                        break;
                    }
                    case 4: { // removeVertexAugmentation
                        assertEquals(ref.removeAugmentation(v1), graph.removeVertexAugmentation(v1));
                        break;
                    }
                    case 5:
                    case 6: { // getComponentAugmentation
                        assertEquals(
                                "seed=" + seed + " op=" + op + " getCompAug(" + v1 + ")",
                                ref.getComponentAugmentationSum(v1), graph.getComponentAugmentation(v1));
                        break;
                    }
                    case 7: { // connected
                        assertEquals(ref.connected(v1, v2), graph.connected(v1, v2));
                        break;
                    }
                    case 8: { // optimize
                        graph.optimize();
                        break;
                    }
                    case 9: { // componentSize
                        assertEquals(ref.componentSize(v1), graph.componentSize(v1));
                        break;
                    }
                }
            }

            // Final full validation
            for (int i = 0; i < numVertices; i++) {
                Integer expected = ref.getComponentAugmentationSum(i);
                Object actual = graph.getComponentAugmentation(i);
                assertEquals("seed=" + seed + " final getCompAug(" + i + ")", expected, actual);
            }
        }
    }

    /**
     * Stress test: long chain graph, remove edges from the middle, verify splits.
     */
    @Test
    public void testFuzzChainSplitsAndMerges() {
        for (long seed = 0; seed < 20; seed++) {
            Random random = new Random(seed + 8000);
            ConnGraph graph = new ConnGraph();
            ReferenceGraph ref = new ReferenceGraph(false);

            int chainLen = 100;

            // Build chain: 0-1-2-...-99
            for (int i = 0; i < chainLen - 1; i++) {
                ref.addEdge(i, i + 1);
                graph.addEdge(i, i + 1);
            }

            // Randomly remove and re-add edges in the chain
            for (int op = 0; op < 500; op++) {
                int pos = random.nextInt(chainLen - 1);
                if (random.nextBoolean()) {
                    boolean expected = ref.removeEdge(pos, pos + 1);
                    boolean actual = graph.removeEdge(pos, pos + 1);
                    assertEquals(expected, actual);
                } else {
                    boolean expected = ref.addEdge(pos, pos + 1);
                    boolean actual = graph.addEdge(pos, pos + 1);
                    assertEquals(expected, actual);
                }

                // Check a few random connectivity queries
                for (int i = 0; i < 5; i++) {
                    int v1 = random.nextInt(chainLen);
                    int v2 = random.nextInt(chainLen);
                    assertEquals(
                            "seed=" + seed + " op=" + op + " connected(" + v1 + "," + v2 + ")",
                            ref.connected(v1, v2), graph.connected(v1, v2));
                }
            }
        }
    }
}
