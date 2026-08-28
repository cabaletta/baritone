# Lean proofs for the builder

Machine-checked backing for the builder's planner: one Lake project (Lean 4 + mathlib)
making three claims. Everything below is a pointer to a theorem statement; the proofs
under them (some sixty thousand lines) never need to be read, because the Lean kernel
has checked them. What a reader needs to trust is the *statements* and the *definitions*
they quantify over — and those are deliberately kept small and in one place each.

## 1. What a valid plan is

The definition of a valid plan is implemented twice: executably in
[`PlanValidator.java`](../../../../../test/java/baritone/builder/PlanValidator.java)
(with the helpers it calls in `SliceManager`, `Work`, `Planner`, and `Navmesh`)
and formally in [`Rules.lean`](Rules.lean), over the world model of
[`Definitions.lean`](Definitions.lean).
Both are kept as simple as possible so they can be read side by side and checked against
each other directly: the placement physics (stance, support, headroom, the ten-cell
gate box — the one dependency constraint — and the mid-burst freshness sweep: a
burst-served block's whole same-level schematic component must be untouched, the
validator's placed-slice-mate check rendered as `Step.placeBlock`'s `hmate`), the
movement (flat corridor walks, the descent-only return maneuver with its single terminal
drop, the navmesh's twelve-move repertoire), and openness to the exterior. `Rules.lean`
contains definitions only — no proofs — and nothing in it names a strategy, an order, or
a menu.

## 2. The strategy is guaranteed to succeed

There is a strategy implemented in Lean — the Lean implementation of the Baritone 2
strategy. At every state it offers a *menu* of blocks that may legally be placed next,
and it maintains invariants under which that menu never goes empty until the schematic
is complete: whichever menu item the builder picks, every invariant survives and the
build can always be finished. Which item gets picked is a black box; the guarantee is
universal over the menu, and it is the Lean kernel that assures it.

The theorems are stated in [`GuaranteedProgress.lean`](GuaranteedProgress.lean):

* `menu_nonempty` — while schematic blocks remain, the menu offers at least one item.
  This is the abstract strategy menu (`MenuG`): ordinary candidates carry either a
  static flat certificate or the planner's no-strand condition at the landing, and
  retained candidates carry that landing condition. Java checks the dynamic condition
  even in the static-flat case, so its accepted choices inhabit this menu although the
  abstract menu may permit additional statically safe ordinary choices;
* `any_menu_choice_safe` — ANY menu item (universally quantified — nothing in the
  statement picks a block) leads to a state that is back inside the class, with the
  schematic still completable from it. Read it as *preservation plus completability*
  rather than as run-existence from scratch: a menu item already carries a route to its
  block (`BraidConforming.route`, which on one disjunct is a finished run), and what this
  theorem adds is that every invariant survives the step and the build can still finish;
* `any_retained_choice_safe` — the same for a *retained-altitude* placement: one made
  below the player's anchor while begun work remains above it. **Java makes them** —
  9,330 of the 92,067 corpus traces contain one — and they are the retained arm of the
  same `StrategyItem`. Such a placement must pass the planner's own no-strand
  filter at its landing, the speculative check Java runs before it will offer a block
  (`Navmesh.imagineDescentThreatIfPlacedAt`), stated in the model as `LandingGuard`. It
  is a hypothesis here because Java computes it per candidate rather than maintaining it
  as an invariant; for Java's real retained placements it is discharged, not assumed, at
  every placement of an accepted trace (`Reflect.accepted_step_guard`, from the
  validator's own no-strand row). `strategy_completes_any_schematic` carries no such
  hypothesis;
* `any_strategy_choice_safe` — the preceding two cases unified over the literal
  two-arm `StrategyItem`; whichever guarded item the black box selects, the step is
  legal, the scheduler is preserved, and completion remains possible;
* `strategy_completes_any_schematic` — end to end: for any schematic at or above the
  floor whose every gateless slice rests on it, a legal, walk-justified,
  validator-strength block-by-block run builds exactly that schematic, from a start the
  theorem constructs rather than assumes. It includes Java's exterior flood after every
  block/scaffold placement and on both sides of every return. Every burst in that run
  serves a wholly untouched slice — the
  validator's mid-burst slice-mate rule is a hypothesis of the placement step itself
  (`Step.placeBlock`'s `hmate`), so the guaranteed schedule is validator-clean by
  construction, not by inspection.

**The menu is genuinely two-armed.** `StrategyItem` is either an ordinary
`BraidConforming` item with a flat static proof or landing guard, or a guarded
`RetainedBlockConforming` item at the maintained anchor. The non-emptiness proof happens
to construct an ordinary witness, but retained Java choices are inhabitants of the same
menu, not a conformance-only side category.

## 3. Accepted traces followed that same strategy

There is a validator implemented in Lean ([`Conformance.lean`](Conformance.lean)) that
replays a planner trace file block by block and checks that every placement was
physically legal and on the menu — the physics, the movement, the escape certificates and
the menu rows all re-derived from the built world rather than believed. (Not *every* field
a trace carries is independently derivable: a pillar commitment's existence, for one, is
not falsifiable from the world alone. Where a hint could otherwise be inflated it is tied
back to the world — a certificate's jump bonus, for instance, is admissible only at a cell
the plan actually fills.) It agrees with every single placement the Java planner
produced across `PlannerTest` and `PlannerFuzzTest`: 92,067 traces — every one passes,
0 skipped, 0 failed. (A trace violating the input contract — no flat terrain plate under
the schematic — would be *skipped*, never judged; none is. And the validator genuinely
rejects: the tamper suite mutates accepted traces' placements, certificates, and reserves
31 ways — the 28 real corruptions all fail, the 3 benign controls still pass.)

And it is proven, in Lean, that this validator only passes a trace that followed the
strategy. The theorems are stated in [`TraceSoundness.lean`](TraceSoundness.lean); the
three take acceptance as their only hypothesis about the trace; the executable floor
check is reflected to `BottomSupported` inside the proof:

* `accepted_trace_builds_the_schematic` — an accepted trace is a valid plan: its exact
  action-by-action event image is a legal, walk-justified `ValidatorRun` that builds
  exactly the schematic, satisfies every exterior-flood row, and obeys the atomic
  scaffold grammar `S [S] P U [U]`;
* `accepted_trace_on_the_menu` — every placement of an accepted trace is a menu item,
  judged at the state the replayed run actually visits. The predicate is a
  `StrategyStep`: the exact guarded ordinary-or-retained `StrategyItem` consumed by
  `any_strategy_choice_safe`, together with the parked successor schedule. The lower-level
  `accepted_trace_structural_item` retains the detailed checker-state decomposition;
* `accepted_trace_never_stuck` — from every placement of an accepted trace, the rest of
  the schematic is still completable by the proven strategy: an accepted planner never
  paints itself into a corner.

## Verifying it

The build cache lives **outside this tree**, at `/var/tmp/baritone-lean-ra/lake` (11 GB of
mathlib artifacts; the bind mount keeps it off Dropbox and on local NVMe). `-u` keeps
artifacts owned by the invoking user, and non-root needs a writable `HOME`.

```sh
mkdir -p /var/tmp/baritone-lean-ra/lake
docker build -t builder-lean4 .
alias leanrun='docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$PWD":/work -v /var/tmp/baritone-lean-ra/lake:/work/.lake -w /work builder-lean4'
leanrun lake build
leanrun lake env lean AxiomCheck.lean
```

[`AxiomCheck.lean`](AxiomCheck.lean) prints the axioms under exactly the headline
theorems — the eight linked above, plus the [`ThreeSplitters/`](ThreeSplitters/)
development's. Every line must read `[propext, Classical.choice, Quot.sound]` —
mathlib's three standard axioms. `#print axioms` is transitive, so a `sorry` or a project-specific axiom
anywhere beneath these statements would surface here; there are none.

To check the corpus claim yourself:

```sh
# Java side: dump every validated plan (PlannerTest + PlannerFuzzTest)
JAVA_HOME=... ./gradlew test --tests 'baritone.builder.Planner*' \
    '-Dbuilder.traceDump=/path/to/traces'
# Lean side: replay every trace against the menu (the trace dir needs its own mount)
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$PWD":/work -v /var/tmp/baritone-lean-ra/lake:/work/.lake \
    -v /path/to/traces:/traces -w /work builder-lean4 \
    sh -c "lake build conformance && ./.lake/build/bin/conformance /traces"
```

## What is *not* claimed

* **One world shape is covered.** Every verified statement is about a world whose terrain
  is a single flat one-cell-thick plate with the schematic on top: the checker *skips* a
  trace whose terrain is anything else (`Conformance.ingestOk`), and the Lean model has no
  pre-existing terrain above the floor at all. The corpus's "0 skipped" therefore reports
  that the test generator only builds flat worlds (`AsciiWorld.addBuildplate`), not that
  uneven terrain was checked and passed. Java's planner itself does not reject non-flat
  input, so it will attempt worlds nothing here can ingest.
* **The converse of claim 3 is unproven**: no theorem says the validator accepts every
  menu-conforming trace. A rejection is a diagnostic, not a verdict.
* **The corpus is drawn from traces Java already accepted.** `PlanValidator` dumps a trace
  only after its own validation passes, so the Lean checker has never been shown a plan
  the Java validator rejected.
* **No theorem is about `Planner.java` itself.** The bridge from the Java planner to
  the proven strategy is claim 3 run on Java's traces — per-trace evidence, not a
  universal refinement of the Java code. (The traces carry the planner's movement and
  escape data, and the validator movement-verifies all of it against the built world,
  so a passing trace cannot rest on Java's bookkeeping.)
* **The corpus result is a measurement**, decided by running the checker over 92,067
  traces, not a kernel fact. What the kernel guarantees is what a `pass` means.
* `strategy_completes_any_schematic` carries the `BottomSupported` input contract for an
  arbitrary schematic. `accepted_trace_never_stuck` does not repeat it: a passing trace's
  prologue already checked the executable equivalent, and `bottomSupported_of_pass`
  reflects that check into the model. Java's own intake is a related but different test —
  a solid face under every block of the initially unlocked slice, and a refusal of any
  schematic with more than one gateless slice — so the guarantee here reaches shapes the
  planner declines to attempt, and on a world that is not one flat plate the Java test is
  the weaker one.
* **The safety and nonemptiness statements are judged at scaffold-free scheduler
  states** (`σ.scaf = ∅`) — the class accepted traces provably inhabit at every act
  boundary, because each pillar burst is verified to be a single atomic act
  (`Reflect.replay_burst_atom_of_pass`). Burst-opening scaffolds are adjudicated on the
  pillar menu by `Reflect.replay_menu_of_pass`'s scaffold arm; the linked
  `accepted_trace_on_the_menu` covers the schematic placements.

## Reading further

* [`OUTLINE.md`](OUTLINE.md) — the guided tour: what each file contains, how the proof
  towers stack, how the validator's two passes work, and where the boundaries are. The
  proofs themselves live under [`proof/`](proof/).
* [`ThreeSplitters/`](ThreeSplitters/) — a separate development: the PLAN §9 scheduler's
  3-way-split impossibility and the wake system, with its own
  [README](ThreeSplitters/README.md) and [OUTLINE](ThreeSplitters/OUTLINE.md).
