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

package baritone.process.builder;

import baritone.api.utils.BetterBlockPos;
import baritone.api.utils.IPlayerContext;
import baritone.api.utils.Rotation;
import baritone.api.utils.RotationUtils;
import baritone.pathing.movement.MovementHelper;
import baritone.utils.BlockStateInterface;
import com.google.common.collect.ImmutableSet;
import it.unimi.dsi.fastutil.longs.LongOpenHashSet;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.entity.Pose;
import net.minecraft.world.item.BlockItem;
import net.minecraft.world.item.HangingSignItem;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.StandingAndWallBlockItem;
import net.minecraft.world.item.context.BlockPlaceContext;
import net.minecraft.world.item.context.UseOnContext;
import net.minecraft.world.level.ClipContext;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.ChestBlock;
import net.minecraft.world.level.block.CrossCollisionBlock;
import net.minecraft.world.level.block.DoorBlock;
import net.minecraft.world.level.block.FenceGateBlock;
import net.minecraft.world.level.block.RedStoneWireBlock;
import net.minecraft.world.level.block.StairBlock;
import net.minecraft.world.level.block.TrapDoorBlock;
import net.minecraft.world.level.block.WallBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.properties.BedPart;
import net.minecraft.world.level.block.state.properties.BlockStateProperties;
import net.minecraft.world.level.block.state.properties.ChestType;
import net.minecraft.world.level.block.state.properties.DoubleBlockHalf;
import net.minecraft.world.level.block.state.properties.Property;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.HitResult;
import net.minecraft.world.phys.Vec3;
import net.minecraft.world.phys.shapes.VoxelShape;

import java.util.ArrayList;
import java.util.List;
import java.util.function.Predicate;

/**
 * Figures out how blocks whose state depends on how they are placed (stairs, slabs, wall torches, hoppers, ...) have to
 * be placed. Nothing about how individual blocks behave is hardcoded: the game itself is asked what state it would place
 * for a given click and look direction.
 */
public final class OrientedPlacement {

    /**
     * Properties which are decided by where the player stands, looks and clicks
     */
    private static final ImmutableSet<Property<?>> ORIENTED = ImmutableSet.of(
            BlockStateProperties.FACING, BlockStateProperties.HORIZONTAL_FACING, BlockStateProperties.FACING_HOPPER,
            BlockStateProperties.AXIS, BlockStateProperties.HORIZONTAL_AXIS, BlockStateProperties.ORIENTATION,
            BlockStateProperties.ROTATION_16, BlockStateProperties.HALF, BlockStateProperties.SLAB_TYPE,
            BlockStateProperties.ATTACH_FACE, BlockStateProperties.BELL_ATTACHMENT, BlockStateProperties.DOOR_HINGE,
            BlockStateProperties.VERTICAL_DIRECTION
    );

    /**
     * How far from the block to look for places to stand
     */
    private static final int HORIZONTAL_RADIUS = 3;

    /**
     * The player doesn't stop exactly in the center of a block, so a position only counts if placing also works from here
     */
    private static final double[][] STANDING_OFFSETS = {{0, 0}, {0.2, 0.2}, {0.2, -0.2}, {-0.2, 0.2}, {-0.2, -0.2}};

    private OrientedPlacement() {}

    public static boolean isOriented(BlockState state) {
        for (Property<?> property : state.getProperties()) {
            if (ORIENTED.contains(property)) {
                return true;
            }
        }
        return false;
    }

