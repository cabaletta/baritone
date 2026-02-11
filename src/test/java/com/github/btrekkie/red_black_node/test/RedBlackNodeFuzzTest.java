/*
 * This file was originally written by btrekkie under the MIT license, which is compatible with the LGPL license for this usage within Baritone
 * https://github.com/btrekkie/RedBlackNode/
 */

package com.github.btrekkie.red_black_node.test;

import baritone.builder.utils.com.github.btrekkie.red_black_node.RedBlackNode;
import org.junit.Test;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

public class RedBlackNodeFuzzTest {
    /**
     * An abstract tree used to enumerate valid red-black layouts.
     */
    private static class TreeSpec {
        public final boolean isLeaf;
        public final boolean isRed;
        public final TreeSpec left;
        public final TreeSpec right;

        public TreeSpec(boolean isLeaf, boolean isRed, TreeSpec left, TreeSpec right) {
            this.isLeaf = isLeaf;
            this.isRed = isRed;
            this.left = left;
            this.right = right;
        }
    }

    private static class Extrema {
        public final TestRedBlackNode min;
        public final TestRedBlackNode max;

        public Extrema(TestRedBlackNode min, TestRedBlackNode max) {
            this.min = min;
            this.max = max;
        }
    }

    private static class SizedTreeSpec {
        public final TreeSpec spec;
        public final int nodeCount;

        public SizedTreeSpec(TreeSpec spec, int nodeCount) {
            this.spec = spec;
            this.nodeCount = nodeCount;
        }
    }

    private static class AugmentedTestRedBlackNode extends RedBlackNode<AugmentedTestRedBlackNode> {
        public static final AugmentedTestRedBlackNode LEAF = new AugmentedTestRedBlackNode();

        public int value;
        public String augmentation;

        public AugmentedTestRedBlackNode(int value) {
            this.value = value;
            this.augmentation = "";
        }

        private AugmentedTestRedBlackNode() {
            augmentation = "";
        }

        @Override
        public boolean augment() {
            String newAugmentation = left.augmentation + "," + value + "," + right.augmentation;
            if (newAugmentation.equals(augmentation)) {
                return false;
            }
            augmentation = newAugmentation;
            return true;
        }

        @Override
        public void assertNodeIsValid() {
            if (isLeaf()) {
                if (!"".equals(augmentation)) {
                    throw new RuntimeException("A leaf node has invalid augmentation");
                }
                return;
            }
            String expectedAugmentation = left.augmentation + "," + value + "," + right.augmentation;
            if (!expectedAugmentation.equals(augmentation)) {
                throw new RuntimeException("The node's augmentation does not match its children");
            }
        }

        @Override
        public int compareTo(AugmentedTestRedBlackNode other) {
            return Integer.compare(value, other.value);
        }
    }

    private static class Key {
        public final int nodeCount;
        public final int blackHeight;

        public Key(int nodeCount, int blackHeight) {
            this.nodeCount = nodeCount;
            this.blackHeight = blackHeight;
        }

        @Override
        public boolean equals(Object obj) {
            if (!(obj instanceof Key)) {
                return false;
            }
            Key key = (Key) obj;
            return nodeCount == key.nodeCount && blackHeight == key.blackHeight;
        }

        @Override
        public int hashCode() {
            return 31 * nodeCount + blackHeight;
        }
    }

    private static final TreeSpec LEAF = new TreeSpec(true, false, null, null);

    private final Map<Key, List<TreeSpec>> allTreesCache = new HashMap<Key, List<TreeSpec>>();
    private final Map<Key, List<TreeSpec>> blackRootTreesCache = new HashMap<Key, List<TreeSpec>>();

    /**
     * Returns all valid red-black trees with nodeCount non-leaf nodes and the specified black height.
     *
     * blackHeight counts black nodes from this root to any leaf, inclusive of the leaf.
     */
    private List<TreeSpec> allTrees(int nodeCount, int blackHeight) {
        Key key = new Key(nodeCount, blackHeight);
        List<TreeSpec> cached = allTreesCache.get(key);
        if (cached != null) {
            return cached;
        }

        List<TreeSpec> result = new ArrayList<TreeSpec>();
        if (nodeCount == 0 && blackHeight == 1) {
            result.add(LEAF);
        } else if (nodeCount > 0 && blackHeight > 0) {
            // Root is black.
            result.addAll(blackRootTrees(nodeCount, blackHeight));

            // Root is red: children must be black-root trees with the same black height.
            for (int leftCount = 0; leftCount < nodeCount; leftCount++) {
                int rightCount = nodeCount - 1 - leftCount;
                List<TreeSpec> leftChildren = blackRootTrees(leftCount, blackHeight);
                if (leftChildren.isEmpty()) {
                    continue;
                }
                List<TreeSpec> rightChildren = blackRootTrees(rightCount, blackHeight);
                if (rightChildren.isEmpty()) {
                    continue;
                }
                for (TreeSpec left : leftChildren) {
                    for (TreeSpec right : rightChildren) {
                        result.add(new TreeSpec(false, true, left, right));
                    }
                }
            }
        }

        allTreesCache.put(key, result);
        return result;
    }

