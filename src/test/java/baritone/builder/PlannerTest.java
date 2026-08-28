/*
 * This file is part of Baritone.
 *
 * Baritone is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * Baritone is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with Baritone.  If not, see <https://www.gnu.org/licenses/>.
 */

package baritone.builder;

import baritone.api.utils.BetterBlockPos;
import org.junit.Test;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

import static org.junit.Assert.*;

/**
 * End-to-end tests for the v0 {@link Planner} on {@link AsciiWorld} cross-sections: build the terrain, run the greedy
 * loop, then replay the finished plan step by step against a fresh navmesh (the PLAN §13 validator posture: legality
 * is re-derived from physics, never trusted from the planner's own bookkeeping).
 */
public class PlannerTest {

    /**
     * Run the planner on the drawn world, then replay its plan on an independent copy ({@link PlanValidator}).
     */
    private static List<Planner.PlanStep> solveAndValidate(AsciiWorld world) {
        return solveAndValidatePlanner(world).testOnlyPlan();
    }

    /**
     * {@link #solveAndValidate}, returning the planner itself so a test can also pin its test-only counters.
     * Beyond the deterministic solve, every call clears the fuzz floor: {@link #MIN_FUZZ_RUNS} nearest-work-
     * randomized solves ({@link Planner#testOnlyFuzzedNearestWork}) that must each validate. No ordering is
     * asserted on the fuzzed runs here - that is the coarse and strict tiers' job
     * ({@link #fuzzedSolveAndValidateCoarse}, {@link #fuzzedSolveAndValidate}) - so every world in the suite
     * proves the rules hold under EVERY menu tie-break, and pins its order only as tightly as its tier claims.
     */
    private static Planner solveAndValidatePlanner(AsciiWorld world) {
        Planner planner = deterministicSolveAndValidatePlanner(world);
        for (long seed = 0; seed < MIN_FUZZ_RUNS; seed++) {
            fuzzedSolveOnce(world, seed);
        }
        return planner;
    }

    /**
     * The deterministic solve, its replay validation, and the black-box strategy audit - no fuzz floor. The
     * fuzz tiers build on this directly so their seeded runs are not duplicated.
     */
    private static Planner deterministicSolveAndValidatePlanner(AsciiWorld world) {
        Planner planner = new Planner(world.buildNavmesh(), world.schematic, world.start);
        List<Planner.PlanStep> plan = planner.solve();
        PlanValidator.validate(world, plan);
        for (long seed = 0; seed < 3; seed++) {
            List<Planner.PlanStep> arbitrary = Planner.testOnlyBlackBoxStrategy(
                    world.buildNavmesh(), world.schematic, world.start, seed).solve();
            PlanValidator.validateWithoutTrace(world, arbitrary);
        }
        return planner;
    }

    /**
     * One nearest-work-randomized solve, replay-validated (and dumped to the conformance corpus like any other
     * validated plan - fuzzed schedules are menu-following, so the frozen checker owns them too).
     */
    private static List<Planner.PlanStep> fuzzedSolveOnce(AsciiWorld world, long seed) {
        List<Planner.PlanStep> plan = Planner.testOnlyFuzzedNearestWork(
                world.buildNavmesh(), world.schematic, world.start, seed).solve();
        PlanValidator.validate(world, plan);
        return plan;
    }

    /**
     * The whole schedule as a string: the drawn letters of the schematic blocks in the order placed, with a '.' for
     * each scaffold placement and a '-' for each return maneuver - one string pins the letters, the scaffolds, and
     * every abandonment, exactly where they happen. Blocks whose relative order is a don't-care share a letter - all
     * prong bottoms 'A', symmetric prongs lettered identically - so every acceptable schedule collapses to ONE exact
     * string. If a world admits two spellings, the letters are wrong, not the assertion: encode the symmetry in the
     * letter choice.
     */
    private static void assertPlacementOrder(AsciiWorld world, List<Planner.PlanStep> plan, String expected) {
        assertEquals(expected, orderStringOf(world, plan));
    }

    private static String orderStringOf(AsciiWorld world, List<Planner.PlanStep> plan) {
        StringBuilder order = new StringBuilder();
        for (Planner.PlanStep step : plan) {
            if (step.type == Planner.PlanStep.Type.PLACE_AT) {
                order.append(world.letterAt(step.pos));
            }
            if (step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT) {
                order.append(".");
            }
            if (step.type == Planner.PlanStep.Type.RETURN_MANEUVER_TO) {
                order.append("-");
            }
        }
        return order.toString();
    }

    private static final int MIN_FUZZ_RUNS = 10;
    private static final int MAX_FUZZ_RUNS = 100;

    /**
     * {@link #solveAndValidate} with the nearest-work tie-break fuzzed away: the deterministic solve, then seeded
     * solves where every menu selection picks a uniformly random work satisfying the production predicate
     * ({@link Planner#testOnlyFuzzedNearestWork}) - no rule is relaxed, only the distance tie-break, so every run
     * must validate AND spell the same order string. The observed runs are simultaneously audited for hidden order
     * ({@link #hiddenOrderComplaint}), adaptively: after {@link #MIN_FUZZ_RUNS} seeds the harness stops as soon as
     * the runs have witnessed every claimed freedom, and only a drawing still unwitnessed after
     * {@link #MAX_FUZZ_RUNS} agreeing seeds is refused as too lax. A fuzzed test therefore passes only when the
     * letters claim exactly the freedom the planner exercises - no more, no less.
     */
    private static List<Planner.PlanStep> fuzzedSolveAndValidate(AsciiWorld world, String expected) {
        List<List<BetterBlockPos>> runs = new ArrayList<>();
        List<Planner.PlanStep> deterministic = deterministicSolveAndValidatePlanner(world).testOnlyPlan();
        assertPlacementOrder(world, deterministic, expected);
        runs.add(placementsOf(deterministic));
        String complaint = null;
        for (long seed = 0; seed < MAX_FUZZ_RUNS; seed++) {
            List<Planner.PlanStep> plan = fuzzedSolveOnce(world, seed);
            assertPlacementOrder(world, plan, expected);
            runs.add(placementsOf(plan));
            if (seed < MIN_FUZZ_RUNS - 1) {
                continue;
            }
            complaint = hiddenOrderComplaint(runs, expected);
            if (complaint == null) {
                return deterministic; // every claimed freedom witnessed: the labeling is exact
            }
        }
        fail("the drawing claims more freedom than the planner has - " + MAX_FUZZ_RUNS
                + " fuzzed runs and the deterministic one all agree on a stricter order:\n" + complaint);
        throw new AssertionError("unreachable");
    }

    /**
     * The middle fuzz tier: every nearest-work tie-break must validate AND spell {@code expected} - but the
     * letters may be coarser than the planner's true freedom (no hidden-order audit). Prefer the strict
     * {@link #fuzzedSolveAndValidate} where the letters are meant to be exact; fall back to a plain
     * deterministic {@link #assertPlacementOrder} only where the string itself pins the nearest-first
     * tie-break (the tridents, the comb, manyGaps, the smoke test, horriblePeelAscendCounterexample2's
     * wandering scaffolds, the flat leap's seam schedule).
     */
    private static List<Planner.PlanStep> fuzzedSolveAndValidateCoarse(AsciiWorld world, String expected) {
        List<Planner.PlanStep> deterministic = deterministicSolveAndValidatePlanner(world).testOnlyPlan();
        assertPlacementOrder(world, deterministic, expected);
        for (long seed = 0; seed < MIN_FUZZ_RUNS; seed++) {
            assertPlacementOrder(world, fuzzedSolveOnce(world, seed), expected);
        }
        return deterministic; // the deterministic plan, for follow-up asserts that inspect its steps
    }

    private static List<BetterBlockPos> placementsOf(List<Planner.PlanStep> plan) {
        List<BetterBlockPos> placements = new ArrayList<>();
        for (Planner.PlanStep step : plan) {
            if (step.type == Planner.PlanStep.Type.PLACE_AT) {
                placements.add(step.pos);
            }
        }
        return placements;
    }

    /**
     * The strictness audit of {@link #fuzzedSolveAndValidate}: sharing a letter claims those blocks may fill that
     * letter's slots in ANY order. Across the observed runs, connect each block to every slot (placement ordinal)
     * it was seen to fill; if a letter's occupancy graph falls into two or more connected components, some blocks
     * always keep some slots to themselves, so the letter hides an order the drawing should declare - complain,
     * naming the stricter string (null when every letter's graph is connected, i.e. all claimed freedom was
     * witnessed). Connectivity, not pairwise agreement, is the criterion on purpose: two wings growing inside-out
     * have forced pairs (each outer block always after its inner one) yet interleave freely, so no single string
     * is stricter - and exactly then the occupancy graph stays connected and the letter passes.
     */
    private static String hiddenOrderComplaint(List<List<BetterBlockPos>> runs, String expected) {
        StringBuilder letterOf = new StringBuilder(); // the k-th placement's letter
        List<Integer> expectedIndexOf = new ArrayList<>(); // ... and its index in the expected string
        for (int i = 0; i < expected.length(); i++) {
            if (Character.isLetter(expected.charAt(i))) {
                letterOf.append(expected.charAt(i));
                expectedIndexOf.add(i);
            }
        }
        Set<Character> usedLetters = new HashSet<>();
        for (char c : expected.toCharArray()) {
            usedLetters.add(c);
        }
        StringBuilder relabeled = new StringBuilder(expected);
        StringBuilder complaint = new StringBuilder();
        Set<Character> audited = new HashSet<>();
        for (int k = 0; k < letterOf.length(); k++) {
            char letter = letterOf.charAt(k);
            if (!audited.add(letter)) {
                continue;
            }
            List<Integer> slots = new ArrayList<>();
            for (int j = 0; j < letterOf.length(); j++) {
                if (letterOf.charAt(j) == letter) {
                    slots.add(j);
                }
            }
            if (slots.size() < 2) {
                continue;
            }
            // union-find over the letter's slots: a block bridges every slot it was ever observed to fill
            int[] parent = new int[slots.size()];
            for (int i = 0; i < parent.length; i++) {
                parent[i] = i;
            }
            Map<BetterBlockPos, Integer> anchorSlot = new HashMap<>();
            for (List<BetterBlockPos> run : runs) {
                for (int i = 0; i < slots.size(); i++) {
                    Integer anchor = anchorSlot.putIfAbsent(run.get(slots.get(i)), i);
                    if (anchor != null) {
                        union(parent, anchor, i);
                    }
                }
            }
            Map<Integer, List<Integer>> components = new LinkedHashMap<>(); // in slot order, so first-come keeps the letter
            for (int i = 0; i < slots.size(); i++) {
                components.computeIfAbsent(find(parent, i), r -> new ArrayList<>()).add(i);
            }
            if (components.size() == 1) {
                continue;
            }
            complaint.append("letter '").append(letter).append("' splits into ").append(components.size())
                    .append(" groups that never trade slots:\n");
            boolean keepsTheLetter = true;
            for (Map.Entry<Integer, List<Integer>> component : components.entrySet()) {
                char name = keepsTheLetter ? letter : freshLetter(usedLetters, letter);
                List<BetterBlockPos> members = new ArrayList<>();
                for (Map.Entry<BetterBlockPos, Integer> e : anchorSlot.entrySet()) {
                    if (find(parent, e.getValue()) == component.getKey()) {
                        members.add(e.getKey());
                    }
                }
                complaint.append("  '").append(name).append("' <- placements ");
                for (int i : component.getValue()) {
                    complaint.append(slots.get(i)).append(' ');
                    relabeled.setCharAt(expectedIndexOf.get(slots.get(i)), name);
                }
                complaint.append("filled only by ").append(members).append('\n');
                keepsTheLetter = false;
            }
        }
        if (complaint.length() == 0) {
            return null;
        }
        return complaint + "declare the stricter order: expected \"" + relabeled + "\"";
    }

    private static char freshLetter(Set<Character> usedLetters, char after) {
        for (int i = 1; i <= 26; i++) { // scan upward from the letter being split, so the relabeling reads forward
            char c = (char) ('A' + (after - 'A' + i) % 26);
            if (usedLetters.add(c)) {
                return c;
            }
        }
        throw new IllegalStateException("out of fresh letters for the stricter relabeling");
    }

    private static int find(int[] parent, int i) {
        while (parent[i] != i) {
            parent[i] = parent[parent[i]];
            i = parent[i];
        }
        return i;
    }

    private static void union(int[] parent, int a, int b) {
        parent[find(parent, a)] = find(parent, b);
    }

    @Test
    public void smoke() {
        // this test is for very simple 2d cases of just a few letters

        // convention: only assert order if it is actually guaranteed by the Planner
        // in this case, it is guaranteed due to the 1 dimensional nature of AsciiWorld
        // picking the nearest work is always the straightforward nearest, there is no other option
        // (we can't actually get tricked by arbitrary Euler tour order, like would happen in 2d)
        // hence:

        AsciiWorld world = AsciiWorld.parse(
                "..FED.",
                "@.ABC.");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "ABCDEF");

        // in fuzzed mode, we intentionally do not pick the nearest work, rather, we pick a random work
        // thus, the letter ordering reveals the actual enforced orders of the planner, and no accidents of proximity
        world = AsciiWorld.parse(
                "..BBB",
                "@.AAA");
        fuzzedSolveAndValidate(world, "AAABBB");

