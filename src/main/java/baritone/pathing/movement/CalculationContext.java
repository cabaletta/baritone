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

package baritone.pathing.movement;

import baritone.Baritone;
import baritone.api.IBaritone;
import baritone.api.pathing.movement.ActionCosts;
import baritone.cache.WorldData;
import baritone.pathing.precompute.PrecomputedData;
import baritone.utils.BlockStateInterface;
import baritone.utils.ToolSet;
import baritone.utils.pathing.BetterWorldBorder;
import net.minecraft.client.player.LocalPlayer;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Holder;
import net.minecraft.world.entity.EquipmentSlot;
import net.minecraft.world.entity.ai.attributes.Attributes;
import net.minecraft.world.entity.player.Inventory;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import net.minecraft.world.item.enchantment.*;
import net.minecraft.world.item.enchantment.effects.EnchantmentAttributeEffect;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.state.BlockState;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import static baritone.api.pathing.movement.ActionCosts.COST_INF;

/**
 * @author Brady
 * @since 8/7/2018
 */
public class CalculationContext {

    private static final ItemStack STACK_BUCKET_WATER = new ItemStack(Items.WATER_BUCKET);

    public final boolean safeForThreadedUse;
    public final IBaritone baritone;
    public final Level world;
    public final WorldData worldData;
    public final BlockStateInterface bsi;
    public final ToolSet toolSet;
    public final boolean hasWaterBucket;
    public final boolean hasThrowaway;
    public final boolean canSprint;
    /** Whether the player is currently authorized for and actively using Creative flight. */
    public final boolean canCreativeFly;
    protected final double placeBlockCost; // protected because you should call the function instead
    public final boolean allowBreak;
    public final List<Block> allowBreakAnyway;
    public final boolean allowParkour;
    public final boolean allowParkourPlace;
    public final boolean allowJumpAtBuildLimit;
    public final boolean allowParkourAscend;
    public final boolean assumeWalkOnWater;
    public boolean allowFallIntoLava;
    public final int frostWalker;
    public final boolean allowDiagonalDescend;
    public final boolean allowDiagonalAscend;
    public final boolean allowDownward;
    public int minFallHeight;
    public int maxFallHeightNoWater;
    public final int maxFallHeightBucket;
    public final double waterWalkSpeed;
    public final double breakBlockAdditionalCost;
    public double backtrackCostFavoringCoefficient;
    public double jumpPenalty;
    public final double walkOnWaterOnePenalty;
    public final boolean allowWalkOnMagmaBlocks;
    public final BetterWorldBorder worldBorder;
    // world.dimensionType() goes through a Holder and we were calling it twice per block. per block!
    public final int minY;
    public final int maxY;

    public final PrecomputedData precomputedData;

    // memo for getMiningDurationTicks by position
    // the block under you gets its break cost worked out by four descends, a downward, and then all your neighbours' descends
    // and every one of those reads five more blocks for avoidBreaking. the answer doesn't change mid search so just remember it
    // two of everything because includeFalling is part of the question
    // only exists while a search has claimed it, see claimSearchCaches
    public static final int MINING_CACHE_BITS = 16;
    long[] miningKeys;
    long[] miningKeysFalling;
    double[] miningVals;
    double[] miningValsFalling;
    Thread miningOwner;

    public CalculationContext(IBaritone baritone) {
        this(baritone, false);
    }

    public CalculationContext(IBaritone baritone, boolean forUseOnAnotherThread) {
        this(
                baritone,
                forUseOnAnotherThread,
                baritone.getPlayerContext().world(),
                (WorldData) baritone.getPlayerContext().worldData(),
                new BlockStateInterface(baritone.getPlayerContext(), forUseOnAnotherThread),
                new ToolSet(baritone.getPlayerContext().player()),
                Baritone.settings().allowPlace.value && ((Baritone) baritone).getInventoryBehavior().hasGenericThrowaway(),
                Baritone.settings().allowWaterBucketFall.value && Inventory.isHotbarSlot(baritone.getPlayerContext().player().getInventory().findSlotMatchingItem(STACK_BUCKET_WATER)) && baritone.getPlayerContext().world().dimension() != Level.NETHER,
                Baritone.settings().allowSprint.value && baritone.getPlayerContext().player().getFoodData().getFoodLevel() > 6,
                frostWalkerLevel(baritone.getPlayerContext().player()),
                waterSpeedMultiplier(baritone.getPlayerContext().player()),
                activeCreativeFlight(baritone)
        );
    }

