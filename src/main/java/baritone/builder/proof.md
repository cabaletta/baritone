# No reachable state forces a 3-way split

This proves the following claim in the simplified 4-neighbor model: in any
finite current navmesh state, if at least one placement is available, then not
every available placement is a 3-splitter. Equivalently, some available
placement leaves at most two relevant post-commit pieces.

The `S = D.up.up` central-component concern is handled by the residual-`D`
suppression in Lemma 6. Multiple stances for the same work are handled by
choosing one representative stance per work and defining liveness by works, not
by stance multiplicity. The proof uses a conservative `H`-fragment count that
ignores stub re-merging; real abandoned fragments are a subset of these
`H`-fragments, so proving that some work is not an `H`-3-splitter also proves
that it is not a real 3-splitter.

The assumptions are only the primitive movement/placement model below, plus the
builder unlock invariant that vertically-near blocks in one column are not
eligible at the same time. All splitter-specific facts are derived as lemmas.

## 1. Primitive model

The world is a grid of air/solid cells. For a grid position `p`, write `p.up`,
`p.down`, and `p.dir` for the four horizontal cardinal directions.

### Player positions

A player position `p` is valid exactly when:

```text
p       is air
p.up    is air
p.down  is solid
```

The current navmesh `G` is one finite connected component of valid player
positions.

### Movement edges

`G` has only cardinal neighbor edges.

For a flat move between horizontal neighbors `u` and `v`, the required cells are:

```text
air:   u, v, u.up, v.up
solid: u.down, v.down
```

For a one-step ascend from lower `u` to higher `v`, with `v` one horizontal step
away and one block up, the flat requirements for `u` and `v` still hold, and in
addition:

```text
u.up.up is air
```

The graph is undirected; an allowed ascend is also an allowed descend.

### Placements and stances

A work is a currently eligible block placement at an air block position `S`.
Committing the work changes only `S` from air to solid, and the player ends at
the stub position:

```text
S.up()
```

Eligibility includes that this post-commit stub is a valid player position.

A work may be available from one or more stances. The only stance geometry used
below is:

- A jump stance, when present, is the player position `S` itself.
- A side stance in direction `dir`, when present, stands on the adjacent solid
  support `S.dir`, i.e. at player position `S.dir.up`.

Works are counted by block position `S`, not by the number of stances that can
place the same block. For every currently available work `v`, fix one
representative stance:

```text
h(v)
```

If `v` has multiple possible stances, choose one arbitrarily. All stances for
`v` place the same block and leave the player at the same stub, so extra stances
are duplicate access to the same unit of remaining work, not additional work.
When this proof considers hypothetically committing `v`, it means committing it
from the representative stance `h(v)`.

A component is live relative to a hypothetical committed work `w` if it contains
`h(v)` for some currently available work `v != w`. The committed work's own
representative stance does not make an abandoned fragment live; that would be
the circular case rejected in `splitters.md`.

This is intentionally work-liveness, not any-stance liveness. It is the planner
spec assumed here: one pending block placement contributes at most one live
fragment.

### Builder unlock invariant

For any grid position `D`, at most one of:

```text
D, D.up, D.up.up
```

is currently eligible as a work. This is the slice/proximity ordering invariant:
the builder does not unlock two vertically-near block placements in the same
column at once.

Equivalently, no two currently eligible placements in the same column have
vertical coordinates differing by `1` or `2`. In particular, if `(x, y, z)` is
currently eligible, then neither `(x, y - 1, z)`, `(x, y - 2, z)`,
`(x, y + 1, z)`, nor `(x, y + 2, z)` is currently eligible.

This is the only non-movement primitive used below.

## 2. Derived local lemmas

### Lemma 1: a placement has a unique blade

Changing `S` from air to solid can invalidate only edges incident to player
positions in:

```text
{ S, S.down, S.down.down }.
```

Therefore, if the placement affects the current navmesh at all, it has a unique
affected player position `D`, called its blade.

### Proof

An existing edge can be invalidated only because it previously required `S` to
be air.

