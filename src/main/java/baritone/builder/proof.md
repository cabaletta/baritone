# No reachable state forces a 3-way split

This proves the conjecture in the simplified 4-neighbor navmesh model used by
`splitters.md`: in any finite current state, if there is at least one available
placement, then not every available placement is a 3-splitter. Equivalently,
there is always an available placement whose commit leaves at most two relevant
pieces.

The proof is graph-theoretic once the local player-physics facts from
`splitters.md` are accepted.

## 1. Model and local facts

Work in one current connected navmesh component. Let `W` be the finite set of
currently available block placements, counted by block position, not by the
number of possible stances from which the block could be placed.

For a work `w in W`:

- `S(w)` is the block position to place.
- `h(w)` is a stance/handle position from which this placement is available.
- `d(w)` is the affected player position, the blade.

A component is live if it contains a stance for some currently unplaced work.
When a component is live, we may choose a work and a stance witnessing that
liveness. The proof below uses the unique-long-stance-side lemma to ensure that
the same block-position work cannot witness two different minimal fragments in
the only case where that would matter.

We use these local facts.

### Fact 1: unique blade

For each available placement `S`, the affected player position `D` is unique and
lies in:

```text
{ S, S.down(), S.down().down() }.
```

Only one of those three positions can be a valid current player position, since
validity of vertically adjacent player positions would require some cell to be
both air and solid.

### Fact 2: one available work per blade

Conversely, for a fixed blade `D`, the only possible block positions that could
have `D` as blade are:

```text
{ D, D.up(), D.up().up() }.
```

The slice/proximity unlock rule forbids two of these from being eligible at the
same time. Therefore current works and current blades are paired injectively:

```text
w1 != w2  implies  d(w1) != d(w2).
```

This is the `S`/`D` uniqueness used below.

### Fact 3: stub-healing

If a work is long, meaning its stance and blade are separated by a cut
(`h(w)` and `d(w)` are not in the same post-blade side), then committing the
work keeps the stance side with the player's stub. Thus a long work abandons
only components on the far side of its blade from its stance.

In particular, if a fragment `A` contains `h(w)` and `d(w)` is outside `A`, then
`A` is on the kept/player side for `w`; all abandoned live fragments of `w` lie
outside `A`.

### Fact 4: unique long stance

For the player-alive 3-splitters used in the count below, there is at most one
non-blade stance from which the block can be placed. Therefore the same work
cannot witness liveness in two different all-long minimal fragments.

Here is the local reason. A side stance exists because some cardinal neighbor
`S.dir` is already solid and the player can stand on top of it. But that solid
neighbor blocks the corresponding possible player edge at the blade: the player
position in that direction would need this cell as air or headroom, so the blade
cannot be severing an old navmesh connection in that direction.

If there were two distinct side stances, two cardinal directions would be spent
this way. The blade has degree at most four, so at most two old navmesh
directions remain. But a player-alive 3-splitter with a long stance needs three
old sides at its blade: the kept old side containing the stance, plus two
abandoned live sides. Thus a player-alive 3-splitter cannot have two side
stances.

It may also have the jump stance at the blade itself. That stance is short
whenever the blade lies in the fragment being considered, so under the all-long
contradiction used below the chosen works are side placements and have a unique
stance.

### Fact 5: blade tree / no-rings

For all current splitter blades, perform the following local surgery.

For a blade vertex `D`, remove `D` from the current navmesh graph. Let
`C_1, ..., C_k` be the components of `G - D` that were adjacent to `D`. Replace
`D` by a center vertex `D*` and one port vertex `p_i` for each `C_i`. Connect
`D*` to each `p_i` by one edge, and reroute every old edge from `D` into `C_i`
so that it is incident to `p_i` instead.

Do this for every current splitter blade. If two surgeries interact, perform
them one at a time; later surgeries occur wholly on one side of any bridge
already created, so they cannot create a new route around it.

