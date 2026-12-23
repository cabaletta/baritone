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

import baritone.api.cache.ICachedWorld;
import baritone.api.cache.IWorldScanner;
import baritone.api.utils.BetterBlockPos;
import baritone.api.utils.BlockOptionalMeta;
import baritone.api.utils.BlockOptionalMetaLookup;
import baritone.api.utils.IPlayerContext;
import baritone.utils.accessor.IPalettedContainer;
import net.minecraft.core.BlockPos;
import net.minecraft.util.BitStorage;
import net.minecraft.world.level.ChunkPos;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.chunk.*;

import java.util.ArrayList;
import java.util.List;
import java.util.function.Predicate;
import java.util.stream.Collectors;
import java.util.stream.Stream;

public enum FasterWorldScanner implements IWorldScanner {
    INSTANCE;

    private static final BlockState[] PALETTE_REGISTRY_SENTINEL = new BlockState[0];

    @Override
    public List<BlockPos> scanChunkRadius(IPlayerContext ctx, BlockOptionalMetaLookup filter, int max, int yLevelThreshold, int maxSearchRadius) {
        assert ctx.world() != null;
        if (maxSearchRadius < 0) {
            throw new IllegalArgumentException("chunkRange must be >= 0");
        }
        return scanChunksInternal(ctx, filter, getChunkRange(ctx.playerFeet().x >> 4, ctx.playerFeet().z >> 4, maxSearchRadius), max);
    }

    @Override
    public List<BlockPos> scanChunk(IPlayerContext ctx, BlockOptionalMetaLookup filter, ChunkPos pos, int max, int yLevelThreshold) {
        Stream<BlockPos> stream = scanChunkInternal(ctx, filter, pos, max);
        if (max >= 0) {
            stream = stream.limit(max);
        }
        return stream.collect(Collectors.toList());
    }

    @Override
    public int repack(IPlayerContext ctx) {
        return this.repack(ctx, 40);
    }

    @Override
    public int repack(IPlayerContext ctx, int range) {
        ChunkSource chunkProvider = ctx.world().getChunkSource();
        ICachedWorld cachedWorld = ctx.worldData().getCachedWorld();

        BetterBlockPos playerPos = ctx.playerFeet();

        int playerChunkX = playerPos.getX() >> 4;
        int playerChunkZ = playerPos.getZ() >> 4;

        int minX = playerChunkX - range;
        int minZ = playerChunkZ - range;
        int maxX = playerChunkX + range;
        int maxZ = playerChunkZ + range;

        int queued = 0;
        for (int x = minX; x <= maxX; x++) {
            for (int z = minZ; z <= maxZ; z++) {
                LevelChunk chunk = chunkProvider.getChunk(x, z, false);

                if (chunk != null && !chunk.isEmpty()) {
                    queued++;
                    cachedWorld.queueForPacking(chunk);
                }
            }
        }

        return queued;
    }

    // ordered in a way that the closest blocks are generally first
    public static List<ChunkPos> getChunkRange(int centerX, int centerZ, int chunkRadius) {
        List<ChunkPos> chunks = new ArrayList<>();
        // spiral out
        chunks.add(new ChunkPos(centerX, centerZ));
        for (int i = 1; i < chunkRadius; i++) {
            for (int j = 0; j <= i; j++) {
                chunks.add(new ChunkPos(centerX - j, centerZ - i));
                if (j != 0) {
                    chunks.add(new ChunkPos(centerX + j, centerZ - i));
                    chunks.add(new ChunkPos(centerX - j, centerZ + i));
                }
                chunks.add(new ChunkPos(centerX + j, centerZ + i));
                if (j != i) {
                    chunks.add(new ChunkPos(centerX - i, centerZ - j));
                    chunks.add(new ChunkPos(centerX + i, centerZ - j));
                    if (j != 0) {
                        chunks.add(new ChunkPos(centerX - i, centerZ + j));
                        chunks.add(new ChunkPos(centerX + i, centerZ + j));
                    }
                }
            }
        }
        return chunks;
    }

