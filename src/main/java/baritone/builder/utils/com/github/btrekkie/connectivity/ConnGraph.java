/*
 * This file was originally written by btrekkie under the MIT license, which is compatible with the LGPL license for this usage within Baritone
 * https://github.com/btrekkie/dynamic-connectivity/
 */

package baritone.builder.utils.com.github.btrekkie.connectivity;

import it.unimi.dsi.fastutil.longs.Long2ObjectOpenHashMap;
import it.unimi.dsi.fastutil.longs.LongSet;
import it.unimi.dsi.fastutil.longs.LongSets;

import java.util.ArrayList;
import java.util.List;
import java.util.OptionalLong;
import java.util.function.Predicate;

/**
 * Implements an undirected graph with dynamic connectivity. It supports adding and removing edges and determining
 * whether two vertices are connected - whether there is a path between them. Adding and removing edges take O(log^2 N)
 * amortized time with high probability, while checking whether two vertices are connected takes O(log N) time with high
 * probability. It uses O(V log V + E) space, where V is the number of vertices and E is the number of edges. Note that
 * a ConnVertex may appear in multiple ConnGraphs, with a different set of adjacent vertices in each graph.
 * <p>
 * ConnGraph optionally supports arbitrary augmentation. Each vertex may have an associated augmentation, or value.
 * Given a vertex V, ConnGraph can quickly report the result of combining the augmentations of all of the vertices in
 * the connected component containing V, using a combining function provided to the constructor. For example, if a
 * ConnGraph represents a game map, then given the location of the player, we can quickly determine the amount of gold
 * the player can access, or the strongest monster that can reach him. Augmentation does not affect the running time or
 * space of ConnGraph in terms of big O notation, assuming the augmentation function takes a constant amount of time and
 * the augmentation takes a constant amount of space. Retrieving the combined augmentation for a connected component
 * takes O(log N) time with high probability. (Although ConnGraph does not directly support augmenting edges, this can
 * also be accomplished, by imputing each edge's augmentation to an adjacent vertex.)
 * <p>
 * When a vertex no longer has any adjacent edges, and it has no augmentation information, ConnGraph stops keeping track
 * of the vertex. This reduces the time and space bounds of the ConnGraph, and it enables the ConnVertex to be garbage
 * collected. If you know you are finished with a vertex, and that vertex has an augmentation, then you should call
 * removeVertexAugmentation on the vertex, so that the graph can release it.
 * <p>
 * As a side note, it would be more proper if ConnGraph had a generic type parameter indicating the type of the
 * augmentation values. However, it is expected that it is more common not to use augmentation, so by not using a type
 * parameter, we make usage of the ConnGraph class more convenient and less confusing in the common case.
 */
/* ConnGraph is implemented using a data structure described in
 * https://dl.acm.org/doi/pdf/10.1145/276698.276715 (Holm, de Lichtenberg, and Thorup (1998): Poly-Logarithmic
 * Deterministic Fully-Dynamic Algorithms for Connectivity, Minimum Spanning Tree, 2-Edge, and Biconnectivity). However,
 * ConnGraph does not include the optimization of using a B-tree in the top level, so queries take O(log N) time rather
 * than O(log N / log log N) time.
 *
 * This implementation is actually based on a slightly modified description of the data structure given in
 * https://ocw.mit.edu/courses/6-851-advanced-data-structures-spring-2012/resources/session-20-dynamic-graphs-ii/ . We
 * keep the paper's level numbering convention: level 0 is the lowest level, and promotions go from level i to i + 1.
 * This implementation also uses a modified tree-size constraint (to simplify deleting vertices) and uses booleans in
 * place of explicit edge sets for ET-tree augmentation.
 *
 * Note that the data structure described in the video is faulty. In the procedure for deleting an edge, it directs us
 * to promote some edges. When we promote an edge from level i to level i + 1, we may need to add it to F_{i + 1} if
 * the endpoints were not already connected in G_{i + 1}. If done naively, this can violate the nesting invariant
 * F_i ⊇ F_{i + 1}. To fix this, before searching for a replacement edge at level i, ConnGraph first promotes all
 * level-i forest edges in the relevant tree to level i + 1 and adds them to F_{i + 1}, as in the original paper.
 * Afterwards, non-replacement edges found during the scan can be promoted to G_{i + 1} without also forcing changes in
 * F_{i + 1}. In order to do this efficiently, each vertex stores a second adjacency list, consisting of
 * the level-i edges that are in F_i. In addition, we augment each Euler tour tree node with a second boolean,
 * indicating whether the subtree rooted at the node contains a canonical visit to a vertex with at least one level-i
 * edge that is in F_i.
 *
 * The implementation of rerooting an Euler tour tree described in the video lecture appears to be incorrect as well. It
 * breaks the references to the vertices' first and last visits. To fix this, we do not store references to the
 * vertices' first and last visits. Instead, we have each vertex store a reference to an arbitrary visit to that vertex.
 * We also maintain edge objects for each of the edges in the Euler tours. Each such edge stores a pointer to the two
 * visits that precede the traversal of the edge in the Euler tour. These do not change when we perform a reroot. The
 * remove edge operation then requires a pointer to the edge object, rather than pointers to the vertices. Given the
 * edge object, we can splice out the range of nodes between the two visits that precede the edge.
 *
 * Rather than explicitly giving each edge a level number, levels are implicit through links from each level to the next
 * higher level. VertexInfo.vertex is the level-0 representation of a vertex. For purposes of analysis, the highest
 * level index is maxLevelSinceRebuild, the ceiling of log base 2 of the maximum number of vertices in the graph since
 * the last rebuild operation. Once the ratio between the maximum number of vertices since the last rebuild and the
 * current number of vertices becomes large enough, we rebuild the data structure. This ensures that the highest level
 * index is O(log V).
 *
 * Most methods' time bounds are probabilistic. For example, "connected" takes O(log N) time with high probability. The
 * reason they are probabilistic is that they involve hash lookups, using the vertexInfo and VertexInfo.edges hash maps.
 * Given that each ConnVertex has a random hash code, it is easy to demonstrate that lookups take O(1) expected time.
 * Furthermore, I claim that they take O(log N / log log N) time with high probability. This claim is sufficient to
 * establish that all time bounds that are at least O(log N / log log N) if we exclude hash lookups can be sustained if
 * we add the qualifier "with high probability."
 *
 * This claim is based on information presented in
 * https://ocw.mit.edu/courses/6-851-advanced-data-structures-spring-2012/resources/session-10-dictionaries/ . According
 * to that video, in a hash map with chaining, if the hash function is totally random, then the longest chain length is
 * O(log N / log log N) with high probability. A totally random hash function is a slightly different concept than
 * having ConnVertex.hashCode() return a random value, due to the particular definition of "hash function" used in the
 * video. Nevertheless, the analysis is the same. A random hashCode() implementation ultimately results in independently
 * hashing each entry to a random bucket, which is equivalent to a totally random hash function.
 *
 * However, the claim depends on certain features of the implementation of HashMap, gleaned from reading the source
 * code. In particular, it assumes that HashMap resolves collisions using chaining. (Newer versions of Java sometimes
 * store the entries that hash to the same bucket in binary search trees rather than linked lists, but this can't hurt
 * the asymptotic performance.) Note that the implementation of HashMap transforms the return value of hashCode(), by
 * "spreading" the higher-order bits to lower-order positions. However, this transform is a permutation of the integers.
 * If the input to a transform is selected uniformly at random, and the transform is a permutation, then the output also
 * has a uniform random distribution.
 */
