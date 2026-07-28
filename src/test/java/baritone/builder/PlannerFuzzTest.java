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

import java.io.FileWriter;
import java.io.IOException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Random;
import java.util.Set;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.IntFunction;
import java.util.stream.IntStream;

import static org.junit.Assert.assertTrue;
import static org.junit.Assert.fail;

/**
 * Property fuzzer for the v0 {@link Planner}: generate many random worlds, solve each, and re-derive the plan's
 * legality from physics with the shared {@link PlanValidator}. The property is the same one {@link PlannerTest} pins
 * per case, asserted here across a whole population: every generated world either solves into a plan that replays
 * clean, or is refused up front with an {@link IllegalArgumentException} for being out of v0 scope (a slice that does
 * not rest on the terrain, more than one bottommost slice, or an overlap with the terrain). Any other outcome - an
 * {@link IllegalStateException} (a deadlock, an unreachable-without-scaffold strand, a violated internal invariant),
 * a plan the validator rejects, or an unplaced block - is a bug and fails the run with the seed and a dump so it
 * reproduces directly (paste the seed into the matching generator).
 * <p>
 * Several shapes, because they stress different machinery. The <b>2D cross-section</b> is one block deep, so a pending
 * block's stance airspace has no lateral detour: the no-forced-3-split guarantee (PLAN Guarantee 1) is exercised on
 * essentially every non-trivial seed, where in 3D the player could sidestep. The <b>3D</b> shapes produce enclosure,
 * hence the peel order (an enclosing wall must wait for the interior it wraps) and its escape hatches (scaffold pillars
 * to danglers, return maneuvers, reunion openness): closed-ring <b>courtyards</b>, free-form <b>blobs</b>, and taller,
 * wider <b>broad blobs</b> that also grow DOWN off high cells - the last is the deepest nested-roof stressor and is what
 * first surfaced the return-plane seal-ins ({@link PlannerTest#returnDescendsOntoAJumpPlaceWorkWhoseOwnPlaneIsSealed()}).
 * <p>
 * Seed count is {@code -DplannerFuzzSeeds=N} (default {@value #DEFAULT_SEEDS} per shape, a few seconds each); crank it
 * up to sweep harder. Seeds are independent, so each driver fans out over all cores.
 * <p>
 * On a failure the world is {@link #minimize(Set) minimized} - blocks (and whole bottom layers) are greedily dropped
 * for as long as ANY failure remains, deliberately NOT holding the failure type fixed - so the report carries a tiny
 * reproducer, usually a handful of blocks, instead of the raw 40-block generator output.
 */
public class PlannerFuzzTest {

    private static final int DEFAULT_SEEDS = 20_000;
    private static final int SEEDS = Integer.getInteger("plannerFuzzSeeds", DEFAULT_SEEDS);
    // Fail fast: the first minimized failure in ANY shape stops every shard of every shape at once, so a long sweep
    // reports the instant it finds a bug instead of grinding all four shapes to completion. -DfuzzFailureFile=<path>
    // additionally dumps that reproducer to a file, so it survives the test runner's console truncation.
    private static final AtomicBoolean STOP = new AtomicBoolean();
    private static final AtomicReference<String> FIRST_FAILURE = new AtomicReference<>();

    @Test
    public void fuzz2DCrossSection() {
        run("2D cross-section", PlannerFuzzTest::generate2D);
    }

    @Test
    public void fuzzScatteredTowers() {
        run("scattered towers", PlannerFuzzTest::generateTowers);
    }

    @Test
    public void fuzz3DCourtyards() {
        run("3D courtyard", PlannerFuzzTest::generate3DCourtyard);
    }

    @Test
    public void fuzz3DBlobs() {
        run("3D blob", PlannerFuzzTest::generate3DBlob);
    }

    @Test
    public void fuzzBroaderBlobs() {
        run("broad 3D blob", PlannerFuzzTest::generateBroadBlob);
    }

    // ---- driver ----