    private List<BlockPos> scanChunksInternal(IPlayerContext ctx, BlockOptionalMetaLookup lookup, List<ChunkPos> chunkPositions, int maxBlocks) {
        assert ctx.world() != null;
        try {
            // p -> scanChunkInternal(ctx, lookup, p)
            Stream<BlockPos> posStream = chunkPositions.parallelStream().flatMap(p -> scanChunkInternal(ctx, lookup, p, maxBlocks));
            if (maxBlocks >= 0) {
                // WARNING: this can be expensive if maxBlocks is large...
                // see limit's javadoc
                posStream = posStream.limit(maxBlocks);
            }
            return posStream.collect(Collectors.toList());
        } catch (Exception e) {
            e.printStackTrace();
            throw e;
        }
    }

    // max < 0 means no limit
    private Stream<BlockPos> scanChunkInternal(IPlayerContext ctx, BlockOptionalMetaLookup lookup, ChunkPos pos, int max) {
        return scanChunkInternal(ctx, lookup, pos, max, p -> true);
    }

    // Mining eligibility reads a thread-confined CalculationContext. Keep the retry sequential
    // and count only accepted positions, including inside dense, single-value sections.
    public List<BlockPos> scanMatching(IPlayerContext ctx, BlockOptionalMetaLookup lookup, int max, int radius, Predicate<BlockPos> accept) {
        BetterBlockPos feet = ctx.playerFeet();
        List<BlockPos> result = new ArrayList<>();
        for (ChunkPos chunk : getChunkRange(feet.x >> 4, feet.z >> 4, radius)) {
            if (result.size() >= max) {
                break;
            }
            scanChunkInternal(ctx, lookup, chunk, max - result.size(), accept).forEach(result::add);
        }
        return result;
    }

    private Stream<BlockPos> scanChunkInternal(IPlayerContext ctx, BlockOptionalMetaLookup lookup, ChunkPos pos, int max, Predicate<BlockPos> accept) {
        ChunkSource chunkProvider = ctx.world().getChunkSource();
        // if chunk is not loaded, return empty stream
        if (!chunkProvider.hasChunk(pos.x(), pos.z())) {
            return Stream.empty();
        }

        long chunkX = (long) pos.x() << 4;
        long chunkZ = (long) pos.z() << 4;

        int playerSectionY = (ctx.playerFeet().y - ctx.world().getMinY()) >> 4;

        LevelChunk chunk = chunkProvider.getChunk(pos.x(), pos.z(), false);
        if (chunk == null) { // unloaded between hasChunk and here, we're not on the main thread
            return Stream.empty();
        }
        return collectChunkSections(lookup, chunk, chunkX, chunkZ, playerSectionY, max < 0 ? Integer.MAX_VALUE : max, accept).stream();
    }


    private List<BlockPos> collectChunkSections(BlockOptionalMetaLookup lookup, LevelChunk chunk, long chunkX, long chunkZ, int playerSection, int max, Predicate<BlockPos> accept) {
        // iterate over sections relative to player
        // the caller only keeps the first max hits overall, in order, so no one chunk can ever contribute more than max
        // stop there. #mine stone used to build ~12k BlockPos per chunk, in every chunk, and throw nearly all of them out
        List<BlockPos> blocks = new ArrayList<>();
        int chunkY = chunk.getMinY();
        LevelChunkSection[] sections = chunk.getSections();
        int l = sections.length;
        int i = playerSection - 1;
        int j = playerSection;
        for (; (i >= 0 || j < l) && blocks.size() < max; ++j, --i) {
            if (j < l) {
                visitSection(lookup, sections[j], blocks, chunkX, chunkY + j * 16, chunkZ, max, accept);
            }
            if (i >= 0 && blocks.size() < max) {
                visitSection(lookup, sections[i], blocks, chunkX, chunkY + i * 16, chunkZ, max, accept);
            }
        }
        return blocks;
    }

