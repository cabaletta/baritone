# Lean proofs for the builder

Machine-checked backing for the builder's planner: one Lake project (Lean 4 +
mathlib), two proof developments. [`AxiomCheck.lean`](AxiomCheck.lean) audits
every headline declaration of both; each reports only mathlib's standard axioms
(`propext`, `Classical.choice`, `Quot.sound`). No `sorry`, no project-specific
axiom: nothing is asserted, everything below the stated inputs is derived.
The large finite regressions in `DeepPavedCounterexample.lean` are deliberately
separate: their route decisions use `native_decide` (Lean's trusted native
evaluator), while their floor, support, partition, and constructor-scope facts use
kernel `decide`. They do not enter any soundness theorem.

## Verifying it

```sh
docker build -t builder-lean4 .
docker run --rm -v "$PWD":/work builder-lean4 lake build
docker run --rm -v "$PWD":/work builder-lean4 lake env lean AxiomCheck.lean
```

## Current proof boundary

This project does **not yet prove the Java planner sound for every accepted
schematic**. There are two distinct boundaries:

1. `braid_buildable_on_foot`, the strongest block-interleaved completion theorem,
   now explicitly assumes the Java constructor's `OneBottomFilterB`, but still also
   assumes
   `DeepPavedTies (extOf schematic) schematic (theSlices schematic) ∅`.
   This is the raised-route fact used only when a held slice at `y + 1` thaws behind
   a leave-charging holder at `y - 1`. It is no longer an opaque or unbounded oracle:
   `DeepPavedTiesB` computes the relevant peel rank, leave rank, and both floods over
   finite boxes, and `deepPavedTies_iff_deepPavedTiesB` proves the computation exact.
   Its candidates are now state-compatible: only the bottom-up head of a whole free
   shape, with support available from ground, current scaffold, or a schematic cell
   outside the charge-protected erased prefix. This removes three genuine proof
   over-approximations, but does not discharge the premise.
   The former `CornerServed` premise is gone from the headline:
   `cornerServedAt_of_scaf_empty` proves its current-state form impossible in
   `complete_flat`, because its standing witness requires persistent scaffold.
2. No theorem yet connects the Java implementation's actual choices to
   `BraidConforming`. `Conformance.lean` is an executable mirror, not a proved
   refinement of `Planner.java` and `SliceManager.java`. Even after the remaining
   route premise is discharged, a verified replay or a Java-to-menu refinement is
   required before the result is a Java soundness theorem.

The remaining static route premise is still too strong even on the constructor's
accepted input domain. [`DeepPavedCounterexample.lean`](DeepPavedCounterexample.lean)
records both sides of the latest audit:

- The former 19-cell counterexample now computes `DeepPavedTiesB ... ∅`. Its bad
  candidates had an erased support, a schematic-occupied shape cell, or were the
  upper rather than bottom-up head cell of a two-cell pillar.
- A new 34-cell, floor-only, support-seeded, one-bottom explicit component
  partition computes `¬ DeepPavedTiesB ... ∅`. Its bad `diag1` is a whole free
  shape with a surviving schematic support, so all of the new static filters
  admit it. A different `diag2` fit for the same slice has the low route.

The real Java planner accepts, completes, and independently validates that 34-cell
world. This is therefore not a planner failure. It shows exactly what is still
missing: `PillaredMint` is existential over every geometrically fitting pillar,
while Java's `scaffoldOnto` commits one candidate using live reachability scoring.
The thaw proof currently must work for whichever existential witness Lean opens,
so it asks every viable candidate for a route. The next proof step must name the
candidate actually committed at the reachable thaw, or prove that a route-bearing
fit can always replace the arbitrary witness using live state. No further
schematic-only strengthening of `DeepPavedTies` has a line of sight to the goal.

The same finite world now also proves the commitment-model gap directly.
`acceptedCounter_commitmentAmbiguous` constructs one live state in which the bad
`diag1` and the route-bearing `diag2` are both exact `Committed` witnesses with
different owed sets. Therefore Java's choice is historical data: it cannot be
recovered from `(State, slice)` by `Classical.choose`. The current `committedCells`
and `owedAt` are valid proof-side geometric choices, but no Java refinement may
identify them with the candidate `scaffoldOnto` selected. The replacement invariant
must carry the selected block/shape (and its residual owed cells) across pillar
steps, or define and verify Java's scoring/scan selection explicitly.