    private static void run(String shape, IntFunction<AsciiWorld> generator) {
        if (STOP.get()) { // an earlier shape already failed: don't grind this one's millions, report and bail
            fail("fuzz already failed in another shape:\n\n" + FIRST_FAILURE.get());
        }
        AtomicInteger solved = new AtomicInteger();
        IntStream.range(0, SEEDS).parallel().forEach(seed -> {
            if (STOP.get()) {
                return; // some shard already found the first failure - short-circuit the rest
            }
            AsciiWorld world;
            try {
                world = generator.apply(seed);
            } catch (RuntimeException generationQuirk) {
                return;
            }
            if (world == null || world.schematic.isEmpty() || world.start == null) {
                return;
            }
            if (failureText(schematicSet(world)) == null) { // solves and replays clean, or is refused out of scope
                solved.incrementAndGet();
                return;
            }
            if (STOP.compareAndSet(false, true)) { // first failure anywhere wins: minimize it, record it, halt everything
                Set<Long> minimal = minimize(schematicSet(world));
                String report = "[" + shape + " seed " + seed + " -> minimized " + schematicSet(world).size()
                        + " to " + minimal.size() + " block(s)] " + failureText(minimal) + "\n" + dump(worldOf(minimal));
                FIRST_FAILURE.set(report);
                String file = System.getProperty("fuzzFailureFile");
                if (file != null) {
                    try (FileWriter w = new FileWriter(file)) {
                        w.write(report);
                    } catch (IOException ignored) {
                    }
                }
            }
        });
        if (STOP.get()) {
            fail("fuzz failure (fail-fast, " + shape + " running):\n\n" + FIRST_FAILURE.get());
        }
        // a generator that refused (or degenerated) everything would pass vacuously - guard against that.
        assertTrue(shape + " produced no clean worlds in " + SEEDS + " seeds - generator broken?", solved.get() > SEEDS / 100);
    }

    /**
     * Greedily shrink a failing world: drop whole bottom layers, then single blocks, keeping any move that leaves the
     * world STILL failing - by ANY failure, not the original one (a smaller world may deadlock where the bigger one
     * sealed in; either is a reproducer). Loops to a fixpoint where no single removal keeps it failing.
     */
    static Set<Long> minimize(Set<Long> original) {
        Set<Long> s = new HashSet<>(original);
        boolean changed = true;
        while (changed) {
            changed = false;
            Set<Long> raised = raiseFloor(s);
            if (!raised.isEmpty() && fails(raised)) {
                s = raised;
                changed = true;
                continue;
            }
            for (Long block : new ArrayList<>(s)) {
                if (s.size() <= 1) {
                    break;
                }
                Set<Long> trial = new HashSet<>(s);
                trial.remove(block);
                if (fails(trial)) {
                    s = trial;
                    changed = true;
                }
            }
        }
        return s;
    }

    /** True iff this block set violates the property. Empty, a clean solve+replay, or an out-of-scope refusal are not failures. */
    private static boolean fails(Set<Long> blocks) {
        return failureText(blocks) != null;
    }

    /** The failure message if {@code blocks} violates the property (solve threw a non-{@link IllegalArgumentException}, or the plan failed to validate), else null. */
    private static String failureText(Set<Long> blocks) {
        if (blocks.isEmpty()) {
            return null;
        }
        AsciiWorld world = worldOf(blocks);
        if (world.schematic.isEmpty() || world.start == null) {
            return null;
        }
        List<Planner.PlanStep> plan;
        try {
            plan = new Planner(world.buildNavmesh(), world.schematic, world.start).solve();
        } catch (IllegalArgumentException outOfScope) {
            return null;
        } catch (Throwable bug) {
            return "solve threw: " + firstLine(bug);
        }
        try {
            PlanValidator.validate(world, plan);
        } catch (Throwable bug) {
            return "production validator rejected: " + firstLine(bug);
        }
        try {
            long seed = blocks.hashCode();
            List<Planner.PlanStep> arbitrary = Planner.testOnlyBlackBoxStrategy(
                    world.buildNavmesh(), world.schematic, world.start, seed).solve();
            PlanValidator.validateWithoutTrace(world, arbitrary);
            return null;
        } catch (Throwable bug) {
            return "black-box strategy failed: " + firstLine(bug);
        }
    }