Each edge `D* - p_i` is a bridge. Indeed, by definition of `C_i`, the only way
from `C_i` to any other component of `G - D` in the original graph was through
`D`; after surgery, the only way out of the port side is the single edge
`D* - p_i`.

Every abandoned live fragment of a work is represented by one of these bridge
sides. Placement can only affect edges incident to its unique blade `D`; if a
post-placement old-vertex fragment had an alternate route around the relevant
port edge, then it would not have been abandoned by placing the block.

Now contract every bridge-free piece of the surgically expanded connected graph.
The result is a finite tree `T`: bridges of a connected graph form a tree after
2-edge-connected components are contracted. The abandoned fragments are connected
subtrees hanging off blades of `T`. There is no cycle of blades; any alleged ring
would put a bridge edge on a cycle, contradicting that it is a bridge. Arbitrary
oriented sides of a tree can cross, so the proof below separately shows that
inclusion-minimal abandoned live fragments cannot cross.

## 2. Abandoned live fragments

Assume for contradiction that every work in `W` is a 3-splitter.

For each work `w`, let `Ab(w)` be the set of abandoned live fragments produced
by committing `w`. Since `w` is a 3-splitter:

```text
|Ab(w)| >= 2.
```

Let:

```text
F = union over w of Ab(w)
M = the inclusion-minimal elements of F
```

Elements of `M` are the minimal abandoned live fragments.

Every fragment in `F` contains some minimal fragment: start with the fragment and
descend by strict inclusion while possible. The family is finite.

## 3. Minimal abandoned fragments are terminal and disjoint

We first record the tree fact needed later.

### Lemma 1

Distinct fragments in `M` are disjoint terminal subtrees of `T`.

### Proof

Each abandoned fragment is a component of `T - x` for some blade `x`.

Take two abandoned fragments `A` and `B`, generated at blades `a` and `b`.
If they intersect and one contains the other, minimality forces equality.
So suppose they intersect and neither contains the other.

In a tree, that crossing shape can happen only if:

```text
b in A
a in B
```

Now look at the work that generated `B`, with blade `b`. Since `B` is abandoned
by that work, `B` is not the kept side. Since that work is a 3-splitter, it has
at least one other abandoned live fragment `C != B`.

All components of `T - b` other than the one containing `a` lie strictly inside
`A`, because `b in A` and `A` is a component of `T - a`. The fragment `B` is the
component containing `a`, so the other abandoned live fragment `C` satisfies:

```text
C proper-subset A.
```

That contradicts minimality of `A`.

Therefore two distinct minimal fragments cannot cross, and they cannot be nested.
They are disjoint. Since each is a component attached to the rest of the tree
through one blade mouth, each is terminal after contracting it to a single node.
Qed.

## 4. Existential short-work lemma

The strong target in `proof_attempts.md` was:

```text
Every minimal abandoned live fragment contains a short work.
```

We only need the following weaker statement.

### Lemma 2: existential short work at a minimal fragment

At least one minimal abandoned live fragment `A in M` contains a work `w` whose
blade also lies in `A`.

Equivalently, some minimal abandoned live fragment contains a short work.

### Proof

Assume the opposite: no fragment in `M` contains a short work.

For each `A in M`, choose one work `w_A` with `h(w_A) in A`. Such a work exists
because `A` is live. Since `A` contains no short work:

```text
d(w_A) notin A.
```

First, `d(w_A)` is not inside any minimal fragment.

Suppose `d(w_A) in B` for some `B in M`. Since the minimal fragments are
disjoint and `d(w_A) notin A`, we have `B != A`.

The fragment `B` is terminal: it has one mouth to the rest of `T`. Removing the
blade `d(w_A)` inside `B`, the component containing `A` is the mouth/outside
component. Every other component of `T - d(w_A)` is a proper subtree of `B`.