        world = AsciiWorld.parse(
                "..F..",
                "..E..",
                "..D..",
                "@.ABC");
        plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "ABCDEF");

        world = AsciiWorld.parse(
                "..D..",
                "..C..",
                "..B..",
                "@.AAA");
        fuzzedSolveAndValidate(world, "AAABCD");


        // with the overhang, there is only one possible order:
        world = AsciiWorld.parse(
                "..BCD",
                "@.A..");
        fuzzedSolveAndValidate(world, "ABCD");
        world = AsciiWorld.parse(
                "..CDE",
                "..B..",
                "@.A..");
        fuzzedSolveAndValidate(world, "ABCDE");


        // but once we allow it to grow the overhang left OR right, we lose the ordering!
        // "why can't we do DCBCD"? because with that label, we actually would sometimes produce ABCDCD or sometimes ABCCDD!
        world = AsciiWorld.parse(
                "CCBCC",
                "@.A..");
        fuzzedSolveAndValidate(world, "ABCCCC");
    }

    @Test
    public void fuzzedAutoLabeler() {
        AsciiWorld world = AsciiWorld.parse(
                "AAAAA",
                "@.A..");
        AssertionError refusal = null;
        try {
            fuzzedSolveAndValidate(world, "AAAAAA");
        } catch (AssertionError e) {
            refusal = e;
        }
        assertTrue(refusal.getMessage(), refusal.getMessage().contains("\"ABCCCC\""));
    }

    @Test
    public void trident() {

        // the trident is a very common test case
        // the idea here is that we are exercising the "avoid 3-splitters" rule
        // in short, if we place the center prong first, we have just made an error: the player, the left area, and the right area are all alive (still have work to do)
        // critical to understand: this is not a catastrophic error, the player would not be "stuck" even without this rule
        // (because we could always recover by spamming the return maneuver)
        // but we still avoid it nevertheless because it *massively* reduces the frequency of embarrassing pointless scaffolding

        // convention in the trident cases is to remain symmetric. even though we could technically reason through the exact placement order, and where the player is standing, and what is the closest work, it is not really the point and it would be brittle for no benefit.
        // meaning, the left prong and the right prong are both ABC. so, the test is agnostic to which one the planner decides to build first

        AsciiWorld world = AsciiWorld.parse(
                "C E C",
                "B D B",
                "A A A",
                "XXXXX@");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        // middle prong is always middle, left or right prong is always first and last:
        assertPlacementOrder(world, plan, "XXXXXAAABC-DE-BC");

        world = AsciiWorld.parse(
                "WYZYW",
                "C E C",
                "B D B",
                "A A A",
                "XXXXX@");
        plan = solveAndValidate(world);
        // the roof cannot begin until the last prong is done:
        assertPlacementOrder(world, plan, "XXXXXAAABC-DE-BCWYZYW");

        world = AsciiWorld.parse(
                " YZY ",
                "B C B",
                "A A A",
                "XXXXX@");
        plan = solveAndValidate(world);
        // diagonal still creates the same proximity dependency, roof *still* cannot begin until last prong is done
        assertPlacementOrder(world, plan, "XXXXXAAAB-C-B.YZY");

        world = AsciiWorld.parse(
                "WYZYW",
                "  D  ",
                "B C B",
                "A A A",
                "XXXXX@");
        plan = solveAndValidate(world);
        // even still, 1 gap vertical also creates proximity dependency:
        assertPlacementOrder(world, plan, "XXXXXAAAB-CD-B.WYZYW");

        world = AsciiWorld.parse(
                " YZY ",
                "  D  ",
                "B C B",
                "A A A",
                "XXXXX@");
        plan = solveAndValidate(world);
        // even still, 1 gap vertical AND diagonal STILL creates proximity dependency:
        assertPlacementOrder(world, plan, "XXXXXAAAB-CD-B..YZY");

        world = AsciiWorld.parse(
                "WYZYW",
                "  E  ",
                "  D  ",
                "B C B",
                "A A A",
                "XXXXX@");
        plan = solveAndValidate(world);
        // 2 block vertical gap changes the order, now we build the full central prong in between
        assertPlacementOrder(world, plan, "XXXXXAAAB-CDEZYWYW-B");
    }

    private static String letters(char c, int n) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < n; i++) {
            sb.append(c);
        }
        return sb.toString();
    }

    @Test
    public void courtyardThenFountainThenWall() {
        // test peel ordering
        // courtyard (X), then fountain (A), then wall (B and/or C)
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        ".......",
                        ".CCCCC.",
                        ".C...C.",
                        ".C...C.",
                        ".C...C.",
                        ".CCCCC.",
                        "......."},
                new String[]{
                        ".......",
                        ".BBBBB.",
                        ".B...B.",
                        ".B.A.B.",
                        ".B...B.",
                        ".BBBBB.",
                        "......."},
                new String[]{
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."});
        fuzzedSolveAndValidate(world, letters('X', 25) + "A" + letters('B', 16) + letters('C', 16));
        fuzzedSolveAndValidate(world.replace('B', '.'), letters('X', 25) + "A." + letters('C', 16));
        fuzzedSolveAndValidate(world.replace('C', '.'), letters('X', 25) + "A" + letters('B', 16));
    }

    @Test
    public void nestedOnion() {
        // peel order nested 4 deep
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "...............",
                        ".DDDDDDDDDDDDD.",
                        ".D...........D.",
                        ".D.CCCCCCCCC.D.",
                        ".D.C.......C.D.",
                        ".D.C.BBBBB.C.D.",
                        ".D.C.B...B.C.D.",
                        ".D.C.B.A.B.C.D.",
                        ".D.C.B...B.C.D.",
                        ".D.C.BBBBB.C.D.",
                        ".D.C.......C.D.",
                        ".D.CCCCCCCCC.D.",
                        ".D...........D.",
                        ".DDDDDDDDDDDDD.",
                        "..............."},
                new String[]{
                        "@..............",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        "..............."});
        fuzzedSolveAndValidate(world,
                letters('X', 169) + "A" + letters('B', 16) + letters('C', 32) + letters('D', 48));
    }

    @Test
    public void pillarArmWall() {
        // the PLAN §7.3.d figure
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        ".......",
                        ".GGGGG.",
                        ".G...G.",
                        ".G.F.G.",
                        ".G...G.",
                        ".GGGGG.",
                        "......."},
                new String[]{
                        ".......",
                        ".EEEEE.",
                        ".E...E.",
                        ".E.EEE.",
                        ".E...E.",
                        ".EEEEE.",
                        "......."},
                new String[]{
                        ".......",
                        ".DDDDD.",
                        ".D...D.",
                        ".D.B.D.",
                        ".D...D.",
                        ".DDDDD.",
                        "......."},
                new String[]{
                        ".......",
                        ".CCCCC.",
                        ".C...C.",
                        ".C.A.C.",
                        ".C...C.",
                        ".CCCCC.",
                        "......."},
                new String[]{
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."});
        fuzzedSolveAndValidate(world,
                letters('X', 25) + "AB-" + letters('C', 16) + letters('D', 16) + letters('E', 18) + "F" + letters('G', 16));
    }

    @Test
    public void fracturedCourtyardBuildsFragmentsThenFountainThenRing() {
        // the fractured courtyard, end to end: the pad's completion charges the deep fountain D, which is gated on
        // BOTH floor fragments (all drawn 'A': they unlock together, exempted from the peel hold because the charged
        // fountain rests on them, and their interleaving is a don't-care) - proximity beats peel, but only one
        // proximity-radius wide: the ring C stays held through the fragments AND the fountain, and releases only when
        // the drain truly finishes. without the charge-at-release fix the barrier would advance vacuously at the pad
        // and start the ring before the fountain - the snowglobe seed. D hovers over the seam (a fountain sitting ON
        // one fragment could never plus-gate on the disjoint sibling), so placing it takes a diagonal pillar: one
        // scaffold beside D, up from the fragment whose completion freed it.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        ".........",
                        ".CCCCCCC.",
                        ".C.....C.",
                        ".C.....C.",
                        ".C..D..C.",
                        ".C.....C.",
                        ".C.....C.",
                        ".CCCCCCC.",
                        "........."},
                new String[]{
                        ".........",
                        ".AAAA.AA.",
                        ".AAAA.AA.",
                        ".AAAA.AA.",
                        ".AAA.AAA.",
                        ".AAA.AAA.",
                        ".AAA.AAA.",
                        ".AAA.AAA.",
                        "........."},
                new String[]{
                        "@........",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        ".XXXXXXX.",
                        "........."});
        List<Planner.PlanStep> plan = fuzzedSolveAndValidate(world,
                letters('X', 49) + letters('A', 42) + ".D" + letters('C', 24));
    }

    @Test
    public void oneAirGapIsPillaredWithOneScaffold() {
        // the y-2 gate makes the floating block's ordering legal, and the gap shape is now resolved rather than
        // refused: one scaffold jump-placed into the gap (guaranteed air - it is inside A's open-sky box and below
        // B's), and B is jump-placed from atop it
        AsciiWorld world = AsciiWorld.parse(
                "B.",
                "..",
                "A@");
        List<Planner.PlanStep> plan = fuzzedSolveAndValidate(world, "A.B");
        assertEquals(world.pos('A').up(), scaffoldPositions(plan).get(0)); // in the gap, directly beneath B
    }

    @Test
    public void diagonalOneUpIsSneakPlacedFromAOneBlockPillar() {
        // C rests only diagonally on the wall top B: no face support anywhere, so one scaffold is pillared atop B
        // and C is sneak-placed from atop it - the same side stance the trident cap uses
        AsciiWorld world = AsciiWorld.parse(
                ".C",
                "B.",
                "A@");
        List<Planner.PlanStep> plan = fuzzedSolveAndValidate(world, "AB.C");
        assertEquals(world.pos('B').up(), scaffoldPositions(plan).get(0)); // atop the wall, beside C
    }

    @Test
    public void diagonalTwoUpIsSneakPlacedFromATwoBlockPillar() {
        // the far corner of the G-1 box: C is two up and one over from its only gate B, so the pillar is two
        // scaffolds tall - its top beside C - and C is sneak-placed from atop it
        AsciiWorld world = AsciiWorld.parse(
                ".C",
                "..",
                "B.",
                "A@");
        List<Planner.PlanStep> plan = fuzzedSolveAndValidate(world, "AB..C");
        assertEquals(world.pos('B').up(), scaffoldPositions(plan).get(0));
        assertEquals(world.pos('B').up().up(), scaffoldPositions(plan).get(1));
    }

    @Test
    public void fullyRingedCapRefusesTheEntombedGapAndSneakPlacesOffTheRing() {
        // the entombment geometry: the cap C's four side-down cells are its own gate ring, all schematic, so a gap
        // scaffold under C would come out of its burst with C on top, the seed A below, and the ring on all four
        // sides - zero exposed faces, unbreakable forever. gapEverBreakable refuses the shape up front and the cap
        // is sneak-placed off a ring top instead. The ring cells themselves rise off plain ground gaps whose sneak
        // window is open. The first ring commitment is serialized by the peel release (readyForPillarCommit), so
        // the first-released cell is its own letter and the other three interleave; which ring top hosts the cap's
        // pillar is likewise a fuzzed tie, so the pillar is asserted by shape, not position.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        ".....",
                        ".....",
                        "..C..",
                        ".....",
                        "....."},
                new String[]{
                        ".....",
                        "..B..",
                        ".D.D.",
                        "..D..",
                        "....."},
                new String[]{
                        "@....",
                        ".....",
                        "..A..",
                        ".....",
                        "....."});
        List<Planner.PlanStep> plan = fuzzedSolveAndValidate(world, "A.B.D.D.D.C");
        List<BetterBlockPos> scaffolds = scaffoldPositions(plan);
        BetterBlockPos pillar = scaffolds.get(scaffolds.size() - 1);
        assertNotEquals(world.pos('C').down(), pillar); // never the gap the ring would entomb
        assertEquals(world.pos('C').y, pillar.y);
        assertEquals(1, Math.abs(pillar.x - world.pos('C').x) + Math.abs(pillar.z - world.pos('C').z));
    }

    @Test
    public void courtyardWithADiagonalFountainPillarsUpAndRidesInAfterTheRing() {
        // the proximity/peel cycle end to end: fountain B rests only diagonally on ring A, which the peel holds. rather
        // than exempting the ring to build B mid-drain, we delete just the "B before A" peel edge - so the ring releases
        // on the normal peel advance and B, still gated on it, rides in after it. B has no support face, so its
        // connection is forced from the just-completed ring: one scaffold beside B atop a ring block, B side-placed
        // from atop it, the player never descending into the courtyard. The parapet C no longer waits on the fountain:
        // both rest on the ring and unlock together, so B and C interleave freely after the ring, with the scaffold '.'
        // landing wherever the Euler-tour nearest reaches B's pillar - an unpinnable point, so we assert validity and
        // the pillar shape, not a placement string.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        ".......",
                        "...CCC.",
                        "..B..C.",
                        ".C...C.",
                        ".C...C.",
                        ".CCCCC.",
                        "......."},
                new String[]{
                        ".......",
                        ".AAAAA.",
                        ".A...A.",
                        ".A...A.",
                        ".A...A.",
                        ".AAAAA.",
                        "......."},
                new String[]{
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        BetterBlockPos pillar = scaffoldPositions(plan).get(0);
        assertEquals(world.pos('B').y, pillar.y);
        assertEquals(1, Math.abs(pillar.x - world.pos('B').x) + Math.abs(pillar.z - world.pos('B').z));
        assertEquals('A', world.letterAt(pillar.down()));
    }

    @Test
    public void courtyardPyramid() {
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        ".......",
                        ".......",
                        ".......",
                        "...C...",
                        ".......",
                        ".......",
                        "......."},
                new String[]{
                        ".......",
                        ".......",
                        "..BBB..",
                        "..B.B..",
                        "..BBB..",
                        ".......",
                        "......."},
                new String[]{
                        ".......",
                        ".AAAAA.",
                        ".A...A.",
                        ".A...A.",
                        ".A...A.",
                        ".AAAAA.",
                        "......."},
                new String[]{
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."});
        // one scaffold reaches the middle ring B - WHICH ring cell it serves follows the forced pillar's contact,
        // itself a fuzzed tie, so the whole ring shares one letter - and one more scaffold reaches the cap C
        fuzzedSolveAndValidate(world, letters('X', 25) + letters('A', 16) + "." + letters('B', 8) + "." + letters('C', 1));
    }

    private static List<BetterBlockPos> scaffoldPositions(List<Planner.PlanStep> plan) {
        return plan.stream()
                .filter(step -> step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT)
                .map(step -> step.pos)
                .collect(Collectors.toList());
    }

    @Test
    public void nestedCourtyardsRechargeTheOuterBarrier() {
        // truly nested barriers: an outer courtyard (slab, one-high ring D) whose deep interior is a raised platform
        // A carrying its own courtyard (ring C, two-course tower B,E). the slab's barrier opens first and holds D; the
        // platform's completion opens a SECOND barrier inside it, holding C for the tower drain. the tower's upper
        // course unlocks above both bands and is charged to BOTH open barriers by inheritance - the re-charge that
        // keeps the outer ladder held until the inner one fully drains, advanced innermost-first when it tops out:
        // C and D come eligible in the same stroke, and the deep-before-shallow pick unlocks C first, whose
        // inheritance of the platform's charge re-holds D until the inner ring is complete. the plan carries exactly
        // two returns, both descents: the two-course tower strands the player, so the inner ring C arrives as a peel
        // unlock with a reunion promise; and leaving the finished inner courtyard for the slab is itself a return -
        // platform plus ring-top stand two above the slab, more than a walkable step. the one-high D never hinders
        // either return (it sits below both walk planes).
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....E.....",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{
                        "...........",
                        "...........",
                        "...........",
                        "...CCCCC...",
                        "...C...C...",
                        "...C.B.C...",
                        "...C...C...",
                        "...CCCCC...",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{
                        "...........",
                        ".DDDDDDDDD.",
                        ".D.......D.",
                        ".D.AAAAA.D.",
                        ".D.AAAAA.D.",
                        ".D.AAAAA.D.",
                        ".D.AAAAA.D.",
                        ".D.AAAAA.D.",
                        ".D.......D.",
                        ".DDDDDDDDD.",
                        "..........."},
                new String[]{
                        "@..........",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        "..........."});
        fuzzedSolveAndValidate(world,
                letters('X', 81) + letters('A', 25) + "BE-" + letters('C', 16) + "-" + letters('D', 32));
    }

    @Test
    public void cornerDiagonalIsOutOfProximityAndRejectedUpFront() {
        // a corner touch (offset in x AND z) is no interaction at all - movement, stances, and the flood are all
        // cardinal - so W and the pillar are just two disconnected components. the planner bridges floating pieces
        // only within immediate proximity (the gap and diagonal pillars), and the plus-shaped gate box is that
        // definition narrowed to exactly what it can service: W is out of proximity, needs bridging scaffold, and
        // fails the one-bottom check before planning starts.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "...",
                        ".W.",
                        "..."},
                new String[]{
                        "X..",
                        "...",
                        "..."},
                new String[]{
                        "X..",
                        "...",
                        "..@"});
        try {
            new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            fail("expected the multiple-bottoms reject");
        } catch (IllegalArgumentException e) {
            assertTrue(e.getMessage(), e.getMessage().contains("bottommost"));
        }
    }

    @Test
    public void tridentWithOverhang() {
        // this world exercises the suffocate-and-re-mint pair in the reunion repair (verified by tracing both mint
        // sites): the first side prong strands the player and mints its promise at the seed right beside the prong;
        // the overhang then grows over that very cell, and each overhang placement SUFFOCATES the promised cell and
        // the same placement's repair re-mints it at the surviving seed one column further out - the promise is
        // nudged along ahead of the build. it happens three times here: once under the first side prong's overhang,
        // twice under the middle head's overhangs on its still-live side. the middle's other overhangs, and the whole
        // last prong, grow over already-dead area - nothing there to nudge.
        AsciiWorld world = AsciiWorld.parse(
                "BC FEDEF CB",
                "A    A    A",
                "XXXXXXXXXXX@");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "XXXXXXXXXXXAAABC-DEFEF-BC");
    }

    @Test
    public void combManyProngs() {
        AsciiWorld world = AsciiWorld.parse(
                "B C D E F G H I J",
                "A A A A A A A A A",
                "XXXXXXXXXXXXXXXXX@");
        List<Planner.PlanStep> plan = solveAndValidate(world);
        // Distinct prong letters for the same reason as manyGaps: the start at x=17 breaks the mirror symmetry, so the
        // sweep has a direction and shared letters would hide it. The bases A are a genuine don't-care and stay shared.
        // Monotone east to west, with no leap - here the return schedule's largest-x tie-break happens to agree with
        // proximity, because the player starts at the east end. manyGaps is the same shape with the start on the far
        // side, and there the two disagree.
        assertPlacementOrder(world, plan, "XXXXXXXXXXXXXXXXXAAAAAAAAAJ-I-H-G-F-E-D-C-B");
    }


    @Test
    public void vCanyonKeepsTwoReunionsAliveAndReturnsHighestFirst() {
        // a V canyon whose arms each carry TWO tower prongs (C base, D tip). the chokepoint B is part of the y3
        // course itself, so the towers are gate-blocked on it - B is a structural prerequisite, not a scheduling
        // accident - and B is a 2-splitter (placing it severs the arm's surface from the valley), so the whole arm
        // dance starts only when the penalty tier opens. per arm: B severs the valley and mints its promise; the C's
        // go up; the first D tip strands the player and mints a SECOND promise for the arm surface still owing the
        // other tip - two reunions alive at once, and the return schedule services them strictly highest-first: back
        // onto the arm (y4) for the other D, only then down to the valley (y2) for the mirror arm. a min-Y-first
        // schedule would spell the tail BCCD..BCCDD..D instead; the exact string is what pins the queue discipline.
        AsciiWorld world = AsciiWorld.parse(
                "D D       D D",
                "C C       C C",
                "EEEEB   BEEEE",
                "EEEEE   EEEEE",
                "AAAAAAAAAAAAA@");
        fuzzedSolveAndValidate(world, letters('A', 13) + letters('E', 18) + "BCCD-D-BCCD-D");
    }

    @Test
    public void twoGaps() {
        // two blocks floating over gaps, each reachable only by a two-tall diagonal pillar. A pillar is one indivisible
        // act, so neither cell is ever weighed on its own: the two cells go down, the block they seat is placed, and both
        // cells vanish again - all inside one selection. So each pillar's dots sit against the B they serve, and the
        // player is left standing on that B with nothing under them: the second prong is reached by a return.
        AsciiWorld world = AsciiWorld.parse(
                "B   B ",
                "      ",
                " XXX @");
        fuzzedSolveAndValidate(world, "XXX..B-..B");
    }

    @Test
    public void manyGaps() {
        // the comb of gaps: every prong is a floating block over a gap, reached by a scaffold pillar rather than a
        // schematic bottom course. Each pillar is indivisible, so the schedule is one pillar-plus-tip burst after
        // another, a return between each, because every burst ends with the player on the tip it just seated and the
        // pillar under them gone. The outer prongs B and J overhang the slab entirely and need two pillar cells each
        // (nothing under them to jump from); the inner seven need one apiece.
        //
        // THE LEAP, and pinning it is the whole point of the letters. Every prong gets its own letter here rather than
        // the usual mirror-sharing, because the start at x=19 breaks this world's symmetry: the order is determined,
        // not a don't-care, and shared letters spell a sweep and a leap identically - which is exactly how this hid.
        // B is the west end and J the east end, so "..B-..J-.I-..." is one full-width traversal spent for nothing,
        // then a clean east-to-west sweep. The inner prongs really are 3-splits - each burst's net block cuts the
        // slab's walk surface at its own column - so they park under deadness marks exactly like schematic
        // 3-splitters, while the outer pair's long-scissor cuts (the ground's climb onto the slab edge) are 2-splits
        // that defer and open the forced tier. Each burst's placements then wake the parked field one prong at a
        // time, and the woken order still follows the return schedule's tie-break, which is
        // Navmesh.imprintedByHeight's largest-x tail - arbitrary, and here deciding everything. Proximity would spell
        // B C D E F G H I J; it is not a sort this can be fixed by, because the reunion descends to the LOWEST work
        // of the chosen target's component and different top-tier works sit in different components.
        AsciiWorld world = AsciiWorld.parse(
                "B  C D E F G H I  J",
                "                   ",
                " XXXXXXXXXXXXXXXXX @");
        Planner planner = solveAndValidatePlanner(world);
        List<Planner.PlanStep> plan = planner.testOnlyPlan();
        assertTrue("the inner gap bursts must park as 3-splitters", planner.testOnlyParkedCount() > 0);
        assertPlacementOrder(world, plan, letters('X', 17) + "..B-..J-.I-.H-.G-.F-.E-.D-.C");
    }

    @Test
    public void verticalGaps() {
        AsciiWorld world = AsciiWorld.parse(
                " C ",
                "B D",
                "   ",
                " X @");
        // C cannot come before B, because the jump place abandons the scaffolding, making B unreachable. C's own
        // connection is forced from the just-completed slice - one scaffold beside it - never scavenged from a pillar
        // left standing under C, so a '.' lands between D and C. B and D pillar off the SAME column and a burst
        // places one block, so the column is built twice, and the machinery serves the two in a fixed order: B first,
        // then D by a return - the player is left standing on B with nothing under them.
        fuzzedSolveAndValidate(world, "X..B-..D.C");

        world = AsciiWorld.parse(
                " C ",
                "   ",
                "B D",
                "   ",
                " X @");
        fuzzedSolveAndValidate(world, "X..B-..D..C"); // same here, and the same column rebuilt for D

        world = AsciiWorld.parse(
                "  D",
                "C  ",
                " B ",
                "@ X ");
        // D's column is committed while C is still pending in its upper cell's gate box, so it is STAGED: the base waits,
        // C is reached by its own one-cell column off the same base, and D's column is then rebuilt in full - two cells.
        fuzzedSolveAndValidate(world, "X.B.C..D");
    }

    @Test
    public void scaffoldSliceGatingReachesAHighDiagonalBlock() {
        // a rare fuzzer find (~1 in 100k). the lone top block is reachable only by a scaffold stacked directly above
        // the block one diagonal step below it; that scaffold cell lies in the lower block's open-sky gate box, so as
        // a slice it waits for that block rather than sealing its stance out. before scaffolds became gated slices
        // this deadlocked - a redundant lower pillar (kept as a slice) gated the very cell the top block needed, and
        // the greedy stranded it. we assert only that a valid, replayable plan exists: the order is not forced (the
        // nearest-work tie-break rides the Euler-tour forest), so a pinned placement string would be brittle.
        solveAndValidate(AsciiWorld.parse(
                "...X..",
                "X.X...",
                ".....X",
                ".XX...",
                "@XXXX."));
    }

    @Test
    public void scaffoldSliceGatingReachesATwoBlockRoof() {
        // a rare fuzzer find (~1 in 100k). the two-block roof at the top is reached by a scaffold pillar climbing a
        // diagonal staircase; each pillar cell is a slice gated by the schematic beneath it, so the climb never seals
        // a pending block's airspace, and the leftover arm is serviced by a return. the same class of bug as above,
        // and the same validity-only assertion, for the same reason.
        solveAndValidate(AsciiWorld.parse(
                ".XX..",
                "....X",
                "..X..",
                "X..X.",
                "..X.X",
                "XXXX@"));
    }

    @Test
    public void enclosedPillarThenRingThenTheStragglerRestingOnIt() {
        // suggestion.txt end to end - the proximity/peel cycle in its purest form, with a genuine drain to hold the
        // ring. A is fully enclosed by ring C, so the peel drains it first; B rests diagonally on A, so it pillars up
        // and rides the interior drain right after A - the pillar forced from the just-completed A, one scaffold atop
        // it, which caps the walk back down into the courtyard, so when the interior (A then B) is built and the ring
        // C releases, it is walked back down to - the pillar is broken as soon as B stands on it, so the cap over the
        // courtyard is gone and no return is needed. D rests diagonally on the ring: the peel would rank it deep
        // (it is interior, enclosed by C), which would demand "D before C" - but D is gated on C by proximity, so we
        // delete exactly that one peel edge. D is NOT ungated; it stays gated on C and rides in last, pillared off the
        // finished ring. Every other order holds: A before B before the ring before D, the ring never built early to
        // reach D.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        "........",
                        "........",
                        "........",
                        "...B.D..",
                        "........",
                        "........",
                        "........"},
                new String[]{
                        "........",
                        ".CCCCCC.",
                        ".C....C.",
                        ".C..A.C.",
                        ".C....C.",
                        ".CCCCCC.",
                        "........"},
                new String[]{
                        "@.......",
                        ".XXXXXX.",
                        ".XXXXXX.",
                        ".XXXXXX.",
                        ".XXXXXX.",
                        ".XXXXXX.",
                        "........"});
        fuzzedSolveAndValidate(world, letters('X', 30) + "A.B" + letters('C', 18) + ".D");
    }

    @Test
    public void singleBlockUnderARingIsHeldWithTheWall() {
        // the flood is inherently two levels deep (a standing player fills its feet and head), so y2 and y3 are judged
        // together: the lone B at y2 sits directly under the y3 ring's wall, and that column is part of the enclosing
        // boundary even though B alone encloses nothing - what matters is y2+y3 together, which does enclose. So B is
        // held with the wall, not built as interior: the centre A (the genuine interior) goes first, then B, then the
        // ring that rests on it - the cell C directly atop B first, the rest of the ring D freely after. ABCD.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=3  the enclosing ring, one course high
                        ".......",
                        ".DDCDD.",
                        ".D...D.",
                        ".D...D.",
                        ".D...D.",
                        ".DDDDD.",
                        "......."},
                new String[]{ // y=2  B under the ring's north wall, A at the centre
                        ".......",
                        "...B...",
                        ".......",
                        "...A...",
                        ".......",
                        ".......",
                        "......."},
                new String[]{ // y=1 floor
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."});
        fuzzedSolveAndValidate(world, letters('X', 25) + "ABC" + letters('D', 15));
    }

    /**
     * suggestion2.txt: two towers two apart (no proximity, related only by peel) that wrap each other across height.
     * At y2 the B ring encloses the west column - drawn A,D,E bottom-up, a column being totally ordered - which rises
     * and fans into a one-course ring at y6 that encloses the east column's tip: the enclosure inverts. The east
     * column climbs off its own ring B as F,G,H,I, another total order. The y5 west cell is drawn C: it sits under
     * the top ring's wall, and y5+y6 together enclose, so it is boundary, built with the ring - forced first of it,
     * then J (the ring cell resting on C), then the rest of the ring K freely. An outer ground ring Z wraps the whole
     * thing, an air gap keeping it a distinct peel. Fresh arrays each call, so {@link #suggestion2} may mutate them.
     */
    private static String[][] suggestion2Levels() {
        return new String[][]{
                new String[]{ // y=6  the west column fans into a one-course ring (J, then K) enclosing the east tip I
                        "...........",
                        "...........",
                        "...........",
                        ".....KKKKK.",
                        ".....K...K.",
                        ".....J.I.K.",
                        ".....K...K.",
                        ".....KKKKK.",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=5  the west column tops out into boundary (drawn C); the east column continues (H)
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....C.H...",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=4  the columns continue
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....E.G...",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=3  west column, east column - two apart, no proximity
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....D.F...",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=2  outer Z ring -- air gap -- B ring around the A column
                        "...........",
                        ".ZZZZZZZZZ.",
                        ".Z.......Z.",
                        ".Z.BBBBB.Z.",
                        ".Z.B...B.Z.",
                        ".Z.B.A.B.Z.",
                        ".Z.B...B.Z.",
                        ".Z.BBBBB.Z.",
                        ".Z.......Z.",
                        ".ZZZZZZZZZ.",
                        "..........."},
                new String[]{ // y=1 floor
                        "@..........",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        "..........."}};
    }

    /**
     * The suggestion2 world with the given cells cleared to air; each tuple is (y, x, z, ch).
     */
    private static AsciiWorld suggestion2(Object... clears) {
        String[][] levels = suggestion2Levels();
        for (int i = 0; i < clears.length; i += 4) {
            Integer y = (Integer) clears[i], x = (Integer) clears[i + 1], z = (Integer) clears[i + 2];
            int level = levels.length - y;
            char[] row = levels[level][z].toCharArray();
            row[x] = (Character) clears[i + 3];
            levels[level][z] = new String(row);
        }
        return AsciiWorld.parseLevels(levels);
    }

    @Test
    public void wrappingWallsBuildEachInteriorBeforeItsEnclosingWall() {
        // interior-to-exterior at BOTH inverted bands, though the enclosing ring and the tip it wraps share no gating
        // ancestor (disjoint chains): the west column A,D,E first (interior of the B ring at y2), then the whole east
        // tower B,F,G,H,I (interior of the top ring), then the top ring C,J,K, then the outer ground ring Z last. This
        // is the peel drain climbing only as far as it can build - it stops below the top ring, which is peel-locked
        // behind the unbuilt east tip - while each enclosing ring waits for the ENTIRE interior it wraps (charge
        // inherited up the whole tower), not merely the two levels its own band sees. The top ring and Z have no hard
        // order between them: both come free once the tower is built, and the highest-Y-first return schedule takes
        // the ring (y5) before Z (y2).
        AsciiWorld world = suggestion2();
        fuzzedSolveAndValidate(world,
                letters('X', 81) + "ADE-" + letters('B', 16) + "FGHI-CJ" + letters('K', 15) + "-" + letters('Z', 32));
    }

    @Test
    public void breakingOrLoweringTheTopEnclosureReordersTheTower() {
        // puncture the top ring (clear the K at y6,x7,z3): with nothing enclosed it is no longer peel-locked behind
        // the east tower, so the west column and its now-open ring build straight up as one interior, then the tower,
        // then Z - ACB.
        AsciiWorld world = suggestion2(6, 7, 3, '.');
        fuzzedSolveAndValidate(world,
                letters('X', 81) + "ADECJ" + letters('K', 14) + "-" + letters('B', 16) + "FGHI-" + letters('Z', 32));

        // ring intact but the east tip removed (clear the I at y6,x7,z5): the ring still encloses the east column's
        // remainder within its own two-level band (the y5 course), so the interior-first order holds - ABC, one
        // course shorter.
        world = suggestion2(6, 7, 5, '.');
        fuzzedSolveAndValidate(world,
                letters('X', 81) + "ADE-" + letters('B', 16) + "FGH-CJ" + letters('K', 15) + "-" + letters('Z', 32));

        // retract the east column one more course (clear y6 and y5): it now tops out at y4, below the ring's own band
        // - but a player who has just placed that tip stands atop it, body filling y5+y6, exactly the plane the ring
        // encloses. The tip is ranked in its own escape plane (the band of its own level), so the ring still waits
        // for it - still ABC.
        world = suggestion2(6, 7, 5, '.', 5, 7, 5, '.');
        fuzzedSolveAndValidate(world,
                letters('X', 81) + "ADE-" + letters('B', 16) + "FG-CJ" + letters('K', 15) + "-" + letters('Z', 32));

        // retract the east column down to y3 (clear y6/y5/y4): the ring now stands wholly clear - above even the head
        // of a player standing atop the tip F - so it encloses nothing left to build and reorders to ACB.
        world = suggestion2(6, 7, 5, '.', 5, 7, 5, '.', 4, 7, 5, '.');
        fuzzedSolveAndValidate(world,
                letters('X', 81) + "ADECJ" + letters('K', 15) + "-" + letters('B', 16) + "F" + letters('Z', 32));
    }


    @Test
    public void horriblePeelAscendCounterexample() {
        // Adding a "K" at x=4 y=6 z=5 produces the "horrible" counterexample.
        // The issue is that this causes the block at x=5 y=5 z=5 (drawn C) to now become interior to the top ring.
        // Specifically, this causes the peel number of (5,5,5) to increase from 0 to 1.
        // Without the last-gate reservation, that would make the block placeable *before* the east pillar - and
        // placing it makes it impossible to go from the pillar top to the top ring: when the pillar (B,F,G) finishes,
        // the player stands at y=5 (atop y=4), the top ring unlocks at y=6, and *nothing* remains at y=5 for a level
        // return maneuver - the freshly unlocked work is strictly too high, at eye level not foot level.

        // The reservation (SliceManager.reserveFrozen, the frozen suspension of lean/Strategy.lean) is exactly the
        // deferral: (5,5,5) is the critical last support of the dangerously held top ring - the pillar still owes a
        // leave across the ring's underside plane deeper than the ring's own rank there - so it stays locked until
        // the pillar completes, whose landing plane (y=5) covers its approach; the ring then unlocks by proximity
        // off it.
        AsciiWorld world = suggestion2(6, 4, 5, 'K', 6, 7, 5, '.', 5, 7, 5, '.');
        fuzzedSolveAndValidate(world,
                letters('X', 81) + "ADE-" + letters('B', 16) + "FG-CJ" + letters('K', 16) + "-" + letters('Z', 32));
    }

    @Test
    public void horriblePeelAscendCounterexample2() {
        // see previous test - the same counterexample with y=6 air at (5,6,5), so the deferred last support's own
        // service needs a scaffold jump: the interior west column, the whole east tower (the drain), then the thawed
        // support C and the ring it unlocks, then the ground ring Z.
        AsciiWorld world = suggestion2(6, 4, 5, 'K', 6, 7, 5, '.', 5, 7, 5, '.', 6, 5, 5, '.');
        assertPlacementOrder(world, solveAndValidate(world),
                letters('X', 81) + "ADE-" + letters('B', 16) + "FG-C." + letters('K', 15) + ".K-" + letters('Z', 32));
    }

    @Test
    public void multiProngHorribleCounterexample() {
        String[][] strWorld = new String[][]{
                new String[]{
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "....CCCCCCC",
                        "....CCCCCCC",
                        "....CC...CC",
                        "....CC...CC",
                        "....CC...CC",
                        "....CCCCCCC",
                        "....CCCCCCC",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....D.....",
                        "...........",
                        ".....D.....",
                        "...........",
                        ".....D.....",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....E.....",
                        "...........",
                        ".....E.G...",
                        "...........",
                        ".....E.....",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....A.....",
                        "...........",
                        ".....A.F...",
                        "...........",
                        ".....A.....",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{
                        "...........",
                        ".ZZZZZZZZZ.",
                        ".Z.......Z.",
                        ".Z.BBBBB.Z.",
                        ".Z.B...B.Z.",
                        ".Z.B.L.B.Z.",
                        ".Z.B...B.Z.",
                        ".Z.B.L.B.Z.",
                        ".Z.B...B.Z.",
                        ".Z.B.L.B.Z.",
                        ".Z.B...B.Z.",
                        ".Z.BBBBB.Z.",
                        ".Z.......Z.",
                        ".ZZZZZZZZZ.",
                        "..........."},
                new String[]{
                        "@..........",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        ".XXXXXXXXX.",
                        "..........."}};
        AsciiWorld world = AsciiWorld.parseLevels(strWorld);
        fuzzedSolveAndValidate(world,
                letters('X', 108) +
                        "LLL" + // begin with bottom block of the three pillars
                        "AED-AED-" + // the first two of the three pillars are allowed to build the "D"angerous block D
                        "AE-" + // but the third one cannot be permitted to place D, as that would fulfill the last direct support of C too early
                        letters('B', 24) + "FG-D" + // it can only be built now after the ring B and its tower F,G complete, allowing us to build C and therefore the last D before it
                        letters('C', 40) + "-" + letters('Z', 40)
        );

        // now let's connect the three pillars, right beneath D (D is at y=5, so connect at y=4): the E course widens
        // into a five-cell bar
        strWorld[strWorld.length - 4] = new String[]{
                "...........",
                "...........",
                "...........",
                "...........",
                "...........",
                ".....E.....",
                ".....E.....",
                ".....E.G...",
                ".....E.....",
                ".....E.....",
                "...........",
                "...........",
                "...........",
                "...........",
                "..........."};
        world = AsciiWorld.parseLevels(strWorld);
        fuzzedSolveAndValidate(world,
                letters('X', 108) +
                        "LLL" + // begin with bottom block of the three pillars
                        "A-A-A" + // because there is a roof here now, we only build the bottom two blocks of each (LA)
                        "EEEEE" + // the E bar can now be built in full
                        "DDD-" + // we built ALL THREE "D"angerous blocks D... naughty? it ends up OK on the next line, but was that guaranteed or just chance?
                        letters('B', 24) + "FG-." + // "." scaffold from the E bar up to the ring, whose entry cell follows it
                        letters('C', 40) + "-" + letters('Z', 40)
        );
    }

    @Test
    public void mutuallyDrainingReservesBuildEitherSeededRingFirst() {
        // fuzzBroaderBlobs seed 7943, minimized to 13 blocks: the mutual-tie cycle. B and C are each other's drains
        // in band 2 - B's leftover column is enclosed by D/E/G plus the column J covers, C's by D/E/F/H/K - and each
        // is also the LAST support of the other side's y4 rings (I and J gate only on B; H and K only on C). A hard
        // last-gate reservation would freeze both and deadlock. Both sides' rings are diag2-SEEDED - a free column
        // beside each ring block whose floor two below is schematic (I's pillar rises beside it off B, H's off C) -
        // so the reservation exempts them and either reserve may go first: build B, then C, then pillar up to each
        // ring from the supports they left (lean/Strategy.lean's GapSeeded exemption, "build either one").
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=4  the rings: I and J gate only on B, H and K only on C
                        "...............",
                        "...............",
                        "............H..",
                        ".......I.J.....",
                        "............K..",
                        "..............."},
                new String[]{ // y=3  the walls that enclose B's and C's leftover columns in band 2
                        "...............",
                        "...............",
                        "..........D....",
                        "...........E.F.",
                        "..........G....",
                        "..............."},
                new String[]{ // y=2  B and C: mutual drains, and each side's rings' last supports
                        "...............",
                        "...............",
                        "...............",
                        "........BBB.C..",
                        "...............",
                        "..............."},
                new String[]{ // y=1
                        "@..............",
                        "...............",
                        "...............",
                        "...........A...",
                        "...............",
                        "..............."});
        // No order pinned: what this world is for is that the mutual tie does not deadlock and every block lands. Which
        // reserve goes first is exactly the freedom the seed exemption grants, and the four rings' pillars can interleave
        // any number of ways.
        solveAndValidate(world);
    }

    @Test
    public void aSeededRingsLastSupportNeedsNoDeferralEvenWhenItArrivesLate() {
        // fuzzBroaderBlobs seed 16567, minimized to 17 blocks. B's escape across the D/E underside plane is free at
        // round zero: the band flood laps its fringe immediately, and the covers over it are B's own gated
        // dependents, which stand only after it. So B charges nothing, neither ring is ever dangerously held, and
        // no reservation or deferral fires: the rings order freely once their supports land, F's supports arriving
        // late (the second C unlocks well before the first). Guards the escape stamp's form: a per-column stamp
        // that skips covered columns reads a depth-1 charge out of the pocket between B's own dependents here and
        // defers E behind a drain that does not exist.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=4  E: the dangerously held ring over B's plane; F: a ring over a C
                        "..........",
                        "..........",
                        "..........",
                        "..........",
                        ".......E..",
                        "..........",
                        "....F.....",
                        "..........",
                        ".........."},
                new String[]{ // y=3  D: the cluster whose supports the C's carry
                        "..........",
                        "..........",
                        ".......D..",
                        "......D.D.",
                        "..........",
                        "..........",
                        "..........",
                        "..........",
                        ".........."},
                new String[]{ // y=2  B: the deep-leave drain; C: the two diagonal reserves
                        "..........",
                        "..........",
                        "..........",
                        "......BB..",
                        ".......B..",
                        "..........",
                        "...C......",
                        "....C.....",
                        ".........."},
                new String[]{ // y=1  the A staircase
                        "@.........",
                        "..........",
                        "..........",
                        ".......A..",
                        "......AA..",
                        ".....AA...",
                        "....AA....",
                        "..........",
                        ".........."});
        // No order pinned: what this world is for is that no reservation and no deferral fires at all, so the rings order
        // freely once their supports land. Pinning one spelling of "freely" would only pin the tie-breaks.
        solveAndValidate(world);
    }

    @Test
    public void mutualFortressSealsWaitForBothBuriedSnakes() {
        // The engineered mutual fortress (lean/fortress.py, machine-verified against the Lean's
        // invariants): two parallel rings Q and R at y4, each resting on a built-to-be seal shell S at y3 plus one
        // buried snake (M under Q, N under R) at y2 - each ring's LAST gate. Each snake's leave rank across the
        // rings' underside band is deepened to 1 by its C2 cover (C) with a leave window, so each ring is
        // dangerously held with the OTHER fortress's snake as its foreign drain, and the seal shells hide every
        // seed column of both rings from the head-band flood. Under the weak ledger (rank >= leave charge, ties
        // allowed) the seal shells are placeable while both snakes pend, and completing them freezes BOTH snakes -
        // each the other ring's drain - emptying the menu: a genuine deadlock two shell placements deep. The strict
        // reach-band leave floor makes every seal cell (rank-tied with the snakes' owed leaves in its own reach
        // band) wait for both snakes, and the fortress dissolves into a plain bottom-up build. P: sacrificial
        // canopies grading the flood ranks; A: their anchors; G: the shared ground slab (v0 wants one bottom slice).
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        ".....................",
                        "..PPPPPPPPP..........",
                        ".P.........P.........",
                        ".P.QQQQQQQ.P.........",
                        ".P.QQQQQQQ.PPPPPPPPP.",
                        ".P.QQQQQQQ.P..P....P.",
                        ".P.QQQ.QQQ.P..P....P.",
                        ".P.QQQQQQQ.P..P....P.",
                        ".P.QQQQQQQ.PPPPPPPPP.",
                        ".P.QQQQQQQ.P.........",
                        ".P...Q.Q...P.........",
                        "..PPP...PPP..........",
                        ".....................",
                        "..PPPPPPPPP..........",
                        ".P.........P.........",
                        ".P.RRRRRRR.P.........",
                        ".P.RRRRRRR.PPPPPPPPP.",
                        ".P.RRRRRRR.P..P....P.",
                        ".P.RRR.RRR.P..P....P.",
                        ".P.RRRRRRR.P..P....P.",
                        ".P.RRRRRRR.PPPPPPPPP.",
                        ".P.RRRRRRR.P.........",
                        ".P...R.R...P.........",
                        "..PPP...PPP..........",
                        "....................."},
                new String[]{
                        ".....................",
                        "..........A..........",
                        "...SSSSSSS...........",
                        "..SSSSSSSSS..........",
                        "..SSSSSSSSS..........",
                        "..SSSS.....CCC.CCCC..",
                        "..SSS......CCC.CCCC..",
                        "..SSSS.....CCC.CCCC..",
                        "..SSSSSSSSS..........",
                        "..SSSS.SSSS..........",
                        ".A.SS...SS...........",
                        "..A.......A..........",
                        ".....................",
                        "..........A..........",
                        "...SSSSSSS...........",
                        "..SSSSSSSSS..........",
                        "..SSSSSSSSS..........",
                        "..SSSS.....CCC.CCCC..",
                        "..SSS......CCC.CCCC..",
                        "..SSSS.....CCC.CCCC..",
                        "..SSSSSSSSS..........",
                        "..SSSS.SSSS..........",
                        ".A.SS...SS...........",
                        "..A.......A..........",
                        "....................."},
                new String[]{
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        "......MMMMMMMMMMMMM..",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        "......NNNNNNNNNNNNN..",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        ".....................",
                        "....................."},
                new String[]{
                        "@....................",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        ".GGGGGGGGGGGGGGGGGGG.",
                        "....................."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        int lastSnake = -1, firstSeal = Integer.MAX_VALUE;
        for (int i = 0; i < plan.size(); i++) {
            if (plan.get(i).type != Planner.PlanStep.Type.PLACE_AT) {
                continue;
            }
            char letter = world.letterAt(plan.get(i).pos);
            if (letter == 'M' || letter == 'N') {
                lastSnake = i;
            } else if (letter == 'S') {
                firstSeal = Math.min(firstSeal, i);
            }
        }
        assertTrue("every rank-tied seal cell must wait for both buried snakes", lastSnake < firstSeal);
    }

    @Test
    public void aHeadRowCanopyNeverHidesTheBuriedBlocksEscapeCharge() {
        // The covered-leave countermodel (lean/covered_leave.py, machine-verified against the Lean's menu): B is a
        // buried block on the slab, C a holed ring across its escape plane (its entry cell follows the re-entry
        // pillar's base, itself a fuzzed tie, so the whole ring shares one letter), D a canopy two above B, E a lip over
        // the ring's hole. B's escape rank across its leave band is 1 - the ring and the lip pin its first contact
        // past round zero - so the rank-0 ring waits for B, even with the start parked beside the ring. A stamp
        // that skips covered columns drops B's charge entirely (the canopy covers B's only column at the HEAD row
        // while charging nothing in the band), and the adversarial conforming order slab, ring, lip, B then
        // entombs the player atop B. The greedy dodges the trap on its own; parking the start by the ring makes
        // this pin the ledger's refusal, not the dodge.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=4  D: the canopy over B; E: the lip over the hole
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....D.E...",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=3  C: the ring, holed toward the start
                        "...........",
                        "...........",
                        "...........",
                        "...CCCCC...",
                        "...C...C...",
                        "...C.......",
                        "...C...C...",
                        "...CCCCC...",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=2  B: the buried block
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        ".....B.....",
                        "...........",
                        "...........",
                        "...........",
                        "...........",
                        "..........."},
                new String[]{ // y=1  the slab
                        "...........",
                        "...........",
                        "..AAAAAAA..",
                        "..AAAAAAA..",
                        "..AAAAAAA..",
                        "..AAAAAAA.@",
                        "..AAAAAAA..",
                        "..AAAAAAA..",
                        "..AAAAAAA..",
                        "...........",
                        "..........."});
        fuzzedSolveAndValidate(world,
                "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB.D-." + letters('C', 15) + ".E");
    }

    // ---- danglers: a block whose only solid neighbour is the block above it (air below, no same-level neighbour),
    // ---- reachable only by pillaring a scaffold beside/beneath it. Minimized from fuzz3DBlob's four fully-connected
    // ---- needs-scaffold survivors: the peel order can delay such a block's unlock past its gate's completion (its
    // ---- column reads enclosed in some band), so the unlock arrives as a peel advance - and a stanceless peel unlock
    // ---- must reach for the same scaffold search the proximity path has always had.

    @Test
    public void peelFreedDanglerIsScaffoldedFromTheGround() {
        // fuzz3DBlob seed 17791. The y3 cross D rests on three supports: B (its centre column), A (ground), and the
        // dangler C - a block with air below and no same-level neighbour, whose only contact is D above it. In band 2
        // (levels 2+3 seen together) the cross + B project to a mass whose centre column B is enclosed by C and the
        // cross arms, so B ranks deeper and C is held behind it: C's unlock waits past A (its actual gate) and arrives
        // only when B completes - as a peel advance, with the player stranded atop B. C has no stance at all, so it is
        // reached by scaffolding from afar: descend, pillar into the gap below it, jump-place it, then build the cross.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=3  the cross resting on B, A's column, and C
                        "......",
                        "..D...",
                        ".DDDD.",
                        "..D...",
                        "......"},
                new String[]{ // y=2  B the centre column, C the dangler (air below, nothing beside)
                        "......",
                        "......",
                        "..B.C.",
                        "......",
                        "......"},
                new String[]{ // y=1
                        "@.....",
                        "......",
                        "..AA..",
                        "......",
                        "......"});
        solveAndValidate(world);
    }

    @Test
    public void heldSkylightSlabIsSuspendedAboveItsInteriorChain() {
        // The Lean conforming-class probe ("config A", the held pin). R is a floating slab at y3 with a plus-shaped
        // skylight, gap-gated on its own y1 footprint X - nothing at y2 gates it, and the skylight keeps the interior
        // column (the post at the X-centre, V at y2) out of every slab gate box. In band 2 the slab still encloses V's
        // column, so V ranks deeper than the slab and the slab is peel-held by V from the moment its gates complete.
        // The question this world asks: is the held-but-unlocked slab treated as claiming altitude? Everything left
        // after the slab's gates finish sits BELOW its approach band, so a scheduler that pins on held work can never
        // descend to it and strands all twenty slab cells; a scheduler that suspends held work finishes the column,
        // and re-enters the slab at the drain's landing - which is exactly its own band. The assertion pins that
        // shape: every y1 cell before V, V before every slab cell, one scaffold for the slab's re-entry stance, all
        // twenty slab cells free among themselves (the re-entry corner follows the pillar base, itself a fuzzed
        // tie) - with no return maneuvers at all.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=3  the slab R with a plus skylight over the column
                        ".......",
                        ".RRRRR.",
                        ".RR.RR.",
                        ".R...R.",
                        ".RR.RR.",
                        ".RRRRR.",
                        "......."},
                new String[]{ // y=2  the interior column V - outside every slab gate box, deeper than the slab in band 2
                        ".......",
                        ".......",
                        ".......",
                        "...V...",
                        ".......",
                        ".......",
                        "......."},
                new String[]{ // y=1  the slab's gap-gate footprint X
                        "@......",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        ".XXXXX.",
                        "......."});
        fuzzedSolveAndValidate(world, letters('X', 25) + "V." + letters('R', 20));
    }

    @Test
    public void danglerUnderTheTopPlateIsSneakPlacedOffATwoTallPillar() {
        // fuzz3DBlob seed 22073. A ground column climbs A-B-C-D-E and fans into the y6 plate G; F dangles one level
        // under the plate with air below and only G above it. F's gate is C (two below its plus footprint), but its
        // column reads enclosed under the plate, so the peel holds it until the column completes - stanceless, it
        // pillars two scaffolds off C's western block and is sneak-placed from atop them before the plate closes over.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=6  the plate G
                        ".....",
                        "..G..",
                        ".GGG.",
                        ".GG..",
                        "....."},
                new String[]{ // y=5  E continues the column; F dangles under the plate's south-west corner
                        ".....",
                        ".....",
                        "..E..",
                        ".F...",
                        "....."},
                new String[]{ // y=4
                        ".....",
                        ".....",
                        "..D..",
                        ".....",
                        "....."},
                new String[]{ // y=3
                        ".....",
                        ".....",
                        ".CC..",
                        ".....",
                        "....."},
                new String[]{ // y=2
                        ".....",
                        ".....",
                        ".B...",
                        ".....",
                        "....."},
                new String[]{ // y=1
                        "@....",
                        ".....",
                        ".A...",
                        ".....",
                        "....."});
        solveAndValidate(world);
    }

    @Test
    public void danglerBesideTheColumnIsSneakPlacedOffAOneTallPillar() {
        // fuzz3DBlob seed 56889. The column A-B-C-D carries the y5 plate F; E dangles at y4, diagonal to D, with air
        // below and only the plate above it. Gated on C, held by the peel until the column completes, stanceless: one
        // scaffold placed on C's northern block gives the perch to sneak-place E before the plate seals its column.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=5  the plate F
                        ".....",
                        "..FF.",
                        ".FFF.",
                        "..F..",
                        "....."},
                new String[]{ // y=4  D continues the column; E dangles diagonal to it
                        ".....",
                        "...E.",
                        "..D..",
                        ".....",
                        "....."},
                new String[]{ // y=3
                        ".....",
                        "..C..",
                        "..C..",
                        ".....",
                        "....."},
                new String[]{ // y=2
                        ".....",
                        ".....",
                        "..B..",
                        ".....",
                        "....."},
                new String[]{ // y=1
                        "@....",
                        ".....",
                        "..A..",
                        ".....",
                        "....."});
        solveAndValidate(world);
    }

    @Test
    public void snakeWithTwoDanglersScaffoldsEachInTurn() {
        // fuzz3DBlob seed 14601, with THREE danglers. A column snakes up and over: ground A, cross D on it, tower
        // E-F-H up to the y7 roof J, whose far end is carried by the hanging column I-over-G. C is a dangler at y2
        // under the cross's north arm; G (gated on D, two below its plus footprint) and I (gated on G) each have air
        // below and nothing beside. Each is scaffolded when its turn comes: C jump-placed off a scaffold in the
        // terrain gap below it, G sneak-placed off a two-tall pillar on D's southern arm, I jump-placed atop G.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=7  the roof J
                        ".....",
                        ".....",
                        ".....",
                        ".JJJ.",
                        "....."},
                new String[]{ // y=6  H continues up; I dangles under the roof
                        ".....",
                        ".....",
                        ".....",
                        ".I.H.",
                        "....."},
                new String[]{ // y=5  F turns the corner; G dangles two levels under the roof's far end
                        ".....",
                        ".....",
                        "...F.",
                        ".G.F.",
                        "....."},
                new String[]{ // y=4
                        ".....",
                        ".....",
                        "...E.",
                        ".....",
                        "....."},
                new String[]{ // y=3  the cross D
                        ".....",
                        "..DD.",
                        ".DDD.",
                        "..D..",
                        "....."},
                new String[]{ // y=2  B under the cross's west arm, C dangling under its north arm
                        ".....",
                        "...C.",
                        "..B..",
                        ".....",
                        "....."},
                new String[]{ // y=1
                        "@....",
                        ".....",
                        "..AA.",
                        ".....",
                        "....."});
        solveAndValidate(world);
    }

    // ---- the last three fuzz failure varieties, minimized and all now FIXED (these are regression tests): the
    // ---- cross-band mutual hold (charge asymmetry), the scaffold-diverted charge carrier (selective shed), and the
    // ---- reunion seal-in (bottom-to-side re-imprint). All three minimize to worlds with floating blocks, but nothing
    // ---- confines these states to disconnected schematics: a slice with two dependencies (one touch, one diagonal)
    // ---- can see either dependency finish first, so a connected build can walk into the same intermediate states -
    // ---- the floating pieces just make them common enough for the fuzzer to catch.

    @Test
    public void plusTowerAndFloatingDiamondDoNotDeadlockAcrossBands() {
        // fuzz3DBlob seed 78345, the modal shape of all 21 cross-band deadlocks (now fixed). B sits on the plus A's
        // centre; the floater C hangs diagonally off the plus's south arm; the diamond ring D encircles the column
        // above C. This USED to deadlock: in band 0 (levels 1+2) the plus arms enclose B's column, so band 0's floor
        // held C until B completed; in band 1 (levels 2+3) the ring encircles C's column, so band 1's floor held B
        // until C completed - B and C holding each other, each through the other's band, neither a within-band cycle
        // the bypass could see. The charge asymmetry dissolves it: a slice charges a floor only in its reach and leave
        // bands, never the band one further down where it is merely the walls' upper half. Both holds were exactly
        // that vacuous depth (B in band 1 is C's wall-top, C in band 0 is B's), so with neither charging, A -> C ->
        // B -> ring just builds.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=3  the diamond ring D around the column above C
                        "......",
                        "......",
                        "..D...",
                        ".D.D..",
                        "..D...",
                        "......"},
                new String[]{ // y=2  B on the plus's centre, C floating diagonally off its south arm
                        "......",
                        "......",
                        "...B..",
                        "..C...",
                        "......",
                        "......"},
                new String[]{ // y=1  the plus A
                        "@.....",
                        "...A..",
                        "..AAA.",
                        "...A..",
                        "......",
                        "......"});
        solveAndValidate(world);
    }

    @Test
    public void scaffoldDivertedUnlockStillWakesItsDependentSlice() {
        // fuzz3DBlob seed 49408, the lone scaffold-diverted deadlock in 100k seeds (now fixed). A ground pair A
        // carries the cantilevered pair B one level up and one cell over; the y3 storey is an L (C) with two floaters
        // (D, E); three more floaters F hang diagonally over the L. The middle F is stanceless, so it detours: minted
        // a pillar and re-locked behind its top cell. This USED to deadlock because the detour shed ALL of F's
        // inherited charges, one of which held band 2's floor over D and E - and, masquerading as a direct rank in a
        // rank-only band, was wrongly kept, so D and E (and the rest of F) never released. The selective shed drops
        // exactly the charges holding the pillar's own transitive prerequisites and settles at the shed, so the floor
        // over D and E drops the moment F detours and the whole storey builds.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=4  three floaters F diagonally over the L
                        "......",
                        "...F..",
                        "..F...",
                        "...F..",
                        "......",
                        "......"},
                new String[]{ // y=3  the L-shaped slice C, floaters D and E
                        "......",
                        ".CC...",
                        ".C..E.",
                        ".C....",
                        "..D...",
                        "......"},
                new String[]{ // y=2  B cantilevers diagonally off A
                        "......",
                        "...B..",
                        "...B..",
                        "......",
                        "......",
                        "......"},
                new String[]{ // y=1  the ground pair A
                        "@.....",
                        "......",
                        "......",
                        "...A..",
                        "...A..",
                        "......"});
        Planner planner = solveAndValidatePlanner(world);
        assertTrue("the diverted-pillar world must exercise 3-split parking",
                planner.testOnlyParkedCount() > 0);
    }

    @Test
    public void reunionCellIsNotSealedInUnderTheHoledPlate() {
        // fuzz3DBlob seed 6559, smallest of the 5 validator seal-ins (now fixed). A floating strip B, a lone ground
        // block A off its end, and the dangler C carrying one corner of the y4 plate D, which has a one-cell hole.
        // This USED to seal in: the last plate cell peel-imprinted early on its jump-place (its own cell, on the
        // scaffold pillar), and the return schedule sent the player back there after the plate had closed around it -
        // boxed on every flat side. The bottom-to-side upgrade fixes it: the moment a plate neighbour is placed, that
        // cell's jump-place is re-imprinted to the neighbour's side-place, which stands atop a placed block and so is
        // always flat-open. The last cell is now side-placed from atop the roof with no return owed at all.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=4  the plate D with a one-cell hole
                        ".....",
                        "..D..",
                        ".D.D.",
                        ".DDD.",
                        ".DDD.",
                        "....."},
                new String[]{ // y=3  the dangler C, touching only the plate above
                        ".....",
                        ".....",
                        ".....",
                        ".C...",
                        ".....",
                        "....."},
                new String[]{ // y=2  the strip B, its south end diagonally over A
                        ".....",
                        "..B..",
                        "..B..",
                        "..B..",
                        ".....",
                        "....."},
                new String[]{ // y=1  the lone ground block A
                        "@....",
                        ".....",
                        ".....",
                        ".....",
                        "..A..",
                        "....."});
        solveAndValidate(world);
    }

    @Test
    public void independentPillarsDoNotGateEachOtherIntoAStrand() {
        // fuzz3DBlob seed 57845, minimized to 8 blocks. Blocks step up corner-to-corner - ground pair A, then B, C,
        // D - and D at y4 carries a floating fragment E, whose top cell (6,6,4) is reachable only by pillaring up off
        // D. Two independent pillars are needed: one off D up to E, and one up to C at (5,3,4). This USED to strand:
        // the pillar-to-E cell sat in the plus-box of the pillar-to-C cell, so the scaffold search gated one transient
        // column on the other; that forced C (and a descent to it) before the E pillar could go, and once the player
        // had dropped down, the E pillar at y5 was above the roof - unreachable, since returns only fall. The fix is
        // that a scaffold gates only on pending SCHEMATIC blocks (open-sky) and the scaffold directly beneath it, never
        // on a sibling pillar - so the E pillar goes while the player still stands on D, and the whole thing builds.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=6  floating fragment E, pillared up to off D
                        "........",
                        "........",
                        ".....E..",
                        ".....E..",
                        "......E.",
                        "........"},
                new String[]{ // y=5  (empty gap - the E pillar rises through here off D)
                        "........",
                        "........",
                        "........",
                        "........",
                        "........",
                        "........"},
                new String[]{ // y=4  D, carries the fragment above
                        "........",
                        "........",
                        "........",
                        "......D.",
                        "........",
                        "........"},
                new String[]{ // y=3  C, reached by its own pillar
                        "........",
                        "........",
                        "........",
                        "........",
                        ".....C..",
                        "........"},
                new String[]{ // y=2  B, corner-diagonal off A
                        "........",
                        "........",
                        "......B.",
                        "........",
                        "........",
                        "........"},
                new String[]{ // y=1  ground pair A
                        "@.......",
                        "........",
                        "........",
                        ".....AA.",
                        "........",
                        "........"});
        solveAndValidate(world);
    }

    @Test
    public void returnCellUnderNestedRoofStaysOpen() {
        // A broader-blob search found this case outside PlannerFuzzTest's generators: before return landings were
        // filtered for flat openness, the plan returned to the y6 cell at x3,z5 after later roof pieces had closed the
        // escape plane around that exact cell.
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{
                        ".........",
                        ".........",
                        ".........",
                        "....X....",
                        ".........",
                        ".X..X....",
                        ".........",
                        "........."},
                new String[]{
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        "..XX.....",
                        ".........",
                        "..XX.....",
                        "........."},
                new String[]{
                        ".........",
                        ".........",
                        ".........",
                        "...X...X.",
                        "....XX...",
                        "..XX.....",
                        ".........",
                        "........."},
                new String[]{
                        ".........",
                        "....XX...",
                        "..X......",
                        "..XXX....",
                        "..X......",
                        ".........",
                        ".........",
                        "........."},
                new String[]{
                        ".........",
                        "...X.....",
                        "...X.X...",
                        ".....X.X.",
                        ".........",
                        ".........",
                        ".........",
                        "........."},
                new String[]{
                        ".........",
                        ".........",
                        ".........",
                        ".....XX..",
                        ".........",
                        ".........",
                        ".........",
                        "........."},
                new String[]{
                        "@........",
                        ".........",
                        ".........",
                        "...XX....",
                        ".........",
                        ".........",
                        ".........",
                        "........."}));
    }

    @Test
    public void returnDescendsOntoAJumpPlaceWorkWhoseOwnPlaneIsSealed() {
        // PlannerFuzzTest2 broad blob seed 82881, minimized to 25 blocks. The last work to return to is a JUMP-place
        // dangler at (3,3,7): its own (y,y+1) stance plane is sealed by other slices' roofs, but the peel order keeps
        // its (y+1,y+2) plane open. The flat return would land at the sealed stance; instead the descend-onto return
        // travels the open (y+1,y+2) plane and drops its last block onto the work. Fixed - this is a regression test.
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{"........", "........", "........", "........", "........", "........", "........", "......X.", "........", "...X....", "........", "........"},
                new String[]{"........", "........", "........", "........", "........", "........", "........", "........", "........", "........", "........", "........"},
                new String[]{"........", "........", "........", "........", "........", "........", ".....X..", "...X..X.", "........", "...X....", "....X...", "........"},
                new String[]{"........", "........", "........", "........", "........", "........", "..XXX...", "..X.....", "...X.X..", ".....X..", "........", "........"},
                new String[]{"........", "........", "........", "........", "........", "........", "...X..X.", "...X....", "........", "...XX...", "........", "........"},
                new String[]{"@.......", "........", "........", "........", "........", "........", "....XX..", "....XX..", ".....X..", ".....X..", "........", "........"}));
    }

    @Test
    public void returnToAWorkAboveTheRoofDoesNotLandOnASealedTransitCell() {
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{".............", ".............", "...........X.", ".............", ".........X...", "..........X..", "..........X..", ".............", "............."},
                new String[]{".............", ".............", ".............", ".............", ".............", "........X.X..", ".........X...", "........X....", "............."},
                new String[]{".............", ".............", ".............", "...........X.", "...........X.", "........XX...", "........XX...", "..........X..", "............."},
                new String[]{".............", ".............", ".............", ".............", ".........XXX.", ".............", ".............", "........X....", "............."},
                new String[]{"@............", ".............", ".............", ".............", "...........X.", "...........X.", "..........XX.", ".........XX..", "............."}));
    }

    @Test
    public void danglerScaffoldBaseStrandedWhollyAboveTheRoof() {
        // PlannerFuzzTest broad blob seed 168146, minimized to 20 blocks (surfaces only around ~1M seeds). Regression:
        // SOLVES via the preventive maxY guard. Labels record the ORIGINAL pre-guard stall: A..S the 19 blocks placed
        // before it stalled; X the dangler at (6,6,7) it then could not reach; '.' scaffold at the stall instant; ' '
        // air. X is a DOUBLE-scaffold reach - a stance atop a scaffold at (6,6,8), which caps one at (6,5,8), rising off
        // the floating y=4 platform N/O/P. The old greedy descended to place the low block S=(4,3,3), dropping the
        // player to y=4 while X sat at y=6, and the top component was then wholly above the launch roof. The guard now
        // sees that placing S would drop the reachable maxY below X's approach and returns to X first, while still high
        // enough to descend onto it. (Its cousin danglerStrandedByDescentWithNoGroundConnectorToRecover proves recovery
        // could not have substituted for prevention.)
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{"          ", "          ", "          ", "          ", "          ", "          ", "     R    ", "     .X   ", "          ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "          ", "          ", "          ", "          ", "    Q.    ", "      .   ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "          ", "          ", "          ", "    M     ", "    .N    ", "     OP   ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "    S     ", "          ", "   L.JK   ", "          ", "    .     ", "          ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "    .     ", "      I   ", "    ..    ", "          ", "    H     ", "          ", "          ", "          ", "          "},
                new String[]{"@         ", "          ", "          ", "    F     ", "    GDE   ", "    BC    ", "    A     ", "    .     ", "          ", "          ", "          ", "          "}));
    }

    @Test
    public void danglerStrandedByDescentWithNoGroundConnectorToRecover() {
        // PlannerFuzzTest broad blob seed 285347, minimized to 15 blocks. Regression: SOLVES via the preventive maxY
        // guard, and it is the case that PROVES the guard (prevention) is the fix rather than any after-the-fall
        // recovery: this structure is reached entirely by pillars (jump-up, not walkable-down), so it is walk-isolated
        // from the ground (ground component maxY = 1) - there is nothing to re-climb, so a recovery maneuver could not
        // rescue it. Labels record the pre-guard stall. X at (8,7,6) is a dangler jump-placed off a scaffold at (8,6,6),
        // approach y=8. Placing block (7,7,7) severs X - but at that instant the player is at (7,8,7), reachMaxY=8, so X
        // (approach 8) is still returnable (8<=8). The old greedy then placed the LOW (6,4,4)/(6,4,3), dropping reachMaxY
        // to 5, and only then returned to X - too low. The guard returns to X at the severance, before the descent.
        // Legend: A..N placed in order, X the dangler, '.' scaffold at the stall instant, ' ' air.
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{"            ", "            ", "            ", "            ", "            ", "            ", "        X   ", "       M    ", "            ", "            ", "            "},
                new String[]{"            ", "            ", "            ", "            ", "            ", "            ", "        .   ", "      L.    ", "            ", "            ", "            "},
                new String[]{"            ", "            ", "            ", "            ", "            ", "            ", "       .J   ", "    I. K    ", "            ", "            ", "            "},
                new String[]{"            ", "            ", "            ", "      N     ", "      .     ", "            ", "    G. .    ", "     .      ", "            ", "            ", "            "},
                new String[]{"            ", "            ", "            ", "            ", "      .     ", "            ", "     E.H    ", "     F      ", "            ", "            ", "            "},
                new String[]{"            ", "            ", "            ", "            ", "      D     ", "      C     ", "      .     ", "            ", "            ", "            ", "            "},
                new String[]{"@           ", "            ", "            ", "            ", "            ", "      B     ", "      A     ", "            ", "            ", "            ", "            "}));
    }

    @Test
    public void peelReleasedDanglerScaffoldsAboveTheLaunchRoof() {
        // PlannerFuzzTest broad blob seed 854170, minimized to 18 blocks. Historically the dangler at (3,5,9)
        // peel-imprinted above the player's launch roof. The mint invariant now prevents that: the peel release first
        // chooses the score-0 two-cell pillar rooted at (3,3,7), and completing the intermediate (3,4,8) later releases
        // the dangler by proximity. This remains the focused regression for a disconnected peel pillar whose base is
        // force-imprinted and reached by the return schedule rather than from the player's current component.
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{"........", "........", "........", "........", "........", "...X....", ".....X..", "........", "..X.XX..", "...X....", "........"},
                new String[]{"........", "........", "........", "........", "........", "....X...", "..X.....", "..X...X.", "...X....", "........", "........"},
                new String[]{"........", "........", "........", "........", "........", "...X....", "........", ".....X..", "........", "........", "........"},
                new String[]{"........", "........", "........", "........", "........", "........", "...X....", "...X....", "........", "........", "........"},
                new String[]{"@.......", "........", "........", "........", "........", "........", "........", "...XXX..", "........", "........", "........"}));
    }

    @Test
    public void parkedHighThreeSplitterIsCommittedBeforeTheDescentThatWouldStrandIt() {
        // PlannerFuzzTest broad blob seed 227383, minimized to 23 blocks. The side-place at (9,6,7) is a 3-splitter, so
        // it parks (never committed immediately - only to keep the schedule from splitting into a mess of returns). But
        // it is the highest owed work and reachable RIGHT NOW from atop its pillar (approachY 7 = reachMaxY 7), while the
        // next work in line is a deferred 2-splitter down at y5 whose placement would drop reachMaxY to 6 and sever
        // (9,6,7) above the new roof. The preventive maxY guard fires on exactly that: an owed work reachable now that
        // this placement would descend PAST is committed first - the guard (rarely) overrides the 3-splitter park, which
        // is safe because a split never seals the player, only costs a few extra returns, and that beats stranding it.
        // Then the descent proceeds. Legend: letters are distinct schematic blocks, '.' a cell that becomes scaffolding,
        // ' ' air.
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{"               ", "               ", "               ", "               ", "               ", "               ", "               ", "         X     ", "         .     ", "               ", "               ", "               "},
                new String[]{"               ", "               ", "               ", "               ", "               ", "               ", "        S      ", "        .      ", "         R.    ", "               ", "               ", "               "},
                new String[]{"               ", "               ", "               ", "               ", "          X    ", "         XX    ", "               ", "        . Q    ", "          .    ", "               ", "               ", "               "},
                new String[]{"               ", "               ", "               ", "               ", "               ", "               ", "         O     ", "        PNL    ", "          M    ", "               ", "               ", "               "},
                new String[]{"               ", "               ", "               ", "               ", "          I    ", "               ", "        K      ", "          J    ", "               ", "               ", "               ", "               "},
                new String[]{"@              ", "               ", "               ", "               ", "        GFED   ", "        H  C   ", "        .  B   ", "          .A   ", "               ", "               ", "               ", "               "}));
    }

    @Test
    public void javaRetainedAltitudeActionIsInLeansTwoTierStrategyMenu() {
        // Minimized from broad-blob seed 9's production schedule. After C and A begin the y=6 slice, B is still
        // pending there. Java nevertheless reaches down and places I at y=4 before returning to finish B:
        //
        //     ... C A, (scaffold) I, B
        //
        // At I's opening instant the checker's braidOk predicate is false because the other begun pending slice has
        // lvl 6 > I.y 4. Thus I is RetainedBlockConforming, not BraidConforming. Lean's actual StrategyItem is
        // deliberately two-tiered: this is its retained arm, together with the same post-landing no-strand guard Java
        // checks. This fixture pins that retained choices remain inside the proved strategy rather than merely inside
        // a wider conformance-only predicate.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        "...A.....",
                        "..BC.....",
                        ".........",
                        ".........",
                        "........."},
                new String[]{
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        "....D....",
                        "...EFG...",
                        ".........",
                        ".........",
                        "........."},
                new String[]{
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".....H...",
                        ".......I.",
                        "........."},
                new String[]{
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        "......J..",
                        "......K..",
                        "........."},
                new String[]{
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".....L...",
                        "........."},
                new String[]{
                        "@........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".........",
                        ".....M...",
                        ".........",
                        "........."});
        List<Planner.PlanStep> plan = solveAndValidate(world);
        assertPlacementOrder(world, plan, "M.L.KJ.H.GFDECA.IB");
    }

    @Test
    public void javaBlackBoxRetainedReunionDoorIsAcceptedByLeanRendering() {
        // PlannerFuzzTest broad-blob seed 38988, minimized from 47 blocks. The seed selects only connected, imprinted
        // Work and still passes Planner's speculative imagineDescentThreat guard. Java solves and PlanValidator accepts
        // the result. At (4,4,7), Java preserves the higher target by descending to retained earlier-frontier work at
        // (3,5,4), then walking within the same component. Lean's AccessibleFrom already models that route. The old
        // checker rendering omitted this historical reunion door after the slice frontier advanced; guardOwedAll now
        // retains every unbuilt cell of every pending slice, while strandReasonAgainstCore still proves standability,
        // the exterior corridor, and both movement legs before admitting the door. The emitted black-box trace is a
        // conformance regression fixture as well as this pinned Java order.
        AsciiWorld world = fuzzWorld(
                new String[]{
                        ".......",
                        ".......",
                        ".......",
                        ".......",
                        ".......",
                        ".....XX"},
                new String[]{
                        ".......",
                        ".......",
                        ".......",
                        ".......",
                        "...X.XX",
                        "...X.X.",
                        "...X...",
                        "...XXX."},
                new String[]{
                        ".......",
                        ".......",
                        ".......",
                        ".......",
                        "...XX..",
                        "..X..X.",
                        ".......",
                        "....XX."},
                new String[]{
                        ".......",
                        ".......",
                        ".......",
                        ".......",
                        "....XX.",
                        "...XX..",
                        "...XX..",
                        ".X.XX..",
                        "..XX...",
                        "..X...."},
                new String[]{
                        ".......",
                        ".......",
                        ".......",
                        ".......",
                        ".......",
                        "...XX..",
                        "...X...",
                        "..XX...",
                        "...X..."},
                new String[]{
                        ".......",
                        ".......",
                        ".......",
                        ".......",
                        ".......",
                        "...X...",
                        "...X...",
                        "...X...",
                        "...X..."});
        List<Planner.PlanStep> plan = Planner.testOnlyBlackBoxStrategy(
                world.buildNavmesh(), world.schematic, world.start, -939518733L).solve();
        PlanValidator.validate(world, plan);
        List<BetterBlockPos> placements = placementsOf(plan);
        assertEquals(new BetterBlockPos(5, 4, 5), placements.get(23));
        assertEquals(new BetterBlockPos(4, 4, 7), placements.get(24));
        assertEquals(new BetterBlockPos(2, 4, 5), placements.get(25));
    }

    @Test
    public void aboveRoofSliceIsPillaredFromItsGateNotWeldedToASeveredComponent() {
        // PlannerFuzzTest broad blob seed 60669, minimized to 24 blocks. The top strip at (5,9,x) unlocks (its last gate
        // placed) while the player has already descended to reachMaxY 8, one below the strip. Its only pre-existing
        // stance sits atop a now-severed scaffold spiral that merely HOLDS other work (a parked scaffold), not the
        // player. hasReachableStance used to accept any work-bearing component (reach >= 1) and enliven the strip there -
        // a later placement then severed it, stranding it above the roof. It now demands the player's OWN component
        // (reach == 2), so the strip is instead pillared up locally from where the player stands (scaffoldOnto from the
        // last gate) rather than welded to the foreign spiral. Legend: letters are distinct schematic blocks, '.' a cell
        // that becomes scaffolding, ' ' air.
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{"          ", "          ", "          ", "          ", "     X    ", "     X    ", "     X    ", "          ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "          ", "     .R   ", "          ", "          ", "          ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "          ", "    .Q    ", "          ", "    S     ", "          ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "          ", "   OP     ", "          ", "    .     ", "   T.     ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "          ", "   .      ", "   M      ", "  X L     ", "    .     ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "   N      ", "   .      ", "   J.     ", "   K.     ", "  . I     ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "    C     ", "   .B     ", "    D     ", "    E     ", "  HGF     ", "          ", "          ", "          "},
                new String[]{"          ", "          ", "          ", "          ", "   .      ", "          ", "          ", "          ", "          ", "          ", "          "},
                new String[]{"@         ", "          ", "          ", "          ", "   A      ", "          ", "          ", "          ", "          ", "          ", "          "}));
    }

    @Test
    public void wavyTrident() {
        // the ground course X fills before any of the wavy terrain Y rises off it; the two prong tips are served in
        // a fixed order, the short prong A before the tall one C
        AsciiWorld world = AsciiWorld.parse(
                "     C     ",
                "     Y  A  ",
                " B  YYY Y  ",
                " Y YYYYYYY ",
                "XXXXXXXXXX@");
        fuzzedSolveAndValidate(world, letters('X', 10) + letters('Y', 13) + "A-C-B");
    }

    @Test
    public void severedEscapeGuaranteeRebasesToThePerch() {
        // PlannerFuzzTest broad blob seed 6641, minimized to 9 blocks by the rebase tripwire
        // (-Dbuilder.tripwire=rebase). The escape guarantee is not monotone within a residency: the player tops the
        // west branch (perch atop (3,5,4) - the guarantee), then works the east branch, where a scaffold placement
        // severs the walk link back to that perch. The guarantee must RE-BASE to the perch the player actually
        // stands on - the freshly verified plane - rather than keep naming the now-unreachable stance; without the
        // re-base, the next launch would walk toward a stance the player cannot reach (the launch asserts fail
        // loudly). This is the one way the escape level ever moves DOWN between returns, and the descent guard
        // imagines exactly this drop when judging each placement.
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{".....", ".....", ".....", ".....", "...X.", ".....", ".....", "...X.", "....."},
                new String[]{".....", ".....", ".....", ".....", ".X...", ".X...", ".....", ".....", "....."},
                new String[]{".....", ".....", ".....", ".....", "..X..", ".....", "...X.", ".....", "....."},
                new String[]{".....", ".....", ".....", ".....", ".....", "..X..", ".....", ".....", "....."},
                new String[]{"@....", ".....", ".....", ".....", ".....", "...X.", "...X.", ".....", "....."}));
    }

    @Test
    public void flatLeapLandsOnAJumpTipExactlyAtTheEscape() {
        // The descent invariant's exact-equality seam, exercised deliberately. Prong tops here go SHORTEST FIRST
        // (B3, M4, then climbing to S5) - "shortest last" is not a law; the law is that every return's landing
        // plane sits at or below the escape guarantee. M's pillar walls the 1D floor west|east, so its jump tip
        // parks as a genuine 3-splitter; the forced phase abandons B, whose completion drains M's east prong and
        // WAKES it; and the return then targets M, a jump-place tip whose block is EXACTLY at the escape (4): its
        // descend-onto approach (5) is one above, and the landing is the flat leap - flat onto M's own stance at
        // level 4, no altitude bump, the level leap from one pillar to the adjacent one. Navmesh.descentThreat
        // crosses the same seam when it judges this state at B's guard and at the loop top. The ORDER STRING CANNOT
        // PIN THE ARM, though: waking M costs a first drained prong, whose perch sets the escape at M's own level -
        // so at every such state the OTHER side's remaining low work (here the S prong's, approach 4 <= escape 4)
        // also satisfies the reunion arm, and the schedule survives the arm's deletion unchanged. That shadowing is
        // intrinsic to the park/wake choreography, not a flaw of this world. Hence the direct pin: descentThreat
        // evaluates the flat leap first (the two arms are both accepts, so their order is free), and the counter
        // must witness the seam state actually deciding. Deleting or breaking the arm zeroes the counter here even
        // though the spelling would not move.
        AsciiWorld world = AsciiWorld.parse(
                " S         ",
                " X   M     ",
                " X   X   B ",
                " X  XXX  X ",
                "XXXXXXXXXX@");
        Navmesh navmesh = world.buildNavmesh();
        Planner planner = new Planner(navmesh, world.schematic, world.start);
        List<Planner.PlanStep> plan = planner.solve();
        PlanValidator.validate(world, plan);
        assertPlacementOrder(world, plan, letters('X', 16) + "B-M-XXS");
        assertTrue("the exact-equality seam never decided a descent judgment",
                navmesh.testOnlyFlatLeapAccepts() > 0);
        for (long seed = 0; seed < MIN_FUZZ_RUNS; seed++) {
            fuzzedSolveOnce(world, seed); // the ORDER relies on nearest-first (fuzz spells S-M-B and friends); the rules do not
        }
    }

    @Test
    public void reunionLandsAtTheLowestWorkAndClimbsToTheBornAboveTarget() {
        // The reunion form of the descent invariant, end to end. B stands alone past a descend pad; a 1-per-column
        // staircase climbs from B's landing to the interior S, which parks as a 3-splitter (both blades alive); M
        // stands alone past a 2-drop on the right. The forced phase places M (the highest pen-1 splitter; S is
        // parked), perch 6. The return then targets S (approach 8, born above the escape) - illegal to land on
        // directly - so it reunites at the LOWEST work of S's component: B, whose corridor (4) the escape covers,
        // and the climb from B's landing to S's cap is ordinary walking, pure navmesh connectivity. This is why no
        // "build tallest first" rule is needed: doing M before S is safe exactly because S's component keeps a low
        // door open, which is what Planner's descent guard checks before every placement.
        AsciiWorld world = AsciiWorld.parse(
                "       S      ",
                "       Y      ",
                "      YYY  M  ",
                "     YYYYY Y  ",
                " B  YYYYYYYY  ",
                " Y YYYYYYYYY  ",
                "XXXXXXXXXXXXX@");
        fuzzedSolveAndValidate(world, letters('X', 13) + letters('Y', 28) + "M-S-B");
    }

    @Test
    public void bridgingSandwich() {
        // The plain reproducer of the same state-bound reservation as reserveEscapeCounterexample, on a compact
        // in-class world: superflat terrain, schematic entirely above it, fully gate-connected (the y6 slice carries
        // 8 gates). This is the served "sandwich" world minus one cell: (5,4,2), the mid-column support two below
        // the top slice's (5,6,2). Its deletion leaves the 9-cell y6 slice with no pillar of its own - no vertical
        // gap (nothing standable two below any cell) and no d1/d2 lateral (every candidate base is capped by the
        // towers above it) - so the slice can only be served by PROXIMITY off one of its own direct supports. Those
        // supports would otherwise all place early and let the slice come gates-complete above the player's feet
        // with nothing to serve it from; the reservation binds by state (SliceManager.reserveFrozen re-locked at the
        // unstartedDirectGates -> 1 transition - here the (4,5,2) support, re-locked as (5,5,1) starts), holds one
        // support as the proximity surface, and the slice rides in off it after the drain. Any schematic above level
        // superflat terrain solves and validates; this pins that guarantee for the sandwich.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y=6: the 9-cell top slice + ring + seal cell
                        ".....S.......",
                        "...SSSSS..S..",
                        "....SSS..S.S.",
                        "..........S..",
                        ".....S......."},
                new String[]{ // y=5: U-wall + lateral gates
                        ".............",
                        ".....S.......",
                        "..S.S.S.S....",
                        "..S..S..S....",
                        "..SSS.SSS...."},
                new String[]{ // y=4: tops - with (5,4,2) REMOVED (the sandwich's mid-column cell; present -> solves)
                        ".............",
                        ".....S.......",
                        "..S.S.S.S.S..",
                        "..S..S..S....",
                        "..SSSSSSS...."},
                new String[]{ // y=3
                        ".............",
                        ".....S.......",
                        "..S.SSS.S.S..",
                        "..S..S..S....",
                        "..SSSSSSS...."},
                new String[]{ // y=2: wall towers + gap towers + U tower + x5 z1/z3 towers
                        ".............",
                        ".....S.......",
                        "..S.SSS.S.S..",
                        "..S..S..S....",
                        "..SSSSSSS...."},
                new String[]{
                        ".SSSSSSSSSSS.",
                        ".SSSSSSSSSSS.",
                        "@SSSSSSSSSSS.",
                        ".SSSSSSSSSSS.",
                        ".SSSSSSSSSSS."});
        solveAndValidate(world);
    }

    @Test
    public void reserveEscapeCounterexample() {
        // The direct-support reservation binding by STATE, not by unlock timing (SliceManager.reserveFrozen, the
        // horriblePeelAscendCounterexample fix): reserveFrozen is asked only at UNLOCK time and never re-asked of an
        // already-unlocked candidate. So when EVERY direct support of a dangerously held, UNSEEDED ring comes free in
        // the SAME settle while two or more are still unstarted, the freeze precondition (unstartedDirectGates == 1)
        // is only reached with the last support already unlocked, beyond the unlock test's reach. blockPlaced closes
        // that gap: at the unstartedDirectGates -> 1 transition it re-locks the last still-unstarted direct gate,
        // binding the freeze exactly as if the gate had been tested here still locked, so the ring never comes
        // gates-complete while its drain pends. multiProngHorribleCounterexample's second world reaches the same
        // state but is SEEDED and re-enters on its own (its ".": the wake serve); this world is unseeded, so the
        // reserve is the only surface the ring can be served from.
        //
        // The world, phase by phase (implicit superflat terrain at y0, schematic y>=1, player @ on the floor):
        //  - X: the FLOOR slab at y1, the single bottommost slice; the player @ steps east onto it.
        //  - A/F: three pillars (prongs) at x=6, z=9/11/13 - bases A at y2, tips F at y3; a base always precedes
        //    its tip, so the two courses cannot share a letter - each carrying one cap.
        //  - E: the connector at y4 - a COMB. From each pillar-top (6,4,z) a tooth reaches east (7,4,z),(8,4,z) to a
        //    shared spine at x=8, z9..13. It is ONE slice, so its single completion is the LAST gate of all three
        //    caps at once. Crucially the teeth cross into the DEEP interior (x=8, two cells off the ring's inner
        //    wall at x=6), OUT of the ring's plus-dilated footprint - which is what keeps the ring UNSEEDED.
        //  - D: three caps at y5 on the pillar-tops (6,5,9/11/13) - the ring's three direct supports. They are two
        //    z apart, hence three SEPARATE slices, all gating on E.
        //  - D, again: the parapet at y5, one cell east of each cap (7,5,9/11/13), drawn with the caps' own letter
        //    (see the note at the assert). It caps the only E-teeth cells that DO
        //    lie under the ring's plus (the wall-adjacent x=7 column), erasing the last would-be seed columns. Each
        //    parapet cell is cardinally beside its cap, so it MERGES into that cap's slice - three caps still, never fewer.
        //    (Covering the seeds by MERGING all supports into one slice would make unstartedDirectGates==1 and the
        //    freeze would bind at that single gate's own unlock test. The comb + local parapet dodges that merge
        //    while still killing every seed, keeping three separate direct gates so the count runs down past the
        //    unlock tests - which is what makes the state binding, not the unlock binding, the thing under test.)
        //  - C: the ring at y6, whose north and south walls are TWO cells thick. The exposed outer course reads
        //    onion-peel 0; the caps, under the inner course, read peel 1 - one layer deeper than the ring wall.
        //    That gap is the trick: band 4's floor (held at peel 1 by the caps' reach + E's leave + B's leave) sits
        //    BELOW the caps but ABOVE the ring, so the caps are peel-eligible while the ring stays peel-locked.
        //  - B/H: the danger. A tower topping at y4 (10,4,11; base B, top H - the base always precedes it), deep in
        //    the interior, owing a leave across the ring's
        //    underside plane (y4) ranked deeper than the ring's own rank there - so dangerousBeyond(ring) holds and
        //    the ring must not come gates-complete while B pends. B rises from a box - the girdle G at y2 - that
        //    ENCLOSES the cap-pillars, so G is peel-locked behind them; the greedy builds the pillars and climbs UP
        //    through E to the caps first, descending to G -> B only afterwards. B is therefore the LAST band-4 drain.
        //
        // The binding: E completes and all three caps become gates-complete together, unlocking in ONE sweep with
        // the ring still at unstartedDirectGates == 3. Two caps place at foot level; as the second starts, the count
        // transitions 3 -> 2 -> 1 and blockPlaced re-locks the last still-unstarted cap (excluding the one starting
        // now, whose blocksRemaining has not yet decremented). The re-locked cap sheds what it inherited - a slice
        // frozen at unlock never inherits - so it holds only its own reach/leave charges and claims no altitude down
        // the pillar column beneath it: band 1 stays free for the girdle, so B can drain. The ring stays
        // peel-locked behind band 4's floor, which B alone now holds.
        //
        // Why the reserve is load-bearing: were the ring allowed gates-complete while B pends, placing B's top
        // (10,4,11) drops band 4's floor and the ring peel-releases at y6 with the player at feet y5, ABOVE it, where
        // every serve shape is dead, one clause each:
        //   - register: the freed slice's first block is at y6 > player feet y5 (the ring is above the feet).
        //   - seed:     the ring is unseeded - no plus-column is free at y5 over schematic at y4 walked early (the
        //               parapet caps the wall-adjacent E, the spine is out of the plus, the caps fill their own columns) -
        //               so the reservation is not waived by design and no gap base roots.
        //   - gap:      under every ring block the support two-straight-below is absent, or (over E, at x=6) the gap
        //               cell at y5 is a cap - a pillar never rises through schematic.
        //   - d1:       beside-at-ring-level is dead by the mint invariant gate beside.y <= player feet (y6 > y5).
        //   - d2:       for every ring block and cardinal beside, the y4 support is absent or the y5 mid is
        //               schematic (a cap or the parapet).
        // Holding the last cap frozen keeps it as the ring's proximity surface. When B drains, dangerousBeyond(ring)
        // goes false, the reserve thaws (a peel unlock, its gates long complete, registering at the drain's landing
        // plane - its own level - so y <= feet passes), and the ring unlocks by PROXIMITY off the frozen cap the
        // player stands on, served with zero new move shapes: two caps early, the reserve after the drain, ring last.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{ // y6  the ring C: 2-thick north/south walls sink the caps one onion-layer below the exposed wall
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        ".....CCCCCCCCC.",
                        ".....CCCCCCCCC.",
                        ".....CC.....CC.",
                        ".....CC.....CC.",
                        ".....CC.....CC.",
                        ".....CC.....CC.",
                        ".....CC.....CC.",
                        ".....CC.....CC.",
                        ".....CC.....CC.",
                        ".....CC.....CC.",
                        ".....CC.....CC.",
                        ".....CC.....CC.",
                        ".....CCCCCCCCC.",
                        ".....CCCCCCCCC.",
                        "..............."},
                new String[]{ // y5  the three caps D on the pillar-tops; the parapet (also D) fills the wall-adjacent gaps over E
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "......DD.......",
                        "...............",
                        "......DD.......",
                        "...............",
                        "......DD.......",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "..............."},
                new String[]{ // y4  E, the comb connector: teeth from each pillar-top out to a spine in the DEEP interior; B's top H
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "......EEE......",
                        "........E......",
                        "......EEE.H....",
                        "........E......",
                        "......EEE......",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "..............."},
                new String[]{ // y3  the pillar tips F; the danger tower B rises from the girdle's east wall
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "......F........",
                        "...............",
                        "......F...B....",
                        "...............",
                        "......F........",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "..............."},
                new String[]{ // y2  the three cap-pillars A, wrapped by the danger girdle G (encloses them -> peel-locked)
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "...............",
                        "....GGGGGGG....",
                        "....G.....G....",
                        "....G.A...G....",
                        "....G.....G....",
                        "....G.A...G....",
                        "....G.....G....",
                        "....G.A...G....",
                        "....G.....G....",
                        "....GGGGGGG....",
                        "...............",
                        "...............",
                        "..............."},
                new String[]{ // y1  the FLOOR slab X (one slice, the sole bottom); the player @ steps east onto it
                        "...............",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        "@XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXX.",
                        "..............."});
        // The RESERVE SPLIT, read straight off the order: the comb E unlocks all three caps, two build early at foot
        // level (DDDD), then the girdle G rises and the danger tower drains (BH); only then does the thawed reserve
        // cap (the DD after the return) ride in by proximity, and the ring C builds last. The '-' after DDDD and the
        // return in front of the final DD bracket the drain - the held cap is served AFTER the tower, which is the
        // whole point. (A cap and its abutting parapet share the letter D: the pair is one slice, and which of the
        // two builds first is only the nearest-work tie-break, not a rule - the fuzzed tie-break spells the pair
        // both ways - so what the string pins is the 4-then-2 reserve split, not the pair's interior order. The
        // fuzzed harness holds this string to be EXACT: every menu-conforming tie-break spells it, and the letters
        // grant no freedom the planner does not use.)
        fuzzedSolveAndValidate(world,
                letters('X', 221) + "AAAF-F-F" + letters('E', 11) + "DDDD-" + letters('G', 28)
                        + "BH-DD" + letters('C', 76));
    }

    @Test
    public void aTransientPillarCellIsRebuiltRatherThanReusedAsTheNextPillarsBase() {
        // PlannerFuzzTest broad blob seed 1426, minimized from 66 to 22 blocks. The one world here that pins the pillar
        // SEARCH's scaffold-blindness (Planner.solidWhenScaffoldFree): the column reaching (6,6,7) would root on
        // (7,5,7), a cell another pillar is standing on at that very instant, and because the search reads a standing
        // pillar cell as the air it is about to become, it declines to root there and builds that cell itself instead -
        // a two-cell column where a persistent pillar would have given a one-cell one. Nowhere else in the suite is the
        // support under a candidate base another live column's cell.
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{"............", "............", "............", "............", "............",
                        "............", "........X...", ".........X..", "............", "............"},
                new String[]{"............", "............", "............", "............", "............",
                        ".........X..", "..........X.", "......X.....", "............", "............"},
                new String[]{"............", "............", "............", "............", "............",
                        "............", ".......X.X..", "........X...", "............", "............"},
                new String[]{"............", "............", "............", "............", "............",
                        "............", "............", ".......X.X..", "............", "............"},
                new String[]{"............", "............", "............", "............", ".......X....",
                        "............", ".......X....", "............", ".........X..", "............"},
                new String[]{"............", "............", "............", "............", "......X.....",
                        "............", "..........X.", "............", "............", "............"},
                new String[]{"@...........", "............", "............", "............", "............",
                        "......X.....", "......XX.X..", ".......XXX..", "............", "............"});
        solveAndValidate(world);
        List<Planner.PlanStep> plan = Planner.testOnlyBlackBoxStrategy(
                world.buildNavmesh(), world.schematic, world.start, 1).solve();
        PlanValidator.validateWithoutTrace(world, plan);

        BetterBlockPos target = new BetterBlockPos(6, 6, 7);
        BetterBlockPos rebuilt = new BetterBlockPos(7, 5, 7);
        List<BetterBlockPos> twoCellChain = Arrays.asList(rebuilt, new BetterBlockPos(7, 6, 7));
        boolean chose = false;
        int rebuilds = 0;
        for (Planner.PlanStep step : plan) {
            for (Planner.PillarChoice choice : step.pillarChoicesAfter) {
                if (choice.target.equals(target)) {
                    assertEquals("the pillar to " + target + " must rebuild the cell it roots on",
                            twoCellChain, choice.cells);
                    chose = true;
                }
            }
            if (step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT && step.pos.equals(rebuilt)) {
                rebuilds++;
            }
        }
        assertTrue("the minimized world must still select the scored pillar to " + target, chose);
        // one pillaring, not two: the second block over this base gains a connected stance from the first serve's
        // landing, so its commitment is retired before birth (the stale-commitment scissor) and it is served
        // stance-wise - the rebuild property is pinned by the one burst that genuinely needs the column
        assertEquals("the column is pillared once; the second placement is served from its gained stance", 1, rebuilds);
    }

    /**
     * "Instant 8073628" — the standing counterexample to per-work descent coverage, enshrined standalone.
     * <p>
     * This world is broadblobs-173138 from {@link #aBurstsTransientDisconnectionDoesNotRatchetTheEscapeGuaranteeDown}'s
     * pinned list. Mid-solve (66 of 72 placed), at the loop top the probe campaign counted as instant 8,073,628 of
     * 8,110,440, the planner sits inside a maneuver->placement window (the descend-onto guarantee pair: stance
     * (10,5,7), escapeY 6 — the anticipatory plane one above the stance) and TWO non-highest works at y=6 — blocks
     * (8,6,8) and (9,6,7), sharing the stance (8,7,7) — hold NONE of {@link Navmesh#descentThreat}'s four arms: the
     * burst's transient disconnection severs their stance from the player (the parent test's own subject), their
     * approach (7) sits above the escape (6), neither is a flat leap (stance != block), and their component offers no
     * reunion landing at or below the escape. The plan is nonetheless sound, and {@code descentThreat} passes,
     * because the guard judges ONLY {@link Navmesh#highestImprintedWork} — here the y=8 work served through the
     * (5,8,6) pillar handle, walk-connected to the player — and the two y=6 works are re-covered inductively when
     * they become the highest. This instant appeared as baselineFails=2 in every probe summary and was the proof
     * campaign's standing STOP-trigger caution; it is the canonical witness that per-work ("for all works") descent
     * coverage is NOT an invariant of the planner's states — only highest-only coverage is. Enshrined as a regression
     * pin of current behavior: both strategy arms complete and validate on this world.
     * <p>
     * The fixture is the blob with its empty margin planes cut — every coordinate above translates by (-3, 0, -6):
     * the two stranded works land at (5,6,2) and (6,6,1) on stance (5,7,1), the guarantee pair at (7,5,1).
     */
    @Test
    public void twoNonHighestWorksLoseEveryDescentArmMidBurstAndOnlyTheHighestIsJudged() {
        assertBothArmsComplete(fuzzWorld(
                new String[]{"........", "..X.....", "........", "........", "........"},
                new String[]{"..XX....", "....XX..", "........", "........", ".X......"},
                new String[]{"........", "...X.XX.", "X....X..", "........", "........"},
                new String[]{"........", ".....X..", "..XXX..X", ".X..X...", "........"},
                new String[]{"....XX..", "...XXX.X", ".X.XXX..", "XXXXXX..", "..X....."},
                new String[]{"...X.X..", "..XXXXXX", ".XXXXXX.", ".XX.....", "........"},
                new String[]{".....X..", "....X.X.", "..X.XXX.", "..X.XX..", "..X....."},
                new String[]{"........", "..XXXXX.", "..XXXXX.", "........", "........"}));
    }

    @Test
    public void aBurstsTransientDisconnectionDoesNotRatchetTheEscapeGuaranteeDown() {
        // The six black-box descent-invariant fuzz failures, minimized: blobs seeds 44723 / 107994 / 241574 and
        // broadblobs seeds 65750 / 173138 / 194984. All six share one mechanism: a pillar burst's FIRST scaffold cell
        // stands the player on a mid-act island transiently disconnected from the escape stance, the severance
        // re-base fired there and ratcheted escapeY down (e.g. 7 -> 5), the vanishing reconnected the stance but the
        // ratchet held, and the loop-top descent check then threw for a highest owed work whose landing the
        // PRE-burst guarantee covered fine. The re-base now defers across the burst to its closing scaffold-free
        // state (the world the imagined threading judges), where all six worlds are clean. Every fatal choice was ON
        // the proven menu - the Lean conformance checker accepts the failing prefixes step for step - so these pin
        // the assert machinery, not the schedule. Each world runs both arms; the black-box seed is the schematic's
        // own hashCode, exactly PlannerFuzzTest's derivation, so the historical failing choice sequence replays.

        // blobs-44723
        assertBothArmsComplete(fuzzWorld(
                new String[]{".........", ".........", ".........", "...XX....", ".........", "........."},
                new String[]{".........", ".........", "....XX...", "...X.....", "......X..", "........."},
                new String[]{".........", "....X..X.", "...XX..X.", "...XXX...", "......XX.", "........."},
                new String[]{".........", ".........", "......X..", ".......X.", ".....X...", "........."},
                new String[]{".........", ".....X...", "...XXX.X.", "....X....", ".....XX..", "........."},
                new String[]{".........", ".........", "......X..", "......X..", ".........", "........."},
                new String[]{".........", ".........", "....XXX..", "....XXX..", ".........", "........."}));

        // blobs-107994
        assertBothArmsComplete(fuzzWorld(
                new String[]{"......", "......", "......", "......", "..XXX.", "......", "......"},
                new String[]{"......", "......", "......", ".X....", "....X.", "....X.", "......"},
                new String[]{"......", "......", "......", ".XX...", "...X..", "......", "......"},
                new String[]{"......", "....X.", "...X..", "..X...", "......", "..X...", "......"},
                new String[]{"......", ".XX...", "....X.", ".XX...", "..X...", "...X..", "......"},
                new String[]{"......", "......", ".XXXX.", "..XXX.", ".XX...", "....X.", "......"},
                new String[]{"......", "......", "..XXX.", "..XXX.", "..XXX.", "......", "......"}));

        // blobs-241574
        assertBothArmsComplete(fuzzWorld(
                new String[]{"..........", "..........", "..........", "....X.....", ".....X..X.", "..........", "..........", "..........", ".........."},
                new String[]{"..........", "..........", "......X...", "..........", "...XX..X..", ".......X..", "...XX..X..", "..X.......", ".........."},
                new String[]{"..........", "......X...", "..........", "...XXX.X..", "...XX.....", ".......X..", "...X.X....", "...X......", ".........."},
                new String[]{"..........", ".....X....", ".......X..", "...XX..XX.", "....X.X...", "...XX..X..", "....X.....", "..........", ".........."},
                new String[]{"..........", "..........", "...XXXX...", "...XXXX...", "...XXXX...", "...XXXX...", "..........", "..........", ".........."}));

        // broadblobs-65750
        assertBothArmsComplete(fuzzWorld(
                new String[]{"..........", "..........", "..........", "..........", "..........", ".....XX...", ".......X..", "..........", "..........", "..........", "..........", "..........", ".........."},
                new String[]{"..........", "..........", "..........", "..........", "..........", "....X.....", ".....XX...", "..........", "..........", "..........", "..........", "..........", ".........."},
                new String[]{"..........", "..........", "..........", "..........", "..........", ".....XX...", ".....X.X..", "..........", "..........", "..........", "..........", "......X...", ".........."},
                new String[]{"..........", "..........", "..........", "..........", "..........", "..........", ".....XXX..", "..........", "..........", "..........", "..........", ".....X....", ".........."},
                new String[]{"..........", "..........", "..........", "..........", "....X.....", "..........", ".....XX...", "..........", "..........", "..........", "..........", "..........", ".........."},
                new String[]{"..........", "..........", "..........", "..........", "....XX....", ".....XX.X.", "......X...", "..........", "..........", ".....X....", ".....X....", "..........", ".........."},
                new String[]{"..........", "..........", "..........", "....X.X...", ".....XX...", "......XX..", ".......X..", "..........", "..........", "..........", "......X...", "..........", ".........."},
                new String[]{"..........", "..........", "..........", ".....X....", "....X.....", "......X...", "..........", "..........", "..........", ".....X....", ".....X....", "..........", ".........."},
                new String[]{"..........", "..........", "..........", "....X.....", ".....XXX..", "....X.X...", "..........", "...XX.....", "......X.X.", "..........", "..........", "..........", ".........."},
                new String[]{"..........", "..........", "..........", "..........", "..........", ".......X..", "......X.X.", "...X...X..", "...X.X....", "...XX.....", "..........", "..........", ".........."},
                new String[]{"..........", "..........", "..........", "..........", "....XXXXX.", "....XXX.X.", "....XXXX..", ".....XXXX.", "....XXXXX.", "..........", "..........", "..........", ".........."}));

        // broadblobs-173138
        assertBothArmsComplete(fuzzWorld(
                new String[]{"............", "............", "............", "............", "............", "............", "............", ".....X......", "............", "............", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", "............", ".....XX.....", ".......XX...", "............", "............", "....X.......", "............"},
                new String[]{"............", "............", "............", "............", "............", "............", "............", "......X.XX..", "...X....X...", "............", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", "............", "............", "........X...", ".....XXX..X.", "....X..X....", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", "............", ".......XX...", "......XXX.X.", "....X.XXX...", "...XXXXXX...", ".....X......", "............"},
                new String[]{"............", "............", "............", "............", "............", "............", "......X.X...", ".....XXXXXX.", "....XXXXXX..", "....XX......", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", "............", "........X...", ".......X.X..", ".....X.XXX..", ".....X.XX...", ".....X......", "............"},
                new String[]{"............", "............", "............", "............", "............", "............", "............", ".....XXXXX..", ".....XXXXX..", "............", "............", "............"}));

        // broadblobs-194984
        assertBothArmsComplete(fuzzWorld(
                new String[]{"............", "............", "............", "............", "............", "......X.....", "......X.....", ".......X....", "............", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", ".......X....", "........X...", ".......XX.X.", ".........X..", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", "......X.....", ".......X....", "..X....X....", ".......X....", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", ".......XX...", ".....XX.....", "...XXX.X.X..", "...X....XX..", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", ".....X......", "....XX..X...", "....X..X....", ".........X..", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", ".....XX.....", "....X...X...", "........X...", ".......X....", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", "......X.....", ".....XXXX...", ".......X....", ".......XX...", "............", "............"},
                new String[]{"............", "............", "............", "............", "......X.....", ".......XX...", "......XXX...", ".......XX...", "........X...", "............", "............"},
                new String[]{"............", "............", "............", "............", "............", "......X.....", ".....XX.....", "......XXX...", ".....XXXXX..", ".....X..X...", "............"},
                new String[]{"............", "............", "............", "............", "......X.....", "......XX....", ".......X....", ".....X.X....", ".....X.X....", ".......X....", "............"},
                new String[]{"............", "............", "............", "............", "............", "............", "............", "....XXXX....", "............", "............", "............"}));
    }

    @Test
    public void aPillarTargetsReserveFreezeMigratesMidDetourAndStagesTheBurst() {
        // The direct-support reservation binds by STATE, and unbuiltDirectGates is run-varying: a slice can be
        // pillared (pillarCommitted) while its ring still has two unstarted direct supports, and a mid-detour
        // placement of the OTHER support then drops the count to 1 with the danger still pending - the freeze
        // migrates onto the pillar-locked, wholly-unstarted target, and blockPlaced's re-lock scan skips it (it is
        // not unlocked). Nothing between commitment and landing re-checked the freeze, so the burst could land with
        // the target unreleasable and trip placePillarBundle's release assert. The burst-run selection is now
        // freeze-aware (SliceManager.columnRunnable checks the owners re-locked behind the column's top), so such a
        // base is STAGED off the menu - chainFrozen, the same state-bound staging a schematic-gated column uses -
        // and returns at the drain's completion. These three worlds are the discovery witnesses; each once threw
        // "the scaffold re-lock did not release it onto the pillar we just built" and must now complete both arms.
        //
        // Production-deterministic witness. West: drain D=(3,3,3) floats over plate holes, so its own burst
        // 2-splits and DEFERS - deferral protects the drain (it cannot be serviced in the penalty-0 phase), keeping
        // the ring dangerous. East: ring R (y=5, boundary x11..16 z2..4) over direct supports T=(12,4,3) (the
        // pillar target, gated only on the y=2 slice whose (13,2,3) block doubles as the staircase cell) and the
        // G-slice {(14,4,3),(15,4,3)} (two columns, so its first block never 2-splits). The forced phase places
        // G first (highest block Y), migrating the freeze onto pillared T; the return then picks T's base (y=3,
        // above the drain's y=2 base) and the burst used to land exactly onto the frozen target.
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{
                        "..................",
                        "..................",
                        "...X.......XXXXXX.",
                        "..XXX......X....X.",
                        "...X.......XXXXXX.",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        "..................",
                        "..................",
                        "............X.XX..",
                        "..................",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        "..................",
                        "..................",
                        "...X..........XX..",
                        "..................",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        "..................",
                        "..................",
                        ".............XXX..",
                        "..................",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        ".XXXXXXXXXXXXXXXX.",
                        ".XX.XXXXXXXXXXXXX.",
                        "@XX..XXXXXXXXXXXX.",
                        ".XX.XXXXXXXXXXXXX.",
                        ".XXXXXXXXXXXXXXXX.",
                        ".................."}));

        // The minimized production witness (39 blocks, minimizer pinned to the exact release-assert message).
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{
                        "..................",
                        "..................",
                        "...X........XXXX..",
                        "..X.X......X....X.",
                        "...X.......XXXXXX.",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        "..................",
                        "..................",
                        "............X..X..",
                        "..................",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        "..................",
                        "..................",
                        "...X..............",
                        "..................",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        "..................",
                        "..................",
                        ".............X.X..",
                        "..................",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        "..................",
                        "..................",
                        "@.X...............",
                        "..X..........X.X..",
                        "..XXXXXXXXXXXXXX..",
                        ".................."}));

        // The checked-menu witness: production dodges this one (the drain D=(3,2,3) is live penalty-0 work and the
        // deferral order services it before any deferred burst), but the conforming menu admits schedules that land
        // the burst frozen - historically 22 of 300 black-box seeds threw, the first at seed 27. Sweep 0..59.
        AsciiWorld menuWitness = AsciiWorld.parseLevels(
                new String[]{
                        "..................",
                        "..................",
                        "...X.......XXXXX..",
                        "..XXX......X...X..",
                        "...X.......XXXXX..",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        "..................",
                        "..................",
                        "............X.X...",
                        "..................",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        "..................",
                        "..................",
                        "...X..........X...",
                        "..................",
                        "..................",
                        ".................."},
                new String[]{
                        "..................",
                        ".XXXXXXXXXXXXXXXX.",
                        ".XXXXXXXXXXX.XXXX.",
                        "@XXXXXXXXXX..XXXX.",
                        ".XXXXXXXXXXX.XXXX.",
                        ".XXXXXXXXXXXXXXXX.",
                        ".................."});
        solveAndValidate(menuWitness);
        for (long seed = 3; seed < 60; seed++) {
            List<Planner.PlanStep> arbitrary = Planner.testOnlyBlackBoxStrategy(
                    menuWitness.buildNavmesh(), menuWitness.schematic, menuWitness.start, seed).solve();
            PlanValidator.validateWithoutTrace(menuWitness, arbitrary);
        }
    }

    @Test
    public void theBurstsOwnServeCanFreezeTheSiblingItAbandons() {
        // TDD RED (2026-08-28 audit witness, minimized 394 -> 52 blocks, single- and pair-removal minimal). The
        // The former pillarAbandoned restore assumed "the only ledger motion in the window is that placement's" - but
        // that placement IS enough motion: two forced proximity pillars share one base under T1=(3,7,5) and T2=(5,7,5)
        // (holes kill the gap arm and every other diag2), the burst serves T1, and blockPlaced(T1) starts S1,
        // dropping ring R=(4,8,5)'s unstartedDirectGates 2 -> 1 with S2 the surviving wholly-unstarted direct
        // gate. R is unseeded and rank 0 while the perch-isolated cap (10,6,5) under its level-8 rim still owes a
        // rank-1 leave (the cap's serve 2-splits and defers behind the pen-0 handle, so it survives the nearest
        // race), so dangerousBeyond holds - and the sibling abandon of S2's column lands in reserveFrozen(S2):
        // "pillar commitment ... is abandoned into a direct-support reserve freeze it acquired while the
        // commitment stood". The world is benign: abandonment must leave S2 ledger-locked, the cap's drain then
        // thaws it through the ordinary settle, and only that re-emitted unlock may pillar it again. The resulting
        // 599-step plan validates clean on the unminimized parent - so the fix owes this world a completing solve,
        // not a sharper refusal or an immediate off-menu re-commit of the frozen target.
        solveAndValidate(AsciiWorld.parseLevels(
                new String[]{
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "...X.X....X...",
                        "..X.X.X..X.X..",
                        "...X.X....X...",
                        "..............",
                        "..............",
                        "..............",
                        ".............."},
                new String[]{
                        "..............",
                        "..............",
                        "..............",
                        "...X.X........",
                        "..............",
                        ".X.X.X.X......",
                        "..............",
                        "...X.X........",
                        "..............",
                        "..............",
                        ".............."},
                new String[]{
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "..........X...",
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        ".............."},
                new String[]{
                        "..............",
                        "..............",
                        "..............",
                        "..XX..X.......",
                        ".XX...........",
                        "....X...X.....",
                        "..............",
                        "....X.........",
                        "..............",
                        "..............",
                        ".............."},
                new String[]{
                        "..............",
                        "..............",
                        "..............",
                        "....XX........",
                        ".....XXX......",
                        "...........X..",
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        ".............."},
                new String[]{
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "........X.....",
                        "..........X...",
                        "....X.........",
                        "..............",
                        "..............",
                        "..............",
                        ".............."},
                new String[]{
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        "..............",
                        ".............."},
                new String[]{
                        "..............",
                        "..............",
                        "@.............",
                        "..............",
                        "..............",
                        "........XXXX..",
                        "...........X..",
                        "....X......X..",
                        "....XXXXXXXX..",
                        "..............",
                        ".............."}));
    }

    /**
     * Rebuild a minimized fuzz world exactly as {@link PlannerFuzzTest}'s {@code worldOf} does - full terrain floor,
     * the player at the (0,1,0) margin, the grid padded four past the blocks - so the block set, and with it the
     * hashCode the fuzzer seeds the black-box arm from, reproduces the original run. {@code levels} are the schematic
     * rows top-down with y = 1 last, 'X' a block, in the same order as the drawn worlds above (unpadded).
     */
    private static AsciiWorld fuzzWorld(String[]... levels) {
        int gw = 6, gd = 6;
        for (String[] level : levels) {
            for (int z = 0; z < level.length; z++) {
                for (int x = 0; x < level[z].length(); x++) {
                    if (level[z].charAt(x) == 'X') {
                        gw = Math.max(gw, x + 4);
                        gd = Math.max(gd, z + 4);
                    }
                }
            }
        }
        String[][] padded = new String[levels.length][];
        for (int y = 0; y < levels.length; y++) {
            String[] rows = new String[gd];
            for (int z = 0; z < gd; z++) {
                StringBuilder row = new StringBuilder();
                for (int x = 0; x < gw; x++) {
                    if (x == 0 && y == levels.length - 1 && z == 0) {
                        row.append('@');
                    } else {
                        String[] level = levels[y];
                        row.append(z < level.length && x < level[z].length() && level[z].charAt(x) == 'X' ? 'X' : '.');
                    }
                }
                rows[z] = row.toString();
            }
            padded[y] = rows;
        }
        return AsciiWorld.parseLevels(padded);
    }

    /**
     * Production arm (solve + validate), then the black-box arm seeded with the schematic's hashCode - the exact seed
     * {@link PlannerFuzzTest} derives, so a world that once failed under it replays its historical choice sequence.
     */
    private static void assertBothArmsComplete(AsciiWorld world) {
        List<Planner.PlanStep> plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
        PlanValidator.validate(world, plan);
        Set<Long> blocks = new HashSet<>();
        for (BetterBlockPos block : world.schematic) {
            blocks.add(block.toLong());
        }
        List<Planner.PlanStep> arbitrary = Planner.testOnlyBlackBoxStrategy(
                world.buildNavmesh(), world.schematic, world.start, blocks.hashCode()).solve();
        PlanValidator.validateWithoutTrace(world, arbitrary);
    }

}