    private void visitSection(BlockOptionalMetaLookup lookup, LevelChunkSection section, List<BlockPos> blocks, long chunkX, int sectionY, long chunkZ, int max, Predicate<BlockPos> accept) {
        if (section == null || section.hasOnlyAir()) {
            return;
        }

        PalettedContainer<BlockState> sectionContainer = section.getStates();
        //this won't work if the PaletteStorage is of the type EmptyPaletteStorage
        if (((IPalettedContainer<BlockState>) sectionContainer).getStorage() == null) {
            return;
        }

        Palette<BlockState> palette = ((IPalettedContainer<BlockState>) sectionContainer).getPalette();

        if (palette instanceof SingleValuePalette) {
            // single value palette doesn't have any data
            if (lookup.has(palette.valueFor(0))) {
                // this is 4k hits, but collectChunkSections's max keeps us from returning more than anyone will look at
                for (int x = 0; x < 16; ++x) {
                    for (int y = 0; y < 16; ++y) {
                        for (int z = 0; z < 16 && blocks.size() < max; ++z) {
                            BlockPos candidate = new BlockPos(
                                (int) chunkX + x,
                                sectionY + y,
                                (int) chunkZ + z
                            );
                            if (accept.test(candidate)) {
                                blocks.add(candidate);
                            }
                        }
                    }
                }
            }
            return;
        }

        boolean[] isInFilter = getIncludedFilterIndices(lookup, palette);
        if (isInFilter.length == 0) {
            return;
        }

        BitStorage array = ((IPalettedContainer<BlockState>) section.getStates()).getStorage();
        long[] longArray = array.getRaw();
        int arraySize = array.getSize();
        int bitsPerEntry = array.getBits();
        long maxEntryValue = (1L << bitsPerEntry) - 1L;

        for (int i = 0, idx = 0; i < longArray.length && idx < arraySize; ++i) {
            long l = longArray[i];
            for (int offset = 0; offset <= (64 - bitsPerEntry) && idx < arraySize; offset += bitsPerEntry, ++idx) {
                int value = (int) ((l >> offset) & maxEntryValue);
                // the palette and the storage were read separately and the main thread can resize the section in
                // between, which used to be an ArrayIndexOutOfBoundsException from this line
                if (value < isInFilter.length && isInFilter[value]) {
                    if (blocks.size() >= max) {
                        return;
                    }
                    //noinspection DuplicateExpressions
                    BlockPos candidate = new BlockPos(
                        (int) chunkX + ((idx & 255) & 15),
                        sectionY + (idx >> 8),
                        (int) chunkZ + ((idx & 255) >> 4)
                    );
                    if (accept.test(candidate)) {
                        blocks.add(candidate);
                    }
                }
            }
        }
    }

    private boolean[] getIncludedFilterIndices(BlockOptionalMetaLookup lookup, Palette<BlockState> palette) {
        boolean commonBlockFound = false;
        BlockState[] paletteMap = getPalette(palette);

        if (paletteMap == PALETTE_REGISTRY_SENTINEL) {
            return getIncludedFilterIndicesFromRegistry(lookup);
        }

        int size = paletteMap.length;

        boolean[] isInFilter = new boolean[size];

        for (int i = 0; i < size; i++) {
            BlockState state = paletteMap[i];
            if (lookup.has(state)) {
                isInFilter[i] = true;
                commonBlockFound = true;
            } else {
                isInFilter[i] = false;
            }
        }

        if (!commonBlockFound) {
            return new boolean[0];
        }
        return isInFilter;
    }

    private boolean[] getIncludedFilterIndicesFromRegistry(BlockOptionalMetaLookup lookup) {
        boolean[] isInFilter = new boolean[Block.BLOCK_STATE_REGISTRY.size()];

        for (BlockOptionalMeta bom : lookup.blocks()) {
            for (BlockState state : bom.getAllBlockStates()) {
                isInFilter[Block.BLOCK_STATE_REGISTRY.getId(state)] = true;
            }
        }

        return isInFilter;
    }

    /**
     * cheats to get the actual map of id -> blockstate from the various palette implementations
     */
    private static BlockState[] getPalette(Palette<BlockState> palette) {
        if (palette instanceof GlobalPalette) {
            // copying the entire registry is not nice so we treat it as a special case
            return PALETTE_REGISTRY_SENTINEL;
        } else {
            // this used to write the palette to a netty buffer and read the ids back as varints, for every section of
            // every scan. valueFor(i) for i < getSize() is the same list in the same order, that's what write() walks
            int size = palette.getSize();
            BlockState[] states = new BlockState[size];
            for (int i = 0; i < size; i++) {
                states[i] = palette.valueFor(i);
            }
            return states;
        }
    }
}
