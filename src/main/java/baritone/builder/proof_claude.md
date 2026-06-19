# "No reachable state forces a 3-way split" — the proof

> **HOLDS under the one-stance-per-work spec (modulo the physics primitives).** §12 was rewritten (2026-06-18) to be self-contained after independent review surfaced two issues, both now resolved in-text: **(A) liveness** — fixed by the spec decision below; **(B) the post-commit stub** — §12 now works entirely in the blade tree `T` and treats the stub as an explicit **safe over-count** (§12.2: the stub only merges `T`-pieces into the player's kept side, so `real-surfaceCount ≤ T-surfaceCount`, hence `real-3-splitter ⟹ T-3-splitter`). The old `(II)` "unique stance" and `Lemma C` "blade work-free" are gone (unneeded/unjustified). The proof rests only on L1, stub-healing, S-unique-for-`D` (§13-checkable physics) and the spec. *Caveat: this rewritten §12 has not itself been re-reviewed adversarially yet.* (Aside: the old "L3 — never merges" was misstated; the stub can re-merge, but only into the kept side — exactly the §12.2 over-count.)

> **Spec decision (Leijurv):** at any state each work has exactly **one current stance**, and a fragment is live iff it holds that stance of a pending work. The stance need **not** be permanent — it may be reassigned in later states; the only property the proof uses is that **no single work enlivens two disjoint fragments**, which one current stance gives immediately (the proof is a static, per-state analysis, so cross-state reassignment is free). **Not yet in PLAN.md:** PLAN.md will be edited to adopt this — the proof drives the design (no planner implemented yet, only the plan).

> **Map:** model (§1), lemmas (§2, esp. L1 / Lemma 2 nesting), `S==D` warm-up (§3), finishing reduction (§9), abstract count (§11), and the proof (**§12.1–12.5**). The exploratory route (§§4–8, §10 — the "geometric / radius-3 / min-Y" framing) was a red herring, retired to one-line placeholders. Companion: `three_splitter_vertex_cut_proof.md`.

---

## 0. The claim

**Theorem (§12).** In any single navmesh state, not every available placement is a 3-splitter — there is always one whose commit leaves ≤2 relevant pieces. So the greedy planner is never *forced* to commit a 3-way split.

**Operational status.** §9.7 already keeps a graceful fallback (a forced 3-way is committed, never refused), so the planner was correct regardless; the theorem upgrades §9.7's conjecture and lets §8.5/§11.48 cite it. Changes no code.

---

## 1. Model

- Navmesh `G`: finite, connected, undirected, **possibly cyclic**. Vertices = playerpositions (`p`, `p.up()` air; `p.down()` solid). Edges = bidirectional moves (flat / one-step ascend). **Degree ≤ 4** (one per cardinal direction).
- A **placement** puts a block at blockpos `S` from a **stance** `st`, affects the playerposition `D` (the **blade**), and adds the **stub** `S.up()`.
- **3-splitter** ⟺ committing it leaves **≥2 abandoned live fragments** — post-commit components, other than the player's, that still hold a stance (counting the player's own piece, that is surfaceCount ≥ 3).
- Everything is reasoned about the *current, unplaced* state; we never actually commit.
- `D≠S` (the "long scissor": blade XYZ-near the stance but navmesh-far) was long suspected to be the crux. It is a **red herring** — §12 shows the cut is a single-vertex cut at `D` regardless, and the count never looks at the stance↔blade distance.

---

## 2. Lemmas the proof rests on

Physics facts (`L*`, stance mechanics) are believed solid, flagged for §13 machine-checking; the graph lemmas are proved.

