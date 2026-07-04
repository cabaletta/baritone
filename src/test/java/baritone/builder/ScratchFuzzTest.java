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

import java.io.PrintStream;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Random;
import java.util.Set;
import java.util.TreeMap;

/**
 * THROWAWAY fuzzer: generate in-scope worlds (2D cross-sections and 3D courtyards), solve+replay, and surface only the
 * interesting failures - an illegal replay (soundness bug), a deadlock, or a guarantee-violation throw. Benign
 * out-of-scope refusals (needs-scaffold TODO) are counted, not printed.
 * <p>
 * Each seed is fully independent, so the drivers fan out over all cores with a parallel stream. JaCoCo is off by
 * default (opt-in via {@code -Pcoverage}, see build.gradle): its coverage probes are per-class arrays shared across
 * threads, and under this many cores the contention on them makes the parallel run several times SLOWER than
 * sequential - so do NOT pass {@code -Pcoverage} when running these.
 */
public class ScratchFuzzTest {

    private static final String DIR = "/tmp/claude-1000/-mnt-data-Dropbox-baritone-src-main-java-baritone-builder/0e429fe0-b4e5-40c3-a3b5-c8178bf2e06c/scratchpad/";

    // ---- validator replay, copied from PlannerTest ----

    private static void replay(AsciiWorld world, List<Planner.PlanStep> plan) {
        Navmesh replay = world.buildNavmesh();
        BetterBlockPos player = world.start;
        Set<BetterBlockPos> scaffolds = new HashSet<>();
        for (Planner.PlanStep step : plan) {
            switch (step.type) {
                case WALK_TO:
                    if (!replay.canStand(step.pos)) throw new AssertionError("walk target " + step.pos + " not standable");
                    if (!replay.connected(player, step.pos)) throw new AssertionError("walk target " + step.pos + " not reachable from " + player);
                    player = step.pos;
                    break;
                case PLACE_AT:
                    if (replay.hasBlock(step.pos)) throw new AssertionError("placing into solid " + step.pos);
                    if (!new Work(step.pos).potentialStances().contains(player)) throw new AssertionError("player at " + player + " is not a stance of " + step.pos);
                    if (!Planner.supportable(replay, step.pos)) throw new AssertionError("no support face at " + step.pos);
                    replay.testOnlyManualPlace(step.pos);
                    player = step.pos.up();
                    if (!replay.canStand(player)) throw new AssertionError("player stranded unstandable atop " + step.pos);
                    break;
                case PLACE_SCAFFOLD_AT:
                    if (replay.hasBlock(step.pos)) throw new AssertionError("scaffold into solid " + step.pos);
                    if (world.schematic.contains(step.pos)) throw new AssertionError("scaffold occupies a schematic cell " + step.pos);
                    if (!player.equals(step.pos)) throw new AssertionError("scaffold not at player feet: player " + player + " vs " + step.pos);
                    replay.testOnlyManualPlace(step.pos);
                    scaffolds.add(step.pos);
                    player = step.pos.up();
                    if (!replay.canStand(player)) throw new AssertionError("player stranded unstandable atop scaffold " + step.pos);
                    break;
                case RETURN_MANEUVER_TO:
                    if (!replay.canStand(step.pos)) throw new AssertionError("reunion cell " + step.pos + " not standable");
                    if (replay.connected(player, step.pos)) throw new AssertionError("return to " + step.pos + " is not a real return: still connected to " + player);
                    if (step.pos.y > player.y) throw new AssertionError("return to " + step.pos + " would be an ascent from " + player);
                    assertOpen(replay, world, scaffolds, "return launch", player);
                    assertOpen(replay, world, scaffolds, "reunion cell", step.pos);
                    player = step.pos;
                    break;
            }
        }
        for (BetterBlockPos block : world.schematic) {
            if (!replay.hasBlock(block)) throw new AssertionError("schematic block " + block + " never placed");
        }
    }