    /**
     * Whether this property isn't decided by how the block is placed. Either the game keeps it up to date based on the
     * surrounding blocks, or it changes when the block is used, like when we walk through a door. Breaking and replacing
     * the block won't change it, so it must not make the block count as incorrect.
     */
    public static boolean isUnrelatedToPlacement(Block block, Property<?> property) {
        if (property == BlockStateProperties.POWERED) {
            return true;
        }
        if (property == BlockStateProperties.OPEN) {
            return block instanceof DoorBlock || block instanceof TrapDoorBlock || block instanceof FenceGateBlock;
        }
        if (block instanceof StairBlock) {
            return property == StairBlock.SHAPE;
        }
        if (block instanceof ChestBlock) {
            return property == ChestBlock.TYPE;
        }
        if (block instanceof FenceGateBlock) {
            return property == FenceGateBlock.IN_WALL;
        }
        if (block instanceof CrossCollisionBlock) { // fences, glass panes, iron bars
            return property == CrossCollisionBlock.NORTH || property == CrossCollisionBlock.EAST
                    || property == CrossCollisionBlock.SOUTH || property == CrossCollisionBlock.WEST;
        }
        if (block instanceof WallBlock) {
            return property == WallBlock.UP || property == WallBlock.NORTH_WALL || property == WallBlock.EAST_WALL
                    || property == WallBlock.SOUTH_WALL || property == WallBlock.WEST_WALL;
        }
        if (block instanceof RedStoneWireBlock) {
            return property == RedStoneWireBlock.NORTH || property == RedStoneWireBlock.EAST
                    || property == RedStoneWireBlock.SOUTH || property == RedStoneWireBlock.WEST
                    || property == RedStoneWireBlock.POWER;
        }
        return false;
    }

    /**
     * Whether this is the half of a door or bed that the game places on its own along with the other one
     */
    public static boolean isPlacedByOtherHalf(BlockState state) {
        return state.hasProperty(BlockStateProperties.DOUBLE_BLOCK_HALF) && state.getValue(BlockStateProperties.DOUBLE_BLOCK_HALF) == DoubleBlockHalf.UPPER
                || state.hasProperty(BlockStateProperties.BED_PART) && state.getValue(BlockStateProperties.BED_PART) == BedPart.HEAD;
    }

    /**
     * Whether the item can place this block at all, regardless of the orientation. Includes the wall variants of torches etc.
     */
    public static boolean isItemFor(ItemStack stack, BlockState desired) {
        return !stack.isEmpty() && stack.getItem() instanceof BlockItem && desired.getBlock().asItem() == stack.getItem();
    }

    /**
     * Asks the game what block state would result from a click.
     *
     * @param sneaking Whether to assume that the player is sneaking, even if they currently aren't
     * @return The state, or null if nothing would be placed
     */
    public static BlockState simulate(IPlayerContext ctx, ItemStack stack, BlockState desired, BlockHitResult hit, Rotation rot, boolean sneaking) {
        BlockItem item = (BlockItem) stack.getItem();
        Block block = item.getBlock();
        if (item instanceof StandingAndWallBlockItem && desired.getBlock().asItem() == item) {
            // the item decides between two blocks, starting with whichever attaches to the face that was clicked
            Direction floorVariantFace = item instanceof HangingSignItem ? Direction.DOWN : Direction.UP;
            boolean wantFloorVariant = desired.getBlock() == block;
            if (wantFloorVariant ? hit.getDirection() != floorVariantFace : hit.getDirection().getAxis().isVertical()) {
                return null;
            }
            block = desired.getBlock();
        }
        float originalYaw = ctx.player().getYRot();
        float originalPitch = ctx.player().getXRot();
        // the state depends on the facing of the player sometimes
        ctx.player().setYRot(rot.getYaw());
        ctx.player().setXRot(rot.getPitch());
        try {
            BlockPlaceContext context = new BlockPlaceContext(new UseOnContext(
                    ctx.world(),
                    ctx.player(),
                    InteractionHand.MAIN_HAND,
                    stack,
                    hit
            ) {}) { // that {} gives us access to a protected constructor lmfao
                @Override
                public boolean isSecondaryUseActive() {
                    return sneaking || super.isSecondaryUseActive();
                }
            };
            return context.canPlace() ? block.getStateForPlacement(context) : null;
        } finally {
            ctx.player().setYRot(originalYaw);
            ctx.player().setXRot(originalPitch);
        }
    }