public class ConnGraph {
    /**
     * The difference between ceiling of log base 2 of the maximum number of vertices in the graph since the last call
     * to rebuild() or clear() and ceiling of log base 2 of the current number of vertices, at or above which we call
     * rebuild(). (There is special handling for 0 vertices.)
     */
    private static final int REBUILD_CHANGE = 2;

    /**
     * The maximum number of vertices we can store in a ConnGraph. This is limited by the fact that EulerTourNode.size
     * is an int. Since the size of an Euler tour tree is one less than twice the number of vertices in the tree, the
     * number of vertices may be at most (int)((((long)Integer.MAX_VALUE) + 1) / 2).
     * <p>
     * Of course, we could simply change the "size" field to be a long. But more fundamentally, the number of vertices
     * is limited by the fact that vertexInfo and VertexInfo.edges use HashMaps. Using a HashMap becomes problematic at
     * around Integer.MAX_VALUE entries. HashMap buckets entries based on 32-bit hash codes, so in principle, it can
     * only hash the entries to at most 2^32 buckets. In order to support a significantly greater limit on the number of
     * vertices, we would need to use a more elaborate mapping approach.
     */
    private static final int MAX_VERTEX_COUNT = 1 << 30;

    /**
     * The augmentation function for the graph, if any.
     */
    private final Augmentation augmentation;

    /**
     * A map from each vertex in this graph to information about the vertex in this graph. If a vertex has no adjacent
     * edges and no associated augmentation, we remove it from vertexInfo, to save time and space. Lookups take O(1)
     * expected time and O(log N / log log N) time with high probability, because vertexInfo is a HashMap, and
     * ConnVertex.hashCode() returns a random integer.
     */
    private Long2ObjectOpenHashMap<VertexInfo> vertexInfo = new Long2ObjectOpenHashMap<>();

    /**
     * The maximum level index we currently allow (0 when the graph is empty).
     */
    private int maxLevelSinceRebuild;

    /**
     * Constructs a new ConnGraph with no augmentation.
     */
    public ConnGraph() {
        augmentation = null;
    }

    /**
     * Constructs an augmented ConnGraph, using the specified function to combine augmentation values.
     */
    public ConnGraph(Augmentation augmentation) {
        this.augmentation = augmentation;
    }

    /**
     * Equivalent implementation is contractually guaranteed.
     */
    private void assertIsAugmented() {
        if (augmentation == null) {
            throw new RuntimeException(
                    "You may only call augmentation-related methods on ConnGraph if the graph is augmented, i.e. if an " +
                            "Augmentation was passed to the constructor");
        }
    }

    /**
     * Returns the VertexInfo containing information about the specified vertex in this graph. If the vertex is not in
     * this graph (i.e. it does not have an entry in vertexInfo), this method adds it to the graph, and creates a
     * VertexInfo object for it.
     */
    private VertexInfo ensureInfo(long vertex) {
        VertexInfo info = vertexInfo.get(vertex);
        if (info != null) {
            return info;
        }

        if (vertexInfo.size() == MAX_VERTEX_COUNT) {
            throw new RuntimeException(
                    "Sorry, ConnGraph has too many vertices to perform this operation. ConnGraph does not support " +
                            "storing more than ~2^30 vertices at a time.");
        }

        EulerTourVertex eulerTourVertex = new EulerTourVertex();
        eulerTourVertex.connVertexId = vertex;
        EulerTourNode node = new EulerTourNode(eulerTourVertex, augmentation);
        eulerTourVertex.arbitraryVisit = node;
        node.left = EulerTourNode.LEAF;
        node.right = EulerTourNode.LEAF;
        node.augment();
        recordVisit(node);

        info = new VertexInfo(eulerTourVertex);
        vertexInfo.put(vertex, info);
        if (vertexInfo.size() > 1 << maxLevelSinceRebuild) {
            maxLevelSinceRebuild++;
        }
        return info;
    }

    /**
     * Takes the specified vertex out of this graph. We should call this method as soon as a vertex does not have any
     * adjacent edges and does not have any augmentation information. This method assumes that the vertex is currently
     * in the graph.
     */
    private void remove(long vertex) {
        vertexInfo.remove(vertex);
        if (vertexInfo.size() << REBUILD_CHANGE <= 1 << maxLevelSinceRebuild) {
            rebuild();
        }
    }

    /**
     * Collapses an adjacency list for a vertex's higher-level representation into the corresponding lower-level list.
     *
     * @param lowerLevelHead    The list head at level i.
     * @param higherLevelHead   The list head at level i + 1.
     * @param lowerLevelVertex  The level-i representation of the vertex.
     * @param higherLevelVertex The level-(i + 1) representation of the vertex.
     * @return The head of the merged level-i list.
     */
    private ConnEdge collapseEdgeList(
            ConnEdge lowerLevelHead, ConnEdge higherLevelHead,
            EulerTourVertex lowerLevelVertex, EulerTourVertex higherLevelVertex) {
        if (higherLevelHead == null) {
            return lowerLevelHead;
        }

        ConnEdge prevHigherEdge = null;
        ConnEdge higherEdge = higherLevelHead;
        while (higherEdge != null) {
            prevHigherEdge = higherEdge;
            if (higherEdge.vertex1 == higherLevelVertex) {
                higherEdge.vertex1 = lowerLevelVertex;
                higherEdge = higherEdge.next1;
            } else {
                higherEdge.vertex2 = lowerLevelVertex;
                higherEdge = higherEdge.next2;
            }
        }

        if (prevHigherEdge.vertex1 == lowerLevelVertex) {
            prevHigherEdge.next1 = lowerLevelHead;
        } else {
            prevHigherEdge.next2 = lowerLevelHead;
        }
        if (lowerLevelHead != null) {
            if (lowerLevelHead.vertex1 == lowerLevelVertex) {
                lowerLevelHead.prev1 = prevHigherEdge;
            } else {
                lowerLevelHead.prev2 = prevHigherEdge;
            }
        }
        return higherLevelHead;
    }

    /**
     * Equivalent implementation is contractually guaranteed.
     */
    private void augmentAncestors(EulerTourNode node) {
        for (EulerTourNode parent = node; parent != null; parent = parent.parent) {
            if (!parent.augment()) {
                break;
            }
        }
    }

    /**
     * Records that the specified node is a visit of its vertex, so that setVertexAugmentation can later re-augment
     * from it (see EulerTourVertex.allVisits). A no-op except for level-0 nodes of an augmented graph - which are
     * exactly the nodes whose augmentationFunc is non-null - since that is the only place a user augmentation lives.
     * Call this whenever a new EulerTourNode is created.
     */
    private static void recordVisit(EulerTourNode node) {
        if (node.augmentationFunc != null) {
            node.vertex.allVisits.add(node);
        }
    }

    /**
     * Undoes {@link #recordVisit}. Call this whenever an EulerTourNode is removed from its tree.
     */
    private static void forgetVisit(EulerTourNode node) {
        if (node.augmentationFunc != null) {
            node.vertex.allVisits.remove(node);
        }
    }

    /**
     * Re-augments the path to the root from every visit of the specified (level-0) vertex. Required after the vertex's
     * augmentation value changes, because - unlike a structural splice, which re-augments through EulerTourNode.augment
     * as it rewires nodes - a value change touches no node structurally, yet every visit's contribution may have
     * changed (see Augmentation.ancillaryVisitAugmentation). With the default ancillary contribution only the canonical
     * visit's path actually changes; the others' augment() returns false immediately, so this stays cheap.
     */
    private void reaugmentAllVisits(EulerTourVertex vertex) {
        for (EulerTourNode visit : vertex.allVisits) {
            augmentAncestors(visit);
        }
    }

