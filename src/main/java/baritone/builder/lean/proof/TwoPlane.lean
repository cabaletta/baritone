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
the item and may not read anything off it. Both are THEOREMS — the deep branch, the file's last
admission, closed on the min-level serve (`braid_min_serve`) — and the driver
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
statements — and both are now theorems:

* **`BraidSchedE.progress` — the menu is non-empty.** Existential: *some* legal next entry
  exists, as the widened menu `MenuE` — an ordinary item at its own certified plane, or a
  retained-altitude item with its re-anchored class. The witness may be picked for
  convenience; nothing downstream may assume it was the entry taken. It is proven FROM
  `BraidSchedE.progress_park`, whose last branch — the player strictly below the LIVE
  WORK's own delivery top, no perch there, and the top strictly above the exterior
  tower's cap (`BraidSchedE.progress_park_noperch_deep`) — is closed by the min-level
  serve: the anchor's own arithmetic is spent by `BraidSched.reanchor`, the capped
  no-perch case is the pin serve, and the deep case is `braid_min_serve` on the routed
  minimum (`pin_route`/`lateral_route`).
  `BraidSchedE.progress_plane` isolates the other widening and is a corollary of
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

/-- **A ready slice owes delivery at all.** Gates complete, and none of `deliv`'s four
suspension arms (`Braid.lean:4426-4432`) — which is also, verbatim, the premise set every
`ResidentCert` population arm carries (`Braid.lean:3237-3259`). A slice that fails any of
the five is excused from delivery at EVERY plane: `deliv` re-emits its own arm and the
certificate never asks. So it can never force the anchor upwards — in particular a slice
still gated on unbuilt schematic below it, however high it sits, is invisible here. -/
def Unsuspended (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (σ : State) (T : Finset Pos) : Prop :=
  Gates schematic σ.built T ∧
    ¬ Waiting schematic σ (T \ σ.built) ∧ ¬ SealedOn σ remaining T ∧
    ¬ Held Ext schematic slices remaining T ∧
    ¬ Frozen Ext schematic slices remaining σ.built T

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
  nothing stands, which also kills `committed` and `owedLive`;
* `escape` keeps the certificate's EXIT verbatim — the exit slot is spelled at the
  player's own `σ.feet.y + 1` and never mentions the anchor — and re-derives all three
  population arms at `A` the same way; those arms carry the four negations as premises, so
  they only ever ask about unsuspended slices.

This is the move that makes the anchor's slack irrelevant. The direction is not fixed: `A`
may be far below the class's `atop` (the inflated case) or above it (the case where the
player has climbed off the top of the live work, where taking `A := σ.feet.y` puts the
feet AT the anchor and the source theorem applies unchanged). -/
theorem BraidSched.reanchor {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY A : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hscaf : σ.scaf = ∅)
    (hbeg : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ A)
    (hunb : ∀ T ∈ remaining, ¬ Begun σ T → Unsuspended Ext schematic slices remaining σ T →
      lvl T ≤ A)
    (hW : BraidSched Ext schematic slices remaining W atop certY σ owed) :
    BraidSched Ext schematic slices remaining ∅ A A σ owed := by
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
      deliv := ?_
      committed := fun hne => absurd hne hflat
      owedLive := fun T hne => absurd (hW.owedLive T hne).1 hflat }
  · obtain ⟨e, hc, hf, hcov, -, -, -, he⟩ := hW.escape
    exact ⟨e, hc, hf, hcov,
      fun T hT hg hns hnw hnh hnf _ =>
        Or.inl (hup T hT ⟨hg, hnw, hns, hnh, hnf⟩ (hsv T hT hg hnw hns)),
      fun T hT hg hns hnw hnh hnf _ _ =>
        Or.inl (hup T hT ⟨hg, hnw, hns, hnh, hnf⟩ (hsv T hT hg hnw hns)),
      fun T hT hg hns hnw hnh hnf _ _ =>
        Or.inl (hup T hT ⟨hg, hnw, hns, hnh, hnf⟩ (hsv T hT hg hnw hns)), he⟩
  · intro T hT hg
    by_cases hw : Waiting schematic σ (T \ σ.built)
    · exact Or.inr (Or.inl hw)
    by_cases hs : SealedOn σ remaining T
    · exact Or.inr (Or.inr (Or.inl hs))
    by_cases hh : Held Ext schematic slices remaining T
    · exact Or.inr (Or.inr (Or.inr (Or.inl ⟨Or.inl hh, hsv T hT hg hw hs⟩)))
    by_cases hf : Frozen Ext schematic slices remaining σ.built T
    · exact Or.inr (Or.inr (Or.inr (Or.inl ⟨Or.inr hf, hsv T hT hg hw hs⟩)))
    · exact Or.inl (hup T hT ⟨hg, hw, hs, hh, hf⟩ (hsv T hT hg hw hs))

/-! ## The exterior tower, the teardown, and the frontier corridor

Relocation to ground level on the certificate, the exterior scaffold tower up to one
plane above a built frontier, its teardown, and the corridor floods (`Escape` at a
pending slice's reach and leave bands). These are the physical legs the deep branch's
perch constructions — `pin_route` and the min-level serve — ride on. -/

theorem scratch_gateBox_y {b q : Pos} (h : gateBox b q) : q.y = b.y - 1 ∨ q.y = b.y - 2 := by
  obtain ⟨c, hc, hq⟩ := h
  have hcy : c.y = b.y := by
    rcases hc with rfl | ⟨d, hd, rfl⟩
    · rfl
    · simp
  rcases hq with rfl | rfl
  · left; simp [hcy]
  · right; simp [hcy]; omega

/-- **The canonical relocation.** Any state with an escape certificate, a schematic-free
exterior and no standing scaffold puts the player at ground level in an exterior column by
a blocky walk-run.  Nothing about `σ.feet`'s altitude, the anchor, or the certified plane
is used: `ParkedE`'s missing lower bound costs the physics nothing. -/
theorem scratch_relocate {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {σ : State}
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hsub : σ.built ⊆ schematic) (hscaf : σ.scaf = ∅)
    (hI : Inv schematic σ) (hstance : ¬ σ.solid σ.feet)
    (hcert : EscapeCert Ext σ) :
    ∃ (es : List Event) (c₀ : ℤ × ℤ), Ext c₀ ∧
      WalkRun Ext schematic (Inv schematic) σ es ⟨σ.built, σ.scaf, colPos c₀ 0⟩ ∧
      blocky es := by
  obtain ⟨e, hclimb, hfe, hesc⟩ := hcert
  obtain ⟨es₁, hrun₁, hbl₁⟩ := climb_run (Ext := Ext) hI hclimb
  obtain ⟨c₀, hc₀, hwalk⟩ := hesc.walk_out
  have hfy : 0 ≤ σ.feet.y := by
    by_contra h
    exact hstance (Or.inl (by omega))
  have hey : (0 : ℤ) ≤ e.y := le_trans hfy hfe
  have hnb : ∀ yy : ℤ, colPos c₀ yy ∉ σ.built := fun yy h => hext c₀ hc₀ yy (hsub h)
  have hns : ∀ yy : ℤ, colPos c₀ yy ∉ σ.scaf := by
    intro yy h; rw [hscaf] at h; exact absurd h (by simp)
  have hI₁ : Inv schematic (⟨σ.built, σ.scaf, e⟩ : State) := ⟨hI.gateSound, hI.scafFree⟩
  have hwalk₁ : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) e (colPos c₀ 0) := by
    have h0 : Walk Ext (⟨σ.built, σ.scaf, e⟩ : State) (colPos e.col e.y) (colPos c₀ e.y) :=
      Walk.built_indifferent (σ := σ) (σ' := (⟨σ.built, σ.scaf, e⟩ : State)) rfl hwalk
    exact Walk.free h0 hc₀ hc₀ (by simpa using hey)
  have hstep : Step schematic (⟨σ.built, σ.scaf, e⟩ : State) (.returnManeuver (colPos c₀ 0))
      ⟨σ.built, σ.scaf, colPos c₀ 0⟩ := by
    refine Step.returnManeuver (by simpa using hey) ?_ ?_ (Or.inl (by norm_num))
    · rintro (h | h | h)
      · exact absurd h (by norm_num)
      · exact hnb 0 h
      · exact hns 0 h
    · rintro (h | h | h)
      · exact absurd h (by norm_num)
      · exact hnb 1 h
      · exact hns 1 h
  have hI₂ : Inv schematic (⟨σ.built, σ.scaf, colPos c₀ 0⟩ : State) :=
    ⟨hI.gateSound, hI.scafFree⟩
  have hj : Justified Ext (⟨σ.built, σ.scaf, e⟩ : State) (.returnManeuver (colPos c₀ 0)) :=
    Maneuver.walk hwalk₁
  refine ⟨es₁ ++ [.returnManeuver (colPos c₀ 0)], c₀, hc₀,
    hrun₁.append (.cons hI₁ hstep hj (.nil hI₂)), ?_⟩
  exact blocky_append hbl₁ (blocky_cons (fun _ _ => by simp) blocky_nil)

/-- **The exterior tower.** With every schematic cell below plane `L` already built, the
player standing at ground level in an exterior column raises a scaffold tower to feet plane
`k` for any `k ≤ L + 1`: the gate box of a scaffold at level `j ≤ L` only ever reaches
planes `j - 1, j - 2 < L`, and an exterior column holds nothing at all.  So the work
frontier's own perch plane is always attainable, from any starting altitude. -/
theorem scratch_tower {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos} {built : Finset Pos}
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hsub : built ⊆ schematic) {c₀ : ℤ × ℤ} (hc₀ : Ext c₀) {L : ℤ}
    (hL : ∀ q ∈ schematic, q.y < L → q ∈ built)
    (hgs : GateSound schematic (⟨built, ∅, colPos c₀ 0⟩ : State)) :
    ∀ k : ℕ, (k : ℤ) ≤ L + 1 →
      ∃ es : List Event,
        WalkRun Ext schematic (Inv schematic) ⟨built, ∅, colPos c₀ 0⟩ es
          ⟨built, (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)),
            colPos c₀ (k : ℤ)⟩ ∧
        blocky es := by
  have hnb : ∀ yy : ℤ, colPos c₀ yy ∉ built := fun yy h => hext c₀ hc₀ yy (hsub h)
  have hmem : ∀ (k : ℕ) (p : Pos),
      p ∈ (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)) →
      ∃ j : ℕ, j < k ∧ p = colPos c₀ (j : ℤ) := by
    intro k p hp
    obtain ⟨j, hj, rfl⟩ := Finset.mem_image.mp hp
    exact ⟨j, Finset.mem_range.mp hj, rfl⟩
  have hgate : ∀ j : ℕ, (j : ℤ) ≤ L → ∀ q ∈ schematic, gateBox (colPos c₀ (j : ℤ)) q →
      q ∈ built := by
    intro j hj q hq hg
    have h2 := scratch_gateBox_y hg
    refine hL q hq ?_
    have : (colPos c₀ (j : ℤ)).y = (j : ℤ) := rfl
    omega
  have hInv : ∀ k : ℕ, (k : ℤ) ≤ L + 1 →
      Inv schematic (⟨built, (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)),
        colPos c₀ (k : ℤ)⟩ : State) := by
    intro k hk
    constructor
    · intro s hs q hq hg
      rcases hs with hs | hs
      · exact hgs s (Or.inl hs) q hq hg
      · obtain ⟨j, hjk, rfl⟩ := hmem k s hs
        refine hgate j ?_ q hq hg
        have : (j : ℤ) < (k : ℤ) := by exact_mod_cast hjk
        omega
    · intro p hp
      obtain ⟨j, -, rfl⟩ := hmem k p hp
      exact hext c₀ hc₀ _
  intro k
  induction k with
  | zero =>
    intro _
    exact ⟨[], .nil (by simpa using hInv 0 (by omega)), blocky_nil⟩
  | succ k ih =>
    intro hk
    have hk1 : (k : ℤ) ≤ L + 1 := by push_cast at hk; omega
    have hkL : (k : ℤ) ≤ L := by push_cast at hk; omega
    obtain ⟨es, hrun, hbl⟩ := ih hk1
    have hne : ∀ (m : ℕ) (j : ℕ), j < k →
        colPos c₀ ((k : ℤ) + (m : ℤ)) ≠ colPos c₀ (j : ℤ) := by
      intro m j hj hcon
      have h1 : (k : ℤ) + (m : ℤ) = (j : ℤ) := congrArg Pos.y hcon
      have h2 : (j : ℤ) < (k : ℤ) := by exact_mod_cast hj
      have h3 : (0 : ℤ) ≤ (m : ℤ) := Int.ofNat_nonneg m
      omega
    have hbase : Step schematic
        (⟨built, (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)),
          colPos c₀ (k : ℤ)⟩ : State) .scaffold
        ⟨built, insert (colPos c₀ (k : ℤ))
          ((Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ))),
          (colPos c₀ (k : ℤ)).up⟩ := by
      refine Step.scaffold ?_ (hext c₀ hc₀ _) ?_ ?_ ?_ (hgate k hkL)
      · rintro (h | h | h)
        · exact absurd h (by simp)
        · exact hnb _ h
        · obtain ⟨j, hj, hjj⟩ := hmem k _ h
          exact hne 0 j hj (by simpa using hjj)
      · rcases Nat.eq_zero_or_pos k with rfl | hpos
        · exact Or.inl (by simp [Pos.down])
        · refine Or.inr (Or.inr ?_)
          refine Finset.mem_image.mpr ⟨k - 1, Finset.mem_range.mpr (by omega), ?_⟩
          have hc : ((k - 1 : ℕ) : ℤ) = (k : ℤ) - 1 := by
            have h1 : 1 ≤ k := hpos
            omega
          simp only [Pos.down, colPos, hc]
      · rintro (h | h | h)
        · exact absurd h (by simp [Pos.up]; omega)
        · exact hnb _ h
        · obtain ⟨j, hj, hjj⟩ := hmem k _ h
          have h1 : (k : ℤ) + 1 = (j : ℤ) := by simpa [Pos.up, colPos] using hjj
          have h2 : (j : ℤ) < (k : ℤ) := by exact_mod_cast hj
          omega
      · rintro (h | h | h)
        · exact absurd h (by simp [Pos.up]; omega)
        · exact hnb _ h
        · obtain ⟨j, hj, hjj⟩ := hmem k _ h
          have h1 : (k : ℤ) + 1 + 1 = (j : ℤ) := by simpa [Pos.up, colPos] using hjj
          have h2 : (j : ℤ) < (k : ℤ) := by exact_mod_cast hj
          omega
    have hins : insert (colPos c₀ (k : ℤ))
        ((Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)))
        = (Finset.range (k + 1)).image (fun j : ℕ => colPos c₀ (j : ℤ)) := by
      ext p
      simp only [Finset.mem_insert, Finset.mem_image, Finset.mem_range]
      constructor
      · rintro (rfl | ⟨j, hj, rfl⟩)
        · exact ⟨k, by omega, rfl⟩
        · exact ⟨j, by omega, rfl⟩
      · rintro ⟨j, hj, rfl⟩
        rcases Nat.lt_succ_iff_lt_or_eq.mp hj with h | rfl
        · exact Or.inr ⟨j, h, rfl⟩
        · exact Or.inl rfl
    have hfeet : (colPos c₀ (k : ℤ)).up = colPos c₀ ((k + 1 : ℕ) : ℤ) := by
      have hc : ((k + 1 : ℕ) : ℤ) = (k : ℤ) + 1 := by push_cast; ring
      simp [Pos.up, colPos, hc]
    rw [hins, hfeet] at hbase
    have hjs : Justified Ext (⟨built,
        (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)),
        colPos c₀ (k : ℤ)⟩ : State) Event.scaffold := trivial
    refine ⟨es ++ [.scaffold],
      hrun.append (.cons (hInv k hk1) hbase hjs (.nil (hInv (k + 1) hk))),
      blocky_append hbl (blocky_cons (fun _ _ => by simp) blocky_nil)⟩

