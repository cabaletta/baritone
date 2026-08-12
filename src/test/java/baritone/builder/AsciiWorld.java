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

import java.util.*;

/**
 * A test world drawn on an implicit, solid buildplate at y=0. A cross-section's rows run top to bottom from decreasing
 * Y through y=1, and a 3D world's levels likewise run top to bottom with the last supplied level at y=1; columns are
 * X and plan-view rows are Z.
 * <ul>
 * <li>{@code '.'} or {@code ' '} air;
 * <li>{@code '@'} the player's start (an air cell, standable once terrain is built);
 * <li>{@code 'A'}-{@code 'Z'} a schematic block. Letters may repeat for anonymous blocks (conventionally {@code 'X'});
 * a letter used exactly once can be looked up by {@link #pos} so assertions never mention coordinates.
 * </ul>
 */
final class AsciiWorld {

    final List<BetterBlockPos> terrain = new ArrayList<>();
    final Set<BetterBlockPos> schematic = new LinkedHashSet<>();
    int schematicMinX = Integer.MAX_VALUE, schematicMaxX = Integer.MIN_VALUE, schematicMinZ = Integer.MAX_VALUE, schematicMaxZ = Integer.MIN_VALUE;
    BetterBlockPos start;
    private final Map<Character, List<BetterBlockPos>> letters = new HashMap<>();
    private final Map<Long, Character> letterByPos = new HashMap<>();

    static AsciiWorld parse(String... rows) {
        AsciiWorld world = new AsciiWorld();
        for (int r = 0; r < rows.length; r++) {
            int y = rows.length - r;
            for (int x = 0; x < rows[r].length(); x++) {
                world.consume(rows[r].charAt(x), new BetterBlockPos(x, y, 0));
            }
        }
        world.requireStart();
        world.addBuildplate(maxWidth(rows), 1);
        return world;
    }

    /**
     * A fully 3D test world drawn as stacked plan views, for shapes a cross-section cannot express - genuine
     * enclosure needs a ring. Each level is a grid of rows-of-z by columns-of-x at one Y; levels are given top to
     * bottom, the last at y=1. Same characters as {@link #parse}.
     */
    static AsciiWorld parseLevels(String[]... levels) {
        AsciiWorld world = new AsciiWorld();
        for (int level = 0; level < levels.length; level++) {
            int y = levels.length - level;
            for (int z = 0; z < levels[level].length; z++) {
                for (int x = 0; x < levels[level][z].length(); x++) {
                    world.consume(levels[level][z].charAt(x), new BetterBlockPos(x, y, z));
                }
            }
        }
        int width = 0;
        int depth = 0;
        for (String[] level : levels) {
            width = Math.max(width, maxWidth(level));
            depth = Math.max(depth, level.length);
        }
        world.requireStart();
        world.addBuildplate(width, depth);
        return world;
    }

    private static int maxWidth(String[] rows) {
        int width = 0;
        for (String row : rows) {
            width = Math.max(width, row.length());
        }
        return width;
    }

    private void addBuildplate(int width, int depth) {
        for (int z = 0; z < depth; z++) {
            for (int x = 0; x < width; x++) {
                terrain.add(new BetterBlockPos(x, 0, z));
            }
        }
    }

    private void requireStart() {
        if (start == null) {
            throw new IllegalArgumentException("missing player start '@'");
        }
    }

    private void consume(char c, BetterBlockPos pos) {
        if (c == '#') {
            throw new IllegalArgumentException("'#' is implicit: AsciiWorld always supplies a solid buildplate at y=0");
        } else if (c == '@') {
            if (start != null) {
                throw new IllegalArgumentException("two player starts");
            }
            start = pos;
        } else if (c >= 'A' && c <= 'Z') {
            schematic.add(pos);
            schematicMinX = Math.min(schematicMinX, pos.x);
            schematicMaxX = Math.max(schematicMaxX, pos.x);
            schematicMinZ = Math.min(schematicMinZ, pos.z);
            schematicMaxZ = Math.max(schematicMaxZ, pos.z);
            letters.computeIfAbsent(c, k -> new ArrayList<>()).add(pos);
            letterByPos.put(pos.toLong(), c);
        } else if (c != '.' && c != ' ') {
            throw new IllegalArgumentException("unknown map char '" + c + "'");
        }
    }

    /**
     * A fresh navmesh with only the terrain built - call again for an independent replay copy.
     */
    Navmesh buildNavmesh() {
        int maxX = 0, maxY = 0, maxZ = 0;
        for (BetterBlockPos t : terrain) {
            maxX = Math.max(maxX, t.x);
            maxY = Math.max(maxY, t.y);
            maxZ = Math.max(maxZ, t.z);
        }
        for (BetterBlockPos s : schematic) {
            maxX = Math.max(maxX, s.x);
            maxY = Math.max(maxY, s.y);
            maxZ = Math.max(maxZ, s.z);
        }
        Navmesh nav = new Navmesh(maxX + 1, maxY + 1, maxZ + 1);
        for (BetterBlockPos t : terrain) {
            nav.testOnlyManualPlace(t);
        }
        return nav;
    }

    /**
     * The letter drawn at a schematic position.
     */
    char letterAt(BetterBlockPos pos) {
        Character c = letterByPos.get(pos.toLong());
        if (c == null) {
            throw new IllegalArgumentException("no schematic block drawn at " + pos);
        }
        return c;
    }

    /**
     * The position of a letter that appears exactly once.
     */
    BetterBlockPos pos(char letter) {
        List<BetterBlockPos> at = letters.get(letter);
        if (at == null || at.size() != 1) {
            throw new IllegalArgumentException("'" + letter + "' appears " + (at == null ? 0 : at.size()) + " times, need exactly 1");
        }
        return at.get(0);
    }

    /**
     * A copy with every '{@code from}' cell redrawn as '{@code to}': a letter to relabel (merging into a letter
     * already in use is fine - that is how a grouping is loosened), or '.' to delete those blocks outright. This
     * world is untouched. The buildplate carries over verbatim rather than being re-derived, so the ground and
     * the navmesh bounds stay identical across variants even when the replaced letter held an extreme column.
     */
    AsciiWorld replace(char from, char to) {
        if (!letters.containsKey(from)) {
            throw new IllegalArgumentException("no '" + from + "' drawn in this world");
        }
        if (to != '.' && (to < 'A' || to > 'Z')) {
            throw new IllegalArgumentException("replacement must be 'A'..'Z' or '.', got '" + to + "'");
        }
        AsciiWorld copy = new AsciiWorld();
        copy.start = start;
        for (BetterBlockPos pos : schematic) {
            char c = letterByPos.get(pos.toLong());
            if (c == from) {
                if (to == '.') {
                    continue;
                }
                c = to;
            }
            copy.consume(c, pos);
        }
        copy.terrain.addAll(terrain);
        return copy;
    }
}