    /**
     * Equivalent implementation is contractually guaranteed.
     * <p>
     * This method is useful for when an EulerTourVertex's lists (graphListHead or forestListHead) or arbitrary visit
     * change, as these affect the hasGraphEdge and hasForestEdge augmentations.
     */
    private void augmentAncestorFlags(EulerTourNode node) {
        for (EulerTourNode parent = node; parent != null; parent = parent.parent) {
            if (!parent.augmentFlags()) {
                break;
            }
        }
    }

    /**
     * Rebuilds the data structure so that the number of levels is at most the ceiling of log base 2 of the number of
     * vertices in the graph (or zero in the case of zero vertices). The current implementation of rebuild() takes
     * O(V + E) time, assuming a constant difference between maxLevelSinceRebuild and the result of the
     * logarithm.
     */
    private void rebuild() {
        // Rebuild by collapsing the deleteCount levels immediately above level 0 into level 0

        if (vertexInfo.isEmpty()) {
            maxLevelSinceRebuild = 0;
            return;
        }
        int deleteCount = 0;
        while (2 * vertexInfo.size() <= 1 << maxLevelSinceRebuild) {
            maxLevelSinceRebuild--;
            deleteCount++;
        }
        if (deleteCount == 0) {
            return;
        }

        for (VertexInfo info : vertexInfo.values()) {
            EulerTourVertex levelZeroVertex = info.vertex;
            EulerTourVertex higherLevelVertex = levelZeroVertex;
            for (int i = 0; i < deleteCount; i++) {
                higherLevelVertex = higherLevelVertex.higherLevelVertex;
                if (higherLevelVertex == null) {
                    break;
                }

                levelZeroVertex.graphListHead =
                        collapseEdgeList(
                                levelZeroVertex.graphListHead, higherLevelVertex.graphListHead,
                                levelZeroVertex, higherLevelVertex);
                if (higherLevelVertex.forestListHead != null) {
                    // Change the eulerTourEdge links
                    ConnEdge higherEdge = higherLevelVertex.forestListHead;
                    while (higherEdge != null) {
                        if (higherEdge.vertex1 == higherLevelVertex) {
                            // We'll address this edge when we visit higherEdge.vertex2
                            higherEdge = higherEdge.next1;
                        } else {
                            EulerTourEdge edge = higherEdge.eulerTourEdge.lowerLevelEdge;
                            for (int j = 0; j < i; j++) {
                                edge = edge.lowerLevelEdge;
                            }
                            higherEdge.eulerTourEdge = edge;
                            higherEdge = higherEdge.next2;
                        }
                    }

                    levelZeroVertex.forestListHead =
                            collapseEdgeList(
                                    levelZeroVertex.forestListHead, higherLevelVertex.forestListHead,
                                    levelZeroVertex, higherLevelVertex);
                }
            }

            if (higherLevelVertex != null) {
                higherLevelVertex = higherLevelVertex.higherLevelVertex;
            }
            levelZeroVertex.higherLevelVertex = higherLevelVertex;
            if (higherLevelVertex != null) {
                higherLevelVertex.lowerLevelVertex = levelZeroVertex;
            }
            augmentAncestorFlags(levelZeroVertex.arbitraryVisit);
        }
    }

    /**
     * Adds the specified edge to the graph adjacency list of edge.vertex1, as in EulerTourVertex.graphListHead.
     * Assumes it is not currently in any lists, except possibly the graph adjacency list of edge.vertex2.
     */
    private void addToGraphLinkedList1(ConnEdge edge) {
        edge.prev1 = null;
        edge.next1 = edge.vertex1.graphListHead;
        if (edge.next1 != null) {
            if (edge.next1.vertex1 == edge.vertex1) {
                edge.next1.prev1 = edge;
            } else {
                edge.next1.prev2 = edge;
            }
        }
        edge.vertex1.graphListHead = edge;
    }

    /**
     * Adds the specified edge to the graph adjacency list of edge.vertex2, as in EulerTourVertex.graphListHead.
     * Assumes it is not currently in any lists, except possibly the graph adjacency list of edge.vertex1.
     */
    private void addToGraphLinkedList2(ConnEdge edge) {
        edge.prev2 = null;
        edge.next2 = edge.vertex2.graphListHead;
        if (edge.next2 != null) {
            if (edge.next2.vertex1 == edge.vertex2) {
                edge.next2.prev1 = edge;
            } else {
                edge.next2.prev2 = edge;
            }
        }
        edge.vertex2.graphListHead = edge;
    }

    /**
     * Adds the specified edge to the graph adjacency lists of edge.vertex1 and edge.vertex2, as in
     * EulerTourVertex.graphListHead. Assumes it is not currently in any lists.
     */
    private void addToGraphLinkedLists(ConnEdge edge) {
        addToGraphLinkedList1(edge);
        addToGraphLinkedList2(edge);
    }

    /**
     * Adds the specified edge to the forest adjacency lists of edge.vertex1 and edge.vertex2, as in
     * EulerTourVertex.forestListHead. Assumes it is not currently in any lists.
     */
    private void addToForestLinkedLists(ConnEdge edge) {
        edge.prev1 = null;
        edge.next1 = edge.vertex1.forestListHead;
        if (edge.next1 != null) {
            if (edge.next1.vertex1 == edge.vertex1) {
                edge.next1.prev1 = edge;
            } else {
                edge.next1.prev2 = edge;
            }
        }
        edge.vertex1.forestListHead = edge;

        edge.prev2 = null;
        edge.next2 = edge.vertex2.forestListHead;
        if (edge.next2 != null) {
            if (edge.next2.vertex1 == edge.vertex2) {
                edge.next2.prev1 = edge;
            } else {
                edge.next2.prev2 = edge;
            }
        }
        edge.vertex2.forestListHead = edge;
    }

    /**
     * Removes the specified edge from an adjacency list of edge.vertex1, as in graphListHead and forestListHead.
     * Assumes it is initially in exactly one of the lists for edge.vertex1.
     */
    private void removeFromLinkedList1(ConnEdge edge) {
        if (edge.prev1 != null) {
            if (edge.prev1.vertex1 == edge.vertex1) {
                edge.prev1.next1 = edge.next1;
            } else {
                edge.prev1.next2 = edge.next1;
            }
        } else if (edge == edge.vertex1.graphListHead) {
            edge.vertex1.graphListHead = edge.next1;
        } else {
            edge.vertex1.forestListHead = edge.next1;
        }
        if (edge.next1 != null) {
            if (edge.next1.vertex1 == edge.vertex1) {
                edge.next1.prev1 = edge.prev1;
            } else {
                edge.next1.prev2 = edge.prev1;
            }
        }
    }

    /**
     * Removes the specified edge from an adjacency list of edge.vertex2, as in graphListHead and forestListHead.
     * Assumes it is initially in exactly one of the lists for edge.vertex2.
     */
    private void removeFromLinkedList2(ConnEdge edge) {
        if (edge.prev2 != null) {
            if (edge.prev2.vertex1 == edge.vertex2) {
                edge.prev2.next1 = edge.next2;
            } else {
                edge.prev2.next2 = edge.next2;
            }
        } else if (edge == edge.vertex2.graphListHead) {
            edge.vertex2.graphListHead = edge.next2;
        } else {
            edge.vertex2.forestListHead = edge.next2;
        }
        if (edge.next2 != null) {
            if (edge.next2.vertex1 == edge.vertex2) {
                edge.next2.prev1 = edge.prev2;
            } else {
                edge.next2.prev2 = edge.prev2;
            }
        }
    }

    /**
     * Removes the specified edge from the adjacency lists of edge.vertex1 and edge.vertex2, as in graphListHead and
     * forestListHead. Assumes it is initially in exactly one of the lists for edge.vertex1 and exactly one of the lists
     * for edge.vertex2.
     */
    private void removeFromLinkedLists(ConnEdge edge) {
        removeFromLinkedList1(edge);
        removeFromLinkedList2(edge);
    }

