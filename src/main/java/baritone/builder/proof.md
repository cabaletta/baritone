# No reachable state forces a 3-way split

This proves the following claim for the simplified 4-neighbor model: in any
finite current navmesh state, if at least one placement is available, then not
every available placement is a 3-splitter. Equivalently, some available
placement leaves at most two relevant post-commit pieces.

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

A work may be available from one or more stances. The only stance geometry used
below is:

- A jump stance, when present, is the player position `S` itself.
- A side stance in direction `dir`, when present, stands on the adjacent solid
  support `S.dir`, i.e. at player position `S.dir.up`.

A component is live relative to a hypothetical committed work `w` if it contains
a stance for some currently available work `v != w`. The committed work's own
stances do not make an abandoned fragment live; that would be the circular case
rejected in `splitters.md`.

Works are counted by block position `S`, not by the number of stances that can
place the same block.

### Builder unlock invariant

For any grid position `D`, at most one of:

```text
D, D.up, D.up.up
```

is currently eligible as a work. This is the slice/proximity ordering invariant:
the builder does not unlock two vertically-near block placements in the same
column at once.

Equivalently, if `(x, y, z)` is currently eligible to be placed, then neither
`(x, y - 1, z)` nor `(x, y - 2, z)` is currently eligible to be placed.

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
the kept/player side for `w`; all abandoned live fragments of `w` lie outside
it.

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

### Lemma 5: a 3-splitter has at most one long side stance

For a 3-splitter with a long side stance, there is at most one side stance. In
particular, in the all-long argument below, the same work cannot witness
liveness in two different minimal fragments.

### Proof

A side stance in direction `dir` requires the adjacent block `S.dir` to be
solid, since the player stands at `S.dir.up`.

That same solid block prevents the blade from severing an old navmesh edge in
that cardinal direction:

- If `D = S`, then the would-be neighbor `D.dir = S.dir` is solid, not a player
  position.
- If `D = S.down`, then `S.dir` is the headroom cell of the would-be neighbor in
  direction `dir`, so that neighbor/edge cannot exist.
- If `D = S.down.down`, then `S.dir` blocks the upper clearance/headroom needed
  for the ascend edge in direction `dir`.

Thus each side stance consumes one cardinal direction that cannot be one of the
old sides severed at `D`.

A 3-splitter with a long side stance needs at least three old sides at the
blade: the kept old side containing the stance, plus two abandoned live sides.
Since the navmesh degree is at most four, two side stances would consume two
directions and leave at most two old sides total, not three.

Therefore such a 3-splitter has at most one side stance. A jump stance, if
present, is at the blade-side block itself and is short in any fragment
containing the blade, so under the later no-short-work contradiction the chosen
works are side placements with unique stances. Qed.

### Lemma 6: blade tree / no-rings

There is a finite tree `T` representing all current splitter bottlenecks, with
every abandoned old live fragment represented by a connected subtree cut off at
a single blade vertex of `T`.

### Proof

Start with the current navmesh graph `G`. Fix a splitter work `w`, with block
`S` and old blade player position `D`. Let:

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
new blade vertex `b(w)` connected to every port `C_i`.

If committing `w` leaves `D` valid (`S = D.up.up`), split `D` into two vertices:

```text
b(w) -- r(w)
```

where `b(w)` is the blade vertex and `r(w)` is the residual old player position
`D`. Connect every cut port to `b(w)`, and every surviving port to `r(w)`.

This is the promised suppression of the residual `D`. In the `S = D.up.up`
case, the old post-commit components are the residual component, if any, plus
the cut ports. A 3-splitter has a kept old component containing its stance and
at least two abandoned live old fragments, so at least two ports must be cut.
Since the navmesh degree is at most four, at most two ports survive. After
deleting `b(w)`, the residual side therefore has degree at most two: if two
ports survive, `r(w)` is just the permanent short-circuit between them; if one
port survives, `r(w)` is absorbed into that side; if no port survives, `r(w)` is
an isolated old-position atom. Any liveness witnessed exactly at `D` is carried
by this residual component.

For this work, the components of the old post-commit graph are exactly the
components obtained by deleting `b(w)` from this local gadget graph. The cut
ports become the detached old sides. The residual component, if present,
contains exactly the old `D` material and the surviving ports, connected exactly
as they remain connected after the placement.

Perform the same replacement for every splitter work. This is well-defined
because distinct works have distinct old blade positions by Lemma 3. These local
surgeries do not create bypasses around any other blade: a replacement only
rewires the old connections that already passed through the same old vertex
`D`, and it never connects two components of `G - c` for any other blade `c`.

Every connector edge incident to a blade gadget is therefore a bridge in the
surgically expanded graph. Contract every maximal subgraph not using such a
connector bridge. The bridge graph of a connected graph is a tree, so the result
is a finite tree `T`. The image of `b(w)` in `T` is the normalized blade of
`w`.