    /** Scaffold cells read as air: the maneuver phases through scaffolding, breaking it as it goes. */
    private static void assertOpen(Navmesh replay, AsciiWorld world, Set<BetterBlockPos> scaffolds, String role, BetterBlockPos feet) {
        int minX = Integer.MAX_VALUE, maxX = Integer.MIN_VALUE, minZ = Integer.MAX_VALUE, maxZ = Integer.MIN_VALUE;
        for (BetterBlockPos block : world.schematic) {
            minX = Math.min(minX, block.x);
            maxX = Math.max(maxX, block.x);
            minZ = Math.min(minZ, block.z);
            maxZ = Math.max(maxZ, block.z);
        }
        ArrayDeque<BetterBlockPos> frontier = new ArrayDeque<>();
        Set<Long> seen = new HashSet<>();
        frontier.push(feet);
        seen.add(feet.toLong());
        while (!frontier.isEmpty()) {
            BetterBlockPos cell = frontier.pop();
            if ((replay.hasBlock(cell) && !scaffolds.contains(cell)) || (replay.hasBlock(cell.up()) && !scaffolds.contains(cell.up()))) continue;
            if (cell.x < minX || cell.x > maxX || cell.z < minZ || cell.z > maxZ) return;
            for (Face face : Face.HORIZONTALS) {
                BetterBlockPos next = cell.offset(face.toMC());
                if (seen.add(next.toLong())) frontier.push(next);
            }
        }
        throw new AssertionError(role + " " + feet + " cannot walk flat out of the schematic bounds - sealed in");
    }

    // ---- outcome classification shared by 2D and 3D drivers ----

    private static String categorize(String msg) {
        if (msg.contains("does not rest on the terrain")) return "REJECT: floating bottom (out of scope)";
        if (msg.contains("bottommost")) return "REJECT: multi-bottom (out of scope)";
        if (msg.contains("already solid in the terrain")) return "REJECT: schematic overlaps terrain";
        if (msg.contains("needs transient scaffolding")) return "THROW: needs-scaffold TODO";
        if (msg.contains("blocks unplaced")) return "BUG?: deadlock (unplaced blocks)";
        if (msg.contains("minimum penalty")) return "BUG?: minPenalty>1 (wake missed)";
        if (msg.contains("would be an ascent")) return "BUG?: return ascent";
        if (msg.contains("peel invariant is violated")) return "BUG?: peel invariant";
        if (msg.contains("no imprintable work")) return "BUG?: peel-unlock no imprint";
        return "OTHER: " + msg;
    }

    private static boolean isBugSignal(String cat) {
        return cat.startsWith("BUG?") || cat.startsWith("OTHER");
    }

    private static String firstLine(String s) {
        if (s == null) return "(null)";
        int nl = s.indexOf('\n');
        return nl < 0 ? s : s.substring(0, nl);
    }

    // ---- 3D courtyard generation ----

    /**
     * A closed-ring courtyard: full floor at y=1, a perimeter wall of random height, and a few interior features
     * (solid towers that strand, or single-block fountains over a 1-gap that need a scaffold). Everything gates down
     * to the one floor slice; the ring encloses the interior, so the peel order must drain the interior before the
     * wall seals it. Player starts outside on the margin.
     */
    private static AsciiWorld generate3DCourtyard(Random rng) {
        int W = 5 + rng.nextInt(4), D = 5 + rng.nextInt(4);
        int ox = 2, oz = 2, GW = W + 4, GD = D + 4;
        int wallH = 1 + rng.nextInt(3);
        Set<Long> s = new HashSet<>();
        // floor
        for (int x = ox; x < ox + W; x++)
            for (int z = oz; z < oz + D; z++)
                s.add(new BetterBlockPos(x, 1, z).toLong());
        // perimeter ring
        for (int y = 2; y <= 1 + wallH; y++)
            for (int x = ox; x < ox + W; x++)
                for (int z = oz; z < oz + D; z++)
                    if (x == ox || x == ox + W - 1 || z == oz || z == oz + D - 1)
                        s.add(new BetterBlockPos(x, y, z).toLong());
        // interior features
        int nf = 1 + rng.nextInt(3);
        for (int f = 0; f < nf; f++) {
            int fx = ox + 1 + rng.nextInt(W - 2), fz = oz + 1 + rng.nextInt(D - 2);
            if (rng.nextInt(3) == 0) {
                s.add(new BetterBlockPos(fx, 3, fz).toLong()); // fountain over a 1-gap (gated on floor via dy2)
            } else {
                int fh = 1 + rng.nextInt(wallH + 2);
                for (int y = 2; y <= 1 + fh; y++) s.add(new BetterBlockPos(fx, y, fz).toLong());
            }
        }
        return toWorld(s, GW, GD, new BetterBlockPos(0, 1, 0));
    }