    /**
     * Add an edge between the specified vertices to the Euler tour forest F_i. Assumes that the edge's endpoints are
     * initially in separate trees. Returns the created edge.
     */
    private EulerTourEdge addForestEdge(EulerTourVertex vertex1, EulerTourVertex vertex2) {
        // We need to be careful about where we split and where we add and remove nodes, so as to avoid breaking any
        // EulerTourEdge.visit* fields
        EulerTourNode root = vertex2.arbitraryVisit.root();
        EulerTourNode max = root.max();
        if (max.vertex != vertex2) {
            // Reroot
            forgetVisit(max);
            root = max.remove();
            if (max.vertex.arbitraryVisit == max) {
                EulerTourNode min = root.min();
                max.vertex.arbitraryVisit = min;
                augmentAncestors(min);
            }
            EulerTourNode[] splitRoots = root.split(vertex2.arbitraryVisit);
            root = splitRoots[1].concatenate(splitRoots[0]);
            EulerTourNode newNode = new EulerTourNode(vertex2, root.augmentationFunc);
            recordVisit(newNode);
            newNode.left = EulerTourNode.LEAF;
            newNode.right = EulerTourNode.LEAF;
            newNode.isRed = true;
            EulerTourNode parent = root.max();
            parent.right = newNode;
            newNode.parent = parent;
            root = newNode.fixInsertion();
            max = newNode;
        }

        EulerTourNode[] splitRoots = vertex1.arbitraryVisit.root().split(vertex1.arbitraryVisit);
        EulerTourNode before = splitRoots[0];
        EulerTourNode after = splitRoots[1];
        EulerTourNode newNode = new EulerTourNode(vertex1, root.augmentationFunc);
        recordVisit(newNode);
        before.concatenate(root, newNode).concatenate(after);
        return new EulerTourEdge(newNode, max);
    }

    /**
     * Removes the specified edge from the Euler tour forest F_i.
     */
    private void removeForestEdge(EulerTourEdge edge) {
        EulerTourNode firstNode;
        EulerTourNode secondNode;
        if (edge.visit1.compareTo(edge.visit2) < 0) {
            firstNode = edge.visit1;
            secondNode = edge.visit2;
        } else {
            firstNode = edge.visit2;
            secondNode = edge.visit1;
        }

        EulerTourNode secondNodeSuccessor = secondNode.successor();
        if (firstNode.vertex.arbitraryVisit == firstNode) {
            EulerTourNode successor = secondNodeSuccessor;
            firstNode.vertex.arbitraryVisit = successor;
            augmentAncestors(firstNode);
            augmentAncestors(successor);
        }

        EulerTourNode root = firstNode.root();
        EulerTourNode[] firstSplitRoots = root.split(firstNode);
        EulerTourNode before = firstSplitRoots[0];
        EulerTourNode[] secondSplitRoots = firstSplitRoots[1].split(secondNodeSuccessor);
        before.concatenate(secondSplitRoots[1]);
        forgetVisit(firstNode);
        firstNode.removeWithoutGettingRoot();
    }

    /**
     * Adds the specified edge to the edge map for srcInfo (srcInfo.edges). Assumes that the edge is not currently in
     * the map.
     *
     * @param edge       The edge.
     * @param srcInfo    The source vertex's info.
     * @param destVertex The destination vertex, i.e. the edge's key in srcInfo.edges.
     */
    private void addToEdgeMap(ConnEdge edge, VertexInfo srcInfo, long destVertex) {
        srcInfo.edges.put(destVertex, edge);
    }

    @Deprecated
    public boolean addEdge(ConnVertex connVertex1, ConnVertex connVertex2) {
        return addEdge(connVertex1.getIdentity(), connVertex2.getIdentity());
    }

    /**
     * Adds an edge between the specified vertices, if such an edge is not already present. Taken together with
     * removeEdge, this method takes O(log^2 N) amortized time with high probability.
     *
     * @return Whether there was no edge between the vertices.
     */
    public boolean addEdge(long connVertex1, long connVertex2) {
        if (connVertex1 == connVertex2) {
            throw new IllegalArgumentException("Self-loops are not allowed");
        }
        if (vertexInfo.size() >= MAX_VERTEX_COUNT - 1) {
            throw new RuntimeException(
                    "Sorry, ConnGraph has too many vertices to perform this operation. ConnGraph does not support " +
                            "storing more than ~2^30 vertices at a time.");
        }
        VertexInfo info1 = ensureInfo(connVertex1);
        if (info1.edges.containsKey(connVertex2)) {
            return false;
        }
        VertexInfo info2 = ensureInfo(connVertex2);

        EulerTourVertex vertex1 = info1.vertex;
        EulerTourVertex vertex2 = info2.vertex;
        ConnEdge edge = new ConnEdge(vertex1, vertex2);

        if (vertex1.arbitraryVisit.root() == vertex2.arbitraryVisit.root()) {
            addToGraphLinkedLists(edge);
            augmentAncestorFlags(vertex1.arbitraryVisit);
            augmentAncestorFlags(vertex2.arbitraryVisit);
        } else {
            addToForestLinkedLists(edge);
            augmentAncestorFlags(vertex1.arbitraryVisit);
            augmentAncestorFlags(vertex2.arbitraryVisit);
            edge.eulerTourEdge = addForestEdge(vertex1, vertex2);
        }

        addToEdgeMap(edge, info1, connVertex2);
        addToEdgeMap(edge, info2, connVertex1);
        return true;
    }

    /**
     * Returns vertex.higherLevelVertex. If it is null, creates a new level-(i + 1) representation and returns it.
     */
    private EulerTourVertex ensureHigherLevelVertex(EulerTourVertex vertex) {
        EulerTourVertex higherLevelVertex = vertex.higherLevelVertex;
        if (higherLevelVertex == null) {
            higherLevelVertex = new EulerTourVertex();
            higherLevelVertex.connVertexId = vertex.connVertexId;
            EulerTourNode higherLevelNode = new EulerTourNode(higherLevelVertex, null);
            higherLevelVertex.arbitraryVisit = higherLevelNode;
            vertex.higherLevelVertex = higherLevelVertex;
            higherLevelVertex.lowerLevelVertex = vertex;

            higherLevelNode.left = EulerTourNode.LEAF;
            higherLevelNode.right = EulerTourNode.LEAF;
            higherLevelNode.augment();
        }
        return higherLevelVertex;
    }

