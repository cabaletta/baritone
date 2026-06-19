# "No reachable state forces a 3-way split" — the proof

> **HOLDS under the one-stance-per-work spec — modulo write-up cleanups (independent review 2026-06-18).** **Spec decision (Leijurv):** each work has exactly one permanent stance — *whatever stance first allows the work to be placed* — and a fragment is live iff it holds that stance of a pending work. This is the proof's representative-stance liveness, so the model *is* the planner; the earlier "rep- vs any-stance" mismatch is resolved by definition. **Not yet reflected in PLAN.md:** PLAN.md will be edited to adopt this one-stance rule — the proof drives the design here, not the other way around (there is no planner implemented yet, only the plan). Consequently **(II) "unique stance" and Lemma C "blade work-free" are no longer needed** (one stance per work is now by fiat; the `S=D.up.up` central fragment is handled by the `b(w)—r(w)` suppression whether live or not). **One real write-up bug remains (safe direction):** Lemma 6 / §12.X build the auxiliary graph `H` modeling only edge-deletion at the blade, *not* the new stub `S.up` and its edges. The stub only ever attaches old vertices to the **player's kept component**, so committing can only *de-abandon* fragments — `real-abandoned ⊆ H-abandoned`, `real-surfaceCount ≤ H-surfaceCount`, so `real-3-splitter ⟹ H-3-splitter` and the argument's `H`-witness is genuinely `real`-safe. Lemma 6 must state this over-count (not "`H` = reality") and §12.X should be phrased over `T`. The graph-theoretic spine below is sound (confirmed in review). (L3 "never merges" is also misstated — the stub *can* re-merge — but only into the kept side, which is the safe over-count just described.)

> ~~**Proved — see §12 (and §12.X for the one subtle case).**~~ — superseded by the banner above; the spine is correct, the write-up needs the stub modeled. The spine is: model (§1), load-bearing lemmas (§2), the vertex-cut warm-up (§3), the finishing reduction (§9), the abstract count (§11), and the proof (§12). The one subtlety — `S = D.up.up` (`D = S.down.down`), where the blade *survives* (only its ascends are cut) and could a priori abandon a **central, blade-containing** fragment — is resolved in **§12.X**: such a 3-splitter has `≤2` surviving ports at `D`, and `D` is work-free (frozen zone), so it suppresses into a non-branching pass-through, restoring the normal form. The global consistency of building one blade tree from all gadgets (distinct blades survive; no short-circuit bypasses another blade) also discharges there. The exploratory route (old §§4–8, §10, "geometric / radius-3 / min-Y") was a red herring, retired to one-line placeholders. Companion: `three_splitter_vertex_cut_proof.md`.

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

The theorem **holds under the one-stance-per-work spec (see banner)**, modulo the stub-modeling write-up fix flagged there, and the standing physics lemmas (L1, stance mechanics, S-unique-for-`D`; §13-checkable). Two local facts, a disjointness lemma, and a tree-count do it. *Banner amendments apply to what follows:* **(II)** is superseded by the spec (and was incomplete as written for ascend/descend cut ports); **Lemma C** is dropped (unjustified and unneeded); and "abandoned fragment = component of `G−D`" is the **edge-deletion (`H`) view** — the real post-commit stub merges some `H`-components into the player's kept side, so `real-surfaceCount ≤ H-surfaceCount` (a *safe* over-count; `real-3-splitter ⟹ H-3-splitter`).

**(I) The cut is (a normal form of) a single-vertex cut at the blade.** Placing a block severs only the edges of its blade `D` (L1 ⟹ exactly one of `{S, S.down, S.down.down}` is a playerposition, so only its edges move). For `S ∈ {D, D.up}` the blade is *removed* (becomes solid, or loses its headroom), so each abandoned fragment is a **component of `G − D`** and `D` is a cut vertex. For `S = D.up.up` (`D = S.down.down`) `D` *survives* (only its ascends are cut) — handled in **§12.X**: there `|R|≤2` and `D` is work-free, so suppressing it (short-circuit ≤2 survivors) restores exactly this normal form. So in every case each abandoned **live** fragment is a clean component-of-`G−D` (one mouth, not containing the blade). *The long scissor only moves the stance away from `D`; the cut is this clean vertex-cut.* **This does not make the abandoned-fragment family laminar** — components of `G` minus *different* cut vertices can cross (path `a–v–m–u–b`: the `v`-side `{m,u,b}` and the `u`-side `{a,v,m}` share `m`, neither contains the other). So disjointness of the *minimal* fragments is Lemma A, not a freebie.