- **L1 — Unique `D`.** The affected playerposition is unique, in `{S, S.down, S.down.down}` (a cell and its vertical neighbour can't both be playerpositions — the shared cell would be both air and solid). **Consequence used everywhere: placing a block severs only the navmesh edges incident to `D`.**
- **L3 — Placing only splits, never merges** (degree budget: a stub would need 2 cardinal slots to bridge two severed sides while `D` already spent ≥3, and the stub connects only flat/down — never upward). So fragment count is monotone and abandoned fragments stay disconnected.
- **Stub-healing.** The stub reattaches on the stance's side, so a work's kept piece contains its own stance.
- **Lemma 1 — a 3-splitter's blade `D` is a cut vertex of `G`, and `G−D` has ≥2 live components.** Holds for `D≠S` too: by L1 only `D`'s edges move, so an abandoned fragment connects out only through `D` and is therefore a union of components of `G−D`.
- **Lemma 2 — Nesting.** For cut vertices `v, u` with `u` in component `A` of `G−v`, every component of `G−u` except the one holding `v` is `⊆ A`. (The block-cut tree of `G` — blocks and cut vertices — is acyclic; but note the **sides** `comp(G−v)` for *different* cut vertices are **not** laminar in general — they can cross — so disjointness of minimal fragments is a real argument, not a freebie. See §12 Lemma A.)
- **`S` unique for `D` (works ↔ blades bijection).** The slice-proximity gate forbids two eligible placements within 2 vertically, so at most one of `{D, D.up, D.up.up}` is eligible; with L1, **distinct works ⟺ distinct blades**.
- **Degree dichotomy.** A *player-alive* 3-splitter (stance-side live) has its blade at a **degree-≥3** branch; a *player-dead* one at a degree-2 bisector.

---

## 3. Warm-up: the vertex-cut (`S==D`) case

Full proof in `three_splitter_vertex_cut_proof.md`. With every placement a pure vertex removal, the work-spanning block-cut tree has a **leaf block** whose deepest work strands live material on only one side → a 2-splitter. The engine is the **Nesting Lemma** (Lemma 2) plus finiteness. §12 reuses the nesting lemma and generalizes the leaf to the `D≠S` case via a global count.

---

## 4. Attempts under `D≠S` (removed — superseded by §12)

*Size-descent (stalls on self-stranding); blacklist-walk (correct but "needs laminarity"); stub-healing/degree partials; staple-and-bisect; the spider (stalls where a leaf's work cuts its siblings); no-rings "blade surgery."* All retired. The key move §12 makes: the cut is always a clean single-vertex cut at `D` (so no edge-cut subtlety), and a global branch-count finishes exactly where the walk stalled. (The full abandoned-fragment family is **not** laminar — only the *minimal* fragments are disjoint, and that takes §12's Lemma A, not a freebie.)

## 5. (Removed.) "The missing brick is irreducibly geometric / radius-3 bottleneck packing"

Wrong target — the long scissor never mattered; the cut is a vertex-cut at `D` regardless (§12).

## 6. (Removed.) "Drop to the floor / lowest-Y"

Red herring — relative Y of distinct splitters is not invariant data (staircases re-embed any state to any Y-ordering).

## 7. (Removed.) Running status table

Subsumed by §0 and §12.

## 8. (Removed.) Radius-3 / overhang synthesis

The one durable fact here — *a placement is `D≠S` iff there is air under the block; solid-supported placements are short* — survives inside §12-(II). The radius-3 packing framing is retired.

---

## 9. The finishing reduction (E-SWL ⟹ done)

A work `w` is **short in a region `A`** iff both its stance and its blade `D(w)` lie in `A`.

> **Reduction.** If *some* inclusion-minimal abandoned live fragment `A` contains a short work, the theorem follows.

*Proof.* `A` is a component of `G − c`, where `c` is the blade that abandoned it (a cut vertex, Lemma 1) — `A`'s single **mouth**. The short work `w` has `D(w) ∈ A`, `D(w) ≠ c`, and `D(w)` is a cut vertex (Lemma 1). By nesting (Lemma 2) with cut `c`, component `A`, cut `D(w) ∈ A`: every component of `G − D(w)` except the one holding `c` is `⊆ A`. `w` abandons ≥2 live fragments and ≤1 holds `c`, so ≥1 of them is `⊆ A`, hence `⊊ A` (it omits `D(w) ∈ A`) — a smaller abandoned live fragment, contradicting minimality of `A`. ∎

Uses only ⊆-minimality + Lemma 2 — **no laminarity**. §12 supplies the short work.

## 10. (Removed.) "Re-embedding invariance — relative Y is a red herring"

Correct but moot: §12 uses no Y. (Recorded the fact that the problem depends only on the abstract graph + per-placement gadgets + liveness, never on the global Y-embedding.)

---

## 11. The abstract count (symmetric case)

Forget XYZ: `G` any connected graph; each work `X` has a stance `S_X` and a blade `D_X`; placing deletes `D_X`; **distinct works ⟹ distinct blades** (§2). Single-vertex separation lives in the block-cut tree `T`: "`D_X` separates `S_i` from `S_j`" ⟺ "`D_X` is on the `T`-path between them."

> **Theorem (symmetric case).** No `n` works can each *completely separate* all the others (removing `D_X` puts every other stance in its own component).

*Proof (`n=4`).* "`A` completely separates `B,C,D`" ⟺ `D_A = median(S_B,S_C,S_D)`, a degree-≥3 branch vertex of `T`; likewise `D_B,D_C,D_D` are the other leave-one-out medians. **Four points in a tree have ≤2 distinct triple-medians** (their Steiner tree has ≤4 leaves, hence ≤ 2 branch vertices, and every triple-median is a branch vertex). So the four blades lie in a 2-element set — not four distinct vertices. Contradiction. ∎

**Distinct blades is the whole hypothesis** (drop it and a single degree-4 hub trivially separates everything). This is the abstract skeleton of "block-cut trees have leaves" (§3); §12 closes the general case by globalizing exactly this count — over the *minimal live* fragments rather than all stances.

---

## 12. The proof

Under the **one-stance-per-work spec** (banner) and the standing physics lemmas (L1, stub-healing, S-unique-for-`D`; §13-checkable), the theorem holds. Plan: build a finite tree `T` in which every cut is a clean single-vertex cut (§12.1); show the real navmesh only *merges* `T`'s pieces, so it suffices to argue in `T` (§12.2); then a disjointness lemma (§12.3) and a branch-vertex count (§12.4) give the contradiction (§12.5).

### 12.1 The blade tree `T`

Each work `w` has a unique blade `D(w)` (L1), and committing `w` changes only edges incident to `D(w)` (L1's consequence). Build an auxiliary graph `H` from `G` by replacing each blade vertex `D(w)` with a connected **gadget**:
- *blade removed* (`S ∈ {D, D.up}`): replace `D(w)` by one vertex `b(w)` joined to each component of `G − D(w)` adjacent to `D(w)` (its **ports**);
- *blade survives* (`S = D.up.up`, i.e. `D = S.down.down`, where only `D`'s ascend edges die): split `D(w)` into `b(w) — r(w)`, routing the **cut ports** (ascend-targets) to `b(w)` and the **surviving ports** (flat/descend) to `r(w)`. By Lemma B there are ≤2 surviving ports, so `r(w)` is a non-branching pass-through.

> **Lemma B (≤2 surviving ports).** If `S = D.up.up` is a 3-splitter, ≤2 of `D`'s edges survive. *Proof.* Committing deletes exactly `D`'s `a` ascend edges; deleting `a` edges leaves ≤ `a+1` components, and the stub only merges (never splits) them, so the real post-commit components number ≤ `a+1`. The placement is player-alive (its stub connects to its side-stance), so ≥2 abandoned live fragments plus the player's side give ≥3 components: `a+1 ≥ 3`, `a ≥ 2`, `|R| = deg(D) − a ≤ 2`. ∎

Each gadget is internally connected, so `H` preserves `G`'s connectivity; gadgets are vertex-disjoint (distinct works → distinct blades, Lemma 3). Removing `b(w)` from `H` realizes committing `w`'s **edge-deletions**: its components are exactly `w`'s post-commit components among old vertices (before the stub). *No-bypass:* committing `w` touches only `D(w)`'s edges (L1's consequence), so every other blade `D(v)` keeps all its edges and lies, with its neighbours, inside a single component of `w`'s post-commit graph — its gadget expands material only there, never joining two. Since `w` is (assumed) a 3-splitter, `b(w)` is an **articulation vertex** of `H`, and distinct works give distinct `b(w)`.

Let **`T` = the block-cut tree of `H`** — a finite tree whose articulation-vertex nodes include every (distinct) `b(w)`. By the standard correspondence (components of `H − x` ↔ subtrees of `T − x`), **every abandoned fragment of `w` is a one-mouth subtree of `T` cut off at the single blade `b(w)`**; no ring of blades exists.

### 12.2 The stub over-count (it suffices to argue in `T`)

`T` models only the edge-deletions. The real post-commit navmesh also adds the **stub** `S.up`, a new vertex whose edges (flat/down, L2) attach old vertices *only to the player's kept component* (the player ends at the stub). So the stub can only **merge** `T`-components into the kept side — it never separates anything or creates a new abandoned fragment. With `surfaceCount` = number of relevant components (the player's, plus those holding the one permanent stance of a pending work):

> **Over-count.** `real-surfaceCount(w) ≤ T-surfaceCount(w)` for every work `w`; in particular a **real 3-splitter is a `T`-3-splitter**.

So if every work were a real 3-splitter, every work would be a `T`-3-splitter. It therefore suffices to derive a contradiction from "**every work is a `T`-3-splitter**," which we now do entirely in `T`.

### 12.3 Minimal abandoned fragments are disjoint

Assume every work is a `T`-3-splitter. Let `F` be the abandoned live fragments — components of `T − b(w)`, other than `w`'s own (kept) stance-component, that hold a pending work's stance, over all `w` — and `M` its inclusion-minimal members; `M ≠ ∅` (each `T`-3-splitter contributes ≥2). *(A stance is a vertex of `G`; in `H` it is either itself or — if it coincided with some blade `D(x)`, which the slice gate does not forbid across columns — a vertex of `x`'s connected gadget. Either way it lies in a unique component of `T − b(w)`, so "holds a stance" is well-defined. Note committing `w` destroys only the playerposition `D(w)=b(w)` itself (L1), which lies in no abandoned fragment of `w` — so abandoned-fragment liveness is unaffected by the commit.)*

> **Lemma A (disjointness).** Distinct `A, B ∈ M` are disjoint. *Proof.* Suppose they intersect but neither contains the other (nesting + minimality rule out containment). Write `A = comp(T − a)`, `B = comp(T − b)` for the blades `a, b` that abandoned them. In a tree, if `b ∉ A` then `A` (connected, missing `a` and `b`) lies in one component of `T − b` — namely `B`, sharing a point — so `A ⊆ B`, not a crossing; hence `b ∈ A`, and symmetrically `a ∈ B`. The work abandoning `B` (blade `b ∈ A`) is a `T`-3-splitter, so besides `B` it abandons a further live fragment `C`; `B` is the component of `T − b` holding `a`, so by nesting every other component of `T − b` lies in `A`, giving `C ⊊ A` (proper since `b ∈ A ∖ C`) — contradicting `A` minimal. ∎

(The full abandoned-fragment family is *not* laminar — sides of different cut vertices can cross — so disjointness of the *minimal* members is this real lemma, not a freebie.)

### 12.4 The branch-vertex count

Call a work **short in `A`** if both its stance and its blade `b(w)` lie in `A`.

> **Claim.** Some `A ∈ M` contains a short work.

*Proof.* Suppose not. Each `A ∈ M` is live, so *choose* a work `w_A` whose (single) stance lies in `A`; not short ⟹ `b(w_A) ∉ A`. The map `A ↦ w_A` is injective — the `A` are disjoint and each work has just one stance, so no work is chosen for two regions — hence `A ↦ b(w_A)` is injective too (distinct works → distinct blades, Lemma 3). *(Many works may have a stance in one `A`; we just need some choice, and injectivity comes from disjointness, not uniqueness.)* `w_A` is a `T`-3-splitter, so it abandons ≥2 live fragments, each holding some member of `M`; with `A` the kept side (stub-healing: the player keeps the stance's side), `b(w_A)` separates `A` from two *further* members `B₁, B₂ ∈ M`. Moreover `b(w_A)` lies **outside every minimal fragment**: were `b(w_A) ∈ B ∈ M`, then `A` (disjoint from `B`, kept) sits on `B`'s mouth side, so by nesting every abandoned fragment of `w_A` is `⊊ B` — contradicting `B` minimal.

Contract each `A ∈ M` to a leaf and let `K` be the subtree of `T` spanning them. Each `b(w_A)` lies in `K`, has degree ≥3 there (it separates `A, B₁, B₂`), is distinct across `A`, and is **not** a contracted leaf (it is outside every minimal fragment). So `K` has ≥`|M|` distinct degree-≥3 vertices — but a tree with ≤`|M|` leaves has ≤`|M| − 2` of them. Contradiction. ∎

### 12.5 Finish

Take `A ∈ M` with a short work `w`: stance and `b(w)` both in `A`, and `b(w) ≠ A`'s mouth. By nesting, one of `w`'s ≥2 abandoned live fragments is `⊊ A` — contradicting `A` minimal. So **not every work is a `T`-3-splitter**, hence by §12.2 **not every work is a real 3-splitter.** ∎

**Why this closes it.** The "long scissor" never threatened the *cut*: every cut is a single-vertex cut at the blade (or its `b(w)—r(w)` normal form for `S=D.up.up`), and the stance is pinned by the one-stance spec. The two real subtleties — abandoned fragments are *not* laminar (so minimal-disjointness needs Lemma A), and the post-commit stub merges pieces (handled by the safe over-count, §12.2) — are exactly what the earlier exploratory sections (§§4–11) circled without isolating. The finish is a global branch-vertex count: finitely many works, each a distinct articulation vertex of a tree with too few leaves to hold them all.

*(Note: the old "Lemma C — blade is work-free" is gone — it was unjustified, the frozen zone being only ~2 levels tall, and unneeded: §12.1's `b(w)—r(w)` split makes the `S=D.up.up` central fragment an ordinary one-mouth subtree whether or not it is live.)*

**Operational corollary — a `≤2`-splitter is genuinely safe to commit (no stance-destruction).** `surfaceCount` measures disconnection; could committing `w` instead strand a pending work `v` by destroying its one stance `h(v)`? No. Committing `w` destroys only the playerposition `D(w)` (L1), and `h(v) = D(w)` is impossible in exactly the cases where `D(w)` *is* destroyed: for `S_w ∈ {D, D.up}` any work placeable from stance `D(w)` has its block at `D(w).down.{n,e,s,w}` — inside `S_w`'s 3×2×3 frozen zone, which would lock `w`; and S-unique-for-`D` rules out a jump placement at `D(w)`. (For `S_w = D.up.up`, `D(w)` survives the commit.) So the work the theorem hands the planner strands nothing — the `surfaceCount` guarantee is the operational one.