    /**
     * Promotes all level-i forest edges in the tree rooted at root to level i + 1, adding them to F_{i + 1}.
     */
    private void promoteForestEdges(EulerTourNode root) {
        // Iterate over all of the nodes that have hasForestEdge == true
        if (!root.hasForestEdge || root.size == 1) {
            return;
        }
        EulerTourNode node;
        for (node = root; node.left.hasForestEdge; node = node.left) ;
        while (node != null) {
            EulerTourVertex vertex = node.vertex;
            ConnEdge edge = vertex.forestListHead;
            if (edge != null) {
                EulerTourVertex higherLevelVertex = ensureHigherLevelVertex(vertex);
                ConnEdge prevEdge = null;
                while (edge != null) {
                    if (edge.vertex2 == vertex || edge.vertex2 == higherLevelVertex) {
                        // We address this edge when we visit edge.vertex1
                        prevEdge = edge;
                        edge = edge.next2;
                    } else {
                        edge.vertex1 = higherLevelVertex;
                        edge.vertex2 = ensureHigherLevelVertex(edge.vertex2);
                        EulerTourEdge higherLevelEdge = addForestEdge(edge.vertex1, edge.vertex2);
                        higherLevelEdge.lowerLevelEdge = edge.eulerTourEdge;
                        edge.eulerTourEdge = higherLevelEdge;
                        prevEdge = edge;
                        edge = edge.next1;
                    }
                }

                // Prepend vertex.forestListHead to the beginning of higherLevelVertex.forestListHead
                if (prevEdge.vertex1 == higherLevelVertex) {
                    prevEdge.next1 = higherLevelVertex.forestListHead;
                } else {
                    prevEdge.next2 = higherLevelVertex.forestListHead;
                }
                if (higherLevelVertex.forestListHead != null) {
                    if (higherLevelVertex.forestListHead.vertex1 == higherLevelVertex) {
                        higherLevelVertex.forestListHead.prev1 = prevEdge;
                    } else {
                        higherLevelVertex.forestListHead.prev2 = prevEdge;
                    }
                }
                higherLevelVertex.forestListHead = vertex.forestListHead;
                vertex.forestListHead = null;
                augmentAncestorFlags(higherLevelVertex.arbitraryVisit);
            }

            // Iterate to the next node with hasForestEdge == true, clearing hasForestEdge as we go
            if (node.right.hasForestEdge) {
                for (node = node.right; node.left.hasForestEdge; node = node.left) ;
            } else {
                node.hasForestEdge = false;
                while (node.parent != null && node.parent.right == node) {
                    node = node.parent;
                    node.hasForestEdge = false;
                }
                node = node.parent;
            }
        }
    }

    /**
     * Searches for a level-i edge connecting a vertex in the tree rooted at the specified node to a vertex in another
     * tree, where i is the level of the tree. This is a "replacement" edge because it replaces the edge that was
     * previously connecting the two trees. Any level-i edge encountered that does not leave the tree is promoted to
     * level i + 1 and added to G_{i + 1}. This method assumes that root.hasForestEdge is false.
     *
     * @param root The root of the tree.
     * @return The replacement edge, or null if there is no replacement edge.
     */
    private ConnEdge findReplacementEdge(EulerTourNode root) {
        // Iterate over all of the nodes that have hasGraphEdge == true
        if (!root.hasGraphEdge) {
            return null;
        }
        EulerTourNode node;
        for (node = root; node.left.hasGraphEdge; node = node.left) ;
        while (node != null) {
            EulerTourVertex vertex = node.vertex;
            ConnEdge edge = vertex.graphListHead;
            if (edge != null) {
                ConnEdge replacementEdge = null;
                ConnEdge prevEdge = null;
                while (edge != null) {
                    EulerTourVertex adjVertex;
                    ConnEdge nextEdge;
                    if (edge.vertex1 == vertex) {
                        adjVertex = edge.vertex2;
                        nextEdge = edge.next1;
                    } else {
                        adjVertex = edge.vertex1;
                        nextEdge = edge.next2;
                    }

                    if (adjVertex.arbitraryVisit.root() != root) {
                        replacementEdge = edge;
                        break;
                    }

                    // Remove the edge from the adjacency list of adjVertex. We will remove it from the adjacency list
                    // of "vertex" later.
                    if (edge.vertex1 == adjVertex) {
                        removeFromLinkedList1(edge);
                    } else {
                        removeFromLinkedList2(edge);
                    }
                    augmentAncestorFlags(adjVertex.arbitraryVisit);

                    // Promote the edge from level i to level i + 1
                    edge.vertex1 = ensureHigherLevelVertex(edge.vertex1);
                    edge.vertex2 = ensureHigherLevelVertex(edge.vertex2);

                    // Add the edge to the adjacency list of adjVertex.higherLevelVertex. We will add it to the adjacency list
                    // of higherLevelVertex later.
                    if (edge.vertex1 != vertex.higherLevelVertex) {
                        addToGraphLinkedList1(edge);
                    } else {
                        addToGraphLinkedList2(edge);
                    }
                    augmentAncestorFlags(adjVertex.higherLevelVertex.arbitraryVisit);

                    prevEdge = edge;
                    edge = nextEdge;
                }

                // Prepend the linked list up to prevEdge to the beginning of vertex.higherLevelVertex.graphListHead
                if (prevEdge != null) {
                    EulerTourVertex higherLevelVertex = vertex.higherLevelVertex;
                    if (prevEdge.vertex1 == higherLevelVertex) {
                        prevEdge.next1 = higherLevelVertex.graphListHead;
                    } else {
                        prevEdge.next2 = higherLevelVertex.graphListHead;
                    }
                    if (higherLevelVertex.graphListHead != null) {
                        if (higherLevelVertex.graphListHead.vertex1 == higherLevelVertex) {
                            higherLevelVertex.graphListHead.prev1 = prevEdge;
                        } else {
                            higherLevelVertex.graphListHead.prev2 = prevEdge;
                        }
                    }
                    higherLevelVertex.graphListHead = vertex.graphListHead;
                    augmentAncestorFlags(higherLevelVertex.arbitraryVisit);
                }
                vertex.graphListHead = edge;
                if (edge == null) {
                    augmentAncestorFlags(vertex.arbitraryVisit);
                } else if (edge.vertex1 == vertex) {
                    edge.prev1 = null;
                } else {
                    edge.prev2 = null;
                }

                if (replacementEdge != null) {
                    return replacementEdge;
                }
            }

            // Iterate to the next node with hasGraphEdge == true. Note that hasGraphEdge can change as edges are
            // promoted.
            if (node.right.hasGraphEdge) {
                for (node = node.right; node.left.hasGraphEdge; node = node.left) ;
            } else {
                while (node.parent != null && (node.parent.right == node || !node.parent.hasGraphEdge)) {
                    node = node.parent;
                }
                node = node.parent;
            }
        }
        return null;
    }

    /**
     * Removes the edge from srcInfo to destVertex from the edge map for srcInfo (srcInfo.edges), if it is present.
     */
    private void removeFromEdgeMap(VertexInfo srcInfo, long destVertex) {
        srcInfo.edges.remove(destVertex);
    }

    @Deprecated
    public boolean removeEdge(ConnVertex vertex1, ConnVertex vertex2) {
        return removeEdge(vertex1.getIdentity(), vertex2.getIdentity());
    }