    /** Assemble a 3D world: level 0 terrain over the whole grid, levels 1.. from the schematic set, plus the start. */
    private static AsciiWorld toWorld(Set<Long> s, int GW, int GD, BetterBlockPos start) {
        int maxY = 1;
        for (long k : s) maxY = Math.max(maxY, BetterBlockPos.fromLong(k).y);
        String[][] levels = new String[maxY + 1][];
        for (int y = 0; y <= maxY; y++) {
            String[] level = new String[GD];
            for (int z = 0; z < GD; z++) {
                StringBuilder sb = new StringBuilder();
                for (int x = 0; x < GW; x++) {
                    if (y == 0) sb.append('#');
                    else if (start != null && start.x == x && start.y == y && start.z == z) sb.append('@');
                    else sb.append(s.contains(new BetterBlockPos(x, y, z).toLong()) ? 'X' : '.');
                }
                level[z] = sb.toString();
            }
            levels[y] = level;
        }
        return AsciiWorld.parseLevels(levels);
    }

    /** Floor [2,2+W)x[2,2+D) at y=1 plus a wallH-tall perimeter ring; @ outside at (0,1,0). */
    private static Set<Long> courtyardBase(int W, int D, int wallH) {
        Set<Long> s = new HashSet<>();
        int ox = 2, oz = 2;
        for (int x = ox; x < ox + W; x++) for (int z = oz; z < oz + D; z++) s.add(new BetterBlockPos(x, 1, z).toLong());
        for (int y = 2; y <= 1 + wallH; y++)
            for (int x = ox; x < ox + W; x++) for (int z = oz; z < oz + D; z++)
                if (x == ox || x == ox + W - 1 || z == oz || z == oz + D - 1) s.add(new BetterBlockPos(x, y, z).toLong());
        return s;
    }

    private static void addTower(Set<Long> s, int x, int z, int height) {
        for (int y = 2; y <= 1 + height; y++) s.add(new BetterBlockPos(x, y, z).toLong());
    }