    // everything that needs a player or a world comes in as a parameter so you can build one of these with no game running
    // all the settings get snapshotted in here so nobody can accidentally read them differently
    protected CalculationContext(IBaritone baritone, boolean forUseOnAnotherThread, Level world, WorldData worldData, BlockStateInterface bsi, ToolSet toolSet, boolean hasThrowaway, boolean hasWaterBucket, boolean canSprint, int frostWalker, float waterSpeedMultiplier) {
        this(baritone, forUseOnAnotherThread, world, worldData, bsi, toolSet, hasThrowaway, hasWaterBucket, canSprint, frostWalker, waterSpeedMultiplier, false);
    }

    private CalculationContext(IBaritone baritone, boolean forUseOnAnotherThread, Level world, WorldData worldData, BlockStateInterface bsi, ToolSet toolSet, boolean hasThrowaway, boolean hasWaterBucket, boolean canSprint, int frostWalker, float waterSpeedMultiplier, boolean canCreativeFly) {
        this.precomputedData = PrecomputedData.forCurrentSettings();
        this.safeForThreadedUse = forUseOnAnotherThread;
        this.baritone = baritone;
        this.world = world;
        this.worldData = worldData;
        this.bsi = bsi;
        this.toolSet = toolSet;
        this.hasThrowaway = hasThrowaway;
        this.hasWaterBucket = hasWaterBucket;
        this.canSprint = canSprint;
        this.canCreativeFly = canCreativeFly;
        this.minY = bsi.minY;
        this.maxY = bsi.maxY;
        this.placeBlockCost = Baritone.settings().blockPlacementPenalty.value;
        this.allowBreak = Baritone.settings().allowBreak.value;
        this.allowBreakAnyway = new ArrayList<>(Baritone.settings().allowBreakAnyway.value);
        this.allowParkour = Baritone.settings().allowParkour.value;
        this.allowParkourPlace = Baritone.settings().allowParkourPlace.value;
        this.allowJumpAtBuildLimit = Baritone.settings().allowJumpAtBuildLimit.value;
        this.allowParkourAscend = Baritone.settings().allowParkourAscend.value;
        this.assumeWalkOnWater = Baritone.settings().assumeWalkOnWater.value;
        this.allowFallIntoLava = false; // Super secret internal setting for ElytraBehavior
        this.frostWalker = frostWalker;
        this.allowDiagonalDescend = Baritone.settings().allowDiagonalDescend.value;
        this.allowDiagonalAscend = Baritone.settings().allowDiagonalAscend.value;
        this.allowDownward = Baritone.settings().allowDownward.value;
        this.minFallHeight = 3; // Minimum fall height used by MovementFall
        this.maxFallHeightNoWater = Baritone.settings().maxFallHeightNoWater.value;
        this.maxFallHeightBucket = Baritone.settings().maxFallHeightBucket.value;
        double waterSpeed = ActionCosts.WALK_ONE_IN_WATER_COST * (1 - waterSpeedMultiplier) + ActionCosts.WALK_ONE_BLOCK_COST * waterSpeedMultiplier;
        if (Baritone.settings().allowSwimming.value && this.canSprint) {
            // sprint swimming beats wading on the bottom, unless depth strider is good enough to flip that
            waterSpeed = Math.min(waterSpeed, ActionCosts.SWIM_ONE_BLOCK_COST);
        }
        this.waterWalkSpeed = waterSpeed;
        this.breakBlockAdditionalCost = Baritone.settings().blockBreakAdditionalPenalty.value;
        this.backtrackCostFavoringCoefficient = Baritone.settings().backtrackCostFavoringCoefficient.value;
        this.jumpPenalty = Baritone.settings().jumpPenalty.value;
        this.walkOnWaterOnePenalty = Baritone.settings().walkOnWaterOnePenalty.value;
        this.allowWalkOnMagmaBlocks = Baritone.settings().allowWalkOnMagmaBlocks.value;
        // why cache these things here, why not let the movements just get directly from settings?
        // because if some movements are calculated one way and others are calculated another way,
        // then you get a wildly inconsistent path that isn't optimal for either scenario.
        this.worldBorder = bsi.worldBorder;
    }

    private static boolean activeCreativeFlight(IBaritone baritone) {
        var abilities = baritone.getPlayerContext().player().getAbilities();
        return abilities.mayfly && abilities.flying;
    }