    /**
     * Removes the edge between the specified vertices, if there is such an edge. Taken together with addEdge, this
     * method takes O(log^2 N) amortized time with high probability.
     *
     * @return Whether there was an edge between the vertices.
     */
    public boolean removeEdge(long vertex1, long vertex2) {
        if (vertex1 == vertex2) {
            throw new IllegalArgumentException("Self-loops are not allowed");
        }

        VertexInfo info1 = vertexInfo.get(vertex1);
        if (info1 == null) {
            return false;
        }
        ConnEdge edge = info1.edges.remove(vertex2);
        if (edge == null) {
            return false;
        }
        VertexInfo info2 = vertexInfo.get(vertex2);
        removeFromEdgeMap(info2, vertex1);

        removeFromLinkedLists(edge);
        augmentAncestorFlags(edge.vertex1.arbitraryVisit);
        augmentAncestorFlags(edge.vertex2.arbitraryVisit);

        if (edge.eulerTourEdge != null) {
            for (EulerTourEdge levelEdge = edge.eulerTourEdge; levelEdge != null; levelEdge = levelEdge.lowerLevelEdge) {
                removeForestEdge(levelEdge);
            }
            edge.eulerTourEdge = null;

            // Search for a replacement edge
            ConnEdge replacementEdge = null;
            EulerTourVertex levelVertex1 = edge.vertex1;
            EulerTourVertex levelVertex2 = edge.vertex2;
            while (levelVertex1 != null) {
                EulerTourNode root1 = levelVertex1.arbitraryVisit.root();
                EulerTourNode root2 = levelVertex2.arbitraryVisit.root();

                // Optimization: if hasGraphEdge is false for one of the roots, then there definitely isn't a
                // replacement edge at this level
                if (root1.hasGraphEdge && root2.hasGraphEdge) {
                    EulerTourNode root;
                    if (root1.size < root2.size) {
                        root = root1;
                    } else {
                        root = root2;
                    }

                    promoteForestEdges(root);
                    replacementEdge = findReplacementEdge(root);
                    if (replacementEdge != null) {
                        break;
                    }
                }

                // To save space, get rid of trees with one node
                if (root1.size == 1 && levelVertex1.lowerLevelVertex != null) {
                    levelVertex1.lowerLevelVertex.higherLevelVertex = null;
                }
                if (root2.size == 1 && levelVertex2.lowerLevelVertex != null) {
                    levelVertex2.lowerLevelVertex.higherLevelVertex = null;
                }

                levelVertex1 = levelVertex1.lowerLevelVertex;
                levelVertex2 = levelVertex2.lowerLevelVertex;
            }

            if (replacementEdge != null) {
                // Add the replacement edge to all forests F_j for j <= current level
                removeFromLinkedLists(replacementEdge);
                addToForestLinkedLists(replacementEdge);
                EulerTourVertex replacementVertex1 = replacementEdge.vertex1;
                EulerTourVertex replacementVertex2 = replacementEdge.vertex2;
                augmentAncestorFlags(replacementVertex1.arbitraryVisit);
                augmentAncestorFlags(replacementVertex2.arbitraryVisit);
                EulerTourEdge previousLevelEdge = null;
                while (replacementVertex1 != null) {
                    EulerTourEdge levelEdge = addForestEdge(replacementVertex1, replacementVertex2);
                    if (previousLevelEdge == null) {
                        replacementEdge.eulerTourEdge = levelEdge;
                    } else {
                        previousLevelEdge.lowerLevelEdge = levelEdge;
                    }

                    previousLevelEdge = levelEdge;
                    replacementVertex1 = replacementVertex1.lowerLevelVertex;
                    replacementVertex2 = replacementVertex2.lowerLevelVertex;
                }
            }
        }

        if (info1.edges.isEmpty() && !info1.vertex.hasAugmentation) {
            remove(vertex1);
        }
        if (info2.edges.isEmpty() && !info2.vertex.hasAugmentation) {
            remove(vertex2);
        }
        return true;
    }

    @Deprecated
    public boolean connected(ConnVertex vertex1, ConnVertex vertex2) {
        return connected(vertex1.getIdentity(), vertex2.getIdentity());
    }

    /**
     * Returns whether the specified vertices are connected - whether there is a path between them. Returns true if
     * vertex1 == vertex2. This method takes O(log N) time with high probability.
     */
    public boolean connected(long vertex1, long vertex2) {
        if (vertex1 == vertex2) {
            return true;
        }
        VertexInfo info1 = vertexInfo.get(vertex1);
        if (info1 == null) {
            return false;
        }
        VertexInfo info2 = vertexInfo.get(vertex2);
        return info2 != null && info1.vertex.arbitraryVisit.root() == info2.vertex.arbitraryVisit.root();
    }

    /**
     * Returns the vertices that are directly adjacent to the specified vertex.
     */
    public LongSet adjacentVertices(long vertex) {
        VertexInfo info = vertexInfo.get(vertex);
        if (info != null) {
            return LongSets.unmodifiable(info.edges.keySet());
        } else {
            return LongSets.EMPTY_SET;
        }
    }

    @Deprecated
    public Object setVertexAugmentation(ConnVertex connVertex, Object vertexAugmentation) {
        return setVertexAugmentation(connVertex.getIdentity(), vertexAugmentation);
    }

    /**
     * Sets the augmentation associated with the specified vertex. This method takes O(log N) time with high
     * probability.
     * <p>
     * The augmentation value must be non-null. To remove a vertex's augmentation, call removeVertexAugmentation.
     *
     * @return The augmentation that was previously associated with the vertex. Returns null if it did not have any
     * associated augmentation.
     */
    public Object setVertexAugmentation(long connVertex, Object vertexAugmentation) {
        assertIsAugmented();
        if (vertexAugmentation == null) {
            throw new IllegalArgumentException(
                    "Augmentation values must be non-null; call removeVertexAugmentation to remove one");
        }
        EulerTourVertex vertex = ensureInfo(connVertex).vertex;
        Object oldAugmentation = vertex.augmentation;
        if (!vertex.hasAugmentation || !vertexAugmentation.equals(oldAugmentation)) {
            vertex.augmentation = vertexAugmentation;
            vertex.hasAugmentation = true;
            reaugmentAllVisits(vertex);
        }
        return oldAugmentation;
    }

    @Deprecated
    public Object removeVertexAugmentation(ConnVertex connVertex) {
        return removeVertexAugmentation(connVertex.getIdentity());
    }

    /**
     * Removes any augmentation associated with the specified vertex. This method takes O(log N) time with high
     * probability.
     *
     * @return The augmentation that was previously associated with the vertex. Returns null if it did not have any
     * associated augmentation.
     */
    public Object removeVertexAugmentation(long connVertex) {
        assertIsAugmented();
        VertexInfo info = vertexInfo.get(connVertex);
        if (info == null) {
            return null;
        }

        EulerTourVertex vertex = info.vertex;
        Object oldAugmentation = vertex.augmentation;
        if (info.edges.isEmpty()) {
            remove(connVertex);
        } else if (vertex.hasAugmentation) {
            vertex.augmentation = null;
            vertex.hasAugmentation = false;
            reaugmentAllVisits(vertex);
        }
        return oldAugmentation;
    }

    @Deprecated
    public Object getVertexAugmentation(ConnVertex vertex) {
        return getVertexAugmentation(vertex.getIdentity());
    }

    /**
     * Returns the augmentation associated with the specified vertex. Returns null if it does not have any associated
     * augmentation. At present, this method takes constant expected time. Contrast with getComponentAugmentation.
     */
    public Object getVertexAugmentation(long vertex) {
        assertIsAugmented();
        VertexInfo info = vertexInfo.get(vertex);
        if (info != null) {
            return info.vertex.augmentation;
        } else {
            return null;
        }
    }

    @Deprecated
    public Object getComponentAugmentation(ConnVertex vertex) {
        return getComponentAugmentation(vertex.getIdentity());
    }

    /**
     * Returns the result of combining the augmentations associated with all of the vertices in the connected component
     * containing the specified vertex. Returns null if none of those vertices has any associated augmentation. This
     * method takes O(log N) time with high probability.
     */
    public Object getComponentAugmentation(long vertex) {
        assertIsAugmented();
        VertexInfo info = vertexInfo.get(vertex);
        if (info != null) {
            return info.vertex.arbitraryVisit.root().augmentation;
        } else {
            return null;
        }
    }

