import Braid

/-!
# The escape plane, split off the perch

`BraidSched` judges its certificate's EXIT at `σ.feet.y + 1` — the plane the player's own
perch covers — and its POPULATION arms at the ratcheted `certY`. That pins the exit cover to
the feet, which is strictly weaker than what Java maintains. `Planner.java:496-517` ratchets
`escapeY` on two explicit branches only (`escapeY = playerSuperposition.y`); the fall-through
— the player descended and `navmesh.connected(escapeStance, playerSuperposition)` came back
true — leaves `escapeY` where it was, i.e. STRICTLY ABOVE the perch. So Java guarantees a
climb-reachable escape stance at a plane at or above the perch, and the scheduler's spelling
throws that away the moment the feet drop.

This file names the three-plane schedule `BraidSchedE`, which records the escape plane `escY`
as its own parameter between the perch and the delivery plane, and states the completion
theorem over it. The collapsed `escY = certY = atop` schedule — the flat driver — is exhibited
as an instance (`BraidSchedE.of_flat`), and the existing proven driver `BraidSched.complete_flat`
is re-derived from the generalized statement (`complete_flat_of_complete`), which is what makes
the generalization a statement about a strictly larger class rather than an empty one.

**The headline is `BraidSchedE.any_menu_safe`**: from a state of the class, for ANY menu item,
the successor is in the class and the schematic is still completable from it. It is deliberately
separated from menu NON-EMPTINESS. Non-emptiness (`BraidSchedE.progress`) is an existential and
may name a convenient block; invariant preservation (`BraidSchedE.step_any`) is universal over
the item and may not read anything off it. Only the former is admitted; the driver
`BraidSchedE.complete` is the measure induction over the two, with no hole of its own.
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
    {slices remaining remaining' : List (Finset Pos)} {owed : Finset Pos → Finset Pos}
    {W W' : Finset Pos} {certY : ℤ} {σ : State} {T : Finset Pos} {b : Pos}
    (hsub : W ⊆ W')
    (hc : BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b) :
    BraidConforming Ext schematic slices remaining remaining' owed W' certY σ T b := by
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
exactly as `Thread.lean` instantiates them — feet at `b.y + 1`, the anchor re-based on the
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

/-- `LegacyParked` lands in the band from either arm: at the anchor, or one below it. -/
theorem ParkedE.of_legacy {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    (h : LegacyParked Ext schematic slices remaining W atop σ) : ParkedE atop σ := by
  change σ.feet.y ≤ atop
  rcases h with hft | ⟨hlow, -⟩ <;> omega

/-- **The three-plane braid schedule.** `base` is the braid class verbatim, so every structural
field — ledger, window, stack separation, delivery disjunction, commitment map — reads exactly
as before, and `base.certLe` still supplies `atop ≤ certY`. What is added is the escape plane
`escY`, sitting at or above the perch (`feetLe`) and at or below the delivery plane (`escLe`),
together with a certificate whose EXIT covers `escY` rather than merely the perch's own
`σ.feet.y + 1` (`escapeE`), its population arms still judged at `certY`.

`escY` is Java's maintained `escapeY` (`Planner.java:496-517`): the two ratchet branches drop it
onto the perch, but the fall-through — descent with `navmesh.connected(escapeStance,
playerSuperposition)` verified — leaves it high, so the retained escape stance is reachable at a
plane that the feet have since fallen below. `base.escape` can only ever say `σ.feet.y + 1`;
`escapeE` is where the retained plane lives. -/
structure BraidSchedE (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop escY certY : ℤ)
    (σ : State) (owed : Finset Pos → Finset Pos) : Prop where
  base : BraidSched Ext schematic slices remaining W atop certY σ owed
  feetLe : σ.feet.y ≤ escY
  escLe : escY ≤ certY
  escapeE : ResidentCert Ext schematic slices remaining W atop escY σ certY

/-- **The flat driver is the diagonal instance.** Collapsing `escY` and `certY` onto the anchor
recovers exactly the schedule the existing driver runs on: the escape plane is the anchor, and
the anchor's certificate is `base.escape`'s with its cover lowered from the perch's `σ.feet.y + 1`
to `atop`.

The hypotheses are the two-sided band `σ.feet.y ≤ atop ≤ σ.feet.y + 1` — the perch is at the
anchor or one below it. Both are needed and both are cheap: the lower bound is `feetLe`, the
upper bound is what lets `ResidentCert.lower_cover` move the cover down onto `atop`. `LegacyParked`
supplies both from either of its arms. -/
theorem BraidSchedE.of_flat {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ} {σ : State}
    {owed : Finset Pos → Finset Pos}
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hfeet : σ.feet.y ≤ atop) (hcov : atop ≤ σ.feet.y + 1) :
    BraidSchedE Ext schematic slices remaining W atop atop atop σ owed where
  base := hW
  feetLe := hfeet
  escLe := le_refl atop
  escapeE := hW.escape.lower_cover hcov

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
  is dead at `σ.scaf = ∅`, which also kills `committed` and `owedLive`.

This is the trade the file's two widenings are joined by: the plane gap `certY - atop` can
always be spent to buy back the diagonal, at the price of exactly that much PARKING DEPTH —
the feet do not move, so `atop - σ.feet.y` grows by `certY - atop`. Corpus-wise the trade is
cheap and the traded-into depth is small: `certY - atop` runs 0..5 (124,132 of 3,873,438 acts
nonzero on sweep4) and the post-rebase depth `certY - σ.feet.y` runs 0..5 as well (150,195
acts nonzero, 3.88%). Both widenings therefore live inside one bounded question — progress
from a perch at most five planes under the anchor — and neither is unbounded in practice. -/
theorem BraidSchedE.rebase {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (hscaf : σ.scaf = ∅) (hlt : atop < certY)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ owed) :
    BraidSched Ext schematic slices remaining ∅ certY certY σ owed := by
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
      deliv := ?_
      committed := fun hne => absurd hne hflat
      owedLive := fun T hne => absurd (hb.owedLive T hne).1 hflat }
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
statements, and so that only the first of them is admitted:

* **`BraidSchedE.progress` — the menu is non-empty.** Existential: *some* legal next block
  exists. The witness may be picked for convenience; nothing downstream may assume it was
  the block placed. It is proven FROM `BraidSchedE.progress_park`, which is the piece that
  carries the `sorry` — and carries it in one branch only, the perch strictly below the
  anchor. `BraidSchedE.progress_plane` isolates the other widening and is a corollary of
  `progress`, not an independent obligation: see its own note.
* **`BraidSchedE.step_any` — any menu item preserves the class.** Universally quantified over
  the item: an ARBITRARY `BraidConforming` at an arbitrary certified plane, from an arbitrary
  state of the class, executes as one blocky run and lands back in the class. Fully proven.
* **`BraidSchedE.complete` — the driver.** The measure induction over the two above, with no
  hole of its own.

`BraidSchedE.any_menu_safe` is the headline these three are for: from a state of the class,
for ANY menu item, the successor is in the class AND the schematic is still completable from
it. -/

/-! ## The item reads the built world, never the player

The deep branch's whole difficulty is the PLAYER: the delivery promises the class carries
are judged at the anchor, and a perch below the anchor cannot walk up to them. The two
lemmas here isolate that, by measuring exactly how much of the menu is about the player at
all. The answer is: one field of the item and two fields of the class.

The transport is nearly `rfl`-grade. `⟨σ.built, σ.scaf, ê⟩` has the same `.built` and
`.scaf` as `σ` *definitionally* (projection of a constructor), so every field whose
statement is a `def` over the built set and the scaffolds typechecks at the moved perch
with no rewriting whatever. The exceptions are the predicates that quantify a `ShapeFits`,
which is a STRUCTURE indexed by the state and so has to be re-packed field by field; those
are the three lemmas immediately below, and they are the whole cost of the move. -/

/-- A fit reads the world, not the walker: re-pack its three fields. -/
theorem ShapeFits.reperch {schematic : Finset Pos} {σ : State} {f b : Pos} {sh : Shape}
    (h : ShapeFits schematic σ b sh) :
    ShapeFits schematic ⟨σ.built, σ.scaf, f⟩ b sh :=
  ⟨h.hdir, h.hsupp, h.hcells⟩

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
    {slices remaining remaining' : List (Finset Pos)} {owed : Finset Pos → Finset Pos}
    {W : Finset Pos} {certY : ℤ} {σ : State} {f : Pos} {T : Finset Pos} {b : Pos}
    (hc : BraidConforming Ext schematic slices remaining remaining' owed W certY
      ⟨σ.built, σ.scaf, f⟩ T b)
    (hroute : PlacedRun Ext schematic σ b) :
    BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b where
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
    rintro ⟨hs, h, hsd⟩
    exact hnp ⟨hs, h, hsd.reperch⟩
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
actually get to by a blocky, scaffold-neutral run.

The class at `⟨σ.built, σ.scaf, ê⟩` is not a fresh obligation — `BraidSched` reads `σ.feet`
in exactly two of its twenty-two fields, `feetOK` (the perch is standable) and `escape`
(the residency certificate departs from the perch and its exit-cover slot is spelled
`σ.feet.y + 1`, so at the moved perch it reads `atop + 1` and the exit sits at or above the
anchor). Every other field — the ledger, the window, the stack fields, `deliv`, `committed`,
`owedLive` — is a statement about the built set and the scaffolds, which the move leaves
alone. So what this predicate really asks for is: *the anchor plane is standable, its
certificate holds there, and the player can get to it without touching the scaffolds.*

The run clause is what `BraidConforming.route` needs, and it is scaffold-neutral by
construction: `WalkRun … σ es ⟨σ.built, σ.scaf, ê⟩` moves the feet and nothing else.

At depth zero this is free (`ê := σ.feet`, the run empty), which is exactly why the
feet-at-anchor branch of `progress_park` needs none of this machinery. -/
def AnchorPerch (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (W : Finset Pos) (atop : ℤ) (σ : State)
    (owed : Finset Pos → Finset Pos) : Prop :=
  ∃ (ê : Pos) (es : List Event),
    ê.y = atop ∧
    BraidSched Ext schematic slices remaining W atop atop ⟨σ.built, σ.scaf, ê⟩ owed ∧
    WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, ê⟩ ∧ blocky es

/-- **The deep branch, given a perch at the anchor.** The whole of the parking widening,
proved: from a perch anywhere at or below the anchor, if the anchor plane itself carries a
standable stance with the class's certificate and a legal blocky route to it, the menu is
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
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hperch : AnchorPerch Ext schematic slices remaining W atop σ owed)
    (hne : remaining ≠ []) :
    ∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ T b := by
  classical
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
  obtain ⟨ê, es₀, hy, hŴ, hrun₀, hbl₀⟩ := hperch
  rcases BraidSched.progress habove hext hgood hconnS hdisj hrkP hrkL hŴ (Or.inl hy)
      (cornerServedAt_of_scaf_empty hscaf) (fun _ hscafNE => absurd hscafNE hflat) hne with
    ⟨T, b, remaining', hc⟩ | ⟨T, b, c, sh, -, hscafNE, -⟩
  · refine ⟨T, b, remaining', hc.retarget ?_⟩
    have hbs : b ∈ schematic := (hgood T (hW.rsub T hc.mem)).sub b hc.block
    have hair : ¬ (⟨σ.built, σ.scaf, ê⟩ : State).solid b := by
      rintro (h | h | h)
      · have := habove b hbs
        omega
      · exact hc.unbuilt h
      · exact hW.inv.scafFree b h hbs
    have hpr : PlacedRun Ext schematic (⟨σ.built, σ.scaf, ê⟩ : State) b := by
      rcases hc.route with hacc | hpr
      · exact access_place hŴ.inv habove hext
          (fun _ hl => hl) hŴ.feetOK.1 hŴ.feetOK.2.1 hŴ.feetOK.2.2 hbs hair
          (hc.gates.box b hc.block) hacc
      · exact hpr
    obtain ⟨es₁, σ', hrun₁, hb₁, hf₁, hsc₁, hbl₁⟩ := hpr
    exact ⟨es₀ ++ es₁, σ', hrun₀.append hrun₁, hb₁, hf₁, hsc₁,
      blocky_append hbl₀ hbl₁⟩
  · exact absurd hscafNE hflat

/-- **THE RESIDUE, ISOLATED.** `progress_park`'s deep branch with TWO extra hypotheses:
the perch is strictly below the anchor, AND the anchor plane carries no standable,
certificate-bearing, reachable stance at all (`¬ AnchorPerch`). This is strictly weaker
than the branch it replaces — `progress_park_of_anchorPerch` discharges the complementary
case outright — so admitting it admits strictly less than before.

What the negated hypothesis buys, and why it is not obviously vacuous: `atop` is bounded
below by the class (`deliv` at the anchor forces the top ready slice's approach under it)
but NOT above (`DeliveredB.raise` and `BraidSchedE.rebase` show the anchor may always be
inflated with the window emptied). At an inflated anchor no stance exists at plane `atop`
at all, so `AnchorPerch` genuinely fails while the menu is still non-empty — served at the
top READY slice rather than at the anchor. So this residue is not the same statement as its
complement, and it is where the anchor's slack, rather than the feet's, has to be spent.

The two facts that pin what a proof of it must do:

* `BraidConforming.guard` (`Braid.lean:4863`) forces the item's plane `b.y + 1` to cover
  every other unsuspended ready slice: `WalkReach`'s approach is `≥ lvl T'`, `ContB`'s
  anchors pin a support at `b.y` or in the stepped window at `b.y`, and `MintTouch` wants
  `lvl T' = b.y + 2`. So `b.y + 2 ≥ lvl T'` for every ready `T'` — the item may not be
  served far below the top of the ready set, however deep the player is.
* `BraidConforming.braid` (`Braid.lean:4846`) forces `lvl C ≤ b.y` for every OTHER begun
  slice, so the item may not be served below the open stack either.

Together those say the served block sits within two planes of the top of the ready set,
which is what makes a low serve unavailable and the anchor plane the thing that has to be
reached.

And `route` is NOT the obstacle: `Frontier.braidE_step_route` (sorry-free) already supplies
`PlacedRun` from this very class by towering and breaking the tower again, so the physics
delivers a run to a block whenever the ledger will admit one. The obstacle is the LEDGER —
`braid` and `guard` — which is why this residue is about where the ready set's top is, and
why no amount of movement vocabulary closes it. -/
theorem BraidSchedE.progress_park_noperch {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hlow : σ.feet.y < atop)
    (hnoperch : ¬ AnchorPerch Ext schematic slices remaining W atop σ owed)
    (hne : remaining ≠ []) :
    ∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ T b := by
  sorry

/-- **The parking half, isolated: the menu is non-empty at a DIAGONAL schedule with the
feet anywhere at or below the anchor.** The plane widening is switched off here — the
schedule is `BraidSched … atop atop σ owed`, exactly `BraidSched.progress`'s own — and the
only thing widened is the parking premise, from `LegacyParked`'s two admitted altitudes to
the band `ParkedE`.

The feet-AT-anchor branch is proven outright, and it is the whole of `BraidSched.progress`'s
first arm: `LegacyParked.inl` is `σ.feet.y = atop`, and scaffold-freeness discharges the
source theorem's two side inputs the way `BraidSched.complete_flat` does at its own call
site (`Braid.lean:15544-15546`) — `CornerServedAt` by `cornerServedAt_of_scaf_empty`, the
pillar-world residue `hbase` by the flatness contradiction — and kills its pillar-tier
disjunct outright.

**THE HOLE IS THE STRICTLY-BELOW BRANCH, AND NOTHING ELSE.** At `σ.feet.y < atop` the source
theorem has no arm: its dispatch is `rcases hparked with hft | ⟨hlow, hfu⟩`
(`Braid.lean:15288`), whose left arm is `progress_topped`'s hypothesis `hft : σ.feet.y = atop`
(`:14809`) and whose right arm is not a case of the split but a DATUM — the one-low arm
carries a `PillarFollowUp` witness (`:4289-4293`) and is consumed by
`braid_followup_block`/`braid_followup_pillar`, which read the carried slice, block, stance
and certificate off it. So a perch one plane low WITHOUT a follow-up is already outside the
source theorem, and the band admits perches arbitrarily far below the anchor. There is no
weakening of `hft` available in `Braid.lean`: every lemma of the tier takes the diagonal
`BraidSched … atop atop σ owed` (21 occurrences), and both serving lemmas —
`braid_entry` (`:10877`) and `braid_frontier` (`:9777`) — take the equality itself.

**What the equality is FOR is physics, not bookkeeping.** `braid_entry` consumes `hft` at
`Braid.lean:11128` (`rw [← hft] at hdel`): the class promises delivery at the ANCHOR, and the
serve reads that promise at the PLAYER'S OWN PLANE — `WalkReach`'s `approachY sh b ≤ atop`
becomes `≤ σ.feet.y`, and a window rider's anchor becomes `(sh.support b).y + 1 = σ.feet.y`
on the nose (`:11206-11208`, `Wlev` composed with `hft`). The movement repertoire is why:
`Walk` is level (`Rules.lean:162`, `hy : r.y = q.y`) or descending (`:164`, `hy : r.y ≤ q.y`)
and `Maneuver` adds one terminal DROP (`:174`, `hy : r.y = q.y - 1`) — there is no ascent in
it at all. So a perch strictly below the anchor can be handed a stance it would have to CLIMB
to, and climbing is available only through the certificate's exit, which lands at `e`, not at
the delivered fit. That is the real obstruction: not a missing case, a missing ASCENT.

The corroboration is `Frontier.lean`'s `braidE_step_route` (sorry-free): from this very
class, with `ParkedE` and the plane gap both unused, a block IS placed with a genuine
`PlacedRun` (`Braid.lean:4857`'s second disjunct) — relocate on the certificate, raise a
scaffold TOWER to the frontier's leave plane, place, and break the tower again
(`Step.unscaffold` has no side condition and does not move the feet). So `route` is NOT what
the deep branch lacks.

What it lacks is the rest of the item at the block a tower can reach. `braidE_step_route`
names a block at the MINIMUM unbuilt level, and the menu refuses a low serve twice over:
`BraidConforming.braid` (`Braid.lean:4846`) demands `lvl C ≤ b.y` for every other BEGUN
slice, and `BraidConforming.guard` (`:4863`) makes every other unsuspended ready slice owe
delivery at the item's own plane `b.y + 1`, which is dead above `b.y + 2` — `WalkReach`'s
approach is at least the slice's level, `ContB`'s anchors pin a support at `b.y` or in the
stepped window at `b.y`, and `MintTouch` wants exactly `b.y + 2`. So the served block sits
within two planes of the TOP of the ready set, and it is the top of the ready set — not the
anchor's arithmetic and not the feet's altitude — that a deep perch cannot reach.

It is an EXISTENTIAL, so no consumer may read anything off the block it names. -/
theorem BraidSchedE.progress_park {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop atop σ owed)
    (hparked : ParkedE atop σ)
    (hne : remaining ≠ []) :
    ∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ T b := by
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
  by_cases hft : σ.feet.y = atop
  · rcases BraidSched.progress habove hext hgood hconnS hdisj hrkP hrkL hW (Or.inl hft)
        (cornerServedAt_of_scaf_empty hscaf) (fun _ hscafNE => absurd hscafNE hflat) hne with
      ⟨T, b, remaining', hc⟩ | ⟨T, b, c, sh, hpc, hscafNE, -⟩
    · exact ⟨T, b, remaining', hc⟩
    · exact absurd hscafNE hflat
  · -- The deep band, split on the ANCHOR rather than on the feet. With a perch at the
    -- anchor the branch is proved outright (`progress_park_of_anchorPerch`); without one
    -- the residue is `progress_park_noperch`, which carries the file's only `sorry`.
    by_cases hperch : AnchorPerch Ext schematic slices remaining W atop σ owed
    · exact BraidSchedE.progress_park_of_anchorPerch habove hext hgood hconnS hdisj
        hrkP hrkL hscaf hW hperch hne
    · exact BraidSchedE.progress_park_noperch habove hext hgood hconnS hdisj hrkP hrkL
        hscaf hW (by have := hparked; change σ.feet.y ≤ atop at this; omega) hperch hne

/-- **The whole file's remaining hole, in one line.** The three-plane schedule's plane gap
buys back the diagonal at the cost of parking depth (`BraidSchedE.rebase`), so menu
non-emptiness at the widened class is `progress_park` and nothing more. Both branches of the
plane split land on it: at `atop = certY` the base class IS the diagonal, and at `atop < certY`
the anchor moves up onto the delivery plane with the window emptied, which the item carries
back by `BraidConforming.mono_window`.

The item is produced at the certified plane `b.y + 1`, the source theorem's plane, not at the
schedule's own `certY`: `BraidMenu` (`Braid.lean:4957`) quantifies the certified plane
existentially, so this is a menu item on the nose, and the delivery obligations
(`guard`/`cont`/`wake`/`unseals`/`esc`) are the ones actually established at a landing rather
than the strictly stronger family at a ratcheted plane. Universality over the plane lives in
`step_any`, which consumes an item at ANY `certY`. -/
theorem BraidSchedE.progress {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ owed)
    (hparked : ParkedE atop σ)
    (hne : remaining ≠ []) :
    ∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ T b := by
  rcases eq_or_lt_of_le hW.base.certLe with heq | hlt
  · subst heq
    exact BraidSchedE.progress_park habove hext hgood hconnS hdisj hrkP hrkL hscaf
      hW.base hparked hne
  · obtain ⟨T, b, remaining', hc⟩ :=
      BraidSchedE.progress_park habove hext hgood hconnS hdisj hrkP hrkL hscaf
        (hW.rebase hscaf hlt) (le_trans hparked (le_of_lt hlt)) hne
    exact ⟨T, b, remaining', hc.mono_window (Finset.empty_subset W)⟩

/-- **The plane half, isolated: the menu is non-empty at the three-plane schedule with the
STRONG parking.** `LegacyParked` is back — the perch is at the anchor or one below it with a
follow-up — and the only widening left is the schedule's, from the diagonal
`BraidSched … atop atop` to `BraidSchedE … atop escY certY` with `atop ≤ certY`.

**This half is NOT independently free, and it is NOT independently hard either: it is the
parking half in disguise.** `deliv` at the ratcheted plane is strictly WEAKER than at the
anchor (`DeliveredB` raises, `DeliveredB.raise` `Braid.lean:507`, `WalkReach.le` `:465`; it
never lowers), so the diagonal cannot be recovered by moving the PLANE down. The one route
that works moves the ANCHOR up (`BraidSchedE.rebase`) — and the feet stay where they are, so
what was a `certY - atop` plane gap becomes exactly that much parking depth, and
`LegacyParked` at the old anchor says nothing at the new one. Hence this statement is a
corollary of `progress` rather than an independent obligation, and its hole is
`progress_park`'s deep branch at depth `certY - σ.feet.y`, which `LegacyParked` bounds only
below.

The precise negative worth recording: `BraidSchedE`'s own extra fields do not help here.
`escapeE` is a `ResidentCert` whose EXIT covers `escY` and whose population arms sit at
`certY` (the trailing `delY`), and `progress_topped` consumes the certificate through neither
— it wants `σ.feet.y = atop`, a fact about the PLAYER, which no certificate at any plane
supplies. The delivery plane never enters `progress_topped`'s hypothesis except through the
diagonal spelling of `hW`. -/
theorem BraidSchedE.progress_plane {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop escY certY : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY σ owed)
    (hparked : LegacyParked Ext schematic slices remaining W atop σ)
    (hne : remaining ≠ []) :
    ∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' owed W (b.y + 1) σ T b :=
  BraidSchedE.progress habove hext hgood hconnS hdisj hrkP hrkL hscaf hW
    (ParkedE.of_legacy hparked) hne

/-- **Any menu item preserves the class.** The item is universally quantified: an arbitrary
`BraidConforming` at an arbitrary certified plane `certY`, judged at the arbitrary state `σ`
of an arbitrary `BraidSchedE`. Nothing here picks a block, a slice, or a plane.

`BraidSched.step` (`Braid.lean:4991`) already does all the structural work — it is already
polymorphic in the item's plane (its own schedule reads `certY₀`, the item reads `certY`, and
the two are unrelated), so it supplies the `base` field verbatim, together with the run, its
blockiness and the landing `σ' = ⟨insert b σ.built, σ.scaf, b.up⟩`. The three-plane fields are
what is left, and at the landing they are free:

* the escape plane is instantiated at `min (b.y + 2) certY` — Java's own cap, the shape
  `Thread.lean` threads (`escY := min … certY`, `Thread.lean:790, 817`);
* `feetLe` is `b.y + 1 ≤ min (b.y + 2) certY`, i.e. the item's own `certLe`;
* `escLe` is `min_le_right`;
* `escapeE` is the ITEM's own `esc` field (`Braid.lean:4930`) — a `ResidentCert` at cover
  `b.y + 2`, at the post-placement state, with populations already at `certY` — lowered onto
  the cap by `ResidentCert.lower_cover`.

So the escape plane the successor carries is not a fresh promise: it is the coverage the menu
already demanded of the item, retained instead of collapsed onto the perch. -/
theorem BraidSchedE.step_any {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ owed)
    (hc : BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b) :
    ∃ (es : List Event) (σ' : State) (owed' : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = σ.scaf ∧ σ'.feet = b.up ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        (min (b.y + 2) certY) certY σ' owed' := by
  obtain ⟨es, σ', owed', hrun, hbl, hbuilt', hscaf', hfeet', hbase'⟩ :=
    BraidSched.step habove hext hgood hconnS hdisj hrkL hW.base hc
  have hσ' : σ' = (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
    State.ext hbuilt' hscaf' hfeet'
  refine ⟨es, σ', owed', hrun, hbl, hbuilt', hscaf', hfeet',
    ⟨hbase', ?_, min_le_right _ _, ?_⟩⟩
  · rw [hfeet']
    simp only [Pos.up_y]
    exact le_min (by omega) hc.certLe
  · rw [hσ']
    exact hc.esc.lower_cover (min_le_left _ _)

/-- **Completion for the scaffold-free driver over the three-plane schedule.** This is
`BraidSched.complete_flat` generalized in two directions at once: the schedule is `BraidSchedE`,
carrying the escape plane `escY` between the perch and the delivery plane
(`σ.feet.y ≤ escY ≤ certY`, with `atop ≤ certY` from the base class) instead of the collapsed
`escY = certY = atop`; and the parking dispatch is the band `ParkedE` — the perch anywhere at or
below the anchor — instead of `LegacyParked`'s two admitted altitudes. The geometric hypotheses,
the measure, the scaffold-freeness premise and the conclusion are unchanged.

The proof is `BraidSched.complete_flat`'s skeleton verbatim over the two pieces above: the
measure induction, `progress` to name a next block, `step_any` to execute it, and the same
`(schematic \ σ.built).card` erase argument to feed the inductive hypothesis. It has NO hole
of its own — every gap is `progress`'s, and `progress` is an existential, so the class
preservation this driver iterates is `step_any`'s universal one.

`complete_flat_of_complete` below discharges non-vacuity: it exhibits the existing proven
driver `BraidSched.complete_flat` as this statement's diagonal instance
(`escY = certY = atop`, `ParkedE` from `LegacyParked`), so what is generalized is a statement
about a strictly larger class of schedules, not an empty or malformed one. -/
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
      (σ : State) (owed : Finset Pos → Finset Pos),
      (schematic \ σ.built).card ≤ n → σ.scaf = ∅ →
      BraidSchedE Ext schematic slices remaining W atop escY certY σ owed →
      ParkedE atop σ →
      ∃ es σ', WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = schematic ∧ blocky es := by
  intro n
  induction n with
  | zero =>
    intro remaining W atop escY certY σ owed hlen hscaf hW hparked
    have hall : schematic ⊆ σ.built := by
      intro q hq
      by_contra hqb
      have h1 := Finset.card_pos.mpr ⟨q, Finset.mem_sdiff.mpr ⟨hq, hqb⟩⟩
      omega
    exact ⟨[], σ, .nil hW.base.inv,
      Finset.Subset.antisymm hW.base.builtSub hall, blocky_nil⟩
  | succ n ih =>
    intro remaining W atop escY certY σ owed hlen hscaf hW hparked
    by_cases hne : remaining = []
    · subst hne
      have hall : schematic ⊆ σ.built := by
        intro q hq
        by_contra hqb
        obtain ⟨U, hU, -⟩ := hW.base.cover q hq hqb
        cases hU
      exact ⟨[], σ, .nil hW.base.inv,
        Finset.Subset.antisymm hW.base.builtSub hall, blocky_nil⟩
    · obtain ⟨T, b, remaining', hc⟩ :=
        BraidSchedE.progress habove hext hgood hconnS hdisj hrkP hrkL hscaf hW hparked hne
      obtain ⟨es₁, σ₁, owed₁, hrun₁, hbl₁, hbuilt₁, hscaf₁, hfeet₁, hW₁⟩ :=
        BraidSchedE.step_any habove hext hgood hconnS hdisj hrkL hW hc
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
      obtain ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩ :=
        ih remaining' (windowStep W b) (b.y + 1) (min (b.y + 2) (b.y + 1)) (b.y + 1) σ₁ owed₁
          hlen₁ (by rw [hscaf₁, hscaf]) hW₁ hparked₁
      exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, blocky_append hbl₁ hbl₂⟩

/-- **The existing driver, re-derived.** `BraidSched.complete_flat`'s exact statement — same
hypotheses, same conclusion — as a corollary of `BraidSchedE.complete` at `escY = certY = atop`.

The only work is `of_flat`'s band. `LegacyParked` is a disjunction: its left arm parks the feet
at the anchor (`σ.feet.y = atop`), its right arm one below it (`σ.feet.y + 1 = atop`, the pillar
follow-up), and both land inside `σ.feet.y ≤ atop ≤ σ.feet.y + 1`. The lower half is also the
whole of `ParkedE`, so the widened parking premise is discharged from the same rcases. -/
theorem complete_flat_of_complete {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices : List (Finset Pos)}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d) :
    ∀ (n : ℕ) (remaining : List (Finset Pos)) (W : Finset Pos) (atop : ℤ) (σ : State)
      (owed : Finset Pos → Finset Pos),
      (schematic \ σ.built).card ≤ n → σ.scaf = ∅ →
      BraidSched Ext schematic slices remaining W atop atop σ owed →
      LegacyParked Ext schematic slices remaining W atop σ →
      ∃ es σ', WalkRun Ext schematic (Inv schematic) σ es σ' ∧
        σ'.built = schematic ∧ blocky es := by
  intro n remaining W atop σ owed hlen hscaf hW hparked
  have hband : σ.feet.y ≤ atop ∧ atop ≤ σ.feet.y + 1 := by
    rcases hparked with hft | ⟨hlow, -⟩ <;> omega
  exact BraidSchedE.complete habove hext hgood hconnS hdisj hrkP hrkL
    n remaining W atop atop atop σ owed hlen hscaf
    (BraidSchedE.of_flat hW hband.1 hband.2) hband.1

/-- **THE HEADLINE. Anything on the menu is safe.**

From any state of the three-plane class, for ANY menu item — any pending slice `T`, any block
`b` of it, any certified plane `certY`, any post-list `remaining'` conforming to
`BraidConforming` — there is a legal, blocky, scaffold-neutral run that places exactly that
block, lands the player atop it, and leaves the state
*(a)* back inside the class, at the stepped window, the new anchor `b.y + 1`, the escape plane
retained at Java's cap `min (b.y + 2) certY`, and the delivery plane `certY`; parked
(`ParkedE`); and still scaffold-free; and
*(b)* still able to finish the schematic — a further legal blocky run from the successor state
whose built set is the whole schematic, and, appended, one such run from `σ` itself.

The item is a universally quantified hypothesis. Nothing in this statement or its proof names
a block: the choice belongs to the black-box strategy, and every conclusion holds for whatever
it chooses. That is the sentence "you can do anything from the menu and maintain all
invariants" — `step_any` is the invariant half, `complete` the completability half.

Menu non-emptiness is the SEPARATE claim `BraidSchedE.progress`, and it is the only admitted
one. Its convenient witness is confined to the existential it lives in; it can never be read
back out as "the block that was placed", because this theorem takes the item as an input. -/
theorem BraidSchedE.any_menu_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {atop escY certY₀ certY : ℤ} {σ : State} {b : Pos} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSchedE Ext schematic slices remaining W atop escY certY₀ σ owed)
    (hc : BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b) :
    ∃ (es : List Event) (σ' : State) (owed' : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      BraidSchedE Ext schematic slices remaining' (windowStep W b) (b.y + 1)
        (min (b.y + 2) certY) certY σ' owed' ∧
      ParkedE (b.y + 1) σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic ∧ blocky es') ∧
      (∃ (esAll : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic ∧ blocky esAll) := by
  obtain ⟨es, σ', owed', hrun, hbl, hbuilt', hscaf', hfeet', hW'⟩ :=
    BraidSchedE.step_any habove hext hgood hconnS hdisj hrkL hW hc
  have hscafE : σ'.scaf = ∅ := by rw [hscaf', hscaf]
  have hparked' : ParkedE (b.y + 1) σ' := by
    have hf : σ'.feet.y = b.y + 1 := by rw [hfeet']; simp only [Pos.up_y]
    change σ'.feet.y ≤ b.y + 1
    omega
  obtain ⟨es', σ'', hrun', hfin', hbl'⟩ :=
    BraidSchedE.complete habove hext hgood hconnS hdisj hrkP hrkL
      (schematic \ σ'.built).card remaining' (windowStep W b) (b.y + 1)
      (min (b.y + 2) certY) certY σ' owed' (le_refl _) hscafE hW' hparked'
  exact ⟨es, σ', owed', hrun, hbl, hbuilt', hscafE, hfeet', hW', hparked',
    ⟨es', σ'', hrun', hfin', hbl'⟩,
    ⟨es ++ es', σ'', hrun.append hrun', hfin', blocky_append hbl hbl'⟩⟩

#print axioms BraidConforming.retarget
#print axioms BraidSchedE.progress_park_of_anchorPerch
#print axioms BraidSchedE.progress_park_noperch
#print axioms BraidSchedE.progress_park
#print axioms BraidSchedE.progress
#print axioms BraidSchedE.progress_plane
#print axioms BraidSchedE.rebase
#print axioms BraidSchedE.step_any
#print axioms BraidSchedE.complete
#print axioms complete_flat_of_complete
#print axioms BraidSchedE.any_menu_safe

end Builder
