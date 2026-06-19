• I’ll turn the sketch into a theorem/proof with explicit objects: the work-spanning cut tree, minimal live fragments as terminal subtrees, and the branch-count contradiction. I’ll be careful around the two places this can otherwise hide
  assumptions: injectivity of A -> D_A, and why the two abandoned sides from w_A contain minimal fragments distinct from A.

• Yes. The right formal target is existential:

  > E-SWL. Some inclusion-minimal abandoned live fragment contains a short work.

  That is enough for §9.2. You do not need the stronger “every minimal fragment” SWL.

  Here is the formal proof, assuming the §4.9 no-rings/blade-tree theorem.

  Setup

  Let W be the finite set of available works. For each work w, write:

  - h(w) for its handle/stance.
  - d(w) for its blade node in the §4.9 separation tree T.
  - Ab(w) for the set of abandoned live fragments produced by w.

  Assume for contradiction that every w in W is a 3-splitter. Then |Ab(w)| >= 2.

  Let

  F = union_w Ab(w)
  M = inclusion-minimal elements of F

  So every A in M is live, and every A is a one-mouth subtree of T: it is a component on one side of some blade cut.

  By laminarity of tree sides, distinct elements of M are disjoint terminal subtrees.

  Claim: E-SWL holds.

  Assume not. Then every A in M contains no short work. Since A is live, choose a work w_A with h(w_A) in A. Because A has no short work,

  d(w_A) notin A.

  First observe that d(w_A) is not inside any minimal fragment B in M.

  If d(w_A) in B, then h(w_A) notin B because minimal fragments are disjoint. Since B has one mouth, deleting d(w_A) leaves exactly one component containing the outside/mouth side, hence containing h(w_A). Every other component of T - d(w_A) is
  a proper subtree of B.

  But w_A is a 3-splitter, and because its handle is outside B, its abandoned live fragments lie away from the handle side. Thus at least one abandoned live fragment is a proper subset of B, contradicting minimality of B.

  So each chosen blade d(w_A) lies outside all minimal fragments.

  Now fix A in M. Since w_A is a 3-splitter, it abandons at least two live fragments in two distinct components of T - d(w_A), both away from the component containing A. Each of those abandoned fragments contains some minimal fragment, say B_1,
  B_2 in M.

  Thus T - d(w_A) has at least three components containing minimal fragments:

  A, B_1, B_2

  So d(w_A) is a branch point in the minimal subtree of T spanning all minimal fragments.

  Also, the map

  A -> d(w_A)

  is injective: distinct minimal fragments are disjoint, so the chosen works are distinct; and by the established work/blade uniqueness, distinct works have distinct blades.

  Therefore, if n = |M|, the tree spanning M has at least n distinct branch points.

  But after contracting each minimal fragment to a terminal leaf and pruning irrelevant parts, we get a finite tree with exactly n leaves. Any finite tree with n leaves has at most n - 2 branch vertices of degree at least 3.

  Contradiction.

  So E-SWL is true.

  Closing the theorem

  Pick an inclusion-minimal abandoned live fragment A containing a short work w, so:

  h(w) in A
  d(w) in A

  Let c be the blade whose placement abandoned A. Then A is a component on one side of c, and d(w) in A.

  Apply the same nesting lemma from the S == D proof: when a cut/blade lies inside a one-mouth component A, every component cut off by that inner blade, except possibly the one containing the mouth c, is contained strictly inside A.

  Since w is a 3-splitter, it abandons at least two live fragments. At most one can contain c, so at least one abandoned live fragment is a proper subset of A.

  That contradicts minimality of A.

  Therefore not every available work can be a 3-splitter. The greedy planner is never forced into a 3-way split, assuming the §4.9 blade-tree/no-rings theorem and work-to-blade uniqueness.
