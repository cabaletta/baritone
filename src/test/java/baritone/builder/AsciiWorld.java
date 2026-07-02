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

import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * A test world drawn as a vertical cross-section at z=0: rows top to bottom are decreasing Y, columns are X.
 * <ul>
 * <li>{@code '#'} pre-existing terrain (solid before the plan starts);
 * <li>{@code '.'} or {@code ' '} air;
 * <li>{@code '@'} the player's start (an air cell, standable once terrain is built);
 * <li>{@code 'A'}-{@code 'Z'} a schematic block. Letters may repeat for anonymous blocks (conventionally {@code 'X'});
 * a letter used exactly once can be looked up by {@link #pos} so assertions never mention coordinates.
 * </ul>
 */
final class AsciiWorld {

    final List<BetterBlockPos> terrain = new ArrayList<>();
    final Set<BetterBlockPos> schematic = new LinkedHashSet<>();
    BetterBlockPos start;
    private final Map<Character, List<BetterBlockPos>> letters = new HashMap<>();
    private final Map<Long, Character> letterByPos = new HashMap<>();

    static AsciiWorld parse(String... rows) {
        AsciiWorld world = new AsciiWorld();
        for (int r = 0; r < rows.length; r++) {
            int y = rows.length - 1 - r;
            for (int x = 0; x < rows[r].length(); x++) {
                char c = rows[r].charAt(x);
                BetterBlockPos pos = new BetterBlockPos(x, y, 0);
                if (c == '#') {
                    world.terrain.add(pos);
                } else if (c == '@') {
                    if (world.start != null) {
                        throw new IllegalArgumentException("two player starts");
                    }
                    world.start = pos;
                } else if (c >= 'A' && c <= 'Z') {
                    world.schematic.add(pos);
                    world.letters.computeIfAbsent(c, k -> new ArrayList<>()).add(pos);
                    world.letterByPos.put(pos.toLong(), c);
                } else if (c != '.' && c != ' ') {
                    throw new IllegalArgumentException("unknown map char '" + c + "'");
                }
            }
        }
        return world;
    }

    /** A fresh navmesh with only the terrain built - call again for an independent replay copy. */
    Navmesh buildNavmesh() {
        Navmesh nav = new Navmesh(32, 32, 32);
        for (BetterBlockPos t : terrain) {
            nav.testOnlyManualPlace(t);
        }
        return nav;
    }

    /** The letter drawn at a schematic position. */
    char letterAt(BetterBlockPos pos) {
        Character c = letterByPos.get(pos.toLong());
        if (c == null) {
            throw new IllegalArgumentException("no schematic block drawn at " + pos);
        }
        return c;
    }

    /** The position of a letter that appears exactly once. */
    BetterBlockPos pos(char letter) {
        List<BetterBlockPos> at = letters.get(letter);
        if (at == null || at.size() != 1) {
            throw new IllegalArgumentException("'" + letter + "' appears " + (at == null ? 0 : at.size()) + " times, need exactly 1");
        }
        return at.get(0);
    }
}
