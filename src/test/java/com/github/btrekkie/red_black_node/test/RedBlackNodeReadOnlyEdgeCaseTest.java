/*
 * This file was originally written by btrekkie under the MIT license, which is compatible with the LGPL license for this usage within Baritone
 * https://github.com/btrekkie/RedBlackNode/
 */

package com.github.btrekkie.red_black_node.test;

import baritone.builder.utils.com.github.btrekkie.red_black_node.RedBlackNode;
import org.junit.Test;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;
import static org.junit.Assert.fail;

public class RedBlackNodeReadOnlyEdgeCaseTest {
    private static class BareRedBlackNode extends RedBlackNode<BareRedBlackNode> {
        public static final BareRedBlackNode LEAF = new BareRedBlackNode();

        @SuppressWarnings("unused")
        public int value;

        public BareRedBlackNode(int value) {
            this.value = value;
        }

        private BareRedBlackNode() {

        }
    }

    private interface ThrowingRunnable {
        void run();
    }

    private void expectException(Class<? extends Throwable> expected, ThrowingRunnable runnable) {
        try {
            runnable.run();
            fail("Expected " + expected.getSimpleName());
        } catch (Throwable throwable) {
            if (!expected.isInstance(throwable)) {
                fail("Expected " + expected.getSimpleName() + " but got " + throwable.getClass().getSimpleName());
            }
        }
    }

    private void resetLeaf() {
        BareRedBlackNode.LEAF.left = null;
        BareRedBlackNode.LEAF.right = null;
        BareRedBlackNode.LEAF.parent = null;
        BareRedBlackNode.LEAF.isRed = false;
    }

    private BareRedBlackNode singletonTreeNode(int value) {
        BareRedBlackNode node = new BareRedBlackNode(value);
        node.parent = null;
        node.left = BareRedBlackNode.LEAF;
        node.right = BareRedBlackNode.LEAF;
        node.isRed = false;
        return node;
    }

    private BareRedBlackNode[] simpleThreeNodeTree() {
        BareRedBlackNode left = singletonTreeNode(0);
        BareRedBlackNode root = singletonTreeNode(1);
        BareRedBlackNode right = singletonTreeNode(2);
        root.left = left;
        root.right = right;
        left.parent = root;
        right.parent = root;
        return new BareRedBlackNode[] {left, root, right};
    }

    private BareRedBlackNode[] deepTree() {
        // In-order sequence: f, c, a, d, root, b, e
        BareRedBlackNode root = singletonTreeNode(0);
        BareRedBlackNode a = singletonTreeNode(1);
        BareRedBlackNode b = singletonTreeNode(2);
        BareRedBlackNode c = singletonTreeNode(3);
        BareRedBlackNode d = singletonTreeNode(4);
        BareRedBlackNode e = singletonTreeNode(5);
        BareRedBlackNode f = singletonTreeNode(6);

        root.left = a;
        a.parent = root;
        root.right = b;
        b.parent = root;

        a.left = c;
        c.parent = a;
        a.right = d;
        d.parent = a;

        b.right = e;
        e.parent = b;

        c.left = f;
        f.parent = c;

        return new BareRedBlackNode[] {root, a, b, c, d, e, f};
    }

    @Test
    public void testLeafReadOnlyMethods() {
        resetLeaf();
        assertEquals(BareRedBlackNode.LEAF, BareRedBlackNode.LEAF.root());
        assertEquals(null, BareRedBlackNode.LEAF.min());
        assertEquals(null, BareRedBlackNode.LEAF.max());
    }