/-- Shrinking the scaffold set preserves the run invariant: `GateSound` quantifies over
solids positively and `scafFree` over the scaffolds. -/
theorem inv_scaf_mono {schematic built S S' : Finset Pos} {f : Pos}
    (hsub : S' ⊆ S) (hI : Inv schematic (⟨built, S, f⟩ : State)) :
    Inv schematic (⟨built, S', f⟩ : State) := by
  constructor
  · intro s hs q hq hg
    refine hI.gateSound s ?_ q hq hg
    rcases hs with h | h
    · exact Or.inl h
    · exact Or.inr (hsub h)
  · intro p hp
    exact hI.scafFree p (hsub hp)

/-- **Any standing scaffold comes down, feet unmoved.** One `unscaffold` event per cell:
each is a legal `Step` with no side condition, each is trivially justified, and none of
them is a slice placement, so the run is blocky. -/
theorem scaf_teardown {Ext : ℤ × ℤ → Prop} {schematic built : Finset Pos} {f : Pos} :
    ∀ S : Finset Pos, Inv schematic (⟨built, S, f⟩ : State) →
      ∃ es, WalkRun Ext schematic (Inv schematic) ⟨built, S, f⟩ es ⟨built, ∅, f⟩ ∧
        blocky es := by
  classical
  intro S
  induction S using Finset.induction_on with
  | empty => exact fun hI => ⟨[], .nil hI, blocky_nil⟩
  | @insert a S ha ih =>
    intro hI
    obtain ⟨es, hrun, hbl⟩ := ih (inv_scaf_mono (Finset.subset_insert a S) hI)
    have hstep : Step schematic (⟨built, insert a S, f⟩ : State) (.unscaffold a)
        ⟨built, (insert a S).erase a, f⟩ :=
      Step.unscaffold (Finset.mem_insert_self a S)
    rw [Finset.erase_insert ha] at hstep
    exact ⟨.unscaffold a :: es, .cons hI hstep trivial hrun,
      blocky_cons (fun _ _ => by simp) hbl⟩

/-! # TARGET 1 — the frontier corridor

The claim under test: for a pending slice `T` at the MINIMUM unbuilt level, `PeelSoundBlk`
alone (no `Atomic`, no whole-slice unbuiltness) opens `T`'s leave band `lvl T + 1` in the
LIVE state.  The two ingredients are (i) the erased set of `T`'s leave round is unbuilt —
the block-granular twin of `PeelSoundB.reach_above` — and (ii) `T` is never its own
blocker, because a band-`(lvl T + 1)` peel demands a cell in rows `lvl T + 1` or
`lvl T + 2` and `T`'s cells all sit at `lvl T`.
-/

/-- **The leave band's erased set is unbuilt, block-granularly.** `PeelSoundB.reach_above`
(`Progress.lean:2413`) with `Atomic` deleted: a slice that erased before `T`'s leave round
has a strictly shallower peel in that band, so if any of its cells were built it would be
`Begun`, and `PeelSoundBlk` would floor `T`'s leave charge at that shallower peel.  The
`U ≠ W` side condition `PeelSoundBlk` carries (and `PeelSoundB` does not) is discharged by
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

/-! ## The class follows the perch

`AnchorPerch` asks for the class AT the moved stance. `BraidSched` reads `σ.feet` in
exactly two fields — `feetOK` and the certificate's departure — so the whole move costs
one stance-standability triple and one corridor: the certificate at the moved perch is
its own exit (`Climb.refl`) with that corridor, and its population arms are re-derived
at `A` exactly as `BraidSched.reanchor` derives them, off the same `Unsuspended`
dispatch. Everything else transports verbatim (built-set facts are definitional across
a feet move) or re-packs by the `.reperch` family. -/

/-- A retained clean fit reads the world, not the walker — the `Serviceable` member of
the `.reperch` family. -/
theorem Serviceable.reperch {schematic : Finset Pos} {σ : State} {f : Pos}
    {R : Finset Pos} (h : Serviceable schematic σ R) :
    Serviceable schematic ⟨σ.built, σ.scaf, f⟩ R := by
  obtain ⟨b, hb, sh, hfit, hclean⟩ := h
  exact ⟨b, hb, sh, hfit.reperch, hclean⟩

/-- **The diagonal class moves onto any standable, corridor-bearing stance at its own
anchor plane.** The perch's price list, in full: `feetOK` is the three stance conditions;
`escape` is the stance's own corridor — the moved certificate's exit is the perch itself
(`Climb.refl`), its cover `ê.y + 1 = A + 1` is reflexive, and its population arms are
re-derived at `A` from the class's own delivery arms exactly as `BraidSched.reanchor`
derives them (the covering hypotheses `hbeg`/`hunb` are world facts, so they hold
unchanged at the moved state); `deliv` is the same re-derivation; and every other field
is a statement about `σ.built` and `σ.scaf`, which the move leaves alone — definitionally
for the `def`-valued fields, by the `.reperch` re-packing for the `ShapeFits`-quantifying
ones. -/
theorem BraidSched.reperch {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {A : ℤ} {σ : State}
    {owed : Finset Pos → Finset Pos} {ê : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hscaf : σ.scaf = ∅)
    (hbeg : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ A)
    (hunb : ∀ T ∈ remaining, ¬ Begun σ T → Unsuspended Ext schematic slices remaining σ T →
      lvl T ≤ A)
    (hW : BraidSched Ext schematic slices remaining ∅ A A σ owed)
    (hy : ê.y = A)
    (hstand : σ.solid ê.down) (hcell : ¬ σ.solid ê) (hhead : ¬ σ.solid ê.up)
    (hesc : Escape Ext σ A ê.col) :
    BraidSched Ext schematic slices remaining ∅ A A ⟨σ.built, σ.scaf, ê⟩ owed := by
  classical
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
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
  have hup : ∀ T ∈ remaining, Unsuspended Ext schematic slices remaining σ T →
      Serviceable schematic σ (T \ σ.built) →
      DeliveredB Ext schematic (⟨σ.built, σ.scaf, ê⟩ : State) A ∅ (T \ σ.built) :=
    fun T hT hU hs =>
      Or.inl (walkReach_of_serviceable habove hW.builtSub hscaf (hgood T (hW.rsub T hT))
        (hbeg T hT) (fun hnb => hunb T hT hnb hU) hs.reperch)
  refine
    { hW with
      inv := ⟨hW.inv.gateSound, hW.inv.scafFree⟩
      feetOK := ⟨hstand, hcell, hhead⟩
      escape := ?_
      deliv := ?_
      committed := fun hne => absurd hne hflat
      owedLive := fun T hne => absurd (hW.owedLive T hne).1 hflat }
  · exact ⟨ê, Climb.refl, le_refl _, le_refl _,
      fun T hT hg hns hnw hnh hnf _ =>
        Or.inl (hup T hT ⟨hg, fun hw => hnw hw.reperch, hns, hnh, hnf⟩
          (hsv T hT hg (fun hw => hnw hw.reperch) hns)),
      fun T hT hg hns hnw hnh hnf _ _ =>
        Or.inl (hup T hT ⟨hg, fun hw => hnw hw.reperch, hns, hnh, hnf⟩
          (hsv T hT hg (fun hw => hnw hw.reperch) hns)),
      fun T hT hg hns hnw hnh hnf _ _ =>
        Or.inl (hup T hT ⟨hg, fun hw => hnw hw.reperch, hns, hnh, hnf⟩
          (hsv T hT hg (fun hw => hnw hw.reperch) hns)),
      by
        rw [hy]
        exact Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, σ.scaf, ê⟩) rfl hesc⟩
  · intro T hT hg
    by_cases hw : Waiting schematic σ (T \ σ.built)
    · exact Or.inr (Or.inl hw.reperch)
    by_cases hs : SealedOn σ remaining T
    · exact Or.inr (Or.inr (Or.inl hs))
    by_cases hh : Held Ext schematic slices remaining T
    · exact Or.inr (Or.inr (Or.inr (Or.inl ⟨Or.inl hh, (hsv T hT hg hw hs).reperch⟩)))
    by_cases hf : Frozen Ext schematic slices remaining σ.built T
    · exact Or.inr (Or.inr (Or.inr (Or.inl ⟨Or.inr hf, (hsv T hT hg hw hs).reperch⟩)))
    · exact Or.inl (hup T hT ⟨hg, hw, hs, hh, hf⟩ (hsv T hT hg hw hs))

/-- **A standable, corridor-bearing stance at the anchor plane, within the exterior
tower's cap, IS an `AnchorPerch`.** The class at the moved stance is
`BraidSched.reperch`; the run is the four legs the tower machinery supplies — relocate
on the certificate to ground level at an exterior column (`scratch_relocate`), tower to
feet plane `A` (`scratch_tower`, which is where the cap `A ≤ M + 1` over the built
frontier `M` is spent), one level returnManeuver along the stance's corridor onto the stance
(`Escape.walk_in` justifies it as a `Maneuver`; the landing's footing, cell and head are
the stance conditions, and the tower's own cells all sit strictly below plane `A`), and
teardown (`scaf_teardown`), which restores `σ.scaf = ∅` so the run is scaffold-neutral
exactly as `AnchorPerch` spells it. -/
theorem anchorPerch_of_stance {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {A M : ℤ} {σ : State}
    {owed : Finset Pos → Finset Pos} {ê : Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hscaf : σ.scaf = ∅)
    (hbeg : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ A)
    (hunb : ∀ T ∈ remaining, ¬ Begun σ T → Unsuspended Ext schematic slices remaining σ T →
      lvl T ≤ A)
    (hW : BraidSched Ext schematic slices remaining ∅ A A σ owed)
    (hy : ê.y = A)
    (hstand : σ.solid ê.down) (hcell : ¬ σ.solid ê) (hhead : ¬ σ.solid ê.up)
    (hesc : Escape Ext σ A ê.col)
    (hbelow : ∀ q ∈ schematic, q.y < M → q ∈ σ.built) (hcap : A ≤ M + 1) :
    AnchorPerch Ext schematic slices remaining ∅ A σ owed := by
  classical
  have hŴ := BraidSched.reperch habove hgood hscaf hbeg hunb hW hy hstand hcell hhead hesc
  obtain ⟨es₁, c₀, hc₀, hrun₁, hbl₁⟩ :=
    scratch_relocate hext hW.builtSub hscaf hW.inv hW.feetOK.2.1 hW.escape.toEscapeCert
  rw [hscaf] at hrun₁
  have hgs : GateSound schematic (⟨σ.built, ∅, colPos c₀ 0⟩ : State) := by
    intro s hs q hq hg
    refine hW.inv.gateSound s ?_ q hq hg
    rcases hs with hs | hs
    · exact Or.inl hs
    · exact absurd hs (by simp)
  have hA0 : 0 ≤ A := by
    by_contra h
    exact hcell (Or.inl (by omega))
  set k : ℕ := A.toNat with hkdef
  have hkval : (k : ℤ) = A := by rw [hkdef]; omega
  obtain ⟨es₂, hrun₂, hbl₂⟩ :=
    scratch_tower (Ext := Ext) hext hW.builtSub hc₀ hbelow hgs k (by omega)
  set S_t : Finset Pos := (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ)) with hSt
  have hStlow : ∀ p ∈ S_t, p.y < A := by
    intro p hp
    rw [hSt] at hp
    obtain ⟨j, hj, rfl⟩ := Finset.mem_image.mp hp
    have h1 : (j : ℤ) < (k : ℤ) := by exact_mod_cast Finset.mem_range.mp hj
    have h2 : (colPos c₀ (j : ℤ)).y = (j : ℤ) := rfl
    omega
  have hIt : Inv schematic (⟨σ.built, S_t, colPos c₀ (k : ℤ)⟩ : State) :=
    (hrun₁.append hrun₂).last_inv
  have hesc_t : Escape Ext (⟨σ.built, S_t, colPos c₀ (k : ℤ)⟩ : State) A ê.col :=
    Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, S_t, colPos c₀ (k : ℤ)⟩) rfl hesc
  have hêeq : colPos ê.col A = ê := by
    ext <;> simp [hy]
  have hwalk : Walk Ext (⟨σ.built, S_t, colPos c₀ (k : ℤ)⟩ : State)
      (colPos c₀ (k : ℤ)) ê := by
    rw [← hêeq]
    exact hesc_t.walk_in hc₀ (by exact le_of_eq hkval.symm)
  have hstep : Step schematic (⟨σ.built, S_t, colPos c₀ (k : ℤ)⟩ : State)
      (.returnManeuver ê) ⟨σ.built, S_t, ê⟩ := by
    refine Step.returnManeuver ?_ ?_ ?_ ?_
    · change ê.y ≤ (k : ℤ)
      omega
    · rintro (h | h | h)
      · exact hcell (Or.inl h)
      · exact hcell (Or.inr (Or.inl h))
      · have h1 := hStlow ê h
        omega
    · rintro (h | h | h)
      · exact hhead (Or.inl h)
      · exact hhead (Or.inr (Or.inl h))
      · have h1 := hStlow ê.up h
        simp only [Pos.up_y] at h1
        omega
    · rcases hstand with h | h | h
      · exact Or.inl h
      · exact Or.inr (Or.inl h)
      · rw [hscaf] at h
        exact absurd h (by simp)
  have hIe : Inv schematic (⟨σ.built, S_t, ê⟩ : State) := ⟨hIt.gateSound, hIt.scafFree⟩
  obtain ⟨es₃, hrun₃, hbl₃⟩ := scaf_teardown (Ext := Ext) (schematic := schematic) S_t hIe
  have hstate : (⟨σ.built, σ.scaf, ê⟩ : State) = ⟨σ.built, ∅, ê⟩ := by rw [hscaf]
  refine ⟨ê, (es₁ ++ es₂) ++ (Event.returnManeuver ê :: es₃), hy, hŴ, ?_, ?_⟩
  · rw [hstate]
    exact (hrun₁.append hrun₂).append
      (WalkRun.cons hIt hstep (Maneuver.walk hwalk) hrun₃)
  · exact blocky_append (blocky_append hbl₁ hbl₂)
      (blocky_cons (fun _ _ => by simp) hbl₃)

/-! ## The widened menu, the towered entry route, and the feet-free entry

Three pieces the residues ride on.

`MenuE` is the conclusion shape the progress chain now produces. Its first arm is the
ordinary braid item at an EXISTENTIAL certified plane — `BraidConforming.guard`
(`Braid.lean:4862`) concludes at the ITEM'S OWN `certY`, with `certLe : b.y + 1 ≤ certY` a
lower bound only, and `BraidMenu` (`Braid.lean:4977`) quantifies that plane existentially,
so this arm is a menu item on the nose. The second arm is the retained-altitude block item
(`RetainedBlockConforming`, `Braid.lean:6550`) packaged WITH a diagonal class at its own
retained anchor, which is exactly what its step theorem consumes
(`BraidSched.stepBlockRetained`, `Braid.lean:7487`). The retained arm is deliberately
window-free (`∅`) and anchor-existential: it is produced only by the re-anchored dispatch,
where the window is empty and the anchor is the live top.

`pin_route` is the physical serve of an untouched slice from BELOW: relocate on the
certificate, tower to the slice's own level (capped by the frontier fact at `Lm`), tear the
tower down again, walk the slice's reach-band corridor in, mount the fit's ground stance,
and place — a `PlacedRun` from the class's own scaffold-free state. Unlike
`frontier_place` it needs neither everything-below-`lvl T`-built nor feet at the LEAVE
plane: the block's gates are the slice's own (`Gates`), the fit's cell gates are the
`Serviceable` witness's own cleanliness, and a ground stance is entered from the REACH band
(`mount` spends the one terminal drop), so feet plane `lvl T` — one lower than
`frontier_place`'s — suffices, which is what lets the tower cap `lvl T ≤ Lm + 1` cover an
attaining slice one level over the frontier.

`braid_entry_routed` is `braid_entry` (`Braid.lean:10867`) with the player deleted: the
route arrives as a hypothesis (`PlacedRun`, supplied here by `pin_route`) instead of being
walked from the feet, and the dispatch is pinned to the below-entrant arm (`hbelow`/`hmax`
— the entered slice tops the ready set). Everything after `braid_entry`'s route derivation
(`Braid.lean:11409-12030`) is feet-free — the guard, continuation, wake, unseal and
certificate constructions are all judged at the forced landing `⟨insert b σ.built, σ.scaf,
b.up⟩` — and is reproduced here verbatim with the feet-reading branches deleted. -/

/-- **The widened menu.** An ordinary item at its own certified plane, or a
retained-altitude block item carried with the diagonal class at its retained anchor. -/
abbrev MenuE (Ext : ℤ × ℤ → Prop) (schematic : Finset Pos)
    (slices remaining : List (Finset Pos)) (owed : Finset Pos → Finset Pos)
    (W : Finset Pos) (σ : State) : Prop :=
  (∃ T b remaining' certY,
    BraidConforming Ext schematic slices remaining remaining' owed W certY σ T b) ∨
  (∃ A' T b remaining' certY,
    BraidSched Ext schematic slices remaining ∅ A' A' σ owed ∧
    RetainedBlockConforming Ext schematic slices remaining remaining' owed ∅ A' certY
      σ T b)

/-- **The towered entry route.** An untouched, gates-complete pending slice with a clean
fit gives up one block by a blocky, scaffold-neutral run from the class's own state,
provided its level sits within one plane of a frontier `Lm` below which everything is
built (the exterior tower's cap). The tower is torn down BEFORE the walk-in: the walk and
the mount run at the state `⟨σ.built, ∅, ·⟩`, which is `σ` with the feet moved, so the
`Serviceable` fit and the reach-band corridor transport verbatim (`ShapeFits.reperch`;
`Escape` never reads the feet), and no tower cell can dirty the fit. -/
theorem pin_route {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY₀ Lm : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos} {T : Finset Pos} {dP : ℕ}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop certY₀ σ owed)
    (hgoodT : GoodSlice schematic T) (hconnT : SliceConn T)
    (hT : T ∈ remaining)
    (hTun : ∀ p ∈ T, p ∉ σ.built)
    (hgT : Gates schematic σ.built T)
    (hP : HasPeel Ext schematic slices (lvl T) T dP)
    (hbelow : ∀ q ∈ schematic, q.y < Lm → q ∈ σ.built)
    (hcap : lvl T ≤ Lm + 1)
    (hserv : Serviceable schematic σ (T \ σ.built)) :
    ∃ b ∈ T, b ∉ σ.built ∧ PlacedRun Ext schematic σ b := by
  classical
  have hTsub : ∀ q ∈ T, q ∈ schematic := hgoodT.sub
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have h0T : 0 ≤ lvl T := by
    obtain ⟨p, hp⟩ := hgoodT.nonempty
    have h1 := habove p (hTsub p hp)
    have h2 := hTlev p hp
    omega
  obtain ⟨bb, hbb, sh, hfit, hclean⟩ := hserv
  obtain ⟨hbbT, hbbnb⟩ := Finset.mem_sdiff.mp hbb
  have hby : bb.y = lvl T := hTlev bb hbbT
  have hground : (sh.support bb).y < bb.y := by
    rcases hfit.ground_or_scaf_lateral habove hW.builtSub hbbT hTsub hTun
        hgoodT.closed with hg | hsc
    · exact hg
    · exfalso
      rw [hscaf] at hsc
      exact Finset.notMem_empty _ hsc.1
  -- leg 1: relocate to ground level in an exterior column
  obtain ⟨es₁, c₀, hc₀, hrun₁, hbl₁⟩ :=
    scratch_relocate hext hW.builtSub hscaf hW.inv hW.feetOK.2.1
      hW.escape.toEscapeCert
  rw [hscaf] at hrun₁
  -- leg 2: tower to feet plane `lvl T`, within the frontier cap
  have hgs : GateSound schematic (⟨σ.built, ∅, colPos c₀ 0⟩ : State) := by
    intro s hs q hq hg
    refine hW.inv.gateSound s ?_ q hq hg
    rcases hs with hs | hs
    · exact Or.inl hs
    · exact absurd hs (by simp)
  set k : ℕ := (lvl T).toNat with hkdef
  have hkval : (k : ℤ) = lvl T := by rw [hkdef]; omega
  obtain ⟨es₂, hrun₂, hbl₂⟩ :=
    scratch_tower (Ext := Ext) hext hW.builtSub hc₀ hbelow hgs k (by omega)
  set S_t : Finset Pos := (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ))
    with hSt
  -- leg 3: the tower comes down before the walk, so the fit sees no scaffold at all
  have hIt : Inv schematic (⟨σ.built, S_t, colPos c₀ (k : ℤ)⟩ : State) :=
    (hrun₁.append hrun₂).last_inv
  obtain ⟨es₃, hrun₃, hbl₃⟩ := scaf_teardown (Ext := Ext) (schematic := schematic) S_t hIt
  have hI₄ : Inv schematic (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State) := hrun₃.last_inv
  -- leg 4: the reach-band corridor, the porch beside the block, the mount, the entry
  obtain ⟨q₀, hq₀T, hesc₀⟩ :=
    peel_enter (σ := (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State)) hI₄.gateSound
      hW.builtSub hext h0T hTsub hTlev hTun hP
      (peelSoundBlk_reach_erased hW.psound hT hTlev hP)
  obtain ⟨n, hadjn, hescn⟩ :=
    porch_exists hI₄.gateSound hext h0T hTsub hTlev hTun hq₀T
      (hconnT q₀ hq₀T bb hbbT) hesc₀
  have hfit' : ShapeFits schematic (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State) bb sh := by
    have h := hfit.reperch (f := colPos c₀ (k : ℤ))
    rwa [hscaf] at h
  have hwalk : Walk Ext (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State)
      (colPos c₀ (k : ℤ)) (colPos n (lvl T)) :=
    hescn.walk_in (p := colPos c₀ (k : ℤ)) hc₀ (by change lvl T ≤ (k : ℤ); omega)
  have hman : Maneuver Ext (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State)
      (colPos c₀ (k : ℤ)) ((sh.support bb).up) :=
    mount hI₄ habove hfit' hbbT hTsub hTlev hTun hground hadjn hwalk
  have hairb : ¬ (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State).solid bb := by
    rintro (h | h | h)
    · have := habove bb (hTsub bb hbbT)
      omega
    · exact hbbnb h
    · exact absurd h (by simp)
  obtain ⟨es₄, σ', hrun₄, hb₄, hf₄, hs₄, hbl₄, es₀, hes, hnone⟩ :=
    hfit'.placeEntryBlock habove (hTsub bb hbbT) hairb
      (fun r hr hgr => hgT.1 bb hbbT r hr hgr) hclean hI₄
      (by change (sh.support bb).y < (k : ℤ); omega)
  have hrun₄' : WalkRun Ext schematic (Inv schematic)
      ⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ es₄ σ' :=
    hes ▸ WalkRun.of_head_walk (hes ▸ hrun₄) hman hnone
  refine ⟨bb, hbbT, hbbnb, (es₁ ++ es₂) ++ (es₃ ++ es₄), σ',
    (hrun₁.append hrun₂).append (hrun₃.append hrun₄'), hb₄, hf₄,
    hs₄.trans hscaf.symm, ?_⟩
  exact blocky_append (blocky_append hbl₁ hbl₂) (blocky_append hbl₃ hbl₄)

/-- **The feet-free fresh entry.** `braid_entry` (`Braid.lean:10867`) with the route a
HYPOTHESIS and the dispatch pinned to the below-entrant arm: an untouched, gates-complete,
unheld, unfrozen, unsealed pending slice that TOPS the ready set (`hbelow`/`hmax`) and
carries a `PlacedRun` to one of its blocks is served, and the item is the ordinary braid
item at the landing plane `b.y + 1`. The proof is `braid_entry`'s own item construction
(`Braid.lean:11409-12030`) verbatim — every field is judged at the forced landing
`⟨insert b σ.built, σ.scaf, b.up⟩`, never at the player — with the route derivation
replaced by the hypothesis and the at-the-feet dispatch branches deleted. `hW`'s anchor and
certified plane are UNCONSTRAINED: no field of the construction reads them (the class
supplies only its ledger, reserve, soundness and delivery-serviceability projections). -/
theorem braid_entry_routed {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W T : Finset Pos} {atop certY₀ : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hW : BraidSched Ext schematic slices remaining W atop certY₀ σ owed)
    (hcov : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ GapSeeded Ext schematic slices T' →
      PillaredMint schematic σ (T' \ σ.built) → lvl T' ≤ lvl T + 1)
    (hcovS : ∀ w ∈ T, w ∉ σ.built →
      ∀ T' ∈ remaining, Gates schematic (insert w σ.built) T' →
        ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T' →
        ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built) →
        ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T' →
        ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T))
          (insert w σ.built) T' →
        ∀ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built) h →
        DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
          (windowStep W w) (T' \ insert w σ.built) ∨ h ≤ w.y + 1 ∨
        (lvl T' ≤ w.y + 2 ∧ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
          (T' \ insert w σ.built)))
    (hcorner : ∀ w ∈ T, ∀ T'' ∈ remaining, T'' ≠ T →
      Gates schematic (insert w σ.built) T'' →
      ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T'' →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert w σ.built) T'' →
      (SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T'' ∨
        Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining (insert w σ.built) T'' ∨
        ¬ Gates schematic σ.built T'') →
      (∃ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) h ∧ w.up.y < h) →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T'' \ insert w σ.built) →
      ¬ PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) →
      ¬ WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) (w.y + 1) →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
        (windowStep W w) (T'' \ insert w σ.built))
    (hT : T ∈ remaining)
    (hTun : ∀ p ∈ T, p ∉ σ.built)
    (hgT : Gates schematic σ.built T (owed T) σ.scaf)
    (hnhT : ¬ Held Ext schematic slices remaining T)
    (hnfT : ¬ Frozen Ext schematic slices remaining σ.built T)
    (hnoseal : ∀ C ∈ remaining, C ≠ T → Begun σ C →
      ∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q)
    (hbelow : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T)
    (hmax : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T)
    (hroute : ∃ b ∈ T, b ∉ σ.built ∧ PlacedRun Ext schematic σ b) :
    ∃ b remaining', BraidConforming Ext schematic slices remaining remaining' owed W
      (b.y + 1) σ T b := by
  classical
  -- the migrant dispatch: mint arms and window walk-reaches by cases, the residue
  -- through the corner — `DeliveredB`'s WalkReach half absorbs the window case
  have h_remint : ∀ w ∈ T, ∀ T'' ∈ remaining, T'' ≠ T →
      Gates schematic (insert w σ.built) T'' →
      ¬ SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ (remaining.filter (· ≠ T)) T'' →
      ¬ Waiting schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (T'' \ insert w σ.built) →
      ¬ Held Ext schematic slices (remaining.filter (· ≠ T)) T'' →
      ¬ Frozen Ext schematic slices (remaining.filter (· ≠ T)) (insert w σ.built) T'' →
      (SealedOn ⟨insert w σ.built, σ.scaf, w.up⟩ remaining T'' ∨
        Held Ext schematic slices remaining T'' ∨
        Frozen Ext schematic slices remaining (insert w σ.built) T'') →
      ∀ h, StandingDep schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) h →
      w.up.y < h →
      DeliveredB Ext schematic ⟨insert w σ.built, σ.scaf, w.up⟩ (w.y + 1)
        (windowStep W w) (T'' \ insert w σ.built) ∨
      PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) := by
    intro w hwX T'' hT''r hne hg hnsl hnw hnh hnf hsusp h hSD hlt
    by_cases hpm : PillaredMint schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built)
    · exact Or.inr hpm
    by_cases hwr : WalkReach schematic ⟨insert w σ.built, σ.scaf, w.up⟩
        (T'' \ insert w σ.built) (w.y + 1)
    · exact Or.inl (Or.inl hwr)
    exact Or.inl (hcorner w hwX T'' hT''r hne hg hnsl hnh hnf
      (hsusp.imp id (fun x => x.imp id Or.inl)) ⟨h, hSD, hlt⟩ hnw hpm hwr)
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTsub : ∀ p ∈ T, p ∈ schematic := hgoodT.sub
  have hTlev : ∀ p ∈ T, p.y = lvl T := hgoodT.lvl_lev
  have hconnT : SliceConn T := hconnS T hTs
  have h0T : 0 ≤ lvl T := by
    obtain ⟨p, hp⟩ := hgoodT.nonempty
    have h1 := habove p (hTsub p hp)
    have h2 := hTlev p hp
    omega
  -- the untouched reserve keeps a holder other than the entered slice: below the
  -- entrant the alternative is a pristine freeze of the witness
  have hsepT : ∀ R ∈ remaining, DangerHold Ext schematic slices remaining R →
      (∃ bR ∈ R, ∃ cP, inPlus bR cP ∧ cP.down ∈ schematic ∧ cP.down ∉ σ.built ∧
        ∃ E ∈ remaining, cP.down ∈ E ∧ ¬ Begun σ E ∧ E ≠ T) ∨
      GapSeeded Ext schematic slices R := by
    intro R hRr hd
    rcases hW.sep R hRr hd with
      ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun⟩ | hs
    · by_cases hET : E = T
      · have hsT : cP.down ∈ T := hET ▸ hsE
        have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
        have h2 := hTlev cP.down hsT
        by_cases hout : ∃ bR' ∈ R, ∃ cP', inPlus bR' cP' ∧ cP'.down ∈ schematic ∧
            cP'.down ∉ σ.built ∧ cP'.down ∉ T
        · obtain ⟨bR', hbR', cP', hplus', hcs', hsnb', hnT⟩ := hout
          obtain ⟨E', hE', hsE'⟩ := hW.cover cP'.down hcs' hsnb'
          have hE'T : E' ≠ T := fun h => hnT (h ▸ hsE')
          have hE'un : ¬ Begun σ E' := by
            intro hbeg
            have h1 := hbelow E' hE' hE'T hbeg
            have hsy' := reserved_below hbR' (hgood R (hW.rsub R hRr)).lvl_lev hplus'
            have h3 := (hgood E' (hW.rsub E' hE')).lvl_lev cP'.down hsE'
            omega
          exact Or.inl ⟨bR', hbR', cP', hplus', hcs', hsnb', E', hE', hsE',
            hE'un, hE'T⟩
        · by_cases hseed : GapSeeded Ext schematic slices R
          · exact Or.inr hseed
          · exfalso
            push Not at hout
            obtain ⟨U₀, hU₀r, hdrU₀⟩ := hd
            obtain ⟨rr, dd, hp1, hU₀lev, hp3, hp4⟩ := hdrU₀
            have hU₀T : U₀ ≠ T := by
              rintro rfl
              have := hU₀lev cP.down hsT
              omega
            have hRT : R ≠ T := by
              rintro rfl
              omega
            exact hnfT ⟨R, hRr, hRT, ⟨U₀, hU₀r, hU₀T, rr, dd, hp1, hU₀lev, hp3, hp4⟩,
              ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT⟩, hout, hseed⟩
      · exact Or.inl ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun, hET⟩
    · exact Or.inr hs
  -- the entry block and the run placing it: the hypothesis, not the feet
  obtain ⟨b, hbT, hbnb, hroute⟩ := hroute
  have hby : b.y = lvl T := hTlev b hbT
  have hbschem : b ∈ schematic := hTsub b hbT
  have hbSub' : insert b σ.built ⊆ schematic :=
    Finset.insert_subset_iff.mpr ⟨hbschem, hW.builtSub⟩
  -- the fresh escape and corridor over the entered slice's open top
  have htopsT : ∀ p ∈ T, p.up ∉ σ.built ∧ p.up.up ∉ σ.built :=
    fun p hp => tops_air_of_unbuilt hW.inv (hTsub p hp) (hTun p hp)
  have htops' : ∀ p ∈ T, p.up ∉ insert b σ.built ∧ p.up.up ∉ insert b σ.built := by
    intro p hp
    have h1 := hTlev p hp
    refine ⟨fun h => ?_, fun h => ?_⟩
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact (htopsT p hp).1 h
    · rcases Finset.mem_insert.mp h with heq | h
      · exact absurd heq (Pos.ne_of_y (by simp only [Pos.up_y]; omega))
      · exact (htopsT p hp).2 h
  have hopen' : ∀ p ∈ T,
      openCol (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1) p.col := by
    intro p hp
    refine ⟨by omega, ?_, ?_⟩
    · rw [colPos_up_of_lev (hTlev p hp)]
      exact (htops' p hp).1
    · rw [colPos_upup_of_lev (hTlev p hp)]
      exact (htops' p hp).2
  obtain ⟨dX', hdX'⟩ := hrkL T hTs
  obtain ⟨c, c', hfl, hadj, q₀, hq₀X, hq₀c⟩ := hdX'.1
  have hE : ∀ p ∈ erasedUpTo Ext schematic slices (lvl T + 1) dX',
      p ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built := by
    intro p hp
    obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hp
    have hSX : S' ≠ T := by
      rintro rfl
      obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
      have := hTlev q₂ hq₂
      omega
    intro hpb
    rcases Finset.mem_insert.mp hpb with rfl | hpb
    · exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hbT
    · have hch : Charges Ext schematic slices (lvl T + 1) T dX' :=
        Or.inr ⟨fun q₂ hq₂ => by have := hTlev q₂ hq₂; omega, hdX'⟩
      have := hW.psound S' hS's ⟨p, hpS', hpb⟩ (lvl T + 1) p' hpeel' T hT
        (fun h => hSX h.symm) dX' hch
      omega
  have hesc0 : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1) c :=
    hfl.escape (by omega) hbSub' hE hext
  have hescq₀ : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1)
      q₀.col :=
    .step hesc0 (by rw [hq₀c]; exact hadj) (hopen' q₀ hq₀X)
  have hescw : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (lvl T + 1)
      b.col :=
    escape_along_top hopen' (hconnT q₀ hq₀X b hbT) hescq₀
  have hmintA : ∀ T'' ∈ remaining, Gates schematic (insert b σ.built) T'' →
      ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State) remaining T'' →
      ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T'' \ insert b σ.built) →
      ¬ Held Ext schematic slices remaining T'' →
      ¬ Frozen Ext schematic slices remaining (insert b σ.built) T'' →
      ¬ GapSeeded Ext schematic slices T'' →
      PillaredMint schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T'' \ insert b σ.built) →
      DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
        (windowStep W b) (T'' \ insert b σ.built) ∨ lvl T'' ≤ b.y + 1 :=
    block_resident_dispatch (Q := fun U => ¬ GapSeeded Ext schematic slices U)
      (B := b.y + 1) hW.inv.gateSound (hTsub b hbT) (hTun b hbT)
      (fun h => hW.inv.scafFree b h (hTsub b hbT)) (habove b (hTsub b hbT)) (le_refl _)
      (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
      (fun U hU => (hgood U (hW.rsub U hU)).closed)
      hW.begunGates mem_windowStep_self
      (by rw [show b.y + 1 = lvl T + 1 by rw [hTlev b hbT]]; exact hescw)
      (fun U hU hg hnw hnsl hnh hnf hngs' hpp => Or.inr (by
        rw [show b.y + 1 = lvl T + 1 by rw [hTlev b hbT]]
        exact hcov U hU hg hnw hnsl hnh hnf hngs' hpp))
  have hgsCov : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      GapSeeded Ext schematic slices T' →
      PillaredMint schematic σ (T' \ σ.built) →
      DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
        (windowStep W b) (T' \ σ.built) ∨ lvl T' ≤ b.y + 2 := by
    intro T' hT'r hg hnw hnsl hnh hnf hgs' hpp
    have hwy : b.y = lvl T := hTlev b hbT
    by_cases hTT : T' = T
    · exact Or.inr (by subst hTT; omega)
    · exact Or.inr (by have := hmax T' hT'r hg hnw hnsl hnh hnf; omega)
  have hgsC : ∀ T'' ∈ remaining, Gates schematic (insert b σ.built) T'' →
      ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State) remaining T'' →
      ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T'' \ insert b σ.built) →
      ¬ Held Ext schematic slices remaining T'' →
      ¬ Frozen Ext schematic slices remaining (insert b σ.built) T'' →
      GapSeeded Ext schematic slices T'' →
      PillaredMint schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        (T'' \ insert b σ.built) →
      DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State) (b.y + 1)
        (windowStep W b) (T'' \ insert b σ.built) ∨ lvl T'' ≤ b.y + 2 :=
    block_resident_dispatch (Q := fun U => GapSeeded Ext schematic slices U)
      (B := b.y + 2) hW.inv.gateSound (hTsub b hbT) (hTun b hbT)
      (fun h => hW.inv.scafFree b h (hTsub b hbT)) (habove b (hTsub b hbT)) (by omega)
      (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
      (fun U hU => (hgood U (hW.rsub U hU)).closed)
      hW.begunGates mem_windowStep_self
      (by rw [show b.y + 1 = lvl T + 1 by rw [hTlev b hbT]]; exact hescw)
      hgsCov
  have hesc' : ResidentCert Ext schematic slices remaining (windowStep W b) (b.y + 1)
      (b.y + 2) ⟨insert b σ.built, σ.scaf, b.up⟩ := by
    have hEwup : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
        b.up.y b.up.col := by
      rw [Pos.up_col, show (b.up : Pos).y = lvl T + 1 by simp only [Pos.up_y]; omega]
      exact hescw
    refine ⟨b.up, Climb.refl, le_refl _, by simp only [Pos.up_y]; omega,
      ?_, ?_, ?_, hEwup⟩
    · rintro T' hT'r hg' hnsl' hnw' hnh' hnf' ⟨hpl, hSD⟩
      rcases hcovS b hbT hbnb T' hT'r hg' (fun hsl => hnsl' hsl.of_filter) hnw'
          (fun hH => hnh' hH.of_filter) (fun hF => hnf' hF.of_filter) hpl hSD with
        hDel | hb' | ⟨hbnd, hPM⟩
      · exact Or.inl hDel
      · exact Or.inr (Or.inl ⟨hpl, hSD, by simp only [Pos.up_y]; omega⟩)
      · exact Or.inr (Or.inr ⟨by omega, hPM⟩)
    · intro T' hT'r hg' hnsl' hnwR hnh' hnf' hngs' hpil
      exact (hmintA T' hT'r hg' hnsl' hnwR hnh' hnf' hngs' hpil).imp id
        (fun hb' => Or.inl (by simp only [Pos.up_y]; omega))
    · intro T' hT'r hg' hnsl' hnwR hnh' hnf' hngs' hpil
      exact (hgsC T' hT'r hg' hnsl' hnwR hnh' hnf' hngs' hpil).imp id
        (fun hb' => by omega)
  have heligT : PeelEligibleB Ext schematic slices remaining T :=
    not_held_iff_elig.mp hnhT
  have hbraid : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C ≤ b.y := by
    intro C hC hne hbeg
    have := hbelow C hC hne hbeg
    omega
  -- the entry seal: nothing begun under the entrant's footprint, nothing begun over it
  have hseal : ¬ Begun σ T → ∀ C ∈ remaining, C ≠ T → Begun σ C →
      (∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q) ∧
      (∀ q ∈ C, q.down ∉ T ∧ q.down.down ∉ T) := by
    intro _ C hC hne hbeg
    refine ⟨hnoseal C hC hne hbeg, ?_⟩
    have hCle : lvl C ≤ lvl T := le_of_lt (hbelow C hC hne hbeg)
    intro q hq
    have h1 := (hgood C (hW.rsub C hC)).lvl_lev q hq
    constructor
    · intro h
      have := hTlev q.down h
      simp only [Pos.down_y] at this
      omega
    · intro h
      have := hTlev q.down.down h
      simp only [Pos.down_y] at this
      omega
  -- the untouched reserve survives the entry: the holder is never the entered slice
  have hsep' : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ remaining) →
      (∀ U ∈ remaining, U ≠ T → U ∈ rem') →
      ReserveUntouched Ext schematic slices rem' ⟨insert b σ.built, σ.scaf, b.up⟩ := by
    intro rem' hsub' hmem' R hRr hd
    have hRmem : R ∈ remaining := hsub' R hRr
    have hd₀ : DangerHold Ext schematic slices remaining R := by
      obtain ⟨U, hU, hdr⟩ := hd
      exact ⟨U, hsub' U hU, hdr⟩
    rcases hsepT R hRmem hd₀ with
      ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun, hET⟩ | hseed
    · have hbE : b ∉ E := Finset.disjoint_left.mp
        (hW.rdisj.forall hT hE (fun h => hET h.symm)) hbT
      refine Or.inl ⟨bR, hbR, cP, hplus, hcs, ?_, E, hmem' E hE hET, hsE, ?_⟩
      · intro h
        rcases Finset.mem_insert.mp h with h | h
        · exact hbE (h ▸ hsE)
        · exact hsnb h
      · rintro ⟨p, hpE, hpb⟩
        rcases Finset.mem_insert.mp hpb with rfl | hpb
        · exact hbE hpE
        · exact hEun ⟨p, hpE, hpb⟩
    · exact Or.inr hseed
  -- the guard: the ground rebuild below the entrant
  have hguard : ∀ T' ∈ remaining, T' ≠ T →
      Gates schematic σ.built T' (owed T') σ.scaf →
      ¬ Waiting schematic σ (T' \ σ.built) →
      ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' →
      ¬ (σ.scaf.Nonempty ∧ ∃ h, StandingDep schematic σ (T' \ σ.built) h) →
      DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (windowStep W b) (T' \ σ.built) := by
    intro T' hT' hne' hg' hnw' hnsl' hnh' hnf' hnp'
    by_cases hbegT' : Begun σ T'
    · left
      obtain ⟨q₀, hq₀T', hq₀nb⟩ := hW.pend T' hT'
      have hq₀nb' : q₀ ∉ insert b σ.built := by
        intro h
        rcases Finset.mem_insert.mp h with rfl | h
        · exact (Finset.disjoint_left.mp
            (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hbT) hq₀T'
        · exact hq₀nb h
      have hfr := frontier_reach (schematic := schematic)
        (σ := ⟨insert b σ.built, σ.scaf, b.up⟩)
        (hconnS T' (hW.rsub T' hT')) ((hgood T' (hW.rsub T' hT')).lvl_lev)
        (hbegT'.mono (Finset.subset_insert _ _)) hq₀T' hq₀nb'
      rw [show T' \ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built = T' \ σ.built
        from sdiff_insert_of_notMem (Finset.disjoint_left.mp
          (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hbT)] at hfr
      refine hfr.le ?_
      have := hbelow T' hT' hne' hbegT'
      omega
    · have hservT' : Serviceable schematic σ (T' \ σ.built) := by
        rcases hW.deliv_pure hT' hg' with hD | hWt' | hS | hH | hP
        · rcases hD with hR | hC | hM
          · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
            exact ⟨b', hb', sh', hfit', hclean'⟩
          · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
            exact ⟨b', hb', sh', hfit', hclean'⟩
          · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
            exact ⟨b', hb', sh', hfit', hclean'⟩
        · exact absurd hWt' hnw'
        · exact absurd hS hnsl'
        · rcases hH.1 with h | h
          · exact absurd h hnh'
          · exact absurd h hnf'
        · exact StandingDep.serviceable hP.2
      obtain ⟨b₀, hb₀, sh₀, hfit₀, hclean₀⟩ := hservT'
      obtain ⟨hb₀T', hb₀nb⟩ := Finset.mem_sdiff.mp hb₀
      have hT'un : ∀ p ∈ T', p ∉ σ.built := fun p hp h => hbegT' ⟨p, hp, h⟩
      have hg₀ : (sh₀.support b₀).y < b₀.y := by
        rcases hfit₀.ground_or_scaf_lateral habove hW.builtSub hb₀T'
            (hgood T' (hW.rsub T' hT')).sub hT'un
            (hgood T' (hW.rsub T' hT')).closed with hg | hsc
        · exact hg
        · exact absurd ⟨⟨_, hsc.1⟩, _, b₀, hb₀, sh₀, hfit₀, hsc.2, hsc.1, rfl⟩ hnp'
      have hfit' : ShapeFits schematic ⟨insert b σ.built, σ.scaf, b.up⟩ b₀ sh₀ := by
        refine ⟨hfit₀.hdir, ?_, ?_⟩
        · rcases hfit₀.hsupp with h | h | h
          · exact Or.inl h
          · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
          · exact Or.inr (Or.inr h)
        · intro c hc
          have hfree := hfit₀.hcells c hc
          refine ⟨?_, hfree.2⟩
          rintro (h | h | h)
          · exact hfree.1 (Or.inl h)
          · exact hfree.2 (hbSub' h)
          · exact hfree.1 (Or.inr (Or.inr h))
      left
      refine ⟨b₀, hb₀, sh₀, hfit',
        fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean₀ c hc q hq hgq), ?_⟩
      rw [approachY_eq_of_ground hg₀]
      have h1 := (hgood T' (hW.rsub T' hT')).lvl_lev b₀ hb₀T'
      have h2 := hmax T' hT' (Gates.toPlain hg') hnw' hnsl' hnh' hnf'
      omega
  -- the continuation: the next frontier edge, a lateral stance beside the entry
  have hcont : ∀ w' ∈ T, w' ∉ σ.built → w' ≠ b →
      DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
        (windowStep W b) (T \ insert b σ.built) := by
    intro w' hw'X hw'nb hw'ne
    have hw'P : w' ∉ T ∩ insert b σ.built := by
      intro h
      rcases Finset.mem_insert.mp (Finset.mem_inter.mp h).2 with h1 | h1
      · exact hw'ne h1
      · exact hw'nb h1
    obtain ⟨q₂, hq₂P, d₂, hd₂, hq₂dX, hq₂dP⟩ := frontier_edge hconnT
      Finset.inter_subset_left
      (Finset.mem_inter.mpr ⟨hbT, Finset.mem_insert_self _ _⟩) hw'X hw'P
    obtain ⟨hq₂X, hq₂b⟩ := Finset.mem_inter.mp hq₂P
    obtain ⟨d₃, hd₃, hrev₃⟩ := dirs_neg hd₂
    left
    refine ⟨q₂.side d₂, ?_, .lateral d₃,
      ⟨hd₃, ?_, fun c₂ hc₂ => by simp [Shape.cells] at hc₂⟩,
      fun c₂ hc₂ => by simp [Shape.cells] at hc₂, ?_⟩
    · refine Finset.mem_sdiff.mpr ⟨hq₂dX, ?_⟩
      intro h
      exact hq₂dP (Finset.mem_inter.mpr ⟨hq₂dX, h⟩)
    · rw [show (Shape.lateral d₃).support (q₂.side d₂) = (q₂.side d₂).side d₃ from rfl,
        hrev₃ q₂]
      exact Or.inr (Or.inl hq₂b)
    · rw [show approachY (.lateral d₃) (q₂.side d₂) = (q₂.side d₂).y + 1 from rfl]
      have := hTlev _ hq₂dX
      omega
  by_cases hfin : (T \ insert b σ.built).Nonempty
  · refine ⟨b, remaining, hT, hbT, hbnb, hgT, heligT, Or.inl ⟨hfin, rfl⟩,
      hsep' remaining (fun U hU => hU) (fun U hU _ => hU), hbraid, hseal, hnfT,
      Or.inr hroute, le_refl _, hguard, hcont, ?_, ?_, hesc'⟩
    · intro T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' _
      exfalso
      rcases hHF with hHeld | hFr
      · exact hnh' hHeld
      · obtain ⟨R, hRr, hRT', hdrc, ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩, hall,
          hnseed⟩ := hFr
        refine hnf' ⟨R, hRr, hRT', hdrc, ⟨bR, hbR, cP, hplus, hcs, ?_, hsT'⟩, ?_, hnseed⟩
        · intro h
          rcases Finset.mem_insert.mp h with heq | h
          · exact (Finset.disjoint_left.mp (hW.rdisj.forall hT' hT hne') hsT')
              (by rw [heq]; exact hbT)
          · exact hsnb h
        · intro bR' hbR' cP' hplus' hcs' hsnb'
          exact hall bR' hbR' cP' hplus' hcs' fun h => hsnb' (Finset.mem_insert_of_mem h)
    · -- a seal outlives an open entry: every begun blocker stays begun
      intro T' hT' hne' hSeal hSeal' hg' hnw'
      exfalso
      obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
      exact hSeal' ⟨C, hC, hCne, hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩
  · -- the entered singleton completes: nothing was sealed on an untouched slice,
    -- so every seal's blocker survives the filter
    have hunseal : ∀ T' ∈ remaining, T' ≠ T → SealedOn σ remaining T' →
        ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (remaining.filter (· ≠ T)) T' →
        Gates schematic (insert b σ.built) T' (owed T') σ.scaf →
        ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (T' \ insert b σ.built) →
        ¬ ((⟨insert b σ.built, σ.scaf, b.up⟩ : State).scaf.Nonempty ∧
          Pillared schematic ⟨insert b σ.built, σ.scaf, b.up⟩
            (T' \ insert b σ.built)) →
        DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
          (windowStep W b) (T' \ σ.built) := by
      intro T' hT' hne' hSeal hSeal' hg' hnw' _
      exfalso
      obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
      have hCT : C ≠ T := by
        rintro rfl
        obtain ⟨q, hq, hqb⟩ := hbegC
        exact hTun q hq hqb
      exact hSeal' ⟨C, List.mem_filter.mpr ⟨hC, by simpa using hCT⟩, hCne,
        hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩
    have hTfull : ∀ q ∈ T, q ∈ insert b σ.built := by
      intro q hq
      by_contra hqb
      exact hfin ⟨q, Finset.mem_sdiff.mpr ⟨hq, hqb⟩⟩
    -- the thaw dispatch's statics: the completing slice's gates ride the insert
    have hTn : T.Nonempty := ⟨b, hbT⟩
    have hgTpost : Gates schematic (insert b σ.built) T :=
      Gates.of_box fun b' hb' q hq hgq => Finset.mem_insert_of_mem (hgT.1 b' hb' q hq hgq)
    -- the filtered certificate: the fresh perch, or the mount raised over the unseal
    have hescF : ResidentCert Ext schematic slices (remaining.filter (· ≠ T))
        (windowStep W b) (b.y + 1) (b.y + 2) ⟨insert b σ.built, σ.scaf, b.up⟩ := by
      have hEm₀ : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
          (b.up : Pos).y (b.up : Pos).col := by
        rw [Pos.up_col, show (b.up : Pos).y = lvl T + 1 by simp only [Pos.up_y]; omega]
        exact hescw
      have hstandA : ∀ T'' ∈ remaining, Gates schematic (insert b σ.built) T'' →
          ¬ SealedOn (⟨insert b σ.built, σ.scaf, b.up⟩ : State) remaining T'' →
          ¬ Waiting schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            (T'' \ insert b σ.built) →
          ¬ Held Ext schematic slices remaining T'' →
          ¬ Frozen Ext schematic slices remaining (insert b σ.built) T'' →
          ∀ h, StandingDep schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            (T'' \ insert b σ.built) h →
          DeliveredB Ext schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            (b.y + 1) (windowStep W b) (T'' \ insert b σ.built) ∨
          h ≤ (b.up : Pos).y ∨
          (lvl T'' ≤ b.y + 1 + 1 ∧ PillaredMint schematic
            (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            (T'' \ insert b σ.built)) := by
        intro T'' hm hg hnsl hnw hnh hnf hpl hSD
        rcases hcovS b hbT hbnb T'' hm hg (fun hsl => hnsl hsl.of_filter) hnw
            (fun hH => hnh hH.of_filter) (fun hF => hnf hF.of_filter) hpl hSD with
          hDel | hb' | ⟨hbnd, hPM⟩
        · exact Or.inl hDel
        · exact Or.inr (Or.inl (by simp only [Pos.up_y]; omega))
        · exact Or.inr (Or.inr ⟨by omega, hPM⟩)
      exact ResidentCert.filter_completion_raised
        (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev) hT hTn hgTpost
        (by have := hTlev b hbT; omega) (by simp [Pos.up_y])
        Climb.refl (le_refl _) (by first | omega | (simp only [Pos.up_y]; omega))
        hEm₀ hstandA
        (fun T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil =>
          (hmintA T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil).imp id
            (fun hb' => by
              change lvl T'' ≤ (b.up : Pos).y
              simp only [Pos.up_y]
              omega))
        (fun T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil =>
          (hgsC T'' hm hg hnsl hnw hnh'' hnf'' hngs'' hpil).imp id
            (fun hb' => by omega))
        (h_remint b hbT)
    refine ⟨b, remaining.filter (· ≠ T), hT, hbT, hbnb, hgT, heligT,
      Or.inr ⟨Finset.not_nonempty_iff_eq_empty.mp hfin, rfl⟩,
      hsep' _ (fun U hU => (List.mem_filter.mp hU).1)
        (fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩),
      hbraid, hseal, hnfT, Or.inr hroute, le_refl _, hguard, hcont, ?_, hunseal, hescF⟩
    intro T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' hnp'
    have hT'un : ∀ p ∈ T', p ∉ σ.built := by
      intro p hp hpb
      rcases hHF with hHeld | hFr
      · exact (not_held_iff_elig.mpr (fun y r hr U hU hne dd hch =>
          hW.psound T' (hW.rsub T' hT') ⟨p, hp, hpb⟩ y r hr U hU hne dd hch)) hHeld
      · exact begun_not_frozen hW.rdisj hW.sep hT' ⟨p, hp, hpb⟩ hFr
    have hbT' : b ∉ T' :=
      Finset.disjoint_left.mp (hW.rdisj.forall hT hT' (fun h => hne' h.symm)) hbT
    have hT'un' : ∀ p ∈ T', p ∉ insert b σ.built := by
      intro p hp h
      rcases Finset.mem_insert.mp h with rfl | h
      · exact hbT' hp
      · exact hT'un p hp h
    have hgoodT' := hgood T' (hW.rsub T' hT')
    have hservT' : Serviceable schematic σ (T' \ σ.built) := by
      rcases hW.deliv T' hT' (Gates.toPlain hg') with hD | hWt' | hS | hH | hP
      · rcases hD with hR | hC | hM
        · obtain ⟨b', hb', sh', hfit', hclean', -⟩ := hR
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨b', hb', sh', hfit', hclean', -, -⟩ := hC
          exact ⟨b', hb', sh', hfit', hclean'⟩
        · obtain ⟨-, b', hb', sh', hfit', hclean', -⟩ := hM
          exact ⟨b', hb', sh', hfit', hclean'⟩
      · exact absurd hWt' hnw'
      · exact absurd hS hnsl'
      · exact hH.2
      · exact exempt_serviceable hP.2
    have harm1 : lvl T' ≤ b.y + 1 →
        DeliveredB Ext schematic ⟨insert b σ.built, σ.scaf, b.up⟩ (b.y + 1)
          (windowStep W b) (T' \ σ.built) := by
      intro hle
      obtain ⟨b₀, hb₀, sh₀, hfit₀, hclean₀⟩ := hservT'
      obtain ⟨hb₀T', hb₀nb⟩ := Finset.mem_sdiff.mp hb₀
      have hg₀ : (sh₀.support b₀).y < b₀.y := by
        rcases hfit₀.ground_or_scaf_lateral habove hW.builtSub hb₀T'
            hgoodT'.sub hT'un hgoodT'.closed with hg | hsc
        · exact hg
        · exact absurd ⟨⟨_, hsc.1⟩, Or.inl ⟨_, b₀, hb₀, sh₀, hfit₀, hsc.2, hsc.1, rfl⟩⟩ hnp'
      left
      refine ⟨b₀, hb₀, sh₀, ?fit, ?clean, ?app⟩
      case fit =>
        refine ⟨hfit₀.hdir, ?_, ?_⟩
        · rcases hfit₀.hsupp with h | h | h
          · exact Or.inl h
          · exact Or.inr (Or.inl (Finset.mem_insert_of_mem h))
          · exact Or.inr (Or.inr h)
        · intro c hc
          have hfree := hfit₀.hcells c hc
          refine ⟨?_, hfree.2⟩
          rintro (h | h | h)
          · exact hfree.1 (Or.inl h)
          · exact hfree.2 (hbSub' h)
          · exact hfree.1 (Or.inr (Or.inr h))
      case clean =>
        exact fun c hc q hq hgq => Finset.mem_insert_of_mem (hclean₀ c hc q hq hgq)
      case app =>
        rw [approachY_eq_of_ground hg₀]
        have := hgoodT'.lvl_lev b₀ hb₀T'
        omega
    rcases hHF with hHeld | hFr
    · -- revived: the last holder was the entered singleton itself
      obtain ⟨y, r, hr, U, hU, hUT', dch, hch, hrd⟩ := hHeld
      have hUeq : U = T := by
        by_contra hUX
        exact hnh' ⟨y, r, hr, U, List.mem_filter.mpr ⟨hU, by simpa using hUX⟩, hUT',
          dch, hch, hrd⟩
      subst hUeq
      obtain ⟨cc, cc', -, -, ss, hssT', -, hssy⟩ := hr.1
      have hlvlss : ss.y = lvl T' := hgoodT'.lvl_lev ss hssT'
      rcases hch with ⟨hUlev, -⟩ | ⟨hUlev, hlr⟩
      · have h1 := hUlev b hbT
        exact harm1 (by omega)
      · have h1 := hUlev b hbT
        rcases hssy with hss | hss
        · exact harm1 (by omega)
        · -- the gap-seeded wake off the entered singleton: the parked rider pinned
          -- at the landing plane
          have hdangerT' : DangerHold Ext schematic slices remaining T' := by
            refine ⟨U, hT, r, dch, ?_, ?_, ?_, hrd⟩
            · rw [show lvl T' - 1 = y by omega]
              exact hr
            · intro q₂ hq₂
              have := hUlev q₂ hq₂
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
          rw [show y = lvl U + 1 by omega] at hlr
          have hdch := HasLeaveRank.unique hlr hdX'
          have hEw : ∀ pe ∈ erasedUpTo Ext schematic slices (lvl U + 1) dX',
              pe ∉ (⟨insert b σ.built, σ.scaf, b.up⟩ : State).built := by
            intro pe hpe
            obtain ⟨S', hS's, hpS', p', hp'lt, hpeel'⟩ := mem_erasedUpTo_iff.mp hpe
            have hSX : S' ≠ U := by
              rintro rfl
              obtain ⟨-, -, -, -, q₂, hq₂, -, hq₂y⟩ := hpeel'.1
              have := hTlev q₂ hq₂
              omega
            intro hpb
            rcases Finset.mem_insert.mp hpb with rfl | hpb
            · exact Finset.disjoint_left.mp (hdisj.forall hS's hTs hSX) hpS' hbT
            · have hch : Charges Ext schematic slices (lvl U + 1) U dX' :=
                Or.inr ⟨fun q₂ hq₂ => by have := hTlev q₂ hq₂; omega, hdX'⟩
              have := hW.psound S' hS's ⟨pe, hpS', hpb⟩ (lvl U + 1) p' hpeel' U hT
                (fun h => hSX h.symm) dX' hch
              omega
          have hescw : Escape Ext (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
              (lvl U + 1) c.col := by
            have hfl' := hflood₀.mono (erasedUpTo_mono (show r₀ + 1 ≤ dX' by omega))
            rw [show y = lvl U + 1 by omega] at hfl'
            exact hfl'.escape (by omega) hbSub' hEw hext
          have hby : b.y = lvl U := hTlev b hbT
          right; left
          exact gap_seed_endgame_serve habove hW.builtSub
            (habove b (hTsub b hbT)) (hTsub b hbT) hgoodT' hxT' hplusc hcdn hcddn
            (by omega) (Gates.toPlain hg') hnw' hnp' hT'un
            (by rw [show b.y + 1 = lvl U + 1 by omega]; exact hescw)
    · -- thawed: the entered singleton was the ring's last foreign drain
      obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hFr
      have hU₀X : U₀ = T := by
        by_contra hU₀X
        refine hnf' ⟨R, ?_, hRT', ⟨U₀, List.mem_filter.mpr ⟨hU₀r, by simpa using hU₀X⟩,
          hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
        · have hRX : R ≠ T := by
            rintro rfl
            obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
            exact hsnb (hgT.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          exact List.mem_filter.mpr ⟨hRr, by simpa using hRX⟩
        · obtain ⟨bR, hbR, cP, hplus, hcs, -, hsT'⟩ := hgex
          exact ⟨bR, hbR, cP, hplus, hcs, hT'un' cP.down hsT', hsT'⟩
        · intro bR hbR cP hplus hcs hsnb'
          exact hall bR hbR cP hplus hcs fun h1 => hsnb' (Finset.mem_insert_of_mem h1)
      obtain ⟨rR, dR, -, hXlev₂, -, -⟩ := hU₀X ▸ hdrU₀
      have h1 := hXlev₂ b hbT
      obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩ := hgex
      have hsy := reserved_below hbR (hgood R (hW.rsub R hRr)).lvl_lev hplus
      have h3 : cP.down.y = lvl T' := hgoodT'.lvl_lev cP.down hsT'
      exact harm1 (by omega)

/-- **RESIDUE 1, CLOSED: the pin stance.** The attained live top is an UNTOUCHED
unsuspended slice `T` with `A = lvl T`, and no block of `T` fits a `direct` or `diag1`
shape — every fit is a pillar form (`gap`/`diag2`; `lateral` is impossible at an untouched
slice while nothing stands, `GoodSlice.closed`), whose entry stance sits at `A - 1`, one
BELOW the anchor, so no perch argument can apply (the inhabiting configuration —
schematic `{(0,0,0), (0,2,0)}` with the ground cell built and the feet on the plain — has
NO standable stance at plane `A = 2` anywhere).

The serve is the attaining slice ITSELF, entered from below, and the item lands at the
LANDING plane `b.y + 1 = A + 1`, which tops the ready set with a plane to spare — the
prior round's obstruction ("the serving lemmas key their delivery re-reads on
`σ.feet.y = atop`") was the FEET, not the plane: `braid_entry`'s item construction is
feet-free once the route is in hand, which is `braid_entry_routed`. The route is
`pin_route`: `T` is unsuspended, so its `deliv` arm carries a clean `Serviceable` fit —
ground-form at a scaf-free untouched slice — and the branch's cap `A ≤ lvl Tm + 1`
(`hmin`, the dispatcher's own minimum-level split) lets the exterior tower reach feet
plane `lvl T`, one below the leave plane `frontier_place` would need: the reach-band
corridor plus `mount`'s one terminal drop is exactly the pin-stance entry. -/
theorem BraidSchedE.progress_park_noperch_pin {Ext : ℤ × ℤ → Prop}
    {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {A : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining ∅ A A σ owed)
    (hbeg : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ A)
    (hunb : ∀ T ∈ remaining, ¬ Begun σ T → Unsuspended Ext schematic slices remaining σ T →
      lvl T ≤ A)
    (_hlow : σ.feet.y < A)
    (_hnoperch : ¬ AnchorPerch Ext schematic slices remaining ∅ A σ owed)
    (hpin : ∃ T ∈ remaining, ¬ Begun σ T ∧
      Unsuspended Ext schematic slices remaining σ T ∧ A = lvl T ∧
      ∀ b ∈ T, ∀ sh, ShapeFits schematic σ b sh →
        sh ≠ Shape.direct ∧ ∀ d, sh ≠ Shape.diag1 d)
    (hmin : ∃ Tm ∈ remaining, (∀ U ∈ remaining, lvl Tm ≤ lvl U) ∧ A ≤ lvl Tm + 1)
    (_hne : remaining ≠ []) :
    ∃ T b remaining',
      BraidConforming Ext schematic slices remaining remaining' owed ∅ (b.y + 1) σ T b := by
  classical
  obtain ⟨T, hT, hnbeg, ⟨hg, hnw, hns, hnh, hnf⟩, hAeq, -⟩ := hpin
  obtain ⟨Tm, hTm, hTmmin, hcap⟩ := hmin
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT : GoodSlice schematic T := hgood T hTs
  have hTun : ∀ p ∈ T, p ∉ σ.built := fun p hp hpb => hnbeg ⟨p, hp, hpb⟩
  -- the frontier fact at the minimum pending level, and the tower cap it buys
  have hbelowMin : ∀ q ∈ schematic, q.y < lvl Tm → q ∈ σ.built := by
    intro q hq hqy
    by_contra hqb
    obtain ⟨U, hU, hqU⟩ := hW.cover q hq hqb
    have h1 : q.y = lvl U := (hgood U (hW.rsub U hU)).lvl_lev q hqU
    have h2 := hTmmin U hU
    omega
  -- the attaining slice's own clean fit, off its delivery arm
  have hsv : Serviceable schematic σ (T \ σ.built) := by
    rcases hW.deliv T hT hg with hd | hw | hs | ⟨-, hsv⟩ | ⟨hne', -⟩
    · exact hd.serviceable
    · exact absurd hw hnw
    · exact absurd hs hns
    · exact hsv
    · exact absurd hne' hflat
  obtain ⟨dP, hP⟩ := hrkP T hTs
  have hroute : ∃ b ∈ T, b ∉ σ.built ∧ PlacedRun Ext schematic σ b :=
    pin_route habove hext hscaf hW hgoodT (hconnS T hTs) hT hTun hg hP hbelowMin
      (by omega) hsv
  -- the entered slice tops the ready set: begun work sits strictly below it, and
  -- unsuspended untouched work at or below it
  have hmax : ∀ T' ∈ remaining, Gates schematic σ.built T' →
      ¬ Waiting schematic σ (T' \ σ.built) → ¬ SealedOn σ remaining T' →
      ¬ Held Ext schematic slices remaining T' →
      ¬ Frozen Ext schematic slices remaining σ.built T' → lvl T' ≤ lvl T := by
    intro T' hT' hg' hnw' hns' hnh' hnf'
    by_cases hbegT' : Begun σ T'
    · have := hbeg T' hT' hbegT'
      omega
    · have := hunb T' hT' hbegT' ⟨hg', hnw', hns', hnh', hnf'⟩
      omega
  have hbelowT : ∀ C ∈ remaining, C ≠ T → Begun σ C → lvl C < lvl T := by
    intro C hC _ hbegC
    have := hbeg C hC hbegC
    omega
  obtain ⟨b, remaining', hc⟩ :=
    braid_entry_routed habove hext hgood hconnS hdisj hrkL hW
      (fun T' hT' hg' hnw' hns' hnh' hnf' _ _ => by
        have := hmax T' hT' hg' hnw' hns' hnh' hnf'
        omega)
      (fun w hwT hwnb =>
        cov_supply hW.inv.gateSound (hgoodT.sub w hwT) hwnb
          (habove w (hgoodT.sub w hwT))
          (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev)
          hT hgoodT.nonempty hwT hg hmax
          (cornerServedAt_of_scaf_empty hscaf T hT w hwT))
      (fun w hwT => cornerServedAt_of_scaf_empty hscaf T hT w hwT)
      hT hTun (hW.gates_owed_of_flat hflat hg) hnh hnf
      (not_sealedOn_iff.mp hns) hbelowT hmax hroute
  exact ⟨T, b, remaining', hc⟩

/-! ## The min-level serve: selection, route, and the asymmetric item

The deep branch serves the MINIMUM pending level. Three facts make the selection free
there: the gate boxes and pillar boxes of a min-level slice reach only rows strictly
below the minimum, all built (`min_not_waiting`, and the slice's own `Gates`); a seal's
witness gate cell lies inside a pending blocker strictly below the slice
(`min_not_sealed`); and a freeze bottoms out by level (`bottom_thaw`). What is NOT free
is `Held`: min-level slices can hold each other through their shared band, and the pick
must be the band's maximal rank (`exists_min_max_rank` — every charge in the only band a
min-level slice is peel-ranked in is another min-level slice's own reach charge, capped
by the pick; the leave-band charge form would need a slice a level below the minimum). -/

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

/-- **The frontier route of a begun minimum slice.** The begun twin of `pin_route`:
relocate on the certificate, tower to the slice's own LEAVE plane (within the frontier
cap — the minimum's own level), tear the tower down, walk the leave-band corridor in
(`frontier_corridor`, open mid-fill by `opensTops`), and land a frontier block from the
lateral stance atop its built neighbour — the landing IS the stance, so no mount and no
terminal drop. The composite run is blocky and scaffold-neutral: `PlacedRun`. -/
theorem lateral_route {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {W : Finset Pos} {atop certY₀ : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos} {T : Finset Pos} {dL : ℕ}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining W atop certY₀ σ owed)
    (hgoodT : GoodSlice schematic T) (hconnT : SliceConn T)
    (hT : T ∈ remaining) (hbegT : Begun σ T)
    (hL : HasLeaveRank Ext schematic slices (lvl T + 1) T dL)
    (hbelow : ∀ q ∈ schematic, q.y < lvl T → q ∈ σ.built) :
    ∃ b ∈ T, b ∉ σ.built ∧ PlacedRun Ext schematic σ b := by
  classical
  have hTsub : ∀ q ∈ T, q ∈ schematic := hgoodT.sub
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have h0T : 0 ≤ lvl T := by
    obtain ⟨p, hp⟩ := hgoodT.nonempty
    have h1 := habove p (hTsub p hp)
    have h2 := hTlev p hp
    omega
  -- the frontier crossing: a built cell of `T` with an unbuilt cardinal neighbour
  obtain ⟨w₀, hw₀T, hw₀nb⟩ := hW.pend T hT
  obtain ⟨bA, hbAT, hbAb⟩ := hbegT
  obtain ⟨q, hqP, d, hd, hwT, hwP⟩ := frontier_edge hconnT Finset.inter_subset_left
    (Finset.mem_inter.mpr ⟨hbAT, hbAb⟩) hw₀T
    (fun h => hw₀nb (Finset.mem_inter.mp h).2)
  obtain ⟨hqT, hqb⟩ := Finset.mem_inter.mp hqP
  have hwnb : q.side d ∉ σ.built := fun h => hwP (Finset.mem_inter.mpr ⟨hwT, h⟩)
  have hwy : (q.side d).y = lvl T := hTlev _ hwT
  -- the leave corridor at the support's column
  have htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built :=
    hW.opensTops T hT ⟨bA, hbAT, hbAb⟩
  have hcorr : Escape Ext σ (lvl T + 1) q.col :=
    frontier_corridor hW.builtSub hext hW.inv h0T hW.psound hT hTsub hTlev hconnT htops
      hL q hqT
  -- leg 1: relocate to ground level in an exterior column
  obtain ⟨es₁, c₀, hc₀, hrun₁, hbl₁⟩ :=
    scratch_relocate hext hW.builtSub hscaf hW.inv hW.feetOK.2.1 hW.escape.toEscapeCert
  rw [hscaf] at hrun₁
  -- leg 2: tower to the leave plane, within the frontier cap
  have hgs : GateSound schematic (⟨σ.built, ∅, colPos c₀ 0⟩ : State) := by
    intro s hs q' hq' hg
    refine hW.inv.gateSound s ?_ q' hq' hg
    rcases hs with hs | hs
    · exact Or.inl hs
    · exact absurd hs (by simp)
  set k : ℕ := (lvl T + 1).toNat with hkdef
  have hkval : (k : ℤ) = lvl T + 1 := by rw [hkdef]; omega
  obtain ⟨es₂, hrun₂, hbl₂⟩ :=
    scratch_tower (Ext := Ext) hext hW.builtSub hc₀ hbelow hgs k (by omega)
  set S_t : Finset Pos := (Finset.range k).image (fun j : ℕ => colPos c₀ (j : ℤ))
    with hSt
  -- leg 3: the tower comes down before the walk
  have hIt : Inv schematic (⟨σ.built, S_t, colPos c₀ (k : ℤ)⟩ : State) :=
    (hrun₁.append hrun₂).last_inv
  obtain ⟨es₃, hrun₃, hbl₃⟩ := scaf_teardown (Ext := Ext) (schematic := schematic) S_t hIt
  have hI₄ : Inv schematic (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State) := hrun₃.last_inv
  -- leg 4: the leave-corridor walk in, landing on the lateral stance, and the placement
  have hcorr₄ : Escape Ext (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State) (lvl T + 1) q.col :=
    Escape.scaf_indifferent (σ := σ) (σ' := ⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩) rfl hcorr
  have hwalk : Walk Ext (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State)
      (colPos c₀ (k : ℤ)) (colPos q.col (lvl T + 1)) :=
    hcorr₄.walk_in hc₀ (by change lvl T + 1 ≤ (k : ℤ); omega)
  have hqup : colPos q.col (lvl T + 1) = q.up := colPos_up_of_lev (hTlev q hqT)
  obtain ⟨d', hd', hrev⟩ := dirs_neg hd
  have hsupp : (Shape.lateral d').support (q.side d) = q := by
    rw [show (Shape.lateral d').support (q.side d) = (q.side d).side d' from rfl, hrev q]
  have hfit : ShapeFits schematic (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State)
      (q.side d) (.lateral d') := by
    refine ⟨hd', ?_, fun c hc => by simp [Shape.cells] at hc⟩
    rw [hsupp]
    exact Or.inr (Or.inl hqb)
  have hman : Maneuver Ext (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State) (colPos c₀ (k : ℤ))
      (((Shape.lateral d').support (q.side d)).up) := by
    rw [hsupp, ← hqup]
    exact .walk hwalk
  have hairb : ¬ (⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ : State).solid (q.side d) := by
    rintro (h | h | h)
    · omega
    · exact hwnb h
    · exact absurd h (by simp)
  obtain ⟨es₄, σ', hrun₄, hb₄, hf₄, hs₄, hbl₄, es₀, hes, hnone⟩ :=
    hfit.placeEntryBlock habove (hTsub _ hwT) hairb
      (fun q' hq' hgq' => by
        have := gateBox_strictly_below hgq'
        exact hbelow q' hq' (by omega))
      (fun c hc => by simp [Shape.cells] at hc) hI₄
      (by rw [hsupp]
          change q.y < (k : ℤ)
          have := hTlev q hqT
          omega)
  have hrun₄' : WalkRun Ext schematic (Inv schematic)
      ⟨σ.built, ∅, colPos c₀ (k : ℤ)⟩ es₄ σ' :=
    hes ▸ WalkRun.of_head_walk (hes ▸ hrun₄) hman hnone
  refine ⟨q.side d, hwT, hwnb, (es₁ ++ es₂) ++ (es₃ ++ es₄), σ',
    (hrun₁.append hrun₂).append (hrun₃.append hrun₄'), hb₄, hf₄,
    hs₄.trans hscaf.symm, ?_⟩
  exact blocky_append (blocky_append hbl₁ hbl₂) (blocky_append hbl₃ hbl₄)

/-- **The asymmetric min-level serve.** A routed block of an eligible minimum-level slice
is a menu item at the LIVE TOP's own plane `certY := A`, ordinary or retained by the
begun-above split. The plane asymmetry (`b.y + 2 ≤ A`) is what pays for every field:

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
* the reservation, the entry seal and the freeze are the minimum level's own arithmetic
  (`bottom_thaw` geometry: every reserve plane sits strictly above the entry). -/
theorem braid_min_serve {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {A : ℤ} {σ : State}
    {owed : Finset Pos → Finset Pos} {T : Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining ∅ A A σ owed)
    (hbeg : ∀ U ∈ remaining, Begun σ U → lvl U + 1 ≤ A)
    (hunb : ∀ U ∈ remaining, ¬ Begun σ U → Unsuspended Ext schematic slices remaining σ U →
      lvl U ≤ A)
    (hT : T ∈ remaining)
    (hTmin : ∀ U ∈ remaining, lvl T ≤ lvl U)
    (hdeepA : lvl T + 2 ≤ A)
    (helig : PeelEligibleB Ext schematic slices remaining T)
    (hroute : ∃ b ∈ T, b ∉ σ.built ∧ PlacedRun Ext schematic σ b) :
    MenuE Ext schematic slices remaining owed ∅ σ := by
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
  have hbelowMin : ∀ q ∈ schematic, q.y < lvl T → q ∈ σ.built := by
    intro q hq hqy
    by_contra hqb
    obtain ⟨U, hU, hqU⟩ := hW.cover q hq hqb
    have h1 := hlevAll U hU q hqU
    have h2 := hTmin U hU
    omega
  have hgT : Gates schematic σ.built T := by
    refine Gates.of_box ?_
    intro p hp q hq hgq
    have h1 := scratch_gateBox_y hgq
    have h2 := hTlev p hp
    exact hbelowMin q hq (by omega)
  have hnfT : ¬ Frozen Ext schematic slices remaining σ.built T :=
    bottom_thaw hgood hW.rsub hT hTmin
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
      exact (hsv T' hT' hg' hnw' hns').mono (Finset.subset_insert _ _)
        (Finset.Subset.refl _)
    exact walkReach_of_serviceable (σ := ⟨insert b σ.built, σ.scaf, b.up⟩)
      habove hbSub' hscaf (hgood T' (hW.rsub T' hT'))
      (fun hbg => hbeg T' hT' (by
        obtain ⟨q, hq, hqb⟩ := hbg
        rcases Finset.mem_insert.mp hqb with rfl | h
        · exact absurd hq hbT'q
        · exact ⟨q, hq, h⟩))
      (fun hnbg => hunb T' hT' (fun hbg => hnbg (hbg.mono (Finset.subset_insert _ _)))
        ⟨hg', hnw', hns', hnh', hnf'⟩)
      hserv'
  have hguard : ∀ T' ∈ remaining, T' ≠ T → Gates schematic σ.built T' (owed T') σ.scaf →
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
      ⟨hd₃, ?_, fun c hc => by simp [Shape.cells] at hc⟩,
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
    · obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hF
      obtain ⟨bR, hbR, cP, hplus, hcs, hcnb, hcT'⟩ := hgex
      have hsyR := reserved_below hbR (hlevAll R hRr) hplus
      have hcy : cP.down.y = lvl T' := hlevAll T' hT' cP.down hcT'
      by_cases hRT : R = T
      · exfalso
        subst hRT
        have := hTmin T' hT'
        omega
      by_cases hU₀T : U₀ = T
      · right
        subst hU₀T
        obtain ⟨rr, dd, -, hXlev, -, -⟩ := hdrU₀
        have h1 := hXlev b hbT
        omega
      · exfalso
        refine hnf' ⟨R, hmem' R hRr hRT, hRT',
          ⟨U₀, hmem' U₀ hU₀r hU₀T, hU₀T', hdrU₀⟩,
          ⟨bR, hbR, cP, hplus, hcs, ?_, hcT'⟩, ?_, hnseed⟩
        · intro hmem
          rcases Finset.mem_insert.mp hmem with heq | hmem2
          · exact hbT'q (heq ▸ hcT')
          · exact hcnb hmem2
        · intro bR' hbR' cP' hplus' hcs' hcnb'
          exact hall bR' hbR' cP' hplus' hcs' (fun h => hcnb' (Finset.mem_insert_of_mem h))
    by_cases hgOld : Gates schematic σ.built T'
    · by_cases hWt : Waiting schematic σ (T' \ σ.built)
      · -- the waiting flip: the placement completed the dirty box, so the witness pins
        right
        by_contra hlow
        push Not at hlow
        obtain ⟨bw, hbw, shw, hfitw, cww, hcww, qw, hqw, hgbww, hqwnb⟩ := hWt
        obtain ⟨hbwT, hbwnb⟩ := Finset.mem_sdiff.mp hbw
        have hfitw' : ShapeFits schematic (⟨insert b σ.built, σ.scaf, b.up⟩ : State)
            bw shw := by
          refine ⟨hfitw.hdir, ?_, ?_⟩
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
    refine ⟨b.up, Climb.refl, le_refl _, by simp only [Pos.up_y]; omega, ?_, ?_, ?_, ?_⟩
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
      Gates schematic σ.built T' (owed T') σ.scaf →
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
      · exact begun_not_frozen hW.rdisj hW.sep hT' ⟨p, hp, hpb⟩ hFr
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
      refine Or.inl ⟨b₀, hb₀, sh₀, ⟨hfit₀.hdir, ?_, ?_⟩,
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
            gap_seed_endgame_serve habove hW.builtSub (by omega) hbschem hgoodT' hxT'
              hplusc hcdn hcddn (by omega) (Gates.toPlain hg') hnw'
              (fun hx => absurd hx.1 hflat) hT'un
              (by rw [show b.y + 1 = lvl T + 1 by omega]; exact hescwc)
          exact DeliveredB.raise (fun q hq => absurd hq (Finset.notMem_empty q))
            (by omega) (Or.inr (Or.inl hcontb))
    · obtain ⟨R, hRr, hRT', ⟨U₀, hU₀r, hU₀T', hdrU₀⟩, hgex, hall, hnseed⟩ := hFr
      have hT'un' : ∀ p ∈ T', p ∉ insert b σ.built := by
        intro p hp h
        rcases Finset.mem_insert.mp h with rfl | h
        · exact hbT'q hp
        · exact hT'un p hp h
      have hU₀X : U₀ = T := by
        by_contra hU₀X
        refine hnf' ⟨R, ?_, hRT', ⟨U₀, List.mem_filter.mpr ⟨hU₀r, by simpa using hU₀X⟩,
          hU₀T', hdrU₀⟩, ?_, ?_, hnseed⟩
        · have hRX : R ≠ T := by
            rintro rfl
            obtain ⟨bR, hbR, cP, hplus, hcs, hsnb, -⟩ := hgex
            exact hsnb (hgT.1 bR hbR cP.down hcs ⟨cP, hplus, Or.inl rfl⟩)
          exact List.mem_filter.mpr ⟨hRr, by simpa using hRX⟩
        · obtain ⟨bR, hbR, cP, hplus, hcs, -, hsT'⟩ := hgex
          exact ⟨bR, hbR, cP, hplus, hcs, hT'un' cP.down hsT', hsT'⟩
        · intro bR hbR cP hplus hcs hsnb'
          exact hall bR hbR cP hplus hcs fun h1 => hsnb' (Finset.mem_insert_of_mem h1)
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
      Gates schematic (insert b σ.built) T' (owed T') σ.scaf →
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
  -- the reservation at the landing: every reserve plane sits strictly over the entry
  have hsep' : ∀ (rem' : List (Finset Pos)), (∀ U ∈ rem', U ∈ remaining) →
      (∀ U ∈ remaining, U ≠ T → U ∈ rem') →
      ReserveUntouched Ext schematic slices rem'
        ⟨insert b σ.built, σ.scaf, b.up⟩ := by
    intro rem' hsub' hmem' R hRr hd
    obtain ⟨U, hU, hdr⟩ := hd
    have hd₀ : DangerHold Ext schematic slices remaining R := ⟨U, hsub' U hU, hdr⟩
    obtain ⟨rr, dd, -, hUlev, -, -⟩ := hdr
    obtain ⟨u, hu⟩ := (hgood U (hW.rsub U (hsub' U hU))).nonempty
    have hu1 := hUlev u hu
    have hu2 := hlevAll U (hsub' U hU) u hu
    have hu3 := hTmin U (hsub' U hU)
    rcases hW.sep R (hsub' R hRr) hd₀ with
      ⟨bR, hbR, cP, hplus, hcs, hsnb, E, hE, hsE, hEun⟩ | hseed
    · have hsy := reserved_below hbR (hlevAll R (hsub' R hRr)) hplus
      have hEy := hlevAll E hE cP.down hsE
      have hET : E ≠ T := by
        intro h
        have h5 := hTlev cP.down (h ▸ hsE)
        omega
      refine Or.inl ⟨bR, hbR, cP, hplus, hcs, ?_, E, hmem' E hE hET, hsE, ?_⟩
      · intro h
        rcases Finset.mem_insert.mp h with heq | h2
        · have := congrArg Pos.y heq
          omega
        · exact hsnb h2
      · rintro ⟨p, hpE, hpb⟩
        rcases Finset.mem_insert.mp hpb with rfl | hpb2
        · have := hlevAll E hE p hpE
          omega
        · exact hEun ⟨p, hpE, hpb2⟩
    · exact Or.inr hseed
  -- the entry seal at the minimum: pure level arithmetic and the Java gate discipline
  have hseal : ¬ Begun σ T → ∀ C ∈ remaining, C ≠ T → Begun σ C →
      (∀ p ∈ T, ∀ q ∈ C, ¬ gateBox p q) ∧
      (∀ q ∈ C, q.down ∉ T ∧ q.down.down ∉ T) := by
    intro _ C hC hne hbegC
    constructor
    · intro p hp q hq hgq
      have h1 := scratch_gateBox_y hgq
      have h2 := hTlev p hp
      have h3 := hlevAll C hC q hq
      have h4 := hTmin C hC
      omega
    · intro q hq
      constructor
      · intro h
        exact hW.javaGatesInv C (hW.rsub C hC) hbegC T hT (fun e => hne e.symm) q hq
          q.down h (gateBox_down q)
      · intro h
        exact hW.javaGatesInv C (hW.rsub C hC) hbegC T hT (fun e => hne e.symm) q hq
          q.down.down h (gateBox_downDown q)
  have hgates : Gates schematic σ.built T (owed T) σ.scaf :=
    hW.gates_owed_of_flat hflat hgT
  have hcertLe : b.y + 1 ≤ A := by omega
  -- the split: something begun strictly above the landing takes the retained arm
  by_cases hfin : (T \ insert b σ.built).Nonempty
  · by_cases habv : ∃ C ∈ remaining, C ≠ T ∧ Begun σ C ∧ b.y < lvl C
    · exact Or.inr ⟨A, T, b, remaining, A, hW,
        ⟨hT, hbT, hbnb, hgates, helig, Or.inl ⟨hfin, rfl⟩,
          hsep' remaining (fun U hU => hU) (fun U hU _ => hU), habv, hseal, hnfT,
          Or.inr hroute, le_refl A,
          fun T' hT' hne' hg' hnw' hnsl' hnh' hnf' _ =>
            hguard T' hT' hne' hg' hnw' hnsl' hnh' hnf' ∅,
          fun T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' _ => by
            exfalso
            rcases hHF with hHeld | hFr
            · exact hnh' hHeld
            · obtain ⟨R, hRr, hRT', hdrc, ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩, hall,
                hnseed⟩ := hFr
              refine hnf' ⟨R, hRr, hRT', hdrc,
                ⟨bR, hbR, cP, hplus, hcs, ?_, hsT'⟩, ?_, hnseed⟩
              · intro h
                rcases Finset.mem_insert.mp h with heq | h
                · exact (Finset.disjoint_left.mp (hW.rdisj.forall hT' hT hne') hsT')
                    (by rw [heq]; exact hbT)
                · exact hsnb h
              · intro bR' hbR' cP' hplus' hcs' hsnb'
                exact hall bR' hbR' cP' hplus' hcs'
                  fun h => hsnb' (Finset.mem_insert_of_mem h),
          fun T' hT' hne' hSeal hSeal' hg' hnw' => by
            exfalso
            obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
            exact hSeal' ⟨C, hC, hCne, hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩,
          hcert remaining (fun U hU => hU) (fun U hU _ => hU) (fun _ => hfin) ∅ A
            (by omega)⟩⟩
    · push Not at habv
      refine Or.inl ⟨T, b, remaining, A,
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
            · obtain ⟨R, hRr, hRT', hdrc, ⟨bR, hbR, cP, hplus, hcs, hsnb, hsT'⟩, hall,
                hnseed⟩ := hFr
              refine hnf' ⟨R, hRr, hRT', hdrc,
                ⟨bR, hbR, cP, hplus, hcs, ?_, hsT'⟩, ?_, hnseed⟩
              · intro h
                rcases Finset.mem_insert.mp h with heq | h
                · exact (Finset.disjoint_left.mp (hW.rdisj.forall hT' hT hne') hsT')
                    (by rw [heq]; exact hbT)
                · exact hsnb h
              · intro bR' hbR' cP' hplus' hcs' hsnb'
                exact hall bR' hbR' cP' hplus' hcs'
                  fun h => hsnb' (Finset.mem_insert_of_mem h),
          fun T' hT' hne' hSeal hSeal' hg' hnw' => by
            exfalso
            obtain ⟨C, hC, hCne, hbegC, p, hp, hd⟩ := hSeal
            exact hSeal' ⟨C, hC, hCne, hbegC.mono (Finset.subset_insert _ _), p, hp, hd⟩,
          hcert remaining (fun U hU => hU) (fun U hU _ => hU) (fun _ => hfin)
            (windowStep ∅ b) (b.y + 1) (le_refl _)⟩⟩
  · have hfin' : T \ insert b σ.built = ∅ := Finset.not_nonempty_iff_eq_empty.mp hfin
    have hfsub : ∀ U ∈ remaining.filter (· ≠ T), U ∈ remaining :=
      fun U hU => (List.mem_filter.mp hU).1
    have hfmem : ∀ U ∈ remaining, U ≠ T → U ∈ remaining.filter (· ≠ T) :=
      fun U hU hne => List.mem_filter.mpr ⟨hU, by simpa using hne⟩
    have hTfin : T ∈ remaining.filter (· ≠ T) → (T \ insert b σ.built).Nonempty :=
      fun hTf => absurd (List.mem_filter.mp hTf).2 (by simp)
    by_cases habv : ∃ C ∈ remaining, C ≠ T ∧ Begun σ C ∧ b.y < lvl C
    · exact Or.inr ⟨A, T, b, remaining.filter (· ≠ T), A, hW,
        ⟨hT, hbT, hbnb, hgates, helig, Or.inr ⟨hfin', rfl⟩,
          hsep' _ hfsub hfmem, habv, hseal, hnfT, Or.inr hroute, le_refl A,
          fun T' hT' hne' hg' hnw' hnsl' hnh' hnf' _ =>
            hguard T' hT' hne' hg' hnw' hnsl' hnh' hnf' ∅,
          fun T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' _ =>
            hwakeFin T' hT' hne' hg' hnw' hnsl' hHF hnh' hnf' ∅,
          fun T' hT' hne' hSeal hSeal' hg' hnw' _ =>
            hunsealsFin T' hT' hne' hSeal hSeal' hg' hnw' ∅,
          hcert _ hfsub hfmem hTfin ∅ A (by omega)⟩⟩
    · push Not at habv
      refine Or.inl ⟨T, b, remaining.filter (· ≠ T), A,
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
          hcert _ hfsub hfmem hTfin (windowStep ∅ b) (b.y + 1) (le_refl _)⟩⟩

/-- **RESIDUE 2: the deep frontier — conclusion CORRECTED to the widened menu.** The
attained live top sits strictly above the exterior tower's provable cap:
`lvl Tm + 1 < A` for a minimum-level pending slice `Tm`. `scratch_tower` discharges the
scaffold gate (`Step.scaffold`, `Rules.lean:78-83`) by the GLOBAL frontier fact —
everything below `lvl Tm` built — so it cannot raise the feet past `lvl Tm + 1`, while the
work attaining `A` sits higher.

**Why the conclusion had to widen — the prior pinned-plane conclusion is refuted.** The
old conclusion demanded an ordinary item at its own landing plane `b.y + 1`. In a deep
world that is unsatisfiable: take a column complete to height `L - 1` carrying a ready,
unsuspended, untouched slice `T★` at level `L = lvl Tm + 3` or higher (its gates are the
completed column's top rows), a far-away untouched pending ground slice `Tm`, the feet
low, and every ascent column poisoned by suspended pending skirt in its gate boxes (which
is what makes `hnoperch` inhabitable at all). Serving high fails `route` — no `PlacedRun`
reaches a block above the tower cap, and a blocky run may add no other schematic block.
Serving low fails `guard` AT THE LANDING PLANE: `T★` is unsuspended and owed delivery at
`b.y + 1 ≤ lvl Tm + 2 < L`, where every arm is structurally dead (`WalkReach`'s approach
is `≥ L`, `ContB`'s anchors pin a support at `b.y`, `MintTouch` wants `L = b.y + 2`). What
IS satisfiable is the item at `certY := A` — `BraidConforming.guard` (`Braid.lean:4862`)
concludes at the ITEM'S OWN `certY` with `certLe` a lower bound only, and `WalkReach` at
`A` covers every live slice by `hbeg`/`hunb` — so the honest conclusion is `MenuE`'s first
arm at an existential plane. The second arm is forced by `braid` (`Braid.lean:4846`): when
a BEGUN slice sits strictly above the min level, a min-level serve fails `braid` and lands
on `RetainedBlockConforming.heldAbove` instead — the retained tier, which the driver
consumes through `BraidSched.stepBlockRetained`.

**CLOSED — the min-level serve, at `certY := A`.** The pick is `exists_min_max_rank`
(`elig` by the max-rank pick at the shared min band, `nf` by `bottom_thaw`, gates and the
waiting/seal refutations by the minimum's own row arithmetic); the route is `pin_route`
for an untouched pick (the tower cap `lvl T ≤ lvl Tm + 1` holds with a plane to spare)
and `lateral_route` — the routed `braid_frontier` leg — for a begun one; and the item is
`braid_min_serve`, whose begun-above split lands the ordinary arm or the retained arm of
the widened menu. `hatt`/`hlow`/`hnoperch` are not consumed: the deep serve works at any
depth once the plane is above the cap, and they remain in the statement only so the
dispatcher's call and the strictly-weaker reading are unchanged. -/
theorem BraidSchedE.progress_park_noperch_deep {Ext : ℤ × ℤ → Prop}
    {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {A : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining ∅ A A σ owed)
    (hbeg : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ A)
    (hunb : ∀ T ∈ remaining, ¬ Begun σ T → Unsuspended Ext schematic slices remaining σ T →
      lvl T ≤ A)
    (_hatt : ∃ T ∈ remaining, (Begun σ T ∧ A = lvl T + 1) ∨
      (¬ Begun σ T ∧ Unsuspended Ext schematic slices remaining σ T ∧ A = lvl T))
    (_hlow : σ.feet.y < A)
    (_hnoperch : ¬ AnchorPerch Ext schematic slices remaining ∅ A σ owed)
    (hdeep : ∃ Tm ∈ remaining, (∀ U ∈ remaining, lvl Tm ≤ lvl U) ∧ lvl Tm + 1 < A)
    (_hne : remaining ≠ []) :
    MenuE Ext schematic slices remaining owed ∅ σ := by
  classical
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
  obtain ⟨Tm, hTm, hTmmin, hdeepTm⟩ := hdeep
  obtain ⟨T, hT, hTL, helig⟩ := exists_min_max_rank hgood hW.rsub hTm hTmmin
  have hTmin : ∀ U ∈ remaining, lvl T ≤ lvl U := by
    intro U hU
    rw [hTL]
    exact hTmmin U hU
  have hdeepA : lvl T + 2 ≤ A := by rw [hTL]; omega
  have hTs : T ∈ slices := hW.rsub T hT
  have hgoodT := hgood T hTs
  have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
  have hbelowMin : ∀ q ∈ schematic, q.y < lvl T → q ∈ σ.built := by
    intro q hq hqy
    by_contra hqb
    obtain ⟨U, hU, hqU⟩ := hW.cover q hq hqb
    have h1 := (hgood U (hW.rsub U hU)).lvl_lev q hqU
    have h2 := hTmin U hU
    omega
  have hroute : ∃ b ∈ T, b ∉ σ.built ∧ PlacedRun Ext schematic σ b := by
    by_cases hbegT : Begun σ T
    · obtain ⟨dL, hdL⟩ := hrkL T hTs
      exact lateral_route habove hext hscaf hW hgoodT (hconnS T hTs) hT hbegT hdL
        hbelowMin
    · have hTun : ∀ p ∈ T, p ∉ σ.built := fun p hp hpb => hbegT ⟨p, hp, hpb⟩
      have hgT : Gates schematic σ.built T := by
        refine Gates.of_box ?_
        intro p hp q hq hgq
        have h1 := scratch_gateBox_y hgq
        have h2 := hTlev p hp
        exact hbelowMin q hq (by omega)
      have hserv : Serviceable schematic σ (T \ σ.built) := by
        rcases hW.deliv T hT hgT with hd | hw | hs | ⟨-, hsvc⟩ | ⟨hne', -⟩
        · exact hd.serviceable
        · exact absurd hw (min_not_waiting hbelowMin hTlev)
        · exact absurd hs (min_not_sealed
            (fun U hU => (hgood U (hW.rsub U hU)).lvl_lev) hTmin hTlev)
        · exact hsvc
        · exact absurd hne' hflat
      obtain ⟨dP, hdP⟩ := hrkP T hTs
      exact pin_route habove hext hscaf hW hgoodT (hconnS T hTs) hT hTun hgT hdP
        hbelowMin (by omega) hserv
  exact braid_min_serve habove hext hgood hconnS hdisj hrkL hscaf hW hbeg hunb hT hTmin
    hdeepA helig hroute

/-- **THE RESIDUE, ISOLATED — now a proved dispatcher over the two residues above.**
`progress_park`'s deep branch at the LIVE WORK's own
delivery top: the anchor is `A`, a plane covering every begun ready slice's level plus one
and every `Unsuspended` untouched one's level (`hbeg`/`hunb` — and `Unsuspended` means
gates complete and none of the four suspensions, so a gated or waiting slice, however
high, contributes nothing), ATTAINED by such a slice strictly above the player (`hatt`,
available because `σ.feet.y < A`), so `A` carries no slack; the window is empty; the perch
is strictly below `A`; and the plane `A` carries no standable, certificate-bearing,
reachable stance at all (`¬ AnchorPerch`).

This is strictly weaker than the branch it replaces. `progress_park_noperch` — whose
statement is unchanged — is now PROVED from it: `BraidSched.reanchor` re-bases any anchor
onto `A`, `BraidConforming.mono_window` carries the item back to the real window, and two
whole families are discharged with no hole at all (the inflated anchor, and every state
whose feet are at or above the live top). What is left admits strictly less: an arbitrary
anchor and an arbitrary window are no longer admitted, only the attained one and the empty
one, and the attaining slice is live rather than merely present.

What the negated hypothesis buys, and why it is not obviously vacuous: at `A = lvl T + 1`
for a BEGUN top slice `T`, a standable stance at plane `A` does exist — a built cell of
`T` with its two cells above open (`BraidSched.opensTops`) — but `AnchorPerch` also demands
a legal blocky RUN to it from the actual feet, and the movement repertoire has no ascent
in it: `Walk` is level or descending (`Rules.lean:161-165`), `Maneuver` adds one terminal
drop (`:172-176`), and the only lift available while nothing stands is the exterior
scaffold tower, which `Step.scaffold`'s own gate (`Rules.lean:78-83`) caps at one plane
above the MINIMUM unbuilt level (`scratch_tower`). So at live work more than one
level tall the stance at `A` can be genuinely unreachable, and the residue is a statement
about that gap, not about the anchor's arithmetic.

**The case split this proof takes.** `Tm` is a minimum-level pending slice; by `cover`,
everything below `lvl Tm` is built, so `scratch_tower` raises the feet to any plane at or
below `lvl Tm + 1`. Within that cap both perch constructions land, and each closes its
branch by contradicting `hnoperch`:

* `T` BEGUN with `A = lvl T + 1`: minimality forces `lvl T = lvl Tm`, so the tower
  reaches exactly `A`; a built cell `c` supplies the stance `c.up` (footing `c`, both
  cells above open by `opensTops`), the leave-band flood `frontier_corridor` supplies its
  corridor at `A`, and `anchorPerch_of_stance` supplies the run — tower, level walk in,
  one returnManeuver, teardown — with the class at the moved perch from `BraidSched.reperch`.
* `T` UNTOUCHED with `A = lvl T` and a `direct`/`diag1` fit: the fit's own support is the
  footing and its entry stance sits at plane `A`; the reach-band flood (`peel_enter`,
  `escape_along`) reaches the stance column, one further `Escape.step` for `diag1`, whose
  side cell and sky box are open while `b` pends. A `lateral` fit cannot occur here — its
  same-level solid support would be a built cell of `T` itself (`GoodSlice.closed`),
  contradicting untouchedness while nothing stands.

The pin branch (`progress_park_noperch_pin` — every fit of the untouched attaining slice
a pillar form, its stance one BELOW the anchor) is CLOSED: the attaining slice is served
from below (`pin_route` + `braid_entry_routed`), and its item lands at `b.y + 1 = A + 1`,
which tops the ready set. The deep branch (`progress_park_noperch_deep`, the attained
plane strictly above the tower's cap) is CLOSED TOO — by the min-level serve
(`braid_min_serve`), stated with this theorem's full premise list plus its branch datum
and concluding the WIDENED menu `MenuE` — its old pinned-plane conclusion is refuted at
deep worlds (see its docstring), which is why this dispatcher's conclusion is `MenuE` as
well.

The two ledger facts that shaped the deep branch's proof — CORRECTED from a prior
round's false reading (the eighth of the project-week), which had `guard` pinned to the
landing plane:

* `BraidConforming.guard` (`Braid.lean:4862`) concludes `DeliveredB` at the ITEM'S OWN
  `certY`, with `certLe : b.y + 1 ≤ certY` a LOWER BOUND only. A low serve therefore
  covers every unsuspended ready slice by taking `certY` at the live top `A`
  (`WalkReach` at `A` via `walkReach_of_serviceable` plus fit transport across the
  insert) — serving low is NOT refuted; only the item's plane must rise with the work.
* `BraidConforming.braid` (`Braid.lean:4846`) forces `lvl C ≤ b.y` for every OTHER begun
  slice, so a low serve under a begun-above slice is not an ordinary item at all — it is
  the RETAINED arm (`RetainedBlockConforming.heldAbove`, the exact negation), which is
  why the widened menu carries that arm.

And `route` is NOT the obstacle: the towered serve (`pin_route`) already supplies
`PlacedRun` from this very class by towering and breaking the tower again, so the physics
delivers a run to a min-level block whenever the ledger will admit one. -/
theorem BraidSchedE.progress_park_noperch_top {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining : List (Finset Pos)} {A : ℤ}
    {σ : State} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hW : BraidSched Ext schematic slices remaining ∅ A A σ owed)
    (hbeg : ∀ T ∈ remaining, Begun σ T → lvl T + 1 ≤ A)
    (hunb : ∀ T ∈ remaining, ¬ Begun σ T → Unsuspended Ext schematic slices remaining σ T →
      lvl T ≤ A)
    (hatt : ∃ T ∈ remaining, (Begun σ T ∧ A = lvl T + 1) ∨
      (¬ Begun σ T ∧ Unsuspended Ext schematic slices remaining σ T ∧ A = lvl T))
    (hlow : σ.feet.y < A)
    (hnoperch : ¬ AnchorPerch Ext schematic slices remaining ∅ A σ owed)
    (hne : remaining ≠ []) :
    MenuE Ext schematic slices remaining owed ∅ σ := by
  classical
  obtain ⟨Tm, hTm, hTmmin⟩ := exists_min_lvl remaining hne
  by_cases hcap : A ≤ lvl Tm + 1
  · -- CAPPED: the exterior tower reaches the attained plane
    have hbelow : ∀ q ∈ schematic, q.y < lvl Tm → q ∈ σ.built := by
      intro q hq hqy
      by_contra hqb
      obtain ⟨U, hU, hqU⟩ := hW.cover q hq hqb
      have h1 : q.y = lvl U := (hgood U (hW.rsub U hU)).lvl_lev q hqU
      have h2 := hTmmin U hU
      omega
    obtain ⟨T, hT, hTatt⟩ := hatt
    have hgoodT : GoodSlice schematic T := hgood T (hW.rsub T hT)
    have hTlev : ∀ q ∈ T, q.y = lvl T := hgoodT.lvl_lev
    rcases hTatt with ⟨hbegT, hAeq⟩ | ⟨hnbeg, hU, hAeq⟩
    · -- (a) the attaining slice is BEGUN: its own built top is the perch
      exfalso
      obtain ⟨c, hcT, hcb⟩ := hbegT
      have hcy : c.y = lvl T := hTlev c hcT
      have h0 : 0 ≤ lvl T := by
        have := habove c (hgoodT.sub c hcT)
        omega
      have htops : ∀ p ∈ T, p ∈ σ.built → p.up ∉ σ.built ∧ p.up.up ∉ σ.built :=
        fun p hp hpb => hW.opensTops T hT ⟨c, hcT, hcb⟩ p hp hpb
      obtain ⟨dL, hdL⟩ := hrkL T (hW.rsub T hT)
      have hcorr : Escape Ext σ (lvl T + 1) c.col :=
        frontier_corridor hW.builtSub hext hW.inv h0 hW.psound hT hgoodT.sub hTlev
          (hconnS T (hW.rsub T hT)) htops hdL c hcT
      have hyc : c.up.y = A := by
        simp only [Pos.up_y]
        omega
      have hstandc : σ.solid c.up.down := by
        rw [Pos.up_down]
        exact Or.inr (Or.inl hcb)
      have hcellc : ¬ σ.solid c.up := by
        rintro (h | h | h)
        · simp only [Pos.up_y] at h
          omega
        · exact (htops c hcT hcb).1 h
        · rw [hscaf] at h
          exact absurd h (by simp)
      have hheadc : ¬ σ.solid c.up.up := by
        rintro (h | h | h)
        · simp only [Pos.up_y] at h
          omega
        · exact (htops c hcT hcb).2 h
        · rw [hscaf] at h
          exact absurd h (by simp)
      have hescc : Escape Ext σ A c.up.col := by
        rw [Pos.up_col, hAeq]
        exact hcorr
      exact hnoperch (anchorPerch_of_stance habove hext hgood hscaf hbeg hunb hW
        hyc hstandc hcellc hheadc hescc hbelow hcap)
    · -- (b) the attaining slice is UNTOUCHED and unsuspended
      have hTun : ∀ q ∈ T, q ∉ σ.built := fun q hq hqb => hnbeg ⟨q, hq, hqb⟩
      obtain ⟨hg, hnw, hns, hnh, hnf⟩ := hU
      have hflat : ¬ σ.scaf.Nonempty := by
        rw [hscaf]
        exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
      have h0 : 0 ≤ lvl T := by
        obtain ⟨t₀, ht₀⟩ := hgoodT.nonempty
        have := habove t₀ (hgoodT.sub t₀ ht₀)
        have := hTlev t₀ ht₀
        omega
      obtain ⟨dP, hdP⟩ := hrkP T (hW.rsub T hT)
      have hopenT : ∀ q ∈ T, openCol σ (lvl T) q.col := by
        intro q hq
        have h := openCol_of_unbuilt hW.inv.gateSound (hgoodT.sub q hq)
          (by rw [hTlev q hq]; exact h0) (hTun q hq)
        rwa [hTlev q hq] at h
      obtain ⟨q₀, hq₀T, hescq₀⟩ :=
        peel_enter hW.inv.gateSound hW.builtSub hext h0 hgoodT.sub hTlev hTun hdP
          (peelSoundBlk_reach_erased hW.psound hT hTlev hdP)
      have hcorrT : ∀ b' ∈ T, Escape Ext σ (lvl T) b'.col := fun b' hb' =>
        escape_along hopenT (hconnS T (hW.rsub T hT) q₀ hq₀T b' hb') hescq₀
      by_cases hpf : ∃ b ∈ T, ∃ sh, ShapeFits schematic σ b sh ∧
          (sh = Shape.direct ∨ ∃ d, sh = Shape.diag1 d)
      · -- a perch-form fit exists: its entry stance is the perch
        exfalso
        obtain ⟨b, hbT, sh, hfit, hform⟩ := hpf
        have hbs : b ∈ schematic := hgoodT.sub b hbT
        have hbnb : b ∉ σ.built := hTun b hbT
        have hby : b.y = lvl T := hTlev b hbT
        rcases hform with rfl | ⟨d, rfl⟩
        · -- direct: the block's own cell, on the fit's support
          have hopen := openCol_of_unbuilt hW.inv.gateSound hbs (by omega) hbnb
          have hyb : b.y = A := by omega
          have hstandb : σ.solid b.down := hfit.hsupp
          have hcellb : ¬ σ.solid b := by
            rintro (h | h | h)
            · omega
            · exact hbnb h
            · rw [hscaf] at h
              exact absurd h (by simp)
          have hheadb : ¬ σ.solid b.up := by
            rintro (h | h | h)
            · simp only [Pos.up_y] at h
              omega
            · exact hopen.2.2 h
            · rw [hscaf] at h
              exact absurd h (by simp)
          have hescb : Escape Ext σ A b.col := by
            rw [hAeq]
            exact hcorrT b hbT
          exact hnoperch (anchorPerch_of_stance habove hext hgood hscaf hbeg hunb hW
            hyb hstandb hcellb hheadb hescb hbelow hcap)
        · -- diag1: the side cell over the fit's support
          have hd : d ∈ dirs := hfit.hdir
          have hsky : ∀ p, skyBox b p → ¬ σ.solid p := hW.inv.openSky habove b hbs hbnb
          have hcf : freeCell schematic σ (b.side d) :=
            hfit.hcells _ (by simp [Shape.cells])
          have hyd : (b.side d).y = A := by
            simp only [Pos.side_y]
            omega
          have hstandd : σ.solid (b.side d).down := hfit.hsupp
          have hcelld : ¬ σ.solid (b.side d) := hcf.1
          have hheadd : ¬ σ.solid (b.side d).up :=
            fun h => hsky _ (skyBox_side_up b hd) h
          have he1 : colPos (b.side d).col (lvl T) = b.side d := by
            ext <;> simp [hby]
          have he2 : colPos (b.side d).col (lvl T + 1) = (b.side d).up := by
            ext <;> simp [Pos.up, hby]
          have hescd : Escape Ext σ A (b.side d).col := by
            rw [hAeq]
            refine Escape.step (hcorrT b hbT) (colAdj_side b hd) ⟨h0, ?_, ?_⟩
            · rw [he1]
              exact fun h => hcelld (Or.inr (Or.inl h))
            · rw [he2]
              exact fun h => hheadd (Or.inr (Or.inl h))
          exact hnoperch (anchorPerch_of_stance habove hext hgood hscaf hbeg hunb hW
            hyd hstandd hcelld hheadd hescd hbelow hcap)
      · -- every fit of the attaining slice is a pillar form: the pin serve, closed
        have hforms : ∀ b ∈ T, ∀ sh, ShapeFits schematic σ b sh →
            sh ≠ Shape.direct ∧ ∀ d, sh ≠ Shape.diag1 d := by
          intro b hbT sh hfit
          constructor
          · rintro rfl
            exact hpf ⟨b, hbT, .direct, hfit, Or.inl rfl⟩
          · rintro d rfl
            exact hpf ⟨b, hbT, .diag1 d, hfit, Or.inr ⟨d, rfl⟩⟩
        obtain ⟨Ts, b, remaining', hc⟩ :=
          BraidSchedE.progress_park_noperch_pin habove hext hgood hconnS hdisj hrkP
            hrkL hscaf hW hbeg hunb hlow hnoperch
            ⟨T, hT, hnbeg, ⟨hg, hnw, hns, hnh, hnf⟩, hAeq, hforms⟩
            ⟨Tm, hTm, hTmmin, hcap⟩ hne
        exact Or.inl ⟨Ts, b, remaining', b.y + 1, hc⟩
  · -- DEEP: the attained plane sits strictly above the tower's provable cap
    exact BraidSchedE.progress_park_noperch_deep habove hext hgood hconnS hdisj hrkP hrkL
      hscaf hW hbeg hunb hatt hlow hnoperch ⟨Tm, hTm, hTmmin, by omega⟩ hne

/-- **The deep branch at an arbitrary anchor, reduced to the ready set's top.** The
conclusion is the WIDENED menu `MenuE` — the ordinary item at its own certified plane, or
the retained-altitude item with its matching re-anchored class — and the proof is the
re-anchoring above, with no hole of its own.

The anchor is re-based onto `A`, the ready set's own attained delivery top
(`exists_readyTop`, `BraidSched.reanchor`), the window emptied, and the resulting item
carried back to the real window by `BraidConforming.mono_window`. Three cases:

* `A ≤ σ.feet.y` — the player is at or above the whole ready set. Re-base the anchor onto
  the PLAYER (`A := σ.feet.y` covers the ready top a fortiori), and `σ.feet.y = atop`
  holds by construction: `BraidSched.progress`'s own topped arm applies, with no perch,
  no depth and no hole. This is where the manufactured depth of an inflated anchor goes.
* a perch at `A` — `progress_park_of_anchorPerch`.
* neither — `progress_park_noperch_top`, whose capped branches (including the pin serve)
  and deep branch (`progress_park_noperch_deep`, the min-level serve) are all closed.

`hlow` and `hnoperch` are the OLD anchor's data and are not used: after re-anchoring,
both are re-decided at `A`. They are retained in the statement so that this theorem stays
exactly the one `progress_park` dispatches to, and so that the residue's strictly-weaker
relation to it can be read off the two signatures directly. -/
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
    (_hlow : σ.feet.y < atop)
    (_hnoperch : ¬ AnchorPerch Ext schematic slices remaining W atop σ owed)
    (hne : remaining ≠ []) :
    MenuE Ext schematic slices remaining owed W σ := by
  classical
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
  obtain ⟨A, hfl, hbeg, hunb, hatt⟩ := exists_liveTop Ext schematic slices σ remaining hne
  have hWA : BraidSched Ext schematic slices remaining ∅ A A σ owed :=
    BraidSched.reanchor habove hgood hscaf hbeg hunb hW
  by_cases hfeet : A ≤ σ.feet.y
  · -- the player is at or above the live work: the anchor lands on the PLAYER
    have hfe : A = σ.feet.y := by omega
    rcases BraidSched.progress habove hext hgood hconnS hdisj hrkP hrkL hWA
        (Or.inl hfe.symm) (cornerServedAt_of_scaf_empty hscaf)
        (fun _ hscafNE => absurd hscafNE hflat) hne with
      ⟨T, b, remaining', hc⟩ | ⟨-, -, -, -, -, hscafNE, -⟩
    · exact Or.inl ⟨T, b, remaining', b.y + 1,
        hc.mono_window (Finset.empty_subset W)⟩
    · exact absurd hscafNE hflat
  · have hlt : σ.feet.y < A := by omega
    by_cases hperch : AnchorPerch Ext schematic slices remaining ∅ A σ owed
    · obtain ⟨T, b, remaining', hc⟩ :=
        BraidSchedE.progress_park_of_anchorPerch habove hext hgood hconnS hdisj hrkP hrkL
          hscaf hWA hperch hne
      exact Or.inl ⟨T, b, remaining', b.y + 1,
        hc.mono_window (Finset.empty_subset W)⟩
    · rcases BraidSchedE.progress_park_noperch_top habove hext hgood hconnS hdisj hrkP
          hrkL hscaf hWA hbeg hunb (hatt hlt) hlt hperch hne with
        ⟨T, b, remaining', cY, hc⟩ | hr
      · exact Or.inl ⟨T, b, remaining', cY, hc.mono_window (Finset.empty_subset W)⟩
      · exact Or.inr hr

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

The corroboration is the towered serve (`pin_route`): from this very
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

**AND THE HOLE IS GONE, after the re-anchoring.** The strictly-below branch is no
longer taken as stated: `progress_park_noperch` is proved, by moving the anchor onto the
LIVE WORK's own delivery top (`BraidSched.reanchor`), and its no-perch dispatcher
(`progress_park_noperch_top`) closes every branch — the tower-capped ones (including the
pin serve) by the perch constructions, and the deep one (`progress_park_noperch_deep`:
the player below the highest plane at which some unsuspended slice still owes delivery,
that plane strictly above the exterior tower's cap, no perch there reachable) by the
min-level serve at the widened plane (`braid_min_serve`).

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
    MenuE Ext schematic slices remaining owed W σ := by
  have hflat : ¬ σ.scaf.Nonempty := by
    rw [hscaf]
    exact fun h => absurd rfl (Finset.nonempty_iff_ne_empty.mp h)
  by_cases hft : σ.feet.y = atop
  · rcases BraidSched.progress habove hext hgood hconnS hdisj hrkP hrkL hW (Or.inl hft)
        (cornerServedAt_of_scaf_empty hscaf) (fun _ hscafNE => absurd hscafNE hflat) hne with
      ⟨T, b, remaining', hc⟩ | ⟨T, b, c, sh, hpc, hscafNE, -⟩
    · exact Or.inl ⟨T, b, remaining', b.y + 1, hc⟩
    · exact absurd hscafNE hflat
  · -- The deep band, split on the ANCHOR rather than on the feet. With a perch at the
    -- anchor the branch is proved outright (`progress_park_of_anchorPerch`); without one
    -- it is `progress_park_noperch`, which re-anchors onto the live work's own top and
    -- carries no hole of its own.
    by_cases hperch : AnchorPerch Ext schematic slices remaining W atop σ owed
    · obtain ⟨T, b, remaining', hc⟩ :=
        BraidSchedE.progress_park_of_anchorPerch habove hext hgood hconnS hdisj
          hrkP hrkL hscaf hW hperch hne
      exact Or.inl ⟨T, b, remaining', b.y + 1, hc⟩
    · exact BraidSchedE.progress_park_noperch habove hext hgood hconnS hdisj hrkP hrkL
        hscaf hW (by have := hparked; change σ.feet.y ≤ atop at this; omega) hperch hne

/-- **Menu non-emptiness, in one line — now sorry-free end to end.** The three-plane
schedule's plane gap buys back the diagonal at the cost of parking depth
(`BraidSchedE.rebase`), so menu non-emptiness at the widened class is `progress_park` and
nothing more. Both branches of the plane split land on it: at `atop = certY` the base
class IS the diagonal, and at `atop < certY` the anchor moves up onto the delivery plane
with the window emptied, which the item carries back by `BraidConforming.mono_window`.

The conclusion is the widened menu `MenuE`: an ordinary item at ITS OWN certified plane —
`BraidMenu` (`Braid.lean:4977`) quantifies the certified plane existentially, so every such
item is a menu item on the nose — or the retained-altitude block item with the re-anchored
diagonal class it steps against. Universality over the plane lives in `step_any`, which
consumes an ordinary item at ANY `certY`; the retained arm is consumed by
`BraidSched.stepBlockRetained`, and both consumptions live in `complete`'s induction. -/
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
    MenuE Ext schematic slices remaining owed W σ := by
  rcases eq_or_lt_of_le hW.base.certLe with heq | hlt
  · subst heq
    exact BraidSchedE.progress_park habove hext hgood hconnS hdisj hrkP hrkL hscaf
      hW.base hparked hne
  · rcases BraidSchedE.progress_park habove hext hgood hconnS hdisj hrkP hrkL hscaf
        (hW.rebase hscaf hlt) (le_trans hparked (le_of_lt hlt)) hne with
      ⟨T, b, remaining', cY, hc⟩ | hr
    · exact Or.inl ⟨T, b, remaining', cY, hc.mono_window (Finset.empty_subset W)⟩
    · exact Or.inr hr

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
corollary of `progress` rather than an independent obligation: it lands in
`progress_park`'s deep branch at depth `certY - σ.feet.y`, which `LegacyParked` bounds
only below — and which the min-level serve closes.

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
    MenuE Ext schematic slices remaining owed W σ :=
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
measure induction, `progress` to name a menu entry, `step_any` (ordinary arm) or
`BraidSched.stepBlockRetained` (retained arm — the anchor and window ride, the feet park
strictly below the anchor, which is exactly what the band `ParkedE` admits) to execute it,
and the same `(schematic \ σ.built).card` erase argument to feed the inductive hypothesis.
It has NO hole of its own — and `progress` no longer carries one either; `progress` is an
existential, so the class preservation this driver iterates is `step_any`'s universal one.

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
    · rcases BraidSchedE.progress habove hext hgood hconnS hdisj hrkP hrkL hscaf hW
          hparked hne with
        ⟨T, b, remaining', certY', hc⟩ | ⟨A', T, b, remaining', certY', hWd, hc⟩
      · -- the ordinary item, at its own certified plane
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
          ih remaining' (windowStep W b) (b.y + 1) (min (b.y + 2) certY') certY' σ₁
            owed₁ hlen₁ (by rw [hscaf₁, hscaf]) hW₁ hparked₁
        exact ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, blocky_append hbl₁ hbl₂⟩
      · -- the retained-altitude item, stepped against its own re-anchored class: the
        -- landing keeps the anchor, the feet park strictly below it (`heldAbove` plus
        -- `braidLe`), and the escape plane is the item's own post-state cover capped
        -- at the delivery plane
        obtain ⟨es₁, σ₁, owed₁, hrun₁, hbl₁, hbuilt₁, hscaf₁, hfeet₁, hW₁⟩ :=
          BraidSched.stepBlockRetained habove hext hgood hconnS hdisj hWd hc
        have hbs : b ∈ schematic := (hgood T (hWd.rsub T hc.mem)).sub b hc.block
        have hAb : b.y + 2 ≤ A' := by
          obtain ⟨C, hC, hCT, hbegC, hlt⟩ := hc.heldAbove
          have := hWd.braidLe C hC hbegC
          omega
        have hcY : b.y + 2 ≤ certY' := le_trans hAb hc.certLe
        have hσ₁ : σ₁ = (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
          State.ext hbuilt₁ hscaf₁ hfeet₁
        have hWE₁ : BraidSchedE Ext schematic slices remaining' ∅ A'
            (min (b.y + 2) certY') certY' σ₁ owed₁ :=
          { base := hW₁
            feetLe := by
              rw [hfeet₁]
              simp only [Pos.up_y]
              exact le_min (by omega) (by omega)
            escLe := min_le_right _ _
            escapeE := by
              rw [hσ₁]
              exact hc.esc.lower_cover (min_le_left _ _) }
        have hparked₁ : ParkedE A' σ₁ := by
          change σ₁.feet.y ≤ A'
          rw [hfeet₁]
          simp only [Pos.up_y]
          omega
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
        obtain ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩ :=
          ih remaining' ∅ A' (min (b.y + 2) certY') certY' σ₁ owed₁ hlen₁
            (by rw [hscaf₁, hscaf]) hWE₁ hparked₁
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

Menu non-emptiness is the SEPARATE claim `BraidSchedE.progress` — a theorem too, since the
deep serve closed. Its convenient witness is confined to the existential it lives in; it can
never be read back out as "the block that was placed", because this theorem takes the item
as an input. -/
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

/-- **Any retained-altitude item is safe — at any window and anchor.** `any_menu_safe`'s
twin for the menu's other arm: an arbitrary `RetainedBlockConforming` item at an arbitrary
window/anchor pair `(W, A')`, judged against a class at that same pair, executes as one
blocky, scaffold-neutral run that lands the player parked strictly below the retained
anchor, re-establishes the three-plane class at the same window and anchor with the escape
plane at Java's cap `min (b.y + 2) certY`, and leaves the schematic completable (and,
appended, completable from `σ` itself).

The window and the class's plane are fully general — `BraidSched.stepBlockRetained`
re-establishes every field at the SAME `(W, atop)`, and `complete` consumes any window —
so `MenuE`'s retained arm is the `W = ∅, certY₀ = A'` instance, and the trace side's
`BlockItem` retained arm (`Reflect.lean`), which arrives at the checker's own rendered
window/anchor pair, is consumed by this statement as-is. The body is `complete`'s own
retained branch, extracted. -/
theorem BraidSchedE.any_retained_safe {Ext : ℤ × ℤ → Prop} {schematic : Finset Pos}
    {slices remaining remaining' : List (Finset Pos)} {W : Finset Pos} {T : Finset Pos}
    {A' certY₀ certY : ℤ} {σ : State} {b : Pos} {owed : Finset Pos → Finset Pos}
    (habove : ∀ p ∈ schematic, 0 ≤ p.y)
    (hext : ∀ c, Ext c → ∀ yy : ℤ, colPos c yy ∉ schematic)
    (hgood : ∀ S ∈ slices, GoodSlice schematic S)
    (hconnS : ∀ S ∈ slices, SliceConn S)
    (hdisj : slices.Pairwise (fun A B => Disjoint A B))
    (hrkP : ∀ S ∈ slices, ∃ d, HasPeel Ext schematic slices (lvl S) S d)
    (hrkL : ∀ S ∈ slices, ∃ d, HasLeaveRank Ext schematic slices (lvl S + 1) S d)
    (hscaf : σ.scaf = ∅)
    (hWd : BraidSched Ext schematic slices remaining W A' certY₀ σ owed)
    (hc : RetainedBlockConforming Ext schematic slices remaining remaining' owed W A'
      certY σ T b) :
    ∃ (es : List Event) (σ' : State) (owed' : Finset Pos → Finset Pos),
      WalkRun Ext schematic (Inv schematic) σ es σ' ∧ blocky es ∧
      σ'.built = insert b σ.built ∧ σ'.scaf = ∅ ∧ σ'.feet = b.up ∧
      BraidSchedE Ext schematic slices remaining' W A' (min (b.y + 2) certY) certY
        σ' owed' ∧
      ParkedE A' σ' ∧
      (∃ (es' : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ' es' σ'' ∧
        σ''.built = schematic ∧ blocky es') ∧
      (∃ (esAll : List Event) (σ'' : State),
        WalkRun Ext schematic (Inv schematic) σ esAll σ'' ∧
        σ''.built = schematic ∧ blocky esAll) := by
  obtain ⟨es₁, σ₁, owed₁, hrun₁, hbl₁, hbuilt₁, hscaf₁, hfeet₁, hW₁⟩ :=
    BraidSched.stepBlockRetained habove hext hgood hconnS hdisj hWd hc
  have hAb : b.y + 2 ≤ A' := by
    obtain ⟨C, hC, hCT, hbegC, hlt⟩ := hc.heldAbove
    have := hWd.braidLe C hC hbegC
    omega
  have hcY : b.y + 2 ≤ certY := le_trans hAb hc.certLe
  have hσ₁ : σ₁ = (⟨insert b σ.built, σ.scaf, b.up⟩ : State) :=
    State.ext hbuilt₁ hscaf₁ hfeet₁
  have hWE₁ : BraidSchedE Ext schematic slices remaining' W A'
      (min (b.y + 2) certY) certY σ₁ owed₁ :=
    { base := hW₁
      feetLe := by
        rw [hfeet₁]
        simp only [Pos.up_y]
        exact le_min (by omega) (by omega)
      escLe := min_le_right _ _
      escapeE := by
        rw [hσ₁]
        exact hc.esc.lower_cover (min_le_left _ _) }
  have hparked₁ : ParkedE A' σ₁ := by
    change σ₁.feet.y ≤ A'
    rw [hfeet₁]
    simp only [Pos.up_y]
    omega
  have hscafE : σ₁.scaf = ∅ := by rw [hscaf₁, hscaf]
  obtain ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩ :=
    BraidSchedE.complete habove hext hgood hconnS hdisj hrkP hrkL
      (schematic \ σ₁.built).card remaining' W A' (min (b.y + 2) certY) certY σ₁ owed₁
      (le_refl _) hscafE hWE₁ hparked₁
  exact ⟨es₁, σ₁, owed₁, hrun₁, hbl₁, hbuilt₁, hscafE, hfeet₁, hWE₁, hparked₁,
    ⟨es₂, σ₂, hrun₂, hfin, hbl₂⟩,
    ⟨es₁ ++ es₂, σ₂, hrun₁.append hrun₂, hfin, blocky_append hbl₁ hbl₂⟩⟩

#print axioms BraidConforming.retarget
#print axioms exists_max_by
#print axioms exists_liveTop
#print axioms walkReach_of_serviceable
#print axioms BraidSched.reanchor
#print axioms scratch_relocate
#print axioms scratch_tower
#print axioms scaf_teardown
#print axioms frontier_corridor
#print axioms Serviceable.reperch
#print axioms BraidSched.reperch
#print axioms anchorPerch_of_stance
#print axioms BraidSchedE.progress_park_of_anchorPerch
#print axioms pin_route
#print axioms braid_entry_routed
#print axioms BraidSchedE.progress_park_noperch_pin
#print axioms min_not_waiting
#print axioms min_not_sealed
#print axioms exists_min_max_rank
#print axioms lateral_route
#print axioms braid_min_serve
#print axioms BraidSchedE.progress_park_noperch_deep
#print axioms BraidSchedE.progress_park_noperch_top
#print axioms BraidSchedE.progress_park_noperch
#print axioms BraidSchedE.progress_park
#print axioms BraidSchedE.progress
#print axioms BraidSchedE.progress_plane
#print axioms BraidSchedE.rebase
#print axioms BraidSchedE.step_any
#print axioms BraidSchedE.complete
#print axioms complete_flat_of_complete
#print axioms BraidSchedE.any_menu_safe
#print axioms BraidSchedE.any_retained_safe

end Builder