By stub-healing, because `h(w_A) in A`, the component containing `A` is the kept
side for `w_A`. Since `w_A` is a 3-splitter, it abandons at least two live
fragments, both away from that kept side. Hence at least one abandoned live
fragment is a proper subset of `B`, contradicting minimality of `B`.

So every chosen blade `d(w_A)` lies outside all minimal fragments.

Now contract each `A in M` to a terminal leaf, and let `K` be the minimal subtree
of `T` spanning these leaves. Let `n = |M|`.

Fix `A in M`. The work `w_A` has its handle in `A` and its blade outside `A`.
By stub-healing, `A` is on the kept/player side of `w_A`. Since `w_A` is a
3-splitter, it has at least two abandoned live fragments in components of
`T - d(w_A)` not containing `A`.

Each of those abandoned live fragments contains some minimal fragment. Therefore
`T - d(w_A)` has at least three components containing leaves of `K`:

```text
1. the component containing A
2. a component containing some B1 in M
3. a different component containing some B2 in M
```

Thus `d(w_A)` is a branch vertex of `K`.

The map:

```text
A -> d(w_A)
```

is injective. Indeed, if two distinct minimal fragments `A` and `B` chose the
same work `w`, then both would contain long stances for `w`: neither contains
`d(w)`, by the argument above that chosen blades lie outside all minimal
fragments. This contradicts Fact 4, the unique long stance. Therefore the
chosen works are distinct; by Fact 2, distinct works have distinct blades.

Therefore `K` has at least `n` distinct branch vertices.

But a finite tree with `n` leaves has at most `n - 2` branch vertices of degree
at least 3. To see this, suppress degree-2 vertices. If the resulting tree has
`L` leaves and `B` branch vertices, then:

```text
L = 2 + sum over branch vertices v of (deg(v) - 2)
```

so `B <= L - 2`. Here `L = n`, contradiction.

Therefore some minimal abandoned live fragment contains a short work. Qed.

## 5. Final contradiction

Pick a minimal abandoned live fragment `A in M` containing a short work `w`.
Thus:

```text
h(w) in A
d(w) in A
```

Since `A in F`, it was abandoned by some parent work `p`. Let `c = d(p)` be the
blade/mouth whose deletion produced `A`.

The blade `d(w)` lies strictly inside the terminal subtree `A`. In the tree
`T - d(w)`, at most one component contains the mouth `c`, hence at most one
component can contain anything outside `A`. Every other component of
`T - d(w)` is a proper subtree of `A`.

The work `w` is a 3-splitter by the contradiction assumption, so it abandons at
least two live fragments. At most one of those abandoned fragments can be the
component containing the mouth `c`. Therefore at least one abandoned live
fragment `A'` of `w` satisfies:

```text
A' proper-subset A.
```

But `A' in F`, contradicting that `A` was inclusion-minimal in `F`.

This contradiction shows that the assumption was false. Hence not every
available placement is a 3-splitter.

## 6. The theorem

In the simplified 4-neighbor navmesh model, using the local blade uniqueness,
stub-healing, and blade-tree facts above:

```text
For every finite current state with at least one available placement,
there exists an available placement whose commit leaves at most two
relevant components.
```

Equivalently, the planner is never forced to commit a 3-way split.

## 7. What must be checked against the implementation model

The graph proof is complete given the local physics facts in Section 1. The
facts that deserve direct mechanical or code-level checking are:

1. `S -> D` uniqueness.
2. `D -> S` uniqueness among currently eligible placements.
3. Stub-healing: a long placement keeps the stance side with the player's stub.
4. Unique long stance for a player-alive 3-splitter.
5. Placement affects only edges incident to the unique blade `D`, so the
   blade-tree surgery faithfully represents every abandoned old-vertex fragment
   as a bridge side in the current navmesh.

The proof does not use global Y-ordering, does not use a lowest/highest splitter,
and does not need the stronger SWL statement that every minimal fragment contains
a short work.