By the component correspondence above, every abandoned old live fragment of
`w` is a component of `T - b(w)`. Thus every abandoned fragment is a one-mouth
subtree cut off at a blade vertex. No ring of blades is possible, since a bridge
cannot lie on a cycle. Qed.

From now on, `b(w)` means this normalized blade vertex in `T`. In the cases
`S = D` and `S = D.up`, it is just the old blade position `D`; in the residual
case `S = D.up.up`, it is the artificial blade vertex introduced above.

## 3. Abandoned live fragments

Assume for contradiction that every available work is a 3-splitter.

For each work `w`, let `Ab(w)` be the set of abandoned fragments produced by
committing `w` that are live relative to `w`. Since `w` is a 3-splitter:

```text
|Ab(w)| >= 2.
```

Let:

```text
F = union over w of Ab(w)
M = the inclusion-minimal elements of F
```

Every fragment in `F` contains some member of `M`, by finite descent. Also
`|M| >= 2`, since any one 3-splitter produces two disjoint abandoned live
fragments, each containing a minimal one.

## 4. Minimal abandoned fragments are terminal and disjoint

### Lemma 7

Distinct fragments in `M` are disjoint terminal subtrees of the blade tree `T`.

### Proof

Each abandoned fragment is a component on one side of some blade in `T`.

Take two minimal fragments `A` and `B`, generated at blades `a` and `b`. If they
intersect and one contains the other, minimality forces equality. So suppose they
intersect and neither contains the other.

For two sides of cuts in a tree, this crossing shape implies:

```text
b in A
a in B
```

Now look at the work that generated `B`, whose blade is `b`. Since `B` is one of
its abandoned fragments, and the work is a 3-splitter, there is another
abandoned live fragment `C != B` of the same work.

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

Call a work short in a region `A` if it has a stance in `A` and its normalized
blade `b(w)` is also in `A`.

### Lemma 8

At least one minimal abandoned live fragment contains a short work.

### Proof

Assume not: no fragment in `M` contains a short work.

For each `A in M`, choose a work `w_A` and a stance `h_A in A` witnessing that
`A` is live. Since `A` contains no short work:

```text
b(w_A) notin A.
```

Thus `h_A` is a side stance. If it were a jump stance, then `h_A = S`, the old
blade would be `S`, and the normalized blade `b(w_A)` would also lie in `A`.

First, `b(w_A)` is not inside any minimal fragment.

Suppose `b(w_A) in B` for some `B in M`. Since minimal fragments are disjoint
and `b(w_A) notin A`, we have `B != A`.

The fragment `B` is terminal. Removing the blade `b(w_A)` inside `B`, the
component containing `A` is the mouth/outside component. Every other component
of `T - b(w_A)` is a proper subtree of `B`.

By stub-healing (Lemma 4), the component containing `A` is the kept/player side
for `w_A`. Since `w_A` is a 3-splitter, it abandons at least two live fragments,
both away from that kept side. Hence at least one abandoned live fragment is a
proper subset of `B`, contradicting minimality of `B`.

So every chosen blade `b(w_A)` lies outside all minimal fragments.

Now contract each `A in M` to a terminal leaf, and let `K` be the minimal subtree
of `T` spanning these leaves. Let `n = |M|`.

Fix `A in M`. The work `w_A` has stance in `A` and normalized blade outside
`A`. By stub-healing, `A` is on the kept/player side of `w_A`. Since `w_A` is a
3-splitter, it has at least two abandoned live fragments in components of
`T - b(w_A)` not containing `A`.

Each of those abandoned live fragments contains some minimal fragment. Therefore
`T - b(w_A)` has at least three components containing leaves of `K`:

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
then that work would have long stances in both `A` and `B`: neither fragment
contains its normalized blade, because all chosen blades lie outside all
minimal fragments.

This contradicts Lemma 5. Therefore the chosen works are distinct; by Lemma 3,
their old blades, and hence their normalized blade vertices, are distinct.

So `K` has at least `n` distinct branch vertices.

But a finite tree with `n` leaves has at most `n - 2` branch vertices of degree
at least 3. To see this, suppress degree-2 vertices. If the resulting tree has
`L` leaves and branch vertices `B`, then:

```text
L = 2 + sum over branch vertices v of (deg(v) - 2)
```

so `B <= L - 2`. Here `L = n`, contradiction.

Therefore some minimal abandoned live fragment contains a short work. Qed.

## 6. Final contradiction

Pick a minimal abandoned live fragment `A in M` containing a short work `w`.
Let `c` be the blade whose work abandoned `A`; `c` is the mouth of `A`.

The short work has:

```text
stance(w) in A
b(w) in A
```

In the tree `T - b(w)`, at most one component contains the mouth `c`, hence at
most one component can contain anything outside `A`. Every other component of
`T - b(w)` is a proper subtree of `A`.

The work `w` is a 3-splitter by the contradiction assumption, so it abandons at
least two live fragments. At most one of those abandoned fragments can be the
component containing the mouth `c`. Therefore at least one abandoned live
fragment `A'` of `w` satisfies:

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
