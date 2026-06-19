# No reachable state forces a 3-way split — the vertex-cut (`S == D`) case

## What this proves, and the idealization it assumes

**Claim.** In any single navmesh state, it is impossible for *every* available placement to be a 3-splitter. Equivalently: there is always at least one available placement whose commit leaves **at most two** relevant pieces (the player's stub plus at most one abandoned live region). So the greedy planner is never *forced* to commit a 3-way split.

**The idealization.** We assume every placement is a *jump place*: the player stands in the block's own cell, jumps, places the block at its feet, and lands on top. In the language we developed, this is exactly the case `D == S` — the affected (severed) playerposition equals the blockpos. Concretely it means a placement acts on the navmesh as a **pure vertex operation**: committing the placement at vertex `v` *removes the vertex `v`* (its standing cell becomes solid) and adds the stub `v.up()`.

This is strictly weaker than the real game (where sneak places give `D ≠ S`, the "long scissor"); the general case needs an extra lemma about where a sneak place's blade can land, and is **not** covered here. Everything below is the clean, complete argument for the vertex-cut world.

The whole proof is graph theory. It does **not** use the degree-≤4 bound, the stub's connectivity, or any physics beyond "a jump place removes one vertex." (In particular it does not need the no-merge fact `L3`: even if the stub re-bridges some regions, the argument goes through — see the remark after Step 1.)

---

## Model

The navmesh is a finite, connected, undirected graph `G = (V, E)`, possibly cyclic. We work inside the player's connected component and call it `G`. Vertices are playerpositions; edges are bidirectional moves. (`G` is the *current* state; nothing below ever commits a placement — we only reason about what each placement *would* do to this one frozen graph.)

A finite nonempty set `W ⊆ V` of **available placements** is given. Under `S == D` each placement sits at a vertex `v ∈ V` (the cell where the block goes = the stance = the affected vertex), so `W ⊆ V`. Committing `v` turns `G` into `(G − v) ∪ {v.up()}` with the stub `v.up()` wired to its walkable neighbours.

---

## Definitions

- A vertex set is **live** if it contains a vertex of `W` (i.e. it still holds pending work).
- For `v ∈ W`, let `surfaceCount(v)` be the number of components of the post-commit graph `(G − v) ∪ {v.up()}` that are *relevant* — live, or containing the player (who ends on the stub `v.up()`).
- `v` is a **3-splitter** iff `surfaceCount(v) ≥ 3`. The component holding the player's stub is the **kept** side; every other relevant component is an **abandoned live fragment**. So `v` is a 3-splitter iff committing it leaves **≥ 2 abandoned live fragments**.

We assume, for contradiction, that **every** `v ∈ W` is a 3-splitter, and derive a contradiction in the current state `G` alone.

---

## Step 1 — A 3-splitter is a cut vertex with ≥ 2 live components

> **Lemma 1.** If `v` is a 3-splitter then `v` is a cut vertex of `G` and `G − v` has at least two **live** components.

*Proof.* The components of the post-commit graph `H = (G − v) ∪ {v.up()}` that consist of *old* vertices are exactly the components of `G − v`; the only new vertex is the stub `v.up()`, which attaches to one of them (or is isolated). The player lies in the stub's component. By assumption `surfaceCount(v) ≥ 3`, so besides the player's component there are `≥ 2` relevant components; these contain old vertices only, are live, and do not meet the stub's component. Hence `G − v` has `≥ 2` live components, so `v` is a cut vertex. ∎

**Remark (why the stub's behaviour is irrelevant here).** Even if the stub `v.up()` re-bridges several components of `G − v` into one, that can only *shrink* `surfaceCount` by merging things into the player's side. So a 3-splitter still guarantees `≥ 2` live components of `G − v` — namely the `≥ 2` abandoned ones the stub did not absorb. The proof therefore needs nothing about whether placement merges; it needs only Lemma 1.

So, under the assumption, **every `v ∈ W` is a cut vertex with `≥ 2` live components in `G − v`.**

---

## Step 2 — Separations of cut vertices nest

> **Lemma 2 (Nesting).** Let `v` be a cut vertex and `A` a component of `G − v`. Let `u ∈ A` be another cut vertex (`u ≠ v`). Then `v` lies in a single component `A*` of `G − u`, and **every other component of `G − u` is a subset of `A`.**

*Proof.* Since `v ∉ A` (it is removed to form `A`), `v` lies in exactly one component `A*` of `G − u`. Let `B ≠ A*` be any other component of `G − u`, and take `x ∈ B`. Because `x ∈ B` is connected to `u` within `B ∪ {u}` (a component is adjacent to the deleted vertex) and `v ∉ B`, there is a path from `x` to `u` **not passing through `v`**. As `u ∈ A` and `A` is a component of `G − v`, any vertex joined to `u` without using `v` lies in `A`. Hence `x ∈ A`. As `x ∈ B` was arbitrary, `B ⊆ A`. ∎

This is the precise form of "once you step into `A`, everything behind you stays behind a single cut" — the nesting/laminar structure of the block-cut tree, stated exactly as the walk needs it.

---

## Step 3 — The walk: a contradiction by finiteness

We build an infinite sequence of **distinct** placements, contradicting `|W| < ∞`.

Construct `v_0, v_1, v_2, … ∈ W` maintaining the

> **Invariant `I_k`:** all of `v_0, …, v_{k-1}` lie in a single component of `G − v_k`.

**Base.** `v_0 :=` any element of `W`. `I_0` is vacuous.

**Step.** Suppose `v_0, …, v_k` are chosen, distinct, with `I_k` holding; let `A_k` be the component of `G − v_k` containing `v_0, …, v_{k-1}` (`I_k`).

By Lemma 1, `G − v_k` has `≥ 2` live components. At most one of them is `A_k`, so some live component `F_k ≠ A_k` of `G − v_k` exists. Every previously chosen vertex `v_0, …, v_{k-1}` lies in `A_k`, and `v_k ∉ F_k` (it is the removed vertex); hence

> `F_k` contains **none** of `v_0, …, v_k`.   (†)

`F_k` is live, so it contains some `w ∈ W`. Set `v_{k+1} := w ∈ F_k`. By (†), `v_{k+1}` is distinct from every earlier `v_i`.

**Re-establish the invariant `I_{k+1}`.** Apply Lemma 2 with `v := v_k`, `A := F_k` (a component of `G − v_k`), `u := v_{k+1} ∈ F_k`. It gives: `v_k` lies in one component `A*` of `G − v_{k+1}`, and **every other component of `G − v_{k+1}` is `⊆ F_k`.** Now `v_0, …, v_k` all lie *outside* `F_k`: the earlier ones are in `A_k` (disjoint from `F_k`), and `v_k ∉ F_k`. A vertex outside `F_k` cannot be in any component `⊆ F_k`, so each of `v_0, …, v_k` lies in the one remaining component `A*`. That is exactly `I_{k+1}`.

The construction never halts: at every step `F_k` is live, hence supplies a fresh `v_{k+1}`. So `{v_0, v_1, v_2, …}` is an infinite set of distinct elements of the finite set `W` — a contradiction. ∎

Therefore the assumption fails: **some `v ∈ W` is not a 3-splitter**, i.e. `surfaceCount(v) ≤ 2`. The planner always has an available placement that strands at most one live region.

---

## The same fact, read off the block-cut tree (intuition)

Lemmas 1–2 say the cuts live in the **block-cut tree** of `G`. Take the minimal subtree spanning every block that contains work. It is a finite tree, so it has a **leaf** block `ℓ`, joined to the rest of the work by a single cut vertex. The work deepest inside `ℓ` has live material on only *one* side of it — toward that single cut vertex; the other side is work-free. Removing it therefore strands at most one live region: a 2-splitter, not a 3-splitter. The walk in Step 3 is just the constructive march out to such a leaf; "the blade is always at the end of the web."

---

## What this covers and what it does not

**Covered (fully, rigorously):** the vertex-cut idealization `S == D` — all placements are jump places acting as single-vertex removals. The result is pure graph theory (no degree bound, no stub assumption): in any finite connected graph with a nonempty work set, not every work vertex can be a cut vertex whose removal leaves `≥ 2` work-bearing components.

**The general case (`D ≠ S`) is now CLOSED** — see `proof_attempts.md` §12. A sneak place's blade `D` can be navmesh-far from its stance (the "long scissor"), which defeats the *walk* (a live fragment is guaranteed a stance, not a blade). The resolution does **not** need the once-conjectured

> **(★)** a 3-splitter's blade `D(w)` and its stance share a component (a long scissor cannot reach far),

which is *false* and was the wrong target. Instead: **(I)** placing a block severs only the blade `D`'s edges (L1); for `S∈{D,D.up}` the blade is removed (a single-vertex cut), and for `S=D.up.up` the blade survives but has `≤2` surviving ports and is work-free, so it suppresses to the same normal form (`proof_attempts.md` §12.X); **(II)** every 3-splitter has a unique stance (a detachment direction must be air, a side-stance support must be solid; a jump place has `D=S=`stance, hence is *short*). The abandoned fragments are **not** laminar in general (sides of different cut vertices can cross), but the inclusion-minimal ones are pairwise disjoint — a real argument (`proof_attempts.md` §12 Lemma A), not a freebie. Treating them as disjoint tree-leaves, the works (if none is short) give one distinct branch vertex each — impossible in a tree with that many leaves. That forces a short work in some minimal fragment, and the nesting lemma (Step 2 above) finishes exactly as here. The long scissor was never a connectivity obstruction; it only moved the *stance*, which the count ignores.

**Operational upshot.** The "graceful fallback" that would commit a forced 3-way split (§9.7) is a provably never-firing backstop, in the real game (modulo the standing physics lemmas L1/L3/stance-uniqueness/S-unique-for-D).
