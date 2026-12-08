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

package baritone.cache;

import net.minecraft.SharedConstants;
import net.minecraft.core.BlockPos;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.server.Bootstrap;
import net.minecraft.tags.BlockTags;
import net.minecraft.util.valueproviders.UniformInt;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.dimension.DimensionType;
import org.junit.BeforeClass;
import org.junit.Test;

import java.util.ArrayList;
import java.util.BitSet;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.OptionalLong;

import static org.junit.Assert.assertEquals;

public class CachedChunkSpecialBlocksTest {

    @BeforeClass
    public static void bootstrap() {
        SharedConstants.tryDetectVersion();
        Bootstrap.bootStrap();
    }

    // the overworld dimension type: minY = -64, so block y and index y differ
    private static DimensionType overworld() {
        return new DimensionType(
                OptionalLong.empty(),
                true,
                false,
                false,
                true,
                1.0,
                true,
                false,
                -64,
                384,
                384,
                BlockTags.INFINIBURN_OVERWORLD,
                ResourceLocation.withDefaultNamespace("overworld"),
                0.0f,
                new DimensionType.MonsterSettings(false, false, UniformInt.of(0, 7), 0)
        );
    }

    private static CachedChunk chunk(DimensionType dimension, Map<String, List<BlockPos>> specials, BitSet data) {
        BlockState[] overview = new BlockState[256];
        for (int i = 0; i < overview.length; i++) {
            overview[i] = Blocks.AIR.defaultBlockState();
        }
        return new CachedChunk(0, 0, dimension.height(), dimension.minY(), data, overview, specials, 0L);
    }

    @Test
    public void specialBlocksAreFoundAtTheirWorldPosition() {
        DimensionType dimension = overworld();
        BlockPos chest = new BlockPos(3, 60, 7); // absolute, as ChunkPacker stores it
        Map<String, List<BlockPos>> specials = new HashMap<>();
        specials.put("minecraft:chest", new ArrayList<>(List.of(chest)));

        CachedChunk chunk = chunk(dimension, specials, new BitSet(CachedChunk.size(dimension.height())));

        // CachedRegion#getBlock converts world y to a chunk-local y before asking the chunk
        int localY = chest.getY() - dimension.minY();
        assertEquals(Blocks.CHEST.defaultBlockState(), chunk.getBlock(chest.getX(), localY, chest.getZ(), dimension));
        // and the world position it reports back must not be shifted
        assertEquals(List.of(chest), chunk.getAbsoluteBlocks("minecraft:chest"));
    }

    @Test
    public void solidBlocksNearTheWorldBottomAreTreatedAsBedrock() {
        DimensionType dimension = overworld();
        BitSet data = new BitSet(CachedChunk.size(dimension.height()));
        // a solid block at world y = -60 (local 4) with a higher solid block in the same column,
        // so the height map does not short-circuit the lookup with the overview
        for (int y : new int[]{4, 10}) {
            int index = CachedChunk.getPositionIndex(0, y, 0);
            data.set(index);
            data.set(index + 1);
        }

        CachedChunk chunk = chunk(dimension, new HashMap<>(), data);

        // y = 4 is below the height map top, so this goes through the solid-block fallback
        assertEquals(Blocks.OBSIDIAN.defaultBlockState(), chunk.getBlock(0, 4, 0, dimension));
    }
}
