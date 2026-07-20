/*
 * SCRATCH EXPLORATION - not part of the suite. Prints the placement-order string for wavy-trident height/position
 * variants, to pin down what ordering the planner actually guarantees (shortest-last vs strictly descending).
 * Delete freely.
 */

package baritone.builder;

import org.junit.Test;

import java.util.List;

public class EscapeScratchTest {

    private static String orderOf(AsciiWorld world) {
        List<Planner.PlanStep> plan;
        try {
            plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
        } catch (RuntimeException e) {
            return "SOLVE FAILED: " + e.getMessage();
        }
        try {
            PlanValidator.validate(world, plan);
        } catch (Throwable t) {
            return "VALIDATE FAILED: " + t.getMessage();
        }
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

    private static void show(String name, String... rows) {
        System.err.println("VARIANT " + name + " => " + orderOf(AsciiWorld.parse(rows)));
    }

    @Test
    public void variants() {
        // sanity: the committed wavyTrident. tops: tall x5 y5 (S), mid x8 y4 (M), short x1 y3 (B)
        show("original(tall-interior; heights S5 M4 B3)",
                "     S     ",
                "     X  M  ",
                " B  XXX X  ",
                " X XXXXXXX ",
                "XXXXXXXXXX@",
                "###########");
        // tallest at the far END, mid interior, short near player: interior mid should park; first = taller end = S
        show("tall-end(heights S5 mid-M4-interior B3)",
                " S         ",
                " X   M     ",
                " X   X   B ",
                " X  XXX  X ",
                "XXXXXXXXXX@",
                "###########");
        // shortest interior: short parks; first = taller end
        show("short-interior(S5 end, B3 interior, M4 end)",
                " S         ",
                " X         ",
                " X   B   M ",
                " X   X   X ",
                "XXXXXXXXXX@",
                "###########");
        // height gaps of 2: S6 interior, M4 end, B2 end - does descending survive bigger deltas?
        show("gap2(tall-interior S6, M4 end-right, B2 end-left)",
                "     S     ",
                "     X     ",
                "     X  M  ",
                "     X  X  ",
                " B  XXX X  ",
                " X XXXXXXX ",
                "XXXXXXXXXX@",
                "###########");
        // two tallest both interior (4 prongs): both park; first = taller END; shortest end still last?
        show("four-prongs(ends B3,C4; interiors S6,T5)",
                "    S      ",
                "    X T    ",
                "    X X  C ",
                " B  X X  X ",
                " X XXXXX X ",
                "XXXXXXXXXX@",
                "###########");
        // equal-height ends, taller interior
        show("equal-ends(B3,B3 ends, S5 interior)",
                "     S     ",
                "     X     ",
                " B   X   B ",
                " X  XXX  X ",
                "XXXXXXXXXX@",
                "###########");
        // strictly ascending toward the player: no interior taller - is it just descending-by-return?
        show("staircase(B3 far, M4 mid, S5 near)",
                "         S ",
                "     M   X ",
                " B   X   X ",
                " X  XXX  X ",
                "XXXXXXXXXX@",
                "###########");
        // the committed wavyTrident mirrored left-right: does the M-first S-second B-last role assignment survive?
        show("mirrored-original(heights S5 M4 B3)",
                "     S     ",
                "  M  X     ",
                "  X XXX  B ",
                " XXXXXXX X ",
                "@XXXXXXXXXX",
                "###########");
        // the 30/50/40 question scaled to 3/7/5: gaps of 2 between prong tops, same wavy staircase profile
        show("biggap(B3, S7 interior, M5 end)",
                "     S     ",
                "     X     ",
                "     X  M  ",
                "     X  X  ",
                " B  XXX X  ",
                " X XXXXXXX ",
                "XXXXXXXXXX@",
                "###########");
        // the worked example: B stands alone (descend pad at x2, so its perch is a genuine 2-drop), then a 1-step
        // staircase climbs to S's cap; S is interior (wave crossable pre-cap, parks as a 3-splitter on placement);
        // M stands alone past a 2-drop on the right. Expected: M first (highest pen-1), then the return to S is
        // born-above and reunites at B (the lowest work of S's component), walks the staircase up, places S, then B.
        show("biggap-staircase(B3 pad, staircase to S7 interior, M5 end)",
                "       S      ",
                "       X      ",
                "      XXX  M  ",
                "     XXXXX X  ",
                " B  XXXXXXXX  ",
                " X XXXXXXXXX  ",
                "XXXXXXXXXXXXX@",
                "##############");
        // counterfactual: same world minus B (and its pad). S no longer parks (2-split, pen 1), so what
        // prevents the M-first stranding - the maxY guard, or the abandon-from-the-top forced phase?
        show("biggap-staircase-noB(staircase to S7, M5 end)",
                "       S      ",
                "       X      ",
                "      XXX  M  ",
                "     XXXXX X  ",
                "    XXXXXXXX  ",
                "   XXXXXXXXX  ",
                "XXXXXXXXXXXXX@",
                "##############");
    }

    /**
     * Candidate counterexample for the CURRENT code: a doorless 5-course courtyard wall with a single interior-face
     * dangler block on the top course. The dangler unlocks at (near) wall completion, in the sealed dead interior;
     * whatever services it (an interior scaffold pillar via a return, or an atop-wall stance) must land in a
     * flat-sealed corridor or above the reachable roof - expected: validator rejection (sealed reunion) or the
     * planner's "unverified transit cell" refusal.
     */
    @Test
    public void doorlessYardWithInteriorDangler() {
        String[] flat = {".......", ".XXXXX.", ".X...X.", ".X...X.", ".X...X.", ".XXXXX.", "......."};
        String[] withStart = {"@......", ".XXXXX.", ".X...X.", ".X...X.", ".X...X.", ".XXXXX.", "......."};
        String[] withDangler = {".......", ".XXXXX.", ".X...X.", ".XA..X.", ".X...X.", ".XXXXX.", "......."};
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{"#######", "#######", "#######", "#######", "#######", "#######", "#######"},
                withStart, flat, flat, flat, withDangler);
        System.err.println("DANGLER-YARD-TOP => " + orderOf(world));
        world = AsciiWorld.parseLevels(
                new String[]{"#######", "#######", "#######", "#######", "#######", "#######", "#######"},
                withStart, flat, withDangler, flat, flat);
        System.err.println("DANGLER-YARD-MID => " + orderOf(world));
        // and one where the interior-face block sits at y2, unlocking while the interior is only 1-course walled
        world = AsciiWorld.parseLevels(
                new String[]{"#######", "#######", "#######", "#######", "#######", "#######", "#######"},
                withStart, withDangler, flat, flat, flat);
        System.err.println("DANGLER-YARD-LOW => " + orderOf(world));
    }