The first history-bearing layer is now proved in `Braid.lean`. `PillarChoice` is
data containing the selected block and shape; `PillarChoice.Valid` permits each
selected cell to be either still free or already standing.
`Committed.toPillarChoiceValid` initializes that data,
`PillarChoice.Valid.insert_scaf` preserves the same choice across a scaffold
placement, and `PillarChoice.owed_insert` proves that its residual owed set erases
exactly the placed cell. This is not yet threaded through `BraidSched`, but it
removes the earlier representational blocker: a partially built two-cell pillar can
now retain its original identity without requiring a fresh `ShapeFits`.

The far-deep thaw has also been factored at this boundary.
`mint_touch_of_held_deep_choice` proves the same `MintTouch ∨ MintTouchRaised`
result using `PillarChoice.Paved`, which asks for the route only for the selected
shape's bottom-up head. The old `mint_touch_of_held_deep` remains as a wrapper that
derives this selected contract from universal `TiePaved`. Thus the false universal
premise has been removed from the core geometric proof; it remains in the headline
only because `BraidSched` does not yet carry the selection and no theorem yet derives
`PillarChoice.Paved` from Java's `pillarScore`/return scheduling.

## The build-order tower

**The guarantee** (`Progress.lean`'s `buildable_on_foot`): any strategy that
draws its next slice from the conforming menu completes any schematic, on foot,
block by block, with a valid plan — and is never stranded: the whole run is
constructed, every maneuver carrying its own movement witness. The strategy is a
black box — nothing anywhere names a build order — so the theorem covers every
planner policy that respects the menu. Its precise shape, for orientation:

- **Choice is per block, across co-open slices** ([`Interleave.lean`](Interleave.lean)'s
  `BlockSched` tower and [`Braid.lean`](Braid.lean)'s `BraidSched` tower, each
  `init`/`progress`/`step`/`complete`). The black box picks any menu block, and
  every step is one `placeBlock` reached by its own walk-justified run, with
  the whole ledger (gates, eligibility, the reservation) re-judged per block
  against the true built world, exactly the checker's per-block recheck. Two
  proven classes: the **span class** keeps one open span at a time (a begun
  slice finishes before another begins); the **stack-braid class** keeps any
  number of slices open at once — blocks genuinely interleaved at the stack's
  top plane, lower slices held open while towers rise over completed ground,
  entries at any level at or above the stack — under three recorded
  disciplines, each satisfied exactly by Java's slice-granular unlocks:
  placements sit at or above every begun slice (`braid`), a slice never begins
  while its footprint overlaps a begun slice's columns (`entrySeal`), and a
  dangered ring's reserve stays in an untouched slice (`sep`). The born-above
  class rides the same granularity: a slice with cells directly over a begun
  blocker (`SealedOn`) is a suspension — Java has not minted its work — and its
  delivery debt comes due at the blocker's completion (`unseals`, Java's
  forced connection): depth-one dependents re-land directly, depth-two
  dependents are Java's pillar class (`Planner.diagonalPillar` /
  `dependSliceOnScaffold`), served as parked riders whose transient in-run
  pillars never outlive a placement. Gap-seeded rings — dangered rings with no
  direct support anywhere, whose seed sits two below — wake the same way at
  their last drain's completion. The stack-braid class still carries the
  `DeepPavedTies` route premise described above; the span-restricted block
  tower keeps its v1 `hnogap`. Both classes cover the full reservation machinery —
  frozen slices, thaws, wakes. The escape certificate is flat — the exit
  corridor at the stance's own plane, the validator's ambient "never stuck"
  assert carried as a class invariant (the recorded class-narrowing: no proof
  ever constructed the raised plane, and Java's raised window closes at the
  next placement; the at-feet jump survives only in `AccessibleFrom`'s exit). The checker's superposition/delivery-pillar footing is the
  persistent rendering of the same pillar axis — real plans keep the pillars
  standing across steps; the model's placement runs break them behind.
- **Nonemptiness is along conforming histories**: at any state reachable by
  conforming choices from a legal start, the menu is nonempty (`progress`,
  `block_menu_nonempty`). From arbitrary states it can be empty — a stranded
  state *is* one with an empty menu.
- **The no-strand condition is a menu rule, not a derived fact.** Placing a
  block must leave every owed block accessible from the forced perch
  (`AccessAll`, judged at the post-placement state). It provably cannot follow
  from the ledger rules alone — a block can pass every ledger check and still
  strand — so it filters the menu, exactly mirroring the Java planner's own
  descent guard. The theorems with content around it: the filter never empties
  the menu, every accessibility fact executes as real movement, and the
  invariant persists through any choice.

Four files, mirroring the Java split:

| File | Contents | Java counterpart |
|---|---|---|
| [`Definitions.lean`](Definitions.lean) | the world model: grid, ground, schematic, the plus-shaped gate/sky boxes and the pillar box, player state, columns, slices with their two-population gates | the vocabulary shared by planner, slicer, and validator |
| [`Rules.lean`](Rules.lean) | what a valid plan is: `Step` (placement physics — atomic slice or single block — plus the gate constraint), `Walk`/`Maneuver`/`Escape`/`Climb` (the flat corridor walk, the return maneuver with its one terminal descend-onto drop, openness to the exterior, the navmesh's 12-move repertoire), `AccessibleFrom` (the no-strand guard's reachability), `WalkRun` (every teleport maneuver-justified) | `PlanValidator.java` |
| [`Strategy.lean`](Strategy.lean) | what a conforming strategy may do next: the delivery shapes, the band flood with peels and leave ranks, the charge ledger, the direct-support reservation, the suspensions, the `Conforming` menu | `SliceManager.java` and `Planner.java`'s serve loop |
| [`Progress.lean`](Progress.lean) | the slice-level tower: any conforming choice preserves the ledger, the menu is never empty, the completion induction, and the slicer that computes the strategy's inputs from the schematic | — |
| [`Interleave.lean`](Interleave.lean) | the block-level tower: the `BlockSched` class invariant over true mid-fill states (no slice-atomicity), the `BlockConforming` per-block menu with its anchored guard and escape certificate, and `init`/`progress`/`step`/`complete` — the per-block chooser, one open span at a time | `Planner.java`'s per-block placement loop, as the checker replays it |
| [`Braid.lean`](Braid.lean) | the stack-braid tower: `BraidSched` re-anchors the span class on the **window** (the rider prefix) and the per-slice open tops (`opensTops`/`stackSep`), so slices stay open across levels while `BraidConforming` puts blocks of all top-plane slices on the menu at once; riders carry their own corridors (`ContB`, whose anchor also admits the parked-pillar pin), slices over begun blockers park as the sealed suspension (`SealedOn`/`unseals` — Java's slice-granular unlock and forced pillar connection), gap-seeded rings wake as parked riders at their last drain's completion, the reservation rides as the untouched reserve (`ReserveUntouched`), and `init`/`progress`/`step`/`complete_flat` compose into the conditional `braid_buildable_on_foot` theorem | the checker's interleaved-trace validation, in the model's vocabulary |

`buildable_on_foot (schematic) (start)` assumes only physical facts: every block
sits at `y ≥ 0` and below the start; every block has a potential support in its
own gate box — ground or another schematic block ("no floating islands"); the
start column is schematic-free. The slices, their structure, every band rank,
and the exterior are computed and proven from the schematic itself. It concludes
in a `WalkRun` ending with the schematic built.

**Block granularity.** The concluded run is `blocky`: every placement in it is a
single block (`Rules.lean`'s `Step.placeBlock`), landed against a solid face below
or beside it (`placed_against_solid`, ground included), from a jump or perch
stance, with every movement between placements walk-justified — the return
maneuver and the navmesh connection are in the theorem's conclusion, not an
execution convention. Under it: `fill_slice`/`ShapeFits.executeBlocks` fill any
served slice cell by cell (each further cell placed from a perch atop an
already-placed neighbour, headroom from the still-unbuilt target's own sky box),
`block_menu_nonempty` gives the block reading of "the menu is never empty" (a
conforming choice's entry block is always a placeable, unbuilt schematic cell),
and `span_access` is the anchored accessibility: the player's position after every
block is forced — atop the block just placed — and every other unlocked pending
slice either keeps its reach guarantee through the span or keeps the anchored
no-strand fact at the span's end. On top of this sits
[`Interleave.lean`](Interleave.lean): the *choice* itself at block granularity.
`BlockSched` carries the class invariant at true mid-fill states — the ledger as
the checker's per-block world (`PeelSoundBlk`, the begun-slice discipline that
keeps every pending slice's static corridors provably open mid-build), the
one-open-span discipline, the anchor atop the last placement, and the escape
certificate (`EscapeCert`, the model twin of the Java planner's maintained
`escapeStance`/`escapeY`). `BlockConforming` is the per-block menu — ledger
recheck, anchored route, the per-block `preempt` guard, own-slice continuation,
wake coverage, and the fresh escape, all judged at the placement's own
post-state and re-established by identity, never transported. And on top of
*that* sits [`Braid.lean`](Braid.lean): the same tower with the one-open-span
discipline widened to the **open stack** — begun slices persist across levels
(footprints pairwise non-overlapping, `stackSep`, so every begun top stays
provably clear, `opensTops`), `braid_frontier` puts every top-plane begun
slice's frontier on the menu simultaneously with no delivery arm at all (the
route is the slice's own leave corridor at its frontier plane, reached by
descent from any height), and fresh `+1`/`+2` unlocks ride window cells as
`ContB` — the continuation shape bundled with its own escape corridor, carried
because a completed seed slice's leave charge can no longer re-derive it. The
reservation rides along the Java way: `ReserveUntouched` keeps every dangered
ring's reserve inside an untouched slice — exactly what slice-atomic plans do
implicitly — so a frozen slice is provably untouched (`begun_not_frozen`) and
thaws land in the span tower's own re-entry territory. Born-above dependents
park as the sealed suspension (`SealedOn`) until their blocker completes, then
re-land at the landing plane — directly at depth one, by Java's transient
pillar at depth two (`unseals`, the parked rider pin in `ContB`'s anchor). A
gap-seeded ring (no direct support anywhere, the seed two below) rides the
reserve's own wake arm while its drains pend and re-lands the same way at its
last drain's completion — the seed shape pinned at the landing plane, its
corridor the head-band flood of the ring's own rank, clean because the ring
was not waiting. The braid headline additionally carries the finite,
semantically exact `DeepPavedTies` premise described under “Current proof
boundary.” Its driver is the **scaffold-free** induction
(`complete_flat`), which is the whole class from an exterior start: block steps
keep the scaffold set verbatim, and while nothing stands the invariant's pillar
arm is void, so every unsuspended slice is delivered and the selection lands on a
block item — the pillar tier is *dispatchable* at `σ.scaf = ∅` (`braid_mint` and
`mint_guard` place the first pillar themselves, exactly as Java's `scaffoldOnto`
does, its guard read at the item's own post-state) but is never the offer while
the class delivers. That is about *persistent* scaffold, not about placing
none: the pillar cells of a `gap`/`diag1`/`diag2` fit are jump-placed and broken
inside the placement's own run (`placeEntryBlock`, which is why `PlacedRun`
demands `σ'.scaf = σ.scaf`), so pillar-only schematics — a cap over a hollow
column, served from a wall top by its unique `diag1` fit — are built by this
driver with real scaffold placements and an empty scaffold set between steps. That is also what settles the anchor-born pillared
mint — with nothing standing, the menu's pillared exemption is void and the
invariant's own delivery disjunction covers the mint at the anchor plane. The
scaffold-bearing driver (`complete`) carries that one question as an explicit
hypothesis — but no longer as a *delivery*. The born-above mint is served by its
pillar's **base cell**: the fit's lowest cell, whose underside IS the fit's own
support and whose two head cells are clear (`lowCell_data`), reached by the base's
certified two-leg route and placed by one `Step.scaffold` (`BaseRoute`,
`placedPillarRun_of_base`, `braid_mint_based`) — Java's `scaffoldOnto`
jump-placing bottom-up, each cell raising the perch until the block is
side-placed off the pillar's top. Only that route is assumed (`progress`'s
`hbase`): a navmesh `Climb` to an exit stance no lower than the base, then one
non-ascending `Maneuver` onto it. That composite is the corpus-universal fact
(1,062,378 pillar decisions, no exception: the chosen base never above the feet,
`escY` never below them, a non-ascending floorless route from the escape stance
always present), and it is deliberately NOT `stanceReach == 2`
(`navmesh.connected(base, playerSuperposition)`, 97.97%) — that is
`pillarScore`'s best branch, and the fallbacks defer the base to the return
schedule, which is the same maneuver. Every certificate the item
carries is route-blind and shared with the exit route (`braid_mint_item`), its
corridors being the slice's own peel porch (`mint_porch`) and leave rank.
`bornAbove_undelivered` records why the *delivery* route was not a local fact: at
a scaffold-bearing state a mint born one above the anchor can sit in a shaft
sealed by its own built gate cells — ledger-legal, since a slice's cells in a
band's head row raise no charge in it — where every delivery arm's exterior
corridor at the anchor plane is gone even though the serve itself (a local flat
walk, or the raised walk over the gates with one terminal drop) is there.
`standingPin_undeliverable` sharpens the same question for the *standing* pin: at
a well-formed anchor state whose parked ring rests on a standing scaffold with a
second pillar on the one built column beside it, corridors are live at BOTH the
anchor and the raised plane and still no delivery arm holds — the serve climbs
the pillar wall onto the block's own cell, a raised approach no arm records — so
the pillared exemption cannot be repaired by bounding it with the feet plane, and
the pin's climb source (`ScafPin`'s `nb`) is column-forced but not
clearance-forced (`scafpin_source_column` against `scafpin_pin_off_fresh` and
`scafpin_source_witness_shallow`). Nor can it be *replaced* by Java's re-lock.
`Relocked` names Java's rule as Java keys it — on the fit's owed cells, PLANE-BLIND:
neither `handleProximityUnlock` (`Planner.java:522-568`, 99.2% of re-locks, pure
direct-face-contact geometry at `:527-544`, its `d1` pillar arm feet-guard-free at
`:602-605`) nor `handlePeelUnlock` (`:637-653`, `!anyImprinted`) tests an altitude,
and 760,315 of the corpus's 1,062,378 re-locks sit exactly AT the feet. It
transports across any placement off its slice (`Relocked.mono_insert`), and its
at-or-below-the-anchor bucket is delivered by the re-lock's own fit
(`relocked_low_delivered`). **The re-lock is now an ordinary gate.** `Gates` carries
Java's second gate population outright: the pillar cells `addScaffold` mints as
one-block slices (`SliceManager.java:909-950`) and `dependSliceOnScaffold` enters as
gates of the slice they were pillared for (`:981-983`), owed until SCAFFOLDED exactly
as a schematic cell is owed until BUILT. The pillar population's box is `pillarBox` —
the cells `scaffoldOnto` inserts (`Planner.java:672-693`), which reach the block's own
level because a lateral pillar stands *beside* its block — and `cells_mem_pillarBox`
bridges it to the five delivery shapes. `Committed` names the one scored candidate
(`pillarScore`, `Planner.java:711-747`) whose cells are owed, and
`gates_locked_of_committed` proves the criterion: a slice whose committed pillar cell
is owed-but-unplaced fails the ORDINARY `Gates` predicate — no plane test, no
`Pillared` conjunct, no exemption arm. **And the block menu reads it as one.**
`BraidConforming.gates` is `Gates schematic σ.built T (owed T) σ.scaf`, so a slice
`dependSliceOnScaffold` has locked is not on the block menu at all — Java's serve loop never
places a block from a locked slice. `PillarConforming.gates` stays PLAIN, and must: the pillar
item's subject is the scaffold cell `addScaffold` minted, and the slice it serves is precisely
the locked one. The class carries the population itself: `BraidSched`
takes `owed : Finset Pos → Finset Pos` and `committed` names, PER SLICE, the fit whose cells
`dependSliceOnScaffold` made gates of that slice and no other. The threading is keyed twice —
ON THE ANCHOR and ON STANDING SCAFFOLD.
`begun_relocked_uncommittable` refutes the unkeyed field `∀ T ∈ remaining, Relocked →
Committed owed T`: at the state `init` leaves for a two-block ground slice it contradicts
`begunGates`, because `Relocked` is an existential over fits and holds through a wholly
redundant `diag1` candidate beside a block that already rests on ground, where Java
registers the resting contact and never pillars (`Planner.java:527-544`). The keyed field
`atop < lvl T → Relocked → Committed owed T` — `handlePeelUnlock`'s plane test
(`Planner.java:640`) — survives it, since `braidLe` puts every begun slice a plane under
the anchor, and `mint_arm_of_gates` proves it still kills the exemption's mint half:
above the anchor a re-locked slice fails `Gates` outright, at or below it its own fit
delivers (`pillared_split_low`). `pillarBox_bornAbove_disjoint` is why the population must be
PER SLICE and not one global set — its disjointness argument reaches the begun stack only, and
its docstring carries the bug report for the rest — and `standingDep_of_scaf_fit` is why the
surviving half is standing only: the scaffold arm of `ShapeFits.ground_or_scaf_lateral` is
reachable through `lateral` alone, so its cells are empty. The second key is
`σ.scaf.Nonempty`, on the field itself, with `BraidSched.owedFlat` (nothing standing, nothing
committed) as its other half: the pillar gate is the *persistent* pillar's gate, so while no
pillar persists there is nothing for it to name — and that is what keeps the whole population
out of the scaffold-free driver, along which the owed-form and the plain `Gates` coincide. It
has to: a born-above `Relocked` slice already exists at the state `init` leaves (a cap over a
hollow column), and committing it would lock the very slice `complete_flat` builds by placing
that same cell transiently inside the cap's own run (`ShapeFits.placeEntryBlock`).

**The proof-side map is a FUNCTION OF THE STATE, and both keys run in both directions.**
`owedAt` is that function — `committedCells` where something stands and the slice is a live
above-anchor re-lock, `∅` everywhere else — and `exists_committed` is its packaging, so
`committed` and `owedLive` (a model name is never stale: standing scaffold, the anchor
strictly under it, and the live cell-owing fit it was read off) are both DEFINITIONAL at every
producer, with no transport lemma between states. This is not Java's persisted choice:
`acceptedCounter_commitmentAmbiguous` proves that two different exact names can inhabit the
same state. The map is also not monotone: the anchor rises past a named slice, and holding the
name would lock a slice the block menu has to serve.
Clearing on the anchor is the same Java test as naming on it (`Planner.java:639-640`) read the
other way — at or below the feet a freed slice is REGISTERED, never pillared — and the model's
at-or-below population needs no persistent pillar either, `relocked_low_delivered` serving it
from its own fit with the cells jump-placed inside the placement's own run. Four projections
spend the field: `gates_owed_of_le` (at or below the anchor), `gates_owed_of_flat` (nothing
standing), `gates_owed_of_not_relocked` (no cell-owing fit) and `gates_begun` (`braidLe` plus
the first), and between them every `BraidConforming` producer but the entry tier gets the
owed-form for free.

**The exemption is anchor-keyed, and its at-or-below half is gone.** The plane-blind
`σ.scaf.Nonempty ∧ Pillared` arm is retired: `BraidSched.deliv`, the menu's
`guard`/`wake`/`unseals`, `PillarConforming.guard` and every helper premise that mirrors
them now read `σ.scaf.Nonempty ∧ ((∃ h, StandingDep …) ∨ (k < lvl T ∧ PillaredMint …))`,
where `k` is the plane the obligation delivers at — `atop` for the class, the placement's
own `b.y + 1` for the menu. That is `handlePeelUnlock`'s plane test (`Planner.java:640`)
made explicit, and it deletes the mint half of the exemption for the whole
at-or-below-the-plane population: `pillared_split_low` delivers such a slice from its own
fit, so no obligation may excuse it. What survives is exactly two shapes — the standing pin
(`standingPin_undeliverable`'s irreducible half) and the mint born strictly above the plane
(`bornAbove_undelivered`'s), and `BraidSched.deliv_pure` retires the second wherever the
consumer holds the OWED-FORM predicate for the slice it is asking about: above the anchor a
re-locked slice fails it outright, so only the standing pin is left. **The guard family reads
that PURE form.** `BraidConforming.guard`, `PillarConforming.guard` and `unseals` take
`Gates schematic σ.built T' (owed T') σ.scaf` as their premise and exempt only the standing pin:
**seventeen pure sites against seven keyed.** On the guard family the premise is free for
`progress` — an *added* premise only weakens an obligation, so no selection tier moved. On
`BraidConforming.gates` it is not free, and what pays for it is THE PILLAR-TIER DISPATCH: a
pillar-locked slice cannot be a block item, so `progress_topped` hands it to the pillar tier
instead (`hlockfoot`). `owedLive` puts the live name strictly above the anchor and the tier's
own trigger — or a bare delivery, through `deliveredB_near_anchor` — puts it within one, which
is exactly `braid_mint_based`'s born-above premise. The dispatch is confined to
`σ.scaf.Nonempty` states, where `hbase`/`BaseRoute` already live and which `complete_flat`
never visits, so the headline stays outside it. Seven sites
stay keyed and each has one reason: `wake` (with `step`'s matching by-cases and the three
gap-seed helpers) because `gap_seed_mint`'s seed geometry needs the mint exclusion to rule out a
`diag1` over a standing pillar — `bornAbove_undelivered` territory; the `deliv` arm itself
because that is what `deliv_pure` consumes; and `relocked_flat` because the plane test is its
subject. The mint half is closed under a pillar
placement up to the standing half (`PillaredMint.mono_scaf_insert`) and delivery itself
rides a pillar placement unless the placed cell is one of the witness fit's own — in which
case `cells_y_ge` pins the served slice within a plane of it (`DeliveredB.mono_scaf_insert`),
which is where the keyed half is discharged.

One BUG REPORT still keeps `Relocked` a name
rather than a `deliv` suspension, carried in full at its site — in `relocked_flat`'s
docstring: the born-above half's serve is
`scaffoldOnto`'s travel to the pillar base (`Planner.java:657-699`), which the
model assumes as `progress`'s `hbase`/`BaseRoute` under a `σ.scaf.Nonempty`
premise, while `relocked_flat` shows the suspension is only ever taken at
`σ.scaf = ∅` — the fix is to discharge `BaseRoute`.

A second BUG REPORT remains on the pillar tier's *choice of fit*. (a) Java: `addScaffold`
mints the cells of the ONE candidate `pillarScore` chose and `dependSliceOnScaffold` gates the
slice on exactly those (`SliceManager.java:909-950`, `:981-983`), so the pillar Java builds is
the pillar the slice is locked on. (b) Now proven: `Committed` names EXACTLY
`(sh.cells b).toFinset`, not an arbitrary superset. The former `Committed.mono_owed` is gone,
so one commitment can no longer contain the cells of alternative fits. But exactness does
not imply identity: `acceptedCounter_commitmentAmbiguous` proves that the same state and
slice admit two different exact commitments, including the bad/good pair above. Thus
`committedCells`/`owedAt`'s `Classical.choose` cannot be treated as Java's choice, and merely
reselecting `PillarConforming` from `hW.committed` would only make two proof-side arbitrary
choices agree. The fix must carry selection history (chosen `b`, shape, and residual owed
cells) through `BraidSched`, or formalize the deterministic Java scan and score. Only then
can the locked dispatch prove that it places a cell of the actual owed pillar.

**The reunion menu.** `Conforming`'s two positional guards each carry a wide arm
(`Strategy.lean`'s `AccessAll` over `Rules.lean`'s `AccessibleFrom`): the chosen
slice may be entered *above* the feet when it is accessible from them by a
navmesh climb or the full return maneuver, and every other unlocked, unsuspended
slice must stay accessible from the perch the placement forces — the anchored
no-strand guard, judged at the literal post-placement state, which is exactly the
state the service lands in (the invariant is re-anchored from each choice's own
guard, never transported — accessibility does not survive placements in general).
The widened menu is executable movement end to end: `Step.climb` is the navmesh's
single move as physics, and `climb_run`/`access_place`/`access_serve_slice`
compile every arm of an `AccessibleFrom` route into the same walk-run form the
shape entries produce. The wide arms are what make the menu contain the Java
planner's reunion-form choices; the landing-row arm alone does not.

**Scaffolding.** There is no scaffold menu: scaffold is never chosen by the
strategy, only laid by the execution of a chosen slice — the delivery shapes'
pillar cells (`gap`/`diag1`/`diag2`), jump-placed feet by feet on the way up and
broken behind (every span ends scaffold-free), plus the one transient feet
scaffold of the at-feet-jump exit. Scaffold physics
(`Step.scaffold`/`unscaffold`): never in a schematic cell, never over an unbuilt
work's gate box (the `addScaffold` gate), solid to stand on, **passable for
corridors** (`openCol` reads the built set only — a scaffold never seals an
escape). A shape whose pillar cell is gated on unbuilt schematic is `Waiting` —
the suspension, not an error. The Java planner additionally mints *persistent*
scaffold works (`addScaffold` slices scheduled through the same ledger as
schematic blocks); the proven tower models only the transient pillars — the
persistent-scaffold-work axis is the checker's territory today.

Each file's module docstring is its own tour; the section prose in
[`Progress.lean`](Progress.lean) narrates the proof tower layer by layer.

## The conformance checker

**The ledger menu is decidable.** `Progress.lean`'s final section proves
`Decidable (LedgerStep (extOf schematic) …)` and
`Decidable (ReserveFor (extOf schematic) …)` as honest instances — no side
conditions, the bounding box computed internally from the cells in play — so a
span replay (`replayB`) is a decidable proposition stated wholly in the proven
menu's own vocabulary, and `replayB_sound` certifies, through
`span_linearize`, that a passing replay's completion order is a
ledger-conforming sequence. Under the instances sits a decision core proven
*exact*, not mirrored: the band flood equals `FloodReach` in both directions
(`floodB_sound`/`floodB_complete`), and the bounded rank searches equal
`HasPeel`/`HasLeaveRank` (`peelB`/`leaveB`, complete because a least
first-contact round is at most the band's cell count). The positional fields
(shapes below the feet, the guard, the entry corridors) are the
player-position axis PLAN §13 audits separately.

[`Conformance.lean`](Conformance.lean) is the fast, unverified twin: the same
ledger semantics over hash-set BFS, plus the positional diagnostics the
certificate deliberately omits. It screens the trace corpora the Java
`PlanValidator` dumps and replays them **block by block** — the state is the set
of placed cells, the finished slices are derived, and every block is judged
against the menu at the true built world of that instant. The full positional
serve check runs at each slice's first block; the ledger (gates, eligibility,
the direct-support reservation) is rechecked at *every* block against the
current built-set. Gates and eligibility persist by `menu_mono`, so their
per-block recheck is a formality; the reservation — the one non-monotone rule —
is the substantive per-block guarantee.

```sh
# Java side: dump every validated plan (PlannerTest + PlannerFuzzTest)
JAVA_HOME=... ./gradlew test --tests 'baritone.builder.Planner*' \
    '-Dbuilder.traceDump=/path/to/traces'
# Lean side: replay each trace's slice order against the menu
docker run --rm -v "$PWD":/work -v /path/to/traces:/traces builder-lean4 \
    sh -c "lake build conformance && ./.lake/build/bin/conformance /traces"
```

Each placement line carries the Java planner's superposition feet hint, its
escape certificate — the witness chain (reachable exit stance whose plane
floods to the exterior, landing corridor at or below it, climb by walk
connectivity) for the claimed plane — and the maintained escape guarantee
(stance + plane), all verified by a block-granular movement pass against the
exact built set (partial slices included), alongside the plan's walks,
placements, and return corridors. The positional side-conditions are therefore
judged at verified facts of the built world, and nothing positional rides on
Java's word. Scaffold lines are checked too: physics and escape emission in
the movement pass, the `addScaffold` gate (never a schematic cell, gate box
built) in the order pass; scaffolds then count as footing for the guard's
climbs but never seal a corridor — the model's exact semantics.

The menu also carries the **anchored no-strand guard** (`strandReason`): every
placement must leave the player — atop the fresh block, by the placement's own
physics — with a climb or a descending-return route to every owed block (the
pending, unlocked, unsuspended work minted at or below its unlock instant's
verified plane), the emitted escape retained only while its stance stays
climb-reachable from the new perch. `conformance --menu <trace> <k>` evaluates
the whole menu counterfactually at an instant; on the pinned reunion test at
the all-`X` instant it reports M and S on the menu and B off it *solely*
because placing B strands the player below the owed work — the descent
invariant, recognized from the world alone. This guard is the checker mirror
of `Conforming`'s `AccessAll` arms.

**What the checker carries vs. what the proofs carry.** The theorems never
consult traces; the checker's load-bearing roles are exactly: (1) bridging the
unverified Java to the proven menu at all — its choices are checked against
the menu, trace by trace; (2) the *persistent* delivery pillars — real plans
interleave pillar scaffolds as separate steps and walk over them
(superposition footing), where the proven classes bundle the pillar into one
placement run and break it behind; (3) its own
honesty — the guard judges
at Java's emitted feet/escape data, so that emission is movement-verified.
The guard's routes run over the real solid world plus exactly two entitlement
footings, both facts of the planner's real repertoire: **owed cells** (place
owed work under your own feet on the way — build-as-you-climb, exercised by 8
fuzz traces and nothing in `PlannerTest`) and **delivery pillars** (beneath
each stance of each owed work, the vertical run of free, non-schematic,
gate-clean cells grounding out on solid — what `scaffoldOnto`/
`dependSliceOnScaffold` may erect to serve that work, and nothing more:
gate-cleanliness forbids scaffolding over unbuilt work, stance attachment
forbids free travel towers). Under these the full corpus is clean — 90,999
traces, 0 skips, **0 fail** — while the demo's stranding placement stays off
the menu. The honest model note: the delivery-pillar footing is the checker's
rendering of the *scaffold-work axis* the proven tower does not yet model
(its shapes carry only the 1–2-cell solid-support pillars); threading
persistent scaffold works through the model is the scheduled port.

## The 3-splitters proof

[`ThreeSplitters/`](ThreeSplitters/) holds the two guarantees the PLAN §9
scheduler rests on: no reachable state forces a 3-way split (Rule C-7), and the
deadness-hint wake system never misses a subscribed downgrade. Interface:
[`ThreeSplitters/README.md`](ThreeSplitters/README.md); guided tour:
[`ThreeSplitters/OUTLINE.md`](ThreeSplitters/OUTLINE.md).

## The python tools

Adversarial searchers and fuzzers — hypothesis selection only, **never part of
the trust chain**. They found the countermodels (the fortress family that
deadlocked the weak charge ledger) and stress-tested candidate rules before
anything was proved or ported.

| Tool | What it does |
|---|---|
| [`progress_fuzz.py`](progress_fuzz.py) | adversarial rollouts of random conforming strategies over generated schematics |
| [`fortress.py`](fortress.py) | builds and machine-verifies the engineered fortress schematics (the weak-ledger deadlocks) |
| [`static_hthaw_search.py`](static_hthaw_search.py) | enumerates invariant-satisfying built-sets per schematic, hunting frozen minima |
| [`mutual_dynamic.py`](mutual_dynamic.py) | rollouts on the mutual fortress (30/30 weak-ledger deadlocks; 0/30 under the strict floor) |
| [`engineered.py`](engineered.py), [`dissect_hit.py`](dissect_hit.py) | audit runs of hand-built cases; minimize and dissect searcher hits |