    /**
     * Returns all valid red-black trees with nodeCount non-leaf nodes, black root (or leaf), and the specified black
     * height.
     */
    private List<TreeSpec> blackRootTrees(int nodeCount, int blackHeight) {
        Key key = new Key(nodeCount, blackHeight);
        List<TreeSpec> cached = blackRootTreesCache.get(key);
        if (cached != null) {
            return cached;
        }

        List<TreeSpec> result = new ArrayList<TreeSpec>();
        if (nodeCount == 0 && blackHeight == 1) {
            result.add(LEAF);
        } else if (nodeCount > 0 && blackHeight > 1) {
            int childBlackHeight = blackHeight - 1;
            for (int leftCount = 0; leftCount < nodeCount; leftCount++) {
                int rightCount = nodeCount - 1 - leftCount;
                List<TreeSpec> leftChildren = allTrees(leftCount, childBlackHeight);
                if (leftChildren.isEmpty()) {
                    continue;
                }
                List<TreeSpec> rightChildren = allTrees(rightCount, childBlackHeight);
                if (rightChildren.isEmpty()) {
                    continue;
                }
                for (TreeSpec left : leftChildren) {
                    for (TreeSpec right : rightChildren) {
                        result.add(new TreeSpec(false, false, left, right));
                    }
                }
            }
        }

        blackRootTreesCache.put(key, result);
        return result;
    }

    /**
     * Returns all valid red-black tree layouts with nodeCount non-leaf nodes and a black root.
     */
    private List<TreeSpec> validRootTrees(int nodeCount) {
        List<TreeSpec> result = new ArrayList<TreeSpec>();
        for (int blackHeight = 1; blackHeight <= nodeCount + 1; blackHeight++) {
            result.addAll(blackRootTrees(nodeCount, blackHeight));
        }
        return result;
    }

    private TestRedBlackNode instantiateTree(TreeSpec spec) {
        if (spec.isLeaf) {
            return TestRedBlackNode.LEAF;
        }

        TestRedBlackNode node = new TestRedBlackNode(0);
        node.isRed = spec.isRed;
        node.left = instantiateTree(spec.left);
        node.right = instantiateTree(spec.right);
        if (!node.left.isLeaf()) {
            node.left.parent = node;
        }
        if (!node.right.isLeaf()) {
            node.right.parent = node;
        }
        return node;
    }

    private void resetLeaf() {
        TestRedBlackNode.LEAF.left = null;
        TestRedBlackNode.LEAF.right = null;
        TestRedBlackNode.LEAF.parent = null;
        TestRedBlackNode.LEAF.isRed = false;
        TestRedBlackNode.LEAF.isValid = true;
    }

    private void inOrderTraversal(TestRedBlackNode node, List<TestRedBlackNode> orderedNodes) {
        if (node.isLeaf()) {
            return;
        }
        inOrderTraversal(node.left, orderedNodes);
        orderedNodes.add(node);
        inOrderTraversal(node.right, orderedNodes);
    }

    private AugmentedTestRedBlackNode instantiateAugmentedTree(TreeSpec spec) {
        if (spec.isLeaf) {
            return AugmentedTestRedBlackNode.LEAF;
        }

        AugmentedTestRedBlackNode node = new AugmentedTestRedBlackNode(0);
        node.isRed = spec.isRed;
        node.left = instantiateAugmentedTree(spec.left);
        node.right = instantiateAugmentedTree(spec.right);
        if (!node.left.isLeaf()) {
            node.left.parent = node;
        }
        if (!node.right.isLeaf()) {
            node.right.parent = node;
        }
        return node;
    }