    @Test
    public void testLeafPredecessorThrows() {
        resetLeaf();
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                BareRedBlackNode.LEAF.predecessor();
            }
        });
    }

    @Test
    public void testLeafSuccessorThrows() {
        resetLeaf();
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                BareRedBlackNode.LEAF.successor();
            }
        });
    }

    @Test
    public void testCompareToOnSimpleTree() {
        resetLeaf();
        BareRedBlackNode[] tree = simpleThreeNodeTree();
        BareRedBlackNode left = tree[0];
        BareRedBlackNode root = tree[1];
        BareRedBlackNode right = tree[2];
        assertEquals(0, left.compareTo(left));
        assertEquals(0, root.compareTo(root));
        assertEquals(0, right.compareTo(right));
        assertTrue(left.compareTo(root) < 0);
        assertTrue(left.compareTo(right) < 0);
        assertTrue(root.compareTo(left) > 0);
        assertTrue(root.compareTo(right) < 0);
        assertTrue(right.compareTo(root) > 0);
        assertTrue(right.compareTo(left) > 0);
    }

    @Test
    public void testCompareToOnDeepTree() {
        resetLeaf();
        BareRedBlackNode[] tree = deepTree();
        BareRedBlackNode b = tree[2];
        BareRedBlackNode e = tree[5];
        BareRedBlackNode f = tree[6];

        assertTrue(f.compareTo(b) < 0);
        assertTrue(b.compareTo(f) > 0);
        assertTrue(f.compareTo(e) < 0);
        assertTrue(e.compareTo(f) > 0);
    }

    @Test
    public void testLcaOnSimpleTree() {
        resetLeaf();
        BareRedBlackNode[] tree = simpleThreeNodeTree();
        BareRedBlackNode left = tree[0];
        BareRedBlackNode root = tree[1];
        BareRedBlackNode right = tree[2];
        assertEquals(left, left.lca(left));
        assertEquals(root, left.lca(root));
        assertEquals(root, left.lca(right));
        assertEquals(root, root.lca(right));
    }

    @Test
    public void testPredecessorAndSuccessorOnSimpleTree() {
        resetLeaf();
        BareRedBlackNode[] tree = simpleThreeNodeTree();
        BareRedBlackNode left = tree[0];
        BareRedBlackNode root = tree[1];
        BareRedBlackNode right = tree[2];
        assertEquals(null, left.predecessor());
        assertEquals(root, left.successor());
        assertEquals(left, root.predecessor());
        assertEquals(right, root.successor());
        assertEquals(root, right.predecessor());
        assertEquals(null, right.successor());
    }

    @Test
    public void testRootMinMaxOnSimpleTree() {
        resetLeaf();
        BareRedBlackNode[] tree = simpleThreeNodeTree();
        BareRedBlackNode left = tree[0];
        BareRedBlackNode root = tree[1];
        BareRedBlackNode right = tree[2];
        assertEquals(root, left.root());
        assertEquals(root, root.root());
        assertEquals(root, right.root());
        assertEquals(left, root.min());
        assertEquals(right, root.max());
        assertEquals(left, left.min());
        assertEquals(left, left.max());
        assertEquals(right, right.min());
        assertEquals(right, right.max());
    }

    @Test
    public void testCompareToRejectsLeafUsage() {
        resetLeaf();
        final BareRedBlackNode node = singletonTreeNode(1);
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                node.compareTo(BareRedBlackNode.LEAF);
            }
        });
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                BareRedBlackNode.LEAF.compareTo(node);
            }
        });
    }

    @Test
    public void testLcaRejectsLeafUsage() {
        resetLeaf();
        final BareRedBlackNode node = singletonTreeNode(1);
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                node.lca(BareRedBlackNode.LEAF);
            }
        });
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                BareRedBlackNode.LEAF.lca(node);
            }
        });
    }

    @Test
    public void testCompareToRejectsDifferentTrees() {
        resetLeaf();
        final BareRedBlackNode first = singletonTreeNode(1);
        final BareRedBlackNode second = singletonTreeNode(2);
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                first.compareTo(second);
            }
        });
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                second.compareTo(first);
            }
        });
    }

    @Test
    public void testLcaRejectsDifferentTrees() {
        resetLeaf();
        final BareRedBlackNode first = singletonTreeNode(1);
        final BareRedBlackNode second = singletonTreeNode(2);
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                first.lca(second);
            }
        });
        expectException(IllegalArgumentException.class, new ThrowingRunnable() {
            @Override
            public void run() {
                second.lca(first);
            }
        });
    }
}