**(II) A 3-splitter has a unique stance.** *(SUPERSEDED — the one-stance-per-work spec makes this hold by fiat, so it is no longer needed; and as written below it is incomplete for ascend/descend cut ports. Kept only for intuition.)* A side-stance stands atop a *solid* cardinal neighbour `S.dir`; a *detachment* direction instead needs `S.dir` **air** (a solid `S.dir` would head/floor-block the cell `D`'s neighbour in that direction — nothing there to detach). A player-alive 3-splitter borders ≥3 relevant components of `G − D` in ≥3 distinct cardinal directions (degree ≤4, one edge per direction), so ≥3 directions are air ⟹ ≤1 solid ⟹ ≤1 side-stance; and a long placement (`D≠S`) has no jump-stance, so it has **exactly one** stance. (The jump place `D=S` is a *short* work, excluded under "no short work.") *We do not use the tempting "all stances are adjacent via `S`" — for a long placement `S` is not even a playerposition, so that can fail.*

**Lemma A (minimal fragments are disjoint).** Let `M` be the inclusion-minimal members of the family of abandoned live fragments. Distinct `A, B ∈ M` are disjoint. *Proof.* Suppose they intersect; nesting forces equality by minimality, so assume neither contains the other. Writing `A = comp(G−a)`, `B = comp(G−b)`: if `b ∉ A`, then `A` (connected, missing both `a` and `b`) lies in a single component of `G − b` — namely `B`, since they share a point — giving `A ⊆ B`, not a crossing. So `b ∈ A`, and symmetrically `a ∈ B`. The work that abandoned `B` (blade `b ∈ A`) is a 3-splitter, so besides `B` it abandons ≥1 further live fragment `C`. `B` is the component of `G − b` containing `a`, so by nesting (Lemma 2, cut `a`, component `A`, cut `b ∈ A`) `C` — a component of `G − b` not containing `a` — satisfies `C ⊆ A`, and `C ⊊ A` since `b ∈ A∖C`. That contradicts `A` minimal. ∎

### The argument

Assume all available works are 3-splitters.

1. By **Lemma A**, the minimal abandoned live fragments `M` are pairwise disjoint.
2. **Some `A ∈ M` contains a short work.** Suppose not. Each `A ∈ M` is live, so pick `w_A` with stance in `A`; not short ⟹ `D_A ∉ A`. By the **one-stance-per-work spec** each work has a single stance, so `A ↦ w_A` is injective (disjoint `A` → distinct stances → distinct works) and `A ↦ D_A` is injective (S-unique-for-`D`). Since `w_A` is a 3-splitter, its ≥2 abandoned live fragments each contain a member of `M`, and `A` (holding the stance) is the kept side — so `D_A` separates `A` from two *further* members `B₁, B₂ ∈ M`. **Moreover `D_A` lies outside every minimal fragment:** if `D_A ∈ B ∈ M`, then `A` is outside the disjoint `B` and on the kept side, so by nesting (cut `= B`'s mouth) all of `w_A`'s abandoned fragments are `⊊ B`, contradicting `B` minimal. So, contracting each member of `M` to a leaf of the block-cut tree of `G`, the `|M|` blades are **distinct internal branch vertices** of the subtree `K` spanning `M`. But `K` has ≤`|M|` leaves, hence ≤`|M|−2` degree-≥3 vertices. Contradiction.
3. **Finish.** A short work `w` in a minimal `A` has `D(w) ∈ A`, a cut vertex ≠ `A`'s mouth `c`; by nesting one of `w`'s ≥2 abandoned live fragments is `⊊ A` — contradicting `A` minimal (§9). ∎

**Why this works where everything else stalled.** The long scissor was never a problem for the *cut*: by (I)+§12.X every cut is (a normal form of) a clean single-vertex cut at `D`, and its stance distance is handled by (II). What it cost is that the abandoned fragments are **not** laminar (the crossing in (I)), so disjointness of the minimal fragments takes a real argument (**Lemma A**) — the step I earlier mistook for free. With that in hand, the **global branch-count** (§11's median idea, freed from "complete separation") turns the old walk's fatal stall — a leaf's work cutting its siblings — into the very branch vertices the count forbids. The walk died there; the count thrives there. The missing piece was neither geometric nor Y-related (so §5–§10's framing is retired); it was Lemma A + the count.

### 12.X. The `S = D.up.up` case — the surviving blade is suppressible

The one case where the blade is **not** removed by its placement: `S = D.up.up`, i.e. `D = S.down.down`. The playerpos predicate at `D` (air `D`, air `D.up`, solid `D.down`) still holds after placing at `D.up.up`; only `D`'s **ascend** edges die (they alone need the now-blocked jump clearance `D.up.up`). So `D` survives, and the placement can abandon `D`'s *own* side — a fragment that **contains the blade** and need not be a clean component of `G−D`. Two facts defuse it.

> **Lemma B (≤2 surviving ports).** If `S = D.up.up` is a 3-splitter, then at most two of `D`'s incident edges survive (`|R| ≤ 2`). *Proof.* The placement deletes exactly `D`'s `a` ascend edges; deleting `a` edges from a connected graph leaves ≤ `a+1` components, and the stub only *merges* some of these (it never splits), so the real post-commit components number ≤ `a+1`. An `S=D.up.up` 3-splitter is player-alive (its stub connects to its side-stance), so its ≥2 abandoned live fragments plus the player's side are ≥3 real components: `a+1 ≥ 3`, `a ≥ 2`, `|R| = deg(D) − a ≤ 2`. ∎

> **~~Lemma C (blade is work-free).~~ DROPPED** — *unjustified* (the frozen zone is only ~2 levels tall, so `D = S.down.down` can still be the stance of a pending work one level below it) *and unneeded* (the suppression below handles a live central fragment fine).

**Suppression.** In the post-commit graph, replace the surviving `D` by suppressing it: `|R|=0` delete it; `|R|=1` contract it into its survivor; `|R|=2` delete it and add the inert edge `a—b` between its two survivors. This preserves the component structure of all *other* vertices exactly (every `a–D–b` route becomes `a–b` and back). The central `D`-side fragment thereby becomes an ordinary **non-branching** region: a clean one-mouth component, fitting (I)'s normal form — and if it carries liveness (a stance at `D` or in a surviving-port region), it is simply one more ordinary abandoned live fragment, no work-free assumption required. So no abandoned **live** fragment is a "blade-center" multi-mouth object, and Lemma A + the count apply unchanged.

**The global obligation (one consistent blade tree `T` from all the per-blade gadgets) discharges — see `proof.md` Lemma 6 for the complete, clean write-up.** Build the auxiliary graph `H` = `G` with every blade `D(w)` replaced by its gadget at once (vertex-disjoint by Lemma 3). Two facts:

- *No bypass.* Committing `w` touches only `D(w)`'s edges (Lemma 2), so any other blade `D(v)` keeps all its edges and lies (with its neighbours) in a single component of `w`'s post-commit graph; replacing it by its connected gadget only expands material *inside* that component. Hence `H − b(w)` has exactly `w`'s post-commit **old-edge-deletion** components. *(The real post-commit navmesh additionally has the stub `S.up`, whose new edges attach old vertices only to the player's kept side — so reality merges some of these `H`-components into the kept side and never creates a new abandoned fragment. Thus `real-abandoned ⊆ H-abandoned` and `real-surfaceCount ≤ H-surfaceCount`: `H` over-counts, safely. `real-3-splitter ⟹ H-3-splitter`, so the count's contradiction of "all `H`-3-splitters" yields the theorem. This safe over-count is the write-up fix the banner flags; the stub is not yet a vertex of `H`.)*
- *Distinct blades.* Take `T =` the **block-cut tree of `H`**. Each `b(w)` is an articulation vertex (`w` a 3-splitter ⟹ `H − b(w)` disconnects); distinct works give distinct gadgets, hence distinct `b(w)`. The standard articulation/component correspondence makes every abandoned live fragment a one-mouth subtree of `T − b(w)`.

So `T` is well-defined, every blade is a distinct articulation node, and the count is **unconditional**. *(This was the "fiddly global step" I worried could misfire like laminarity; it's now spelled out and cross-checked — the load-bearing "expanding another blade can't merge `w`'s components" reduces directly to Lemma 2.)*