    private void resetAugmentedLeaf() {
        AugmentedTestRedBlackNode.LEAF.left = null;
        AugmentedTestRedBlackNode.LEAF.right = null;
        AugmentedTestRedBlackNode.LEAF.parent = null;
        AugmentedTestRedBlackNode.LEAF.isRed = false;
        AugmentedTestRedBlackNode.LEAF.augmentation = "";
    }

    private void inOrderTraversal(AugmentedTestRedBlackNode node, List<AugmentedTestRedBlackNode> orderedNodes) {
        if (node.isLeaf()) {
            return;
        }
        inOrderTraversal(node.left, orderedNodes);
        orderedNodes.add(node);
        inOrderTraversal(node.right, orderedNodes);
    }

    private void initializeAugmentation(AugmentedTestRedBlackNode node) {
        if (node.isLeaf()) {
            return;
        }
        initializeAugmentation(node.left);
        initializeAugmentation(node.right);
        node.augment();
    }

    private AugmentedTestRedBlackNode createAugmentedTree(TreeSpec spec, int startValue, int step) {
        AugmentedTestRedBlackNode root = instantiateAugmentedTree(spec);
        root.parent = null;
        List<AugmentedTestRedBlackNode> orderedNodes = new ArrayList<AugmentedTestRedBlackNode>();
        inOrderTraversal(root, orderedNodes);
        for (int i = 0; i < orderedNodes.size(); i++) {
            orderedNodes.get(i).value = startValue + i * step;
        }
        initializeAugmentation(root);
        return root;
    }

    private String expectedAugmentation(int startInclusive, int endExclusive) {
        StringBuilder builder = new StringBuilder();
        for (int value = startInclusive; value < endExclusive; value++) {
            builder.append(',').append(value).append(',');
        }
        return builder.toString();
    }

    private String expectedAugmentation(List<Integer> values) {
        StringBuilder builder = new StringBuilder();
        for (Integer value : values) {
            builder.append(',').append(value).append(',');
        }
        return builder.toString();
    }

    private String assertAugmentationsUpToDate(AugmentedTestRedBlackNode node) {
        if (node.isLeaf()) {
            assertEquals("", node.augmentation);
            return "";
        }
        String leftAugmentation = assertAugmentationsUpToDate(node.left);
        String rightAugmentation = assertAugmentationsUpToDate(node.right);
        String expectedAugmentation = leftAugmentation + "," + node.value + "," + rightAugmentation;
        assertEquals(expectedAugmentation, node.augmentation);
        return expectedAugmentation;
    }

    private void assertAugmentedTreeSanity(AugmentedTestRedBlackNode root) {
        assertEquals(null, root.parent);
        root.assertSubtreeIsValid();
        root.assertOrderIsValid(null);
        assertEquals(assertAugmentationsUpToDate(root), root.augmentation);
    }

    private List<SizedTreeSpec> allValidRootTreesIncludingLeaf(int maxNodeCount) {
        List<SizedTreeSpec> result = new ArrayList<SizedTreeSpec>();
        result.add(new SizedTreeSpec(LEAF, 0));
        for (int nodeCount = 1; nodeCount <= maxNodeCount; nodeCount++) {
            for (TreeSpec layout : validRootTrees(nodeCount)) {
                result.add(new SizedTreeSpec(layout, nodeCount));
            }
        }
        return result;
    }

    private String layoutKey(TreeSpec spec) {
        if (spec.isLeaf) {
            return ".";
        }
        return (spec.isRed ? "R" : "B") + "(" + layoutKey(spec.left) + "," + layoutKey(spec.right) + ")";
    }

    private String layoutKey(TestRedBlackNode node) {
        if (node.isLeaf()) {
            return ".";
        }
        return (node.isRed ? "R" : "B") + "(" + layoutKey(node.left) + "," + layoutKey(node.right) + ")";
    }

    private Extrema computeExtrema(
            TestRedBlackNode node, Map<TestRedBlackNode, TestRedBlackNode> minByNode,
            Map<TestRedBlackNode, TestRedBlackNode> maxByNode) {
        if (node.isLeaf()) {
            return new Extrema(null, null);
        }
        Extrema leftExtrema = computeExtrema(node.left, minByNode, maxByNode);
        Extrema rightExtrema = computeExtrema(node.right, minByNode, maxByNode);
        TestRedBlackNode min = leftExtrema.min != null ? leftExtrema.min : node;
        TestRedBlackNode max = rightExtrema.max != null ? rightExtrema.max : node;
        minByNode.put(node, min);
        maxByNode.put(node, max);
        return new Extrema(min, max);
    }