    @Test
    public void debug3D() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "debug3d-out.txt"));

        // reconstruct seed 296: W=8 D=5 wallH=1, towers (4,4)h3 (6,4)h3 (8,4)h2[attached to right wall x=9]
        Set<Long> s296 = courtyardBase(8, 5, 1);
        addTower(s296, 4, 4, 3);
        addTower(s296, 6, 4, 3);
        addTower(s296, 8, 4, 2);
        // V1: drop the attached tower
        Set<Long> v1 = courtyardBase(8, 5, 1);
        addTower(v1, 4, 4, 3);
        addTower(v1, 6, 4, 3);
        // V4: S296 but the attached tower is base-only (8,2,4) - no peel-1 upper course to gate on the ring
        Set<Long> v4 = courtyardBase(8, 5, 1);
        addTower(v4, 4, 4, 3);
        addTower(v4, 6, 4, 3);
        v4.add(new BetterBlockPos(8, 2, 4).toLong());
        // V5: S296 but the attached tower moved inward to (7,4) - isolated h2, no ring contact
        Set<Long> v5 = courtyardBase(8, 5, 1);
        addTower(v5, 4, 4, 3);
        addTower(v5, 6, 4, 3);
        addTower(v5, 7, 4, 2);

        String[] names = {"S296 exact", "V1 two isolated (no attach)", "V4 attach base-only (no upper)", "V5 third tower isolated"};
        @SuppressWarnings("unchecked")
        Set<Long>[] cases = new Set[]{s296, v1, v4, v5};
        for (int i = 0; i < cases.length; i++) {
            AsciiWorld world = toWorld(cases[i], 11, 11, new BetterBlockPos(0, 1, 0));
            out.println("################ " + names[i] + " ################");
            dump3D(out, world);
            try {
                List<Planner.PlanStep> plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
                out.println("PLAN (" + plan.size() + " steps):");
                for (Planner.PlanStep s : plan)
                    if (s.type != Planner.PlanStep.Type.WALK_TO) out.println("  " + s);
                try { replay(world, plan); out.println("REPLAY OK"); }
                catch (Throwable t) { out.println("REPLAY FAIL: " + t.getMessage()); }
            } catch (Throwable t) {
                out.println("SOLVE THREW: " + firstLine(t.getMessage()));
            }
        }
        out.close();
    }

    @Test
    public void debug2D() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "debug2d-out.txt"));
        String[][] worlds = {
            {"...F..", "D.E...", ".....C", ".AB...", "@XXXX.", "######"}, // seed 131379 relabeled
            {"..FG.", "....E", "..D..", "A..C.", "..B.H", "XXXX@", "#####"}, // seed 159960 relabeled
        };
        for (String[] rows : worlds) {
            out.println("################");
            for (String r : rows) out.println("  " + r);
            AsciiWorld world = AsciiWorld.parse(rows);
            for (BetterBlockPos b : world.schematic) out.println("  block " + world.letterAt(b) + " @ " + b);
            try {
                List<Planner.PlanStep> plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
                StringBuilder ord = new StringBuilder();
                for (Planner.PlanStep s : plan) {
                    if (s.type == Planner.PlanStep.Type.PLACE_AT) ord.append(world.letterAt(s.pos));
                    if (s.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT) ord.append('.');
                    if (s.type == Planner.PlanStep.Type.RETURN_MANEUVER_TO) ord.append('-');
                }
                out.println("ORDER: " + ord);
                for (Planner.PlanStep s : plan) out.println("  " + s);
            } catch (Throwable t) {
                out.println("THREW: " + t.getMessage());
                for (StackTraceElement e : t.getStackTrace()) if (e.getClassName().contains("Planner")) out.println("    at " + e);
            }
        }
        out.close();
    }

    @Test
    public void fuzz3D() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "fuzz3d-out.txt"));
        int SEEDS = 60000;
        // each seed is fully independent (its own world/navmesh/planner, no shared mutable state), so fan out across
        // all cores. counts go in a concurrent map; the handful of printed examples are guarded by a lock on out.
        java.util.Map<String, Integer> categories = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.concurrent.atomic.AtomicInteger printed = new java.util.concurrent.atomic.AtomicInteger();
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed * 2654435761L + 12345);
            AsciiWorld world;
            try {
                world = generate3DCourtyard(rng);
            } catch (RuntimeException e) {
                return;
            }
            if (world.schematic.isEmpty() || world.start == null) return;
            List<Planner.PlanStep> plan;
            try {
                plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            } catch (Throwable t) {
                String cat = categorize(t.getClass().getSimpleName() + ": " + firstLine(t.getMessage()));
                categories.merge(cat, 1, Integer::sum);
                if (isBugSignal(cat)) {
                    synchronized (out) {
                        if (printed.get() < 12) {
                            printed.incrementAndGet();
                            out.println("=== SOLVE THREW (seed " + seed + ", " + cat + ") ===");
                            out.println(t.getClass().getSimpleName() + ": " + firstLine(t.getMessage()));
                            dump3D(out, world);
                        }
                    }
                }
                return;
            }
            try {
                replay(world, plan);
                categories.merge("OK", 1, Integer::sum);
            } catch (Throwable t) {
                categories.merge("VALIDATOR-FAIL", 1, Integer::sum);
                synchronized (out) {
                    if (printed.get() < 12) {
                        printed.incrementAndGet();
                        out.println("=== VALIDATOR FAIL (seed " + seed + ") ===");
                        out.println(t.getClass().getSimpleName() + ": " + t.getMessage());
                        dump3D(out, world);
                    }
                }
            }
        });
        out.println("\n==== FUZZ3D CATEGORY COUNTS ====");
        for (java.util.Map.Entry<String, Integer> e : new TreeMap<>(categories).entrySet())
            out.println(String.format("%7d  %s", e.getValue(), e.getKey()));
        out.println("printed: " + printed.get());
        out.close();
    }

    private static void dump3D(PrintStream out, AsciiWorld world) {
        int maxY = 0, GW = 0, GD = 0;
        for (BetterBlockPos b : world.schematic) { maxY = Math.max(maxY, b.y); GW = Math.max(GW, b.x + 1); GD = Math.max(GD, b.z + 1); }
        for (BetterBlockPos t : world.terrain) { GW = Math.max(GW, t.x + 1); GD = Math.max(GD, t.z + 1); }
        GW += 1; GD += 1;
        Set<Long> schem = new HashSet<>();
        for (BetterBlockPos b : world.schematic) schem.add(b.toLong());
        for (int y = maxY; y >= 1; y--) {
            out.println("  --- y=" + y + " ---");
            for (int z = 0; z < GD; z++) {
                StringBuilder sb = new StringBuilder("  ");
                for (int x = 0; x < GW; x++) {
                    if (world.start != null && world.start.x == x && world.start.y == y && world.start.z == z) sb.append('@');
                    else sb.append(schem.contains(new BetterBlockPos(x, y, z).toLong()) ? 'X' : '.');
                }
                out.println(sb);
            }
        }
    }

    // ---- 2D growth generation (kept for regression) ----

    private static AsciiWorld growCrossSection(Random rng, int w, int targetSize) {
        Set<Long> s = new HashSet<>();
        int baseLen = 1 + rng.nextInt(Math.min(4, w - 1));
        int baseX0 = rng.nextInt(w - baseLen + 1);
        for (int x = baseX0; x < baseX0 + baseLen; x++) s.add(key(x, 1));
        int maxHeight = 3 + rng.nextInt(5);
        int guard = 0;
        while (s.size() < targetSize && guard++ < 4000) {
            List<long[]> cands = new ArrayList<>();
            for (long cell : s) {
                int cx = (int) (cell >> 20) - 512, cy = (int) (cell & 0xfffff);
                for (int dy = 1; dy <= 2; dy++)
                    for (int dx = -1; dx <= 1; dx++) {
                        int nx = cx + dx, ny = cy + dy;
                        if (nx < 0 || nx >= w || ny < 2 || ny > maxHeight) continue;
                        if (s.contains(key(nx, ny))) continue;
                        cands.add(new long[]{nx, ny});
                    }
            }
            if (cands.isEmpty()) break;
            long[] pick = cands.get(rng.nextInt(cands.size()));
            s.add(key((int) pick[0], (int) pick[1]));
        }
        int px = -1;
        for (int x = 0; x < w; x++) if (!s.contains(key(x, 1))) { px = x; break; }
        if (px < 0) return null;
        int maxY = 1;
        for (long cell : s) maxY = Math.max(maxY, (int) (cell & 0xfffff));
        String[] rows = new String[maxY + 1];
        for (int y = maxY; y >= 1; y--) {
            StringBuilder sb = new StringBuilder();
            for (int x = 0; x < w; x++) {
                if (y == 1 && x == px) sb.append('@');
                else sb.append(s.contains(key(x, y)) ? 'X' : '.');
            }
            rows[maxY - y] = sb.toString();
        }
        StringBuilder terrain = new StringBuilder();
        for (int x = 0; x < w; x++) terrain.append('#');
        rows[maxY] = terrain.toString();
        return AsciiWorld.parse(rows);
    }

    private static long key(int x, int y) {
        return ((long) (x + 512) << 20) | (y & 0xfffff);
    }

    private static void dump2D(PrintStream out, AsciiWorld world) {
        int minX = Integer.MAX_VALUE, maxX = Integer.MIN_VALUE, maxY = 0;
        for (BetterBlockPos t : world.terrain) { minX = Math.min(minX, t.x); maxX = Math.max(maxX, t.x); }
        for (BetterBlockPos b : world.schematic) { maxY = Math.max(maxY, b.y); }
        Set<Long> schem = new HashSet<>();
        for (BetterBlockPos b : world.schematic) schem.add(b.toLong());
        for (int y = maxY; y >= 0; y--) {
            StringBuilder sb = new StringBuilder("  ");
            for (int x = minX; x <= maxX; x++) {
                if (world.start != null && world.start.x == x && world.start.y == y) sb.append('@');
                else if (y == 0) sb.append('#');
                else sb.append(schem.contains(new BetterBlockPos(x, y, 0).toLong()) ? 'X' : '.');
            }
            out.println(sb);
        }
    }

    @Test
    public void fuzz2D() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "fuzz2d-out.txt"));
        int SEEDS = 200000;
        // each seed is fully independent, so fan out across all cores; counts are concurrent, printed examples locked.
        java.util.Map<String, Integer> categories = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.concurrent.atomic.AtomicInteger printed = new java.util.concurrent.atomic.AtomicInteger();
        java.util.concurrent.atomic.AtomicInteger ddPrinted = new java.util.concurrent.atomic.AtomicInteger();
        java.util.concurrent.atomic.AtomicInteger tdPrinted = new java.util.concurrent.atomic.AtomicInteger();
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed);
            int w = 3 + rng.nextInt(6);
            int target = 2 + rng.nextInt(14);
            AsciiWorld world;
            try {
                world = growCrossSection(rng, w, target);
            } catch (RuntimeException e) {
                return;
            }
            if (world == null || world.schematic.isEmpty() || world.start == null) return;
            List<Planner.PlanStep> plan;
            try {
                plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            } catch (Throwable t) {
                String cat = categorize(t.getClass().getSimpleName() + ": " + firstLine(t.getMessage()));
                categories.merge(cat, 1, Integer::sum);
                if (cat.startsWith("BUG?: deadlock")) {
                    synchronized (out) {
                        if (ddPrinted.get() < 4) {
                            ddPrinted.incrementAndGet();
                            out.println("=== DEADLOCK seed " + seed + ": " + firstLine(t.getMessage()));
                            dump2D(out, world);
                        }
                    }
                } else if (cat.startsWith("THROW: needs-scaffold")) {
                    synchronized (out) {
                        if (tdPrinted.get() < 4) {
                            tdPrinted.incrementAndGet();
                            out.println("=== NEEDS-SCAFFOLD seed " + seed + ": " + firstLine(t.getMessage()));
                            dump2D(out, world);
                        }
                    }
                }
                return;
            }
            try {
                replay(world, plan);
                categories.merge("OK", 1, Integer::sum);
            } catch (Throwable t) {
                categories.merge("VALIDATOR-FAIL", 1, Integer::sum);
                synchronized (out) {
                    if (printed.get() < 6) {
                        printed.incrementAndGet();
                        out.println("=== VALIDATOR FAIL seed " + seed + ": " + t.getMessage());
                        dump2D(out, world);
                    }
                }
            }
        });
        out.println("==== FUZZ2D CATEGORY COUNTS ====");
        for (java.util.Map.Entry<String, Integer> e : new TreeMap<>(categories).entrySet())
            out.println(String.format("%7d  %s", e.getValue(), e.getKey()));
        out.close();
    }
}