    /**
     * Chests ignore {@link ChestBlock#TYPE} when checking if they're correct (see {@link #isUnrelatedToPlacement}). The
     * second half of a double chest does have to be placed so that it connects though.
     */
    public static boolean chestWouldConnect(IPlayerContext ctx, BlockState placed, BlockState desired, BlockPos pos) {
        if (!(desired.getBlock() instanceof ChestBlock) || placed.getBlock() != desired.getBlock()) {
            return true;
        }
        if (placed.getValue(ChestBlock.TYPE) == desired.getValue(ChestBlock.TYPE)) {
            return true;
        }
        if (placed.getValue(ChestBlock.TYPE) != ChestType.SINGLE) {
            return false; // connects to a chest it shouldn't connect to
        }
        BlockState partner = ctx.world().getBlockState(pos.relative(ChestBlock.getConnectedDirection(desired)));
        return partner.getBlock() != desired.getBlock(); // the first half is always a single chest until the second one is placed
    }

    /**
     * Finds the positions that the player's feet can be at to place a block with the desired state.
     *
     * @param matches Whether a state that would be placed is good enough
     * @return Packed positions, see {@link BlockPos#asLong(int, int, int)}
     */
    public static LongOpenHashSet findStandingPositions(IPlayerContext ctx, BlockStateInterface bsi, BlockPos pos, BlockState desired, Predicate<BlockState> matches) {
        LongOpenHashSet result = new LongOpenHashSet();
        if (isPlacedByOtherHalf(desired) || !desired.canSurvive(ctx.world(), pos)) {
            return result;
        }
        List<BlockHitResult> clicks = possibleClicks(ctx, bsi, pos);
        if (clicks.isEmpty()) {
            return result;
        }
        ItemStack stack = new ItemStack(desired.getBlock().asItem());
        double eyeHeight = ctx.player().getEyeHeight(Pose.CROUCHING);
        double reach = ctx.playerController().getBlockReachDistance();
        // the builder only places blocks above foot level if there's something on top of them
        int minY = MovementHelper.isReplaceable(pos.getX(), pos.getY() + 1, pos.getZ(), bsi.get0(pos.above()), bsi) ? pos.getY() : pos.getY() - 1;
        for (int x = pos.getX() - HORIZONTAL_RADIUS; x <= pos.getX() + HORIZONTAL_RADIUS; x++) {
            for (int z = pos.getZ() - HORIZONTAL_RADIUS; z <= pos.getZ() + HORIZONTAL_RADIUS; z++) {
                boolean sameColumn = x == pos.getX() && z == pos.getZ();
                for (int y = minY; y <= pos.getY() + 2; y++) {
                    if (sameColumn) {
                        continue; // either inside of the block, or standing on something that isn't there yet
                    }
                    if (!MovementHelper.canWalkThrough(bsi, x, y, z) || !MovementHelper.canWalkThrough(bsi, x, y + 1, z)) {
                        continue;
                    }
                    if (MovementHelper.isClimbable(bsi.get0(x, y - 1, z).getBlock())) {
                        continue; // can't stand still on top of a ladder
                    }
                    Vec3 eyes = new Vec3(x + 0.5, y + eyeHeight, z + 0.5);
                    if (worksAroundCenter(ctx, eyes, reach, clicks, stack, desired, matches)) {
                        result.add(BlockPos.asLong(x, y, z));
                    }
                }
            }
        }
        return result;
    }

    private static boolean worksAroundCenter(IPlayerContext ctx, Vec3 eyes, double reach, List<BlockHitResult> clicks, ItemStack stack, BlockState desired, Predicate<BlockState> matches) {
        for (double[] offset : STANDING_OFFSETS) {
            if (!worksFrom(ctx, eyes.add(offset[0], 0, offset[1]), reach, clicks, stack, desired, matches)) {
                return false;
            }
        }
        return true;
    }