    private TestRedBlackNode expectedLca(TestRedBlackNode first, TestRedBlackNode second) {
        Set<TestRedBlackNode> ancestors = new HashSet<TestRedBlackNode>();
        for (TestRedBlackNode ancestor = first; ancestor != null; ancestor = ancestor.parent) {
            ancestors.add(ancestor);
        }
        for (TestRedBlackNode ancestor = second; ancestor != null; ancestor = ancestor.parent) {
            if (ancestors.contains(ancestor)) {
                return ancestor;
            }
        }
        throw new AssertionError("Nodes do not have a common ancestor");
    }

    @Test
    public void testValidTreeCounts() {
        int[] expectedCounts = new int[]{0, 1, 2, 2, 4, 8, 16, 33, 56, 90, 164};
        resetLeaf();
        for (int nodeCount = 1; nodeCount <= 10; nodeCount++) {
            List<TreeSpec> layouts = validRootTrees(nodeCount);
            assertEquals(expectedCounts[nodeCount], layouts.size());
            for (TreeSpec layout : layouts) {
                TestRedBlackNode root = instantiateTree(layout);
                root.parent = null;
                root.assertSubtreeIsValid();
            }
        }
    }

    @Test
    public void testCreateTreeMatchesValidLayouts() {
        resetLeaf();
        TestRedBlackNode emptyRoot = RedBlackNode.createTree(new ArrayList<TestRedBlackNode>(), TestRedBlackNode.LEAF);
        assertEquals(TestRedBlackNode.LEAF, emptyRoot);

        for (int nodeCount = 1; nodeCount <= 10; nodeCount++) {
            Set<String> validLayouts = new HashSet<String>();
            for (TreeSpec layout : validRootTrees(nodeCount)) {
                validLayouts.add(layoutKey(layout));
            }

            List<TestRedBlackNode> nodes = new ArrayList<TestRedBlackNode>(nodeCount);
            for (int value = 0; value < nodeCount; value++) {
                TestRedBlackNode node = new TestRedBlackNode(value);
                // Ensure createTree ignores all initial link/color fields.
                node.parent = node;
                node.left = node;
                node.right = node;
                node.isRed = true;
                nodes.add(node);
            }

            TestRedBlackNode root = RedBlackNode.createTree(nodes, TestRedBlackNode.LEAF);
            root.assertSubtreeIsValid();
            assertEquals(null, root.parent);

            List<TestRedBlackNode> orderedNodes = new ArrayList<TestRedBlackNode>(nodeCount);
            inOrderTraversal(root, orderedNodes);
            assertEquals(nodes, orderedNodes);
            assertTrue(validLayouts.contains(layoutKey(root)));
        }
    }

    @Test
    public void testReadOnlyMethodsOnAllTrees() {
        resetLeaf();
        assertTrue(TestRedBlackNode.LEAF.isLeaf());
        assertEquals(TestRedBlackNode.LEAF, TestRedBlackNode.LEAF.root());
        assertEquals(null, TestRedBlackNode.LEAF.min());
        assertEquals(null, TestRedBlackNode.LEAF.max());
        for (int nodeCount = 1; nodeCount <= 10; nodeCount++) {
            List<TreeSpec> layouts = validRootTrees(nodeCount);
            for (TreeSpec layout : layouts) {
                TestRedBlackNode root = instantiateTree(layout);
                root.parent = null;
                root.assertSubtreeIsValid();

                List<TestRedBlackNode> orderedNodes = new ArrayList<TestRedBlackNode>(nodeCount);
                inOrderTraversal(root, orderedNodes);
                for (int i = 0; i < orderedNodes.size(); i++) {
                    orderedNodes.get(i).value = i;
                }
                root.assertOrderIsValid(null);

                Map<TestRedBlackNode, Integer> indexByNode = new HashMap<TestRedBlackNode, Integer>();
                for (int i = 0; i < orderedNodes.size(); i++) {
                    indexByNode.put(orderedNodes.get(i), i);
                }
                Map<TestRedBlackNode, TestRedBlackNode> minByNode =
                        new HashMap<TestRedBlackNode, TestRedBlackNode>();
                Map<TestRedBlackNode, TestRedBlackNode> maxByNode =
                        new HashMap<TestRedBlackNode, TestRedBlackNode>();
                computeExtrema(root, minByNode, maxByNode);

                assertEquals(orderedNodes.get(0), root.min());
                assertEquals(orderedNodes.get(orderedNodes.size() - 1), root.max());

                for (TestRedBlackNode node : orderedNodes) {
                    int index = indexByNode.get(node);
                    assertFalse(node.isLeaf());
                    assertEquals(root, node.root());
                    assertEquals(minByNode.get(node), node.min());
                    assertEquals(maxByNode.get(node), node.max());
                    assertEquals(index == 0 ? null : orderedNodes.get(index - 1), node.predecessor());
                    assertEquals(
                            index + 1 == orderedNodes.size() ? null : orderedNodes.get(index + 1),
                            node.successor());

                    for (TestRedBlackNode other : orderedNodes) {
                        int otherIndex = indexByNode.get(other);
                        int expectedCompare = Integer.compare(index, otherIndex);
                        assertEquals(expectedCompare, Integer.signum(node.compareTo(other)));
                        assertEquals(expectedLca(node, other), node.lca(other));
                    }
                }
            }
        }
    }