    /**
     * Returns the vertex nearest to the specified vertex - the vertex itself included - along the (current, arbitrary)
     * Euler tour of its connected component, in one tour direction wrapping around the ends, whose own augmentation
     * satisfies the given filter. Concretely: if the specified vertex itself matches, it is the answer (distance zero);
     * otherwise walk the Euler tour forward from it, wrapping once around the cyclic tour (the data structure cuts it
     * at an arbitrary, ever-changing point), and return the first vertex reached whose augmentation satisfies the
     * filter. Returns an empty result if no vertex in the component matches, or if the vertex is not in the graph. The
     * Euler-tour walk is O(log N) worst case - the tour is a red-black tree, so the height bound is deterministic, not
     * amortized and not randomized; the one expected-time step is the initial hash lookup of the start vertex's node.
     * <p>
     * The start vertex is eligible on purpose - every caller wants it. The scheduler's next-work query is usually
     * standing on its own next placement (a distance-zero match), and the deadness probe is fired from a surviving
     * neighbour of a just-placed cell that may itself be the subscriber to wake. An earlier version excluded the start,
     * imagining a probe rooted at the placed cell - but that cell is gone from the graph, so the step to its neighbours
     * already spends the off-by-one, and excluding the start only ever missed a legitimate distance-zero match.
     * <p>
     * One direction suffices - rather than the two an earlier version walked - because a matching vertex is marked at
     * EVERY one of its Euler-tour visits, not just a single canonical one: the augmentation must opt into that via
     * {@link Augmentation#ancillaryVisitAugmentation} (returning the filtered value at ancillary visits). With every
     * visit marked, the forward-cyclic walk meets the nearest matching vertex's nearest visit; with only the canonical
     * visit marked, the walk could sail past a matching vertex whose lone marked visit sits elsewhere in the tour and
     * stop on a farther match instead.
     * <p>
     * The filter is evaluated on <i>combined</i> augmentations during the descent, so it MUST be existence-distributive
     * over the combining function: {@code filter(combine(a, b)) == filter(a) || filter(b)}. In practice this means the
     * filtered property is OR-propagated by your combiner (e.g. a boolean flag that the combiner ORs together, with
     * {@link Augmentation#ancillaryVisitAugmentation} returning that flag unchanged). If a subtree's combined
     * augmentation reports a match but no vertex beneath it actually carries one, the combiner is not distributive for
     * this filter and this method throws a RuntimeException rather than returning a wrong answer.
     */
    public OptionalLong nearestMatchingVertex(long vertex, Predicate<Object> filter) {
        assertIsAugmented();
        VertexInfo info = vertexInfo.get(vertex);
        if (info == null) {
            return OptionalLong.empty();
        }
        EulerTourNode match = nearestForwardVertex(info.vertex.arbitraryVisit, filter);
        return match == null ? OptionalLong.empty() : OptionalLong.of(match.vertex.connVertexId);
    }

    /**
     * Whether node's subtree contains a visit (canonical or ancillary) whose contribution satisfies the filter.
     */
    private static boolean subtreeMatches(EulerTourNode node, Predicate<Object> filter) {
        return !node.isLeaf() && node.hasAugmentation && filter.test(node.augmentation);
    }

    /**
     * Whether this node - a single Euler-tour visit - carries a contribution that satisfies the filter. That is the
     * vertex's full augmentation at its canonical visit, or {@link Augmentation#ancillaryVisitAugmentation} of it at
     * any other visit (a null ancillary contribution never matches). This mirrors exactly what EulerTourNode.augment
     * folds into the subtree augmentation that {@link #subtreeMatches} reads, so the descent stays consistent.
     */
    private static boolean nodeMatches(EulerTourNode node, Predicate<Object> filter) {
        EulerTourVertex vertex = node.vertex;
        if (!vertex.hasAugmentation) {
            return false;
        }
        Object contribution = vertex.arbitraryVisit == node
                ? vertex.augmentation
                : node.augmentationFunc.ancillaryVisitAugmentation(vertex.augmentation);
        return contribution != null && filter.test(contribution);
    }

    private static RuntimeException notDistributive() {
        return new RuntimeException(
                "Augmentation filter is not existence-distributive: a subtree's combined augmentation matched, but " +
                        "neither the node nor its children carry a matching vertex. The combiner must propagate the " +
                        "filtered property, so that filter(combine(a, b)) == filter(a) || filter(b).");
    }

    /**
     * The leftmost (in Euler tour order) carrier of a match in node's subtree. Assumes subtreeMatches(node).
     */
    private static EulerTourNode firstCarrier(EulerTourNode node, Predicate<Object> filter) {
        while (true) {
            if (subtreeMatches(node.left, filter)) {
                node = node.left;
            } else if (nodeMatches(node, filter)) {
                return node;
            } else if (subtreeMatches(node.right, filter)) {
                node = node.right;
            } else {
                throw notDistributive();
            }
        }
    }

    /**
     * The nearest carrier strictly after start in Euler tour order, or null if there is none (no wraparound).
     */
    private static EulerTourNode nextMatch(EulerTourNode start, Predicate<Object> filter) {
        if (subtreeMatches(start.right, filter)) {
            return firstCarrier(start.right, filter);
        }
        for (EulerTourNode node = start; node.parent != null; node = node.parent) {
            EulerTourNode parent = node.parent;
            if (parent.left == node) {
                if (nodeMatches(parent, filter)) {
                    return parent;
                }
                if (subtreeMatches(parent.right, filter)) {
                    return firstCarrier(parent.right, filter);
                }
            }
        }
        return null;
    }

    /**
     * The vertex of the nearest carrier in forward-cyclic Euler tour order, {@code start}'s own vertex included, or
     * null if nothing in the component matches. If start's vertex matches it is returned directly (distance zero);
     * otherwise none of start's visits match (the filtered property is identical at every visit of a vertex), so the
     * first forward carrier - to the end of the stored tour, then wrapping to the front - is necessarily a different
     * vertex. One O(log N) descent, no per-visit skipping.
     */
    private static EulerTourNode nearestForwardVertex(EulerTourNode start, Predicate<Object> filter) {
        if (nodeMatches(start, filter)) {
            return start; // start itself matches: distance zero, the nearest possible
        }
        // start does not match, so no visit of start matches; any carrier we reach is a different vertex.
        EulerTourNode forward = nextMatch(start, filter); // to the end of the stored tour
        if (forward != null) {
            return forward;
        }
        EulerTourNode root = start.root(); // wrap to the front of the stored tour
        return subtreeMatches(root, filter) ? firstCarrier(root, filter) : null;
    }

    /**
     * Visible for testing. Returns the connVertexId of every Euler-tour visit in the connected component of the
     * specified vertex, in forward tour order starting at that vertex's arbitrary (canonical) visit - so index 0 is a
     * visit of {@code vertex} itself, and a vertex of degree d appears d (or d+1) times. Tests use this to brute-force
     * the ground truth for {@link #nearestMatchingVertex}. Returns an empty list if the vertex is not in the graph.
     */
    List<Long> tourVisitsFrom(long vertex) {
        List<Long> result = new ArrayList<>();
        VertexInfo info = vertexInfo.get(vertex);
        if (info == null) {
            return result;
        }
        EulerTourNode start = info.vertex.arbitraryVisit;
        List<EulerTourNode> inorder = new ArrayList<>();
        for (EulerTourNode node = start.root().min(); node != null; node = node.successor()) {
            inorder.add(node);
        }
        int startIndex = inorder.indexOf(start);
        for (int i = 0; i < inorder.size(); i++) {
            result.add(inorder.get((startIndex + i) % inorder.size()).vertex.connVertexId);
        }
        return result;
    }

    @Deprecated
    public boolean vertexHasAugmentation(ConnVertex vertex) {
        return vertexHasAugmentation(vertex.getIdentity());
    }

    /**
     * Returns whether the specified vertex has any associated augmentation. At present, this method takes constant
     * expected time. Contrast with componentHasAugmentation.
     */
    public boolean vertexHasAugmentation(long vertex) {
        assertIsAugmented();
        VertexInfo info = vertexInfo.get(vertex);
        if (info != null) {
            return info.vertex.hasAugmentation;
        } else {
            return false;
        }
    }

    @Deprecated
    public boolean componentHasAugmentation(ConnVertex vertex) {
        return componentHasAugmentation(vertex.getIdentity());
    }