    /** Delete the bottommost layer and sink everything one level, so the new bottom rests on the terrain again. */
    private static Set<Long> raiseFloor(Set<Long> blocks) {
        int minY = Integer.MAX_VALUE;
        for (long k : blocks) {
            minY = Math.min(minY, BetterBlockPos.fromLong(k).y);
        }
        Set<Long> raised = new HashSet<>();
        for (long k : blocks) {
            BetterBlockPos b = BetterBlockPos.fromLong(k);
            if (b.y != minY) {
                raised.add(new BetterBlockPos(b.x, b.y - 1, b.z).toLong());
            }
        }
        return raised;
    }

    private static Set<Long> schematicSet(AsciiWorld world) {
        Set<Long> s = new HashSet<>();
        for (BetterBlockPos block : world.schematic) {
            s.add(block.toLong());
        }
        return s;
    }

    private static String firstLine(Throwable t) {
        String msg = t.getClass().getSimpleName() + ": " + t.getMessage();
        int nl = msg.indexOf('\n');
        return nl < 0 ? msg : msg.substring(0, nl);
    }

    /** Level-by-level top-down dump (y high to low); '@' start, 'X' schematic, '.' air. Reproduces any seed's world. */
    private static String dump(AsciiWorld world) {
        int maxY = 1, gw = 0, gd = 0;
        for (BetterBlockPos b : world.schematic) {
            maxY = Math.max(maxY, b.y);
            gw = Math.max(gw, b.x + 2);
            gd = Math.max(gd, b.z + 2);
        }
        Set<Long> schem = new HashSet<>();
        for (BetterBlockPos b : world.schematic) {
            schem.add(b.toLong());
        }
        StringBuilder sb = new StringBuilder();
        for (int y = maxY; y >= 1; y--) {
            sb.append("  --- y=").append(y).append(" ---\n");
            for (int z = 0; z < gd; z++) {
                sb.append("  ");
                for (int x = 0; x < gw; x++) {
                    if (world.start != null && world.start.x == x && world.start.y == y && world.start.z == z) {
                        sb.append('@');
                    } else {
                        sb.append(schem.contains(new BetterBlockPos(x, y, z).toLong()) ? 'X' : '.');
                    }
                }
                sb.append('\n');
            }
        }
        return sb.toString();
    }

    // ---- generators (each a pure function of its seed, so a failure reproduces from the seed alone) ----

    /**
     * A one-deep (z=0) cross-section grown upward: a contiguous ground run at y=1, then blocks added one at a time in
     * the plus-dilated footprint above an existing block (dy 1..2, dx -1..1), giving towers, overhangs and gaps. The
     * player starts on the first open ground column. Because it is one deep, most seeds force a 3-split decision.
     */
    /**
     * Scattered towers: the shape family hostile to the descent invariant's machinery specifically. A shared floor
     * strip carries several thin towers of staggered heights - some with shoulder columns (down-beside stances,
     * walkable ascents that a later tip placement can sever into a 2-step), some bare (jump-climbed, born-severed
     * perches) - so plans are dominated by deferred splitter tips, forced-phase ordering, severance re-bases, and
     * highest-first returns with reunion landings at exact-equality seams. Everything rests on the one floor slice.
     */
    private static AsciiWorld generateTowers(int seed) {
        Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
        int w = 8 + rng.nextInt(12);
        Set<Long> s = new HashSet<>();
        for (int x = 0; x < w - 1; x++) {
            s.add(xy(x, 1)); // the shared floor strip; '@' takes the last column
        }
        int towers = 2 + rng.nextInt(5);
        for (int t = 0; t < towers; t++) {
            int x = rng.nextInt(w - 1);
            int h = 2 + rng.nextInt(9);
            for (int y = 2; y <= h; y++) {
                s.add(xy(x, y));
            }
            if (rng.nextInt(3) > 0) { // shoulder: a neighbour column 1-2 short of the tower, when it fits
                int sx = x + (rng.nextBoolean() ? 1 : -1);
                if (sx >= 0 && sx < w - 1) {
                    int sh = Math.max(2, h - 1 - rng.nextInt(2));
                    for (int y = 2; y <= sh; y++) {
                        s.add(xy(sx, y));
                    }
                }
            }
        }
        int maxY = 1;
        for (long cell : s) {
            maxY = Math.max(maxY, uy(cell));
        }
        String[] rows = new String[maxY + 1];
        for (int y = maxY; y >= 1; y--) {
            StringBuilder row = new StringBuilder();
            for (int x = 0; x < w; x++) {
                row.append(y == 1 && x == w - 1 ? '@' : s.contains(xy(x, y)) ? 'X' : '.');
            }
            rows[maxY - y] = row.toString();
        }
        StringBuilder terrain = new StringBuilder();
        for (int x = 0; x < w; x++) {
            terrain.append('#');
        }
        rows[maxY] = terrain.toString();
        return AsciiWorld.parse(rows);
    }

