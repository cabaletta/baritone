/*
 * This file was originally written by btrekkie under the MIT license, which is compatible with the LGPL license for this usage within Baritone
 * https://github.com/btrekkie/RedBlackNode/
 */

package com.github.btrekkie.red_black_node.test;

import baritone.builder.utils.com.github.btrekkie.red_black_node.RedBlackNode;
import org.junit.Test;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.fail;

public class RedBlackNodeErrorsTest {
    private static class AugmentControlNode extends RedBlackNode<AugmentControlNode> {
        public static final AugmentControlNode LEAF = new AugmentControlNode();

        public int value;
        public boolean augmentResult;

        public AugmentControlNode(int value, boolean augmentResult) {
            this.value = value;
            this.augmentResult = augmentResult;
        }

        private AugmentControlNode() {

        }

        @Override
        public boolean augment() {
            return augmentResult;
        }

        @Override
        public int compareTo(AugmentControlNode other) {
            return Integer.compare(value, other.value);
        }
    }

    private interface ThrowingRunnable {
        void run();
    }

    private void expectException(
            Class<? extends Throwable> expectedType, String expectedMessage, ThrowingRunnable runnable) {
        try {
            runnable.run();
            fail("Expected " + expectedType.getSimpleName());
        } catch (Throwable throwable) {
            if (!expectedType.isInstance(throwable)) {
                fail("Expected " + expectedType.getSimpleName() + " but got " + throwable.getClass().getSimpleName());
            }
            assertEquals(expectedMessage, throwable.getMessage());
        }
    }

    private void resetLeaf() {
        TestRedBlackNode.LEAF.left = null;
        TestRedBlackNode.LEAF.right = null;
        TestRedBlackNode.LEAF.parent = null;
        TestRedBlackNode.LEAF.isRed = false;
        TestRedBlackNode.LEAF.isValid = true;
    }

    private TestRedBlackNode singletonTreeNode(int value) {
        TestRedBlackNode node = new TestRedBlackNode(value);
        node.parent = null;
        node.left = TestRedBlackNode.LEAF;
        node.right = TestRedBlackNode.LEAF;
        node.isRed = false;
        node.isValid = true;
        return node;
    }

    private void resetAugmentLeaf() {
        AugmentControlNode.LEAF.left = null;
        AugmentControlNode.LEAF.right = null;
        AugmentControlNode.LEAF.parent = null;
        AugmentControlNode.LEAF.isRed = false;
    }

    private AugmentControlNode augmentNode(int value, boolean isRed, boolean augmentResult) {
        AugmentControlNode node = new AugmentControlNode(value, augmentResult);
        node.parent = null;
        node.left = AugmentControlNode.LEAF;
        node.right = AugmentControlNode.LEAF;
        node.isRed = isRed;
        return node;
    }

    @Test
    public void testRotationInsertionAndRemoveErrors() {
        resetLeaf();
        final TestRedBlackNode root = singletonTreeNode(1);

        expectException(IllegalArgumentException.class, "The node or its right child is a leaf", new ThrowingRunnable() {
            @Override
            public void run() {
                TestRedBlackNode.LEAF.rotateLeft();
            }
        });
        expectException(IllegalArgumentException.class, "The node or its left child is a leaf", new ThrowingRunnable() {
            @Override
            public void run() {
                TestRedBlackNode.LEAF.rotateRight();
            }
        });
        expectException(IllegalArgumentException.class, "The node must be red", new ThrowingRunnable() {
            @Override
            public void run() {
                root.fixInsertionWithoutGettingRoot();
            }
        });

        final TestRedBlackNode nonRoot = singletonTreeNode(0);
        root.left = nonRoot;
        nonRoot.parent = root;
        expectException(IllegalArgumentException.class, "This is not the root of a tree", new ThrowingRunnable() {
            @Override
            public void run() {
                nonRoot.insert(new TestRedBlackNode(2), false, null);
            }
        });

        expectException(IllegalArgumentException.class, "Attempted to remove a leaf node", new ThrowingRunnable() {
            @Override
            public void run() {
                TestRedBlackNode.LEAF.removeWithoutGettingRoot();
            }
        });
        expectException(IllegalArgumentException.class, "Attempted to remove a leaf node", new ThrowingRunnable() {
            @Override
            public void run() {
                TestRedBlackNode.LEAF.remove();
            }
        });
    }