    /**
     * Returns whether any of the vertices in the connected component containing the specified vertex has any associated
     * augmentation. This method takes O(log N) time with high probability.
     */
    public boolean componentHasAugmentation(long vertex) {
        assertIsAugmented();
        VertexInfo info = vertexInfo.get(vertex);
        if (info != null) {
            return info.vertex.arbitraryVisit.root().hasAugmentation;
        } else {
            return false;
        }
    }

    /**
     * Returns the number of vertices in the connected component containing the specified vertex. Returns 1 if the
     * vertex is not currently tracked by this graph (a vertex with no edges and no augmentation is an isolated component
     * of size 1, consistent with connected(v, v) returning true). This method takes O(log N) time with high
     * probability.
     */
    public int componentSize(long vertex) {
        VertexInfo info = vertexInfo.get(vertex);
        if (info == null) {
            return 1;
        }
        return (info.vertex.arbitraryVisit.root().size + 1) / 2;
    }

    /**
     * Clears this graph, by removing all edges and vertices, and removing all augmentation information from the
     * vertices.
     */
    public void clear() {
        // Note that we construct a new HashMap rather than calling vertexInfo.clear() in order to ensure a reduction in
        // space
        vertexInfo = new Long2ObjectOpenHashMap<>();
        maxLevelSinceRebuild = 0;
    }

    /**
     * Promotes all forest edges as far up as possible, until any further promotion would violate the component-size
     * constraint. The current implementation of this method takes O(V log^2 V) time.
     */
    private void optimizeForestEdges() {
        for (VertexInfo info : vertexInfo.values()) {
            int level = maxLevelSinceRebuild;
            EulerTourVertex vertex;
            for (vertex = info.vertex; vertex.higherLevelVertex != null; vertex = vertex.higherLevelVertex) {
                level--;
            }

            while (vertex != null) {
                EulerTourNode node = vertex.arbitraryVisit;
                ConnEdge edge = vertex.forestListHead;
                while (edge != null) {
                    if (vertex == edge.vertex2) {
                        // We'll address this edge when we visit edge.vertex1
                        edge = edge.next2;
                        continue;
                    }
                    ConnEdge nextEdge = edge.next1;

                    EulerTourVertex higherLevelVertex1 = vertex;
                    EulerTourVertex higherLevelVertex2 = edge.vertex2;
                    for (int remainingLevels = level - 1; remainingLevels > 0; remainingLevels--) {
                        // Compute the total size if we combine the Euler tour trees
                        int combinedSize = 1;
                        if (higherLevelVertex1.higherLevelVertex != null) {
                            combinedSize += higherLevelVertex1.higherLevelVertex.arbitraryVisit.root().size;
                        } else {
                            combinedSize++;
                        }
                        if (higherLevelVertex2.higherLevelVertex != null) {
                            combinedSize += higherLevelVertex2.higherLevelVertex.arbitraryVisit.root().size;
                        } else {
                            combinedSize++;
                        }

                        // X EulerTourVertices = (2 * X - 1) EulerTourNodes
                        if (combinedSize > 2 * (1 << remainingLevels) - 1) {
                            break;
                        }

                        higherLevelVertex1 = ensureHigherLevelVertex(higherLevelVertex1);
                        higherLevelVertex2 = ensureHigherLevelVertex(higherLevelVertex2);
                        EulerTourEdge higherLevelEdge = addForestEdge(higherLevelVertex1, higherLevelVertex2);
                        higherLevelEdge.lowerLevelEdge = edge.eulerTourEdge;
                        edge.eulerTourEdge = higherLevelEdge;
                    }

                    if (higherLevelVertex1 != vertex) {
                        // We promoted the edge by at least one level
                        removeFromLinkedLists(edge);
                        augmentAncestorFlags(node);
                        augmentAncestorFlags(edge.vertex2.arbitraryVisit);

                        edge.vertex1 = higherLevelVertex1;
                        edge.vertex2 = higherLevelVertex2;
                        addToForestLinkedLists(edge);
                        augmentAncestorFlags(higherLevelVertex1.arbitraryVisit);
                        augmentAncestorFlags(higherLevelVertex2.arbitraryVisit);
                    }

                    edge = nextEdge;
                }

                vertex = vertex.lowerLevelVertex;
                level++;
            }
        }
    }

    /**
     * Promotes each non-forest edge to the highest level where its endpoints remain in the same connected component.
     * The current implementation of this method takes O(V log V + E log V log log V) time.
     */
    private void optimizeGraphEdges() {
        for (VertexInfo info : vertexInfo.values()) {
            EulerTourVertex vertex;
            for (vertex = info.vertex; vertex.higherLevelVertex != null; vertex = vertex.higherLevelVertex) ;
            while (vertex != null) {
                EulerTourNode node = vertex.arbitraryVisit;
                ConnEdge edge = vertex.graphListHead;
                while (edge != null) {
                    if (vertex == edge.vertex2) {
                        // We'll address this edge when we visit edge.vertex1
                        edge = edge.next2;
                        continue;
                    }
                    ConnEdge nextEdge = edge.next1;

                    // Use binary search to identify the highest level where the two vertices are in the same connected
                    // component
                    int maxLevelsUp = 0;
                    EulerTourVertex higherLevelVertex1 = vertex.higherLevelVertex;
                    EulerTourVertex higherLevelVertex2 = edge.vertex2.higherLevelVertex;
                    while (higherLevelVertex1 != null && higherLevelVertex2 != null) {
                        maxLevelsUp++;
                        higherLevelVertex1 = higherLevelVertex1.higherLevelVertex;
                        higherLevelVertex2 = higherLevelVertex2.higherLevelVertex;
                    }
                    EulerTourVertex levelVertex1 = vertex;
                    EulerTourVertex levelVertex2 = edge.vertex2;
                    while (maxLevelsUp > 0) {
                        int levelsUp = (maxLevelsUp + 1) / 2;
                        higherLevelVertex1 = levelVertex1;
                        higherLevelVertex2 = levelVertex2;
                        for (int i = 0; i < levelsUp; i++) {
                            higherLevelVertex1 = higherLevelVertex1.higherLevelVertex;
                            higherLevelVertex2 = higherLevelVertex2.higherLevelVertex;
                        }

                        if (higherLevelVertex1.arbitraryVisit.root() != higherLevelVertex2.arbitraryVisit.root()) {
                            maxLevelsUp = levelsUp - 1;
                        } else {
                            levelVertex1 = higherLevelVertex1;
                            levelVertex2 = higherLevelVertex2;
                            maxLevelsUp -= levelsUp;
                        }
                    }

                    if (levelVertex1 != vertex) {
                        removeFromLinkedLists(edge);
                        augmentAncestorFlags(node);
                        augmentAncestorFlags(edge.vertex2.arbitraryVisit);

                        edge.vertex1 = levelVertex1;
                        edge.vertex2 = levelVertex2;
                        addToGraphLinkedLists(edge);
                        augmentAncestorFlags(levelVertex1.arbitraryVisit);
                        augmentAncestorFlags(levelVertex2.arbitraryVisit);
                    }

                    edge = nextEdge;
                }
                vertex = vertex.lowerLevelVertex;
            }
        }
    }

    /**
     * Attempts to optimize the internal representation of the graph so that future updates will take less time. This
     * method does not affect how long queries such as "connected" will take. You may find it beneficial to call
     * optimize() when there is some downtime. Note that this method generally increases the amount of space the
     * ConnGraph uses, but not beyond the bound of O(V log V + E).
     */
    public void optimize() {
        // The current implementation of optimize() takes O(V log^2 V + E log V log log V) time
        rebuild();
        optimizeForestEdges();
        optimizeGraphEdges();
    }
}
