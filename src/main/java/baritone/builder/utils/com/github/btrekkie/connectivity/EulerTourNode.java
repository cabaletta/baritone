/*
 * This file was originally written by btrekkie under the MIT license, which is compatible with the LGPL license for this usage within Baritone
 * https://github.com/btrekkie/dynamic-connectivity/
 */

package baritone.builder.utils.com.github.btrekkie.connectivity;

import baritone.builder.utils.com.github.btrekkie.red_black_node.RedBlackNode;

/**
 * A node in an Euler tour tree for ConnGraph (at some particular level i). See the comments for the implementation of
 * ConnGraph.
 */
class EulerTourNode extends RedBlackNode<EulerTourNode> {
    /**
     * The dummy leaf node.
     */
    public static final EulerTourNode LEAF = new EulerTourNode(null, null);

    /**
     * The vertex this node visits.
     */
    public final EulerTourVertex vertex;

    /**
     * The number of nodes in the subtree rooted at this node.
     */
    public int size;

    /**
     * Whether the subtree rooted at this node contains a node "node" for which
     * node.vertex.arbitraryVisit == node && node.vertex.graphListHead != null.
     */
    public boolean hasGraphEdge;

    /**
     * Whether the subtree rooted at this node contains a node "node" for which
     * node.vertex.arbitraryVisit == node && node.vertex.forestListHead != null.
     */
    public boolean hasForestEdge;

    /**
     * The combining function for combining user-provided augmentations. augmentationFunc is null if this node is not at
     * level 0.
     */
    public final Augmentation augmentationFunc;

    /**
     * The combined augmentation for the subtree rooted at this node, using augmentationFunc. This is the result of
     * combining, over all nodes "node" in this subtree with node.vertex.hasAugmentation, that node's contribution:
     * node.vertex.augmentation at the canonical visit (node.vertex.arbitraryVisit == node), or
     * augmentationFunc.ancillaryVisitAugmentation(node.vertex.augmentation) at any other visit (a null ancillary
     * contribution is skipped). This is null iff hasAugmentation is false. Note that with the default ancillary
     * contribution (null), only canonical visits contribute, so this reduces to the original "one value per vertex".
     */
    public Object augmentation;

    /**
     * Whether the subtree rooted at this node contributes at least one augmentation value - i.e. whether any node in
     * the subtree has a non-skipped contribution per the description of {@link #augmentation}.
     */
    public boolean hasAugmentation;

    public EulerTourNode(EulerTourVertex vertex, Augmentation augmentationFunc) {
        this.vertex = vertex;
        this.augmentationFunc = augmentationFunc;
    }

    private Object combine(Object value1, Object value2) {
        Object result = augmentationFunc.combine(value1, value2);
        if (result == null) {
            throw new IllegalStateException("Augmentation.combine must not return null");
        }
        return result;
    }

    /**
     * Like augment(), but only updates the augmentation fields hasGraphEdge and hasForestEdge.
     */
    public boolean augmentFlags() {
        boolean newHasGraphEdge =
                left.hasGraphEdge || right.hasGraphEdge || (vertex.arbitraryVisit == this && vertex.graphListHead != null);
        boolean newHasForestEdge =
                left.hasForestEdge || right.hasForestEdge ||
                        (vertex.arbitraryVisit == this && vertex.forestListHead != null);
        if (newHasGraphEdge == hasGraphEdge && newHasForestEdge == hasForestEdge) {
            return false;
        } else {
            hasGraphEdge = newHasGraphEdge;
            hasForestEdge = newHasForestEdge;
            return true;
        }
    }

    @Override
    public boolean augment() {
        int newSize = left.size + right.size + 1;
        boolean augmentedFlags = augmentFlags();

        Object newAugmentation = null;
        boolean newHasAugmentation = false;
        if (augmentationFunc != null) {
            if (left.hasAugmentation) {
                newAugmentation = left.augmentation;
                newHasAugmentation = true;
            }
            if (vertex.hasAugmentation) {
                // The contribution of THIS visit: the full value at the canonical visit, or the ancillary contribution
                // (null = skip) at any other visit. With the default ancillary contribution this fires only at the
                // canonical visit, matching the original behavior exactly.
                Object own;
                boolean ownContributes;
                if (vertex.arbitraryVisit == this) {
                    own = vertex.augmentation;
                    ownContributes = true;
                } else {
                    own = augmentationFunc.ancillaryVisitAugmentation(vertex.augmentation);
                    ownContributes = own != null;
                }
                if (ownContributes) {
                    if (newHasAugmentation) {
                        newAugmentation = combine(newAugmentation, own);
                    } else {
                        newAugmentation = own;
                        newHasAugmentation = true;
                    }
                }
            }
            if (right.hasAugmentation) {
                if (newHasAugmentation) {
                    newAugmentation = combine(newAugmentation, right.augmentation);
                } else {
                    newAugmentation = right.augmentation;
                    newHasAugmentation = true;
                }
            }
        }

        if (newSize == size && !augmentedFlags && hasAugmentation == newHasAugmentation &&
                (newAugmentation == augmentation ||
                        (newAugmentation != null && newAugmentation.equals(augmentation)))) {
            return false;
        } else {
            size = newSize;
            augmentation = newAugmentation;
            hasAugmentation = newHasAugmentation;
            return true;
        }
    }
}