    @Test
    public void testConcatenateAndSplitErrors() {
        resetLeaf();
        final TestRedBlackNode firstRoot = singletonTreeNode(1);
        final TestRedBlackNode firstChild = singletonTreeNode(0);
        firstRoot.left = firstChild;
        firstChild.parent = firstRoot;
        final TestRedBlackNode lastRoot = singletonTreeNode(2);
        final TestRedBlackNode pivot = singletonTreeNode(3);

        expectException(IllegalArgumentException.class, "The node is not the root of a tree", new ThrowingRunnable() {
            @Override
            public void run() {
                firstChild.concatenate(lastRoot, pivot);
            }
        });
        expectException(IllegalArgumentException.class, "The node is not the root of a tree", new ThrowingRunnable() {
            @Override
            public void run() {
                firstChild.concatenate(lastRoot);
            }
        });

        final TestRedBlackNode notRoot = singletonTreeNode(4);
        firstRoot.right = notRoot;
        notRoot.parent = firstRoot;
        expectException(IllegalArgumentException.class, "This is not the root of a tree", new ThrowingRunnable() {
            @Override
            public void run() {
                notRoot.split(firstRoot);
            }
        });

        expectException(IllegalArgumentException.class, "The root or the split node is a leaf", new ThrowingRunnable() {
            @Override
            public void run() {
                TestRedBlackNode.LEAF.split(TestRedBlackNode.LEAF);
            }
        });
        expectException(IllegalArgumentException.class, "The root or the split node is a leaf", new ThrowingRunnable() {
            @Override
            public void run() {
                firstRoot.split(TestRedBlackNode.LEAF);
            }
        });

        final TestRedBlackNode otherRoot = singletonTreeNode(5);
        expectException(IllegalArgumentException.class, "The split node does not belong to this tree", new ThrowingRunnable() {
            @Override
            public void run() {
                firstRoot.split(otherRoot);
            }
        });
    }

    @Test
    public void testValidationErrorPaths() {
        resetLeaf();
        final TestRedBlackNode rootWithWrongRightParent = singletonTreeNode(10);
        final TestRedBlackNode left = singletonTreeNode(9);
        final TestRedBlackNode right = singletonTreeNode(11);
        rootWithWrongRightParent.left = left;
        rootWithWrongRightParent.right = right;
        left.parent = rootWithWrongRightParent;
        right.parent = left;
        expectException(RuntimeException.class, "right.parent != this", new ThrowingRunnable() {
            @Override
            public void run() {
                rootWithWrongRightParent.assertSubtreeIsValidRedBlack();
            }
        });

        resetLeaf();
        final TestRedBlackNode rootWithExtraBlackLevel = singletonTreeNode(20);
        final TestRedBlackNode rightChild = singletonTreeNode(21);
        final TestRedBlackNode rightGrandChild = singletonTreeNode(22);
        rootWithExtraBlackLevel.right = rightChild;
        rightChild.parent = rootWithExtraBlackLevel;
        rightChild.left = rightGrandChild;
        rightGrandChild.parent = rightChild;
        expectException(
                RuntimeException.class,
                "Not all root-to-leaf paths have the same number of black nodes",
                new ThrowingRunnable() {
                    @Override
                    public void run() {
                        rootWithExtraBlackLevel.assertSubtreeIsValidRedBlack();
                    }
                });

        resetLeaf();
        final TestRedBlackNode outOfOrderRoot = singletonTreeNode(30);
        final TestRedBlackNode outOfOrderRight = singletonTreeNode(29);
        outOfOrderRoot.right = outOfOrderRight;
        outOfOrderRight.parent = outOfOrderRoot;
        expectException(RuntimeException.class, "The nodes are not ordered correctly", new ThrowingRunnable() {
            @Override
            public void run() {
                outOfOrderRoot.assertOrderIsValid(null);
            }
        });
    }

