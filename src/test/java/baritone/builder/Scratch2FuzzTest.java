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
 * THROWAWAY second-round fuzzer, aimed at the shape families the first round never generated: 2D cantilever arms
 * (lateral growth), general 3D blobs (supported + lateral growth, so plates, overhangs and accidental pockets), and
 * structured "wrap" worlds generalizing suggestion2 (towers carrying floating rings and holed platforms at random
 * heights over other towers' tips). Plus a set of hand-crafted adversarial cases run with full dumps.
 */
public class Scratch2FuzzTest {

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

    // ---- outcome classification ----

    private static String categorize(String msg) {
        if (msg.contains("does not rest on the terrain")) return "REJECT: floating bottom (out of scope)";
        if (msg.contains("bottommost")) return "REJECT: multi-bottom (out of scope)";
        if (msg.contains("already solid in the terrain")) return "REJECT: schematic overlaps terrain";
        if (msg.contains("needs transient")) return "THROW: needs-scaffold TODO";
        if (msg.contains("blocks unplaced")) {
            return msg.contains("(scaffold,") || msg.contains("gated on scaffold")
                    ? "BUG?: deadlock (scaffold-diverted charge carrier)"
                    : "BUG?: deadlock (cross-band mutual hold)";
        }
        if (msg.contains("minimum penalty")) return "BUG?: minPenalty>1 (wake missed)";
        if (msg.contains("would be an ascent")) return "BUG?: return ascent";
        if (msg.contains("peel invariant is violated")) return "BUG?: peel invariant";
        if (msg.contains("no imprintable work")) return "BUG?: peel-unlock no imprint";
        return "OTHER: " + firstLine(msg);
    }

    private static boolean isBugSignal(String cat) {
        return cat.startsWith("BUG?") || cat.startsWith("OTHER");
    }

    private static String firstLine(String s) {
        if (s == null) return "(null)";
        int nl = s.indexOf('\n');
        return nl < 0 ? s : s.substring(0, nl);
    }

    // ---- world assembly ----

    private static long pos(int x, int y, int z) {
        return new BetterBlockPos(x, y, z).toLong();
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
                    else sb.append(s.contains(pos(x, y, z)) ? 'X' : '.');
                }
                level[z] = sb.toString();
            }
            levels[y] = level;
        }
        return AsciiWorld.parseLevels(levels);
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
                    else sb.append(schem.contains(pos(x, y, z)) ? 'X' : '.');
                }
                out.println(sb);
            }
        }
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

    // ---- hand-crafted adversarial cases ----

    private static Set<Long> floor11() {
        Set<Long> s = new HashSet<>();
        for (int x = 1; x <= 10; x++) for (int z = 1; z <= 10; z++) s.add(pos(x, 1, z));
        return s;
    }

    private static void tower(Set<Long> s, int x, int z, int topY) {
        for (int y = 2; y <= topY; y++) s.add(pos(x, y, z));
    }

    private static void ring(Set<Long> s, int x0, int z0, int x1, int z1, int y) {
        for (int x = x0; x <= x1; x++) for (int z = z0; z <= z1; z++)
            if (x == x0 || x == x1 || z == z0 || z == z1) s.add(pos(x, y, z));
    }

    private static void slab(Set<Long> s, int x0, int z0, int x1, int z1, int y) {
        for (int x = x0; x <= x1; x++) for (int z = z0; z <= z1; z++) s.add(pos(x, y, z));
    }

    @Test
    public void handCrafted() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "hand-out.txt"));
        java.util.Map<String, Set<Long>> cases = new java.util.LinkedHashMap<>();

        // donut platform (hole over the stub), stub topping two below the platform: feet at y4, eyes at platform level
        Set<Long> s = floor11();
        tower(s, 3, 3, 4);            // support tower, top y4
        tower(s, 5, 5, 3);            // stub under the hole, top y3
        slab(s, 3, 3, 8, 8, 5);       // platform y5
        s.remove(pos(5, 5, 5));       // the hole
        cases.put("donut platform, stub top y3 (eyes at platform level)", s);

        // donut platform, stub topping ONE below the platform: feet at platform level in the hole
        s = floor11();
        tower(s, 3, 3, 4);
        tower(s, 5, 5, 4);            // stub top y4
        slab(s, 3, 3, 8, 8, 5);
        s.remove(pos(5, 5, 5));
        cases.put("donut platform, stub top y4 (feet at platform level)", s);

        // cantilever arm whose tip pokes into a floating ring's pocket
        s = floor11();
        tower(s, 3, 5, 4);            // tower, top y4
        s.add(pos(4, 4, 5));          // arm at y4 ...
        s.add(pos(5, 4, 5));
        s.add(pos(6, 4, 5));          // ... tip inside the ring pocket
        s.add(pos(5, 5, 5));          // boundary cell atop the arm, under the ring perimeter
        ring(s, 5, 3, 9, 7, 6);       // floating ring y6, interior x6..8 z4..6 over the tip
        cases.put("cantilever arm tip into floating ring pocket", s);

        // floating ring supported from INSIDE its own pocket (tower top adjacent-below a perimeter cell)
        s = floor11();
        tower(s, 7, 5, 5);            // tower top y5, at (7,5)
        ring(s, 5, 4, 9, 8, 6);       // ring y6, perimeter includes (7,4); interior x6..8 z5..7 contains the tower col
        cases.put("floating ring supported from inside its pocket", s);

        // two stubs of different heights under one floating ring (suggestion2 tower carries the ring)
        s = floor11();
        tower(s, 5, 5, 4);            // A tower top y4
        s.add(pos(5, 5, 5));          // boundary cell y5
        ring(s, 5, 3, 9, 7, 6);       // ring y6
        tower(s, 7, 5, 4);            // stub B1 top y4 (sealed by ring: feet y5 eyes y6)
        tower(s, 8, 6, 3);            // stub B2 top y3 (clears the ring: feet y4 eyes y5)
        cases.put("two stubs under one floating ring", s);

        // nested rings at the same level over a deep stub
        s = floor11();
        tower(s, 3, 5, 5);            // outer ring support, top y5
        ring(s, 3, 2, 9, 8, 6);       // outer ring y6
        tower(s, 5, 5, 5);            // inner ring support, top y5 (inside outer pocket)
        ring(s, 5, 4, 7, 6, 6);       // inner ring y6, interior (6,5)
        tower(s, 6, 5, 4);            // stub top y4 inside BOTH rings
        cases.put("nested rings over a deep stub", s);

        // two-course floating ring over a stub two below it
        s = floor11();
        tower(s, 5, 5, 4);            // support tower top y4
        ring(s, 5, 3, 9, 7, 5);       // ring courses y5+y6
        ring(s, 5, 3, 9, 7, 6);
        tower(s, 7, 5, 3);            // stub top y3: feet y4 eyes y5 - sealed by the y5 course
        cases.put("two-course floating ring over stub top y3", s);

        for (java.util.Map.Entry<String, Set<Long>> c : cases.entrySet()) {
            out.println("################ " + c.getKey() + " ################");
            AsciiWorld world = toWorld(c.getValue(), 12, 12, new BetterBlockPos(0, 1, 0));
            dump3D(out, world);
            try {
                List<Planner.PlanStep> plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
                StringBuilder ord = new StringBuilder();
                for (Planner.PlanStep step : plan) {
                    if (step.type == Planner.PlanStep.Type.PLACE_AT) ord.append('X');
                    if (step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT) ord.append('.');
                    if (step.type == Planner.PlanStep.Type.RETURN_MANEUVER_TO) ord.append('-');
                }
                out.println("ORDER: " + ord);
                try { replay(world, plan); out.println("REPLAY OK"); }
                catch (Throwable t) { out.println("REPLAY FAIL: " + t.getMessage()); }
            } catch (Throwable t) {
                out.println("SOLVE THREW: " + firstLine(t.getMessage()));
            }
            out.println();
        }
        out.close();
    }

    // ---- 2D fuzz with lateral growth (cantilevers) ----

    private static long key(int x, int y) {
        return ((long) (x + 512) << 20) | (y & 0xfffff);
    }

    private static AsciiWorld growCrossSectionLateral(Random rng, int w, int targetSize) {
        Set<Long> s = new HashSet<>();
        int baseLen = 1 + rng.nextInt(Math.min(4, w - 1));
        int baseX0 = rng.nextInt(w - baseLen + 1);
        for (int x = baseX0; x < baseX0 + baseLen; x++) s.add(key(x, 1));
        int maxHeight = 3 + rng.nextInt(6);
        int guard = 0;
        while (s.size() < targetSize && guard++ < 4000) {
            List<long[]> cands = new ArrayList<>();
            for (long cell : s) {
                int cx = (int) (cell >> 20) - 512, cy = (int) (cell & 0xfffff);
                for (int dy = 0; dy <= 2; dy++)
                    for (int dx = -1; dx <= 1; dx++) {
                        if (dy == 0 && dx == 0) continue;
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

    @Test
    public void fuzz2DLateral() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "fuzz2dlat-out.txt"));
        int SEEDS = 200000;
        java.util.Map<String, Integer> categories = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.Map<String, Integer> connectedCategories = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.concurrent.atomic.AtomicInteger printed = new java.util.concurrent.atomic.AtomicInteger();
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed * 7919L + 17);
            int w = 3 + rng.nextInt(7);
            int target = 2 + rng.nextInt(18);
            AsciiWorld world;
            try {
                world = growCrossSectionLateral(rng, w, target);
            } catch (RuntimeException e) {
                return;
            }
            if (world == null || world.schematic.isEmpty() || world.start == null) return;
            runOne(world, categories, connectedCategories, printed, out, "seed " + seed, false);
        });
        printCounts(out, "FUZZ2DLAT", categories, connectedCategories);
        out.close();
    }

    // ---- 3D blob fuzz: supported growth (gate box below) plus lateral growth (same-level slice extension) ----

    private static AsciiWorld generateBlob(Random rng) {
        int GW = 12, GD = 12, maxH = 7;
        Set<Long> s = new HashSet<>();
        List<int[]> cells = new ArrayList<>();
        int bx0 = 2 + rng.nextInt(4), bz0 = 2 + rng.nextInt(4);
        int bw = 1 + rng.nextInt(4), bd = 1 + rng.nextInt(4);
        for (int x = bx0; x < Math.min(bx0 + bw, 11); x++)
            for (int z = bz0; z < Math.min(bz0 + bd, 11); z++)
                if (s.add(pos(x, 1, z))) cells.add(new int[]{x, 1, z});
        int target = 8 + rng.nextInt(45);
        int[][] plus = {{0, 0}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}};
        int guard = 0;
        while (s.size() < target && guard++ < 3000) {
            int[] b = cells.get(rng.nextInt(cells.size()));
            int nx, ny, nz;
            if (rng.nextInt(10) < 7) { // supported: the base cell lands in the new cell's gate box below
                int[] off = plus[rng.nextInt(plus.length)];
                nx = b[0] + off[0];
                nz = b[2] + off[1];
                ny = b[1] + 1 + rng.nextInt(2);
            } else { // lateral: extend the base cell's slice sideways (cantilever)
                if (b[1] < 2) continue;
                int[] off = plus[1 + rng.nextInt(4)];
                nx = b[0] + off[0];
                nz = b[2] + off[1];
                ny = b[1];
            }
            if (nx < 1 || nx > 10 || nz < 1 || nz > 10 || ny < 2 || ny > maxH) continue;
            if (s.add(pos(nx, ny, nz))) cells.add(new int[]{nx, ny, nz});
        }
        return toWorld(s, GW, GD, new BetterBlockPos(0, 1, 0));
    }

    @Test
    public void fuzz3DBlob() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "fuzz3dblob-out.txt"));
        int SEEDS = 100000;
        java.util.Map<String, Integer> categories = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.Map<String, Integer> connectedCategories = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.concurrent.atomic.AtomicInteger printed = new java.util.concurrent.atomic.AtomicInteger();
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            AsciiWorld world;
            try {
                world = generateBlob(rng);
            } catch (RuntimeException e) {
                return;
            }
            if (world.schematic.isEmpty() || world.start == null) return;
            runOne(world, categories, connectedCategories, printed, out, "seed " + seed, true);
        });
        printCounts(out, "FUZZ3DBLOB", categories, connectedCategories);
        out.close();
    }

    // ---- 3D wrap fuzz: towers carrying floating rings / holed platforms over other towers' tips ----

    private static AsciiWorld generateWrap(Random rng) {
        Set<Long> s = floor11();
        int nTow = 1 + rng.nextInt(3);
        int[][] tows = new int[nTow][3];
        for (int i = 0; i < nTow; i++) {
            int tx = 3 + rng.nextInt(6), tz = 3 + rng.nextInt(6), top = 2 + rng.nextInt(4);
            tows[i] = new int[]{tx, tz, top};
            tower(s, tx, tz, top);
        }
        for (int i = 0; i < nTow; i++) {
            if (rng.nextInt(2) != 0) continue; // half the towers carry a feature
            int tx = tows[i][0], tz = tows[i][1], top = tows[i][2];
            int gy = top + 1 + rng.nextInt(2);
            if (gy - top == 2 && rng.nextBoolean()) s.add(pos(tx, top + 1, tz)); // boundary cell under the feature
            int x0 = Math.max(1, tx - 1 - rng.nextInt(3)), x1 = Math.min(10, tx + 1 + rng.nextInt(3));
            int z0 = Math.max(1, tz - 1 - rng.nextInt(3)), z1 = Math.min(10, tz + 1 + rng.nextInt(3));
            if (x1 - x0 < 2 || z1 - z0 < 2) continue;
            if (rng.nextBoolean()) { // ring: snap the tower column onto the perimeter so the ring is gated on it
                if (tx != x0 && tx != x1 && tz != z0 && tz != z1) {
                    if (rng.nextBoolean()) x0 = tx;
                    else z0 = tz;
                }
                ring(s, x0, z0, x1, z1, gy);
                if (rng.nextInt(3) == 0) ring(s, x0, z0, x1, z1, gy + 1); // second course
                if (rng.nextInt(4) == 0) { // puncture
                    int hx = x0 + rng.nextInt(x1 - x0 + 1), hz = rng.nextBoolean() ? z0 : z1;
                    if (hx != tx || hz != tz) s.remove(pos(hx, gy, hz));
                }
            } else { // platform with 0-2 holes
                slab(s, x0, z0, x1, z1, gy);
                int holes = rng.nextInt(3);
                for (int h = 0; h < holes; h++) {
                    int hx = x0 + rng.nextInt(x1 - x0 + 1), hz = z0 + rng.nextInt(z1 - z0 + 1);
                    if (hx != tx || hz != tz) s.remove(pos(hx, gy, hz));
                }
            }
        }
        return toWorld(s, 12, 12, new BetterBlockPos(0, 1, 0));
    }

    @Test
    public void fuzz3DWrap() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "fuzz3dwrap-out.txt"));
        int SEEDS = 60000;
        java.util.Map<String, Integer> categories = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.Map<String, Integer> connectedCategories = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.concurrent.atomic.AtomicInteger printed = new java.util.concurrent.atomic.AtomicInteger();
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed * 2862933555777941757L + 3037000493L);
            AsciiWorld world;
            try {
                world = generateWrap(rng);
            } catch (RuntimeException e) {
                return;
            }
            if (world.schematic.isEmpty() || world.start == null) return;
            runOne(world, categories, connectedCategories, printed, out, "seed " + seed, true);
        });
        printCounts(out, "FUZZ3DWRAP", categories, connectedCategories);
        out.close();
    }

    // ---- shared per-seed driver ----

    private static final java.util.Map<String, Integer> printedByCategory = new java.util.concurrent.ConcurrentHashMap<>();

    /** One 6-connected component covering the whole schematic: no islands, no diagonal-only or air-gapped contact. */
    private static boolean fullyConnected(AsciiWorld world) {
        Set<Long> all = new HashSet<>();
        BetterBlockPos seed = null;
        for (BetterBlockPos block : world.schematic) {
            all.add(block.toLong());
            seed = block;
        }
        if (seed == null) {
            return false;
        }
        ArrayDeque<BetterBlockPos> frontier = new ArrayDeque<>();
        Set<Long> seen = new HashSet<>();
        frontier.push(seed);
        seen.add(seed.toLong());
        while (!frontier.isEmpty()) {
            BetterBlockPos cell = frontier.pop();
            for (Face face : Face.VALUES) {
                BetterBlockPos next = cell.offset(face.toMC());
                if (all.contains(next.toLong()) && seen.add(next.toLong())) {
                    frontier.push(next);
                }
            }
        }
        return seen.size() == all.size();
    }

    private static void runOne(AsciiWorld world, java.util.Map<String, Integer> categories, java.util.Map<String, Integer> connectedCategories,
                               java.util.concurrent.atomic.AtomicInteger printed, PrintStream out, String label, boolean threeD) {
        boolean connected = fullyConnected(world);
        List<Planner.PlanStep> plan;
        try {
            plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
        } catch (Throwable t) {
            String cat = categorize(t.getClass().getSimpleName() + ": " + String.valueOf(t.getMessage()));
            if (cat.startsWith("REJECT")) {
                return; // construction-time input rejection: a fuzzer generation error, not a planner outcome
            }
            categories.merge(cat, 1, Integer::sum);
            if (connected) connectedCategories.merge(cat, 1, Integer::sum);
            if (isBugSignal(cat)) {
                synchronized (out) {
                    if (printedByCategory.merge(out + cat, 1, Integer::sum) <= 4) {
                        out.println("=== SOLVE THREW (" + label + (connected ? ", CONNECTED" : "") + ", " + cat + ") ===");
                        out.println(t.getClass().getSimpleName() + ": " + t.getMessage());
                        if (threeD) dump3D(out, world);
                        else dump2D(out, world);
                    }
                }
            }
            return;
        }
        try {
            replay(world, plan);
            categories.merge("OK", 1, Integer::sum);
            if (connected) connectedCategories.merge("OK", 1, Integer::sum);
        } catch (Throwable t) {
            categories.merge("VALIDATOR-FAIL", 1, Integer::sum);
            if (connected) connectedCategories.merge("VALIDATOR-FAIL", 1, Integer::sum);
            synchronized (out) {
                if (printedByCategory.merge(out + "validator: " + firstLine(String.valueOf(t.getMessage())).replaceAll("BetterBlockPos\\{[^}]*\\}", "P"), 1, Integer::sum) <= 4) {
                    out.println("=== VALIDATOR FAIL (" + label + (connected ? ", CONNECTED" : "") + ") ===");
                    out.println(t.getClass().getSimpleName() + ": " + t.getMessage());
                    if (threeD) dump3D(out, world);
                    else dump2D(out, world);
                }
            }
        }
    }

    private static void printCounts(PrintStream out, String title, java.util.Map<String, Integer> categories, java.util.Map<String, Integer> connectedCategories) {
        out.println("==== " + title + " CATEGORY COUNTS (all / fully-connected subset) ====");
        for (java.util.Map.Entry<String, Integer> e : new TreeMap<>(categories).entrySet()) {
            out.println(String.format("%7d / %7d  %s", e.getValue(), connectedCategories.getOrDefault(e.getKey(), 0), e.getKey()));
        }
    }

    // ---- single-seed debugging: regenerate, print the full annotated plan, replay with tracing ----

    @Test
    public void debugSeeds() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "debugseeds-out.txt"));
        long[] blobs = {71288, 93181, 70564, 72180, 45939, 57073, 29854, 49628};
        for (long seed : blobs) {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            debugOne(out, "blob " + seed, generateBlob(rng));
        }
        out.close();
    }

    private static void debugOne(PrintStream out, String label, AsciiWorld world) {
        out.println("################ " + label + " ################");
        dump3D(out, world);
        List<Planner.PlanStep> plan;
        try {
            plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
        } catch (Throwable t) {
            out.println("SOLVE THREW: " + t.getMessage());
            for (StackTraceElement e : t.getStackTrace())
                if (e.getClassName().contains("baritone")) out.println("    at " + e);
            out.println();
            return;
        }
        for (Planner.PlanStep step : plan) {
            if (step.type != Planner.PlanStep.Type.WALK_TO) out.println("  " + step);
        }
        Navmesh replay = world.buildNavmesh();
        BetterBlockPos player = world.start;
        Set<BetterBlockPos> scaffolds = new HashSet<>();
        try {
            for (Planner.PlanStep step : plan) {
                switch (step.type) {
                    case WALK_TO:
                        player = step.pos;
                        break;
                    case PLACE_AT:
                    case PLACE_SCAFFOLD_AT:
                        replay.testOnlyManualPlace(step.pos);
                        if (step.type == Planner.PlanStep.Type.PLACE_SCAFFOLD_AT) scaffolds.add(step.pos);
                        player = step.pos.up();
                        break;
                    case RETURN_MANEUVER_TO:
                        assertOpen(replay, world, scaffolds, "return launch", player);
                        assertOpen(replay, world, scaffolds, "reunion cell", step.pos);
                        player = step.pos;
                        break;
                }
            }
            out.println("TRACE REPLAY COMPLETE");
        } catch (Throwable t) {
            out.println("TRACE FAIL at player " + player + ": " + t.getMessage());
        }
        out.println();
    }

    // ---- minimize the fully-connected needs-scaffold blobs ----

    private static Set<Long> schematicSet(AsciiWorld world) {
        Set<Long> s = new HashSet<>();
        for (BetterBlockPos b : world.schematic) s.add(b.toLong());
        return s;
    }

    /** True iff this schematic is fully connected AND the planner still refuses it for lack of scaffolding. */
    private static boolean connectedAndNeedsScaffold(Set<Long> s) {
        if (s.isEmpty()) return false;
        AsciiWorld world = toWorld(s, 12, 12, new BetterBlockPos(0, 1, 0));
        if (world.schematic.isEmpty() || !fullyConnected(world)) return false;
        try {
            new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            return false; // solved, so no longer a needs-scaffold case
        } catch (Throwable t) {
            return String.valueOf(t.getMessage()).contains("needs transient");
        }
    }

    /** Greedily drop blocks one at a time, keeping only removals that stay fully connected and stay needs-scaffold. */
    private static Set<Long> minimize(Set<Long> orig) {
        Set<Long> s = new HashSet<>(orig);
        boolean changed = true;
        while (changed) {
            changed = false;
            for (Long block : new ArrayList<>(s)) {
                if (s.size() <= 1) break;
                Set<Long> trial = new HashSet<>(s);
                trial.remove(block);
                if (connectedAndNeedsScaffold(trial)) {
                    s = trial;
                    changed = true;
                }
            }
        }
        return s;
    }

    private static void dumpCropped(PrintStream out, Set<Long> s) {
        int minX = Integer.MAX_VALUE, maxX = Integer.MIN_VALUE, minZ = Integer.MAX_VALUE, maxZ = Integer.MIN_VALUE, minY = Integer.MAX_VALUE, maxY = Integer.MIN_VALUE;
        for (long k : s) {
            BetterBlockPos b = BetterBlockPos.fromLong(k);
            minX = Math.min(minX, b.x); maxX = Math.max(maxX, b.x);
            minZ = Math.min(minZ, b.z); maxZ = Math.max(maxZ, b.z);
            minY = Math.min(minY, b.y); maxY = Math.max(maxY, b.y);
        }
        for (int y = maxY; y >= minY; y--) {
            out.println("  --- y=" + y + " ---");
            for (int z = minZ; z <= maxZ; z++) {
                StringBuilder sb = new StringBuilder("  ");
                for (int x = minX; x <= maxX; x++) sb.append(s.contains(pos(x, y, z)) ? 'X' : '.');
                out.println(sb);
            }
        }
    }

    @Test
    public void explainMin17791() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "explain17791-out.txt"));
        Random rng = new Random(17791L * 6364136223846793005L + 1442695040888963407L);
        Set<Long> min = minimize(schematicSet(generateBlob(rng)));
        java.util.List<Long> sorted = new ArrayList<>(min);
        java.util.Collections.sort(sorted);
        out.println("absolute coords (x,y,z):");
        for (long k : sorted) out.println("  " + BetterBlockPos.fromLong(k));
        out.println();
        dumpCropped(out, min);
        out.println();
        AsciiWorld world = toWorld(min, 12, 12, new BetterBlockPos(0, 1, 0));
        out.println(new SliceManager(world.schematic).debugDump());
        try {
            new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            out.println("SOLVED (unexpected)");
        } catch (Throwable t) {
            out.println("THROW: " + t.getMessage());
            for (StackTraceElement e : t.getStackTrace())
                if (e.getClassName().contains("baritone")) out.println("    at " + e);
        }
        out.close();
    }

    /**
     * A small dense blob: a random-density fill of a little box, reduced to its largest 6-connected component, sunk so
     * its lowest block rests on y=1. Dense + small packs danglers, rings and their supports into pillar range - the
     * cluster shape the sparse generateBlob never makes, where a mutual detour interlock could live.
     */
    private static AsciiWorld generateDense(Random rng) {
        int bw = 3 + rng.nextInt(3), bd = 3 + rng.nextInt(3), bh = 3 + rng.nextInt(3);
        double p = 0.45 + rng.nextDouble() * 0.35;
        Set<Long> raw = new HashSet<>();
        for (int x = 0; x < bw; x++)
            for (int z = 0; z < bd; z++)
                for (int y = 0; y < bh; y++)
                    if (rng.nextDouble() < p) raw.add(pos(x + 2, y + 1, z + 2));
        // largest 6-connected component
        Set<Long> best = new HashSet<>();
        Set<Long> seen = new HashSet<>();
        for (long seed : raw) {
            if (!seen.add(seed)) continue;
            Set<Long> comp = new HashSet<>();
            ArrayDeque<Long> f = new ArrayDeque<>();
            f.push(seed);
            comp.add(seed);
            while (!f.isEmpty()) {
                BetterBlockPos b = BetterBlockPos.fromLong(f.pop());
                for (Face face : Face.VALUES) {
                    long n = b.offset(face.toMC()).toLong();
                    if (raw.contains(n) && seen.add(n)) { comp.add(n); f.push(n); }
                }
            }
            if (comp.size() > best.size()) best = comp;
        }
        if (best.isEmpty()) return toWorld(best, 12, 12, new BetterBlockPos(0, 1, 0));
        int minY = Integer.MAX_VALUE;
        for (long k : best) minY = Math.min(minY, BetterBlockPos.fromLong(k).y);
        Set<Long> sunk = new HashSet<>();
        for (long k : best) {
            BetterBlockPos b = BetterBlockPos.fromLong(k);
            sunk.add(pos(b.x, b.y - (minY - 1), b.z));
        }
        return toWorld(sunk, 12, 12, new BetterBlockPos(0, 1, 0));
    }

    /** Hunt a MUTUAL detour interlock (two slices each stuck gated on scaffold) in dense small blobs. */
    @Test
    public void huntMutualDetour() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "mutual-out.txt"));
        int SEEDS = 3000000;
        java.util.Map<Long, Integer> hits = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed * 2862933555777941757L + 3037000493L);
            AsciiWorld world;
            try {
                world = generateDense(rng);
            } catch (RuntimeException e) {
                return;
            }
            if (world.schematic.isEmpty() || world.start == null) return;
            try {
                new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            } catch (Throwable t) {
                String msg = String.valueOf(t.getMessage());
                int n = 0;
                for (int i = msg.indexOf("gated on scaffold"); i >= 0; i = msg.indexOf("gated on scaffold", i + 1)) n++;
                if (n >= 1) hits.put((long) seed, n);
            }
        });
        int maxN = 0;
        for (int n : hits.values()) maxN = Math.max(maxN, n);
        out.println("scaffold-gated strands in " + SEEDS + " dense seeds: " + hits.size() + "  (max scaffold-gates in one strand: " + maxN + ")");
        List<Long> seeds = new ArrayList<>(hits.keySet());
        seeds.sort((a, b) -> hits.get(b) - hits.get(a));
        int shown = 0;
        for (long seed : seeds) {
            out.println("  seed " + seed + "  x" + hits.get(seed) + (hits.get(seed) >= 2 ? "  <<< MUTUAL" : ""));
            if (hits.get(seed) >= 2 && shown++ < 6) {
                AsciiWorld world = generateDense(new Random(seed * 2862933555777941757L + 3037000493L));
                try {
                    new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
                } catch (Throwable t) {
                    out.println("    " + t.getMessage().split("\n")[0]);
                }
                dumpCropped(out, schematicSet(world));
            }
        }
        out.close();
    }

    /** Solve one hand-authored world, dump outcome + full slice/band state for constructing the mutual-detour case. */
    @Test
    public void probeHand() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "probe-out.txt"));
        AsciiWorld world = AsciiWorld.parseLevels(HAND_CANDIDATE);
        out.println("connected=" + fullyConnected(world) + "  blocks=" + world.schematic.size());
        dumpCropped(out, schematicSet(world));
        out.println();
        out.println(new SliceManager(world.schematic).debugDump());
        try {
            new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            out.println("SOLVED");
        } catch (Throwable t) {
            out.println("THREW: " + t.getMessage());
        }
        out.close();
    }

    // top-down levels, y=0 first (terrain). edit and rerun probeHand to construct the mutual-detour residue.
    private static final String[][] HAND_CANDIDATE = {
            {"#####", "#####", "#####", "#####", "#####"},
            {"@....", "..A..", ".AAA.", "..A..", "....."},
    };

    /** Hunt any scaffold-gated strand (the mutual-detour residue's precursor), across a large blob seed range. */
    @Test
    public void huntScaffoldGatedStrand() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "scaffoldstrand-out.txt"));
        int SEEDS = 2000000;
        java.util.Map<Long, Integer> hits = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            AsciiWorld world;
            try {
                world = generateBlob(rng);
            } catch (RuntimeException e) {
                return;
            }
            if (world.schematic.isEmpty() || world.start == null) return;
            try {
                new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            } catch (Throwable t) {
                String msg = String.valueOf(t.getMessage());
                int n = 0;
                for (int i = msg.indexOf("gated on scaffold"); i >= 0; i = msg.indexOf("gated on scaffold", i + 1)) n++;
                if (n > 0) hits.put((long) seed, n);
            }
        });
        int maxN = 0;
        for (int n : hits.values()) maxN = Math.max(maxN, n);
        out.println("scaffold-gated strands in " + SEEDS + " seeds: " + hits.size() + "  (max scaffold-gates in one strand: " + maxN + ")");
        List<Long> seeds = new ArrayList<>(hits.keySet());
        java.util.Collections.sort(seeds);
        for (long seed : seeds) out.println("  " + seed + "  x" + hits.get(seed) + (hits.get(seed) >= 2 ? "  <<< MUTUAL" : ""));
        out.close();
    }

    @Test
    public void listValidatorFails() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "valfails-out.txt"));
        int SEEDS = 100000;
        List<Long> fails = java.util.Collections.synchronizedList(new ArrayList<Long>());
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            AsciiWorld world;
            try {
                world = generateBlob(rng);
            } catch (RuntimeException e) {
                return;
            }
            if (world.schematic.isEmpty() || world.start == null) return;
            List<Planner.PlanStep> plan;
            try {
                plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
            } catch (Throwable t) {
                return;
            }
            try {
                replay(world, plan);
            } catch (Throwable t) {
                fails.add((long) seed);
            }
        });
        java.util.Collections.sort(fails);
        out.println("validator fails: " + fails);
        for (long seed : fails) {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            AsciiWorld world = generateBlob(rng);
            out.println("=== seed " + seed + " (connected=" + fullyConnected(world) + ") ===");
            try {
                replay(world, new Planner(world.buildNavmesh(), world.schematic, world.start).solve());
            } catch (Throwable t) {
                out.println(t.getMessage());
            }
            dump3D(out, world);
            out.println();
        }
        out.close();
    }

    // ---- minimize the remaining failure categories (cross-band hold, scaffold-diverted, validator seal-in) ----

    /**
     * How this schematic fails, normalized so a minimization step can check the failure is preserved:
     * the categorize() bucket if the solve throws, a position-stripped first line if the replay validator
     * rejects the plan, or null if it solves and replays clean (or is rejected at construction).
     */
    private static String failureSignature(Set<Long> s) {
        if (s.isEmpty()) return null;
        AsciiWorld world = toWorld(s, 12, 12, new BetterBlockPos(0, 1, 0));
        if (world.schematic.isEmpty()) return null;
        List<Planner.PlanStep> plan;
        try {
            plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
        } catch (Throwable t) {
            String cat = categorize(t.getClass().getSimpleName() + ": " + String.valueOf(t.getMessage()));
            return cat.startsWith("REJECT") ? null : cat;
        }
        try {
            replay(world, plan);
            return null;
        } catch (Throwable t) {
            return "VALIDATOR: " + firstLine(String.valueOf(t.getMessage())).replaceAll("BetterBlockPos\\{[^}]*\\}", "P");
        }
    }

    /** Delete the bottommost layer and shift everything down one, so the new bottom rests on the terrain again. */
    private static Set<Long> raiseFloor(Set<Long> s) {
        int minY = Integer.MAX_VALUE;
        for (long k : s) minY = Math.min(minY, BetterBlockPos.fromLong(k).y);
        Set<Long> raised = new HashSet<>();
        for (long k : s) {
            BetterBlockPos b = BetterBlockPos.fromLong(k);
            if (b.y != minY) raised.add(pos(b.x, b.y - 1, b.z));
        }
        return raised;
    }

    /** Greedy: keep any single-block removal (or floor raise) that preserves the exact failure signature. */
    private static Set<Long> minimizePreserving(Set<Long> orig, String signature) {
        Set<Long> s = new HashSet<>(orig);
        boolean changed = true;
        while (changed) {
            changed = false;
            Set<Long> raised = raiseFloor(s);
            if (!raised.isEmpty() && signature.equals(failureSignature(raised))) {
                s = raised;
                changed = true;
                continue;
            }
            for (Long block : new ArrayList<>(s)) {
                if (s.size() <= 1) break;
                Set<Long> trial = new HashSet<>(s);
                trial.remove(block);
                if (signature.equals(failureSignature(trial))) {
                    s = trial;
                    changed = true;
                }
            }
        }
        return s;
    }

    /** Aggressive: single-block + floor-raise to a fixpoint, then pair removals to escape local minima, repeat. */
    private static Set<Long> minimizeAggressive(Set<Long> orig, String signature) {
        Set<Long> s = minimizePreserving(orig, signature);
        boolean changed = true;
        while (changed) {
            changed = false;
            List<Long> blocks = new ArrayList<>(s);
            outer:
            for (int i = 0; i < blocks.size(); i++) {
                for (int j = i + 1; j < blocks.size(); j++) {
                    Set<Long> trial = new HashSet<>(s);
                    trial.remove(blocks.get(i));
                    trial.remove(blocks.get(j));
                    if (signature.equals(failureSignature(trial))) {
                        s = minimizePreserving(trial, signature);
                        changed = true;
                        break outer;
                    }
                }
            }
        }
        return s;
    }

    /** Predicate-based aggressive minimize: floor-raise + single + pair removals to a fixpoint, keeping fails.test true. */
    private static Set<Long> minPred(Set<Long> orig, java.util.function.Predicate<Set<Long>> fails) {
        Set<Long> s = new HashSet<>(orig);
        boolean changed = true;
        while (changed) {
            changed = false;
            Set<Long> raised = raiseFloor(s);
            if (!raised.isEmpty() && fails.test(raised)) { s = raised; changed = true; continue; }
            for (Long b : new ArrayList<>(s)) {
                if (s.size() <= 1) break;
                Set<Long> t = new HashSet<>(s);
                t.remove(b);
                if (fails.test(t)) { s = t; changed = true; }
            }
            if (changed) continue;
            List<Long> bl = new ArrayList<>(s);
            outer:
            for (int i = 0; i < bl.size(); i++) {
                for (int j = i + 1; j < bl.size(); j++) {
                    Set<Long> t = new HashSet<>(s);
                    t.remove(bl.get(i));
                    t.remove(bl.get(j));
                    if (fails.test(t)) { s = t; changed = true; break outer; }
                }
            }
        }
        return s;
    }

    @Test
    public void minimizeAboveRoof() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "aboveroof-out.txt"));
        java.util.function.Predicate<Set<Long>> fails = s -> {
            if (s.isEmpty()) return false;
            AsciiWorld w = toWorld(s, 12, 12, new BetterBlockPos(0, 1, 0));
            if (w.schematic.isEmpty()) return false;
            try {
                new Planner(w.buildNavmesh(), w.schematic, w.start).solve();
                return false;
            } catch (Throwable t) {
                return String.valueOf(t.getMessage()).contains("wholly above the reachable roof");
            }
        };
        Random rng = new Random(57845L * 6364136223846793005L + 1442695040888963407L);
        Set<Long> orig = schematicSet(generateBlob(rng));
        Set<Long> min = minPred(orig, fails);
        out.println("seed 57845  (" + orig.size() + " -> " + min.size() + " blocks)  connected=" + fullyConnected(toWorld(min, 12, 12, new BetterBlockPos(0, 1, 0))));
        AsciiWorld world = toWorld(min, 12, 12, new BetterBlockPos(0, 1, 0));
        try {
            new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
        } catch (Throwable t) {
            out.println("  " + t.getMessage().split("\n")[0]);
        }
        List<Long> sorted = new ArrayList<>(min);
        java.util.Collections.sort(sorted);
        for (long k : sorted) out.println("  " + BetterBlockPos.fromLong(k));
        dumpCropped(out, min);
        out.close();
    }

    @Test
    public void traceSealIn6559() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "trace6559-out.txt"));
        long[][] coords = {
                {3,3,7},{3,4,6},{3,4,7},{3,4,8},{4,1,8},{4,2,5},{4,2,6},{4,2,7},
                {4,4,5},{4,4,7},{4,4,8},{5,4,6},{5,4,7},{5,4,8}};
        Set<Long> s = new HashSet<>();
        for (long[] c : coords) s.add(pos((int) c[0], (int) c[1], (int) c[2]));
        AsciiWorld world = toWorld(s, 12, 12, new BetterBlockPos(0, 1, 0));
        dumpCropped(out, s);
        out.println();
        List<Planner.PlanStep> plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
        int i = 0;
        for (Planner.PlanStep step : plan) out.println((i++) + "  " + step.type + " " + step.pos);
        out.close();
    }

    @Test
    public void minimizeSealIns() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "sealin-out.txt"));
        long[] seeds = {1093, 6559, 14449, 57073, 85696};
        for (long seed : seeds) {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            Set<Long> orig = schematicSet(generateBlob(rng));
            String sig = failureSignature(orig);
            if (sig == null) { // the seal-in is fixed: this seed now solves and replays clean
                out.println("################ seed " + seed + "  NO LONGER FAILS (solves clean) ################");
                out.println();
                continue;
            }
            Set<Long> min = minimizeAggressive(orig, sig);
            out.println("################ seed " + seed + "  (" + orig.size() + " -> " + min.size() + " blocks) ################");
            AsciiWorld world = toWorld(min, 12, 12, new BetterBlockPos(0, 1, 0));
            try {
                replay(world, new Planner(world.buildNavmesh(), world.schematic, world.start).solve());
            } catch (Throwable t) {
                out.println("  " + t.getMessage().split("\n")[0]);
            }
            List<Long> sorted = new ArrayList<>(min);
            java.util.Collections.sort(sorted);
            for (long k : sorted) out.println("  " + BetterBlockPos.fromLong(k));
            dumpCropped(out, min);
            out.println();
        }
        out.close();
    }

    @Test
    public void minimizeRemainingFailures() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "minremaining-out.txt"));
        int SEEDS = 100000;
        java.util.Map<Long, String> found = new java.util.concurrent.ConcurrentHashMap<>();
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            AsciiWorld world;
            try {
                world = generateBlob(rng);
            } catch (RuntimeException e) {
                return;
            }
            if (world.schematic.isEmpty() || world.start == null) return;
            String sig = failureSignature(schematicSet(world));
            if (sig != null) found.put((long) seed, sig);
        });
        List<Long> seeds = new ArrayList<>(found.keySet());
        java.util.Collections.sort(seeds);
        out.println("failing seeds (" + seeds.size() + "):");
        for (long seed : seeds) out.println("  " + seed + "  " + found.get(seed));
        out.println();
        java.util.Map<Long, Set<Long>> minimized = new java.util.concurrent.ConcurrentHashMap<>();
        seeds.parallelStream().forEach(seed -> {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            minimized.put(seed, minimizePreserving(schematicSet(generateBlob(rng)), found.get(seed)));
        });
        for (long seed : seeds) {
            Set<Long> min = minimized.get(seed);
            out.println("################ seed " + seed + "  " + found.get(seed) + "  (minimized to " + min.size() + " blocks) ################");
            dumpCropped(out, min);
            out.println();
        }
        out.close();
    }

    @Test
    public void dumpChosenRepresentatives() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "minreps-out.txt"));
        long[] seeds = {78345, 49408, 6559};
        for (long seed : seeds) {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            Set<Long> orig = schematicSet(generateBlob(rng));
            String sig = failureSignature(orig);
            if (sig == null) {
                out.println("#### seed " + seed + " no longer fails ####");
                out.println();
                continue;
            }
            Set<Long> min = minimizePreserving(orig, sig);
            out.println("#### seed " + seed + "  " + sig + "  (" + min.size() + " blocks) ####");
            List<Long> sorted = new ArrayList<>(min);
            java.util.Collections.sort(sorted);
            for (long k : sorted) out.println("  " + BetterBlockPos.fromLong(k));
            dumpCropped(out, min);
            out.println();
        }
        out.close();
    }

    @Test
    public void minimizeConnectedNeedsScaffold() throws Exception {
        PrintStream out = new PrintStream(new java.io.FileOutputStream(DIR + "minscaffold-out.txt"));
        int SEEDS = 100000;
        List<Long> found = java.util.Collections.synchronizedList(new ArrayList<Long>());
        java.util.stream.IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            AsciiWorld world;
            try {
                world = generateBlob(rng);
            } catch (RuntimeException e) {
                return;
            }
            if (world.schematic.isEmpty() || world.start == null || !fullyConnected(world)) return;
            if (connectedAndNeedsScaffold(schematicSet(world))) found.add((long) seed);
        });
        java.util.Collections.sort(found);
        out.println("found " + found.size() + " fully-connected needs-scaffold blobs: " + found);
        out.println();
        int idx = 0;
        for (long seed : found) {
            Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
            Set<Long> orig = schematicSet(generateBlob(rng));
            Set<Long> min = minimize(orig);
            out.println("################ #" + (idx++) + "  seed " + seed + "  (orig " + orig.size() + " blocks -> minimized " + min.size() + ") ################");
            dumpCropped(out, min);
            out.println();
        }
        out.close();
    }
}