    private static AsciiWorld generate2D(int seed) {
        Random rng = new Random(seed);
        int w = 3 + rng.nextInt(6);
        int target = 2 + rng.nextInt(14);
        int maxHeight = 3 + rng.nextInt(5);
        Set<Long> s = new HashSet<>();
        int baseLen = 1 + rng.nextInt(Math.min(4, w - 1));
        int baseX0 = rng.nextInt(w - baseLen + 1);
        for (int x = baseX0; x < baseX0 + baseLen; x++) {
            s.add(xy(x, 1));
        }
        int guard = 0;
        while (s.size() < target && guard++ < 4000) {
            List<int[]> candidates = new ArrayList<>();
            for (long cell : s) {
                int cx = ux(cell), cy = uy(cell);
                for (int dy = 1; dy <= 2; dy++) {
                    for (int dx = -1; dx <= 1; dx++) {
                        int nx = cx + dx, ny = cy + dy;
                        if (nx < 0 || nx >= w || ny < 2 || ny > maxHeight || s.contains(xy(nx, ny))) {
                            continue;
                        }
                        candidates.add(new int[]{nx, ny});
                    }
                }
            }
            if (candidates.isEmpty()) {
                break;
            }
            int[] pick = candidates.get(rng.nextInt(candidates.size()));
            s.add(xy(pick[0], pick[1]));
        }
        int px = -1;
        for (int x = 0; x < w; x++) {
            if (!s.contains(xy(x, 1))) {
                px = x;
                break;
            }
        }
        if (px < 0) {
            return null; // the base fills the whole width: nowhere flat to stand
        }
        int maxY = 1;
        for (long cell : s) {
            maxY = Math.max(maxY, uy(cell));
        }
        String[] rows = new String[maxY + 1];
        for (int y = maxY; y >= 1; y--) {
            StringBuilder row = new StringBuilder();
            for (int x = 0; x < w; x++) {
                row.append(y == 1 && x == px ? '@' : s.contains(xy(x, y)) ? 'X' : '.');
            }
            rows[maxY - y] = row.toString();
        }
        StringBuilder terrain = new StringBuilder();
        for (int x = 0; x < w; x++) {
            terrain.append('#');
        }
        rows[maxY] = terrain.toString();
        return AsciiWorld.parse(rows);
    }

    /**
     * A closed-ring courtyard: a full floor at y=1, a perimeter wall of random height, and a few interior features -
     * solid towers that strand the player, or single-block fountains over a one-gap that need a scaffold. Everything
     * gates down to the one floor slice and the ring encloses the interior, so the peel order must drain the interior
     * (and pillar to any fountain) before the wall closes over it. The player starts outside on the margin.
     */
    private static AsciiWorld generate3DCourtyard(int seed) {
        Random rng = new Random(seed * 2862933555777941757L + 3037000493L);
        int w = 5 + rng.nextInt(4), d = 5 + rng.nextInt(4);
        int ox = 2, oz = 2, gw = w + 4, gd = d + 4;
        int wallH = 1 + rng.nextInt(3);
        Set<Long> s = new HashSet<>();
        for (int x = ox; x < ox + w; x++) {
            for (int z = oz; z < oz + d; z++) {
                s.add(new BetterBlockPos(x, 1, z).toLong());
            }
        }
        for (int y = 2; y <= 1 + wallH; y++) {
            for (int x = ox; x < ox + w; x++) {
                for (int z = oz; z < oz + d; z++) {
                    if (x == ox || x == ox + w - 1 || z == oz || z == oz + d - 1) {
                        s.add(new BetterBlockPos(x, y, z).toLong());
                    }
                }
            }
        }
        int features = 1 + rng.nextInt(3);
        for (int f = 0; f < features; f++) {
            int fx = ox + 1 + rng.nextInt(w - 2), fz = oz + 1 + rng.nextInt(d - 2);
            if (rng.nextInt(3) == 0) {
                s.add(new BetterBlockPos(fx, 3, fz).toLong()); // fountain over a 1-gap (gated on the floor two below)
            } else {
                int fh = 1 + rng.nextInt(wallH + 2);
                for (int y = 2; y <= 1 + fh; y++) {
                    s.add(new BetterBlockPos(fx, y, fz).toLong());
                }
            }
        }
        return toWorld(s, gw, gd);
    }

