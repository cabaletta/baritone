import Braid

/-!
# The escape plane, split off the perch

`BraidSched` judges its certificate's EXIT at `σ.feet.y + 1` — the plane the player's own
perch covers — and its POPULATION arms at the ratcheted `certY`. That pins the exit cover to
the feet, which is strictly weaker than what Java maintains. `Planner.java:499-521` ratchets
`escapeY` on two explicit branches only (`escapeY = playerSuperposition.y`); the fall-through
— the player descended and `navmesh.connected(escapeStance, playerSuperposition)` came back
true — leaves `escapeY` where it was, i.e. STRICTLY ABOVE the perch. So Java guarantees a
move-reachable escape stance at a plane at or above the perch, and the scheduler's spelling
throws that away the moment the feet drop.

This file names the three-plane schedule `BraidSchedE`, which records the escape plane `escY`
as its own parameter between the perch and the delivery plane, together with the LOOP-TOP
ACCESSIBILITY INVARIANT `access` — Java's per-instant assert that the highest owed work
keeps a landing (`Planner.java:288-300`, `Navmesh.descentThreat`), rendered per owed block
over the imprintable domain (`OwedNow`, the checker's `strandReason` domain) — and states
the completion theorem over it. The proven flat driver `BraidSched.complete_flat` is the
diagonal `escY = certY = atop` instance of the base class, which is what makes the
generalization a statement about a strictly larger class rather than an empty one.

**The headline is `BraidSchedE.any_menu_safe`**: from a state of the class, for ANY menu item,
the successor is in the class and the schematic is still completable from it. It is deliberately
separated from menu NON-EMPTINESS. Non-emptiness (`BraidSchedE.progress`) is an existential and
may name a convenient block; invariant preservation (`BraidSchedE.step_any`) is universal over
the item and may not read anything off it. The deep branch is served through the guard's own
top (`braid_route_serve`), and the driver `BraidSchedE.complete` is the measure induction
over progress and step. The file carries NO open obligations: both former ESCALATION sites
are closed — the pillar-form pick's route inside `progress_park_noperch_top`, and the
invariant's re-establishment at a landing, which became `guard_top_landing` on the ordinary
arm and the `LandingGuard` filter (a hypothesis, matching Java's speculative check) on the
retained one.
-/

namespace Builder

/-- **The certificate is antitone in its exit-cover slot.** `certY` occurs in exactly one
conjunct of `ResidentCert`, the exit's coverage demand `certY ≤ e.y + 1`; the population arms
read the trailing `delY` instead. So a certificate covering a higher plane is a certificate
covering every lower one, with the same exit. -/
theorem ResidentCert.lower_cover {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY certY' delY : ℤ}
    {σ : State}
    (h : ResidentCert Ext schematic slices remaining W atop certY σ delY)
    (hle : certY' ≤ certY) :
    ResidentCert Ext schematic slices remaining W atop certY' σ delY :=
  let ⟨e, hc, hf, hcov, h1, h2, h3, he⟩ := h
  ⟨e, hc, hf, le_trans hle hcov, h1, h2, h3, he⟩

/-- **The certificate's cover rises to any plane a fresh exit covers.** The populations are
carried by whichever of the two exits sits higher: if the certificate's own exit is the
higher one it already covers the new plane (`e'.y ≤ e₀.y` gives `c' ≤ e'.y + 1 ≤ e₀.y + 1`),
and if the fresh exit is higher, the two population disjuncts that read the exit's plane
(`h ≤ e.y`, `lvl T ≤ e.y`) lift monotonically onto it. This is the keep branch of Java's
escape ratchet: a surviving high exit re-certifies the retained plane at the landing. -/
theorem ResidentCert.raise_cover {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY certY' delY : ℤ}
    {σ : State}
    (h : ResidentCert Ext schematic slices remaining W atop certY σ delY)
    (hex : ∃ e, Move σ σ.feet e ∧ σ.feet.y ≤ e.y ∧ certY' ≤ e.y + 1 ∧
      Escape Ext σ e.y e.col) :
    ResidentCert Ext schematic slices remaining W atop certY' σ delY := by
  obtain ⟨e₀, hm₀, hf₀, hc₀, hp1, hp2, hp3, hesc₀⟩ := h
  obtain ⟨e, hm, hf, hcov, hesc⟩ := hex
  by_cases hy : e.y ≤ e₀.y
  · exact ⟨e₀, hm₀, hf₀, by omega, hp1, hp2, hp3, hesc₀⟩
  · refine ⟨e, hm, hf, hcov, ?_, ?_, hp3, hesc⟩
    · intro T hT hg hns hnw hnh hnf hsd
      rcases hp1 T hT hg hns hnw hnh hnf hsd with h1 | ⟨h', hh', hle⟩ | h3
      · exact Or.inl h1
      · exact Or.inr (Or.inl ⟨h', hh', by omega⟩)
      · exact Or.inr (Or.inr h3)
    · intro T hT hg hns hnw hnh hnf hgs hpm
      rcases hp2 T hT hg hns hnw hnh hnf hgs hpm with h1 | h2 | h3
      · exact Or.inl h1
      · exact Or.inr (Or.inl (by omega))
      · exact Or.inr (Or.inr h3)

/-- **Java's escape ratchet at a landing, split classically.** Java keeps `escapeY` high
across a dive exactly when the retained escape stance is still connected
(`Planner.java:499-521`); severed, it re-bases onto the perch. The model's landing sites
prove an existential, so the split needs no construction: EITHER the old plane's exit
survives at the landing — some exit reachable from the new perch covers `escY` — and the
plane is KEPT at `max escY (b.y + 1)` (`ResidentCert.raise_cover` on the item's own
certificate), OR it does not, and the plane re-bases to Java's cap `min (b.y + 2) certY`
(`lower_cover`, today's shape). Probed: the em-form matches Java's own ratchet outcome at
every one of 118,735 dives (`RA_jMismatch = 0`), and the model-form guard under it passes
every Java pick (`SAN_fail = 0` over 8.1M loop tops). -/
theorem em_ratchet {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY : ℤ}
    (escY : ℤ) {σ' : State} {b : Pos}
    (hfeet : σ'.feet = b.up) (hcY : b.y + 1 ≤ certY)
    (hesc : ResidentCert Ext schematic slices remaining W atop (min (b.y + 2) certY)
      σ' certY) :
    ∃ escY', b.y + 1 ≤ escY' ∧ σ'.feet.y ≤ escY' ∧
      ResidentCert Ext schematic slices remaining W atop escY' σ' certY := by
  have hfy : σ'.feet.y = b.y + 1 := by rw [hfeet]; simp only [Pos.up_y]
  by_cases hkeep : ∃ e, Move σ' σ'.feet e ∧ σ'.feet.y ≤ e.y ∧ escY ≤ e.y + 1 ∧
      Escape Ext σ' e.y e.col
  · refine ⟨max escY (b.y + 1), le_max_right _ _, by omega, hesc.raise_cover ?_⟩
    obtain ⟨e, hm, hf, hcov, hE⟩ := hkeep
    exact ⟨e, hm, hf, by omega, hE⟩
  · exact ⟨min (b.y + 2) certY, le_min (by omega) hcY, by omega, hesc⟩

/-! ## Window plumbing

Three small transport lemmas about the delivery window `P`. The window occurs in
`DeliveredB` in exactly one place — `ContB`'s anchor disjunction — and it occurs there
POSITIVELY, so delivery is monotone in it; and when the window's own plane sits strictly
below the plane delivery is judged at, the two window-reading anchors are already
subsumed by the corridor-free `WalkReach` arm (`approachY_le_support`), so the window can
be discarded outright. These are what let the anchor of a three-plane schedule be moved up
onto its own delivery plane. -/

/-- **Delivery is monotone in its window.** `P` reads only in `ContB`'s anchor. -/
theorem DeliveredB.mono_window {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {h : ℤ} {P P' R : Finset Pos} (hsub : P ⊆ P')
    (hd : DeliveredB Ext schematic σ h P R) : DeliveredB Ext schematic σ h P' R := by
  rcases hd with hR | hC | hM
  · exact Or.inl hR
  · obtain ⟨b, hb, sh, hfit, hclean, hanchor, hesc⟩ := hC
    refine Or.inr (Or.inl ⟨b, hb, sh, hfit, hclean, ?_, hesc⟩)
    rcases hanchor with h1 | ⟨x, hx, d, hd', heq⟩ | h1 | h1
    · exact Or.inl (hsub h1)
    · exact Or.inr (Or.inl ⟨x, hsub hx, d, hd', heq⟩)
    · exact Or.inr (Or.inr (Or.inl h1))
    · exact Or.inr (Or.inr (Or.inr h1))
  · exact Or.inr (Or.inr hM)

/-- **A window strictly below the delivery plane is dead weight.** `DeliveredB.raise`
(`Braid.lean:507`) raises the PLANE off a window at that plane; this is the same
arithmetic with the plane already raised and only the window left behind. A rider on a
window at plane `h₀` has its support at `h₀ - 1`, so `approachY_le_support` puts its
approach at `h₀ + 1 ≤ h` and the fit is a plain `WalkReach` at `h`; the plane anchor and
the scaffold pin never mention the window at all. So delivery at `h` off a window at
`h₀ < h` is delivery at `h` off ANY window. -/
theorem DeliveredB.rewindow {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {h₀ h : ℤ} {P P' R : Finset Pos} (hP : ∀ q ∈ P, q.y + 1 = h₀) (hh : h₀ + 1 ≤ h)
    (hd : DeliveredB Ext schematic σ h P R) : DeliveredB Ext schematic σ h P' R := by
  rcases hd with hR | hC | hM
  · exact Or.inl hR
  · obtain ⟨b, hb, sh, hfit, hclean, hanchor, hesc⟩ := hC
    have happ := approachY_le_support (sh := sh) (b := b)
    rcases hanchor with h1 | ⟨x, hx, d, hd', heq⟩ | h1 | h1
    · have := hP _ h1
      exact Or.inl ⟨b, hb, sh, hfit, hclean, by omega⟩
    · have h2 := hP x hx
      have h3 : (sh.support b).y = x.y := by rw [heq, Pos.side_y]
      exact Or.inl ⟨b, hb, sh, hfit, hclean, by omega⟩
    · exact Or.inr (Or.inl ⟨b, hb, sh, hfit, hclean, Or.inr (Or.inr (Or.inl h1)), hesc⟩)
    · exact Or.inr (Or.inl ⟨b, hb, sh, hfit, hclean, Or.inr (Or.inr (Or.inr h1)), hesc⟩)
  · exact Or.inr (Or.inr hM)

/-- **The certificate transports onto a higher anchor and off its window at once.** `atop`
occurs in `ResidentCert` only in the three population arms' escape clause `lvl T ≤ atop + 1`,
positively, so raising it weakens every arm; the window occurs only inside those arms'
`DeliveredB` disjunct, at the delivery plane `delY`, so `DeliveredB.rewindow` discards it as
soon as the window's own plane sits strictly below `delY`. The EXIT conjunct
(`certY ≤ e.y + 1`) is untouched: this moves the anchor, never the cover. -/
theorem ResidentCert.rebase {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W P' : Finset Pos}
    {atop atop' certY delY : ℤ} {σ : State}
    (hle : atop ≤ atop') (hWlev : ∀ q ∈ W, q.y + 1 = atop) (hgap : atop + 1 ≤ delY)
    (h : ResidentCert Ext schematic slices remaining W atop certY σ delY) :
    ResidentCert Ext schematic slices remaining P' atop' certY σ delY := by
  obtain ⟨e, hc, hf, hcov, h1, h2, h3, he⟩ := h
  refine ⟨e, hc, hf, hcov, ?_, ?_, ?_, he⟩
  · intro T hT hg hns hnw hnh hnf hsd
    rcases h1 T hT hg hns hnw hnh hnf hsd with hd | hs | ⟨hl, hp⟩
    · exact Or.inl (hd.rewindow hWlev hgap)
    · exact Or.inr (Or.inl hs)
    · exact Or.inr (Or.inr ⟨by omega, hp⟩)
  · intro T hT hg hns hnw hnh hnf hgs hp
    rcases h2 T hT hg hns hnw hnh hnf hgs hp with hd | hl | hl
    · exact Or.inl (hd.rewindow hWlev hgap)
    · exact Or.inr (Or.inl hl)
    · exact Or.inr (Or.inr (by omega))
  · intro T hT hg hns hnw hnh hnf hgs hp
    rcases h3 T hT hg hns hnw hnh hnf hgs hp with hd | hl
    · exact Or.inl (hd.rewindow hWlev hgap)
    · exact Or.inr (by omega)

/-- **The certificate is monotone in its window** — the same positivity, with the plane
gap unavailable. -/
theorem ResidentCert.mono_window {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W W' : Finset Pos}
    {atop certY delY : ℤ} {σ : State} (hsub : W ⊆ W')
    (h : ResidentCert Ext schematic slices remaining W atop certY σ delY) :
    ResidentCert Ext schematic slices remaining W' atop certY σ delY := by
  obtain ⟨e, hc, hf, hcov, h1, h2, h3, he⟩ := h
  refine ⟨e, hc, hf, hcov, ?_, ?_, ?_, he⟩
  · intro T hT hg hns hnw hnh hnf hsd
    rcases h1 T hT hg hns hnw hnh hnf hsd with hd | hs | hp
    · exact Or.inl (hd.mono_window hsub)
    · exact Or.inr (Or.inl hs)
    · exact Or.inr (Or.inr hp)
  · intro T hT hg hns hnw hnh hnf hgs hp
    rcases h2 T hT hg hns hnw hnh hnf hgs hp with hd | hl | hl
    · exact Or.inl (hd.mono_window hsub)
    · exact Or.inr (Or.inl hl)
    · exact Or.inr (Or.inr hl)
  · intro T hT hg hns hnw hnh hnf hgs hp
    rcases h3 T hT hg hns hnw hnh hnf hgs hp with hd | hl
    · exact Or.inl (hd.mono_window hsub)
    · exact Or.inr hl

/-- The stepped window is monotone in the window it steps. -/
theorem windowStep_mono {W W' : Finset Pos} {b : Pos} (hsub : W ⊆ W') :
    windowStep W b ⊆ windowStep W' b := by
  intro q hq
  rcases Finset.mem_insert.mp hq with rfl | hq
  · exact Finset.mem_insert_self _ _
  · exact Finset.mem_insert_of_mem
      (Finset.mem_filter.mpr ⟨hsub (Finset.mem_filter.mp hq).1, (Finset.mem_filter.mp hq).2⟩)

/-- **A menu item at a smaller window is a menu item at a larger one.** The window enters
`BraidConforming` only through the stepped window of its five anchored delivery fields, all
of which read it positively. -/
theorem BraidConforming.mono_window {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)}
    {W W' : Finset Pos} {certY : ℤ} {σ : State} {T : Finset Pos} {b : Pos}
    (hsub : W ⊆ W')
    (hc : BraidConforming Ext schematic slices remaining remaining' W certY σ T b) :
    BraidConforming Ext schematic slices remaining remaining' W' certY σ T b := by
  refine { hc with guard := ?_, cont := ?_, wake := ?_, unseals := ?_, esc := ?_ }
  · intro T' h1 h2 h3 h4 h5 h6 h7 h8
    exact (hc.guard T' h1 h2 h3 h4 h5 h6 h7 h8).mono_window (windowStep_mono hsub)
  · intro w h1 h2 h3
    exact (hc.cont w h1 h2 h3).mono_window (windowStep_mono hsub)
  · intro T' h1 h2 h3 h4 h5 h6 h7 h8 h9
    exact (hc.wake T' h1 h2 h3 h4 h5 h6 h7 h8 h9).mono_window (windowStep_mono hsub)
  · intro T' h1 h2 h3 h4 h5 h6 h7
    exact (hc.unseals T' h1 h2 h3 h4 h5 h6 h7).mono_window (windowStep_mono hsub)
  · exact hc.esc.mono_window (windowStep_mono hsub)

/-- **The parking band the three-plane driver takes**, in place of `LegacyParked`.

`LegacyParked` (`Braid.lean:4289-4293`) admits exactly two altitudes: the perch AT the anchor,
or one plane below it carrying a `PillarFollowUp` witness. Java's retained-altitude block tier
satisfies neither. `RetainedBlockConforming` (`Braid.lean:6550`) is the wake-below-begun serve,
and its defining field `heldAbove` (`:6562`) keeps a still-begun pending slice `C` strictly
above the placed block (`b.y < lvl C`); the schedule's own `braidLe` then reads `lvl C + 1 ≤
atop`, so the perch — feet at `b.up` — sits at `σ.feet.y + 1 ≤ atop`, with no follow-up datum
anywhere in the tier. That tier is 18,776 of 182,014 corpus traces (10.32%), so the two-plane
dispatch is not a premise the thread can supply.

`ParkedE` is the weakest statement that both `LegacyParked` arms and the retained band satisfy,
and it is exactly their disjunction rather than a lossy weakening of it: the retained band's
own bound is `σ.feet.y < atop`, which already subsumes `LegacyParked`'s one-low arm, so
`LegacyParked ∨ σ.feet.y < atop` collapses to `σ.feet.y ≤ atop` on the nose. Nothing is thrown
away by dropping `PillarFollowUp` — any premise that covers the retained tier must already
handle a one-low perch that carries no follow-up, because `heldAbove` bounds `lvl C` from below
only and `lvl C = b.y + 1` is attainable.

**The band cannot be tightened back to `LegacyParked`'s two altitudes.** Measured on both
corpora at every schematic placement, with the perch and the pair `(W, atop)` instantiated
exactly as `Composition.lean` instantiates them — feet at `b.y + 1`, the anchor re-based on the
`braidOk` arm and RETAINED otherwise (`Conformance.lean:2028-2031`, `:1865-1867`) — the depth
`atop - σ.feet.y` is:

| depth | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|
| sweep4 (3,873,438 acts) | 3,846,566 | 25,412 | 1,361 | 92 | 7 |
| regen (3,878,711 acts) | 3,851,827 | 25,418 | 1,367 | 92 | 7 |

Depth 2 and beyond is 1,460 acts, in 10,985 of 91,004 traces (12.07% carry a positive depth
at all): the retained anchor is not recomputed across successive retained serves, so it
outruns the descending feet. So the deep band is INHABITED, not a modelling slack — and even
the 25,412 depth-1 acts are outside `LegacyParked`, whose one-low arm demands a
`PillarFollowUp` datum the retained tier never carries.

This is a widening of an ADMITTED theorem's premise, i.e. a strengthening of the theorem: the
scaffold-free driver must make progress from a perch anywhere at or below the anchor. That is
the statement Java's own scheduler needs. -/
def ParkedE (atop : ℤ) (σ : State) : Prop := σ.feet.y ≤ atop

/-- **The three-plane braid schedule.** `base` is the braid class verbatim, so every structural
field — ledger, window, stack separation, delivery disjunction, commitment map — reads exactly
as before, and `base.certLe` still supplies `atop ≤ certY`. What is added is the escape plane
`escY`, sitting at or above the perch (`feetLe`), together with a certificate whose EXIT covers
`escY` rather than merely the perch's own `σ.feet.y + 1` (`escapeE`), its population arms still
judged at `certY`.

`escY` is Java's maintained `escapeY` (`Planner.java:499-521`), the RATCHET: it refreshes onto a
rising perch, and across a dive it is KEPT wherever the retained escape stance stays connected —
`em_ratchet` renders exactly that split at every landing — re-basing onto the perch only when
the old exit genuinely died. A kept plane may exceed the CURRENT item's delivery plane (the old
schedule certified higher), which is why no `escY ≤ certY` field exists: the exit-cover
certificate is the plane's only obligation, and nothing downstream ever consumed the bound.
`base.escape` can only ever say `σ.feet.y + 1`; `escapeE` is where the retained plane lives. -/
structure BraidSchedE (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop escY certY : ℤ)
    (σ : State) : Prop where
  base : BraidSched Ext schematic slices remaining W atop certY σ
  feetLe : σ.feet.y ≤ escY
  escapeE : ResidentCert Ext schematic slices remaining W atop escY σ certY
  -- THE LOOP-TOP INVARIANT, at its honest scope (the REV 5.10-5.15b arc): Java's
  -- guard (`Navmesh.descentThreat`, highest-only — the ∀-per-work forms are FALSE in
  -- Java's own states, 27,267/8.3M) is load-bearing exactly where the schedule is
  -- DEEP — the retained band, where the feet sink below the kept anchor. At every
  -- fresh landing the anchor is the perch (`b.y + 1`) and the second disjunct holds
  -- outright; a retained step keeps the anchor high and must carry the guard itself.
  -- `GuardTop` is anchor-free, so the first disjunct survives `rebase`/`reanchor`
  -- verbatim; the second is refuted at the deep dispatch, which is the one consumer.
  guardTop : GuardTop Ext schematic slices remaining σ ∨
    (σ.feet.y = atop ∧ atop = certY)

/-- **The anchor moves up onto the delivery plane.** A three-plane schedule whose anchor
sits STRICTLY below its delivery plane is a DIAGONAL schedule at the higher anchor, with an
empty window. Every field is either window-, anchor- and plane-free, or moves for a reason
that is one line:

* `Wlev`/`Wsub` are free at the empty window, and the window it discards was never load
  bearing — at `atop < certY` its two anchors are already `WalkReach` at `certY`
  (`DeliveredB.rewindow`);
* `braidLe` weakens up the anchor, `certLe` becomes reflexivity;
* `escape` is `ResidentCert.rebase`, whose EXIT stays at the perch's own `σ.feet.y + 1`;
* `deliv` re-reads at the same plane `certY` — only its window moves — and its pillar arm
  is dead at `σ.scaf = ∅`.

This is the trade the file's two widenings are joined by: the plane gap `certY - atop` can
always be spent to buy back the diagonal, at the price of exactly that much PARKING DEPTH —
the feet do not move, so `atop - σ.feet.y` grows by `certY - atop`. Corpus-wise the trade is
cheap and the traded-into depth is small: `certY - atop` runs 0..5 (124,132 of 3,873,438 acts
nonzero on sweep4) and the post-rebase depth `certY - σ.feet.y` runs 0..5 as well (150,195
acts nonzero, 3.88%). Both widenings therefore live inside one bounded question — progress
from a perch at most five planes under the anchor — and neither is unbounded in practice. -/
theorem BraidSchedE.rebase {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State}
    (hscaf : σ.scaf = ∅) (hlt : atop < certY)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ) :
    BraidSched Ext schematic slices remaining ∅ certY certY σ := by
  have hb := hW.base
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
  refine
    { hb with
      Wsub := Finset.empty_subset _
      Wlev := ?_
      braidLe := ?_
      certLe := le_refl certY
      escape := ?_
      deliv := ?_ }
  · intro q hq
    exact absurd hq (Finset.notMem_empty q)
  · intro T hT hbeg
    exact le_trans (hb.braidLe T hT hbeg) (le_of_lt hlt)
  · exact hb.escape.rebase (le_of_lt hlt) hb.Wlev (by omega)
  · intro T hT hg
    rcases hb.deliv T hT hg with hd | hw | hs | hf | ⟨hne, -⟩
    · exact Or.inl (hd.rewindow hb.Wlev (by omega))
    · exact Or.inr (Or.inl hw)
    · exact Or.inr (Or.inr (Or.inl hs))
    · exact Or.inr (Or.inr (Or.inr (Or.inl hf)))
    · exact absurd hne hflat

/-! ## The three pieces

The driver is deliberately split so that the two halves of the owner's ruling are separate
statements — and both are now theorems:

* **`BraidSchedE.progress` — the menu is non-empty.** Existential: *some* legal next entry
  exists, as the widened menu `MenuE` — an ordinary item at its own certified plane, or a
  retained-altitude item with its re-anchored class. The witness may be picked for
  convenience; nothing downstream may assume it was the entry taken. It is proven FROM
  `BraidSchedE.progress_park`, whose strictly-below branch — the player under the LIVE
  WORK's own delivery top with no perch at its plane — is the min-level serve routed by
  the loop-top invariant: the anchor's own arithmetic is spent by `BraidSched.reanchor`,
  and `BraidSchedE.progress_park_noperch_top` assembles the item over the route the
  class's `guardTop` supplies.
* **`BraidSchedE.step_any` — any menu item preserves the class.** Universally quantified over
  the item: an ARBITRARY `BraidConforming` at an arbitrary certified plane, from an arbitrary
  state of the class, executes as one run and lands back in the class. Fully proven.
* **`BraidSchedE.complete` — the driver.** The measure induction over the two above, with no
  hole of its own.

`BraidSchedE.any_menu_safe` is the headline these three are for: from a state of the class,
for ANY menu item, the successor is in the class AND the schematic is still completable from
it. -/

/-! ## The item reads the built world, never the player

The deep branch's whole difficulty is the PLAYER: the delivery promises the class carries
are judged at the anchor, and a perch below the anchor cannot walk up to them.
`BraidConforming.retarget` isolates that, by measuring exactly how much of the menu is
about the player at all: one field. `⟨σ.built, σ.scaf, ê⟩` has the same `.built` and
`.scaf` as `σ` *definitionally* (projection of a constructor), so every field whose
statement is a `def` over the built set and the scaffolds typechecks at the moved perch
with no rewriting whatever. The exceptions are the predicates that quantify a
`ShapeFits`, which is a STRUCTURE indexed by the state and so has to be re-packed field
by field; those are the lemmas immediately below, and they are the whole cost of the
move. -/

/-- A fit reads the world, not the walker: re-pack its three fields. -/
theorem ShapeFits.reperch {schematic : Finset Pos} {σ : State} {f b : Pos} {sh : Shape}
    (h : ShapeFits schematic σ b sh) :
    ShapeFits schematic ⟨σ.built, σ.scaf, f⟩ b sh :=
  ⟨h.hdir, h.hsupp, h.hcells, h.hbreak⟩

/-- Waiting is a fit plus an unbuilt gate — both world facts. -/
theorem Waiting.reperch {schematic : Finset Pos} {σ : State} {f : Pos} {T : Finset Pos}
    (h : Waiting schematic σ T) : Waiting schematic ⟨σ.built, σ.scaf, f⟩ T := by
  obtain ⟨b, hb, sh, hfit, c, hc, q, hq, hg, hqb⟩ := h
  exact ⟨b, hb, sh, hfit.reperch, c, hc, q, hq, hg, hqb⟩

/-- A standing dependent is a cell-free fit on standing scaffold — world facts. -/
theorem StandingDep.reperch {schematic : Finset Pos} {σ : State} {f : Pos}
    {R : Finset Pos} {h : ℤ}
    (hs : StandingDep schematic σ R h) :
    StandingDep schematic ⟨σ.built, σ.scaf, f⟩ R h := by
  obtain ⟨b, hb, sh, hfit, hnil, hsup, heq⟩ := hs
  exact ⟨b, hb, sh, hfit.reperch, hnil, hsup, heq⟩

/-- A pillared mint is a clean fit with cells — world facts. -/
theorem PillaredMint.reperch {schematic : Finset Pos} {σ : State} {f : Pos}
    {R : Finset Pos}
    (h : PillaredMint schematic σ R) :
    PillaredMint schematic ⟨σ.built, σ.scaf, f⟩ R := by
  obtain ⟨b, hb, sh, hfit, hclean, hne⟩ := h
  exact ⟨b, hb, sh, hfit.reperch, hclean, hne⟩

/-- **The menu item is blind to the player's altitude — everywhere but `route`.** Every
other field of `BraidConforming` is a statement about `σ.built`, `σ.scaf` and the FORCED
post-placement state `⟨insert b σ.built, σ.scaf, b.up⟩`: the ledger fields
(`gates`/`elig`/`nf`/`post`/`braid`/`entrySeal`), the reservation, the four delivery
families (`guard`/`cont`/`wake`/`unseals`) and the post-placement certificate `esc` all
judge the LANDING perch, which the item itself names. `route` alone reads `σ.feet`, and it
reads it as a physical route from the actual player.

So an item established at a COUNTERFACTUAL perch over the same built world transports
verbatim to the real state, provided the route is re-supplied there. That is what makes
the deep branch a question about ONE field rather than about the menu. -/
theorem BraidConforming.retarget {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)}
    {W : Finset Pos} {certY : ℤ} {σ : State} {f : Pos} {T : Finset Pos} {b : Pos}
    (hc : BraidConforming Ext schematic slices remaining remaining' W certY
      ⟨σ.built, σ.scaf, f⟩ T b)
    (hroute : PlacedRun Ext schematic σ b) :
    BraidConforming Ext schematic slices remaining remaining' W certY σ T b where
  mem := hc.mem
  block := hc.block
  unbuilt := hc.unbuilt
  gates := hc.gates
  elig := hc.elig
  post := hc.post
  sep := hc.sep
  braid := hc.braid
  entrySeal := hc.entrySeal
  nf := hc.nf
  route := Or.inr hroute
  certLe := hc.certLe
  guard := by
    intro T' hT' hne hg hnw hnsl hnh hnf hnp
    refine hc.guard T' hT' hne hg (fun hw => hnw hw.reperch) hnsl hnh hnf ?_
    rintro ⟨hs, ⟨h, hsd⟩ | ⟨hlt, hpm⟩⟩
    · exact hnp ⟨hs, Or.inl ⟨h, hsd.reperch⟩⟩
    · exact hnp ⟨hs, Or.inr ⟨hlt, hpm.reperch⟩⟩
  cont := hc.cont
  wake := by
    intro T' hT' hne hg hnw hnsl hsusp hnh' hnf' hnp
    refine hc.wake T' hT' hne hg (fun hw => hnw hw.reperch) hnsl hsusp hnh' hnf' ?_
    rintro ⟨hs, ⟨h, hsd⟩ | ⟨hlt, hpm⟩⟩
    · exact hnp ⟨hs, Or.inl ⟨h, hsd.reperch⟩⟩
    · exact hnp ⟨hs, Or.inr ⟨hlt, hpm.reperch⟩⟩
  unseals := hc.unseals
  esc := hc.esc

/-- **A perch at the anchor, and a legal way to stand on it.** The exact residue the
retargeting above leaves of `progress_park`'s deep branch: a stance `ê` at the anchor plane
over the SAME built world, at which the class still holds, and which the player can
actually get to by a scaffold-neutral run.

The class at `⟨σ.built, σ.scaf, ê⟩` is not a fresh obligation — `BraidSched` reads `σ.feet`
in exactly two of its twenty-two fields, `feetOK` (the perch is standable) and `escape`
(the residency certificate departs from the perch and its exit-cover slot is spelled
`σ.feet.y + 1`, so at the moved perch it reads `atop + 1` and the exit sits at or above the
anchor). Every other field — the ledger, the window, the stack fields, `deliv` — is a
statement about the built set and the scaffolds, which the move leaves alone. So what
this predicate really asks for is: *the anchor plane is standable, its
certificate holds there, and the player can get to it without touching the scaffolds.*

The run clause is what `BraidConforming.route` needs, and it is scaffold-neutral by
construction: `WalkRun … σ es ⟨σ.built, σ.scaf, ê⟩` moves the feet and nothing else.

At depth zero this is free (`ê := σ.feet`, the run empty), which is exactly why the
feet-at-anchor branch of `progress_park` needs none of this machinery.

**A SCAFFOLD TOWER CANNOT SUPPLY THIS PERCH, and the reason is the state, not the run.**
The end state is spelled `⟨σ.built, σ.scaf, ê⟩` — the SAME scaffold set — so any tower
raised to reach the plane has to come down again before the predicate can be satisfied,
and the class carried at the moved state demands `feetOK`, i.e. `σ.solid ê.down`
(`BraidSched.feetOK`, `Braid.lean:4415`). With `σ.scaf = ∅`, `State.solid`
(`Definitions.lean:86`) leaves exactly two ways to stand: the ground row `ê.y ≤ 0`, or a
BUILT cell at `ê.down`. So above plane zero the perch is a block of the built world with
two open cells over it — a begun slice's top (`opensTops`) is the only supply the class
offers — and the tower's role can only ever be to REACH such a cell, never to be one.
`Step.returnManeuver` (`Rules.lean:67-70`) is no help by itself either: besides being
descent-only it requires `σ.solid t.down` at the target, the same built cell. -/
def AnchorPerch (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop : ℤ) (σ : State) :
    Prop :=
  ∃ (ê : Pos) (es : List Event),
    ê.y = atop ∧
    BraidSched Ext schematic slices remaining W atop atop ⟨σ.built, σ.scaf, ê⟩ ∧
    WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, ê⟩ ∧
    AmbientRun Ext schematic σ es ⟨σ.built, σ.scaf, ê⟩ ∧
    Event.scaffold ∉ es

/-- **The deep branch, given a perch at the anchor.** The whole of the parking widening,
proved: from a perch anywhere at or below the anchor, if the anchor plane itself carries a
standable stance with the class's certificate and a legal route to it, the menu is
non-empty — by `BraidSched.progress` at the MOVED state (where `hft` is `rfl`) and
`BraidConforming.retarget` back.

Only `route` is re-established at the real feet, and it is re-established by
CONCATENATION: the run to the perch, then the item's own run from the perch. The item's
route may arrive as either disjunct — `access_place` executes the `AccessibleFrom` arm as a
placement run, so both land on `PlacedRun`, whose scaffold-neutrality composes.

`ParkedE` is not used at all here: the feet's altitude never enters. What the deep branch
is really about is whether the ANCHOR PLANE is inhabitable and reachable, not how far the
feet have fallen. -/
theorem BraidSchedE.progress_park_of_anchorPerch {Ext : ℤ × ℤ → Prop}
    {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ}
    {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ)
    (hperch : AnchorPerch Ext schematic slices remaining W atop σ)
    (hne : remaining ≠ []) :
    ∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' W (b.y + 1) σ T b := by
  classical
  obtain ⟨ê, es₀, hy, hŴ, hrun₀, hamb₀, hno₀⟩ := hperch
  obtain ⟨T, b, remaining', hc⟩ := BraidSched.progress habove hext hgood hconnS hdisj
    hrkP hrkL hŴ (Or.inl hy) (cornerServedAt_of_scaf_empty hscaf) hscaf hne
  refine ⟨T, b, remaining', hc.retarget ?_⟩
  have hbs : b ∈ schematic := (hgood T (hW.rsub T hc.mem)).sub b hc.block
  have hair : ¬ (⟨σ.built, σ.scaf, ê⟩ : State).solid b := by
    rintro (h | h | h)
    · have := habove b hbs
      omega
    · exact hc.unbuilt h
    · exact hW.inv.scafFree b h hbs
  have hpr : PlacedRun Ext schematic (⟨σ.built, σ.scaf, ê⟩ : State) b := by
    rcases hc.route with hacc | hpr
    · obtain ⟨es, σ', hrun, hb, hf, hs, hshape, hno, hamb⟩ :=
        access_place hŴ.inv hscaf habove hext
        (fun l hl => ⟨hl.2, habove l hl.1⟩)
        hŴ.feetOK.1 hŴ.feetOK.2.1 hŴ.feetOK.2.2 hbs hair
        (hc.gates.box b hc.block) hacc
      exact ⟨es, σ', hrun, hb, hf, hs, hshape, fun h => absurd h hno, fun hpost _ =>
        hamb hpost⟩
    · exact hpr
  obtain ⟨es₁, σ', hrun₁, hb₁, hf₁, hsc₁, hshape₁, hfresh₁, hamb₁⟩ := hpr
  exact ⟨es₀ ++ es₁, σ', hrun₀.append hrun₁, hb₁, hf₁, hsc₁,
    (BurstShape.of_no_scaffold hno₀).append hshape₁, fun hs => by
      rcases List.mem_append.mp hs with hs | hs
      · exact absurd hs hno₀
      · exact hfresh₁ hs,
    fun hpost hpostSide => hamb₀.append (hamb₁ hpost hpostSide)⟩

/-! ## The anchor belongs to the READY SET, not to the player

The deep branch was stated at the class's own anchor, and the anchor is exactly the
quantity the class does not pin. `BraidSchedE.rebase` inflates it onto `certY` with the
window emptied, and the same arithmetic (`DeliveredB.raise`, `Braid.lean:512`) inflates a
DIAGONAL class's anchor without limit: every delivery obligation the class carries is
concluded at the anchor, and delivery only ever weakens as the plane rises. So "the perch
is `atop - σ.feet.y` planes low" measures nothing on its own — any amount of that depth
can be manufactured out of thin air, at any state, without moving the player.

What the class DOES pin is the plane at which its delivery obligations can be RE-JUDGED.
Every arm of `deliv` carries a clean fitting shape (`DeliveredB.serviceable`,
`Braid.lean:453` — plane-free), and a fit at a block of a ready slice `T` is entered at
`approachY ≤ lvl T + 1` (`approachY`, `Strategy.lean:499`), with the `+1` spent only by
the `lateral` shape, which needs a built same-level neighbour and therefore only exists
at a slice that is already BEGUN (`GoodSlice.closed` forces that neighbour into `T`
itself). So at or above the LIVE work's own delivery top — `lvl T + 1` for a begun slice,
`lvl T` for an unsuspended untouched one — the delivery disjunction collapses to its
corridor-free `WalkReach` arm for every slice that owes anything at all, and the anchor
may be re-based there, UP or DOWN, with the window emptied.

The bound is over LIVE work only, and that is the whole sharpness of it. A suspended slice
— waiting on a pillar's blocker, sealed under a begun blocker, held by a deeper charge, or
frozen behind a reserve — owes no delivery in ANY of the three places the anchor is read:
`deliv` re-emits its own suspension arm verbatim (all four are plane-free), and the
certificate's three population arms exclude it by their own premises. So a deeply gated
slice fifty planes up does not raise the anchor by one.

`BraidSched.reanchor` is that move. It replaces the anchor's unbounded slack by the live
work's own height, and with it two whole families of deep-branch states disappear: the
inflated anchors, and every state whose feet are at or above the live top (there the
anchor moves onto the PLAYER, and the source theorem's `σ.feet.y = atop` is an equation
about a plane we chose, not a fact we have to earn). -/

/-- **A maximal element of a nonempty list under an integer measure** — `exists_min_lvl`
(`Progress.lean:1172`) with the inequality reversed and the measure abstracted. -/
theorem exists_max_by (f : Finset Pos → ℤ) :
    ∀ (l : List (Finset Pos)), l ≠ [] → ∃ m ∈ l, ∀ a ∈ l, f a ≤ f m := by
  intro l
  induction l with
  | nil => intro h; exact absurd rfl h
  | cons x xs ih =>
    intro _
    by_cases hxs : xs = []
    · subst hxs
      refine ⟨x, List.mem_cons.mpr (Or.inl rfl), ?_⟩
      intro a ha
      rcases List.mem_cons.mp ha with rfl | ha
      · exact le_refl _
      · cases ha
    · obtain ⟨m, hm, hmax⟩ := ih hxs
      by_cases hle : f x ≤ f m
      · refine ⟨m, List.mem_cons_of_mem x hm, ?_⟩
        intro a ha
        rcases List.mem_cons.mp ha with rfl | ha
        · exact hle
        · exact hmax a ha
      · refine ⟨x, List.mem_cons.mpr (Or.inl rfl), ?_⟩
        intro a ha
        rcases List.mem_cons.mp ha with rfl | ha
        · exact le_refl _
        · exact le_trans (hmax a ha) (by omega)

/-- **The live work's delivery top.** A plane at or above the player AND at or above every
live ready slice's own delivery plane — `lvl T + 1` for a begun slice (what `braidLe` asks),
`lvl T` for an unsuspended untouched one (what its own fit asks) — and, whenever it exceeds
the player's plane, ATTAINED by one such slice. So it carries no slack: either it IS the
player's plane, and the anchor lands on the feet, or it is the top of the live work and
nothing but that work put it there.

Suspended slices are deliberately outside the maximum, and the arithmetic below is where
that is spent: their measure is floored at `σ.feet.y`, so they never lift `A`. -/
theorem exists_liveTop (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices : List (Finset Pos)) (σ : State) :
    ∀ (remaining : List (Finset Pos)), remaining ≠ [] →
      ∃ A : ℤ, σ.feet.y ≤ A ∧
        (∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ A) ∧
        (∀ T ∈ remaining, ¬ Begun σ T → Unsuspended Ext schematic slices remaining σ T →
          lvl T ≤ A) ∧
        (σ.feet.y < A → ∃ T ∈ remaining,
          (Begun σ T ∧ A = lvl T + 1) ∨
          (¬ Begun σ T ∧ Unsuspended Ext schematic slices remaining σ T ∧ A = lvl T)) := by
  classical
  intro remaining hne
  obtain ⟨M, hM, hMmax⟩ :=
    exists_max_by (fun T => if Begun σ T then max σ.feet.y (lvl T + 1)
      else if Unsuspended Ext schematic slices remaining σ T then max σ.feet.y (lvl T)
      else σ.feet.y) remaining hne
  refine ⟨if Begun σ M then max σ.feet.y (lvl M + 1)
      else if Unsuspended Ext schematic slices remaining σ M then max σ.feet.y (lvl M)
      else σ.feet.y, ?_, ?_, ?_, ?_⟩
  · by_cases hB : Begun σ M
    · rw [if_pos hB]; exact le_max_left _ _
    · rw [if_neg hB]
      by_cases hU : Unsuspended Ext schematic slices remaining σ M
      · rw [if_pos hU]; exact le_max_left _ _
      · rw [if_neg hU]
  · intro T hT hB
    have h : (if Begun σ T then max σ.feet.y (lvl T + 1)
        else if Unsuspended Ext schematic slices remaining σ T then max σ.feet.y (lvl T)
        else σ.feet.y) ≤ (if Begun σ M then max σ.feet.y (lvl M + 1)
        else if Unsuspended Ext schematic slices remaining σ M then max σ.feet.y (lvl M)
        else σ.feet.y) := hMmax T hT
    rw [if_pos hB] at h
    exact le_trans (le_max_right _ _) h
  · intro T hT hB hU
    have h : (if Begun σ T then max σ.feet.y (lvl T + 1)
        else if Unsuspended Ext schematic slices remaining σ T then max σ.feet.y (lvl T)
        else σ.feet.y) ≤ (if Begun σ M then max σ.feet.y (lvl M + 1)
        else if Unsuspended Ext schematic slices remaining σ M then max σ.feet.y (lvl M)
        else σ.feet.y) := hMmax T hT
    rw [if_neg hB, if_pos hU] at h
    exact le_trans (le_max_right _ _) h
  · intro hlt
    refine ⟨M, hM, ?_⟩
    by_cases hB : Begun σ M
    · rw [if_pos hB] at hlt ⊢
      rcases max_choice σ.feet.y (lvl M + 1) with h | h
      · rw [h] at hlt; omega
      · exact Or.inl ⟨hB, h⟩
    · rw [if_neg hB] at hlt ⊢
      by_cases hU : Unsuspended Ext schematic slices remaining σ M
      · rw [if_pos hU] at hlt ⊢
        rcases max_choice σ.feet.y (lvl M) with h | h
        · rw [h] at hlt; omega
        · exact Or.inr ⟨hB, hU, h⟩
      · rw [if_neg hU] at hlt
        omega

/-- **A ready slice's own fit reaches its own delivery plane.** `Serviceable` is a clean
fitting shape and nothing else; its approach band is `b.y` for the four ground shapes and
`b.y + 1` for `lateral` (`approachY`, `Strategy.lean:499`). A `lateral` fit rests on
`b.side d`, which the fit itself requires to be SOLID — and while nothing stands and the
block is at or above ground, solid means BUILT, hence schematic (`builtSub`), hence — being
a same-level cardinal neighbour of a cell of `T` — a cell of `T` itself
(`GoodSlice.closed`, `Definitions.lean:98`). So a `lateral` fit exists only at a slice that
is already begun, and an untouched slice's every fit is entered level with its own blocks.

That is the whole content of the ready set's delivery top: `lvl T + 1` for begun slices,
`lvl T` for untouched ones, and nothing about the anchor, the window or the player. -/
theorem walkReach_of_serviceable {schematic : Finset Pos} {σ : State} {T : Finset Pos}
    {A : ℤ}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y) (hsub : σ.built ⊆ schematic) (hscaf : σ.scaf = ∅)
    (hgoodT : GoodSlice schematic T)
    (hbeg : Begun σ T → lvl T + 1 ≤ A) (hunb : ¬ Begun σ T → lvl T ≤ A)
    (hs : Serviceable schematic σ (T \ σ.built)) :
    WalkReach schematic σ (T \ σ.built) A := by
  classical
  obtain ⟨b, hb, sh, hfit, hclean⟩ := hs
  have hbT : b ∈ T := (Finset.mem_sdiff.mp hb).1
  have hby : b.y = lvl T := hgoodT.lvl_lev b hbT
  have h0 : 0 ≤ lvl T := by
    have := habove b (hgoodT.sub b hbT)
    omega
  refine ⟨b, hb, sh, hfit, hclean, ?_⟩
  by_cases hB : Begun σ T
  · have h1 := hbeg hB
    cases sh <;> simp only [approachY_direct, approachY_gap, approachY_lateral,
      approachY_diag1, approachY_diag2] <;> omega
  · have h1 := hunb hB
    have hnl : ∀ d, sh ≠ Shape.lateral d := by
      rintro d rfl
      have hd : d ∈ dirs := hfit.hdir
      have hsup : σ.solid (b.side d) := hfit.hsupp
      have hy : (b.side d).y = b.y := Pos.side_y b d
      rcases hsup with h | h | h
      · omega
      · exact hB ⟨b.side d,
          hgoodT.closed b hbT (b.side d) (hsub h) hy ⟨d, hd, rfl⟩, h⟩
      · rw [hscaf] at h
        exact absurd h (by simp)
    cases sh with
    | direct => simp only [approachY_direct]; omega
    | gap => simp only [approachY_gap]; omega
    | lateral d => exact absurd rfl (hnl d)
    | diag1 d => simp only [approachY_diag1]; omega
    | diag2 d => simp only [approachY_diag2]; omega

/-- **The anchor moves onto the live work's delivery top — in either direction.** At
`σ.scaf = ∅`, a class at ANY anchor and ANY certified plane is a DIAGONAL class at any
plane `A` that covers every BEGUN ready slice's level plus one and every UNSUSPENDED
untouched one's own level, with the window emptied.

Every field is anchor-, window- and plane-free, or moves for a reason that is one line:

* `Wsub`/`Wlev` are free at the empty window, and the window it discards was never load
  bearing at the new plane — the arms that read it are re-derived, not transported;
* `braidLe` is exactly the begun half of the covering hypothesis;
* `certLe` becomes reflexivity;
* `deliv` re-judges at `A`, dispatching on the slice's own suspension first: a waiting,
  sealed, held or frozen slice re-emits its own arm (all four are plane-free, and the
  held/frozen arm's `Serviceable` conjunct is read off the arm the class already gave),
  and only an unsuspended slice is re-delivered — from the clean fit it already carries
  (`DeliveredB.serviceable` then `walkReach_of_serviceable`). The pillar arm is dead while
  nothing stands;
* `escape` keeps the certificate's EXIT verbatim — the exit slot is spelled at the
  player's own `σ.feet.y + 1` and never mentions the anchor — and re-derives all three
  population arms at `A` the same way; those arms carry the four negations as premises, so
  they only ever ask about unsuspended slices.

This is the move that makes the anchor's slack irrelevant. The direction is not fixed: `A`
may be far below the class's `atop` (the inflated case) or above it (the case where the
player has moved off the top of the live work, where taking `A := σ.feet.y` puts the
feet AT the anchor and the source theorem applies unchanged). -/
theorem BraidSched.reanchor {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY A : ℤ}
    {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hscaf : σ.scaf = ∅)
    (hbeg : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ A)
    (hunb : ∀ T ∈ remaining, ¬ Begun σ T → Unsuspended Ext schematic slices remaining σ T →
      lvl T ≤ A)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ) :
    BraidSched Ext schematic slices remaining ∅ A A σ := by
  classical
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
  have hup : ∀ T ∈ remaining, Unsuspended Ext schematic slices remaining σ T →
      Serviceable schematic σ (T \ σ.built) →
      DeliveredB Ext schematic σ A ∅ (T \ σ.built) := fun T hT hU hs =>
    Or.inl (walkReach_of_serviceable habove hW.builtSub hscaf (hgood T (hW.rsub T hT))
      (hbeg T hT) (fun hnb => hunb T hT hnb hU) hs)
  have hsv : ∀ T ∈ remaining, Gates schematic σ.built T →
      ¬ Waiting schematic σ (T \ σ.built) → ¬ SealedOn σ remaining T →
      Serviceable schematic σ (T \ σ.built) := by
    intro T hT hg hnw hns
    rcases hW.deliv T hT hg with hd | hw | hs | ⟨-, hsv⟩ | ⟨hne', -⟩
    · exact hd.serviceable
    · exact absurd hw hnw
    · exact absurd hs hns
    · exact hsv
    · exact absurd hne' hflat
  refine
    { hW with
      Wsub := Finset.empty_subset _
      Wlev := fun q hq => absurd hq (Finset.notMem_empty q)
      braidLe := hbeg
      certLe := le_refl A
      escape := ?_
      deliv := ?_ }
  · obtain ⟨e, hc, hf, hcov, -, -, -, he⟩ := hW.escape
    exact ⟨e, hc, hf, hcov,
      fun T hT hg hns hnw hnh hnf _ =>
        Or.inl (hup T hT ⟨hg, Or.inl hnw, hns, hnh, hnf⟩ (hsv T hT hg hnw hns)),
      fun T hT hg hns hnw hnh hnf _ _ =>
        Or.inl (hup T hT ⟨hg, Or.inl hnw, hns, hnh, hnf⟩ (hsv T hT hg hnw hns)),
      fun T hT hg hns hnw hnh hnf _ _ =>
        Or.inl (hup T hT ⟨hg, Or.inl hnw, hns, hnh, hnf⟩ (hsv T hT hg hnw hns)), he⟩
  · intro T hT hg
    by_cases hw : Waiting schematic σ (T \ σ.built)
    · exact Or.inr (Or.inl hw)
    by_cases hs : SealedOn σ remaining T
    · exact Or.inr (Or.inr (Or.inl hs))
    by_cases hh : Held Ext schematic slices remaining T
    · exact Or.inr (Or.inr (Or.inr (Or.inl ⟨Or.inl hh, hsv T hT hg hw hs⟩)))
    by_cases hf : Frozen Ext schematic slices remaining σ.built T
    · exact Or.inr (Or.inr (Or.inr (Or.inl ⟨Or.inr hf, hsv T hT hg hw hs⟩)))
    · exact Or.inl (hup T hT ⟨hg, Or.inl hw, hs, hh, hf⟩ (hsv T hT hg hw hs))

/-! ## The frontier corridor

The corridor floods (`Escape` at a pending slice's reach and leave bands): the physical
legs the min-level serve rides on, entered from the certificate's own exit plane. -/

theorem scratch_gateBox_y {b q : Pos} (h : gateBox b q) : q.y = b.y - 1 ∨ q.y = b.y - 2 := by
  obtain ⟨c, hc, hq⟩ := h
  have hcy : c.y = b.y := by
    rcases hc with rfl | ⟨d, hd, rfl⟩
    · rfl
    · simp
  rcases hq with rfl | rfl
  · left; simp [hcy]
  · right; simp [hcy]; omega

/-! # TARGET 1 — the frontier corridor

The claim under test: for a pending slice `T` at the MINIMUM unbuilt level, `PeelSoundBlk`
alone (no `Atomic`, no whole-slice unbuiltness) opens `T`'s leave band `lvl T + 1` in the
LIVE state.  The two ingredients are (i) the erased set of `T`'s leave round is unbuilt
(`peelSoundBlk_leave_erased` below) and (ii) `T` is never its own
blocker, because a band-`(lvl T + 1)` peel demands a cell in rows `lvl T + 1` or
`lvl T + 2` and `T`'s cells all sit at `lvl T`.
-/

/-- **The leave band's erased set is unbuilt, block-granularly.** A slice that erased
before `T`'s leave round
has a strictly shallower peel in that band, so if any of its cells were built it would be
`Begun`, and `PeelSoundBlk` would floor `T`'s leave charge at that shallower peel.  The
`U ≠ W` side condition `PeelSoundBlk` carries is discharged by
the row test: the erased slice is band-peel-ranked, hence has a cell one or two rows above
`T`'s own level. -/
theorem peelSoundBlk_leave_erased {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {L : ℤ} {d : ℕ}
    (hPS : PeelSoundBlk Ext schematic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = L)
    (hd : HasLeaveRank Ext schematic slices (L + 1) T d) :
    ∀ q ∈ erasedUpTo Ext schematic slices (L + 1) d, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  have hTS : T ≠ S' := by
    rintro rfl
    obtain ⟨⟨c, c', -, -, s, hsT, -, hsy⟩, -⟩ := hpeel'
    have := hTlev s hsT
    omega
  refine absurd (hPS S' hS's ⟨q, hqS', hb⟩ (L + 1) p' hpeel' T hTr hTS d
    (Or.inr ⟨?_, hd⟩)) (by omega)
  intro r hr
  have := hTlev r hr
  omega

/-- **The reach band's erased set is unbuilt, block-granularly.** The same argument in the
slice's own band; here `T` *is* band-ranked, so the `U ≠ W` side condition is discharged by
uniqueness of the peel instead of by the row test. -/
theorem peelSoundBlk_reach_erased {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {L : ℤ} {p : ℕ}
    (hPS : PeelSoundBlk Ext schematic slices remaining σ)
    (hTr : T ∈ remaining) (hTlev : ∀ q ∈ T, q.y = L)
    (hp : HasPeel Ext schematic slices L T p) :
    ∀ q ∈ erasedUpTo Ext schematic slices L p, q ∉ σ.built := by
  intro q hq hb
  obtain ⟨S', hS's, hqS', p', hp', hpeel'⟩ := mem_erasedUpTo_iff.mp hq
  have hTS : T ≠ S' := by
    rintro rfl
    exact absurd (HasPeel.unique hp hpeel') (by omega)
  exact absurd (hPS S' hS's ⟨q, hqS', hb⟩ L p' hpeel' T hTr hTS p (Or.inl ⟨hTlev, hp⟩))
    (by omega)

/-- **A pending slice's whole top is open at its leave plane.** Unbuilt cells hold their
own two rows open (`openCol_above_unbuilt` — anything up there would have been gated on
them); built cells of a *pending* slice hold them open by `BraidSched.opensTops`
(`Braid.lean:4400`), which is the hypothesis `htops` here. -/
theorem slice_tops_open {schematic : Finset Pos} {σ : State} {T : Finset Pos} {L : ℤ}
    (hI : Inv schematic σ) (h0 : 0 ≤ L)
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = L)
    (htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built) :
    ∀ q ∈ T, openCol σ (L + 1) q.col := by
  intro q hq
  have hqy : q.y = L := hTlev q hq
  by_cases hb : q ∈ σ.built
  · obtain ⟨h1, h2⟩ := htops q hq hb
    have h : openCol σ (q.y + 1) q.col := by
      refine ⟨by omega, ?_, ?_⟩
      · rw [show colPos q.col (q.y + 1) = q.up from rfl]; exact h1
      · rw [show colPos q.col (q.y + 1 + 1) = q.up.up from rfl]; exact h2
    rwa [hqy] at h
  · have h := openCol_above_unbuilt hI.gateSound (hTsub q hq) (by omega) hb
    rwa [hqy] at h

/-- An escape corridor slides along a slice whose columns are all open at that plane. -/
theorem escape_along {Ext : ℤ × ℤ → Prop} {σ : State} {T : Finset Pos} {y : ℤ}
    (hopen : ∀ q ∈ T, openCol σ y q.col) {a b : Pos}
    (hpath : Relation.ReflTransGen (sliceAdj T) a b)
    (h : Escape Ext σ y a.col) : Escape Ext σ y b.col := by
  induction hpath with
  | refl => exact h
  | @tail m z _ hstep ih =>
    obtain ⟨hmem, dd, hdd, rfl⟩ := hstep
    exact .step ih (colAdj_side m hdd) (hopen _ hmem)

/-- **TARGET 1, formalised.** For a pending slice `T` whose tops are open (every pending
slice of a `BraidSched` state — `opensTops` plus freshness), the leave-band flood of `T`'s
own escape rank is live: EVERY column of `T` is level-walk connected to the exterior at
plane `lvl T + 1`.  No `Atomic`, no whole-slice unbuiltness, no minimum-level hypothesis —
only `PeelSoundBlk`, `T ∈ remaining`, and `T`'s leave rank.

The corridor is `Escape`, so `Escape.walk_in` walks it inward from any exterior column at
or above the plane and `Escape.walk_out` walks it back out. -/
theorem frontier_corridor {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {T : Finset Pos} {L : ℤ} {d : ℕ}
    (hbuiltSub : σ.built ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hI : Inv schematic σ) (h0 : 0 ≤ L)
    (hPS : PeelSoundBlk Ext schematic slices remaining σ)
    (hTr : T ∈ remaining)
    (hTsub : ∀ q ∈ T, q ∈ schematic) (hTlev : ∀ q ∈ T, q.y = L)
    (hconn : SliceConn T)
    (htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built)
    (hd : HasLeaveRank Ext schematic slices (L + 1) T d) :
    ∀ b ∈ T, Escape Ext σ (L + 1) b.col := by
  have hopen := slice_tops_open hI h0 hTsub hTlev htops
  obtain ⟨q, hqT, hesc⟩ :=
    peel_enter_above hbuiltSub hext h0 hopen (peelSoundBlk_leave_erased hPS hTr hTlev hd) hd.1
  exact fun b hb => escape_along hopen (hconn q hqT b hb) hesc

/-- **§9.5 for the owed set — every owed block's approach corridor is live.** Java's own
stated guarantee ("the peel order keeps every pending work's plane flat-open until it is
placed", `Navmesh.commit`'s docstring), probed exact over 81,140,011 loop-top judgments
(0 fails, both column variants, handles included — the P905 rows): the flood at an owed
block's approach plane `w.y + 1` reaches the block's own column from the exterior. The
serve-time corridor is a UNIVERSAL STATE FACT — `Serviceable`'s arms stay bare
and no flood is ever transported across a placement; whoever holds a bare corridor or
leap arm re-reads the flood here, at the state it is spent in. The proof is
`frontier_corridor` at the block's own slice: the leave-band erased set is unbuilt by
the begun-slice ledger (`PeelSoundBlk`), a pending slice's tops are open (`opensTops`
plus freshness), and the corridor slides along the slice to the block's column. -/
theorem pending_corridor {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY : ℤ} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ) :
    ∀ w ∈ OwedNow Ext schematic slices remaining σ, Escape Ext σ (w.y + 1) w.col := by
  rintro w ⟨T, hTr, hwT, -, -, -⟩
  have hTs : T ∈ slices := hW.rsub T hTr
  have hgoodT := hgood T hTs
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have h0 : 0 ≤ lvl T := by
    obtain ⟨q, hq⟩ := hgoodT.nonempty
    have h1 := habove q (hgoodT.sub q hq)
    have h2 := hTlev q hq
    omega
  obtain ⟨d, hd⟩ := hrkL T hTs
  have hesc := frontier_corridor hW.builtSub hext hW.inv h0 hW.psound hTr hgoodT.sub
    hTlev (hconnS T hTs)
    (fun p hp hpb => hW.opensTops T hTr ⟨p, hp, hpb⟩ p hp hpb) hd w hwT
  rwa [hTlev w hwT]

/-- **§9.5 for the pillar bases — a fitting shape's base keeps its approach corridor.**
The handle-base analogue of `pending_corridor`, at the form `PillarAccess`'s domain
supplies: a slice none of whose unbuilt blocks is imprintable is WHOLLY unbuilt — an
unbuilt cell beside a built slice-mate would be imprintable through that side face, and
the slice is 4-connected — so both of its band floods are live (`peel_enter` on the
reach band, `frontier_corridor` on the leave band), and each pillar form's base column
is one open step off the block's own: `gap` grounds under the block itself, `diag1`
beside it under the sky box, `diag2` one down through the fit's own free cell. The
handle's approach plane is `base.y + 1` (`approachOf` = stance.y + 1, jump-only), which
per shape is the block's reach or leave plane — never anything new. -/
theorem pending_corridor_base {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY : ℤ} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ)
    {T : Finset Pos} (hTr : T ∈ remaining)
    (hnimp : ∀ q ∈ T, q ∉ σ.built → ¬ Imprintable σ q)
    {b : Pos} (hbT : b ∈ T) (hbnb : b ∉ σ.built)
    {sh : Shape} (hfit : ShapeFits schematic σ b sh) (hne : sh.cells b ≠ []) :
    Escape Ext σ ((sh.support b).up.y + 1) (sh.support b).up.col := by
  have hTs : T ∈ slices := hW.rsub T hTr
  have hgoodT := hgood T hTs
  have hconnT := hconnS T hTs
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have hbsch : b ∈ schematic := hgoodT.sub b hbT
  have h0 : 0 ≤ lvl T := by
    have h1 := habove b hbsch
    have h2 := hTlev b hbT
    omega
  -- the whole slice is unbuilt: a built slice-mate would imprint its unbuilt neighbour
  have hTun : ∀ q ∈ T, q ∉ σ.built := by
    intro q hq
    have hpath : Relation.ReflTransGen (sliceAdj T) b q := hconnT b hbT q hq
    clear hq
    induction hpath with
    | refl => exact hbnb
    | @tail m mc hbm hstep ih =>
      obtain ⟨hmcT, d, hd, rfl⟩ := hstep
      intro hmcb
      exact hnimp m (sliceAdj_mem hbm hbT) ih
        (Or.inr (Or.inr ⟨d, hd, Or.inr (Or.inl hmcb)⟩))
  -- the reach-band flood, walked along the unbuilt slice to the block's own column
  have hopenT : ∀ r ∈ T, openCol σ (lvl T) r.col := by
    intro r hr
    have h := openCol_of_unbuilt hW.inv.gateSound (hgoodT.sub r hr)
      (by rw [hTlev r hr]; exact h0) (hTun r hr)
    rwa [hTlev r hr] at h
  obtain ⟨p, hp⟩ := hrkP T hTs
  obtain ⟨q, hqT, hescq⟩ := peel_enter hW.inv.gateSound hW.builtSub hext h0 hgoodT.sub
    hTlev hTun hp (peelSoundBlk_reach_erased hW.psound hTr hTlev hp)
  have hreach : Escape Ext σ (lvl T) b.col :=
    escape_along hopenT (hconnT q hqT b hbT) hescq
  -- the leave-band flood at the block's own column
  obtain ⟨dl, hdl⟩ := hrkL T hTs
  have hleave : Escape Ext σ (lvl T + 1) b.col :=
    frontier_corridor hW.builtSub hext hW.inv h0 hW.psound hTr hgoodT.sub hTlev hconnT
      (fun r hr hrb => absurd hrb (hTun r hr)) hdl b hbT
  have hby : b.y = lvl T := hTlev b hbT
  rw [← hby] at hreach hleave
  have hsky := hW.inv.openSky habove b hbsch hbnb
  have h0b : 0 ≤ b.y := habove b hbsch
  cases sh with
  | direct => exact absurd rfl hne
  | lateral d => exact absurd rfl hne
  | gap =>
    have hyq : (Shape.support Shape.gap b).up.y + 1 = b.y := by
      simp only [Shape.support, Pos.up_y, Pos.down_y]
      omega
    rw [hyq]
    exact hreach
  | diag1 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hyq : (Shape.support (Shape.diag1 d) b).up.y + 1 = b.y + 1 := by
      simp only [Shape.support, Pos.up_y, Pos.down_y, Pos.side_y]
      omega
    rw [hyq]
    refine .step hleave (colAdj_side b hd) ⟨by omega, ?_, ?_⟩
    · exact fun h => hsky (b.side d).up ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩
        (Or.inr (Or.inl h))
    · exact fun h => hsky (b.side d).up.up ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inr rfl⟩
        (Or.inr (Or.inl h))
  | diag2 d =>
    have hd : d ∈ dirs := hfit.hdir
    have hfree : freeCell schematic σ (b.side d) :=
      hfit.hcells (b.side d) (by simp [Shape.cells])
    have hyq : (Shape.support (Shape.diag2 d) b).up.y + 1 = b.y := by
      simp only [Shape.support, Pos.up_y, Pos.down_y, Pos.side_y]
      omega
    rw [hyq]
    refine .step hreach (colAdj_side b hd) ⟨h0b, ?_, ?_⟩
    · exact fun h => hfree.1 (Or.inr (Or.inl h))
    · exact fun h => hsky (b.side d).up ⟨b.side d, Or.inr ⟨d, hd, rfl⟩, Or.inl rfl⟩
        (Or.inr (Or.inl h))

/-- **The slide** — for a wholly-unbuilt pending slice, the flood at the slice's own
plane reaches EVERY block's column: `peel_enter` enters at the static contact column off
the reach band, and the corridor slides along the 4-connected slice over
`openCol_of_unbuilt` columns (`escape_along`). Probed exact over the completion-landing
census (`CL_ord_slideFail = CL_ret_slideFail = 0` of 732k unbegun band slices, both
tiers); begun slices can wall their own plane (`CL_begunSlideFail = 10`), which is why
the hypothesis is whole-slice unbuiltness and the begun class rides `begun_frontier`'s
disjunct instead. -/
theorem pending_slide {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY : ℤ} {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ)
    {T : Finset Pos} (hTr : T ∈ remaining)
    (hTun : ∀ q ∈ T, q ∉ σ.built) :
    ∀ b ∈ T, Escape Ext σ (lvl T) b.col := by
  have hTs : T ∈ slices := hW.rsub T hTr
  have hgoodT := hgood T hTs
  have hconnT := hconnS T hTs
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have h0 : 0 ≤ lvl T := by
    obtain ⟨q, hq⟩ := hgoodT.nonempty
    have h1 := habove q (hgoodT.sub q hq)
    have h2 := hTlev q hq
    omega
  have hopenT : ∀ r ∈ T, openCol σ (lvl T) r.col := by
    intro r hr
    have h := openCol_of_unbuilt hW.inv.gateSound (hgoodT.sub r hr)
      (by rw [hTlev r hr]; exact h0) (hTun r hr)
    rwa [hTlev r hr] at h
  obtain ⟨p, hp⟩ := hrkP T hTs
  obtain ⟨q, hqT, hescq⟩ := peel_enter hW.inv.gateSound hW.builtSub hext h0 hgoodT.sub
    hTlev hTun hp (peelSoundBlk_reach_erased hW.psound hTr hTlev hp)
  exact fun b hb => escape_along hopenT (hconnT q hqT b hb) hescq

/-- **The widened menu's retained arm is vacuous.** A retained-altitude item is triggered
by begun work strictly above the placement (`heldAbove`), and a begun pending slice is
LIVE (`BraidSched.unsuspended_of_begun`: its gates were settled before its first block,
and sealing, peel loss and freezing are all impossible for it) with an unbuilt cell
(`pend`). The dominance datum `MenuE`'s retained arm carries therefore puts it at or
below the placement — contradicting the trigger. So the arm the menu offers is always
the ordinary one, and the menu's guard is a theorem rather than a filter condition.

This says nothing about `RetainedBlockConforming` itself: Java really does place at a
retained altitude (9,330 of 92,067 corpus traces), and `BraidSchedE.any_retained_safe`
covers those. What is empty is the retained arm *of the menu-existence statement*, which
carries dominance; the trace side's retained items do not. -/
theorem retained_menu_arm_absurd {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)}
    {A' certY : ℤ} {σ : State} {T : Finset Pos} {b : Pos}
    (hWd : BraidSched Ext schematic slices remaining ∅ A' A' σ)
    (hc : RetainedBlockConforming Ext schematic slices remaining remaining' ∅ A'
      certY σ T b)
    (hdom : ∀ U ∈ remaining, Unsuspended Ext schematic slices remaining σ U →
      (∃ v ∈ U, v ∉ σ.built) → lvl U ≤ b.y) :
    False := by
  obtain ⟨C, hCr, -, hCbeg, hClvl⟩ := hc.heldAbove
  exact absurd (hdom C hCr (hWd.unsuspended_of_begun hCr hCbeg) (hWd.pend C hCr)) (by omega)

/-! ## The widened menu

`MenuE` is the conclusion shape the progress chain produces. Its first arm is the
ordinary braid item at an EXISTENTIAL certified plane — `BraidConforming.guard`
(`Braid.lean:4862`) concludes at the ITEM'S OWN `certY`, with `certLe : b.y + 1 ≤ certY` a
lower bound only, and the menu's ordinary arm quantifies that plane existentially,
so this arm is a menu item on the nose. The second arm is the retained-altitude block item
(`RetainedBlockConforming`, `Braid.lean:6550`) packaged WITH a diagonal class at its own
retained anchor, which is exactly what its step theorem consumes
(`BraidSched.stepBlockRetained`, `Braid.lean:7487`). The retained arm is deliberately
window-free (`∅`) and anchor-existential: it is produced only by the re-anchored dispatch,
where the window is empty and the anchor is the live top. -/

/-- **The widened menu.** An ordinary item at its own certified plane, or a
retained-altitude block item carried with the diagonal class at its retained anchor.

The ordinary arm additionally records ONE provable emission fact: either the item's
certified plane is the landing perch itself (the flat serves), or the pick dominates
every live slice (the top serves — `MenuE`'s second disjunct, written inline there,
which is the dispatch's own context). The datum
costs every emitter nothing and is what lets the landing re-establish the class's
`guardTop` field without any per-item guard conjunct: a perch-plane item lands on a
diagonal frame (the field's second disjunct, free), and a top serve's landing guard is
`guard_top_landing` — the landed, cap-free self-justification. -/
abbrev MenuE (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos))
    (W : Finset Pos) (σ : State) : Prop :=
  ∃ T b remaining' certY,
    BraidConforming Ext schematic slices remaining remaining' W certY σ T b ∧
    (certY = b.y + 1 ∨
      ∀ U ∈ remaining, Unsuspended Ext schematic slices remaining σ U →
        (∃ v ∈ U, v ∉ σ.built) → lvl U ≤ b.y)

/-- The literal state at which Java's speculative descent filter judges a block item:
the block has landed, persistent scaffolding is unchanged, and the player is forced onto
the fresh perch. -/
abbrev landingState (σ : State) (b : Pos) : State :=
  ⟨insert b σ.built, σ.scaf, b.up⟩

/-- The semantic content of Java's `imagineDescentThreat`: after the candidate lands,
the highest live work still has a direct or certified-return route.  This is deliberately
a predicate of the literal successor world, not a transport claim about paths in `σ`. -/
abbrev LandingGuard (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining' : List (Finset Pos)) (σ : State) (b : Pos) : Prop :=
  GuardTop Ext schematic slices remaining' (landingState σ b)

/-- **One item of the actual strategy.** There are exactly the two block tiers Java's
router writes: an ordinary braid item, or a retained-altitude item at the maintained
anchor.  A non-flat ordinary item and every retained item carry the literal post-landing
no-strand guard.  A flat ordinary item may use its static diagonal-frame proof instead;
Java still checks it dynamically, so accepted Java choices satisfy the stronger side.

This is deliberately a `Prop`, not a chooser.  It is broad enough to preserve Java's
arbitrary-ish ordering, but every inhabitant has exactly the evidence consumed by one of
`step_any`, `step_guarded`, or `step_retained_guarded`. -/
def StrategyItem (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining remaining' : List (Finset Pos))
    (W : Finset Pos) (atop certY : ℤ) (σ : State) (T : Finset Pos) (b : Pos) : Prop :=
  (BraidConforming Ext schematic slices remaining remaining' W certY σ T b ∧
      (certY = b.y + 1 ∨ LandingGuard Ext schematic slices remaining' σ b)) ∨
    (RetainedBlockConforming Ext schematic slices remaining remaining' W atop certY σ T b ∧
      LandingGuard Ext schematic slices remaining' σ b)

/-- **The actual strategy menu.** Some guarded two-tier `StrategyItem` is available at
the current scheduler state.  Progress constructs an ordinary inhabitant; the retained
arm is nevertheless real and is the arm Java uses when it reaches below a maintained
anchor. -/
abbrev MenuG (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos))
    (W : Finset Pos) (atop : ℤ) (σ : State) : Prop :=
  ∃ T b remaining' certY,
    StrategyItem Ext schematic slices remaining remaining' W atop certY σ T b

/-! ## The min-level serve: selection, route, and the asymmetric item

The no-perch dispatcher serves the MINIMUM pending level. Three facts make the selection
free there: the gate boxes and pillar boxes of a min-level slice reach only rows strictly
below the minimum, all built (`min_not_waiting`, and the slice's own `Gates`); a seal's
witness gate cell lies inside a pending blocker strictly below the slice
(`min_not_sealed`); and a freeze bottoms out by level (`bottom_thaw`). What is NOT free
is `Held`: min-level slices can hold each other through their shared band, and the pick
must be the band's maximal rank (`exists_min_max_rank` — every charge in the only band a
min-level slice is peel-ranked in is another min-level slice's own reach charge, capped
by the pick; the leave-band charge form would need a slice a level below the minimum).
The pick's ROUTE is the loop-top invariant's own witness (`BraidSchedE.access`), executed
by `access_place`. -/

/-- **A minimum-level slice is never waiting.** Its fits' pillar cells sit at or one
below its own level, their gate boxes one further down — all strictly below the minimum
pending level, hence built. -/
theorem min_not_waiting {schematic : Finset Pos} {σ : State} {T : Finset Pos} {L : ℤ}
    (hbelow : ∀ q ∈ schematic, q.y < L → q ∈ σ.built)
    (hTlev : ∀ q ∈ T, q.y = L) :
    ¬ Waiting schematic σ (T \ σ.built) := by
  rintro ⟨b, hb, sh, hfit, c, hc, q, hq, hgq, hqnb⟩
  have hpb := cells_mem_pillarBox hfit.hdir hc
  have hby := hTlev b (Finset.mem_sdiff.mp hb).1
  have hcy : c.y = b.y ∨ c.y = b.y - 1 := by
    rcases hpb with rfl | ⟨d, hd, hcd | hcd⟩
    · right; simp
    · left; rw [hcd]; simp
    · right; rw [hcd]; simp
  have h1 := scratch_gateBox_y hgq
  exact hqnb (hbelow q hq (by omega))

/-- **A minimum-level slice is never sealed.** A seal's witness gate cell lies strictly
below the slice, inside a pending blocker — below the minimum pending level. -/
theorem min_not_sealed {σ : State} {remaining : List (Finset Pos)} {T : Finset Pos}
    {L : ℤ}
    (hlev : ∀ U ∈ remaining, ∀ q ∈ U, q.y = lvl U)
    (hmin : ∀ U ∈ remaining, L ≤ lvl U)
    (hTlev : ∀ q ∈ T, q.y = L) :
    ¬ SealedOn σ remaining T := by
  rintro ⟨C, hC, -, -, p, hp, q, hq, hgq⟩
  have h1 := scratch_gateBox_y hgq
  have h2 := hTlev p hp
  have h3 := hlev C hC q hq
  have h4 := hmin C hC
  omega

/-- **The max-rank pick at the minimum level is body-eligible.** A min-level slice is
peel-ranked in exactly two bands — its own level `L` (its body's feet row) and `L - 1`
(its body's head row) — and a charge in either is a pending slice with cells at the
band's own row (reach) or one below it (leave). At band `L - 1` both forms pend strictly
below the minimum; at band `L` the leave form does too, so the only live comparison is
the reach charge of ANOTHER min-level slice, and the maximal pick caps it. -/
theorem exists_min_max_rank {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)}
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hrs : ∀ S ∈ remaining, S ∈ slices)
    {Tm : Finset Pos} (hTm : Tm ∈ remaining)
    (hmin : ∀ U ∈ remaining, lvl Tm ≤ lvl U) :
    ∃ T ∈ remaining, lvl T = lvl Tm ∧
      PeelEligibleB Ext schematic slices remaining T := by
  classical
  have hch : ∀ U : Finset Pos, ∃ dd : ℕ,
      (∃ d', HasPeel Ext schematic slices (lvl Tm) U d') →
      HasPeel Ext schematic slices (lvl Tm) U dd := by
    intro U
    by_cases h : ∃ d', HasPeel Ext schematic slices (lvl Tm) U d'
    · obtain ⟨d', hd'⟩ := h
      exact ⟨d', fun _ => hd'⟩
    · exact ⟨0, fun hc => absurd hc h⟩
  choose rank hrank using hch
  obtain ⟨M, hM, hML, hMmax⟩ := exists_max_measure (P := fun U => lvl U = lvl Tm) rank
    remaining ⟨Tm, hTm, rfl⟩
  refine ⟨M, hM, hML, ?_⟩
  intro y r hrM U hU hUM d hch'
  have hMlev : ∀ q ∈ M, q.y = lvl Tm := by
    intro q hq
    have h1 := (hgood M (hrs M hM)).lvl_lev q hq
    omega
  obtain ⟨cc, cc', -, -, ss, hssM, -, hssy⟩ := hrM.1
  have hss := hMlev ss hssM
  obtain ⟨u, hu⟩ := (hgood U (hrs U hU)).nonempty
  have huy := (hgood U (hrs U hU)).lvl_lev u hu
  have hUmin := hmin U hU
  rcases hch' with ⟨hUlev, hUr⟩ | ⟨hUlev, -⟩
  · -- the reach charge: the charging slice sits at the band's own row, so at band
    -- `L - 1` it would pend below the minimum; at band `L` the pick caps its rank
    have h1 := hUlev u hu
    have hy : y = lvl Tm := by omega
    subst hy
    have h2 : rank U = d := HasPeel.unique (hrank U ⟨d, hUr⟩) hUr
    have h3 : rank M = r := HasPeel.unique (hrank M ⟨r, hrM⟩) hrM
    have h4 : rank U ≤ rank M := hMmax U hU (by omega)
    omega
  · -- the leave charge pends a full level below the band — below the minimum
    have h1 := hUlev u hu
    omega

/-- **The asymmetric routed serve.** A routed block of a LIVE (unsuspended), eligible
pick is a menu item at the plane `certY := A`, ordinary or retained by the begun-above
split. The pick is NOT assumed minimal: everything minimality used to buy is an explicit
premise — the pick's own `Unsuspended` bundle (`hlive`: gates, and the four suspension
refutations; the freeze's dangered-ring case closes against `¬ Held` by
`dangerHold_held`, with no level comparison at all) and the pick-free reserve witness
(`hsepT`: every dangered ring keeps an untouched reserve OUTSIDE the pick, or its own
wake — the RU probe: `ReserveUntouched` is exact in Java, 541,313/0, and a sole unbegun
owner is never the live pick, `soleUnlocked = 0/258,923`). `progress_park_noperch_top` below
instantiates both from minimality, byte-preserving the old callers; the guard's top pick
instantiates `hlive` from `GuardTop`'s own conjunct, and its `hsepT` discharge is the
open item of the swap (REV 5.5). The plane asymmetry (`b.y + 2 ≤ A`) is what pays for
every field — and it is free at every consumer, because a diagonal class's anchor
inflates without limit (`BraidSched.reanchor` at any covering plane), so the dispatcher
simply raises `A` onto `max A (lvl T + 2)` before serving:

* `guard` delivers every pre-unsuspended ready slice by FIT TRANSPORT — its own clean
  `Serviceable` fit survives the insert (`Serviceable.mono`) and re-reads as `WalkReach`
  at `A` (`walkReach_of_serviceable` at the landing state), which covers begun and
  untouched work alike by `hbeg`/`hunb`;
* the certificates' population arms carry a LEVEL VALVE (`lvl T' ≤ atop + 1`, and the
  serve's `atop` is at worst `b.y + 1`): a slice suspended before the placement and
  unsuspended after it moved because of `b`, and every such move is within two planes —
  a waiting flip pins by `born_support_gated`, freshly completed gates by
  `gates_insert_level`, a seal, hold or thaw whose witness was the served slice itself
  by the witness's own row arithmetic — while the standing arm is vacuous with nothing
  scaffolded;
* `wake` has no valve, so its two genuinely woken families are DELIVERED: the last-holder
  revival at or below the landing plane re-fits on the ground (`harm1`), and the
  head-row revival is the gap-seeded endgame serve raised onto `A`
  (`gap_seed_endgame_serve`, `DeliveredB.raise`);
* a completion's `unseals` serves the freshly unsealed slice from the fresh shape over
  its just-completed gates (`shape_exists`), ground-form because a lateral support at its
  level would make it begun against `not_begun_of_sealedOn`;
* the reservation rides the pick-free reserve premise, the entry seal is the pick's own
  `¬ SealedOn` unfolded, and the freeze's dangered-ring case is `dangerHold_held`
  against the pick's `¬ Held`. -/
theorem braid_route_serve {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {A : ℤ} {σ : State}
    {T : Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining ∅ A A σ)
    (hbeg : ∀ U ∈ remaining, Begun σ U → lvl U + 1 ≤ A)
    (hunb : ∀ U ∈ remaining, ¬ Begun σ U → Unsuspended Ext schematic slices remaining σ U →
      lvl U ≤ A)
    (hT : T ∈ remaining)
    (hlive : Unsuspended Ext schematic slices remaining σ T)
    (hsepT : ∀ R ∈ remaining, DangerHold Ext schematic slices remaining R →
      (∃ bR ∈ R, ∃ cP, inPlus bR cP ∧ cP.down ∈ schematic ∧ cP.down ∉ σ.built ∧
        ∃ E ∈ remaining, E ≠ T ∧ cP.down ∈ E ∧ ¬ Begun σ E) ∨
      GapSeeded Ext schematic slices R)
    (hdeepA : lvl T + 2 ≤ A)
    (htopT : ∀ U ∈ remaining, Unsuspended Ext schematic slices remaining σ U →
      (∃ v ∈ U, v ∉ σ.built) → lvl U ≤ lvl T)
    (helig : PeelEligibleB Ext schematic slices remaining T)
    (hroute : ∃ b ∈ T, b ∉ σ.built ∧ PlacedRun Ext schematic σ b) :
    MenuE Ext schematic slices remaining ∅ σ := by
  classical
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTsub : ∀ q ∈ T, q ∈ schematic := hgoodT.sub
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have hconnT : SliceConn T := hconnS T hTs
  have h0T : 0 ≤ lvl T := by
    obtain ⟨p, hp⟩ := hgoodT.nonempty
    have h1 := habove p (hTsub p hp)
    have h2 := hTlev p hp
    omega
  have hlevAll : ∀ U ∈ remaining, ∀ p ∈ U, p.y = lvl U :=
    fun U hU => (hgood U (hW.rsub U hU)).lvl_lev
  have hgT : Gates schematic σ.built T := hlive.1
  have hnfT : ¬ Frozen Ext schematic slices remaining σ.built T := hlive.2.2.2.2
  -- the entry block and its run
  obtain ⟨b, hbT, hbnb, hroute⟩ := hroute
  have hby : b.y = lvl T := hTlev b hbT
  have hbschem : b ∈ schematic := hTsub b hbT
  have hbSub' : insert b σ.built ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbschem, hW.builtSub⟩
  have hdisjT : ∀ T' ∈ remaining, T' ≠ T → b ∉ T' := fun T' hT' hne' =>
    Finset.disjoint_left.mp (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hbT
  -- the fresh corridor over the served slice, at the landing state
  obtain ⟨dX', hdX'⟩ := hrkL T hTs
  have htopsT : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built :=
    fun p hp hpb => hW.opensTops T hT ⟨p, hp, hpb⟩ p hp hpb
  have hcorrb : Escape Ext σ (lvl T + 1) b.col :=
    frontier_corridor hW.builtSub hext hW.inv h0T hW.psound hT hTsub hTlev hconnT htopsT
      hdX' b hbT
  have hescw : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1) b.col := by
    refine escape_mono_built_below ?_ hcorrb
    intro p hp hpn
    rcases Finset.mem_insert.mp hp with rfl | hp
    · omega
    · exact absurd hp hpn
  -- the pre-unsuspended fit, transported to the landing and re-read at the live top
  have hsv : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      Serviceable schematic σ (T' \ σ.built) := by
    intro T' hT' hg hnw hns
    rcases hW.deliv T' hT' hg with hd | hw | hs | ⟨-, hsvc⟩ | ⟨hne', -⟩
    · exact hd.serviceable
    · exact absurd hw hnw
    · exact absurd hs hns
    · exact hsvc
    · exact absurd hne' hflat
  have hwrA : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      WalkReach schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T' \ insert b σ.built) A := by
    intro T' hT' hne' hg' hnw' hns' hnh' hnf'
    have hbT'q : b ∉ T' := hdisjT T' hT' hne'
    have hserv' : Serviceable schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T' \ insert b σ.built) := by
      rw [sdiff_insert_of_notMem hbT'q]
      exact (hsv T' hT' hg' hnw' hns').mono (Finset.subset_insert _ _) rfl hbSub'
    exact walkReach_of_serviceable (σ := ⟨insert b σ.built, σ.scaf, b.up⟩)
      habove hbSub' hscaf (hgood T' (hW.rsub T' hT'))
      (fun hbg => hbeg T' hT' (by
        obtain ⟨q, hq, hqb⟩ := hbg
        rcases Finset.mem_insert.mp hqb with rfl | h
        · exact absurd hq hbT'q
        · exact ⟨q, hq, h⟩))
      (fun hnbg => hunb T' hT' (fun hbg => hnbg (hbg.mono (Finset.subset_insert _ _)))
        ⟨hg', Or.inl hnw', hns', hnh', hnf'⟩)
      hserv'
  have hguard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ∀ P' : Finset Pos,
        DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) A P'
          (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hns' hnh' hnf' P'
    have hwr := hwrA T' hT' hne' (Gates.toPlain hg') hnw' hns' hnh' hnf'
    rw [sdiff_insert_of_notMem (hdisjT T' hT' hne')] at hwr
    exact Or.inl hwr
  -- the served slice's own continuation, while it stays open
  have hcontWR : (T \ insert b σ.built).Nonempty →
      WalkReach schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T \ insert b σ.built) A := by
    rintro ⟨w', hw'⟩
    obtain ⟨hw'T, hw'nb'⟩ := Finset.mem_sdiff.mp hw'
    obtain ⟨q₂, hq₂P, d₂, hd₂, hq₂dX, hq₂dP⟩ := frontier_edge hconnT
      Finset.inter_subset_left
      (Finset.mem_inter.mpr ⟨hbT, Finset.mem_insert_self _ _⟩) hw'T
      (fun h => hw'nb' (Finset.mem_inter.mp h).2)
    obtain ⟨hq₂X, hq₂b⟩ := Finset.mem_inter.mp hq₂P
    obtain ⟨d₃, hd₃, hrev₃⟩ := dirs_neg hd₂
    refine ⟨q₂.side d₂, ?_, .lateral d₃,
      ⟨hd₃, ?_, fun c hc => by simp [Shape.cells] at hc, trivial⟩,
      fun c hc => by simp [Shape.cells] at hc, ?_⟩
    · refine Finset.mem_sdiff.mpr ⟨hq₂dX, ?_⟩
      intro h
      exact hq₂dP (Finset.mem_inter.mpr ⟨hq₂dX, h⟩)
    · rw [show (Shape.lateral d₃).support (q₂.side d₂) = (q₂.side d₂).side d₃ from rfl,
        hrev₃ q₂]
      exact Or.inr (Or.inl hq₂b)
    · rw [show approachY (.lateral d₃) (q₂.side d₂) = (q₂.side d₂).y + 1 from rfl]
      have h1 := hTlev _ hq₂dX
      simp only [Pos.side_y] at h1 ⊢
      omega
  have hcont : ∀ w' ∈ T, w' ∉ σ.built → w' ≠ b →
      ∀ P' : Finset Pos,
        DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) A P'
          (T \ insert b σ.built) := by
    intro w' hw'T hw'nb hw'ne P'
    refine Or.inl (hcontWR ⟨w', Finset.mem_sdiff.mpr ⟨hw'T, ?_⟩⟩)
    intro h
    rcases Finset.mem_insert.mp h with h1 | h2
    · exact hw'ne h1
    · exact hw'nb h2
  -- the woken population, bounded to two planes over the entry or delivered at the top
  have hpop : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ remaining) →
      (∀ U ∈ remaining, U ≠ T → U ∈ rem') →
      ∀ T' ∈ remaining, T' ≠ T →
      Gates schematic (insert b σ.built) T' →
      ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State) rem' T' →
      ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T' \ insert b σ.built) →
      ¬ Held Ext schematic slices rem' T' →
      ¬ Frozen Ext schematic slices rem' (insert b σ.built) T' →
      WalkReach schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T' \ insert b σ.built) A ∨ lvl T' ≤ b.y + 2 := by
    intro rem' hsub' hmem' T' hT' hne' hg' hnsl' hnw' hnh' hnf'
    have hbT'q : b ∉ T' := hdisjT T' hT' hne'
    by_cases hH : Held Ext schematic slices remaining T'
    · obtain ⟨y, r, hr, U, hU, hUT', dch, hch, hrd⟩ := hH
      by_cases hUeq : U = T
      · subst hUeq
        right
        obtain ⟨cc, cc', -, -, ss, hssT', -, hssy⟩ := hr.1
        have h2 := hlevAll T' hT' ss hssT'
        rcases hch with ⟨hUlev, -⟩ | ⟨hUlev, -⟩
        · have h1 := hUlev b hbT
          omega
        · have h1 := hUlev b hbT
          omega
      · exact absurd ⟨y, r, hr, U, hmem' U hU hUeq, hUT', dch, hch, hrd⟩ hnh'
    by_cases hS : SealedOn σ remaining T'
    · obtain ⟨C, hC, hCne, hbegC, p, hp, q, hq, hgq⟩ := hS
      by_cases hCT : C = T
      · subst hCT
        right
        have h1 := scratch_gateBox_y hgq
        have h2 := hTlev q hq
        have h3 := hlevAll T' hT' p hp
        omega
      · exact absurd ⟨C, hmem' C hC hCT, hCne,
          hbegC.mono (Finset.subset_insert _ _), p, hp, q, hq, hgq⟩ hnsl'
    by_cases hF : Frozen Ext schematic slices remaining σ.built T'
    · obtain ⟨hunbF, R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hF
      obtain ⟨bR, hbR, cP, hplus, hcs, hcnb, hcT'⟩ := hgex
      have hsyR := reserved_below hbR (hlevAll R hRr) hplus
      have hcy : cP.down.y = lvl T' := hlevAll T' hT' cP.down hcT'
      by_cases hRT : R = T
      · exfalso
        subst hRT
        exact hlive.2.2.2.1 (dangerHold_held hgoodT ⟨U₀, hU₀r, hdrU₀⟩)
      by_cases hU₀T : U₀ = T
      · right
        subst hU₀T
        obtain ⟨rr, dd, -, hXlev, -, -⟩ := hdrU₀
        have h1 := hXlev b hbT
        omega
      · exfalso
        refine hnf' ⟨fun px hpx h => ?_, R, hmem' R hRr hRT, hRT',
          ⟨U₀, hmem' U₀ hU₀r hU₀T, hU₀T', hdrU₀⟩,
          ⟨bR, hbR, cP, hplus, hcs, ?_, hcT'⟩, ?_, hnseed⟩
        · rcases Finset.mem_insert.mp h with rfl | h
          · exact hbT'q hpx
          · exact hunbF px hpx h
        · intro hmem
          rcases Finset.mem_insert.mp hmem with heq | hmem2
          · exact hbT'q (heq ▸ hcT')
          · exact hcnb hmem2
        · intro bR' hbR' cP' hplus' hcs' hcnb'
          rcases hall bR' hbR' cP' hplus' hcs'
              (fun h => hcnb' (Finset.mem_insert_of_mem h)) with
            hT2 | ⟨S2, hS2, hcS2, r2, hrS2, hrB2⟩
          · exact Or.inl hT2
          · exact Or.inr ⟨S2, hS2, hcS2, r2, hrS2, Finset.mem_insert_of_mem hrB2⟩
    by_cases hgOld : Gates schematic σ.built T'
    · by_cases hWt : Waiting schematic σ (T' \ σ.built)
      · -- the waiting flip: the placement completed the dirty box, so the witness pins
        right
        by_contra hlow
        push Not at hlow
        obtain ⟨bw, hbw, shw, hfitw, cww, hcww, qw, hqw, hgbww, hqwnb⟩ := hWt
        obtain ⟨hbwT, hbwnb⟩ := Finset.mem_sdiff.mp hbw
        have hneww : ∀ p ∈ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built,
            p ∈ σ.built ∨ (p ∈ schematic ∧ ∀ d ∈ dirs, p ≠ bw.side d) := by
          intro p hp
          rcases Finset.mem_insert.mp hp with rfl | h0
          · refine Or.inr ⟨hbschem, fun d hd he => ?_⟩
            exact hbT'q
              ((hgood T' (hW.rsub T' hT')).closed bw hbwT _ hbschem
                (by rw [he]; simp only [Pos.side_y]) ⟨d, hd, he⟩)
          · exact Or.inl h0
        have hfitw' : ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            bw shw := by
          refine ⟨hfitw.hdir, ?_, ?_, hfitw.hbreak.mono_new hneww⟩
          · rcases hfitw.hsupp with h | h | h
            · exact Or.inl h
            · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
            · exact Or.inr (Or.inr h)
          · intro c hc
            have hfree := hfitw.hcells c hc
            refine ⟨?_, hfree.2⟩
            rintro (h | h | h)
            · exact hfree.1 (Or.inl h)
            · rcases Finset.mem_insert.mp h with rfl | h
              · exact hfree.2 hbschem
              · exact hfree.1 (Or.inr (Or.inl h))
            · exact hfree.1 (Or.inr (Or.inr h))
        have hbwnb' : bw ∉ insert b σ.built := by
          intro h
          rcases Finset.mem_insert.mp h with rfl | h
          · exact hbT'q hbwT
          · exact hbwnb h
        have hcleanw' : ∀ c ∈ shw.cells bw, ∀ q ∈ schematic, gateBox c q →
            q ∈ insert b σ.built := by
          intro c hc q hq hgq
          by_contra hqnb'
          exact hnw' ⟨bw, Finset.mem_sdiff.mpr ⟨hbwT, hbwnb'⟩, shw, hfitw', c, hc, q, hq,
            hgq, hqnb'⟩
        have hqww : qw = b := by
          rcases Finset.mem_insert.mp (hcleanw' cww hcww qw hqw hgbww) with h | h
          · exact h
          · exact absurd h hqwnb
        exact born_support_gated hW.inv.gateSound hbschem hbnb (by omega) hfitw'.hsupp
          hcww (hqww ▸ hgbww) (by have := hlevAll T' hT' bw hbwT; omega)
      · exact Or.inl (hwrA T' hT' hne' hgOld hWt hS hH hF)
    · exact Or.inr (gates_insert_level (hlevAll T' hT') hg' hgOld)
  -- the residency certificate, at either anchor and window, populations at the live top
  have hcert : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ remaining) →
      (∀ U ∈ remaining, U ≠ T → U ∈ rem') →
      (T ∈ rem' → (T \ insert b σ.built).Nonempty) →
      ∀ (P' : Finset Pos) (atop' : ℤ), b.y + 1 ≤ atop' →
      ResidentCert Ext schematic slices rem' P' atop' (b.y + 2)
        (⟨insert b σ.built, σ.scaf, b.up⟩ : State) A := by
    intro rem' hsub' hmem' hTfin P' atop' hatop'
    have hpopC : ∀ T' ∈ rem',
        Gates schematic (insert b σ.built) T' →
        ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State) rem' T' →
        ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (T' \ insert b σ.built) →
        ¬ Held Ext schematic slices rem' T' →
        ¬ Frozen Ext schematic slices rem' (insert b σ.built) T' →
        DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) A P'
          (T' \ insert b σ.built) ∨ lvl T' ≤ b.y + 2 := by
      intro T' hT'm hg' hnsl' hnw' hnh' hnf'
      by_cases hne' : T' = T
      · subst hne'
        exact Or.inl (Or.inl (hcontWR (hTfin hT'm)))
      · rcases hpop rem' hsub' hmem' T' (hsub' T' hT'm) hne' hg' hnsl' hnw' hnh' hnf'
          with hwr | hlvl
        · exact Or.inl (Or.inl hwr)
        · exact Or.inr hlvl
    refine ⟨b.up, Move.refl, le_refl _, by simp only [Pos.up_y]; omega, ?_, ?_, ?_, ?_⟩
    · -- the standing arm is vacuous while nothing is scaffolded
      intro T' hT' hg' hns' hnw' hnh' hnf' hsd
      exfalso
      obtain ⟨hh, b', hb', sh', hfit', hcells', hsup', -⟩ := hsd
      have hmem : sh'.support b' ∈ σ.scaf := hsup'
      rw [hscaf] at hmem
      exact absurd hmem (Finset.notMem_empty _)
    · intro T' hT' hg' hns' hnw' hnh' hnf' hngs hpm
      rcases hpopC T' hT' hg' hns' hnw' hnh' hnf' with hD | hlvl
      · exact Or.inl hD
      · exact Or.inr (Or.inr (by omega))
    · intro T' hT' hg' hns' hnw' hnh' hnf' hgs hpm
      rcases hpopC T' hT' hg' hns' hnw' hnh' hnf' with hD | hlvl
      · exact Or.inl hD
      · exact Or.inr (by omega)
    · show Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.up : Pos).y
        (b.up : Pos).col
      rw [Pos.up_col, show (b.up : Pos).y = lvl T + 1 by simp only [Pos.up_y]; omega]
      exact hescw
  -- the wake at a completion: the last holder was the served slice, and the revival
  -- re-lands at the landing plane or rides the gap seed onto the live top
  have hwakeFin : ∀ T' ∈ remaining, T' ≠ T →
      Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      (Held Ext schematic slices remaining T' ∨
        Frozen Ext schematic slices remaining σ.built T') →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert b σ.built) T' →
      ∀ P' : Finset Pos,
        DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) A P'
          (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' P'
    have hbT'q : b ∉ T' := hdisjT T' hT' hne'
    have hT'un : ∀ p ∈ T', p ∉ σ.built := by
      intro p hp hpb
      rcases hHF with hHeld | hFr
      · exact (not_held_iff_elig.mpr (fun y r hr U hU hne dd hch =>
          hW.psound T' (hW.rsub T' hT') ⟨p, hp, hpb⟩ y r hr U hU hne dd hch)) hHeld
      · exact begun_not_frozen ⟨p, hp, hpb⟩ hFr
    have hgoodT' := hgood T' (hW.rsub T' hT')
    have hservT' : Serviceable schematic σ (T' \ σ.built) :=
      hsv T' hT' (Gates.toPlain hg') hnw' hnsl'
    have harm1 : lvl T' ≤ b.y + 1 →
        DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) A P'
          (T' \ σ.built) := by
      intro hle
      obtain ⟨b₀, hb₀, sh₀, hfit₀, hclean₀⟩ := hservT'
      obtain ⟨hb₀T', hb₀nb⟩ := Finset.mem_sdiff.mp hb₀
      have hg₀ : (sh₀.support b₀).y < b₀.y := by
        rcases hfit₀.ground_or_scaf_lateral habove hW.builtSub hb₀T' hgoodT'.sub hT'un
            hgoodT'.closed with hg | hsc
        · exact hg
        · exfalso
          have := hsc.1
          rw [hscaf] at this
          exact absurd this (Finset.notMem_empty _)
      have hnew₀ : ∀ p ∈ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built,
          p ∈ σ.built ∨ (p ∈ schematic ∧ ∀ d ∈ dirs, p ≠ b₀.side d) := by
        intro p hp
        rcases Finset.mem_insert.mp hp with rfl | h0
        · refine Or.inr ⟨hbschem, fun d hd he => ?_⟩
          exact hbT'q
            ((hgood T' (hW.rsub T' hT')).closed b₀ hb₀T' _ hbschem
              (by rw [he]; simp only [Pos.side_y]) ⟨d, hd, he⟩)
        · exact Or.inl h0
      refine Or.inl ⟨b₀, hb₀, sh₀, ⟨hfit₀.hdir, ?_, ?_, hfit₀.hbreak.mono_new hnew₀⟩,
        fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean₀ c hc q hq hgq), ?_⟩
      · rcases hfit₀.hsupp with h | h | h
        · exact Or.inl h
        · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
        · exact Or.inr (Or.inr h)
      · intro c hc
        have hfree := hfit₀.hcells c hc
        refine ⟨?_, hfree.2⟩
        rintro (h | h | h)
        · exact hfree.1 (Or.inl h)
        · rcases Finset.mem_insert.mp h with rfl | h
          · exact hfree.2 hbschem
          · exact hfree.1 (Or.inr (Or.inl h))
        · exact hfree.1 (Or.inr (Or.inr h))
      · rw [approachY_eq_of_ground hg₀]
        have := hgoodT'.lvl_lev b₀ hb₀T'
        omega
    rcases hHF with hHeld | hFr
    · obtain ⟨y, r, hr, U, hU, hUT', dch, hch, hrd⟩ := hHeld
      have hUeq : U = T := by
        by_contra hUX
        exact hnh' ⟨y, r, hr, U, List.mem_filter.mpr ⟨hU, by simpa using hUX⟩, hUT',
          dch, hch, hrd⟩
      rw [hUeq] at hch
      obtain ⟨cc, cc', -, -, ss, hssT', -, hssy⟩ := hr.1
      have hlvlss : ss.y = lvl T' := hgoodT'.lvl_lev ss hssT'
      rcases hch with ⟨hUlev, -⟩ | ⟨hUlev, hlr⟩
      · have h1 := hUlev b hbT
        exact harm1 (by omega)
      · have h1 := hUlev b hbT
        rcases hssy with hss | hss
        · exact harm1 (by omega)
        · -- the head-row revival: the ring rides its own gap seed onto the live top
          have hdangerT' : DangerHold Ext schematic slices remaining T' := by
            refine ⟨T, hT, r, dch, ?_, ?_, ?_, hrd⟩
            · rw [show lvl T' - 1 = y by omega]
              exact hr
            · intro q₂ hq₂
              have := hTlev q₂ hq₂
              omega
            · rw [show lvl T' - 1 = y by omega]
              exact hlr
          have hseed : GapSeeded Ext schematic slices T' := by
            rcases ReserveUntouched.reserved hW.sep T' hT' hdangerT' with
              ⟨bR, hbR, cP, hplus, hcs, hsnb⟩ | hseed
            · exact absurd (hg'.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩) hsnb
            · exact hseed
          obtain ⟨r₀, hp₀, x, hxT', c, hplusc, hflood₀, hcdn, hcddn⟩ := hseed
          rw [show lvl T' - 1 = y by omega] at hp₀ hflood₀
          have hr₀ := HasPeel.unique hp₀ hr
          rw [show y = lvl T + 1 by omega] at hlr
          have hdch := HasLeaveRank.unique hlr hdX'
          have hEw : ∀ pe ∈ erasedUpTo Ext schematic slices (lvl T + 1) dX',
              pe ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built := by
            intro pe hpe
            obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hpe
            have hSX : S' ≠ T := by
              rintro rfl
              obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
              have := hTlev q₂ hq₂
              omega
            intro hpb
            rcases Finset.mem_insert.mp hpb with rfl | hpb
            · exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hbT
            · have hch2 : Charges Ext schematic slices (lvl T + 1) T dX' :=
                Or.inr ⟨fun q₂ hq₂ => by have := hTlev q₂ hq₂; omega, hdX'⟩
              have := hW.psound S' hS's ⟨pe, hpS', hpb⟩ (lvl T + 1) p' hpeel' T hT
                (fun h => hSX h.symm) dX' hch2
              omega
          have hescwc : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
              (lvl T + 1) c.col := by
            have hfl' := hflood₀.mono (erasedUpTo_mono (show r₀ + 1 ≤ dX' by omega))
            rw [show y = lvl T + 1 by omega] at hfl'
            exact hfl'.escape (by omega) hbSub' hEw hext
          have hcontb : ContB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
              (b.y + 1) ∅ (T' \ σ.built) :=
            gap_seed_endgame_serve habove hext hW.builtSub (by omega) hbschem hgoodT' hxT'
              hplusc hcdn hcddn (by omega) (Gates.toPlain hg') hnw'
              (fun hx => absurd hx.1 hflat) hT'un
              (by rw [show b.y + 1 = lvl T + 1 by omega]; exact hescwc)
          exact DeliveredB.raise (fun q hq => absurd hq (Finset.notMem_empty q))
            (by omega) (Or.inr (Or.inl hcontb))
    · obtain ⟨-, R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hFr
      have hT'un' : ∀ p ∈ T', p ∉ insert b σ.built := by
        intro p hp h
        rcases Finset.mem_insert.mp h with rfl | h
        · exact hbT'q hp
        · exact hT'un p hp h
      have hU₀X : U₀ = T := by
        by_contra hU₀X
        refine hnf' ⟨hT'un', R, ?_, hRT', ⟨U₀,
          List.mem_filter.mpr ⟨hU₀r, by simpa using hU₀X⟩,
          hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
        · have hRX : R ≠ T := by
            rintro rfl
            obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
            exact hsnb (hgT.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          exact List.mem_filter.mpr ⟨hRr, by simpa using hRX⟩
        · obtain ⟨bR, hbR, cP, hplus, hcs, -, hsT'⟩ := hgex
          exact ⟨bR, hbR, cP, hplus, hcs, hT'un' cP.down hsT', hsT'⟩
        · intro bR hbR cP hplus hcs hsnb'
          rcases hall bR hbR cP hplus hcs
              (fun h1 => hsnb' (Finset.mem_insert_of_mem h1)) with
            hT2 | ⟨S2, hS2, hcS2, r2, hrS2, hrB2⟩
          · exact Or.inl hT2
          · exact Or.inr ⟨S2, hS2, hcS2, r2, hrS2, Finset.mem_insert_of_mem hrB2⟩
      obtain ⟨rR, dR, -, hXlev₂, -, -⟩ := hU₀X ▸ hdrU₀
      have h1 := hXlev₂ b hbT
      obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩ := hgex
      have hsy := reserved_below hbR (hlevAll R hRr) hplus
      have h3 : cP.down.y = lvl T' := hgoodT'.lvl_lev cP.down hsT'
      exact harm1 (by omega)
  -- a completion's unseal: the freshly unsealed slice re-fits over its completed gates
  have hunsealsFin : ∀ T' ∈ remaining, T' ≠ T → SealedOn σ remaining T' →
      ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (remaining.filter (· ≠ T)) T' →
      Gates schematic (insert b σ.built) T' →
      ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T' \ insert b σ.built) →
      ∀ P' : Finset Pos,
        DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) A P'
          (T' \ σ.built) := by
    intro T' hT' hne' hSeal hSeal' hg' hnw' P'
    obtain ⟨C, hC, hCne, hbegC, p, hp, q, hq, hgq⟩ := hSeal
    have hCT : C = T := by
      by_contra hCT
      exact hSeal' ⟨C, List.mem_filter.mpr ⟨hC, by simpa using hCT⟩, hCne,
        hbegC.mono (Finset.subset_insert _ _), p, hp, q, hq, hgq⟩
    have hgoodT' := hgood T' (hW.rsub T' hT')
    have hT'nb : ¬ Begun σ T' :=
      hW.not_begun_of_sealedOn hT' ⟨C, hC, hCne, hbegC, p, hp, q, hq, hgq⟩
    have hT'un : ∀ r' ∈ T', r' ∉ σ.built := fun r' hr' hb' => hT'nb ⟨r', hr', hb'⟩
    have hbT'q : b ∉ T' := hdisjT T' hT' hne'
    have hlvlo : b.y + 1 ≤ lvl T' ∧ lvl T' ≤ b.y + 2 := by
      have h1 := scratch_gateBox_y hgq
      have h2 := hTlev q (hCT ▸ hq)
      have h3 := hgoodT'.lvl_lev p hp
      omega
    have hseed : ∃ b₃ ∈ T', ∃ q₃, gateBox b₃ q₃ ∧
        (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid q₃ := by
      obtain ⟨b₃, hb₃, q₃, hgq₃, hor⟩ := hgoodT'.seeded
      refine ⟨b₃, hb₃, q₃, hgq₃, ?_⟩
      rcases hor with h | h
      · exact Or.inl h
      · exact Or.inr (Or.inl (hg'.1 b₃ hb₃ q₃ h hgq₃))
    obtain ⟨b₃, hb₃, sh₃, hfit₃⟩ :=
      shape_exists schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) T' hg'.1
        hgoodT'.closed hseed
    have hb₃nb : b₃ ∉ σ.built := hT'un b₃ hb₃
    have hb₃nb' : b₃ ∉ insert b σ.built := by
      intro h
      rcases Finset.mem_insert.mp h with rfl | h
      · exact hbT'q hb₃
      · exact hb₃nb h
    by_cases hcl : ∀ c ∈ sh₃.cells b₃, ∀ q' ∈ schematic, gateBox c q' →
        q' ∈ insert b σ.built
    · have hnl : ∀ d, sh₃ ≠ Shape.lateral d := by
        rintro d rfl
        have hb₃y := hgoodT'.lvl_lev b₃ hb₃
        have hyy : (b₃.side d).y = b₃.y := Pos.side_y b₃ d
        have hsupp' : (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid (b₃.side d) :=
          hfit₃.hsupp
        rcases hsupp' with h | h | h
        · have h0 := habove b₃ (hgoodT'.sub b₃ hb₃)
          omega
        · rcases Finset.mem_insert.mp h with heq | h2
          · have := congrArg Pos.y heq
            omega
          · have hside : b₃.side d ∈ T' := hgoodT'.closed b₃ hb₃ _ (hW.builtSub h2)
              hyy ⟨d, hfit₃.hdir, rfl⟩
            exact hT'nb ⟨_, hside, h2⟩
        · have h' : b₃.side d ∈ σ.scaf := h
          rw [hscaf] at h'
          exact absurd h' (Finset.notMem_empty _)
      refine Or.inl ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb⟩, sh₃, hfit₃, hcl, ?_⟩
      have hb₃y := hgoodT'.lvl_lev b₃ hb₃
      cases sh₃ with
      | direct => simp only [approachY_direct]; omega
      | gap => simp only [approachY_gap]; omega
      | lateral d => exact absurd rfl (hnl d)
      | diag1 d => simp only [approachY_diag1]; omega
      | diag2 d => simp only [approachY_diag2]; omega
    · push Not at hcl
      obtain ⟨c, hc, q', hq', hgq', hq'nb⟩ := hcl
      exact absurd ⟨b₃, Finset.mem_sdiff.mpr ⟨hb₃, hb₃nb'⟩, sh₃, hfit₃, c, hc, q', hq',
        hgq', hq'nb⟩ hnw'
  -- the reservation at the landing: the reserve premise's witness owner is not the
  -- pick, so the serve touches neither the reserve cell nor the owner's virginity
  have hsep' : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ remaining) →
      (∀ U ∈ remaining, U ≠ T → U ∈ rem') →
      ReserveUntouched Ext schematic slices rem'
        ⟨insert b σ.built, σ.scaf, b.up⟩ := by
    intro rem' hsub' hmem' R hRr hd
    obtain ⟨U, hU, hdr⟩ := hd
    have hd₀ : DangerHold Ext schematic slices remaining R := ⟨U, hsub' U hU, hdr⟩
    rcases hsepT R (hsub' R hRr) hd₀ with
      ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hET, hsE, hEun⟩ | hseed
    · have hbE : b ∉ E :=
        Finset.disjoint_left.mp (hW.rdisj.forall hT hE (fun h => hET h.symm)) hbT
      refine Or.inl ⟨bR, hbR, cP, hplus, hcs, ?_, E, hmem' E hE hET, hsE, ?_⟩
      · intro h
        rcases Finset.mem_insert.mp h with heq | h2
        · exact hbE (heq ▸ hsE)
        · exact hsnb h2
      · rintro ⟨p, hpE, hpb⟩
        rcases Finset.mem_insert.mp hpb with rfl | hpb2
        · exact hbE hpE
        · exact hEun ⟨p, hpE, hpb2⟩
    · exact Or.inr hseed
  -- the entry seal: the pick's own unsuspension, unfolded — a begun blocker's gate cell
  -- in the pick's box would be a SealedOn witness
  have hseal : ¬ Begun σ T → ∀ C ∈ remaining, C ≠ T → Begun σ C →
      (∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q) ∧
      (∀ q ∈ C, q.down ∉ T ∧ q.down.down ∉ T) := by
    intro _ C hC hne hbegC
    constructor
    · intro p hp q hq hgq
      exact hlive.2.2.1 ⟨C, hC, hne, hbegC, p, hp, q, hq, hgq⟩
    · intro q hq
      constructor
      · intro h
        exact hW.javaGatesInv C (hW.rsub C hC) hbegC T hT (fun e => hne e.symm) q hq
          q.down h (gateBox_down q)
      · intro h
        exact hW.javaGatesInv C (hW.rsub C hC) hbegC T hT (fun e => hne e.symm) q hq
          q.down.down h (gateBox_downDown q)
  have hgates : Gates schematic σ.built T := hgT
  have hcertLe : b.y + 1 ≤ A := by omega
  -- the split: something begun strictly above the landing takes the retained arm
  by_cases hfin : (T \ insert b σ.built).Nonempty
  · by_cases habv : ∃ C ∈ remaining, C ≠ T ∧ Begun σ C ∧ b.y < lvl C
    · -- vacuous: the trigger is begun work strictly above the landing, but a begun pending
      -- slice is LIVE (`unsuspended_of_begun`) and so `htopT` caps it at `lvl T = b.y`
      exfalso
      obtain ⟨C, hCr, -, hCbeg, hClvl⟩ := habv
      have := htopT C hCr (hW.unsuspended_of_begun hCr hCbeg) (hW.pend C hCr)
      omega
    · push Not at habv
      refine ⟨T, b, remaining, A,
        ⟨hT, hbT, hbnb, hgates, helig, Or.inl ⟨hfin, rfl⟩,
          hsep' remaining (fun U hU => hU) (fun U hU _ => hU),
          fun C hC hne hbegC => habv C hC hne hbegC, hseal, hnfT,
          Or.inr hroute, hcertLe,
          fun T' hT' hne' hg' hnw' hnsl' hnh' hnf' _ =>
            hguard T' hT' hne' hg' hnw' hnsl' hnh' hnf' (windowStep ∅ b),
          fun w' hw'T hw'nb hw'ne => hcont w' hw'T hw'nb hw'ne (windowStep ∅ b),
          fun T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' _ => by
            exfalso
            rcases hHF with hHeld | hFr
            · exact hnh' hHeld
            · have hwT' : b ∉ T' := fun h =>
                Finset.disjoint_left.mp (hW.rdisj.forall hT' hT hne') h hbT
              exact hnf' (Frozen.insert_of_notMem hwT' hFr),
          fun T' hT' hne' hSeal hSeal' hg' hnw' => by
            exfalso
            obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
            exact hSeal' ⟨C, hC, hCne, hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩,
          hcert remaining (fun U hU => hU) (fun U hU _ => hU) (fun _ => hfin)
            (windowStep ∅ b) (b.y + 1) (le_refl _)⟩,
        Or.inr fun U hU h1 h2 => by have := htopT U hU h1 h2; omega⟩
  · have hfin' : T \ insert b σ.built = ∅ := Finset.not_nonempty_iff_eq_empty.mp hfin
    have hfsub : ∀ U ∈ remaining.filter (· ≠ T), U ∈ remaining :=
      fun U hU => (List.mem_filter.mp hU).1
    have hfmem : ∀ U ∈ remaining, U ≠ T → U ∈ remaining.filter (· ≠ T) :=
      fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩
    have hTfin : T ∈ remaining.filter (· ≠ T) → (T \ insert b σ.built).Nonempty :=
      fun hTf => absurd (List.mem_filter.mp hTf).2 (by simp)
    by_cases habv : ∃ C ∈ remaining, C ≠ T ∧ Begun σ C ∧ b.y < lvl C
    · -- vacuous: the trigger is begun work strictly above the landing, but a begun pending
      -- slice is LIVE (`unsuspended_of_begun`) and so `htopT` caps it at `lvl T = b.y`
      exfalso
      obtain ⟨C, hCr, -, hCbeg, hClvl⟩ := habv
      have := htopT C hCr (hW.unsuspended_of_begun hCr hCbeg) (hW.pend C hCr)
      omega
    · push Not at habv
      refine ⟨T, b, remaining.filter (· ≠ T), A,
        ⟨hT, hbT, hbnb, hgates, helig, Or.inr ⟨hfin', rfl⟩,
          hsep' _ hfsub hfmem,
          fun C hC hne hbegC => habv C hC hne hbegC, hseal, hnfT,
          Or.inr hroute, hcertLe,
          fun T' hT' hne' hg' hnw' hnsl' hnh' hnf' _ =>
            hguard T' hT' hne' hg' hnw' hnsl' hnh' hnf' (windowStep ∅ b),
          fun w' hw'T hw'nb hw'ne => hcont w' hw'T hw'nb hw'ne (windowStep ∅ b),
          fun T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' _ =>
            hwakeFin T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' (windowStep ∅ b),
          fun T' hT' hne' hSeal hSeal' hg' hnw' _ =>
            hunsealsFin T' hT' hne' hSeal hSeal' hg' hnw' (windowStep ∅ b),
          hcert _ hfsub hfmem hTfin (windowStep ∅ b) (b.y + 1) (le_refl _)⟩,
        Or.inr fun U hU h1 h2 => by have := htopT U hU h1 h2; omega⟩

/-- **The no-perch serve: the guard's own top, routed by its own arm.** At a re-anchored
diagonal schedule with the feet strictly below the live work and no reachable perch at
the anchor plane, the serve is the TOP live slice, and everything minimality used to buy
is the guard field's own content: liveness is the field's `Unsuspended` conjunct,
eligibility is `not_held_iff_elig` on its `¬ Held`, the pick-free reserve witness is
`reserve_sep_of_live` (the slice-granular freeze read backwards), and the ROUTE is the
arm itself — `access_place` on the imprintable arm, `handle_place` on the base arm. The
no-live disjunct is refuted outright: the min-level max-rank pick is provably live at
any state with pending work (`min_not_waiting`/`min_not_sealed`/`bottom_thaw`/
`exists_min_max_rank`).

The emitted item carries the top-dominance datum, which is what lets its landing
re-establish the class's `guardTop` field through `guard_top_landing` — the landed,
cap-free self-justification. -/
theorem BraidSchedE.progress_park_noperch_top {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {A : ℤ}
    {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining ∅ A A σ)
    (hguard : GuardTop Ext schematic slices remaining σ)
    (hbeg : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ A)
    (hunb : ∀ T ∈ remaining, ¬ Begun σ T → Unsuspended Ext schematic slices remaining σ T →
      lvl T ≤ A)
    (hne : remaining ≠ []) :
    MenuE Ext schematic slices remaining ∅ σ := by
  classical
  rcases hguard with hnone | ⟨Tg, hTg, hTgun, ⟨v₀, hv₀, hv₀nb⟩, hdom, harm⟩
  · -- no live work is refuted: the min-level max-rank pick is provably live
    exfalso
    obtain ⟨Tm, hTm, hTmmin⟩ := exists_min_lvl remaining hne
    obtain ⟨T, hT, hTL, helig⟩ := exists_min_max_rank hgood hW.rsub hTm hTmmin
    have hTmin : ∀ U ∈ remaining, lvl T ≤ lvl U := fun U hU => hTL ▸ hTmmin U hU
    have hgoodT := hgood T (hW.rsub T hT)
    have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
    have hbelowMin : ∀ q ∈ schematic, q.y < lvl T → q ∈ σ.built := by
      intro q hq hqy
      by_contra hqb
      obtain ⟨U, hU, hqU⟩ := hW.cover q hq hqb
      have h1 := (hgood U (hW.rsub U hU)).lvl_lev q hqU
      have h2 := hTmin U hU
      omega
    have hgT : Gates schematic σ.built T := by
      refine Gates.of_box ?_
      intro p hp q hq hgq
      have h1 := scratch_gateBox_y hgq
      have h2 := hTlev p hp
      exact hbelowMin q hq (by omega)
    obtain ⟨q, hqT, hqnb⟩ := hW.pend T hT
    refine hqnb (hnone T hT ⟨hgT, Or.inl (min_not_waiting hbelowMin hTlev),
      min_not_sealed (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev) hTmin hTlev,
      not_held_iff_elig.mpr helig,
      bottom_thaw hgood hW.rsub hT hTmin⟩ q hqT)
  · -- the guard's top: its arm is the route, its conjuncts the whole premise set
    have hgoodT := hgood Tg (hW.rsub Tg hTg)
    have hbeg' : ∀ C ∈ remaining, Begun σ C → lvl C + 1 ≤ max A (lvl Tg + 2) :=
      fun C hC hbC => le_trans (hbeg C hC hbC) (le_max_left _ _)
    have hunb' : ∀ C ∈ remaining, ¬ Begun σ C →
        Unsuspended Ext schematic slices remaining σ C → lvl C ≤ max A (lvl Tg + 2) :=
      fun C hC hnb hU => le_trans (hunb C hC hnb hU) (le_max_left _ _)
    have hWA : BraidSched Ext schematic slices remaining ∅ (max A (lvl Tg + 2))
        (max A (lvl Tg + 2)) σ :=
      BraidSched.reanchor habove hgood hscaf hbeg' hunb' hW
    have helig : PeelEligibleB Ext schematic slices remaining Tg :=
      not_held_iff_elig.mp hTgun.2.2.2.1
    have hsepT := reserve_sep_of_live hgood hW.rsub hW.sep hW.cover hTg hTgun.2.2.2.2
    have hroute : ∃ b' ∈ Tg, b' ∉ σ.built ∧ PlacedRun Ext schematic σ b' := by
      rcases harm with ⟨w, hwT, hwnb, himpw, hacc⟩ |
        ⟨hnotbeg, b0, hb0T, hb0nb, sh, hfit, hcne, hacc⟩
      · -- the imprintable arm: the invariant's own witness routes it
        have hws : w ∈ schematic := hgoodT.sub w hwT
        have hwin : w ∈ OwedNow Ext schematic slices remaining σ :=
          ⟨Tg, hTg, hwT, hwnb, hTgun, himpw⟩
        have hair : ¬ σ.solid w := by
          rintro (h | h | h)
          · have := habove w hws
            omega
          · exact hwnb h
          · rw [hscaf] at h
            exact absurd h (Finset.notMem_empty _)
        obtain ⟨es, σ', hrun, hb', hf', hs', hshape, hno, hamb⟩ :=
          access_place hW.inv hscaf habove hext
            (fun _ hl => hl)
            hW.feetOK.1 hW.feetOK.2.1 hW.feetOK.2.2 hws hair
            (hTgun.1.box w hwT) hacc
        exact ⟨w, hwT, hwnb, es, σ', hrun, hb', hf', hs', hshape,
          fun h => absurd h hno, fun hpost _ => hamb hpost⟩
      · -- the base arm: the burst on the fitting shape's stance
        have hnw : ¬ Waiting schematic σ (Tg \ σ.built) := by
          rcases hTgun.2.1 with hnw | hbegT
          · exact hnw
          · exact absurd hbegT hnotbeg
        have hbs : b0 ∈ schematic := hgoodT.sub b0 hb0T
        have hair : ¬ σ.solid b0 := by
          rintro (h | h | h)
          · have := habove b0 hbs
            omega
          · exact hb0nb h
          · rw [hscaf] at h
            exact absurd h (Finset.notMem_empty _)
        have hcgate : ∀ c ∈ sh.cells b0, ∀ q ∈ schematic, gateBox c q → q ∈ σ.built := by
          intro c hcx q hq hgq
          by_contra hqb
          exact hnw
            ⟨b0, Finset.mem_sdiff.mpr ⟨hb0T, hb0nb⟩, sh, hfit, c, hcx, q, hq, hgq, hqb⟩
        have hTun : ∀ q ∈ Tg, q ∉ σ.built := fun q hq hqb => hnotbeg ⟨q, hq, hqb⟩
        have h0T : 0 ≤ lvl Tg := by
          rw [← hgoodT.lvl_lev b0 hb0T]
          exact habove b0 hbs
        obtain ⟨dP, hdP⟩ := hrkP Tg (hW.rsub Tg hTg)
        have hlowP : ∀ S' ∈ slices, ∀ p' < dP,
            HasPeel Ext schematic slices (lvl Tg) S' p' →
              ∀ q ∈ S', q ∉ σ.built := by
          intro S' hS' p' hp' hpeel' q hq hqb
          by_cases hST : S' = Tg
          · subst hST
            have := HasPeel.unique hpeel' hdP
            omega
          · have := hW.psound S' hS' ⟨q, hq, hqb⟩ (lvl Tg) p' hpeel' Tg hTg
              (fun h => hST h.symm) dP (Or.inl ⟨hgoodT.lvl_lev, hdP⟩)
            omega
        obtain ⟨qP, hqPT, hescP⟩ := peel_access hW.inv.gateSound hW.builtSub hext h0T
          hgoodT.sub hgoodT.lvl_lev hTun hdP hlowP
        obtain ⟨n, hadjn, hescn⟩ := porch_exists hW.inv.gateSound hext h0T hgoodT.sub
          hgoodT.lvl_lev hTun hqPT ((hconnS Tg (hW.rsub Tg hTg)) qP hqPT b0 hb0T) hescP
        obtain ⟨hpeelb, hpeelside⟩ := peel_porch_band hW.inv habove hW.builtSub
          hgoodT.sub hgoodT.lvl_lev hTun hgoodT.closed hb0T hadjn hescn
        obtain ⟨es, σ', hrun, hb', hf', hs', hshape, hamb⟩ :=
          handle_place hW.inv hscaf habove hext
            (fun _ hl => hl)
            hfit hcne hbs hair (hTgun.1.box b0 hb0T) hcgate
            (SliceFresh.of_closed hb0T hgoodT.sub hgoodT.closed hTun) hacc
        exact ⟨b0, hb0T, hb0nb, es, σ', hrun, hb', hf', hs', hshape,
          fun _ => SliceFresh.of_closed hb0T hgoodT.sub hgoodT.closed hTun,
          fun hpost hpostSide => by
            have hsub : σ.built ⊆ σ'.built := by
              rw [hb']
              exact Finset.subset_insert _ _
            have hbands : EntryAmbientBands Ext σ b0 sh := by
              cases sh with
              | direct =>
                change Escape Ext σ b0.y b0.col
                simpa only [hgoodT.lvl_lev b0 hb0T] using hpeelb
              | lateral d => exact Escape.antitone_built hsub (hpostSide d hfit.hdir)
              | gap =>
                change Escape Ext σ b0.y b0.col
                simpa only [hgoodT.lvl_lev b0 hb0T] using hpeelb
              | diag1 d =>
                exact ⟨by simpa only [hgoodT.lvl_lev b0 hb0T] using
                    hpeelside d hfit.hdir,
                  Escape.antitone_built hsub (hpostSide d hfit.hdir)⟩
              | diag2 d =>
                exact ⟨by simpa only [hgoodT.lvl_lev b0 hb0T] using
                    hpeelside d hfit.hdir,
                  Escape.antitone_built hsub (hpostSide d hfit.hdir)⟩
            exact hamb hbands hpost⟩
    exact braid_route_serve habove hext hgood hconnS hdisj hrkP hrkL hscaf hWA hbeg'
      hunb' hTg hTgun hsepT (le_max_right _ _) hdom helig hroute

/-- **The deep branch at an arbitrary anchor, reduced to the ready set's top.** The
conclusion is the WIDENED menu `MenuE` — the ordinary item at its own certified plane, or
the retained-altitude item with its matching re-anchored class — and the proof is the
re-anchoring above, with no hole of its own.

The anchor is re-based onto `A`, the ready set's own attained delivery top
(`exists_liveTop`, `BraidSched.reanchor`), the window emptied, and the resulting item
carried back to the real window by `BraidConforming.mono_window`. Three cases:

* `A ≤ σ.feet.y` — the player is at or above the whole ready set. Re-base the anchor onto
  the PLAYER (`A := σ.feet.y` covers the ready top a fortiori), and `σ.feet.y = atop`
  holds by construction: `BraidSched.progress`'s own topped arm applies, with no perch,
  no depth and no hole. This is where the manufactured depth of an inflated anchor goes.
* a perch at `A` — `progress_park_of_anchorPerch`.
* neither — `progress_park_noperch_top`, the min-level serve routed by the loop-top
  invariant (`haccess`, which reads neither the anchor nor the window and so survives
  the re-anchoring verbatim).

`hlow` and `hnoperch` are the OLD anchor's data and are not used: after re-anchoring,
both are re-decided at `A`. They are retained in the statement so that this theorem stays
exactly the one `progress_park` dispatches to, and so that the residue's strictly-weaker
relation to it can be read off the two signatures directly. -/
theorem BraidSchedE.progress_park_noperch {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ}
    {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ)
    (hguard : GuardTop Ext schematic slices remaining σ)
    (_hlow : σ.feet.y < atop)
    (_hnoperch : ¬ AnchorPerch Ext schematic slices remaining W atop σ)
    (hne : remaining ≠ []) :
    MenuE Ext schematic slices remaining W σ := by
  classical
  obtain ⟨A, hfl, hbeg, hunb, hatt⟩ := exists_liveTop Ext schematic slices σ remaining hne
  have hWA : BraidSched Ext schematic slices remaining ∅ A A σ :=
    BraidSched.reanchor habove hgood hscaf hbeg hunb hW
  by_cases hfeet : A ≤ σ.feet.y
  · -- the player is at or above the live work: the anchor lands on the PLAYER
    have hfe : A = σ.feet.y := by omega
    obtain ⟨T, b, remaining', hc⟩ := BraidSched.progress habove hext hgood hconnS hdisj
      hrkP hrkL hWA (Or.inl hfe.symm) (cornerServedAt_of_scaf_empty hscaf) hscaf hne
    exact ⟨T, b, remaining', b.y + 1,
      hc.mono_window (Finset.empty_subset W), Or.inl rfl⟩
  · by_cases hperch : AnchorPerch Ext schematic slices remaining ∅ A σ
    · obtain ⟨T, b, remaining', hc⟩ :=
        BraidSchedE.progress_park_of_anchorPerch habove hext hgood hconnS hdisj hrkP hrkL
          hscaf hWA hperch hne
      exact ⟨T, b, remaining', b.y + 1,
        hc.mono_window (Finset.empty_subset W), Or.inl rfl⟩
    · obtain ⟨T, b, remaining', cY, hc, hcd⟩ :=
        BraidSchedE.progress_park_noperch_top habove hext hgood hconnS hdisj hrkP
          hrkL hscaf hWA hguard hbeg hunb hne
      exact ⟨T, b, remaining', cY, hc.mono_window (Finset.empty_subset W), hcd⟩

/-- **The parking half, isolated: the menu is non-empty at a DIAGONAL schedule with the
feet anywhere at or below the anchor.** The plane widening is switched off here — the
schedule is `BraidSched … atop atop σ`, exactly `BraidSched.progress`'s own — and the
only thing widened is the parking premise, from `LegacyParked`'s two admitted altitudes to
the band `ParkedE`.

The feet-AT-anchor branch is proven outright, and it is the whole of `BraidSched.progress`'s
first arm: `LegacyParked.inl` is `σ.feet.y = atop`, and scaffold-freeness discharges the
source theorem's side inputs the way `BraidSched.complete_flat` does at its own call
site — `CornerServedAt` by `cornerServedAt_of_scaf_empty`, and the scaffold-freeness the
theorem itself takes.

**THE STRICTLY-BELOW BRANCH RIDES THE LOOP-TOP INVARIANT.** At `σ.feet.y < atop` the
source theorem has no arm — its serving lemmas read the class's delivery promises at the
player's own plane, and the movement repertoire has no ascent in it (`Walk` is level or
descending, `Rules.lean:161-166`; `Maneuver` adds one terminal drop) — so what carries a
deep perch is Java's own maintained fact, not a new case: `BraidSchedE.access`, the
per-work descent invariant (`Planner.java:288-300`), whose witness at the served block IS
the route (`access_place`). With a perch at the anchor the branch is
`progress_park_of_anchorPerch`; without one, `progress_park_noperch` re-anchors onto the
live work's own top and serves the min-level pick along the invariant
(`progress_park_noperch_top`).

It is an EXISTENTIAL, so no consumer may read anything off the block it names. -/
theorem BraidSchedE.progress_park {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ}
    {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ)
    (hguard : GuardTop Ext schematic slices remaining σ ∨ σ.feet.y = atop)
    (hparked : ParkedE atop σ)
    (hne : remaining ≠ []) :
    MenuE Ext schematic slices remaining W σ := by
  by_cases hft : σ.feet.y = atop
  · obtain ⟨T, b, remaining', hc⟩ := BraidSched.progress habove hext hgood hconnS hdisj
      hrkP hrkL hW (Or.inl hft) (cornerServedAt_of_scaf_empty hscaf) hscaf hne
    exact ⟨T, b, remaining', b.y + 1, hc, Or.inl rfl⟩
  · -- The deep band, split on the ANCHOR rather than on the feet. With a perch at the
    -- anchor the branch is proved outright (`progress_park_of_anchorPerch`); without one
    -- it is `progress_park_noperch`, which re-anchors onto the live work's own top and
    -- serves along the loop-top invariant.
    by_cases hperch : AnchorPerch Ext schematic slices remaining W atop σ
    · obtain ⟨T, b, remaining', hc⟩ :=
        BraidSchedE.progress_park_of_anchorPerch habove hext hgood hconnS hdisj
          hrkP hrkL hscaf hW hperch hne
      exact ⟨T, b, remaining', b.y + 1, hc, Or.inl rfl⟩
    · have hg : GuardTop Ext schematic slices remaining σ := by
        rcases hguard with hg | hf
        · exact hg
        · exact absurd hf hft
      exact BraidSchedE.progress_park_noperch habove hext hgood hconnS hdisj hrkP hrkL
        hscaf hW hg (by have := hparked; change σ.feet.y ≤ atop at this; omega)
        hperch hne

/-- **Menu non-emptiness, in one line.** The three-plane
schedule's plane gap buys back the diagonal at the cost of parking depth
(`BraidSchedE.rebase`), so menu non-emptiness at the widened class is `progress_park` and
nothing more. Both branches of the plane split land on it: at `atop = certY` the base
class IS the diagonal, and at `atop < certY` the anchor moves up onto the delivery plane
with the window emptied, which the item carries back by `BraidConforming.mono_window`.

The conclusion is the widened menu `MenuE`: an ordinary item at ITS OWN certified plane —
the ordinary arm quantifies the certified plane existentially, so every such
item is a menu item on the nose — or the retained-altitude block item with the re-anchored
diagonal class it steps against. Universality over the plane lives in `step_any`, which
consumes an ordinary item at ANY `certY`; the retained arm is consumed by
`BraidSched.stepBlockRetained`, and both consumptions live in `complete`'s induction. -/
theorem BraidSchedE.progress {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ)
    (hparked : ParkedE atop σ)
    (hne : remaining ≠ []) :
    MenuE Ext schematic slices remaining W σ := by
  rcases eq_or_lt_of_le hW.base.certLe with heq | hlt
  · subst heq
    refine BraidSchedE.progress_park habove hext hgood hconnS hdisj hrkP hrkL hscaf
      hW.base ?_ hparked hne
    rcases hW.guardTop with hg | ⟨hf, -⟩
    · exact Or.inl hg
    · exact Or.inr hf
  · have hg : GuardTop Ext schematic slices remaining σ := by
      rcases hW.guardTop with hg | ⟨-, hceq⟩
      · exact hg
      · omega
    obtain ⟨T, b, remaining', cY, hc, hcd⟩ :=
      BraidSchedE.progress_park habove hext hgood hconnS hdisj hrkP hrkL hscaf
        (hW.rebase hscaf hlt) (Or.inl hg)
        (le_trans hparked (le_of_lt hlt)) hne
    exact ⟨T, b, remaining', cY, hc.mono_window (Finset.empty_subset W), hcd⟩

/-- **The begun-top wake arm, modulo its exit** — everything the class CAN prove about the
wake corner, banked as a theorem. At a state whose class holds, a begun, unsuspended,
incomplete slice `U` yields a frontier block `v` (unbuilt, side-imprintable through its
built slice-mate — `begun_frontier_side`) that is `AccessibleFrom` the feet, PROVIDED an
exit whose corridor plane covers `U`'s approach (`lvl U + 1 ≤ e.y`): the landing corridor
is `pending_corridor` at `U`'s own leave band (begun-agnostic — the peel floor plus
`slice_tops_open`), the landing stance is the mate's top (`opensTops` holds both rows
above a begun slice's built cells open), and the reunion leg is `Move.refl` at the target
itself. The 2026-08-19 probe campaign measured the corridor and stance halves TOTAL at
the wall population (JB_corr = JB_corrStance = 1,980/1,980); the EXIT hypothesis is the
corner nothing class-side reaches (REV 6.4: the cert's plane parameter is not an exit
corridor — the honest exit floor from any class-carried certificate is `plane − 1`). -/
theorem begun_wake_arm {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY : ℤ} {σ' : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ')
    {U : Finset Pos} (hUr : U ∈ remaining)
    (hUuns : Unsuspended Ext schematic slices remaining σ' U)
    (hUbeg : Begun σ' U) {w0 : Pos} (hw0 : w0 ∈ U) (hw0nb : w0 ∉ σ'.built)
    (hscaf : σ'.scaf = ∅)
    (hexit : ∃ e, Move σ' σ'.feet e ∧ Escape Ext σ' e.y e.col ∧ lvl U + 1 ≤ e.y) :
    ∃ v ∈ U, v ∉ σ'.built ∧ Imprintable σ' v ∧
      AccessibleFrom Ext σ' (OwedNow Ext schematic slices remaining σ') σ'.feet v := by
  have hUs : U ∈ slices := hW.rsub U hUr
  have hUgood := hgood U hUs
  obtain ⟨v, hvU, hvnb, d, hd, hmT, hmb⟩ := begun_frontier_side (hconnS U hUs) hUbeg hw0 hw0nb
  have hmsolid : σ'.solid (v.side d) := Or.inr (Or.inl hmb)
  have himp : Imprintable σ' v := Or.inr (Or.inr ⟨d, hd, hmsolid⟩)
  have hvOwed : v ∈ OwedNow Ext schematic slices remaining σ' :=
    ⟨U, hUr, hvU, hvnb, hUuns, himp⟩
  have hcorr : Escape Ext σ' (v.y + 1) v.col :=
    pending_corridor habove hext hgood hconnS hrkL hW v hvOwed
  have hvy : v.y = lvl U := hUgood.lvl_lev v hvU
  have hmy : (v.side d).y = v.y := Pos.side_y v d
  have hv0 : 0 ≤ v.y := by
    have := habove v (hUgood.sub v hvU)
    omega
  obtain ⟨hup, hupup⟩ := hW.opensTops U hUr hUbeg (v.side d) hmT hmb
  have hstance : stanceOK σ' ((v.side d).up) := by
    refine ⟨by rw [Pos.up_down]; exact Or.inr (Or.inl hmb), ?_, ?_⟩
    · rintro (hy | hb | hs)
      · simp only [Pos.up_y] at hy; omega
      · exact hup hb
      · exact absurd hs (by rw [hscaf]; exact Finset.notMem_empty _)
    · rintro (hy | hb | hs)
      · simp only [Pos.up_y] at hy; omega
      · exact hupup hb
      · exact absurd hs (by rw [hscaf]; exact Finset.notMem_empty _)
  obtain ⟨e, hMove, hEe, hcov⟩ := hexit
  exact ⟨v, hvU, hvnb, himp, Or.inr ⟨e, hMove, hEe, v, hvOwed, (v.side d).up,
    Or.inl ⟨by omega, hcorr, Or.inr ⟨d, hd, rfl⟩, hstance⟩,
    (v.side d).up, Or.inr ⟨d, hd, rfl⟩, Move.refl⟩⟩

/- A retained-altitude candidate is intentionally not given a structural landing theorem.
Its membership in the Java-faithful strategy carries `LandingGuard` explicitly: arbitrary
retained choices are validated by the speculative guard (or by its trace reflection), while
the top-dominant existential completion witness cannot be retained because every begun
pending slice remains unsuspended. -/
/-- **Walking a completed slice's top.** Over a fully built, 4-connected slice whose
tops are open, the feet move flat from any cell's top to any other's — each step lands
on the next cell (solid), body and head in the two open rows above it. -/
theorem move_over_slice {σ : State} {T : Finset Pos}
    (hsub : ∀ q ∈ T, q ∈ σ.built)
    (htop : ∀ q ∈ T, ¬ σ.solid q.up ∧ ¬ σ.solid q.up.up)
    (hconn : SliceConn T) {a t : Pos} (ha : a ∈ T) (ht : t ∈ T) :
    Move σ a.up t.up := by
  have hpath := hconn a ha t ht
  induction hpath with
  | refl => exact .refl
  | @tail m mc hpm hstep ih =>
    obtain ⟨hmcT, d, hd, rfl⟩ := hstep
    have hy : (m.side d).up.y = m.up.y := by simp [Pos.side, Pos.up]
    refine .step (ih (sliceAdj_mem hpm ha)) ?_ (Or.inr (Or.inl hy)) ?_ ?_ ?_ ?_ ?_
    · have h := colAdj_side m hd
      simpa [Pos.col, Pos.up, Pos.side] using h
    · rw [Pos.up_down]
      exact Or.inr (Or.inl (hsub _ hmcT))
    · exact (htop _ hmcT).1
    · exact (htop _ hmcT).2
    · intro h
      exfalso
      omega
    · intro h
      exfalso
      omega

/-- **The perch fit** — a `+2` block directly over the placement carries the clean
one-gap fit: support the fresh block, pillar cell its top, breakable beside the perch
(anything schematic or built there would gate on the still-unbuilt `b` at the
pre-state). Its base IS the landing perch. -/
theorem perch_gap_fit {schematic : Finset Pos} {σ : State} {U : Finset Pos} {b p : Pos}
    (hb0 : 0 ≤ b.y)
    (hI : Inv schematic σ) (hscaf : σ.scaf = ∅)
    (hbnb : b ∉ σ.built) (hbs : b ∈ schematic)
    (hpU : p ∈ U)
    (hgate' : ∀ p' ∈ U, ∀ q ∈ schematic, gateBox p' q → q ∈ insert b σ.built)
    (hpb : p.down.down = b) :
    ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) p .gap ∧
      (Shape.support Shape.gap p).up = b.up := by
  classical
  have hpy : p.y = b.y + 2 := by
    have h := congrArg Pos.y hpb
    simp only [Pos.down_y] at h
    omega
  have hpd : p.down = b.up := by
    have h := congrArg Pos.up hpb
    rwa [Pos.down_up] at h
  have htops := tops_air_of_unbuilt hI hbs hbnb
  -- the perch cell is neither built at the landing nor schematic
  have hbup_nb' : b.up ∉ insert b σ.built := by
    intro h
    rcases Finset.mem_insert.mp h with h | h
    · have := congrArg Pos.y h
      simp only [Pos.up_y] at this
      omega
    · exact htops.1 h
  have hbup_ns : b.up ∉ schematic := by
    intro hs
    exact hbup_nb' (hgate' p hpU b.up hs ⟨p, Or.inl rfl, Or.inl hpd.symm⟩)
  -- the breakable side, in a fixed direction
  have hd1 : ((1 : ℤ), (0 : ℤ)) ∈ dirs := by simp [dirs]
  have hsd_comm : ((p.side (1, 0)).down).side (-1, 0) = p.down := by
    cases p
    simp [Pos.side, Pos.down]
  have hd1' : ((-1 : ℤ), (0 : ℤ)) ∈ dirs := by simp [dirs]
  have hside_nb : p.side (1, 0) ∉ insert b σ.built := by
    intro h
    rcases Finset.mem_insert.mp h with h | h
    · have := congrArg Pos.y h
      simp only [Pos.side_y] at this
      omega
    · refine hbnb (hI.gateSound _ (Or.inl h) b hbs ⟨p, ?_, Or.inr ?_⟩)
      · refine Or.inr ⟨(-1, 0), hd1', ?_⟩
        cases p
        simp [Pos.side]
      · exact hpb.symm
  have hsided_nb : (p.side (1, 0)).down ∉ insert b σ.built := by
    intro h
    rcases Finset.mem_insert.mp h with h | h
    · have := congrArg Pos.y h
      simp only [Pos.down_y, Pos.side_y] at this
      omega
    · refine hbnb (hI.gateSound _ (Or.inl h) b hbs ⟨p.down, ?_, Or.inl ?_⟩)
      · refine Or.inr ⟨(-1, 0), hd1', hsd_comm.symm⟩
      · rw [← hpb]
  have hsided_ns : (p.side (1, 0)).down ∉ schematic := by
    intro hs
    exact hsided_nb
      (hgate' p hpU _ hs ⟨p.side (1, 0), Or.inr ⟨(1, 0), hd1, rfl⟩, Or.inl rfl⟩)
  refine ⟨⟨trivial, ?_, ?_, ?_⟩, ?_⟩
  · -- support solid: the fresh block itself
    show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid p.down.down
    rw [hpb]
    exact Or.inr (Or.inl (Finset.mem_insert_self b _))
  · -- the one pillar cell is genuinely free
    intro c hc
    simp only [Shape.cells, List.mem_singleton] at hc
    subst hc
    rw [hpd]
    refine ⟨?_, hbup_ns⟩
    rintro (hy | hb | hs)
    · simp only [Pos.up_y] at hy
      omega
    · exact hbup_nb' hb
    · rw [show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf = σ.scaf from rfl,
        hscaf] at hs
      exact absurd hs (Finset.notMem_empty _)
  · -- breakable toward +x
    refine ⟨(1, 0), hd1, ?_, hside_nb, hsided_nb, hsided_ns⟩
    simp only [Pos.down_y, Pos.side_y]
    omega
  · rw [show Shape.support .gap p = p.down.down from rfl, hpb]

/-- **The gate-flip arm** — a `+2` head of the newly live slice holds the placement in
its gate box, and the slice carries a fit whose base is the perch itself: the gap over
`b` when the head sits directly over it (or a slice-mate does, by closure), the two-tall
diagonal otherwise. -/
theorem perch_arm {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ : State} {U : Finset Pos} {b p : Pos}
    (hb0 : 0 ≤ b.y)
    (hI : Inv schematic σ) (hscaf : σ.scaf = ∅)
    (hbnb : b ∉ σ.built) (hbs : b ∈ schematic)
    (hpU : p ∈ U)
    (hUlev : ∀ q ∈ U, q.y = lvl U)
    (hclosed : ∀ a ∈ U, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ U)
    (hpnb : p ∉ (insert b σ.built : Finset Pos))
    (hgate' : ∀ p' ∈ U, ∀ q ∈ schematic, gateBox p' q → q ∈ insert b σ.built)
    (hUhigh : b.y + 2 ≤ lvl U)
    (hgb : gateBox p b) :
    ∃ x ∈ U, x ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
      ∃ sh, ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) x sh ∧
        sh.cells x ≠ [] ∧
        HandleAccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
          (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet ((sh.support x).up) := by
  classical
  obtain ⟨c, hcplus, hcd⟩ := hgb
  have hcy : c.y = lvl U := by rw [inPlus_y hcplus]; exact hUlev p hpU
  rcases hcd with hbd | hbdd
  · -- b one below the head would put the head at the +1 plane
    exfalso
    have h := congrArg Pos.y hbd
    simp only [Pos.down_y] at h
    omega
  · have hcb : b.up.up = c := by rw [hbdd, Pos.down_up, Pos.down_up]
    rcases hcplus with hcp | ⟨e, he, hce⟩
    · -- own column: the gap over b at p itself
      obtain ⟨hfit, hsup⟩ := perch_gap_fit hb0 hI hscaf hbnb hbs hpU hgate'
        (by rw [hcp] at hbdd; exact hbdd.symm)
      refine ⟨p, hpU, hpnb, .gap, hfit, by simp [Shape.cells], ?_⟩
      rw [hsup]
      exact Or.inl Move.refl
    · by_cases hcs : c ∈ schematic
      · -- b.up.up is a slice-mate: the gap over b at it
        have hcU : c ∈ U := hclosed p hpU c hcs (by rw [hcy]; exact (hUlev p hpU).symm)
          ⟨e, he, hce⟩
        have hcnb : c ∉ (insert b σ.built : Finset Pos) := by
          intro h
          rcases Finset.mem_insert.mp h with h | h
          · have := congrArg Pos.y h
            omega
          · exact hbnb (hI.gateSound c (Or.inl h) b hbs ⟨c, Or.inl rfl, Or.inr hbdd⟩)
        obtain ⟨hfit, hsup⟩ := perch_gap_fit hb0 hI hscaf hbnb hbs hcU hgate'
          (by rw [← hcb, Pos.up_down, Pos.up_down])
        refine ⟨c, hcU, hcnb, .gap, hfit, by simp [Shape.cells], ?_⟩
        rw [hsup]
        exact Or.inl Move.refl
      · -- the two-tall diagonal beside the head, standing on the fresh block
        have htops := tops_air_of_unbuilt hI hbs hbnb
        have hcdb : c.down = b.up := by rw [← hcb, Pos.up_down]
        have hsupb : (p.side e).down.down = b := by rw [← hce]; exact hbdd.symm
        have hbup_nb' : b.up ∉ insert b σ.built := by
          intro h
          rcases Finset.mem_insert.mp h with h | h
          · have := congrArg Pos.y h
            simp only [Pos.up_y] at this
            omega
          · exact htops.1 h
        have hbup_ns : b.up ∉ schematic := by
          intro hs
          exact hbup_nb'
            (hgate' p hpU b.up hs ⟨c, Or.inr ⟨e, he, hce⟩, Or.inl hcdb.symm⟩)
        have hc_nb : c ∉ insert b σ.built := by
          intro h
          rcases Finset.mem_insert.mp h with h | h
          · have := congrArg Pos.y h
            omega
          · exact hbnb (hI.gateSound c (Or.inl h) b hbs ⟨c, Or.inl rfl, Or.inr hbdd⟩)
        refine ⟨p, hpU, hpnb, .diag2 e, ⟨he, ?_, ?_, trivial⟩,
          by simp [Shape.cells], ?_⟩
        · show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid ((p.side e).down.down)
          rw [hsupb]
          exact Or.inr (Or.inl (Finset.mem_insert_self b _))
        · intro cc hcc
          simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hcc
          rcases hcc with rfl | rfl
          · -- the lower pillar cell: b.up
            rw [← hce, hcdb]
            refine ⟨?_, hbup_ns⟩
            rintro (hy | hb | hs)
            · simp only [Pos.up_y] at hy
              omega
            · exact hbup_nb' hb
            · rw [show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf = σ.scaf from rfl,
                hscaf] at hs
              exact absurd hs (Finset.notMem_empty _)
          · -- the upper pillar cell: b.up.up, non-schematic by the case
            rw [← hce]
            refine ⟨?_, hcs⟩
            rintro (hy | hb | hs)
            · omega
            · exact hc_nb hb
            · rw [show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf = σ.scaf from rfl,
                hscaf] at hs
              exact absurd hs (Finset.notMem_empty _)
        · rw [show Shape.support (.diag2 e) p = (p.side e).down.down from rfl, hsupb]
          exact Or.inl Move.refl

/-- **The seal-flip arm, own column** — a `+2` head directly over a cell of the just
completed slice: the walk crosses the completed top to the gate cell and the head is
served over it — by the clean gap when the side is open, by the slice-mate's imprint
when a completed `+1` wall carries a schematic neighbour, or by the one-tall diagonal
standing on that wall. -/
theorem walk_arm_own {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ : State} {U T : Finset Pos} {b p t : Pos}
    (hb0 : 0 ≤ b.y)
    (hI : Inv schematic σ) (hscaf : σ.scaf = ∅)
    (hbnb : b ∉ σ.built) (hbs : b ∈ schematic) (hbT : b ∈ T)
    (hconnT : SliceConn T)
    (hTbuilt' : ∀ q ∈ T, q ∈ (insert b σ.built : Finset Pos))
    (hTtops : ∀ q ∈ T, q.up ∉ (insert b σ.built : Finset Pos) ∧
      q.up.up ∉ (insert b σ.built : Finset Pos))
    (hTlev : ∀ q ∈ T, q.y = b.y)
    (hpU : p ∈ U)
    (hUlev : ∀ q ∈ U, q.y = lvl U) (hUsub : ∀ q ∈ U, q ∈ schematic)
    (hclosed : ∀ a ∈ U, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ U)
    (hUunb' : ∀ q ∈ U, q ∉ (insert b σ.built : Finset Pos))
    (hbuiltSub' : (insert b σ.built : Finset Pos) ⊆ schematic)
    (hgate' : ∀ p' ∈ U, ∀ q ∈ schematic, gateBox p' q → q ∈ insert b σ.built)
    (htT : t ∈ T) (hpt : p.down.down = t) :
    (∃ w ∈ U, w ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
      Imprintable (⟨insert b σ.built, σ.scaf, b.up⟩ : State) w ∧
      AccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
        (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet w) ∨
    (∃ x ∈ U, x ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
      ∃ sh, ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) x sh ∧
        sh.cells x ≠ [] ∧
        HandleAccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
          (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet ((sh.support x).up)) := by
  classical
  have hpe : t.up.up = p := by rw [← hpt, Pos.down_up, Pos.down_up]
  subst hpe
  have hty : t.y = b.y := hTlev t htT
  have hUlvl2 : lvl U = b.y + 2 := by
    have h := hUlev _ hpU
    simp only [Pos.up_y] at h
    omega
  set σ' : State := ⟨insert b σ.built, σ.scaf, b.up⟩ with hσ'
  have hscaf' : σ'.scaf = ∅ := hscaf
  have hnosolid : ∀ q : Pos, 0 < q.y → q ∉ (insert b σ.built : Finset Pos) →
      ¬ σ'.solid q := by
    rintro q hqy hqb (hy | hb | hs)
    · omega
    · exact hqb hb
    · rw [hscaf'] at hs
      exact absurd hs (Finset.notMem_empty _)
  have htopsolid : ∀ q ∈ T, ¬ σ'.solid q.up ∧ ¬ σ'.solid q.up.up := by
    intro q hq
    have hqy := hTlev q hq
    exact ⟨hnosolid _ (by simp only [Pos.up_y]; omega) (hTtops q hq).1,
      hnosolid _ (by simp only [Pos.up_y]; omega) (hTtops q hq).2⟩
  have hwalk : Move σ' b.up t.up :=
    move_over_slice hTbuilt' htopsolid hconnT hbT htT
  have htup_nb : t.up ∉ (insert b σ.built : Finset Pos) := (hTtops t htT).1
  have htup_ns : t.up ∉ schematic := by
    intro hs
    exact htup_nb (hgate' _ hpU t.up hs ⟨t.up.up, Or.inl rfl, Or.inl (Pos.up_down _).symm⟩)
  have hd1 : ((1 : ℤ), (0 : ℤ)) ∈ dirs := by simp [dirs]
  have hd1' : ((-1 : ℤ), (0 : ℤ)) ∈ dirs := by simp [dirs]
  have hwallC : ((t.up.up).side (1, 0)).down = (t.up).side (1, 0) := by
    cases t
    simp [Pos.side, Pos.down, Pos.up]
  have hcolC : ((t.up.up).side (1, 0)).col = ((t.up).side (1, 0)).col := by
    cases t
    simp [Pos.side, Pos.up, Pos.col]
  have hmate_up : (((t.up.up).side (1, 0)).up).side (-1, 0) = t.up.up.up := by
    cases t
    simp [Pos.side, Pos.up]
  -- the shared ascend, from the walk's end into a cell over the wall
  have hascend : ∀ r : Pos, r = (t.up.up).side (1, 0) →
      σ'.solid r.down → ¬ σ'.solid r → ¬ σ'.solid r.up → Move σ' b.up r := by
    intro r hr hstand hcell hhead
    refine Move.step hwalk ?_ (Or.inr (Or.inr ?_)) hstand hcell hhead ?_ ?_
    · rw [hr, hcolC]
      exact colAdj_side (t.up) hd1
    · rw [hr]
      simp only [Pos.side_y, Pos.up_y]
    · intro h
      rw [hr] at h
      simp only [Pos.side_y, Pos.up_y] at h
      omega
    · intro _
      refine hnosolid _ (by simp only [Pos.up_y]; omega) ?_
      intro hb'
      exact hUunb' _ hpU (Finset.mem_insert_of_mem (hI.gateSound _ (by
          rcases Finset.mem_insert.mp hb' with h | h
          · exact absurd (congrArg Pos.y h) (by simp only [Pos.up_y]; omega)
          · exact Or.inl h) (t.up.up) (hUsub _ hpU)
        ⟨t.up.up.up, Or.inl rfl, Or.inl (Pos.up_down _).symm⟩)) |>.elim
  by_cases hwall_s : (t.up).side (1, 0) ∈ schematic
  · -- the wall is schematic, hence built at the landing (it gates the head)
    have hwall_b : (t.up).side (1, 0) ∈ insert b σ.built := by
      refine hgate' _ hpU _ hwall_s ⟨(t.up.up).side (1, 0), Or.inr ⟨(1, 0), hd1, rfl⟩,
        Or.inl hwallC.symm⟩
    by_cases hps : (t.up.up).side (1, 0) ∈ schematic
    · -- the slice-mate over the wall is down-imprintable: the imp arm
      left
      have hwU : (t.up.up).side (1, 0) ∈ U := by
        refine hclosed _ hpU _ hps ?_ ⟨(1, 0), hd1, rfl⟩
        simp only [Pos.side_y]
      refine ⟨_, hwU, hUunb' _ hwU, Or.inl ?_, Or.inl ⟨_, Or.inl rfl, ?_⟩⟩
      · show σ'.solid (((t.up.up).side (1, 0)).down)
        rw [hwallC]
        exact Or.inr (Or.inl hwall_b)
      · refine hascend _ rfl ?_ ?_ ?_
        · rw [hwallC]
          exact Or.inr (Or.inl hwall_b)
        · refine hnosolid _ (by simp only [Pos.side_y, Pos.up_y]; omega)
            (hUunb' _ hwU)
        · refine hnosolid _ (by simp only [Pos.side_y, Pos.up_y]; omega) ?_
          intro hb'
          refine hUunb' _ hwU (Finset.mem_insert_of_mem (hI.gateSound _ ?_ _ hps
            ⟨((t.up.up).side (1, 0)).up, Or.inl rfl, Or.inl (Pos.up_down _).symm⟩))
          rcases Finset.mem_insert.mp hb' with h | h
          · exact absurd (congrArg Pos.y h) (by simp only [Pos.side_y, Pos.up_y]; omega)
          · exact Or.inl h
    · -- the one-tall diagonal standing on the wall
      right
      have hcell_free : ¬ σ'.solid ((t.up.up).side (1, 0)) := by
        refine hnosolid _ (by simp only [Pos.side_y, Pos.up_y]; omega) ?_
        intro h
        exact hps (hbuiltSub' h)
      refine ⟨_, hpU, hUunb' _ hpU, .diag1 (1, 0), ⟨hd1, ?_, ?_, trivial⟩,
        by simp [Shape.cells], ?_⟩
      · show σ'.solid (((t.up.up).side (1, 0)).down)
        rw [hwallC]
        exact Or.inr (Or.inl hwall_b)
      · intro c hc
        simp only [Shape.cells, List.mem_singleton] at hc
        subst hc
        exact ⟨hcell_free, hps⟩
      · rw [show Shape.support (.diag1 (1, 0)) (t.up.up) =
          ((t.up.up).side (1, 0)).down from rfl]
        refine Or.inl ?_
        rw [show (((t.up.up).side (1, 0)).down).up = (t.up.up).side (1, 0) from
          Pos.down_up _]
        refine hascend _ rfl ?_ hcell_free ?_
        · rw [hwallC]
          exact Or.inr (Or.inl hwall_b)
        · refine hnosolid _ (by simp only [Pos.side_y, Pos.up_y]; omega) ?_
          intro hb'
          have hmem : ((((t.up.up).side (1, 0)).up).side (-1, 0)).down = t.up.up := by
            rw [hmate_up, Pos.up_down]
          refine hUunb' _ hpU (Finset.mem_insert_of_mem ?_)
          refine hI.gateSound _ (by
              rcases Finset.mem_insert.mp hb' with h | h
              · exact absurd (congrArg Pos.y h)
                  (by simp only [Pos.side_y, Pos.up_y]; omega)
              · exact Or.inl h) _ (hUsub _ hpU)
            ⟨(((t.up.up).side (1, 0)).up).side (-1, 0), Or.inr ⟨(-1, 0), hd1', rfl⟩,
              Or.inl hmem.symm⟩
  · -- the side is fully open: the clean gap over the gate cell
    right
    refine ⟨_, hpU, hUunb' _ hpU, .gap, ⟨trivial, ?_, ?_, ?_⟩, by simp [Shape.cells], ?_⟩
    · show σ'.solid ((t.up.up).down.down)
      rw [Pos.up_down, Pos.up_down]
      exact Or.inr (Or.inl (hTbuilt' t htT))
    · intro c hc
      simp only [Shape.cells, List.mem_singleton] at hc
      subst hc
      rw [Pos.up_down]
      refine ⟨hnosolid _ (by simp only [Pos.up_y]; omega) htup_nb, htup_ns⟩
    · refine ⟨(1, 0), hd1, ?_, ?_, ?_, ?_⟩
      · simp only [Pos.down_y, Pos.side_y, Pos.up_y]
        omega
      · intro h
        have hps : (t.up.up).side (1, 0) ∈ schematic := hbuiltSub' h
        have hwU : (t.up.up).side (1, 0) ∈ U := by
          refine hclosed _ hpU _ hps ?_ ⟨(1, 0), hd1, rfl⟩
          simp only [Pos.side_y]
        exact hUunb' _ hwU h
      · rw [hwallC]
        intro h
        exact hwall_s (hbuiltSub' h)
      · rw [hwallC]
        exact hwall_s
    · rw [show Shape.support .gap (t.up.up) = (t.up.up).down.down from rfl,
        Pos.up_down, Pos.up_down]
      exact Or.inl hwalk

/-- **The completed-slice contact arm** — a `+2` head of the newly live slice holds a
cell of the just-completed slice in its gate box: the own-column route serves it (or its
slice-mate over the contact, by closure), the far diagonal serves through the two-tall
pillar on the contact cell. -/
theorem walk_arm {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {σ : State} {U T : Finset Pos} {b p t : Pos}
    (hb0 : 0 ≤ b.y)
    (hI : Inv schematic σ) (hscaf : σ.scaf = ∅)
    (hbnb : b ∉ σ.built) (hbs : b ∈ schematic) (hbT : b ∈ T)
    (hconnT : SliceConn T)
    (hTbuilt' : ∀ q ∈ T, q ∈ (insert b σ.built : Finset Pos))
    (hTtops : ∀ q ∈ T, q.up ∉ (insert b σ.built : Finset Pos) ∧
      q.up.up ∉ (insert b σ.built : Finset Pos))
    (hTlev : ∀ q ∈ T, q.y = b.y)
    (hpU : p ∈ U)
    (hUlev : ∀ q ∈ U, q.y = lvl U) (hUsub : ∀ q ∈ U, q ∈ schematic)
    (hclosed : ∀ a ∈ U, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ U)
    (hUunb' : ∀ q ∈ U, q ∉ (insert b σ.built : Finset Pos))
    (hbuiltSub' : (insert b σ.built : Finset Pos) ⊆ schematic)
    (hgate' : ∀ p' ∈ U, ∀ q ∈ schematic, gateBox p' q → q ∈ insert b σ.built)
    (hUhigh : b.y + 2 ≤ lvl U)
    (htT : t ∈ T) (hgt : gateBox p t) :
    (∃ w ∈ U, w ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
      Imprintable (⟨insert b σ.built, σ.scaf, b.up⟩ : State) w ∧
      AccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
        (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet w) ∨
    (∃ x ∈ U, x ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
      ∃ sh, ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) x sh ∧
        sh.cells x ≠ [] ∧
        HandleAccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
          (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet ((sh.support x).up)) := by
  classical
  obtain ⟨c, hcplus, hcd⟩ := hgt
  have hcy : c.y = lvl U := by rw [inPlus_y hcplus]; exact hUlev p hpU
  have hty : t.y = b.y := hTlev t htT
  rcases hcd with htd | htdd
  · exfalso
    have h := congrArg Pos.y htd
    simp only [Pos.down_y] at h
    omega
  · rcases hcplus with hcp | ⟨e, he, hce⟩
    · exact walk_arm_own hb0 hI hscaf hbnb hbs hbT hconnT hTbuilt' hTtops hTlev hpU
        hUlev hUsub hclosed hUunb' hbuiltSub' hgate' htT
        (by rw [hcp] at htdd; exact htdd.symm)
    · have htupC : (p.side e).down = t.up := by
        have h := congrArg Pos.up htdd
        rw [Pos.down_up] at h
        rw [← hce]
        exact h.symm
      by_cases hps : p.side e ∈ schematic
      · -- the slice-mate over the contact: own-column route at it
        have hpU' : p.side e ∈ U := by
          refine hclosed p hpU _ hps ?_ ⟨e, he, rfl⟩
          simp only [Pos.side_y]
        exact walk_arm_own hb0 hI hscaf hbnb hbs hbT hconnT hTbuilt' hTtops hTlev hpU'
          hUlev hUsub hclosed hUunb' hbuiltSub' hgate' htT
          (by rw [← hce]; exact htdd.symm)
      · -- the two-tall diagonal on the contact cell
        right
        have hUlvl2 : lvl U = b.y + 2 := by
          have h := congrArg Pos.y htdd
          simp only [Pos.down_y] at h
          omega
        have hnosolid : ∀ q : Pos, 0 < q.y →
            q ∉ (insert b σ.built : Finset Pos) →
            ¬ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid q := by
          rintro q hqy hqb (hy | hb | hs)
          · omega
          · exact hqb hb
          · rw [show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf = σ.scaf from rfl,
              hscaf] at hs
            exact absurd hs (Finset.notMem_empty _)
        have htup_ns : t.up ∉ schematic := by
          intro hs
          refine (hTtops t htT).1
            (hgate' p hpU t.up hs ⟨p.side e, Or.inr ⟨e, he, rfl⟩, Or.inl htupC.symm⟩)
        refine ⟨p, hpU, hUunb' p hpU, .diag2 e, ⟨he, ?_, ?_, trivial⟩,
          by simp [Shape.cells], ?_⟩
        · show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid ((p.side e).down.down)
          rw [← hce, ← htdd]
          exact Or.inr (Or.inl (hTbuilt' t htT))
        · intro cc hcc
          simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hcc
          rcases hcc with rfl | rfl
          · rw [htupC]
            exact ⟨hnosolid _ (by simp only [Pos.up_y]; omega) (hTtops t htT).1, htup_ns⟩
          · refine ⟨hnosolid _ ?_ ?_, hps⟩
            · have := hUlev p hpU
              simp only [Pos.side_y]
              omega
            · intro h
              exact hps (hbuiltSub' h)
        · rw [show Shape.support (.diag2 e) p = (p.side e).down.down from rfl]
          refine Or.inl ?_
          have hmv : Move (⟨insert b σ.built, σ.scaf, b.up⟩ : State) b.up t.up := by
            refine move_over_slice hTbuilt' ?_ hconnT hbT htT
            intro q hq
            have hqy := hTlev q hq
            exact ⟨hnosolid _ (by simp only [Pos.up_y]; omega) (hTtops q hq).1,
              hnosolid _ (by simp only [Pos.up_y]; omega) (hTtops q hq).2⟩
          rw [Pos.down_up, htupC]
          exact hmv

/-- **The wake's own-column fit** — at a flood-reached column of the woken ring, the gap
shape stands: support solid through the ring's own gates, pillar cell clean by the
seed's shape, and breakable toward the flood's entry column — a schematic band cell
there would have been erased, hence unbuilt at the pre-state, yet built through the
ring's gates. -/
theorem seed_gap_fit {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    {U : Finset Pos} {b x : Pos} {E : Set Pos}
    (hb0 : 0 ≤ b.y)
    (hscaf : σ.scaf = ∅)
    (hbuiltSub' : (insert b σ.built : Finset Pos) ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hxU : x ∈ U)
    (hUlev : ∀ q ∈ U, q.y = lvl U) (hUsub : ∀ q ∈ U, q ∈ schematic)
    (hgate' : ∀ p' ∈ U, ∀ q ∈ schematic, gateBox p' q → q ∈ insert b σ.built)
    (hUlvl2 : lvl U = b.y + 2)
    (hEσ : ∀ q ∈ E, q ∉ σ.built)
    (hflood : FloodReach Ext schematic (b.y + 1) E x.col)
    (hxdns : x.down ∉ schematic)
    (hxdd : x.down.down ∈ schematic ∨ x.down.down.y < 0) :
    ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) x .gap ∧
      (Shape.support Shape.gap x).up = x.down := by
  classical
  have hxy : x.y = b.y + 2 := by rw [hUlev x hxU]; exact hUlvl2
  have hsupp : (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid (x.down.down) := by
    rcases hxdd with hs | hy
    · exact Or.inr (Or.inl (hgate' x hxU _ hs ⟨x, Or.inl rfl, Or.inr rfl⟩))
    · exact Or.inl hy
  refine ⟨⟨trivial, hsupp, ?_, ?_⟩, ?_⟩
  · intro c hc
    simp only [Shape.cells, List.mem_singleton] at hc
    subst hc
    refine ⟨?_, hxdns⟩
    rintro (hy | hb | hs)
    · simp only [Pos.down_y] at hy
      omega
    · exact hxdns (hbuiltSub' hb)
    · rw [show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf = σ.scaf from rfl,
        hscaf] at hs
      exact absurd hs (Finset.notMem_empty _)
  · -- breakable toward the flood's entry column
    cases hflood with
    | ext hcx =>
      exfalso
      have hcol : colPos x.col x.y = x := by cases x; rfl
      exact hext x.col hcx x.y (hcol ▸ hUsub x hxU)
    | @step cprev _ hprev hadj hfree =>
      obtain ⟨dd, hdd, heq⟩ := hadj
      have hdneg : (-dd.1, -dd.2) ∈ dirs := by fin_cases hdd <;> simp [dirs]
      have h1 : x.x = cprev.1 + dd.1 := congrArg Prod.fst heq
      have h2 : x.z = cprev.2 + dd.2 := congrArg Prod.snd heq
      have hnb := FloodReach.not_blocked hext hprev
      have hsd : (x.side (-dd.1, -dd.2)).down = colPos cprev (b.y + 1) := by
        ext
        · simp only [Pos.side, Pos.down, colPos]
          omega
        · simp only [Pos.side, Pos.down, colPos]
          omega
        · simp only [Pos.side, Pos.down, colPos]
          omega
      have hs2 : x.side (-dd.1, -dd.2) = colPos cprev (b.y + 1 + 1) := by
        ext
        · simp only [Pos.side, colPos]
          omega
        · simp only [Pos.side, colPos]
          omega
        · simp only [Pos.side, colPos]
          omega
      have hfree1 : (x.side (-dd.1, -dd.2)).down ∈ schematic →
          (x.side (-dd.1, -dd.2)).down ∈ E := by
        rw [hsd]
        intro hs
        by_contra hE
        exact hnb (Or.inl ⟨hs, hE⟩)
      have hfree2 : x.side (-dd.1, -dd.2) ∈ schematic →
          x.side (-dd.1, -dd.2) ∈ E := by
        rw [hs2]
        intro hs
        by_contra hE
        exact hnb (Or.inr ⟨hs, hE⟩)
      have hsd_ns : (x.side (-dd.1, -dd.2)).down ∉ schematic := by
        intro hs
        have hnbσ := hEσ _ (hfree1 hs)
        have hins := hgate' x hxU _ hs
          ⟨x.side (-dd.1, -dd.2), Or.inr ⟨_, hdneg, rfl⟩, Or.inl rfl⟩
        rcases Finset.mem_insert.mp hins with h | h
        · have := congrArg Pos.y h
          simp only [Pos.down_y, Pos.side_y] at this
          omega
        · exact hnbσ h
      refine ⟨(-dd.1, -dd.2), hdneg, ?_, ?_, ?_, hsd_ns⟩
      · simp only [Pos.down_y, Pos.side_y]
        omega
      · intro hb'
        have hnbσ := hEσ _ (hfree2 (hbuiltSub' hb'))
        rcases Finset.mem_insert.mp hb' with h | h
        · have := congrArg Pos.y h
          simp only [Pos.side_y] at this
          omega
        · exact hnbσ h
      · intro hb'
        exact hsd_ns (hbuiltSub' hb')
  · rw [show Shape.support .gap x = x.down.down from rfl, Pos.down_up]

/-- **The wake arm** — the woken ring (dangerously drained by the just-completed slice,
gap-seeded because its gates left no reserve) is served through its seed: the fit at the
flood-reached column, entered by the landing-plane corridor the drain's own outstanding
charge kept open. -/
theorem seed_arm {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {σ : State} {U T : Finset Pos}
    {b e : Pos}
    (hb0 : 0 ≤ b.y)
    (hscaf : σ.scaf = ∅)
    (hbuiltSub' : (insert b σ.built : Finset Pos) ⊆ schematic)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hPS : PeelSoundBlk Ext schematic slices remaining σ)
    (hdisjS : slices.Pairwise (fun A B => Disjoint A B))
    (hTrem : T ∈ remaining) (hTs : T ∈ slices) (hbT : b ∈ T)
    (hTlev : ∀ q ∈ T, q.y = b.y)
    (hUs : U ∈ slices)
    (hUlev : ∀ q ∈ U, q.y = lvl U) (hUsub : ∀ q ∈ U, q ∈ schematic)
    (hclosed : ∀ a ∈ U, ∀ q ∈ schematic, q.y = a.y → (∃ d ∈ dirs, q = a.side d) → q ∈ U)
    (hUunb' : ∀ q ∈ U, q ∉ (insert b σ.built : Finset Pos))
    (hgate' : ∀ p' ∈ U, ∀ q ∈ schematic, gateBox p' q → q ∈ insert b σ.built)
    (hUlvl2 : lvl U = b.y + 2)
    (hdr : Drains Ext schematic slices U T)
    (hseed : GapSeeded Ext schematic slices U)
    (hmv : Move (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
      (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet e)
    (hee : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) e.y e.col)
    (heb : b.y + 1 ≤ e.y) :
    ∃ x ∈ U, x ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
      ∃ sh, ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) x sh ∧
        sh.cells x ≠ [] ∧
        HandleAccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
          (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet ((sh.support x).up) := by
  classical
  have hband : lvl U - 1 = b.y + 1 := by omega
  obtain ⟨r, hpeelU, x, hxU, cS, hplusxc, hflood, hcdns, hcdd⟩ := hseed
  obtain ⟨r', dT, hpeelU', hTlow, hleaveT, hrd⟩ := hdr
  rw [hband] at hpeelU hpeelU' hflood hleaveT
  have hr_eq : r = r' := HasPeel.unique hpeelU hpeelU'
  have hEσ : ∀ q ∈ erasedUpTo Ext schematic slices (b.y + 1) (r + 1), q ∉ σ.built := by
    intro q hq
    refine peelSoundBlk_leave_erased hPS hTrem hTlev hleaveT q
      (erasedUpTo_mono ?_ hq)
    omega
  have hEb : b ∉ erasedUpTo Ext schematic slices (b.y + 1) (r + 1) := by
    intro hb'
    obtain ⟨S'', hS''s, hbS'', p'', hp'', hpeel''⟩ := mem_erasedUpTo_iff.mp hb'
    have hST : S'' = T := by
      by_contra hne
      exact Finset.disjoint_left.mp (hdisjS.forall hS''s hTs fun h => hne h) hbS'' hbT
    subst hST
    obtain ⟨⟨c1, c2, -, -, s, hsS'', -, hsy⟩, -⟩ := hpeel''
    have := hTlev s hsS''
    omega
  have hE' : ∀ q ∈ erasedUpTo Ext schematic slices (b.y + 1) (r + 1),
      q ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built := by
    intro q hq hq'
    rcases Finset.mem_insert.mp hq' with rfl | hq'
    · exact hEb hq
    · exact hEσ q hq hq'
  have hesc : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1) cS.col :=
    hflood.escape (by omega) hbuiltSub' hE' hext
  have hnosolid : ∀ q : Pos, 0 < q.y → q ∉ (insert b σ.built : Finset Pos) →
      ¬ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid q := by
    rintro q hqy hqb (hy | hb' | hs)
    · omega
    · exact hqb hb'
    · rw [show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf = σ.scaf from rfl,
        hscaf] at hs
      exact absurd hs (Finset.notMem_empty _)
  -- the executable seed column: the ring's own cell, its slice-mate, or the diagonal
  rcases hplusxc with hcx | ⟨dd, hdd, hcx⟩
  · -- own column
    rw [hcx] at hflood hcdns hcdd hesc
    obtain ⟨hfit, hsup⟩ := seed_gap_fit hb0 hscaf hbuiltSub' hext hxU hUlev hUsub
      hgate' hUlvl2 hEσ hflood hcdns hcdd
    refine ⟨x, hxU, hUunb' x hxU, .gap, hfit, by simp [Shape.cells], ?_⟩
    rw [hsup]
    refine Or.inr ⟨e, hmv, hee, Or.inr (Or.inl ⟨?_, ?_, ?_, ?_⟩)⟩
    · simp only [Pos.down_y]
      have := hUlev x hxU
      omega
    · have hcy : x.down.y = b.y + 1 := by
        simp only [Pos.down_y]
        have := hUlev x hxU
        omega
      have hcc : (x.down).col = x.col := by cases x; rfl
      rw [hcy, hcc]
      exact hesc
    · exact hfit.hsupp
    · constructor
      · exact (hfit.hcells x.down (by simp [Shape.cells])).1
      · rw [Pos.down_up]
        exact hnosolid x (by have := hUlev x hxU; omega) (hUunb' x hxU)
  · by_cases hcs2 : cS ∈ schematic
    · -- the slice-mate over the seed column
      have hcU : cS ∈ U := by
        refine hclosed x hxU cS hcs2 ?_ ⟨dd, hdd, hcx⟩
        rw [hcx]
        simp only [Pos.side_y]
      have hfl2 : FloodReach Ext schematic (b.y + 1)
          (erasedUpTo Ext schematic slices (b.y + 1) (r + 1)) cS.col := hflood
      obtain ⟨hfit, hsup⟩ := seed_gap_fit hb0 hscaf hbuiltSub' hext hcU hUlev hUsub
        hgate' hUlvl2 hEσ hfl2 hcdns hcdd
      refine ⟨cS, hcU, hUunb' cS hcU, .gap, hfit, by simp [Shape.cells], ?_⟩
      rw [hsup]
      refine Or.inr ⟨e, hmv, hee, Or.inr (Or.inl ⟨?_, ?_, ?_, ?_⟩)⟩
      · simp only [Pos.down_y]
        have := hUlev cS hcU
        omega
      · have hcy : cS.down.y = b.y + 1 := by
          simp only [Pos.down_y]
          have := hUlev cS hcU
          omega
        have hcc : (cS.down).col = cS.col := by cases cS; rfl
        rw [hcy, hcc]
        exact hesc
      · exact hfit.hsupp
      · constructor
        · exact (hfit.hcells cS.down (by simp [Shape.cells])).1
        · rw [Pos.down_up]
          exact hnosolid cS (by have := hUlev cS hcU; omega) (hUunb' cS hcU)
    · -- the two-tall diagonal at the ring block, standing over the seed support
      have hcSy : cS.y = b.y + 2 := by
        rw [hcx]
        simp only [Pos.side_y]
        rw [hUlev x hxU]
        exact hUlvl2
      have hsupp : (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid (cS.down.down) := by
        rcases hcdd with hs | hy
        · exact Or.inr (Or.inl (hgate' x hxU _ hs
            ⟨cS, Or.inr ⟨dd, hdd, hcx⟩, Or.inr rfl⟩))
        · exact Or.inl hy
      have hcS_free : ¬ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid cS := by
        refine hnosolid cS (by omega) ?_
        intro h
        exact hcs2 (hbuiltSub' h)
      have hcSd_free : ¬ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid cS.down := by
        refine hnosolid cS.down (by simp only [Pos.down_y]; omega) ?_
        intro h
        exact hcdns (hbuiltSub' h)
      refine ⟨x, hxU, hUunb' x hxU, .diag2 dd, ⟨hdd, ?_, ?_, trivial⟩,
        by simp [Shape.cells], ?_⟩
      · show (⟨insert b σ.built, σ.scaf, b.up⟩ : State).solid ((x.side dd).down.down)
        rw [← hcx]
        exact hsupp
      · intro cc hcc
        simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hcc
        rcases hcc with rfl | rfl
        · rw [show (x.side dd).down = cS.down from by rw [← hcx]]
          exact ⟨hcSd_free, hcdns⟩
        · rw [show x.side dd = cS from hcx.symm]
          exact ⟨hcS_free, hcs2⟩
      · rw [show Shape.support (.diag2 dd) x = (x.side dd).down.down from rfl, ← hcx]
        rw [show (cS.down.down).up = cS.down from Pos.down_up _]
        refine Or.inr ⟨e, hmv, hee, Or.inr (Or.inl ⟨?_, ?_, ?_, ?_⟩)⟩
        · simp only [Pos.down_y]
          omega
        · have hcy : cS.down.y = b.y + 1 := by
            simp only [Pos.down_y]
            omega
          have hcc : (cS.down).col = cS.col := by cases cS; rfl
          rw [hcy, hcc]
          exact hesc
        · rw [show (cS.down).down = cS.down.down from rfl]
          exact hsupp
        · exact ⟨hcSd_free, by rw [Pos.down_up]; exact hcS_free⟩

/-- **The newly live `+2` head carries an arm.** At the top serve's landing (every
pre-state live slice at or below the placement), a slice live at the landing two planes
up was WOKEN by the landing itself, and each waking mechanism hands it a serve arm:
* its last unbuilt gate was the placement (`perch_arm` — the fit over `b`, base the
  landing perch);
* its seal witness was the served slice, which the landing completed (`walk_arm` — the
  fit over the contact cell, entered across the completed top);
* a surviving fit's last unbuilt gate was the placement (the same two arms, through the
  fit's own geometry; a one-tall diagonal's or a deeper gate's flip is refuted by its
  built support's gate box, which would carry `b` already built);
* its hold was the served slice's leave charge — the `Drains` geometry verbatim — and
  the pre-state reservation forces the ring gap-seeded (`seed_arm` — the wake fit at
  the flood column, entered on the landing-plane corridor).
A `+3`-or-higher head is refuted outright: every mechanism's geometry pins the waking
cell within two planes of the placement. The freeze cannot wake or newly bind at these
planes at all (its ring, drain and witnesses all sit strictly above the placement), so
it transports and contradicts liveness. -/
theorem newly_live_top_arm_core {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos}
    {atop certY₀ : ℤ} {σ : State} {T T' : Finset Pos} {b e : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop certY₀ σ)
    (hTmem : T ∈ remaining) (hbT : b ∈ T) (hbnb : b ∉ σ.built)
    (hpost : ((T \ insert b σ.built).Nonempty ∧ remaining' = remaining) ∨
      (T \ insert b σ.built = ∅ ∧ remaining' = remaining.filter (· ≠ T)))
    (hrem' : ∀ U ∈ remaining', U ∈ remaining)
    (hbs : b ∈ schematic) (hTlvl : lvl T = b.y)
    (hbuiltSub' : (insert b σ.built : Finset Pos) ⊆ schematic)
    (hUnbeg : ¬ Begun σ T')
    (hnsusp : ¬ Unsuspended Ext schematic slices remaining σ T')
    (hT'r : T' ∈ remaining')
    (hT'un : Unsuspended Ext schematic slices remaining'
      (⟨insert b σ.built, σ.scaf, b.up⟩ : State) T')
    (hT'v : ∃ v ∈ T', v ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built)
    (hUhigh : b.y + 2 ≤ lvl T')
    (hmv : Move (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
      (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet e)
    (hee : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) e.y e.col)
    (heb : b.y + 1 ≤ e.y) :
    (∃ w ∈ T', w ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
      Imprintable (⟨insert b σ.built, σ.scaf, b.up⟩ : State) w ∧
      AccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
        (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet w) ∨
    (∃ x ∈ T', x ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
      ∃ sh, ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) x sh ∧
        sh.cells x ≠ [] ∧
        HandleAccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
          (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet ((sh.support x).up)) := by
  classical
  have hb0 : 0 ≤ b.y := habove b hbs
  have hT'rem : T' ∈ remaining := hrem' T' hT'r
  have hT's : T' ∈ slices := hW.rsub T' hT'rem
  have hgT' := hgood T' hT's
  have hT'lev : ∀ q ∈ T', q.y = lvl T' := hgT'.lvl_lev
  have hTs' : T ∈ slices := hW.rsub T hTmem
  have hgT := hgood T hTs'
  have hTlevB : ∀ q ∈ T, q.y = b.y := by
    intro q hq
    rw [hgT.lvl_lev q hq, hTlvl]
  have hUT : T' ≠ T := by
    intro h
    obtain ⟨q₀, hq₀⟩ := hgT'.nonempty
    have h1 := hT'lev q₀ hq₀
    have h2 := hTlevB q₀ (h ▸ hq₀)
    omega
  have hbT' : b ∉ T' := by
    have hd := hW.rdisj.forall hT'rem hTmem fun h => hUT h
    exact Finset.disjoint_right.mp hd hbT
  have hT'unb' : ∀ q ∈ T', q ∉ (insert b σ.built : Finset Pos) := by
    intro q hq hqb
    rcases Finset.mem_insert.mp hqb with h | h
    · exact hbT' (h ▸ hq)
    · exact hUnbeg ⟨q, hq, h⟩
  have hgate' : ∀ p' ∈ T', ∀ q ∈ schematic, gateBox p' q → q ∈ insert b σ.built :=
    fun p' hp' q hq hg => hT'un.1.box p' hp' q hq hg
  have hkeep : ∀ S ∈ remaining, S ≠ T → S ∈ remaining' := by
    intro S hS hne
    rcases hpost with ⟨-, hre⟩ | ⟨-, hre⟩
    · rw [hre]; exact hS
    · rw [hre]
      exact List.mem_filter.mpr ⟨hS, by simpa using hne⟩
  have htopsT : ∀ q ∈ T, q.up ∉ (insert b σ.built : Finset Pos) ∧
      q.up.up ∉ (insert b σ.built : Finset Pos) := by
    intro q hq
    have hqy := hTlevB q hq
    by_cases hqb : q ∈ σ.built
    · have h := hW.opensTops T hTmem ⟨q, hq, hqb⟩ q hq hqb
      constructor
      · intro hin
        rcases Finset.mem_insert.mp hin with h' | h'
        · have := congrArg Pos.y h'
          simp only [Pos.up_y] at this
          omega
        · exact h.1 h'
      · intro hin
        rcases Finset.mem_insert.mp hin with h' | h'
        · have := congrArg Pos.y h'
          simp only [Pos.up_y] at this
          omega
        · exact h.2 h'
    · have h := tops_air_of_unbuilt hW.inv (hgT.sub q hq) hqb
      constructor
      · intro hin
        rcases Finset.mem_insert.mp hin with h' | h'
        · have := congrArg Pos.y h'
          simp only [Pos.up_y] at this
          omega
        · exact h.1 h'
      · intro hin
        rcases Finset.mem_insert.mp hin with h' | h'
        · have := congrArg Pos.y h'
          simp only [Pos.up_y] at this
          omega
        · exact h.2 h'
  -- which suspension flipped at the landing?
  by_cases hG : Gates schematic σ.built T'
  case neg =>
    -- gates-flip: the last unbuilt gate was the placement
    have hA : ¬ ∀ p' ∈ T', ∀ q ∈ schematic, gateBox p' q → q ∈ σ.built := by
      intro hA
      exact hG ⟨hA, fun p' _ c' hc' => absurd hc' (Finset.notMem_empty c')⟩
    push_neg at hA
    obtain ⟨p, hpT', q, hqs, hgpq, hqnb⟩ := hA
    have hqb : q = b := by
      rcases Finset.mem_insert.mp (hgate' p hpT' q hqs hgpq) with h | h
      · exact h
      · exact absurd h hqnb
    rw [hqb] at hgpq hqnb
    have hpnb : p ∉ (insert b σ.built : Finset Pos) := by
      intro h
      rcases Finset.mem_insert.mp h with h | h
      · have h1 := congrArg Pos.y h
        have h2 := hT'lev p hpT'
        omega
      · exact hqnb (hW.inv.gateSound p (Or.inl h) b hbs hgpq)
    exact Or.inr (perch_arm hb0 hW.inv hscaf hbnb hbs hpT' hT'lev hgT'.closed
      hpnb hgate' hUhigh hgpq)
  by_cases hSl : SealedOn σ remaining T'
  case pos =>
    -- seal-flip: every witness was the served slice — completed at the landing
    obtain ⟨C, hC, hCne, hCbeg, pp, hppT', qq, hqqC, hgq⟩ := hSl
    have hCT : C = T := by
      by_contra hne
      refine absurd ?_ hT'un.2.2.1
      refine ⟨C, hkeep C hC hne, hCne, ?_, pp, hppT', qq, hqqC, hgq⟩
      obtain ⟨rq, hrq, hrqb⟩ := hCbeg
      exact ⟨rq, hrq, Finset.mem_insert_of_mem hrqb⟩
    rw [hCT] at hqqC hCne
    have hcomp : ∀ q' ∈ T, q' ∈ (insert b σ.built : Finset Pos) := by
      rcases hpost with ⟨-, hre⟩ | ⟨hdone, -⟩
      · exfalso
        refine absurd ?_ hT'un.2.2.1
        refine ⟨T, by rw [hre]; exact hTmem, hCne,
          ⟨b, hbT, Finset.mem_insert_self b _⟩, pp, hppT', qq, hqqC, hgq⟩
      · intro q' hq'
        by_contra hq'n
        have : q' ∈ T \ insert b σ.built := Finset.mem_sdiff.mpr ⟨hq', hq'n⟩
        rw [hdone] at this
        exact absurd this (Finset.notMem_empty _)
    exact walk_arm hb0 hW.inv hscaf hbnb hbs hbT (hconnS T hTs')
      hcomp htopsT hTlevB hppT' hT'lev hgT'.sub hgT'.closed hT'unb' hbuiltSub'
      hgate' hUhigh hqqC hgq
  case neg =>
  by_cases hH : Held Ext schematic slices remaining T'
  case pos =>
    -- held-flip: the hold was the served slice's leave charge — the ring wakes seeded
    obtain ⟨y, rk, hpk, U₀, hU₀, hU₀ne, dk, hch, hrkd⟩ := hH
    have hU₀T : U₀ = T := by
      by_contra hne
      exact absurd ⟨y, rk, hpk, U₀, hkeep U₀ hU₀ hne, hU₀ne, dk, hch, hrkd⟩
        hT'un.2.2.2.1
    rw [hU₀T] at hch
    have hpk' := hpk
    obtain ⟨⟨cc1, cc2, -, -, ss, hssT', -, hssy⟩, -⟩ := hpk'
    have hssl : ss.y = lvl T' := hT'lev ss hssT'
    rcases hch with ⟨hTy, -⟩ | ⟨hTy, hlv⟩
    · -- a reach charge would put the served slice's cells in the head band
      exfalso
      have := hTy b hbT
      rcases hssy with h | h <;> omega
    · have hyb : y = b.y + 1 := by
        have := hTy b hbT
        omega
      subst hyb
      have hUlvl2 : lvl T' = b.y + 2 := by
        rcases hssy with h | h <;> omega
      have hdr : Drains Ext schematic slices T' T := by
        refine ⟨rk, dk, ?_, ?_, ?_, hrkd⟩
        · rw [show lvl T' - 1 = b.y + 1 by omega]
          exact hpk
        · intro q' hq'
          rw [show lvl T' - 2 = b.y by omega]
          exact hTlevB q' hq'
        · rw [show lvl T' - 1 = b.y + 1 by omega]
          exact hlv
      have hDH : DangerHold Ext schematic slices remaining T' := ⟨T, hTmem, hdr⟩
      rcases hW.sep T' hT'rem hDH with ⟨bR, hbR, cP, hplus, hcs', hsnb, -⟩ | hseed
      · -- a reserve gate would still be unbuilt at the landing
        exfalso
        have hres : cP.down ∈ insert b σ.built :=
          hgate' bR hbR cP.down hcs' ⟨cP, hplus, Or.inl rfl⟩
        rcases Finset.mem_insert.mp hres with h | h
        · have hy1 : cP.down.y = lvl T' - 1 := reserved_below hbR hT'lev hplus
          have := congrArg Pos.y h
          omega
        · exact hsnb h
      · exact Or.inr (seed_arm hb0 hscaf hbuiltSub' hext hW.psound hdisj hTmem hTs'
          hbT hTlevB hT's hT'lev hgT'.sub hgT'.closed hT'unb' hgate' hUlvl2
          hdr hseed hmv hee heb)
  case neg =>
  by_cases hF : Frozen Ext schematic slices remaining σ.built T'
  case pos =>
    -- the freeze transports: its ring, drain and witnesses sit above the placement
    exfalso
    refine absurd ?_ hT'un.2.2.2.2
    obtain ⟨hunb, R, hR, hRne, ⟨U₀, hU₀, hU₀ne, hdrU⟩,
      ⟨bR, hbR, cres, hplusr, hcsr, hnbr, hcTr⟩, hall, hnsd⟩ := hF
    have hlvlR : lvl R = lvl T' + 1 := by
      have h1 : cres.down.y = lvl R - 1 :=
        reserved_below hbR (hgood R (hW.rsub R hR)).lvl_lev hplusr
      have h2 : cres.down.y = lvl T' := hT'lev cres.down hcTr
      omega
    refine ⟨?_, R, hkeep R hR ?_, hRne, ⟨U₀, hkeep U₀ hU₀ ?_, hU₀ne, hdrU⟩,
      ⟨bR, hbR, cres, hplusr, hcsr, ?_, hcTr⟩, ?_, hnsd⟩
    · intro q' hq' hq'b
      rcases Finset.mem_insert.mp hq'b with h | h
      · exact hbT' (h ▸ hq')
      · exact hunb q' hq' h
    · intro h
      rw [h, hTlvl] at hlvlR
      omega
    · intro h
      obtain ⟨rr, ddk, -, hU₀lev, -, -⟩ := hdrU
      obtain ⟨q₀, hq₀⟩ := (hgood U₀ (hW.rsub U₀ hU₀)).nonempty
      have h1 := hU₀lev q₀ hq₀
      have h2 := hTlevB q₀ (h ▸ hq₀)
      omega
    · intro h
      rcases Finset.mem_insert.mp h with h' | h'
      · have h1 : cres.down.y = lvl T' := hT'lev cres.down hcTr
        have := congrArg Pos.y h'
        omega
      · exact hnbr h'
    · intro b' hb' c' hpl' hcs'' hnb''
      have hnbσ : c'.down ∉ σ.built := fun h => hnb'' (Finset.mem_insert_of_mem h)
      rcases hall b' hb' c' hpl' hcs'' hnbσ with h | ⟨S, hS, hcS, rr, hrr, hrrb⟩
      · exact Or.inl h
      · exact Or.inr ⟨S, hS, hcS, rr, hrr, Finset.mem_insert_of_mem hrrb⟩
  case neg =>
    -- the last mechanism standing: a fit was waiting on the placement alone
    have hWt : Waiting schematic σ (T' \ σ.built) := by
      by_contra hWt
      exact hnsusp ⟨hG, Or.inl hWt, hSl, hH, hF⟩
    obtain ⟨bU, hbUm, sh, hfit, c', hc', q, hqs, hgcq, hqnb⟩ := hWt
    have hbUT' : bU ∈ T' := (Finset.mem_sdiff.mp hbUm).1
    have hbUy : bU.y = lvl T' := hT'lev bU hbUT'
    have hfit' : ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) bU sh := by
      refine ⟨hfit.hdir, ?_, ?_, ?_⟩
      · rcases hfit.hsupp with hy | hb' | hs
        · exact Or.inl hy
        · exact Or.inr (Or.inl (Finset.mem_insert_of_mem hb'))
        · exact Or.inr (Or.inr hs)
      · intro cc hcc
        obtain ⟨hccf, hccs⟩ := hfit.hcells cc hcc
        have hccy : bU.y - 1 ≤ cc.y ∧ cc.y ≤ bU.y := by
          cases sh with
          | direct => simp [Shape.cells] at hcc
          | lateral d => simp [Shape.cells] at hcc
          | gap =>
            simp only [Shape.cells, List.mem_singleton] at hcc
            subst hcc
            simp only [Pos.down_y]
            omega
          | diag1 d =>
            simp only [Shape.cells, List.mem_singleton] at hcc
            subst hcc
            simp only [Pos.side_y]
            omega
          | diag2 d =>
            simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hcc
            rcases hcc with rfl | rfl <;> simp only [Pos.down_y, Pos.side_y] <;> omega
        refine ⟨?_, hccs⟩
        rintro (hy | hb' | hs)
        · exact hccf (Or.inl hy)
        · rcases Finset.mem_insert.mp hb' with rfl | hb'
          · omega
          · exact hccf (Or.inr (Or.inl hb'))
        · exact hccf (Or.inr (Or.inr hs))
      · refine hfit.hbreak.insert_built hbs ?_
        intro d hd he
        have h := congrArg Pos.y he
        simp only [Pos.side_y] at h
        omega
    have hqb : q = b := by
      by_contra hne
      have hpostUnbeg : ¬ Begun
          (⟨insert b σ.built, σ.scaf, b.up⟩ : State) T' := by
        rintro ⟨q', hq'T', hq'b⟩
        exact hT'unb' q' hq'T' hq'b
      refine hT'un.2.1.resolve_right hpostUnbeg
        ⟨bU, ?_, sh, hfit', c', hc', q, hqs, hgcq, ?_⟩
      · exact Finset.mem_sdiff.mpr ⟨hbUT', hT'unb' bU hbUT'⟩
      · intro hq'
        rcases Finset.mem_insert.mp hq' with h | h
        · exact hne h
        · exact hqnb h
    rw [hqb] at hgcq
    -- the fit's gate geometry pins the waking cell
    obtain ⟨cg, hcgplus, hcgd⟩ := hgcq
    have hcgy : cg.y = c'.y := inPlus_y hcgplus
    cases sh with
    | direct => simp [Shape.cells] at hc'
    | lateral d => simp [Shape.cells] at hc'
    | gap =>
      simp only [Shape.cells, List.mem_singleton] at hc'
      subst hc'
      rcases hcgd with hbd | hbdd
      · -- b one under the fit cell: b in the block's own gate box — the perch
        have hlvl2 : lvl T' = b.y + 2 := by
          have h := congrArg Pos.y hbd
          simp only [Pos.down_y] at h hcgy
          omega
        have hgb : gateBox bU b := by
          rcases hcgplus with hcp | ⟨ee, hee, hcee⟩
          · exact ⟨bU, Or.inl rfl, Or.inr (by rw [hbd, hcp])⟩
          · refine ⟨bU.side ee, Or.inr ⟨ee, hee, rfl⟩, Or.inr ?_⟩
            rw [hbd, hcee]
            cases bU
            simp [Pos.side, Pos.down]
        exact Or.inr (perch_arm hb0 hW.inv hscaf hbnb hbs hbUT' hT'lev
          hgT'.closed (hT'unb' bU hbUT') hgate' hUhigh hgb)
      · -- b two under the fit cell: the fit's built support already gates on it
        exfalso
        have hsy : (Shape.support .gap bU).y = bU.y - 2 := by
          simp only [Shape.support, Pos.down_y]
          omega
        have hsb : Shape.support .gap bU ∈ σ.built := by
          rcases hfit.hsupp with hy | hb' | hs
          · omega
          · exact hb'
          · rw [hscaf] at hs
            exact absurd hs (Finset.notMem_empty _)
        refine hbnb (hW.inv.gateSound _ (Or.inl hsb) b hbs ?_)
        rcases hcgplus with hcp | ⟨ee, hee, hcee⟩
        · exact ⟨Shape.support .gap bU, Or.inl rfl, Or.inl (by
            rw [hbdd, hcp]
            cases bU
            simp [Shape.support, Pos.down])⟩
        · refine ⟨(Shape.support .gap bU).side ee, Or.inr ⟨ee, hee, rfl⟩, Or.inl ?_⟩
          rw [hbdd, hcee]
          cases bU
          simp [Shape.support, Pos.side, Pos.down]
    | diag1 d =>
      -- the one-tall diagonal's built support sits one over the placement's plane and
      -- carries it in its gate box either way
      exfalso
      simp only [Shape.cells, List.mem_singleton] at hc'
      subst hc'
      have hsb : (bU.side d).down ∈ σ.built := by
        rcases hfit.hsupp with hy | hb' | hs
        · have h := hT'lev bU hbUT'
          simp only [Shape.support, Pos.down_y, Pos.side_y] at hy
          omega
        · exact hb'
        · rw [hscaf] at hs
          exact absurd hs (Finset.notMem_empty _)
      refine hbnb (hW.inv.gateSound _ (Or.inl hsb) b hbs ?_)
      rcases hcgd with hbd | hbdd
      · -- b = cg.down: at the slice's plane minus one — impossible at a +2 head
        exfalso
        have h := congrArg Pos.y hbd
        have h2 := hT'lev bU hbUT'
        simp only [Pos.down_y, Pos.side_y] at h hcgy
        omega
      · rcases hcgplus with hcp | ⟨ee, hee, hcee⟩
        · exact ⟨(bU.side d).down, Or.inl rfl, Or.inl (by rw [hbdd, hcp])⟩
        · refine ⟨((bU.side d).down).side ee, Or.inr ⟨ee, hee, rfl⟩, Or.inl ?_⟩
          rw [hbdd, hcee]
          cases bU
          simp [Pos.side, Pos.down]
    | diag2 d =>
      simp only [Shape.cells, List.mem_cons, List.not_mem_nil, or_false] at hc'
      have hdd : d ∈ dirs := hfit.hdir
      -- the shared −2 analysis at the upper-cell plane: b two below a plus cell of
      -- the fit's side column
      have hmain : ∀ ee, ee ∈ dirs →
          b = (((bU.side d).side ee)).down.down →
          (∃ w ∈ T', w ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
            Imprintable (⟨insert b σ.built, σ.scaf, b.up⟩ : State) w ∧
            AccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
              (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
              (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet w) ∨
          (∃ x ∈ T', x ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
            ∃ sh, ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) x sh ∧
              sh.cells x ≠ [] ∧
              HandleAccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
                (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
                (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet ((sh.support x).up)) := by
        intro ee heedirs hb2
        by_cases hcase : ((bU.side d).side ee) = bU
        · -- the block's own column: the perch
          rw [hcase] at hb2
          exact Or.inr (perch_arm hb0 hW.inv hscaf hbnb hbs hbUT' hT'lev
            hgT'.closed (hT'unb' bU hbUT') hgate' hUhigh ⟨bU, Or.inl rfl, Or.inr hb2⟩)
        · -- otherwise the fit's built support is a served-slice cell by closure
          have hsy : ((bU.side d).down.down).y = b.y := by
            have h := congrArg Pos.y hb2
            have h2 := hT'lev bU hbUT'
            simp only [Pos.down_y, Pos.side_y] at h ⊢
            omega
          have hsb : (bU.side d).down.down ∈ σ.built := by
            rcases hfit.hsupp with hy | hb' | hs
            · simp only [Shape.support] at hy
              omega
            · exact hb'
            · rw [hscaf] at hs
              exact absurd hs (Finset.notMem_empty _)
          have hbs_side : b = ((bU.side d).down.down).side ee := by
            rw [hb2]
            cases bU
            simp [Pos.side, Pos.down]
          obtain ⟨ee', hee', hinv⟩ := dirs_neg heedirs
          have hsT : (bU.side d).down.down ∈ T := by
            refine hgT.closed b hbT _ (hW.builtSub hsb) ?_ ⟨ee', hee', ?_⟩
            · rw [hsy]
            · rw [hbs_side, hinv]
          have hcomp : ∀ q' ∈ T, q' ∈ (insert b σ.built : Finset Pos) := by
            rcases hpost with ⟨-, hre⟩ | ⟨hdone, -⟩
            · -- at a non-completion landing the head would still be sealed by T
              exfalso
              refine hT'un.2.2.1 ⟨T, by rw [hre]; exact hTmem, ?_, ?_, bU, hbUT',
                (bU.side d).down.down, hsT, ⟨bU.side d, Or.inr ⟨d, hdd, rfl⟩,
                  Or.inr rfl⟩⟩
              · exact fun h => hUT h.symm
              · exact ⟨b, hbT, Finset.mem_insert_self b _⟩
            · intro q' hq'
              by_contra hq'n
              have : q' ∈ T \ insert b σ.built := Finset.mem_sdiff.mpr ⟨hq', hq'n⟩
              rw [hdone] at this
              exact absurd this (Finset.notMem_empty _)
          exact walk_arm hb0 hW.inv hscaf hbnb hbs hbT
            (hconnS T hTs') hcomp htopsT hTlevB hbUT' hT'lev hgT'.sub hgT'.closed
            hT'unb' hbuiltSub' hgate' hUhigh hsT
            ⟨bU.side d, Or.inr ⟨d, hdd, rfl⟩, Or.inr rfl⟩
      rcases hc' with hc'l | hc'u
      · -- the lower pillar cell, one over the support
        subst hc'l
        rcases hcgd with hbd | hbdd
        · -- b one under: the support itself, or the shared −2 analysis beside it
          rcases hcgplus with hcp | ⟨ee, hee, hcee⟩
          · -- cg is the lower cell: b IS the support — but the support is built
            exfalso
            have hbsup : b = (bU.side d).down.down := by rw [hbd, hcp]
            have hsb : (bU.side d).down.down ∈ σ.built := by
              rcases hfit.hsupp with hy | hb' | hs
              · have h2 := hT'lev bU hbUT'
                simp only [Shape.support, Pos.down_y, Pos.side_y] at hy
                omega
              · exact hb'
              · rw [hscaf] at hs
                exact absurd hs (Finset.notMem_empty _)
            exact hbnb (hbsup ▸ hsb)
          · -- cg beside the lower cell: the shared −2 analysis
            refine hmain ee hee ?_
            rw [hbd, hcee]
            cases bU
            simp [Pos.side, Pos.down]
        · -- b two under the lower cell: a +3 head — refuted by the support's gate box
          exfalso
          have hsb : (bU.side d).down.down ∈ σ.built := by
            rcases hfit.hsupp with hy | hb' | hs
            · have h2 := hT'lev bU hbUT'
              simp only [Shape.support, Pos.down_y, Pos.side_y] at hy
              omega
            · exact hb'
            · rw [hscaf] at hs
              exact absurd hs (Finset.notMem_empty _)
          refine hbnb (hW.inv.gateSound _ (Or.inl hsb) b hbs ?_)
          rcases hcgplus with hcp | ⟨ee, hee, hcee⟩
          · exact ⟨(bU.side d).down.down, Or.inl rfl, Or.inl (by rw [hbdd, hcp])⟩
          · refine ⟨((bU.side d).down.down).side ee, Or.inr ⟨ee, hee, rfl⟩, Or.inl ?_⟩
            rw [hbdd, hcee]
            cases bU
            simp [Pos.side, Pos.down]
      · -- the upper pillar cell, at the slice's own plane
        subst hc'u
        rcases hcgd with hbd | hbdd
        · -- b one under a plane-level cell: the head would sit at +1
          exfalso
          have h := congrArg Pos.y hbd
          have h2 := hT'lev bU hbUT'
          simp only [Pos.down_y, Pos.side_y] at h hcgy
          omega
        · rcases hcgplus with hcp | ⟨ee, hee, hcee⟩
          · -- cg is the side column itself: the block's own −2 gate — the perch
            refine Or.inr (perch_arm hb0 hW.inv hscaf hbnb hbs hbUT' hT'lev
              hgT'.closed (hT'unb' bU hbUT') hgate' hUhigh
              ⟨bU.side d, Or.inr ⟨d, hdd, rfl⟩, Or.inr ?_⟩)
            rw [hbdd, hcp]
          · refine hmain ee hee ?_
            rw [hbdd, hcee]

/- **Ordinary top-serve wrapper.**  The core above needs only the served block/list
bookkeeping and the fact that the post-live high slice was not live beforehand.  An
ordinary top serve supplies the latter from its braid cap and its pre-state dominance. -/
theorem newly_live_top_arm {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos}
    {atop certY₀ certY : ℤ} {σ : State} {T T' : Finset Pos} {b e : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop certY₀ σ)
    (hc : BraidConforming Ext schematic slices remaining remaining' W certY σ T b)
    (hrem' : ∀ U ∈ remaining', U ∈ remaining)
    (hbs : b ∈ schematic) (hTlvl : lvl T = b.y)
    (hbuiltSub' : (insert b σ.built : Finset Pos) ⊆ schematic)
    (hpre : ∀ U ∈ remaining, Unsuspended Ext schematic slices remaining σ U →
      (∃ v ∈ U, v ∉ σ.built) → lvl U ≤ b.y)
    (hT'r : T' ∈ remaining')
    (hT'un : Unsuspended Ext schematic slices remaining'
      (⟨insert b σ.built, σ.scaf, b.up⟩ : State) T')
    (hT'v : ∃ v ∈ T', v ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built)
    (hUhigh : b.y + 2 ≤ lvl T')
    (hmv : Move (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
      (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet e)
    (hee : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) e.y e.col)
    (heb : b.y + 1 ≤ e.y) :
    (∃ w ∈ T', w ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
      Imprintable (⟨insert b σ.built, σ.scaf, b.up⟩ : State) w ∧
      AccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
        (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet w) ∨
    (¬ Begun (⟨insert b σ.built, σ.scaf, b.up⟩ : State) T' ∧
      ∃ x ∈ T', x ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built ∧
        ∃ sh, ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) x sh ∧
          sh.cells x ≠ [] ∧
          HandleAccessibleFrom Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            (ReturnNow (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
            (⟨insert b σ.built, σ.scaf, b.up⟩ : State).feet ((sh.support x).up)) := by
  have hT'rem : T' ∈ remaining := hrem' T' hT'r
  have hTs : T ∈ slices := hW.rsub T hc.mem
  have hT's : T' ∈ slices := hW.rsub T' hT'rem
  have hUT : T' ≠ T := by
    intro heq
    obtain ⟨q, hq⟩ := (hgood T' hT's).nonempty
    have h1 := (hgood T' hT's).lvl_lev q hq
    have h2 := (hgood T hTs).lvl_lev q (heq ▸ hq)
    omega
  have hUnbeg : ¬ Begun σ T' := by
    intro hbeg
    have := hc.braid T' hT'rem hUT hbeg
    omega
  have hvσ : ∃ v ∈ T', v ∉ σ.built := by
    obtain ⟨v, hv, hvnb⟩ := hT'v
    exact ⟨v, hv, fun h => hvnb (Finset.mem_insert_of_mem h)⟩
  have hnsusp : ¬ Unsuspended Ext schematic slices remaining σ T' := by
    intro hu
    have := hpre T' hT'rem hu hvσ
    omega
  have hpostUnbeg : ¬ Begun (⟨insert b σ.built, σ.scaf, b.up⟩ : State) T' := by
    rintro ⟨q, hqT', hqb⟩
    rcases Finset.mem_insert.mp hqb with rfl | hqσ
    · have hd := hW.rdisj.forall hT'rem hc.mem (fun h => hUT h)
      exact Finset.disjoint_left.mp hd hqT' hc.block
    · exact hUnbeg ⟨q, hqT', hqσ⟩
  rcases newly_live_top_arm_core habove hext hgood hconnS hdisj hscaf hW
      hc.mem hc.block hc.unbuilt hc.post hrem' hbs hTlvl hbuiltSub' hUnbeg hnsusp
      hT'r hT'un hT'v hUhigh hmv hee heb with harm | harm
  · exact Or.inl harm
  · exact Or.inr ⟨hpostUnbeg, harm⟩

/-- **The head's guard, re-established at the top serve's landing** — the
self-justification (`Planner.java:426-435`): serving the top work lands the player atop
it, so every remaining head candidate sits at or below one plane over the landing
(`hdelta`, the dispatch-supplied landing cap) and its arm closes over the landed corridor
lemmas — `pending_corridor` for an owed head at or below the placement, `pending_slide`'s
own-plane flood for the frontier head one plane up (the flat leap's landing form),
`pending_corridor_base`/`pending_slide` for a pillar-form head's base, all against the
item's own `esc` exit, which sits at or above the perch at every landing. This is the ONE
menu item the menu-existence proof exhibits; every other item on the filtered menu
CARRIES the guard's re-establishment as its membership conjunct (Java's
`imagineDescentThreat` override, firing 605 of 7.8M evaluations, is the filter, and
`SAN_fail = 0` over 7,648,024 pick landings is Java passing it at every single pick). -/
theorem guard_top_landing {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos}
    {atop certY₀ certY : ℤ} {σ : State} {T : Finset Pos} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop certY₀ σ)
    (hc : BraidConforming Ext schematic slices remaining remaining' W certY σ T b)
    (hrem' : ∀ U ∈ remaining', U ∈ remaining)
    (hbs : b ∈ schematic) (hTlvl : lvl T = b.y)
    {W' : Finset Pos} {A' : ℤ}
    (hW' : BraidSched Ext schematic slices remaining' W' A' certY
      (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
    (hpre : ∀ U ∈ remaining, Unsuspended Ext schematic slices remaining σ U →
      (∃ v ∈ U, v ∉ σ.built) → lvl U ≤ b.y) :
    GuardTop Ext schematic slices remaining'
      (⟨insert b σ.built, σ.scaf, b.up⟩ : State) := by
  classical
  set σ' : State := ⟨insert b σ.built, σ.scaf, b.up⟩ with hσ'def
  have hscaf' : σ'.scaf = ∅ := hscaf
  have hI' : Inv schematic σ' := hW'.inv
  by_cases hlive : ∃ U ∈ remaining',
      Unsuspended Ext schematic slices remaining' σ' U ∧ ∃ v ∈ U, v ∉ σ'.built
  · right
    -- the head: a maximal live slice
    obtain ⟨U₀, hU₀r, hU₀u, hU₀v⟩ := hlive
    have hfin : {U : Finset Pos | U ∈ remaining' ∧
        Unsuspended Ext schematic slices remaining' σ' U ∧
        ∃ v ∈ U, v ∉ σ'.built}.Finite :=
      remaining'.finite_toSet.subset fun U hU => hU.1
    obtain ⟨T', hT'S, hT'max⟩ :=
      Set.exists_max_image _ lvl hfin ⟨U₀, hU₀r, hU₀u, hU₀v⟩
    obtain ⟨hT'r, hT'un, v₀, hv₀T', hv₀nb⟩ := hT'S
    have hdom : ∀ U ∈ remaining',
        Unsuspended Ext schematic slices remaining' σ' U →
        (∃ v ∈ U, v ∉ σ'.built) → lvl U ≤ lvl T' :=
      fun U hU hUu hUv => hT'max U ⟨hU, hUu, hUv⟩
    have hT's : T' ∈ slices := hW'.rsub T' hT'r
    have hgT' := hgood T' hT's
    have hT'lev : ∀ q ∈ T', q.y = lvl T' := hgT'.lvl_lev
    -- the item's own exit at the landing
    obtain ⟨e, hmv, hfle, hcov, harm1, harm2, harm3, hee⟩ := hc.esc
    have heb : b.y + 1 ≤ e.y := by
      have h := hfle
      simp only [Pos.up_y] at h
      exact h
    by_cases hhigh2 : b.y + 2 ≤ lvl T'
    · -- the +2 head was WOKEN by this landing; the wake analysis hands it its arm
      exact ⟨T', hT'r, hT'un, ⟨v₀, hv₀T', hv₀nb⟩, hdom,
        newly_live_top_arm habove hext hgood hconnS hdisj hscaf hW hc hrem' hbs hTlvl
          (fun q hq => hW'.builtSub hq) hpre hT'r hT'un ⟨v₀, hv₀T', hv₀nb⟩ hhigh2
          hmv hee heb⟩
    have hlvl' : lvl T' ≤ b.y + 1 := by omega
    refine ⟨T', hT'r, hT'un, ⟨v₀, hv₀T', hv₀nb⟩, hdom, ?_⟩
    by_cases himp : ∃ w ∈ T', w ∉ σ'.built ∧ Imprintable σ' w
    · -- the ordinary head: an imprintable owed block of the top slice
      left
      obtain ⟨w, hwT', hwnb, himpw⟩ := himp
      have hwOwed : w ∈ OwedNow Ext schematic slices remaining' σ' :=
        ⟨T', hT'r, hwT', hwnb, hT'un, himpw⟩
      have hwRet : w ∈ ReturnNow σ' :=
        OwedNow.subset_returnNow habove hgood hW'.rsub w hwOwed
      have hwy : w.y = lvl T' := hT'lev w hwT'
      have hws : w ∈ schematic := hgT'.sub w hwT'
      refine ⟨w, hwT', hwnb, himpw, ?_⟩
      by_cases hhigh : w.y = b.y + 1
      · -- the frontier head one plane up: the flat leap's landing form
        have hT'lvlEq : lvl T' = b.y + 1 := by omega
        have hnotbeg : ¬ Begun σ' T' := by
          rintro ⟨q, hqT', hqb⟩
          rcases Finset.mem_insert.mp hqb with rfl | hqb
          · have := hT'lev q hqT'
            omega
          · have hTT : T' ≠ T := by
              intro h
              rw [h] at hT'lvlEq
              omega
            have := hc.braid T' (hrem' T' hT'r) hTT ⟨q, hqT', hqb⟩
            omega
        have hT'unb : ∀ q ∈ T', q ∉ σ'.built := by
          intro q hqT' hqb
          exact hnotbeg ⟨q, hqT', hqb⟩
        have hslide := pending_slide habove hext hgood hconnS hrkP hW' hT'r hT'unb
        have hEsc : Escape Ext σ' w.y w.col := by
          have h := hslide w hwT'
          rwa [← hwy] at h
        have hst : stanceOK σ' w :=
          owed_over_landing_footed habove
            (fun U hU => hgood U (hW'.rsub U hU))
            (fun q hq => hW'.builtSub (Finset.mem_insert_of_mem hq)) hscaf
            (fun C hC hne hb => hc.braid C (hrem' C hC) hne hb) hTlvl
            (fun U hU => hU) hI' hwOwed hhigh
        exact Or.inr ⟨e, hmv, hee, w, hwRet, w,
          Or.inr ⟨rfl, by omega, hEsc, hst⟩, w, Or.inl rfl, Move.refl⟩
      · -- the head at or below the placement: the approach corridor
        have hwle : w.y ≤ b.y := by omega
        have hEsc : Escape Ext σ' (w.y + 1) w.col :=
          pending_corridor habove hext hgood hconnS hrkL hW' w hwOwed
        obtain ⟨sl, hwsl, hslok⟩ :=
          imprintable_stance habove hI' hws hwnb himpw
        exact Or.inr ⟨e, hmv, hee, w, hwRet, sl,
          Or.inl ⟨by omega, hEsc, hwsl, hslok⟩, sl, hwsl, Move.refl⟩
    · -- the pillar-form head: no imprintable unbuilt block, serve the base
      right
      have hnimp : ∀ w ∈ T', w ∉ σ'.built → ¬ Imprintable σ' w := by
        intro w hwT' hwnb himpw
        exact himp ⟨w, hwT', hwnb, himpw⟩
      have hT'unb : ∀ q ∈ T', q ∉ σ'.built := by
        intro q hqT' hqb
        obtain ⟨v, hvT', hvnb, himpv⟩ :=
          begun_frontier (hconnS T' hT's) ⟨q, hqT', hqb⟩ hv₀T' hv₀nb
        exact hnimp v hvT' hvnb himpv
      have hT'notbeg : ¬ Begun σ' T' := by
        rintro ⟨q, hqT', hqb⟩
        exact hT'unb q hqT' hqb
      -- a fitting shape exists off the slice's own seed
      obtain ⟨b', hb'T', sh, hfit⟩ := by
        refine shape_exists schematic σ' T' ?_ hgT'.closed ?_
        · exact hT'un.1.1
        · obtain ⟨bq, hbqT', q, hgq, hq⟩ := hgT'.seeded
          refine ⟨bq, hbqT', q, hgq, ?_⟩
          rcases hq with hq | hq
          · exact Or.inl hq
          · exact Or.inr (Or.inl (hT'un.1.1 bq hbqT' q hq hgq))
      have hb'nb : b' ∉ σ'.built := hT'unb b' hb'T'
      have hb'y : b'.y = lvl T' := hT'lev b' hb'T'
      have hb's : b' ∈ schematic := hgT'.sub b' hb'T'
      have hb'0 : 0 ≤ b'.y := habove b' hb's
      -- direct/lateral fits contradict non-imprintability; the pillar forms remain
      cases sh with
      | direct =>
        exact absurd (Or.inl hfit.hsupp) (hnimp b' hb'T' hb'nb)
      | lateral d =>
        exact absurd (Or.inr (Or.inr ⟨d, hfit.hdir, hfit.hsupp⟩))
          (hnimp b' hb'T' hb'nb)
      | gap =>
        -- base = b'.down at plane b'.y - 1 ≤ b.y: the approach corridor
        refine ⟨hT'notbeg, b', hb'T', hb'nb, .gap, hfit, by simp [Shape.cells], ?_⟩
        have hEsc := pending_corridor_base habove hext hgood hconnS hrkP hrkL hW'
          hT'r hnimp hb'T' hb'nb hfit (by simp [Shape.cells])
        have hbase : (Shape.support .gap b').up = b'.down := by
          simp [Shape.support, Pos.down_up]
        have hfree := hfit.hcells b'.down (by simp [Shape.cells])
        have hstOK : stanceOK σ' ((Shape.support .gap b').up) := by
          rw [hbase]
          refine ⟨?_, hfree.1, ?_⟩
          · have h : b'.down.down = Shape.support .gap b' := by
              simp [Shape.support]
            rw [h]
            exact hfit.hsupp
          · rw [Pos.down_up]
            rintro (hy | hbb | hs)
            · omega
            · exact hb'nb hbb
            · rw [hscaf'] at hs
              exact absurd hs (Finset.notMem_empty _)
        refine Or.inr ⟨e, hmv, hee, Or.inl ⟨?_, hEsc, hstOK⟩⟩
        have h : (Shape.support .gap b').up.y = b'.y - 1 := by
          simp [Shape.support]
        omega
      | diag2 d =>
        -- base = (b'.side d).down at plane b'.y - 1 ≤ b.y: the approach corridor
        refine ⟨hT'notbeg, b', hb'T', hb'nb, .diag2 d, hfit, by simp [Shape.cells], ?_⟩
        have hEsc := pending_corridor_base habove hext hgood hconnS hrkP hrkL hW'
          hT'r hnimp hb'T' hb'nb hfit (by simp [Shape.cells])
        have hbase : (Shape.support (.diag2 d) b').up = (b'.side d).down := by
          simp [Shape.support, Pos.down_up]
        have hfree1 := hfit.hcells ((b'.side d).down) (by simp [Shape.cells])
        have hfree2 := hfit.hcells (b'.side d) (by simp [Shape.cells])
        have hstOK : stanceOK σ' ((Shape.support (.diag2 d) b').up) := by
          rw [hbase]
          refine ⟨?_, hfree1.1, ?_⟩
          · have h : (b'.side d).down.down = Shape.support (.diag2 d) b' := by
              simp [Shape.support]
            rw [h]
            exact hfit.hsupp
          · rw [Pos.down_up]
            exact hfree2.1
        refine Or.inr ⟨e, hmv, hee, Or.inl ⟨?_, hEsc, hstOK⟩⟩
        have h : (Shape.support (.diag2 d) b').up.y = b'.y - 1 := by
          simp [Shape.support]
        omega
      | diag1 d =>
        -- base = b'.side d at the slice's own plane
        refine ⟨hT'notbeg, b', hb'T', hb'nb, .diag1 d, hfit, by simp [Shape.cells], ?_⟩
        have hbase : (Shape.support (.diag1 d) b').up = b'.side d := by
          simp [Shape.support, Pos.down_up]
        have hbasey : (Shape.support (.diag1 d) b').up.y = b'.y := by
          rw [hbase]
          simp
        have hfree := hfit.hcells (b'.side d) (by simp [Shape.cells])
        have hd : d ∈ dirs := hfit.hdir
        -- the cell over the base is barred by gate soundness: it would gate on b'
        have hupfree : ¬ σ'.solid (b'.side d).up := by
          rintro (hy | hbb | hs)
          · simp only [Pos.up_y, Pos.side_y] at hy
            omega
          · have hdneg : (-d.1, -d.2) ∈ dirs := by
              fin_cases hd <;> simp [dirs]
            have hside : ((b'.side d).up).side (-d.1, -d.2) = b'.up := by
              cases b'
              simp [Pos.side, Pos.up]
            have hgb : gateBox (b'.side d).up b' := by
              refine ⟨b'.up, Or.inr ⟨(-d.1, -d.2), hdneg, hside.symm⟩,
                Or.inl (Pos.up_down b').symm⟩
            exact hb'nb (hI'.gateSound (b'.side d).up (Or.inl hbb) b' hb's hgb)
          · rw [hscaf'] at hs
            exact absurd hs (Finset.notMem_empty _)
        have hstOK : stanceOK σ' ((Shape.support (.diag1 d) b').up) := by
          rw [hbase]
          refine ⟨?_, hfree.1, hupfree⟩
          have h : (b'.side d).down = Shape.support (.diag1 d) b' := by
            simp [Shape.support]
          rw [h]
          exact hfit.hsupp
        by_cases hlow : b'.y ≤ b.y
        · -- low base: the approach corridor
          have hEsc := pending_corridor_base habove hext hgood hconnS hrkP hrkL hW'
            hT'r hnimp hb'T' hb'nb hfit (by simp [Shape.cells])
          refine Or.inr ⟨e, hmv, hee, Or.inl ⟨by omega, hEsc, hstOK⟩⟩
        · -- the frontier base one plane up: slide along the slice, one step aside
          have hb'hi : b'.y = b.y + 1 := by omega
          have hslide := pending_slide habove hext hgood hconnS hrkP hW' hT'r hT'unb
          have hEscB : Escape Ext σ' (lvl T') b'.col := hslide b' hb'T'
          have hcol1 : colPos (b'.side d).col (lvl T') = b'.side d := by
            cases b'
            simp only [Pos.side, Pos.col, colPos] at *
            simp_all
          have hcol2 : colPos (b'.side d).col (lvl T' + 1) = (b'.side d).up := by
            cases b'
            simp only [Pos.side, Pos.col, colPos, Pos.up] at *
            simp_all
          have hopen : openCol σ' (lvl T') (b'.side d).col := by
            refine ⟨by omega, ?_, ?_⟩
            · rw [hcol1]
              intro h
              exact hfree.1 (Or.inr (Or.inl h))
            · rw [hcol2]
              intro h
              exact hupfree (Or.inr (Or.inl h))
          have hEscA : Escape Ext σ' (lvl T') (b'.side d).col :=
            .step hEscB (colAdj_side b' hd) hopen
          refine Or.inr ⟨e, hmv, hee, Or.inr (Or.inl ⟨by omega, ?_, hstOK⟩)⟩
          rw [hbase]
          have hy : (b'.side d).y = lvl T' := by
            simp only [Pos.side_y]
            omega
          have hcol : (b'.side d).col = (b'.side d).col := rfl
          rw [hy]
          exact hEscA
  · -- no live work: the guard is vacuous, the registry empty
    left
    intro U hU hUu w hwU
    by_contra hwnb
    exact hlive ⟨U, hU, hUu, w, hwU, hwnb⟩

/-- **The class-closable arms, class-closed** — the named record the re-scope keeps
first-class (REV 5.15 point 5): at a TOP serve (the pick dominating every live slice),
the ordinary item's landing guard is a THEOREM of the class — `guard_top_landing`, the
cap-free self-justification, with the whole `+2` wake taxonomy armed and `+3` refuted
internally. No sorry, no axiom beyond the classical three. -/
theorem menu_guarded_of_top {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos}
    {atop certY₀ certY : ℤ} {σ : State} {T : Finset Pos} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop certY₀ σ)
    (hc : BraidConforming Ext schematic slices remaining remaining' W certY σ T b)
    (hrem' : ∀ U ∈ remaining', U ∈ remaining)
    (hbs : b ∈ schematic) (hTlvl : lvl T = b.y)
    (hW' : BraidSched Ext schematic slices remaining' (windowStep W b) (b.y + 1) certY
      (⟨insert b σ.built, σ.scaf, b.up⟩ : State))
    (hpre : ∀ U ∈ remaining, Unsuspended Ext schematic slices remaining σ U →
      (∃ v ∈ U, v ∉ σ.built) → lvl U ≤ b.y) :
    GuardTop Ext schematic slices remaining'
      (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
  guard_top_landing habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hc hrem' hbs
    hTlvl hW' hpre

/-- **Any menu item preserves the class.** The item is universally quantified: an arbitrary
`BraidConforming` at an arbitrary certified plane `certY`, judged at the arbitrary state `σ`
of an arbitrary `BraidSchedE`. Nothing here picks a block, a slice, or a plane.

`BraidSched.step` (`Braid.lean:4991`) already does all the structural work — it is already
polymorphic in the item's plane (its own schedule reads `certY₀`, the item reads `certY`, and
the two are unrelated), so it supplies the `base` field verbatim, together with the run, its
blockiness and the landing `σ' = ⟨insert b σ.built, σ.scaf, b.up⟩`. The three-plane fields are
what is left, and at the landing they are free:

* the escape plane is the RATCHET's em-split (`em_ratchet`): kept at `max escY (b.y + 1)`
  when the old plane's exit survives at the landing, re-based to Java's cap
  `min (b.y + 2) certY` when it died — the landing plane `escY'` is existential, bounded
  below by the perch;
* `feetLe` is the split's own second component;
* `escapeE` is the ITEM's own `esc` field (`Braid.lean:4930`) — a `ResidentCert` at cover
  `b.y + 2`, at the post-placement state, with populations already at `certY` — lowered onto
  the cap by `ResidentCert.lower_cover`, then re-raised onto a kept plane by
  `ResidentCert.raise_cover` when the surviving exit covers it.

So the escape plane the successor carries is not a fresh promise: it is the coverage the menu
already demanded of the item — or the OLD schedule's own surviving coverage, retained exactly
as Java retains it. -/
theorem BraidSchedE.step_any {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ)
    (hc : BraidConforming Ext schematic slices remaining remaining' W certY σ T b)
    (hcd : certY = b.y + 1 ∨
      ∀ U ∈ remaining, Unsuspended Ext schematic slices remaining σ U →
        (∃ v ∈ U, v ∉ σ.built) → lvl U ≤ b.y) :
    ∃ (es : List Event) (σ' : State) (escY' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = σ.scaf ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        escY' certY σ' := by
  obtain ⟨es, σ', hrun, hbuilt', hscaf', hfeet', -, hamb, hbase'⟩ :=
    BraidSched.step habove hext hgood hconnS hdisj hrkL hscaf hW.base hc
  have hσ' : σ' = (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
    State.ext hbuilt' hscaf' hfeet'
  have hescL : ResidentCert Ext schematic slices remaining' (windowStep W b) (b.y + 1)
      (min (b.y + 2) certY) σ' certY := by
    rw [hσ']
    exact hc.esc.lower_cover (min_le_left _ _)
  obtain ⟨escY', hgeY, hfeY, hescE'⟩ := em_ratchet escY hfeet' hc.certLe hescL
  refine ⟨es, σ', escY', ⟨hrun, hamb⟩, hbuilt', hscaf', hfeet', hgeY,
    ⟨hbase', hfeY, hescE', ?_⟩⟩
  rcases hcd with rfl | htop
  · -- the perch-plane item lands on a diagonal frame: the field's free disjunct
    exact Or.inr ⟨by rw [hfeet']; simp only [Pos.up_y], rfl⟩
  · -- the top serve: the landed cap-free self-justification
    refine Or.inl ?_
    have hrem' : ∀ U ∈ remaining', U ∈ remaining := by
      rcases hc.post with ⟨-, hre⟩ | ⟨-, hre⟩
      · rw [hre]; exact fun U hU => hU
      · rw [hre]; exact fun U hU => (List.mem_filter.mp hU).1
    have hbs : b ∈ schematic := (hgood T (hW.base.rsub T hc.mem)).sub b hc.block
    have hTlvl : lvl T = b.y :=
      ((hgood T (hW.base.rsub T hc.mem)).lvl_lev b hc.block).symm
    rw [hσ']
    exact guard_top_landing habove hext hgood hconnS hdisj hrkP hrkL hscaf hW.base hc
      hrem' hbs hTlvl (hσ' ▸ hbase') htop

/-- **A guard-filtered ordinary item preserves the three-plane class.**  This is the
same structural step and escape ratchet as `step_any`, but the successor's `GuardTop`
field is read from filtered-menu membership.  No claim is made that an arbitrary raw
`BraidConforming` item preserves connectivity. -/
theorem BraidSchedE.step_guarded {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ)
    (hc : BraidConforming Ext schematic slices remaining remaining' W certY σ T b)
    (hguard : LandingGuard Ext schematic slices remaining' σ b) :
    ∃ (es : List Event) (σ' : State) (escY' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = σ.scaf ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        escY' certY σ' := by
  obtain ⟨es, σ', hrun, hbuilt', hscaf', hfeet', -, hamb, hbase'⟩ :=
    BraidSched.step habove hext hgood hconnS hdisj hrkL hscaf hW.base hc
  have hσ' : σ' = landingState σ b := State.ext hbuilt' hscaf' hfeet'
  have hescL : ResidentCert Ext schematic slices remaining' (windowStep W b) (b.y + 1)
      (min (b.y + 2) certY) σ' certY := by
    rw [hσ']
    exact hc.esc.lower_cover (min_le_left _ _)
  obtain ⟨escY', hgeY, hfeY, hescE'⟩ := em_ratchet escY hfeet' hc.certLe hescL
  refine ⟨es, σ', escY', ⟨hrun, hamb⟩, hbuilt', hscaf', hfeet', hgeY,
    ⟨hbase', hfeY, hescE', Or.inl ?_⟩⟩
  rwa [hσ']

/-- **A guard-filtered retained item preserves the three-plane class.**  The retained
anchor/window and the escape certificate are supplied by the existing structural step;
the only fact the old proof could not derive for every raw retained candidate is now the
literal post-state guard carried by `MenuG`. -/
theorem BraidSchedE.step_retained_guarded {Ext : ℤ × ℤ → Prop}
    {schematic : Finset Pos} {slices remaining remaining' : List (Finset Pos)}
    {W : Finset Pos} {T : Finset Pos} {A' certY₀ certY : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hWd : BraidSched Ext schematic slices remaining W A' certY₀ σ)
    (hc : RetainedBlockConforming Ext schematic slices remaining remaining' W A'
      certY σ T b)
    (hguard : LandingGuard Ext schematic slices remaining' σ b) :
    ∃ (es : List Event) (σ' : State) (escY' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = σ.scaf ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' W A' escY' certY σ' := by
  obtain ⟨es, σ', hrun, hbuilt', hscaf', hfeet', -, hamb, hbase'⟩ :=
    BraidSched.stepBlockRetained habove hext hgood hconnS hdisj hrkL hscaf hWd hc
  have hAb : b.y + 2 ≤ A' := by
    obtain ⟨C, hC, -, hbegC, hlt⟩ := hc.heldAbove
    have := hWd.braidLe C hC hbegC
    omega
  have hcY : b.y + 2 ≤ certY := le_trans hAb hc.certLe
  have hσ' : σ' = landingState σ b := State.ext hbuilt' hscaf' hfeet'
  refine ⟨es, σ', min (b.y + 2) certY, ⟨hrun, hamb⟩, hbuilt', hscaf', hfeet',
    le_min (by omega) (by omega), ?_⟩
  refine ⟨hbase', ?_, ?_, Or.inl ?_⟩
  · rw [hfeet']
    simp only [Pos.up_y]
    exact le_min (by omega) (by omega)
  · rw [hσ']
    exact hc.esc.lower_cover (min_le_left _ _)
  · rwa [hσ']

/-- **Completion for the scaffold-free driver over the three-plane schedule.** This is
`BraidSched.complete_flat` generalized in two directions at once: the schedule is `BraidSchedE`,
carrying the escape plane `escY` between the perch and the delivery plane
(`σ.feet.y ≤ escY ≤ certY`, with `atop ≤ certY` from the base class) instead of the collapsed
`escY = certY = atop`; and the parking dispatch is the band `ParkedE` — the perch anywhere at or
below the anchor — instead of `LegacyParked`'s two admitted altitudes. The geometric hypotheses,
the measure, the scaffold-freeness premise and the conclusion are unchanged.

The proof is `BraidSched.complete_flat`'s skeleton verbatim over the two pieces above: the
measure induction, `progress` to name a menu entry, `step_any` (ordinary arm) or
`BraidSched.stepBlockRetained` (retained arm — the anchor and window ride, the feet park
strictly below the anchor, which is exactly what the band `ParkedE` admits) to execute it,
and the same `(schematic \ σ.built).card` erase argument to feed the inductive hypothesis.
It has NO hole of its own — and `progress` no longer carries one either; `progress` is an
existential, so the class preservation this driver iterates is `step_any`'s universal one.

`BraidSched.complete_flat` is this statement's diagonal instance (`escY = certY = atop`),
so what is generalized is a statement about a strictly larger class of schedules, not an
empty or malformed one. -/
theorem BraidSchedE.complete {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (W : Finset Pos) (atop escY certY : ℤ)
      (σ : State),
      (schematic \ σ.built).card ≤ n → σ.scaf = ∅ →
      BraidSchedE Ext schematic slices remaining W atop escY certY σ →
      ParkedE atop σ →
      ∃ es σ', ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = schematic := by
  intro n
  induction n with
  | zero =>
    intro remaining W atop escY certY σ hlen hscaf hW hparked
    have hall : schematic ⊆ σ.built := by
      intro q hq
      by_contra hqb
      have h1 := Finset.card_pos.mpr ⟨q, Finset.mem_sdiff.mpr ⟨hq, hqb⟩⟩
      omega
    exact ⟨[], σ, ⟨.nil hW.base.inv, .nil⟩,
      Finset.Subset.antisymm hW.base.builtSub hall⟩
  | succ n ih =>
    intro remaining W atop escY certY σ hlen hscaf hW hparked
    by_cases hne : remaining = []
    · subst hne
      have hall : schematic ⊆ σ.built := by
        intro q hq
        by_contra hqb
        obtain ⟨U, hU, -⟩ := hW.base.cover q hq hqb
        cases hU
      exact ⟨[], σ, ⟨.nil hW.base.inv, .nil⟩,
        Finset.Subset.antisymm hW.base.builtSub hall⟩
    · obtain ⟨T, b, remaining', certY', hc, hcd⟩ :=
        BraidSchedE.progress habove hext hgood hconnS hdisj hrkP hrkL hscaf hW
          hparked hne
      · -- the ordinary item, at its own certified plane
        obtain ⟨es₁, σ₁, escY₁, hrun₁, hbuilt₁, hscaf₁, hfeet₁, hge₁, hW₁⟩ :=
          BraidSchedE.step_any habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hc hcd
        have hbs : b ∈ schematic := (hgood T (hW.base.rsub T hc.mem)).sub b hc.block
        have hlen₁ : (schematic \ σ₁.built).card ≤ n := by
          have hmem : b ∈ schematic \ σ.built := Finset.mem_sdiff.mpr ⟨hbs, hc.unbuilt⟩
          have hsd : schematic \ σ₁.built = (schematic \ σ.built).erase b := by
            rw [hbuilt₁]
            ext x
            simp only [Finset.mem_sdiff, Finset.mem_erase, Finset.mem_insert, not_or]
            tauto
          rw [hsd, Finset.card_erase_of_mem hmem]
          have := Finset.card_pos.mpr ⟨b, hmem⟩
          omega
        have hparked₁ : ParkedE (b.y + 1) σ₁ := by
          have hf : σ₁.feet.y = b.y + 1 := by rw [hfeet₁]; simp only [Pos.up_y]
          change σ₁.feet.y ≤ b.y + 1
          omega
        obtain ⟨es₂, σ₂, hrun₂, hfin⟩ :=
          ih remaining' (windowStep W b) (b.y + 1) escY₁ certY' σ₁
            hlen₁ (by rw [hscaf₁, hscaf]) hW₁ hparked₁
        exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin⟩

/-- **THE HEADLINE. Anything on the menu is safe.**

From any state of the three-plane class, for ANY menu item — any pending slice `T`, any block
`b` of it, any certified plane `certY`, any post-list `remaining'` conforming to
`BraidConforming` — there is a legal, scaffold-neutral run that places exactly that
block, lands the player atop it, and leaves the state
*(a)* back inside the class, at the stepped window, the new anchor `b.y + 1`, the escape plane
`escY'` chosen by Java's ratchet (`em_ratchet`: kept high when the old exit survives, else
re-based to the cap `min (b.y + 2) certY`, always at or above the perch), and the delivery
plane `certY`; parked (`ParkedE`); and still scaffold-free; and
*(b)* still able to finish the schematic — a further legal run from the successor state
whose built set is the whole schematic, and, appended, one such run from `σ` itself.

The item is a universally quantified hypothesis. Nothing in this statement or its proof names
a block: the choice belongs to the black-box strategy, and every conclusion holds for whatever
it chooses. A flat item uses `step_any`; a dynamically guarded item uses `step_guarded`;
`complete` supplies the completability half.

Menu non-emptiness is the SEPARATE claim `BraidSchedE.progress` — a theorem too, since the
deep serve closed. Its convenient witness is confined to the existential it lives in; it can
never be read back out as "the block that was placed", because this theorem takes the item
as an input. -/
theorem BraidSchedE.any_menu_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ)
    (hc : BraidConforming Ext schematic slices remaining remaining' W certY σ T b)
    (hcd : certY = b.y + 1 ∨ LandingGuard Ext schematic slices remaining' σ b) :
    ∃ (es : List Event) (σ' : State) (escY' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        escY' certY σ' ∧
      ParkedE (b.y + 1) σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic) ∧
      (∃ (esAll : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic) := by
  have hstep : ∃ (es : List Event) (σ' : State) (escY' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = σ.scaf ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        escY' certY σ' := by
    rcases hcd with hflat | hguard
    · exact BraidSchedE.step_any habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hc
        (Or.inl hflat)
    · exact BraidSchedE.step_guarded habove hext hgood hconnS hdisj hrkL hscaf hW hc
        hguard
  obtain ⟨es, σ', escY', hrun, hbuilt', hscaf', hfeet', hge', hW'⟩ := hstep
  have hscafE : σ'.scaf = ∅ := by rw [hscaf', hscaf]
  have hparked' : ParkedE (b.y + 1) σ' := by
    have hf : σ'.feet.y = b.y + 1 := by rw [hfeet']; simp only [Pos.up_y]
    change σ'.feet.y ≤ b.y + 1
    omega
  obtain ⟨es', σ'', hrun', hfin'⟩ :=
    BraidSchedE.complete habove hext hgood hconnS hdisj hrkP hrkL
      (schematic \ σ'.built).card remaining' (windowStep W b) (b.y + 1)
      escY' certY σ' (le_refl _) hscafE hW' hparked'
  exact ⟨es, σ', escY', hrun, hbuilt', hscafE, hfeet', hge', hW', hparked',
    ⟨es', σ'', hrun', hfin'⟩,
    ⟨es ++ es', σ'', hrun.append hrun', hfin'⟩⟩

/-- **Any retained-altitude item is safe — at any window and anchor.** `any_menu_safe`'s
twin for the menu's other arm: an arbitrary `RetainedBlockConforming` item at an arbitrary
window/anchor pair `(W, A')`, judged against a class at that same pair, executes as one
scaffold-neutral run that lands the player parked strictly below the retained
anchor, re-establishes the three-plane class at the same window and anchor with the escape
plane at Java's cap `min (b.y + 2) certY` (no OLD plane exists here to retain — the
hypothesis is the two-plane base; the recursion inside `complete` ratchets onward), and
leaves the schematic completable (and, appended, completable from `σ` itself).

The window and the class's plane are fully general — `BraidSched.stepBlockRetained`
re-establishes every field at the SAME `(W, atop)`, and `complete` consumes any window —
so `MenuE`'s retained arm is the `W = ∅, certY₀ = A'` instance, and the trace side's
`BlockItem` retained arm (`Reflect.lean`), which arrives at the checker's own rendered
window/anchor pair, is consumed together with the accepted landing's reflected guard. -/
theorem BraidSchedE.any_retained_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {A' certY₀ certY : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hWd : BraidSched Ext schematic slices remaining W A' certY₀ σ)
    (hc : RetainedBlockConforming Ext schematic slices remaining remaining' W A'
      certY σ T b)
    (hguard : LandingGuard Ext schematic slices remaining' σ b) :
    ∃ (es : List Event) (σ' : State) (escY' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' W A' escY' certY
        σ' ∧
      ParkedE A' σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic) ∧
      (∃ (esAll : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic) := by
  obtain ⟨es₁, σ₁, hrun₁, hbuilt₁, hscaf₁, hfeet₁, -, hamb₁, hW₁⟩ :=
    BraidSched.stepBlockRetained habove hext hgood hconnS hdisj hrkL hscaf hWd hc
  have hAb : b.y + 2 ≤ A' := by
    obtain ⟨C, hC, hCT, hbegC, hlt⟩ := hc.heldAbove
    have := hWd.braidLe C hC hbegC
    omega
  have hcY : b.y + 2 ≤ certY := le_trans hAb hc.certLe
  have hσ₁ : σ₁ = (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
    State.ext hbuilt₁ hscaf₁ hfeet₁
  -- no OLD escape plane exists to retain here (the hypothesis is the two-plane base), so
  -- the honest plane is Java's cap outright; `complete`'s own recursion ratchets onward
  have hWE₁ : BraidSchedE Ext schematic slices remaining' W A'
      (min (b.y + 2) certY) certY σ₁ :=
    { base := hW₁
      feetLe := by
        rw [hfeet₁]
        simp only [Pos.up_y]
        exact le_min (by omega) (by omega)
      escapeE := by
        rw [hσ₁]
        exact hc.esc.lower_cover (min_le_left _ _)
      guardTop := by
        refine Or.inl ?_
        rw [hσ₁]
        exact hguard }
  have hparked₁ : ParkedE A' σ₁ := by
    change σ₁.feet.y ≤ A'
    rw [hfeet₁]
    simp only [Pos.up_y]
    omega
  have hscafE : σ₁.scaf = ∅ := by rw [hscaf₁, hscaf]
  obtain ⟨es₂, σ₂, hrun₂, hfin⟩ :=
    BraidSchedE.complete habove hext hgood hconnS hdisj hrkP hrkL
      (schematic \ σ₁.built).card remaining' W A' (min (b.y + 2) certY) certY σ₁
      (le_refl _) hscafE hWE₁ hparked₁
  exact ⟨es₁, σ₁, min (b.y + 2) certY, ⟨hrun₁, hamb₁⟩, hbuilt₁, hscafE, hfeet₁,
    le_min (by omega) (by omega), hWE₁, hparked₁,
    ⟨es₂, σ₂, hrun₂, hfin⟩,
    ⟨es₁ ++ es₂, σ₂, (⟨hrun₁, hamb₁⟩ : ValidatorRun Ext schematic
      (Inv schematic) σ es₁ σ₁).append hrun₂, hfin⟩⟩

/-- **Anything on the actual two-tier strategy menu is safe.** This is the single
universal statement consumed by the black-box interpretation: the item may be ordinary
or retained, and the successor window/anchor pair is existential because the router arm
decides whether Java re-bases it or retains it. -/
theorem BraidSchedE.any_strategy_item_safe {Ext : ℤ × ℤ → Prop}
    {schematic : Finset Pos} {slices remaining remaining' : List (Finset Pos)}
    {W : Finset Pos} {T : Finset Pos} {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ)
    (hitem : StrategyItem Ext schematic slices remaining remaining' W atop certY σ T b) :
    ∃ (es : List Event) (σ' : State) (escY' : ℤ) (W' : Finset Pos) (atop' : ℤ),
      ValidatorRun Ext schematic (Inv schematic) σ es σ' ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      b.y + 1 ≤ escY' ∧
      BraidSchedE Ext schematic slices remaining' W' atop' escY' certY σ' ∧
      ParkedE atop' σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic) ∧
      (∃ (esAll : List Event) (σ'' : State),
        ValidatorRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic) := by
  rcases hitem with ⟨hc, hguard⟩ | ⟨hc, hguard⟩
  · obtain ⟨es, σ', escY', hrun, hbuilt, hflat, hfeet, hge, hW', hparked,
        hfinish, hfinishAll⟩ :=
      BraidSchedE.any_menu_safe habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hc hguard
    exact ⟨es, σ', escY', windowStep W b, b.y + 1, hrun, hbuilt, hflat, hfeet, hge,
      hW', hparked, hfinish, hfinishAll⟩
  · obtain ⟨es, σ', escY', hrun, hbuilt, hflat, hfeet, hge, hW', hparked,
        hfinish, hfinishAll⟩ :=
      BraidSchedE.any_retained_safe habove hext hgood hconnS hdisj hrkP hrkL hscaf hW.base
        hc hguard
    exact ⟨es, σ', escY', W, atop, hrun, hbuilt, hflat, hfeet, hge, hW', hparked,
      hfinish, hfinishAll⟩

#print axioms BraidConforming.retarget
#print axioms exists_max_by
#print axioms exists_liveTop
#print axioms walkReach_of_serviceable
#print axioms BraidSched.reanchor
#print axioms frontier_corridor
#print axioms BraidSchedE.progress_park_of_anchorPerch
#print axioms min_not_waiting
#print axioms min_not_sealed
#print axioms exists_min_max_rank
#print axioms BraidSchedE.progress_park_noperch_top
#print axioms BraidSchedE.progress_park_noperch
#print axioms BraidSchedE.progress_park
#print axioms BraidSchedE.progress
#print axioms BraidSchedE.rebase
#print axioms BraidSchedE.step_any
#print axioms BraidSchedE.complete
#print axioms BraidSchedE.any_menu_safe
#print axioms BraidSchedE.any_retained_safe
#print axioms BraidSchedE.any_strategy_item_safe

/-- **The two-tier menu never empties.** The progress construction happens to emit an
ordinary item: a perch-plane item uses the static flat arm, while a top serve obtains its
landing guard from `menu_guarded_of_top`.  This proves non-emptiness of the same `MenuG`
whose retained arm remains available to Java's arbitrary scheduler choices. -/
theorem BraidSchedE.progress_guarded {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ)
    (hparked : ParkedE atop σ)
    (hne : remaining ≠ []) :
    MenuG Ext schematic slices remaining W atop σ := by
  obtain ⟨T, b, remaining', cY, hc, hcd⟩ :=
    BraidSchedE.progress habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hparked hne
  · refine ⟨T, b, remaining', cY, Or.inl ⟨hc, ?_⟩⟩
    rcases hcd with hflat | hdom
    · exact Or.inl hflat
    · refine Or.inr ?_
      have hgT := hgood T (hW.base.rsub T hc.mem)
      have hbs : b ∈ schematic := hgT.sub b hc.block
      have hTlvl : lvl T = b.y := (hgT.lvl_lev b hc.block).symm
      have hrem' : ∀ U ∈ remaining', U ∈ remaining := by
        rcases hc.post with ⟨-, heq⟩ | ⟨-, heq⟩
        · intro U hU
          rw [heq] at hU
          exact hU
        · intro U hU
          rw [heq] at hU
          exact (List.mem_filter.mp hU).1
      obtain ⟨es, σ', hrun, hbuilt', hscaf', hfeet', -, hamb, hW'⟩ :=
        BraidSched.step habove hext hgood hconnS hdisj hrkL hscaf hW.base hc
      have hσ' : σ' = (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
        State.ext hbuilt' hscaf' hfeet'
      rw [hσ'] at hW'
      exact menu_guarded_of_top habove hext hgood hconnS hdisj hrkP hrkL hscaf hW.base hc
        hrem' hbs hTlvl hW' hdom

end Builder