    /**
     * The deferral-vs-seal race: a bare 2-tall interior pillar (top P = a 2-splitter, defers at pen 1) inside a
     * doorless 4-course wall. The last wall-y2 cell also defers (sealing the interior with work inside = a 2-split).
     * At the forced-splitter phase both are pen 1 at block y2 - the tie-break decides whether the pillar top is
     * placed before the wall seals (valid) or sealed in while owed (the return's reunion corridor is then flat-sealed
     * and the validator must reject). Also a variant with the pillar top one level higher to break the tie toward
     * the pillar, and one with a taller wall.
     */
    @Test
    public void interiorPillarSealRace() {
        String[] ring = {".......", ".XXXXX.", ".X...X.", ".X...X.", ".X...X.", ".XXXXX.", "......."};
        String[] ringStart = {"@......", ".XXXXX.", ".X...X.", ".X...X.", ".X...X.", ".XXXXX.", "......."};
        String[] ringPillar = {".......", ".XXXXX.", ".X...X.", ".X.P.X.", ".X...X.", ".XXXXX.", "......."};
        String[] pillarOnly = {".......", ".......", ".......", "...P...", ".......", ".......", "......."};
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{"#######", "#######", "#######", "#######", "#######", "#######", "#######"},
                ringStart, ringPillar, ring, ring);
        System.err.println("SEAL-RACE-4 => " + orderOf(world));
        world = AsciiWorld.parseLevels(
                new String[]{"#######", "#######", "#######", "#######", "#######", "#######", "#######"},
                ringStart, ringPillar, pillarOnly, ring, ring, ring);
        System.err.println("SEAL-RACE-TALLPILLAR => " + orderOf(world));
        world = AsciiWorld.parseLevels(
                new String[]{"#######", "#######", "#######", "#######", "#######", "#######", "#######"},
                ringStart, ringPillar, ring, ring, ring, ring);
        System.err.println("SEAL-RACE-5 => " + orderOf(world));
    }

    /**
     * Deterministic reproducers for the fuzz-captured P+2 unlock events (a peel release freeing a slice two levels
     * above the completing placement). Both freed slices have zero schematic support at their level-1 - the
     * gap/diagonal-pillar geometry, Lean's no-direct-support (GapSeeded) class. Run with -DplanTrace and
     * -Dbuilder.unlockAudit to see whether the release imprints eye-level work (EYEMINT) or re-locks behind a pillar.
     */
    @Test
    public void p2Reproducers() {
        // freed=(6,7,1) placed=(7,5,5), 37 blocks
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{"###########", "###########", "###########", "###########", "###########", "###########", "###########", "###########", "###########"},
                new String[]{"@..........", "...........", "...........", "...........", "...........", "......X....", "...........", "...........", "..........."},
                new String[]{"...........", "...........", "...........", "......X....", "......X....", ".....X.X...", "......X....", "...........", "..........."},
                new String[]{"...........", "...........", ".....XX....", "......X....", ".....XX....", "......X....", "...........", "...........", "..........."},
                new String[]{"...........", "...........", ".....X.....", "......X....", "......XX...", ".....XX....", "...........", "...........", "..........."},
                new String[]{"...........", "...........", "......X....", ".......X...", "......X....", ".....X.X...", "...........", "...........", "..........."},
                new String[]{"...........", "...........", "...........", "......X....", "......XX...", ".....XXX...", "...........", "...........", "..........."},
                new String[]{"...........", "......X....", "...........", "......XX...", "...........", "......XXX..", "......XX...", "...........", "..........."});
        System.err.println("P2-W2 => " + orderOf(world));
        // freed=(5,5,6) placed=(5,3,3), 33 blocks
        world = AsciiWorld.parseLevels(
                new String[]{"##########", "##########", "##########", "##########", "##########", "##########", "##########", "##########", "##########"},
                new String[]{"@.........", "..........", "..........", "..........", "....XXX...", "....XXX...", "..........", "..........", ".........."},
                new String[]{"..........", "..........", "..........", "..........", "...XXXXX..", "..........", "..........", "..........", ".........."},
                new String[]{"..........", "..........", "..........", ".....X....", ".....XX...", "..........", "....XX....", "..........", ".........."},
                new String[]{"..........", "..........", "..........", "....X.X...", "....X.X...", "....X.X...", "..........", "..........", ".........."},
                new String[]{"..........", "..........", ".....X....", "....XX....", "...X...X..", "..........", ".....X....", "..........", ".........."},
                new String[]{"..........", "..........", "..........", ".....X....", "....X.....", "..........", "....X.....", "..........", ".........."},
                new String[]{"..........", "..........", ".....X....", ".....X....", "..........", "..........", "..........", "..........", ".........."});
        System.err.println("P2-W11 => " + orderOf(world));
    }

    /**
     * A trident INSIDE a doorless yard: interior strip (schematic floor arms, single-bottom-compliant) carrying two
     * 2-tall end pillars and a 3-tall center pillar, wall ring 5 courses. The center mid is a 3-splitter (parks at
     * pen 2, skipped by the forced-splitter phase); the wall's last walk-severing cell defers at pen 1. If the seal
     * closes while the parked center (or a severed end top) is still owed inside, the return's reunion corridor is
     * flat-sealed - expected validator rejection, a line-627-style refusal, or an area-min-pen crash.
     */
    @Test
    public void tridentInAYard() {
        String[] ringRow = {".........", ".XXXXXXX.", ".X.....X.", ".X.....X.", ".X.....X.", ".XXXXXXX.", "........."};
        String[] y1 = {"@........", ".XXXXXXX.", ".X.....X.", ".XXXXXXX.", ".X.....X.", ".XXXXXXX.", "........."};
        String[] bases = {".........", ".XXXXXXX.", ".X.....X.", ".X.XXX.X.", ".X.....X.", ".XXXXXXX.", "........."};
        String[] tops = {".........", ".XXXXXXX.", ".X.....X.", ".X.ABA.X.", ".X.....X.", ".XXXXXXX.", "........."};
        String[] centerTop = {".........", ".XXXXXXX.", ".X.....X.", ".X..C..X.", ".X.....X.", ".XXXXXXX.", "........."};
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{"#########", "#########", "#########", "#########", "#########", "#########", "#########"},
                y1, bases, tops, centerTop, ringRow);
        System.err.println("TRIDENT-YARD => " + orderOf(world));
    }

    /**
     * Where does raw-maxY non-openness actually live? The courtyard: once the wall ring's top course closes, the
     * stance atop the interior fountain is flat-sealed - but its component is workless by then, so no launch ever
     * consults it. Replay the plan and report the step where the fountain-top corridor flips closed.
     */
    @Test
    public void courtyardInteriorRoofSeals() {
        AsciiWorld world = AsciiWorld.parseLevels(
                new String[]{"#######", "#######", "#######", "#######", "#######", "#######", "#######"},
                new String[]{"@......", ".XXXXX.", ".XXXXX.", ".XXXXX.", ".XXXXX.", ".XXXXX.", "......."},
                new String[]{".......", ".BBBBB.", ".B...B.", ".B.A.B.", ".B...B.", ".BBBBB.", "......."},
                new String[]{".......", ".BBBBB.", ".B...B.", ".B...B.", ".B...B.", ".BBBBB.", "......."});
        List<Planner.PlanStep> plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
        Navmesh replay = world.buildNavmesh();
        baritone.api.utils.BetterBlockPos fountainTop = world.pos('A').up();
        boolean wasOpen = true;
        int i = 0;
        for (Planner.PlanStep step : plan) {
            if (step.type == Planner.PlanStep.Type.PLACE_AT || step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT) {
                replay.testOnlyManualPlace(step.pos);
                i++;
                boolean open = flatOpen(replay, world, fountainTop);
                if (open != wasOpen) {
                    System.err.println("COURTYARD fountain-top " + fountainTop + " flipped to " + (open ? "OPEN" : "SEALED")
                            + " at placement " + i + " (" + world.letterAt(step.pos) + " " + step.pos + ")");
                    wasOpen = open;
                }
            }
        }
        System.err.println("COURTYARD final: fountain-top open=" + wasOpen + " of " + i + " placements");
    }

    /** Same flat two-row flood as PlanValidator.openToTheOutside, without the scaffold set (none in this world). */
    private static boolean flatOpen(Navmesh replay, AsciiWorld world, baritone.api.utils.BetterBlockPos feet) {
        java.util.ArrayDeque<baritone.api.utils.BetterBlockPos> frontier = new java.util.ArrayDeque<>();
        java.util.Set<Long> seen = new java.util.HashSet<>();
        frontier.push(feet);
        seen.add(feet.toLong());
        while (!frontier.isEmpty()) {
            baritone.api.utils.BetterBlockPos cell = frontier.pop();
            if (replay.hasBlock(cell) || replay.hasBlock(cell.up())) {
                continue;
            }
            if (cell.x < world.schematicMinX || cell.x > world.schematicMaxX || cell.z < world.schematicMinZ || cell.z > world.schematicMaxZ) {
                return true;
            }
            for (Face face : Face.HORIZONTALS) {
                baritone.api.utils.BetterBlockPos next = cell.offset(face.toMC());
                if (seen.add(next.toLong())) {
                    frontier.push(next);
                }
            }
        }
        return false;
    }
}