    private static int frostWalkerLevel(LocalPlayer player) {
        // todo: technically there can now be datapack enchants that replace blocks with any other at any range
        int frostWalkerLevel = 0;
        for (EquipmentSlot slot : EquipmentSlot.values()) {
            ItemEnchantments itemEnchantments = player.getItemBySlot(slot).getEnchantments();
            for (Holder<Enchantment> enchant : itemEnchantments.keySet()) {
                if (enchant.is(Enchantments.FROST_WALKER) && enchant.value().matchingSlot(slot)) {
                    frostWalkerLevel = itemEnchantments.getLevel(enchant);
                }
            }
        }
        return frostWalkerLevel;
    }

    private static float waterSpeedMultiplier(LocalPlayer player) {
        for (EquipmentSlot slot : EquipmentSlot.values()) {
            ItemEnchantments itemEnchantments = player.getItemBySlot(slot).getEnchantments();
            for (Holder<Enchantment> enchant : itemEnchantments.keySet()) {
                List<EnchantmentAttributeEffect> effects = enchant.value().getEffects(EnchantmentEffectComponents.ATTRIBUTES);
                for (EnchantmentAttributeEffect effect : effects) {
                    if (effect.attribute().is(Attributes.WATER_MOVEMENT_EFFICIENCY.unwrapKey().get())) {
                        return effect.amount().calculate(itemEnchantments.getLevel(enchant));
                    }
                }
            }
        }
        return 1.0f;
    }

    // the memo and the bsi's block cache used to be allocated in the constructor. that's 2.8mb, and PathingBehavior
    // builds one of these every tick whether it paths or not, so it was 50mb/s of garbage for contexts that ask three
    // questions and die. now the search that actually wants them makes them, and drops them when it's done
    // it's also the only thread allowed to touch them. PathExecutor checks costs with this same context on the main thread,
    // and two threads scribbling on one open addressed table is how you get the key from one block and the value from another
    public synchronized void claimSearchCaches() {
        if (miningOwner != null) {
            return; // somebody else is searching with this context. they keep it, we go without
        }
        miningKeys = newMiningKeys();
        miningKeysFalling = newMiningKeys();
        miningVals = new double[1 << MINING_CACHE_BITS];
        miningValsFalling = new double[1 << MINING_CACHE_BITS];
        miningOwner = Thread.currentThread();
        bsi.claimCache();
    }

    public synchronized void releaseSearchCaches() {
        if (miningOwner != Thread.currentThread()) {
            return;
        }
        miningOwner = null;
        miningKeys = null;
        miningKeysFalling = null;
        miningVals = null;
        miningValsFalling = null;
        bsi.releaseCache();
    }

    private static long[] newMiningKeys() {
        long[] keys = new long[1 << MINING_CACHE_BITS];
        // -1 is the "nothing here" key, see getMiningDurationTicks for why that's safe
        Arrays.fill(keys, -1L);
        return keys;
    }

    public final IBaritone getBaritone() {
        return baritone;
    }

    public BlockState get(int x, int y, int z) {
        return bsi.get0(x, y, z); // laughs maniacally
    }

    public boolean isLoaded(int x, int z) {
        return bsi.isLoaded(x, z);
    }

    public BlockState get(BlockPos pos) {
        return get(pos.getX(), pos.getY(), pos.getZ());
    }

    public Block getBlock(int x, int y, int z) {
        return get(x, y, z).getBlock();
    }

    public double costOfPlacingAt(int x, int y, int z, BlockState current) {
        if (!hasThrowaway) { // only true if allowPlace is true, see constructor
            return COST_INF;
        }
        if (isPossiblyProtected(x, y, z)) {
            return COST_INF;
        }
        if (!worldBorder.canPlaceAt(x, z)) {
            return COST_INF;
        }
        if (!Baritone.settings().allowPlaceInFluidsSource.value && current.getFluidState().isSource()) {
            return COST_INF;
        }
        if (!Baritone.settings().allowPlaceInFluidsFlow.value && !current.getFluidState().isEmpty() && !current.getFluidState().isSource()) {
            return COST_INF;
        }
        return placeBlockCost;
    }

    public double breakCostMultiplierAt(int x, int y, int z, BlockState current) {
        if (!allowBreak && !allowBreakAnyway.contains(current.getBlock())) {
            return COST_INF;
        }
        if (isPossiblyProtected(x, y, z)) {
            return COST_INF;
        }
        return 1;
    }

    public double placeBucketCost() {
        return placeBlockCost; // shrug
    }

    public boolean isPossiblyProtected(int x, int y, int z) {
        // TODO more protection logic here; see #220
        return false;
    }
}
