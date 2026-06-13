/*
 * This file was originally written by btrekkie under the MIT license, which is compatible with the LGPL license for this usage within Baritone
 * https://github.com/btrekkie/dynamic-connectivity/
 */

package baritone.builder.utils.com.github.btrekkie.connectivity;

/**
 * The representation of a ConnVertex at some particular level i. Each vertex has one EulerTourVertex object for each
 * level it appears in. Note that different vertices may appear in different numbers of levels, as EulerTourVertex
 * objects are only created for higher levels as needed. See the comments for the implementation of ConnGraph.
 */
class EulerTourVertex {
    /**
     * The representation of this vertex in the next-higher level (i + 1). higherLevelVertex is null if this is the
     * highest-level representation of this vertex.
     */
    public EulerTourVertex higherLevelVertex;

    /**
     * The representation of this vertex in the next-lower level (i - 1). lowerLevelVertex is null if this is the
     * level-0 representation of this vertex.
     */
    public EulerTourVertex lowerLevelVertex;

    /**
     * An arbitrarily selected visit to the vertex in the Euler tour tree that contains it (at the same level as this).
     */
    public EulerTourNode arbitraryVisit;

    /**
     * The identity of the ConnVertex this represents (ConnVertex.getIdentity() — in Baritone's use, the packed
     * blockpos long). Set when the level-0 vertex is created and propagated to higher levels, so that an Euler tour
     * node can be mapped back to its ConnVertex. Only meaningful once the vertex has been added to the graph.
     */
    public long connVertexId;

    /**
     * The first edge in the linked list of level-i edges that are adjacent to the vertex in G_i, but are not in the
     * Euler tour forest F_i, where i is the level of the vertex. Note that this list excludes any edges that also
     * appear in higher levels.
     */
    public ConnEdge graphListHead;

    /**
     * The first edge in the linked list of level-i edges adjacent to the vertex that are in F_i, where i is the level
     * of the vertex. Note that this list excludes any edges that also appear in higher levels.
     */
    public ConnEdge forestListHead;

    /**
     * The augmentation associated with this vertex, if any. This is null instead if lowerLevelVertex != null.
     */
    public Object augmentation;

    /**
     * Whether there is any augmentation associated with this vertex. This is false instead if lowerLevelVertex != null.
     */
    public boolean hasAugmentation;
}
