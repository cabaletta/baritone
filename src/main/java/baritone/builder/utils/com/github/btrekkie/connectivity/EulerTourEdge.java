/*
 * This file was originally written by btrekkie under the MIT license, which is compatible with the LGPL license for this usage within Baritone
 * https://github.com/btrekkie/dynamic-connectivity/
 */

package baritone.builder.utils.com.github.btrekkie.connectivity;

/**
 * The representation of a forest edge in some Euler tour forest F_i at some particular level i. Each forest edge has
 * one EulerTourEdge object for each level it appears in. See the comments for the implementation of ConnGraph.
 */
class EulerTourEdge {
    /**
     * One of the two visits preceding the edge in the Euler tour, in addition to visit2. (The node is at the same level
     * as the EulerTourEdge.)
     */
    public final EulerTourNode visit1;

    /**
     * One of the two visits preceding the edge in the Euler tour, in addition to visit1. (The node is at the same level
     * as the EulerTourEdge.)
     */
    public final EulerTourNode visit2;

    /**
     * The representation of this edge in the next-lower level (i - 1). lowerLevelEdge is null if this edge is at
     * level 0.
     */
    public EulerTourEdge lowerLevelEdge;

    public EulerTourEdge(EulerTourNode visit1, EulerTourNode visit2) {
        this.visit1 = visit1;
        this.visit2 = visit2;
    }
}