From the movement rules, an edge can read an air cell only as:

```text
p, p.up, or p.up.up
```

for one of its endpoint player positions `p`; the `p.up.up` case occurs only for
ascend clearance. Thus if an edge reads `S`, its endpoint `p` is one of:

```text
S, S.down, S.down.down.
```

No two of these three positions can both be valid player positions. For adjacent
vertical positions, one cell would have to be both air and solid; for positions
two apart, the middle cell would have to be both air and solid.

So at most one current player position can have incident edges invalidated by
placing `S`. That position, when it exists, is the blade `D`. Qed.

### Lemma 2: placement affects only the blade

For a work with blade `D`, every old navmesh edge changed by committing the work
is incident to `D`.

### Proof

This is immediate from Lemma 1: any old edge affected by the air-to-solid change
at `S` has an endpoint in `{S, S.down, S.down.down}`, and at most one of those is
a current player position. That one is `D`. Qed.

### Lemma 3: one eligible work per blade

Distinct currently eligible works have distinct blades.

### Proof

If a work has blade `D`, then by Lemma 1 its block position `S` must lie in:

```text
{ D, D.up, D.up.up }.
```

The builder unlock invariant says that at most one of those three block
positions is currently eligible. Hence two distinct eligible works cannot share
the same blade. Qed.

### Lemma 4: stub-healing

Let a work `w` have side stance `h`, block `S`, and blade `D`. After committing
the work, the player's stub component contains the old side containing `h`.

Consequently, in the normalized blade tree constructed in Lemma 6, if a
component of `T - b(w)` contains a side stance for `w`, then that component is
the kept/player side for `w`; all conservative `H`-abandoned live fragments of
`w` lie outside it.

### Proof

For a side stance in direction `dir`, the stance is:

```text
h = S.dir.up
```

and `S.dir` is solid. After placement, `S` is solid and the player is at
`S.up`. The positions `h` and `S.up` are flat horizontal neighbors with solid
support below them (`S.dir` and `S` respectively), and both have the required
air/headroom because `h` was a valid stance and `S.up` is the post-placement
player position. Therefore the stub is connected to the old stance side.

A jump stance is `h = S`. If a jump stance exists, then `S` is a valid current
player position, so the blade is also `S`; the work is short rather than long.
The long case relevant to this lemma is therefore exactly the side-stance case
above.

Thus a long placement keeps the stance side with the player, so it cannot
abandon the component containing its own stance. For a jump placement, the stub
is reached by the jump itself, and this is the short `D = S` case. Qed.

### Lemma 5: a work witnesses at most one disjoint fragment

Let `A` and `B` be disjoint fragments. The same work cannot witness liveness for
both `A` and `B`.

### Proof

A work `v` witnesses liveness only through its representative stance `h(v)`.
That is a single current player position. It cannot lie in two disjoint
fragments. Qed.

### Lemma 6: blade tree / no-rings

There is a finite tree `T` representing all current splitter bottlenecks, with
every conservative `H`-abandoned live fragment represented by a connected
subtree cut off at a single blade vertex of `T`.

### Proof

We first build an auxiliary connected graph `H` from the current navmesh graph
`G`. The graph `H` is not a movement graph; it is a bookkeeping graph whose
components after deleting a normalized blade match the old-edge deletion caused
by the corresponding placement, before adding the post-commit stub `S.up`.

For every splitter work `w`, with block `S` and old blade player position `D`,
replace the single old vertex `D` by a connected local gadget. These
replacements are vertex-disjoint because distinct works have distinct old blade
positions by Lemma 3.

Let:

```text
C_1, ..., C_k
```

be the components of `G - D` adjacent to `D`. These are the old ports of `D`.
Classify a port `C_i` as:

- surviving, if after committing `w` the old position `D`, when it still exists,
  remains connected to `C_i` by some old edge;
- cut, otherwise.

Only edges incident to `D` can change, by Lemma 2.

If committing `w` makes `D` invalid (`S = D` or `S = D.up`), replace `D` by one
new blade vertex `b(w)`. Every old edge `D--q` is rerouted to `b(w)--q`.