    @Test
    public void testSplitOnAllTreesWithAugmentation() {
        resetAugmentedLeaf();
        for (int nodeCount = 1; nodeCount <= 10; nodeCount++) {
            List<TreeSpec> layouts = validRootTrees(nodeCount);
            for (TreeSpec layout : layouts) {
                for (int splitIndex = 0; splitIndex < nodeCount; splitIndex++) {
                    AugmentedTestRedBlackNode root = createAugmentedTree(layout, 0, 1);
                    List<AugmentedTestRedBlackNode> orderedNodes =
                            new ArrayList<AugmentedTestRedBlackNode>(nodeCount);
                    inOrderTraversal(root, orderedNodes);
                    AugmentedTestRedBlackNode splitNode = orderedNodes.get(splitIndex);

                    AugmentedTestRedBlackNode[] splitRoots = root.split(splitNode);

                    assertAugmentedTreeSanity(splitRoots[0]);
                    assertAugmentedTreeSanity(splitRoots[1]);
                    assertEquals(expectedAugmentation(0, splitIndex), splitRoots[0].augmentation);
                    assertEquals(expectedAugmentation(splitIndex, nodeCount), splitRoots[1].augmentation);
                }
            }
        }
    }

    @Test
    public void testConcatenateOnAllTreePairsWithAugmentation() {
        resetAugmentedLeaf();
        List<SizedTreeSpec> allRoots = allValidRootTreesIncludingLeaf(10);
        for (SizedTreeSpec firstSpec : allRoots) {
            for (SizedTreeSpec secondSpec : allRoots) {
                AugmentedTestRedBlackNode firstRoot = createAugmentedTree(firstSpec.spec, 0, 1);
                AugmentedTestRedBlackNode secondRoot = createAugmentedTree(secondSpec.spec, firstSpec.nodeCount, 1);

                AugmentedTestRedBlackNode concatenatedRoot = firstRoot.concatenate(secondRoot);
                assertAugmentedTreeSanity(concatenatedRoot);
                assertEquals(
                        expectedAugmentation(0, firstSpec.nodeCount + secondSpec.nodeCount),
                        concatenatedRoot.augmentation);
            }
        }
    }