    /**
     * A free-form blob: a small ground slab, then blocks grown either supported (one/two levels up in the plus box of
     * an existing block) or cantilevered (sideways off a block at height). This is the general 3D shape - plates,
     * overhangs, accidental pockets, danglers, and incidental enclosure - and is what surfaced the deadlock, seal-in
     * and stranded-pillar bugs the regression cases pin.
     */
    private static AsciiWorld generate3DBlob(int seed) {
        Random rng = new Random(seed * 6364136223846793005L + 1442695040888963407L);
        int maxH = 7;
        Set<Long> s = new HashSet<>();
        List<int[]> cells = new ArrayList<>();
        int bx0 = 2 + rng.nextInt(4), bz0 = 2 + rng.nextInt(4);
        int bw = 1 + rng.nextInt(4), bd = 1 + rng.nextInt(4);
        for (int x = bx0; x < Math.min(bx0 + bw, 11); x++) {
            for (int z = bz0; z < Math.min(bz0 + bd, 11); z++) {
                if (s.add(new BetterBlockPos(x, 1, z).toLong())) {
                    cells.add(new int[]{x, 1, z});
                }
            }
        }
        int target = 8 + rng.nextInt(45);
        int[][] plus = {{0, 0}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}};
        int guard = 0;
        while (s.size() < target && guard++ < 3000) {
            int[] base = cells.get(rng.nextInt(cells.size()));
            int nx, ny, nz;
            if (rng.nextInt(10) < 7) { // supported: the base cell lands in the new cell's gate box below
                int[] off = plus[rng.nextInt(plus.length)];
                nx = base[0] + off[0];
                nz = base[2] + off[1];
                ny = base[1] + 1 + rng.nextInt(2);
            } else { // cantilever: extend the base cell's slice sideways at the same level
                if (base[1] < 2) {
                    continue;
                }
                int[] off = plus[1 + rng.nextInt(4)];
                nx = base[0] + off[0];
                nz = base[2] + off[1];
                ny = base[1];
            }
            if (nx < 1 || nx > 10 || nz < 1 || nz > 10 || ny < 2 || ny > maxH) {
                continue;
            }
            if (s.add(new BetterBlockPos(nx, ny, nz).toLong())) {
                cells.add(new int[]{nx, ny, nz});
            }
        }
        return toWorld(s, 12, 12);
    }

    /**
     * Like {@link #generate3DBlob} but taller and wider, and with a third growth mode that grows DOWN off an existing
     * high cell - so the same column carries work at several heights and roofs nest over lower roofs. That nesting is
     * what strands returns above the launch roof and seals the (y,y+1) plane of jump-place works: this is the shape
     * that surfaced the seal-in return cases the {@code returnDescendsOnto...}/{@code returnToAWorkAboveTheRoof...}
     * regression tests pin. (Kept byte-for-byte from the finder so its seeds still reproduce those worlds.)
     */
    private static AsciiWorld generateBroadBlob(int seed) {
        Random rng = new Random(seed * 7046029254386353131L + 0x9E3779B97F4A7C15L);
        int gw = 16;
        int gd = 16;
        int maxH = 11;
        Set<Long> s = new HashSet<>();
        List<int[]> cells = new ArrayList<>();
        int bx0 = 3 + rng.nextInt(6), bz0 = 3 + rng.nextInt(6);
        int bw = 1 + rng.nextInt(5), bd = 1 + rng.nextInt(5);
        for (int x = bx0; x < Math.min(bx0 + bw, gw - 3); x++) {
            for (int z = bz0; z < Math.min(bz0 + bd, gd - 3); z++) {
                add(s, cells, x, 1, z);
            }
        }
        int target = 12 + rng.nextInt(85);
        int[][] plus = {{0, 0}, {1, 0}, {-1, 0}, {0, 1}, {0, -1}};
        int[][] cardinals = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};
        int guard = 0;
        while (s.size() < target && guard++ < 8000) {
            int[] base = cells.get(rng.nextInt(cells.size()));
            int nx, ny, nz;
            int mode = rng.nextInt(12);
            if (mode < 6) { // supported: one or two levels up in the base cell's plus box
                int[] off = plus[rng.nextInt(plus.length)];
                nx = base[0] + off[0];
                nz = base[2] + off[1];
                ny = base[1] + 1 + rng.nextInt(2);
            } else if (mode < 10) { // cantilever: sideways at the same level
                if (base[1] < 2) {
                    continue;
                }
                int[] off = cardinals[rng.nextInt(cardinals.length)];
                nx = base[0] + off[0];
                nz = base[2] + off[1];
                ny = base[1];
            } else { // descend: sideways one level DOWN off a high cell (the nested-roof maker)
                if (base[1] < 3) {
                    continue;
                }
                int[] off = cardinals[rng.nextInt(cardinals.length)];
                nx = base[0] + off[0];
                nz = base[2] + off[1];
                ny = base[1] - 1;
            }
            if (nx < 1 || nx >= gw - 1 || nz < 1 || nz >= gd - 1 || ny < 1 || ny > maxH) {
                continue;
            }
            add(s, cells, nx, ny, nz);
        }
        return toWorld(s, gw, gd);
    }

    private static void add(Set<Long> s, List<int[]> cells, int x, int y, int z) {
        if (s.add(new BetterBlockPos(x, y, z).toLong())) {
            cells.add(new int[]{x, y, z});
        }
    }

    // ---- world assembly ----

    /**
     * Rebuild a world from a bare block set (for the minimizer and the unified pass/fail check). Grid is sized to the
     * blocks plus a generous margin - more open ground than any generator leaves, so the reconstruction can never
     * introduce a margin-driven failure the generator's own grid didn't have.
     */
    private static AsciiWorld worldOf(Set<Long> blocks) {
        int gw = 6, gd = 6;
        for (long k : blocks) {
            BetterBlockPos b = BetterBlockPos.fromLong(k);
            gw = Math.max(gw, b.x + 4);
            gd = Math.max(gd, b.z + 4);
        }
        return toWorld(blocks, gw, gd);
    }

    /** Level 0 terrain over the whole grid, levels 1.. from the schematic set, the player at the (0,1,0) margin. */
    private static AsciiWorld toWorld(Set<Long> schematic, int gw, int gd) {
        int maxY = 1;
        for (long k : schematic) {
            maxY = Math.max(maxY, BetterBlockPos.fromLong(k).y);
        }
        String[][] levels = new String[maxY + 1][];
        for (int y = 0; y <= maxY; y++) {
            String[] level = new String[gd];
            for (int z = 0; z < gd; z++) {
                StringBuilder row = new StringBuilder();
                for (int x = 0; x < gw; x++) {
                    if (y == 0) {
                        row.append('#');
                    } else if (x == 0 && y == 1 && z == 0) {
                        row.append('@');
                    } else {
                        row.append(schematic.contains(new BetterBlockPos(x, y, z).toLong()) ? 'X' : '.');
                    }
                }
                level[z] = row.toString();
            }
            levels[y] = level;
        }
        return AsciiWorld.parseLevels(levels);
    }

    private static long xy(int x, int y) {
        return ((long) (x + 512) << 20) | (y & 0xfffff);
    }

    private static int ux(long key) {
        return (int) (key >> 20) - 512;
    }

    private static int uy(long key) {
        return (int) (key & 0xfffff);
    }
}