If committing `w` leaves `D` valid (`S = D.up.up`), split `D` into two vertices:

```text
b(w) -- r(w)
```

where `b(w)` is the blade vertex and `r(w)` is the residual old player position
`D`. Every old edge `D--q` into a cut port is rerouted to `b(w)--q`; every old
edge `D--q` into a surviving port is rerouted to `r(w)--q`.

This is the promised suppression of the residual `D`. In the `S = D.up.up`
case, the old pre-stub components are the residual component, if any, plus the
cut ports. A 3-splitter has a kept old component containing its
representative stance and at least two abandoned live old fragments. If the kept
component is residual, then two abandoned cut ports are needed. If the kept
component is itself a cut port, then at least one further abandoned cut port is
needed, and the kept cut port is also cut. Either way, at least two ports are
cut. Since the navmesh degree is at most four, at most two ports survive. After
deleting `b(w)`, the residual side therefore has degree at most two: if two
ports survive, `r(w)` is just the permanent short-circuit between them; if one
port survives, `r(w)` is absorbed into that side; if no port survives, `r(w)` is
an isolated old-position atom. Any liveness witnessed exactly at `D` is carried
by this residual component.

For this work, before adding the stub, the old components produced by the
placement are exactly the components obtained by deleting `b(w)` from this
local gadget graph. The cut ports become the detached old sides. The residual
component, if present, contains exactly the old `D` material and the surviving
ports, connected exactly as they remain connected after the placement.

Now perform all of these replacements at once to obtain `H`. Formally, treat
each old edge as two half-edges incident to its endpoints, replace every old
blade vertex by its local gadget, and attach each half-edge formerly incident to
that blade to the appropriate gadget vertex. If an old edge has blades at both
endpoints, both half-edges are rerouted this way and then joined as the same
edge.

Each local gadget is connected before any blade is deleted, so replacing other
old blade vertices does not change which side of `b(w)` a vertex belongs to.
More explicitly, fix `w`. For any other work `v`, its old blade is a vertex
inside one component of the old pre-stub graph for `w`. Replacing that vertex by
the connected gadget for `v` only expands material inside that same component;
it cannot join two different components of the old pre-stub graph for `w`,
because all connections it adds are replacements for routes that already passed
through that one old vertex. If an old neighbor of `D(v)` changes component when
committing `w`, the changed edge is incident to `D(w)` by Lemma 2; that endpoint
is precisely the normalized blade deleted in `H - b(w)`, so the replacement
cannot create a bypass between two components of `H - b(w)`.

Therefore, for every work `w`, the components of `H - b(w)` are exactly the
old pre-stub components of `w`, with unrelated old blade vertices expanded into
connected gadgets inside those components.

The real committed navmesh then adds the player's stub `S.up` and whatever new
movement edges from that stub are valid. This can only merge components of
`H - b(w)` into the player's kept component: the stub is the player's position
after the commit, and any old component adjacent to the stub becomes part of the
player component. The stub cannot create a new abandoned component or split an
old one. Hence every real abandoned live fragment is one of the live components
of `H - b(w)` counted by the `H`-fragment definition in Section 3; the `H` count
is a conservative over-count of real abandoned fragments.

If `w` is a real 3-splitter, then `H - b(w)` has at least two conservative
`H`-abandoned live components, so `b(w)` is an articulation vertex of `H`.
Distinct works have distinct old blade positions by Lemma 3, so their local
gadgets, and hence their normalized blade vertices `b(w)`, are distinct vertices
of `H`.

Let `T` be the block-cut tree of `H`: its nodes are the articulation vertices of
`H` and the biconnected blocks of `H`, with an edge from articulation vertex
`x` to block `B` exactly when `x in B`. This is a finite tree for every finite
connected graph `H`.

A standard property of the block-cut tree is that, for any articulation vertex
`x`, the connected components of `H - x` are in one-to-one correspondence with
the connected components of `T - x`. The correspondence sends a component of
`H - x` to the subtree induced by:

- the articulation vertices contained in that component, and
- the block nodes whose underlying block intersects that component.

Applying this with `x = b(w)`, every conservative `H`-abandoned live fragment of
`w` is a component of `T - b(w)`, hence a one-mouth subtree cut off at a single
blade vertex. The normalized blades are distinct articulation nodes of `T`. No
ring of blades is possible because `T` is a tree. Qed.

From now on, `b(w)` means this normalized blade vertex in `T`. In the cases
`S = D` and `S = D.up`, it is just the old blade position `D`; in the residual
case `S = D.up.up`, it is the artificial blade vertex introduced above.
Liveness is tested in the corresponding component of `H - b(w)`. When passing
to `T`, a representative stance inside a biconnected block is carried by that
block node. We freely identify an `H`-fragment with its corresponding component
subtree of `T - b(w)`.

## 3. Conservative `H`-abandoned live fragments

Assume for contradiction that every available work is a 3-splitter.

For each work `w`, let `K_H(w)` be the component of `H - b(w)` containing
`h(w)`, if `h(w) != b(w)`. If `h(w) = b(w)`, there is no such component. Via
the block-cut-tree correspondence, also write `K_H(w)` for the matching
component subtree of `T - b(w)`.

Let `Ab(w)` be the set of components of `H - b(w)` that are live relative to
`w`, excluding `K_H(w)` when it exists, identified with their matching component
subtrees of `T - b(w)`. These are the conservative `H`-abandoned fragments. The
real abandoned live fragments of `w` are a subset of `Ab(w)`, because the
post-commit stub can only merge `H` components into the player's kept component.
For a side stance, Lemma 4 says the excluded representative-stance component is
part of that kept component; for a jump stance, `h(w) = b(w)` and there is no
old representative-stance component to exclude.

Since `w` is a real 3-splitter:

```text
|Ab(w)| >= 2.
```

The rest of the proof works with these conservative `H`-abandoned fragments.
This is enough: if a work has at most one such fragment, then it certainly has
at most one real abandoned live fragment.

Let:

```text
F = union over w of Ab(w)
M = the inclusion-minimal elements of F
```

Every fragment in `F` contains some member of `M`, by finite descent. Also
`|M| >= 2`, since any one real 3-splitter produces two disjoint real abandoned
live fragments, hence two disjoint conservative `H`-abandoned fragments, each
containing a minimal one.

## 4. Minimal `H`-abandoned fragments are terminal and disjoint

### Lemma 7

Distinct fragments in `M` are disjoint terminal subtrees of the blade tree `T`.

### Proof

Each `H`-abandoned fragment is a component on one side of some blade in `T`.

Take two minimal fragments `A` and `B`, generated at blades `a` and `b`. If they
intersect and one contains the other, minimality forces equality. So suppose they
intersect and neither contains the other.

For two sides of cuts in a tree, this crossing shape implies:

```text
b in A
a in B
```

Now look at the work that generated `B`, whose blade is `b`. Since `B` is one of
its `H`-abandoned fragments and `|Ab(w)| >= 2`, there is another `H`-abandoned
live fragment `C != B` of the same work.

The fragment `B` is the component of `T - b` containing `a`. Every other
component of `T - b` lies strictly inside `A`, because `b in A` and `A` is a
component of `T - a`. Therefore:

```text
C proper-subset A.
```

This contradicts minimality of `A`.

So distinct minimal fragments cannot cross, and they cannot be nested. They are
disjoint. Each is attached to the rest of `T` through one blade mouth, so after
contracting it to a single node it is a terminal leaf of the tree spanning the
minimal fragments. Qed.

## 5. Existential short-work lemma

Call a work short in a region `A` if its representative stance `h(w)` lies in
`A` and its normalized blade `b(w)` is also in `A`.

### Lemma 8

At least one minimal `H`-abandoned live fragment contains a short work.

### Proof

Assume not: no fragment in `M` contains a short work.

For each `A in M`, choose a work `w_A` whose representative stance `h(w_A)`
lies in `A` and witnesses that `A` is live. Since `A` contains no short work:

```text
b(w_A) notin A.
```

Thus `h(w_A)` is a side stance. If it were a jump stance, then `h(w_A) = S`,
the old blade would be `S`, and the normalized blade `b(w_A)` would also lie in
`A`.

First, `b(w_A)` is not inside any minimal fragment.

Suppose `b(w_A) in B` for some `B in M`. Since minimal fragments are disjoint
and `b(w_A) notin A`, we have `B != A`.

The fragment `B` is terminal. Removing the blade `b(w_A)` inside `B`, the
component containing `A` is the mouth/outside component. Every other component
of `T - b(w_A)` is a proper subtree of `B`.

By stub-healing (Lemma 4), the component containing `A` is the kept/player side
for `w_A`. Since `|Ab(w_A)| >= 2`, there are at least two conservative
`H`-abandoned live fragments away from that kept side. Hence at least one
`H`-abandoned live fragment is a proper subset of `B`, contradicting minimality
of `B`.

So every chosen blade `b(w_A)` lies outside all minimal fragments.

Now contract each `A in M` to a terminal leaf, and let `K` be the minimal subtree
of `T` spanning these leaves. Let `n = |M|`.

Fix `A in M`. The work `w_A` has representative stance in `A` and normalized
blade outside `A`. By stub-healing, `A` is on the kept/player side of `w_A`.
Since `|Ab(w_A)| >= 2`, it has at least two conservative `H`-abandoned live
fragments in components of `T - b(w_A)` not containing `A`.

Each of those conservative `H`-abandoned live fragments contains some minimal
fragment. Therefore `T - b(w_A)` has at least three components containing leaves
of `K`:

If the two abandoned fragments did not contain two distinct minimal fragments,
then one component of `T - b(w_A)` would contain the same minimal fragment as
the other, impossible because they are different components.

```text
1. the component containing A
2. a component containing some B1 in M
3. a different component containing some B2 in M
```

Thus `b(w_A)` is a branch vertex of `K`.

The map:

```text
A -> b(w_A)
```

is injective. If two distinct minimal fragments `A` and `B` chose the same work,
then that work's one representative stance would lie in both `A` and `B`,
contradicting Lemma 5. Therefore the chosen works are distinct. Lemma 3 gives
distinct old blades, and Lemma 6 gives distinct normalized blade vertices.

So `K` has at least `n` distinct branch vertices.

But a finite tree with `n` leaves has at most `n - 2` branch vertices of degree
at least 3. To see this, suppress degree-2 vertices. If the resulting tree has
`L` leaves and branch vertices `B`, then:

```text
L = 2 + sum over branch vertices v of (deg(v) - 2)
```

so `B <= L - 2`. Here `L = n`, contradiction.

Therefore some minimal `H`-abandoned live fragment contains a short work. Qed.

## 6. Final contradiction

Pick a minimal `H`-abandoned live fragment `A in M` containing a short work `w`.
Let `c` be the blade whose work produced `A` as an `H`-abandoned fragment; `c`
is the mouth of `A`.

The short work has:

```text
h(w) in A
b(w) in A
```

In the tree `T - b(w)`, at most one component contains the mouth `c`, hence at
most one component can contain anything outside `A`. Every other component of
`T - b(w)` is a proper subtree of `A`.

Since `|Ab(w)| >= 2`, the work `w` has at least two conservative `H`-abandoned
live fragments. At most one of those fragments can be the component containing
the mouth `c`. Therefore at least one `H`-abandoned live fragment `A'` of `w`
satisfies:

```text
A' proper-subset A.
```

But `A' in F`, contradicting that `A` was inclusion-minimal in `F`.

The contradiction shows that not every available work can be a 3-splitter.

## 7. Theorem

Under the primitive model in Section 1:

```text
For every finite current state with at least one available placement,
there exists an available placement whose commit leaves at most two
relevant components.
```

Equivalently, in the simplified 4-neighbor model, the planner is never forced to
commit a 3-way split.