    @Test
    public void testInsertOnAllTreesWithAugmentation() {
        resetAugmentedLeaf();
        List<SizedTreeSpec> allRoots = allValidRootTreesIncludingLeaf(10);
        for (SizedTreeSpec spec : allRoots) {
            for (int insertionIndex = 0; insertionIndex <= spec.nodeCount; insertionIndex++) {
                AugmentedTestRedBlackNode root = createAugmentedTree(spec.spec, 0, 2);
                int insertedValue = 2 * insertionIndex - 1;
                AugmentedTestRedBlackNode newNode = new AugmentedTestRedBlackNode(insertedValue);

                AugmentedTestRedBlackNode insertedRoot = root.insert(newNode, false, null);
                assertAugmentedTreeSanity(insertedRoot);

                List<Integer> expectedValues = new ArrayList<Integer>(spec.nodeCount + 1);
                for (int i = 0; i < spec.nodeCount; i++) {
                    if (i == insertionIndex) {
                        expectedValues.add(insertedValue);
                    }
                    expectedValues.add(2 * i);
                }
                if (insertionIndex == spec.nodeCount) {
                    expectedValues.add(insertedValue);
                }
                assertEquals(expectedAugmentation(expectedValues), insertedRoot.augmentation);
            }

            if (spec.nodeCount == 0) {
                continue;
            }

            for (int value = 0; value < spec.nodeCount; value++) {
                AugmentedTestRedBlackNode root = createAugmentedTree(spec.spec, 0, 1);
                AugmentedTestRedBlackNode duplicateNode = new AugmentedTestRedBlackNode(value);
                AugmentedTestRedBlackNode unchangedRoot = root.insert(duplicateNode, false, null);

                assertEquals(root, unchangedRoot);
                assertEquals(null, duplicateNode.parent);
                assertAugmentedTreeSanity(unchangedRoot);
                assertEquals(expectedAugmentation(0, spec.nodeCount), unchangedRoot.augmentation);
            }

            for (int value = 0; value < spec.nodeCount; value++) {
                AugmentedTestRedBlackNode root = createAugmentedTree(spec.spec, 0, 1);
                AugmentedTestRedBlackNode duplicateNode = new AugmentedTestRedBlackNode(value);
                AugmentedTestRedBlackNode insertedRoot = root.insert(duplicateNode, true, null);

                assertAugmentedTreeSanity(insertedRoot);
                List<Integer> expectedValues = new ArrayList<Integer>(spec.nodeCount + 1);
                for (int i = 0; i < spec.nodeCount; i++) {
                    expectedValues.add(i);
                    if (i == value) {
                        expectedValues.add(i);
                    }
                }
                assertEquals(expectedAugmentation(expectedValues), insertedRoot.augmentation);
            }
        }
    }

    @Test
    public void testRemoveOnAllTreesWithAugmentation() {
        resetAugmentedLeaf();
        for (int nodeCount = 1; nodeCount <= 10; nodeCount++) {
            List<TreeSpec> layouts = validRootTrees(nodeCount);
            for (TreeSpec layout : layouts) {
                for (int removeIndex = 0; removeIndex < nodeCount; removeIndex++) {
                    AugmentedTestRedBlackNode root = createAugmentedTree(layout, 0, 1);
                    List<AugmentedTestRedBlackNode> orderedNodes =
                            new ArrayList<AugmentedTestRedBlackNode>(nodeCount);
                    inOrderTraversal(root, orderedNodes);
                    AugmentedTestRedBlackNode removedNode = orderedNodes.get(removeIndex);

                    AugmentedTestRedBlackNode newRoot = removedNode.remove();
                    assertAugmentedTreeSanity(newRoot);

                    List<Integer> expectedValues = new ArrayList<Integer>(nodeCount - 1);
                    for (int i = 0; i < nodeCount; i++) {
                        if (i != removeIndex) {
                            expectedValues.add(i);
                        }
                    }
                    assertEquals(expectedAugmentation(expectedValues), newRoot.augmentation);
                }
            }
        }
    }

    @Test
    public void testRemoveWithoutGettingRootOnAllTreesWithAugmentation() {
        resetAugmentedLeaf();
        for (int nodeCount = 1; nodeCount <= 10; nodeCount++) {
            List<TreeSpec> layouts = validRootTrees(nodeCount);
            for (TreeSpec layout : layouts) {
                for (int removeIndex = 0; removeIndex < nodeCount; removeIndex++) {
                    AugmentedTestRedBlackNode root = createAugmentedTree(layout, 0, 1);
                    List<AugmentedTestRedBlackNode> orderedNodes =
                            new ArrayList<AugmentedTestRedBlackNode>(nodeCount);
                    inOrderTraversal(root, orderedNodes);
                    AugmentedTestRedBlackNode removedNode = orderedNodes.get(removeIndex);

                    AugmentedTestRedBlackNode witness;
                    if (removedNode.parent != null) {
                        witness = removedNode.parent;
                    } else if (!removedNode.left.isLeaf()) {
                        witness = removedNode.left;
                    } else if (!removedNode.right.isLeaf()) {
                        witness = removedNode.right;
                    } else {
                        witness = null;
                    }
                    removedNode.removeWithoutGettingRoot();
                    AugmentedTestRedBlackNode newRoot =
                            witness != null ? witness.root() : AugmentedTestRedBlackNode.LEAF;
                    assertAugmentedTreeSanity(newRoot);

                    List<Integer> expectedValues = new ArrayList<Integer>(nodeCount - 1);
                    for (int i = 0; i < nodeCount; i++) {
                        if (i != removeIndex) {
                            expectedValues.add(i);
                        }
                    }
                    assertEquals(expectedAugmentation(expectedValues), newRoot.augmentation);
                }
            }
        }
    }
}