    private static boolean worksFrom(IPlayerContext ctx, Vec3 eyes, double reach, List<BlockHitResult> clicks, ItemStack stack, BlockState desired, Predicate<BlockState> matches) {
        for (BlockHitResult click : clicks) {
            Vec3 target = click.getLocation();
            Direction face = click.getDirection();
            Vec3 towardsEyes = eyes.subtract(target);
            if (towardsEyes.x * face.getStepX() + towardsEyes.y * face.getStepY() + towardsEyes.z * face.getStepZ() <= 0) {
                continue; // looking at the back of this face
            }
            if (towardsEyes.lengthSqr() > reach * reach) {
                continue;
            }
            Rotation rot = RotationUtils.calcRotationFromVec3d(eyes, target, ctx.playerRotations());
            // cheaper than the ray trace, so do this first
            BlockState placed = simulate(ctx, stack, desired, click, rot, true);
            if (placed == null || !matches.test(placed)) {
                continue;
            }
            Vec3 end = eyes.add(RotationUtils.calcLookDirectionFromRotation(rot).scale(reach));
            BlockHitResult hit = ctx.world().clip(new ClipContext(eyes, end, ClipContext.Block.OUTLINE, ClipContext.Fluid.NONE, ctx.player()));
            if (hit.getType() == HitResult.Type.BLOCK && hit.getBlockPos().equals(click.getBlockPos()) && hit.getDirection() == face) {
                return true;
            }
        }
        return false;
    }

    private static List<BlockHitResult> possibleClicks(IPlayerContext ctx, BlockStateInterface bsi, BlockPos pos) {
        List<BlockHitResult> clicks = new ArrayList<>();
        for (Direction against : Direction.values()) {
            BetterBlockPos placeAgainst = new BetterBlockPos(pos).relative(against);
            BlockState state = bsi.get0(placeAgainst);
            if (MovementHelper.isReplaceable(placeAgainst.x, placeAgainst.y, placeAgainst.z, state, bsi)) {
                continue;
            }
            VoxelShape shape = state.getShape(ctx.world(), placeAgainst);
            if (shape.isEmpty()) {
                continue;
            }
            for (Vec3 point : clickPoints(shape.bounds(), placeAgainst, against)) {
                clicks.add(new BlockHitResult(point, against.getOpposite(), placeAgainst, false));
            }
        }
        return clicks;
    }

    /**
     * @param aabb         The bounds of the block to place against
     * @param placeAgainst The position of the block to place against
     * @param against      The direction from the block to be placed to the block to place against
     * @return The points on the face between the two blocks that we try to click
     */
    public static Vec3[] clickPoints(AABB aabb, BlockPos placeAgainst, Direction against) {
        Vec3[] multipliers = aabbSideMultipliers(against);
        Vec3[] points = new Vec3[multipliers.length];
        for (int i = 0; i < multipliers.length; i++) {
            Vec3 multiplier = multipliers[i];
            points[i] = new Vec3(
                    placeAgainst.getX() + aabb.minX * multiplier.x + aabb.maxX * (1 - multiplier.x),
                    placeAgainst.getY() + aabb.minY * multiplier.y + aabb.maxY * (1 - multiplier.y),
                    placeAgainst.getZ() + aabb.minZ * multiplier.z + aabb.maxZ * (1 - multiplier.z)
            );
        }
        return points;
    }

    private static Vec3[] aabbSideMultipliers(Direction side) {
        switch (side) {
            case UP:
                return new Vec3[]{new Vec3(0.5, 1, 0.5), new Vec3(0.1, 1, 0.5), new Vec3(0.9, 1, 0.5), new Vec3(0.5, 1, 0.1), new Vec3(0.5, 1, 0.9)};
            case DOWN:
                return new Vec3[]{new Vec3(0.5, 0, 0.5), new Vec3(0.1, 0, 0.5), new Vec3(0.9, 0, 0.5), new Vec3(0.5, 0, 0.1), new Vec3(0.5, 0, 0.9)};
            case NORTH:
            case SOUTH:
            case EAST:
            case WEST:
                double x = side.getStepX() == 0 ? 0.5 : (1 + side.getStepX()) / 2D;
                double z = side.getStepZ() == 0 ? 0.5 : (1 + side.getStepZ()) / 2D;
                return new Vec3[]{new Vec3(x, 0.25, z), new Vec3(x, 0.75, z)};
            default: // null
                throw new IllegalStateException("Unexpected side " + side);
        }
    }
}