    @Test
    public void testFixInsertionWrappersAndBaseAssertNodeCoverage() {
        resetAugmentLeaf();

        // Cover the base class no-op implementation.
        AugmentControlNode baseNode = augmentNode(0, false, true);
        baseNode.assertNodeIsValid();

        // Hit fixInsertionWithoutGettingRoot() wrapper and its early augment break path.
        AugmentControlNode root = augmentNode(2, false, false);
        AugmentControlNode inserted = augmentNode(1, true, true);
        root.left = inserted;
        inserted.parent = root;
        inserted.fixInsertionWithoutGettingRoot();
        assertEquals(root, inserted.root());

        // Hit fixInsertion(boolean) wrapper.
        AugmentControlNode secondRoot = augmentNode(4, false, false);
        AugmentControlNode secondInserted = augmentNode(3, true, true);
        secondRoot.left = secondInserted;
        secondInserted.parent = secondRoot;
        assertEquals(secondRoot, secondInserted.fixInsertion(true));
    }

    @Test
    public void testRemoveAugmentBreakPaths() {
        resetAugmentLeaf();

        // removeWithoutGettingRoot(): child replacement branch with augment() returning false.
        AugmentControlNode parent = augmentNode(10, false, false);
        AugmentControlNode removed = augmentNode(8, false, true);
        AugmentControlNode child = augmentNode(7, false, true);
        parent.left = removed;
        removed.parent = parent;
        removed.left = child;
        child.parent = removed;
        removed.removeWithoutGettingRoot();
        assertEquals(child, parent.left);

        resetAugmentLeaf();

        // removeWithoutGettingRoot(): red-leaf branch with augment() returning false.
        AugmentControlNode parentForRedLeaf = augmentNode(20, false, false);
        AugmentControlNode redLeaf = augmentNode(19, true, true);
        parentForRedLeaf.left = redLeaf;
        redLeaf.parent = parentForRedLeaf;
        redLeaf.removeWithoutGettingRoot();
        assertEquals(AugmentControlNode.LEAF, parentForRedLeaf.left);
    }

    @Test
    public void testFixSiblingDeletionAugmentBreakPath() {
        resetAugmentLeaf();

        // Build a valid tree where removing "removedLeaf" triggers fixSiblingDeletion with:
        // 1) an initial sibling-is-red rotation, and
        // 2) ancestor augmentation propagation that breaks when reaching great-grandparent.
        AugmentControlNode greatGrandparent = augmentNode(50, false, false);
        AugmentControlNode parent = augmentNode(40, false, true);
        AugmentControlNode removedLeaf = augmentNode(35, false, true);
        AugmentControlNode redSibling = augmentNode(45, true, true);
        AugmentControlNode siblingAfterRotation = augmentNode(42, false, true);
        AugmentControlNode siblingRightChild = augmentNode(47, false, true);

        AugmentControlNode rightSubtreeRoot = augmentNode(60, false, true);
        AugmentControlNode rightSubtreeLeft = augmentNode(55, false, true);
        AugmentControlNode rightSubtreeRight = augmentNode(65, false, true);

        greatGrandparent.left = parent;
        parent.parent = greatGrandparent;
        greatGrandparent.right = rightSubtreeRoot;
        rightSubtreeRoot.parent = greatGrandparent;
        rightSubtreeRoot.left = rightSubtreeLeft;
        rightSubtreeLeft.parent = rightSubtreeRoot;
        rightSubtreeRoot.right = rightSubtreeRight;
        rightSubtreeRight.parent = rightSubtreeRoot;

        parent.left = removedLeaf;
        removedLeaf.parent = parent;
        parent.right = redSibling;
        redSibling.parent = parent;
        redSibling.left = siblingAfterRotation;
        siblingAfterRotation.parent = redSibling;
        redSibling.right = siblingRightChild;
        siblingRightChild.parent = redSibling;

        removedLeaf.removeWithoutGettingRoot();
        greatGrandparent.assertSubtreeIsValidRedBlack();
    }
}
